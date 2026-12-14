#!/usr/bin/env python3
"""MG-02 private diagnostic client. No GUI, no game data in source."""
import argparse
import hashlib
import os
import select
import subprocess
import tempfile
import time
from pathlib import Path

class Worker:
    def __init__(self, executable, adf, timing="pal", timeout=10.0):
        self.timeout = timeout
        self.buffer = bytearray()
        self.process = subprocess.Popen([str(executable), "--" + timing, str(adf)],
                                        stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                        stderr=subprocess.DEVNULL, bufsize=0)
        try:
            if self.line() != b"READY 1 320 200 48000":
                raise RuntimeError("Worker rejected resources or protocol")
        except BaseException:
            self.close()
            raise

    def fill(self, deadline):
        remaining = deadline - time.monotonic()
        fd = self.process.stdout.fileno()
        if remaining <= 0 or not select.select([fd], [], [], remaining)[0]:
            raise TimeoutError("Worker response timed out")
        chunk = os.read(fd, 65536)
        if not chunk:
            raise EOFError("Worker closed its protocol stream")
        self.buffer.extend(chunk)

    def line(self):
        deadline = time.monotonic() + self.timeout
        while True:
            pos = self.buffer.find(b"\n")
            if pos >= 0:
                if pos > 127:
                    raise RuntimeError("Header too long")
                result = bytes(self.buffer[:pos])
                del self.buffer[:pos+1]
                return result
            if len(self.buffer) > 127:
                raise RuntimeError("Header too long")
            self.fill(deadline)

    def payload(self, size):
        deadline = time.monotonic() + self.timeout
        while len(self.buffer) < size:
            self.fill(deadline)
        result = bytes(self.buffer[:size])
        del self.buffer[:size]
        return result

    def send(self, command):
        self.process.stdin.write(command)
        self.process.stdin.flush()

    def step(self, p1=0, p2=0, frames=1):
        if not all(type(v) is int for v in (p1,p2,frames)) or not (0 <= p1 <= 31 and 0 <= p2 <= 31 and 1 <= frames <= 8):
            raise ValueError("Invalid input or frame budget")
        self.send(f"STEP {p1} {p2} {frames}\n".encode("ascii"))
        fields = self.line().split()
        if len(fields) != 7 or fields[0] != b"FRAME":
            raise RuntimeError("Guest fault or invalid reply")
        rc, frame, steps, cycles, rgba_n, pcm_n = map(int, fields[1:])
        if rc not in (0,1) or min(frame,steps,cycles) < 0 or rgba_n not in (0,256000) or not 0 <= pcm_n <= 16384:
            raise RuntimeError("Invalid payload bounds")
        return (rc,frame,steps,cycles), self.payload(rgba_n), self.payload(pcm_n*4)

    def close(self):
        p = self.process
        try:
            if p.poll() is None:
                try:
                    self.send(b"QUIT\n")
                    if self.line() != b"BYE":
                        raise RuntimeError("Invalid shutdown")
                    p.wait(timeout=2)
                except (OSError, EOFError, TimeoutError, RuntimeError, subprocess.TimeoutExpired):
                    if p.poll() is None:
                        p.kill()
                    p.wait(timeout=2)
        finally:
            p.stdin.close()
            p.stdout.close()

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()

def trace(exe, adf, batches):
    digest = hashlib.sha256()
    previous = (0,0,0)
    video = audio = 0
    with Worker(exe, adf) as w:
        for i in range(batches):
            # Scripted fire pulses; no human gameplay claimed.
            meta, rgba, pcm = w.step(16 if 50 <= i < 53 else 0, 0, 8)
            rc, frame, steps, cycles = meta
            now = (frame,steps,cycles)
            if any(a < b for a,b in zip(now,previous)):
                raise AssertionError("Guest counters went backwards")
            previous = now
            digest.update(repr(meta).encode("ascii") + b"\0")
            digest.update(len(rgba).to_bytes(4,"little") + rgba)
            digest.update(len(pcm).to_bytes(4,"little") + pcm)
            video += bool(rgba)
            audio += len(pcm)//4
    return previous, video, audio, digest.hexdigest()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("worker", type=Path)
    parser.add_argument("adf", type=Path)
    parser.add_argument("--batches", type=int, default=160)
    args = parser.parse_args()
    if not 1 <= args.batches <= 2000:
        parser.error("batches must be 1..2000")
    exe = args.worker.resolve()
    # Invalid resource must never start a guest.
    with tempfile.TemporaryDirectory() as td:
        bad = Path(td)/"invalid.adf"
        bad.write_bytes(b"invalid")
        try:
            with Worker(exe,bad):
                raise AssertionError("Accepted invalid resource")
        except RuntimeError as err:
            if str(err) != "Worker rejected resources or protocol":
                raise
    # Malformed command must fail closed in a separate process.
    with Worker(exe,args.adf) as w:
        w.send(b"STEP 32 0 1\n")
        if w.line() != b"ERR COMMAND 2" or w.process.wait(timeout=2) == 0:
            raise AssertionError("Malformed command was not rejected")
    first = trace(exe,args.adf,args.batches)
    second = trace(exe,args.adf,args.batches)
    if first != second:
        raise AssertionError("Fresh process replay diverged")
    if first[1] == 0 or first[2] == 0:
        raise AssertionError("No valid video or PCM observed; increase batches")
    print("MG-02 PASS: invalid resource, malformed input, two independent identical PAL traces")
    print(f"frames={first[0][0]} steps={first[0][1]} cycles={first[0][2]} video_batches={first[1]} pcm_frames={first[2]} digest={first[3]}")

if __name__ == "__main__":
    main()
