#!/usr/bin/env python3
"""Actual worker restart qualification, not an actual multi-title GUI test."""
import argparse
import hashlib
from pathlib import Path
import tempfile
import time

from worker_session import (Supervisor,Resource,IDLE,RUNNING,BLOCKED,
                            INPUT_SAFE,valid_resource)

def check(ok,why):
    if not ok:
        raise AssertionError(why)

def trace(host,ticket,batches):
    h = hashlib.sha256()
    video = audio = 0
    inputs = [0,0]
    for i in range(batches):
        p1 = 16 if 50 <= i < 53 else 1 if 90 <= i < 93 else 0
        p2 = 16 if 82 <= i < 85 else 2 if 110 <= i < 113 else 0
        inputs[0] |= p1
        inputs[1] |= p2
        meta,rgba,pcm = host.step(ticket,p1,p2,8)
        h.update(repr(meta).encode("ascii") + b"\0")
        h.update(len(rgba).to_bytes(4,"little") + rgba)
        h.update(len(pcm).to_bytes(4,"little") + pcm)
        video += bool(rgba)
        audio += len(pcm)//4
    check(video and audio and all(inputs),"Expected video/audio and both digital input ports")
    return meta[1:], video, audio, h.hexdigest(), tuple(inputs)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("binding",type=Path)
    p.add_argument("worker",type=Path)
    p.add_argument("adf",type=Path)
    p.add_argument("--batches",type=int,default=160)
    a = p.parse_args()
    if not 120 <= a.batches <= 2000:
        p.error("batches must be 120..2000")
    # Resolve explicitly selected local resource, then reject nonregular or
    # changed resources at each preflight and again in the actual game core.
    path = a.adf.resolve()
    check(valid_resource(Resource(path,"pal")),"Private fixture is not the expected edition")
    host = Supervisor(a.binding.resolve(),a.worker.resolve())
    history = {}
    previous = None
    try:
        for i,mode in enumerate(("pal","ntsc","pal","ntsc")):
            check(host.launch(Resource(path,mode)),f"Launch {mode}: {host.failure}")
            t = host.ticket
            if previous is not None:
                check(not host.accepts(previous),"Old generation accepted")
                check(not host.ack(previous,INPUT_SAFE),"Stale drain proof accepted")
                try:
                    host.step(previous,0,0,1)
                except RuntimeError as err:
                    check("Stale" in str(err),"Unexpected stale-ticket result")
                else:
                    raise AssertionError("Stale STEP executed")
            if i == 0:
                pid = host.worker.process.pid
                with tempfile.TemporaryDirectory() as td:
                    bad = Path(td)/"invalid.adf"
                    bad.write_bytes(b"invalid")
                    check(not host.launch(Resource(bad,"pal")),"Invalid fixture accepted")
                check(host.phase == RUNNING and host.accepts(t) and
                      host.worker.process.pid == pid,"Failed preflight disturbed active session")
            result = trace(host,t,a.batches)
            if mode in history:
                check(history[mode] == result,f"{mode} replay diverged")
            else:
                history[mode] = result
            print(f"PASS {mode} run {i+1}: fields={result[0][0]} steps={result[0][1]} cycles={result[0][2]} video_batches={result[1]} pcm_frames={result[2]} both_input_ports={result[4]}",flush=True)
            previous = t
        check(host.graceful_count == 3,"Expected three clean inter-session exits")
        # Fault injection uses the real worker's existing malformed command
        # guard. Its failed exit is not accepted as a normal drain.
        w = host.worker
        w.send(b"STEP 32 0 1\n")
        check(w.line(time.monotonic()+5) == b"ERR COMMAND 2","Malformed command not rejected")
        check(w.process.wait(timeout=5) != 0,"Worker did not report fault")
        w.broken = True
        check(not host.launch(Resource(path,"pal")) and host.phase == BLOCKED,
              "Faulted worker accepted as a clean transition")
        check(not host.accepts(previous),"Failed transition left stale token active")
        check(host.stop() and host.phase == IDLE,"Explicit process reap recovery failed")
        check(host.launch(Resource(path,"pal")),"Fresh launch after recovery failed")
        meta,_,pcm = host.step(host.ticket,0,0,8)
        check(meta[1] > 0 and pcm,"Recovered worker did not run")
        check(host.stop() and host.phase == IDLE,"Final clean stop failed")
        check(host.create_count == host.destroy_count == 5,"Unbalanced actual process lifetimes")
        check(host.graceful_count == 4 and host.recovery_count == 1,"Unexpected stop proofs")
        print("PASS: ARK Session Engine actual worker host — four reproducible PAL/NTSC sessions, five balanced child lifetimes, failed preflight preserves game, stale tickets rejected, explicit fault/reap/relaunch",flush=True)
    finally:
        host.close()

if __name__ == "__main__":
    main()
