"""Audit local --full-race --fps-trace logs without exporting private data."""
import argparse
from pathlib import Path


def check(lines):
    def records(tag):
        return [dict(item.split("=", 1) for item in line.split()[1:] if "=" in item)
                for line in lines if line.startswith(tag + " ")]

    def require(ok, message):
        if not ok:
            raise ValueError(message)

    def one(tag):
        rows = records(tag)
        require(len(rows) == 1, "expected one " + tag)
        return rows[0]

    display, race = one("REALTIME_DISPLAY"), one("REALTIME_RACE")
    audio, av = one("AUDIO_GUI_SMOKE"), one("AUDIO_AV_PASS")
    mode = race["timing"]
    fields, valid, retired, nominal = {
        "pal": (7800, 5964, 113972456, 7093790/141648),
        "ntsc": (9000, 6912, 108638533, 7159090/119210),
    }[mode]
    require(display["timing"] == mode and audio["engine"] == "faithful", "wrong engine or timing")
    require(int(audio["frame"]) == fields and int(av["packets"]) == fields
            and int(race["valid"]) == valid and int(audio["neoRetired"]) == retired
            and race["inputs"] == "31", "diverged from full headless reference")
    require(audio["pause"] == "true" and int(audio["nonzero"]) > 0
            and audio["pcm"] == audio["scheduled"] == av["pcm"]
            and int(av["completed"]) + int(av["discarded"]) == int(av["pcm"])
            and all(int(audio[k]) == 0 for k in ("errors", "coreDrops", "rejected"))
            and all(int(av[k]) == 0 for k in ("faults", "pending", "maxSampleError")),
            "audio or presentation failure")

    samples = [(float(r["time"]), int(r["field"]), int(r["rendered"])) for r in records("NEO_FPS")]
    require(len(samples) >= 3 and samples[0][1] <= 120 and samples[-1][1] >= fields-120,
            "incomplete field trace")
    require(all(b[0] > a[0] and b[1] >= a[1] and b[2] >= a[2]
                for a, b in zip(samples, samples[1:])), "counter regression")

    def report(label, rows):
        require(len(rows) >= 3, "missing " + label)
        a, b = rows[0], rows[-1]
        seconds = b[0] - a[0]
        hz, fps = (b[1]-a[1])/seconds, (b[2]-a[2])/seconds
        slow = sum((y[1]-x[1])/(y[0]-x[0]) < nominal-3 for x, y in zip(rows, rows[1:]))
        print(f"{mode} {label} fields={a[1]}..{b[1]} seconds={seconds:.2f} "
              f"guest={hz:.2f}Hz rendered={fps:.2f}fps below_band={slow}/{len(rows)-1}")
        return abs(hz-nominal) < 3 and 5 < fps <= float(display["target"])+5

    overall = report("trace", samples)
    # From the first acceleration through the last timed segment before fade.
    start = int(audio["gamePrompt"]) + (1250 if mode == "ntsc" else 1278)
    timed = report("race", [s for s in samples if start <= s[1] <= (6000 if mode == "ntsc" else 5700)])
    require(one("REALTIME_GATE")["passed"] == "true" and overall and timed,
            "cadence outside tolerance")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logs", nargs="+", type=Path)
    failures = 0
    for log in parser.parse_args().logs:
        try:
            check(log.read_text().splitlines())
        except (ValueError, KeyError) as error:
            print(f"FAIL {log.name}: {error}")
            failures += 1
    raise SystemExit(bool(failures))
