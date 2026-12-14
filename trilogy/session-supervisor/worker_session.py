#!/usr/bin/env python3
"""Serialized, headless ARK session consumer for the real MG-02 Lotus II worker.

This is a private diagnostic host, not a GUI or hardened process sandbox.
No audio/video device is opened; every returned packet is consumed by the
caller. No guest media, capture data, or generated game profile is written.
"""
import ctypes as C
from dataclasses import dataclass
import hashlib
import os
from pathlib import Path
import select
import stat
import subprocess
import time

IDLE, RUNNING, DRAINING, READY, BLOCKED = range(5)
INVALID, STARTED, STOPPED, FAILED = range(4)
INPUT_SAFE, PRODUCERS_STOPPED, AUDIO_DRAINED, VIDEO_DRAINED = 1, 2, 4, 8
EXPECTED_SHA = "82dc1faf56823653cd3b0b299e179932c1fae117b03cae220e121d96ae8b3a06"
EXPECTED_BYTES = 901120

class Ticket(C.Structure):
    _fields_ = [("owner", C.c_void_p), ("serial", C.c_uint64)]

Check = C.CFUNCTYPE(C.c_int, C.c_void_p)
Create = C.CFUNCTYPE(C.c_void_p, C.c_void_p)
Destroy = C.CFUNCTYPE(None, C.c_void_p)

@dataclass(frozen=True)
class Resource:
    path: Path
    timing: str

def valid_resource(r):
    if not isinstance(r, Resource) or r.timing not in ("pal", "ntsc"):
        return False
    try:
        # Validate before launching; the actual core also revalidates the bytes.
        # Avoid blocking on pipes/devices; never write to the source file.
        fd = os.open(r.path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
        with os.fdopen(fd, "rb") as f:
            info = os.fstat(f.fileno())
            if not stat.S_ISREG(info.st_mode) or info.st_size != EXPECTED_BYTES:
                return False
            data = f.read(EXPECTED_BYTES + 1)
        return len(data) == EXPECTED_BYTES and hashlib.sha256(data).hexdigest() == EXPECTED_SHA
    except OSError:
        return False

class ProcessWorker:
    def __init__(self, executable, resource):
        self.buffer = bytearray()
        self.closed = self.broken = False
        self.inflight = False
        self.previous = (0, 0, 0)
        self.process = subprocess.Popen(
            [str(executable), "--" + resource.timing, str(resource.path)],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, bufsize=0)
        try:
            if self.line(time.monotonic() + 15) != b"READY 1 320 200 48000":
                raise RuntimeError("Worker rejected the resource or protocol")
        except BaseException:
            self.reap()
            raise

    def fill(self, deadline):
        remaining = deadline - time.monotonic()
        fd = self.process.stdout.fileno()
        if remaining <= 0 or not select.select([fd], [], [], remaining)[0]:
            raise TimeoutError("Worker response deadline exceeded")
        chunk = os.read(fd, 65536)
        if not chunk:
            raise EOFError("Worker stream closed")
        self.buffer.extend(chunk)

    def line(self, deadline):
        while True:
            i = self.buffer.find(b"\n")
            if i >= 0:
                if i > 127:
                    raise RuntimeError("Oversized worker header")
                result = bytes(self.buffer[:i])
                del self.buffer[:i+1]
                return result
            if len(self.buffer) > 127:
                raise RuntimeError("Oversized worker header")
            self.fill(deadline)

    def payload(self, n, deadline):
        while len(self.buffer) < n:
            self.fill(deadline)
        value = bytes(self.buffer[:n])
        del self.buffer[:n]
        return value

    def send(self, command):
        if self.closed or self.process.poll() is not None:
            raise RuntimeError("Worker unavailable")
        if len(command) > 128 or os.write(self.process.stdin.fileno(), command) != len(command):
            raise RuntimeError("Incomplete worker command")

    def step(self, p1, p2, frames):
        if self.inflight or self.closed or self.broken:
            raise RuntimeError("Worker is not at a valid command boundary")
        if not all(type(v) is int for v in (p1,p2,frames)) or not (
                0 <= p1 <= 31 and 0 <= p2 <= 31 and 1 <= frames <= 8):
            raise ValueError("Invalid input or frame budget")
        self.inflight = True
        try:
            self.send(f"STEP {p1} {p2} {frames}\n".encode("ascii"))
            deadline = time.monotonic() + 15
            fields = self.line(deadline).split()
            if len(fields) != 7 or fields[0] != b"FRAME":
                raise RuntimeError("Invalid worker frame header")
            rc, frame, steps, cycles, rgba_n, pcm_n = map(int, fields[1:])
            if (rc not in (0,1) or min(frame,steps,cycles) < 0 or
                rgba_n not in (0,256000) or not 0 <= pcm_n <= 16384 or
                any(a < b for a,b in zip((frame,steps,cycles), self.previous))):
                raise RuntimeError("Invalid worker payload bounds or counters")
            rgba = self.payload(rgba_n, deadline)
            pcm = self.payload(pcm_n*4, deadline)
            if self.buffer:
                raise RuntimeError("Unexpected trailing protocol data")
            self.previous = frame,steps,cycles
            return (rc,frame,steps,cycles), rgba, pcm
        except BaseException:
            self.broken = True
            raise
        finally:
            self.inflight = False

    def close_pipes(self):
        self.process.stdin.close()
        self.process.stdout.close()
        self.buffer.clear()
        self.closed = True

    def quit(self):
        """Normal drain: require actual BYE, clean exit and EOF, no forced kill."""
        if self.closed:
            return
        if self.broken or self.inflight or self.buffer:
            raise RuntimeError("Cannot prove normal worker drain")
        try:
            self.send(b"QUIT\n")
            if self.line(time.monotonic() + 5) != b"BYE":
                raise RuntimeError("Invalid worker shutdown acknowledgement")
            if self.process.wait(timeout=5) != 0 or self.buffer:
                raise RuntimeError("Worker shutdown failed")
            if self.process.stdout.read(1):
                raise RuntimeError("Unexpected trailing shutdown data")
            self.close_pipes()
        except BaseException:
            self.broken = True
            raise

    def reap(self):
        """Explicit fault recovery: kill only our child if still alive, then
        confirm termination and discard the failed pipe. No guest work replay."""
        if self.closed:
            return
        if self.process.poll() is None:
            self.process.kill()
        self.process.wait(timeout=5)
        self.close_pipes()
        self.inflight = False

class Supervisor:
    def __init__(self, library, executable):
        self.lib = C.CDLL(str(library))
        self.exe = Path(executable).resolve()
        self.pending = self.worker = self.ticket = None
        self.create_count = self.destroy_count = self.graceful_count = self.recovery_count = 0
        self.failure = None
        P = C.POINTER(Ticket)
        signatures = {
            "new": ([Check,Create,Destroy,Check], C.c_void_p),
            "launch": ([C.c_void_p,C.c_void_p,P], C.c_int),
            "stop": ([C.c_void_p,P], C.c_int),
            "ack": ([C.c_void_p,P,C.c_uint], C.c_int),
            "fail": ([C.c_void_p,P], C.c_int),
            "finish": ([C.c_void_p,P], C.c_int),
            "accepts": ([C.c_void_p,P], C.c_int),
            "phase": ([C.c_void_p], C.c_int),
            "free": ([C.c_void_p], C.c_int),
        }
        for name,(args,result) in signatures.items():
            f = getattr(self.lib, "mg_session_" + name)
            f.argtypes, f.restype = args,result
        # Keep callbacks alive until the binding is freed.
        self.callbacks = (Check(self._preflight), Create(self._create),
                          Destroy(self._destroy), Check(self._reset))
        self.binding = self.lib.mg_session_new(*self.callbacks)
        if not self.binding:
            raise MemoryError("Session binding")

    def _preflight(self, _):
        try:
            return int(valid_resource(self.pending))
        except BaseException as e:
            self.failure = e
            return 0

    def _create(self, _):
        try:
            if self.worker is not None or not valid_resource(self.pending):
                return None
            self.worker = ProcessWorker(self.exe,self.pending)
            self.create_count += 1
            return 1  # opaque non-null session handle; never dereferenced by C
        except BaseException as e:
            self.failure = e
            return None

    def _destroy(self, _):
        # The host has already closed the process and pipe before drain proofs.
        # If a programming error violates that precondition, reset fails closed.
        if self.worker is not None and self.worker.closed:
            self.worker = None
            self.destroy_count += 1
        else:
            self.failure = RuntimeError("Destroy without confirmed process exit")

    def _reset(self, _):
        return int(self.worker is None)

    @property
    def phase(self):
        return self.lib.mg_session_phase(self.binding)

    def accepts(self, ticket):
        return bool(self.binding and ticket is not None and
                    self.lib.mg_session_accepts(self.binding,C.byref(ticket)))

    def ack(self, ticket, barrier):
        return bool(self.lib.mg_session_ack(self.binding,C.byref(ticket),barrier))

    def _drain(self, ticket, recover=False):
        w = self.worker
        # Headless synchronous host: no HID/feedback, GPU submission, audio
        # output or asynchronous frame consumer exists. No next STEP is issued.
        # The process must actually exit and its stream close before asserting
        # producer-stop and payload-drain proofs.
        try:
            if w is not None:
                if w.inflight:
                    raise RuntimeError("Worker still processing a command")
                if recover:
                    w.reap()
                    self.recovery_count += 1
                else:
                    w.quit()
                    self.graceful_count += 1
                if not w.closed or w.process.poll() is None:
                    raise RuntimeError("Worker still live")
            for barrier in (INPUT_SAFE,PRODUCERS_STOPPED,AUDIO_DRAINED,VIDEO_DRAINED):
                if not self.ack(ticket,barrier):
                    raise RuntimeError("Session rejected drain proof")
            return True
        except BaseException as e:
            self.failure = e
            self.lib.mg_session_fail(self.binding,C.byref(ticket))
            return False

    def launch(self, resource):
        self.pending = resource
        t = Ticket()
        try:
            if not self.lib.mg_session_launch(self.binding,C.c_void_p(1),C.byref(t)):
                return False
            self.ticket = t
            if self.phase == DRAINING and not self._drain(t):
                return False
            return self.lib.mg_session_finish(self.binding,C.byref(t)) == STARTED
        finally:
            self.pending = None

    def step(self,ticket,p1=0,p2=0,frames=1):
        if not self.accepts(ticket) or self.worker is None:
            raise RuntimeError("Stale or non-running session ticket")
        return self.worker.step(p1,p2,frames)

    def stop(self):
        if self.phase == IDLE:
            return True
        recover = self.phase == BLOCKED
        t = Ticket()
        if not self.lib.mg_session_stop(self.binding,C.byref(t)):
            return False
        self.ticket = t
        return (self._drain(t,recover) and
                self.lib.mg_session_finish(self.binding,C.byref(t)) == STOPPED)

    def close(self):
        if not self.binding:
            return
        if not self.stop() and not (self.phase == BLOCKED and self.stop()):
            raise RuntimeError("Session remains blocked; no unsafe destruction")
        if not self.lib.mg_session_free(self.binding):
            raise RuntimeError("Session not cleanly idle")
        self.binding = None
