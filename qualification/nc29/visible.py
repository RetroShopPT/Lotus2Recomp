"""One local, visible comparison of the two previously signed app bundles."""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import time

sys.dont_write_bytecode=True
from analyse import windowed


def available():
    raw=subprocess.check_output(["/usr/sbin/ioreg","-a","-n","Root","-d1"],timeout=10)
    root=plistlib.loads(raw)
    if isinstance(root,list):
        root=root[0]
    return (root.get("IOConsoleLocked") is False
            and os.stat("/dev/console").st_uid==os.getuid()
            and any(s.get("kCGSSessionUserIDKey")==os.getuid()
                    and s.get("kCGSSessionOnConsoleKey") is True
                    and not s.get("CGSSessionScreenIsLocked",False)
                    for s in root.get("IOConsoleUsers",[])))


def update(path,data):
    temp=path.with_suffix(".tmp")
    data["updated"]=int(time.time())
    temp.write_text(json.dumps(data,indent=2)+"\n")
    temp.replace(path)


def idle_percent():
    # Ignore top's initial, cumulative sample. Never poll top during a stage.
    raw=subprocess.check_output(["/usr/bin/top","-l","2","-s","1","-n","0"],
                                env=dict(os.environ,LC_ALL="C"),text=True,timeout=12)
    values=re.findall(r"^CPU usage:.*?([0-9.]+)%\s+idle",raw,re.MULTILINE)
    if len(values)!=2 or not 0<=float(values[-1])<=100:
        raise ValueError("Missing or invalid CPU idle sample")
    return float(values[-1])


def can_start(min_idle):
    if not available():
        return False
    if not min_idle:
        return True
    idle=idle_percent()
    print("Preflight CPU idle %.2f%%"%idle,flush=True)
    return idle>=min_idle and available()


def run(directory,disk,watch,min_idle=0):
    state=directory/"visible.json"
    with (directory/"session.lock").open("a") as lock:
        try:
            fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        except BlockingIOError:
            print("Already waiting or running")
            return
        data=json.loads(state.read_text()) if state.exists() else {"results":{}}
        if data.get("state") in ("finished","stopped","error"):
            print(data["state"])
            return
        if data.get("state")=="running":
            data.update(state="stopped",reason="Interrupted launch. Inspect the local log.")
            update(state,data)
            return
        manifest=json.loads((directory/"packages.json").read_text())
        try:
            for v in ("28","29"):
                if v in data["results"]:
                    continue
                data.update(state="waiting",version=v)
                update(state,data)
                while True:
                    if can_start(min_idle):
                        time.sleep(8)
                        if can_start(min_idle):
                            break
                    if not watch:
                        print("Waiting for console or CPU headroom")
                        return
                    time.sleep(30)
                app=directory/("pkg"+v)/"Ultimate Lotus 2 Faithful.app"
                exe=app/"Contents/MacOS/InteractivePreview"
                if not disk.is_file() or hashlib.sha256(exe.read_bytes()).hexdigest()!=manifest[v]:
                    raise RuntimeError("Missing disk or modified test bundle")
                subprocess.run(["/usr/bin/codesign","--verify","--deep","--strict",app],check=True)
                log=directory/("visible"+v+".log")
                data.update(state="running",version=v)
                update(state,data)
                with log.open("xb") as stream:
                    proc=subprocess.run(["/usr/bin/caffeinate","-di",exe,
                        "--realtime-race-test","--finish-stage","--cpu-faithful","--pal","--windowed",
                        "--fps-trace","--max-performance","--display-low-latency","--display-reuse",
                        "--fps=60","--no-smooth-motion","--no-promotion-enhanced",disk],
                        stdout=stream,stderr=subprocess.STDOUT)
                if proc.returncode not in (0,8) or "STAGE_RESULT " not in log.read_text():
                    data.update(state="stopped",reason="User closed window or incomplete race",code=proc.returncode)
                    update(state,data)
                    return
                result=windowed(log,v)
                result["exit"]=proc.returncode
                data["results"][v]=result
                data["state"]="between"
                update(state,data)
            data["state"]="finished"
            update(state,data)
        except Exception as exc:
            data.update(state="error",reason=type(exc).__name__+": "+str(exc)[:180])
            update(state,data)
            raise


if __name__=="__main__":
    os.umask(0o077)
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check",action="store_true")
    parser.add_argument("--watch",action="store_true")
    parser.add_argument("--min-idle",type=int,default=0,metavar="PERCENT",
                        help="minimum CPU idle percentage before each stage, 0 disables sampling")
    parser.add_argument("--directory",type=Path)
    parser.add_argument("--disk",type=Path)
    args=parser.parse_args()
    if not 0<=args.min_idle<=100:
        parser.error("--min-idle must be in [0,100]")
    if args.check:
        print("available",can_start(args.min_idle))
    elif args.disk is None or args.directory is None:
        parser.error("--directory and --disk are required")
    else:
        run(args.directory,args.disk,args.watch,args.min_idle)
