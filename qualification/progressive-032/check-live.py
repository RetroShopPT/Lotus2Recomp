#!/usr/bin/env python3
"""Exercise real-time rendering and verify RC7 retirement with muted private inputs."""
import pathlib
import re
import subprocess
import sys

if len(sys.argv) < 4 or sys.argv[4:] not in ([], ["--models"], ["--models", "--background"]):
    sys.exit("Usage: check-live.py app disk output [--models [--background]]")
app, disk, out = map(pathlib.Path, sys.argv[1:4])
bin_path = app / "Contents/MacOS/InteractivePreview"
out.mkdir(parents=True, exist_ok=True)
cases = {
    "pal": ["--pal", "--realtime-display-test"],
    "pal-motion": ["--pal", "--realtime-display-test", "--smooth-motion"],
    "ntsc-studio": ["--ntsc-force", "--studio-audio-smoke-test", "--buffer=lowLatency"],
    "pal-race": ["--pal", "--realtime-race-test", "--spatial-audio-smoke-test"],
}

if "--models" in sys.argv[4:]:
    cases = {
        "pal-68010": ["--pal", "--studio-audio-smoke-test", "--cpu-68010", "--buffer=classic"],
        "ntsc-68020": ["--ntsc-force", "--studio-audio-smoke-test", "--cpu-68020", "--buffer=classic"],
    }

def values(log, name):
    line = next(s for s in log.splitlines() if s.startswith(name+" "))
    return dict(re.findall(r"(\w+)=(\S+)", line))

def check(name, options):
    print("BEGIN", name, flush=True)
    cmd = [str(bin_path), "--windowed", "--max-performance", *options, str(disk)]
    if "--background" in sys.argv[4:]:
        assert app.resolve() == pathlib.Path("build/Release032/Ultimate Lotus 2.app").resolve()
        cmd = ["build/background-audio", "--max-performance", *options, str(disk)]
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       text=True, errors="replace", timeout=240)
    log = p.stdout
    (out / (name+".log")).write_text(log)
    for line in log.splitlines():
        if line.startswith(("REALTIME_", "AUDIO_AV_", "D10_RUNTIME", "D12_RUNTIME", "AUDIO_BUFFER_PASS")):
            print(line, flush=True)
    assert p.returncode == 0, f"process exit {p.returncode}"
    assert "MAX_PERFORMANCE" in log and "adaptiveQueue=true protection=true" in log
    assert "PASS: actual game pause overlay" in log, "Incomplete run, no pause and resume marker"
    audio = values(log, "AUDIO_GUI_SMOKE")
    clock = values(log, "AUDIO_AV_PASS")
    engine = next((flag[6:] for flag in options if flag.startswith("--cpu-")), "t3")
    assert audio["engine"] == engine and (int(audio["neoRetired"]) > 0) == (engine == "t3")
    if engine != "t3":
        assert "MUSASHI_MODEL "+engine in log
    assert audio["pause"] == "true"
    assert all(int(audio[x]) == 0 for x in ("errors", "coreDrops", "rejected"))
    assert all(int(clock[x]) == 0 for x in ("faults", "maxSampleError", "pending"))
    assert int(clock["packets"]) > 0 and clock["resumes"] == clock["retired"] == "1"
    assert int(clock["pcm"]) == int(audio["scheduled"]) == int(clock["completed"]) + int(clock["discarded"])
    if "--studio-audio-smoke-test" in options:
        assert "AUDIO_STUDIO_PASS" in log and "AUDIO_ROUTE_PASS" in log
        profile = next(option.split("=")[1] for option in options if option.startswith("--buffer="))
        assert "AUDIO_BUFFER_PASS profile="+profile+" " in log
    else:
        assert "REALTIME_GATE passed=true" in log
        display = values(log, "REALTIME_DISPLAY")
        assert display["timing"] == "pal"
        if name == "pal-race":
            assert "AUDIO_SPATIAL_PASS renderer=HRTF HQ raw4Aligned=1 muted=1" in log
            assert int(values(log, "REALTIME_RACE")["inputs"]) == 31
        if name == "pal-motion":
            assert int(display["motionPairs"]) > 0
    print("PASS", name, flush=True)

failed = []
for name, options in cases.items():
    try:
        check(name, options)
    except (AssertionError, KeyError, ValueError, StopIteration, subprocess.TimeoutExpired) as error:
        print("FAIL", name, repr(error), flush=True)
        failed.append(name)
sys.exit(1 if failed else 0)
