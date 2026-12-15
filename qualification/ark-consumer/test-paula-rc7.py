#!/usr/bin/env python3
"""Check the RC7 runner with synthetic lines. No device or disk image."""
import contextlib
import io
from pathlib import Path
import runpy
import subprocess
from unittest.mock import patch


def main():
    run = runpy.run_path(str(Path(__file__).with_name("check-paula-rc7.py")))["run"]
    checks = 0
    with contextlib.redirect_stdout(io.StringIO()):
        for mode in ("studio", "spatial"):
            for race in (False, True):
                markers = ["AUDIO_BACKEND ARK Original", "AUDIO_GUI_SMOKE frame=1",
                           "AUDIO_BUFFER_PASS profile=lowLatency target=1",
                           "AUDIO_AV_PASS retired=1", "PASS: actual game"]
                if mode == "studio":
                    markers.extend(["AUDIO_ROUTE_PASS a", "AUDIO_STUDIO_PASS b"])
                else:
                    markers.append("AUDIO_SPATIAL_PASS c")
                if race:
                    markers.extend(["REALTIME_RACE inputs=31", "REALTIME_DISPLAY samples=11"])
                for omitted in range(-1, len(markers)):
                    text = "\n".join(s for i, s in enumerate(markers) if i != omitted)
                    for code in (0, 5, 8):
                        result = subprocess.CompletedProcess([], code, stdout=text)
                        with patch("subprocess.run", return_value=result) as invoke:
                            ok = run("Preview", "media", mode, "lowLatency", "ntsc-force", race)
                            if ok != (omitted == -1 and code == 0):
                                raise AssertionError((mode, race, omitted, code))
                            command = invoke.call_args.args[0]
                            if "--" + mode + "-audio-smoke-test" not in command:
                                raise AssertionError("Missing muted qualification flag")
                            if ("--realtime-race-test" in command) != race:
                                raise AssertionError("Wrong race fixture")
                            checks += 1
        with patch("subprocess.run", return_value=subprocess.CompletedProcess([], 0, stdout="")) as invoke:
            run("Preview", "media", "spatial", "lowLatency", "pal", True, evidence=True)
            assert "--paula-race-evidence" in invoke.call_args.args[0]
            assert invoke.call_args.kwargs["env"]["LOTUS_D7_PACING"] == "1"
            checks += 2
        with patch("subprocess.run", side_effect=subprocess.TimeoutExpired("Preview", 1)):
            if run("Preview", "media", "studio", "classic", "pal"):
                raise AssertionError("Timeout accepted")
            checks += 1
    print(f"PASS RC7 runner, {checks} synthetic marker and exit checks")


if __name__ == "__main__":
    main()
