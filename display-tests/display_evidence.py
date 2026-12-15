"""Validate D13 post-pause presentation evidence independently of the D12 workload."""
import math
import re


def record(lines, prefix):
    matches = [line for line in lines if line.startswith(prefix + " ")]
    if len(matches) != 1:
        raise ValueError(prefix)
    pairs = [part.split("=", 1) for part in matches[0].split()[1:]]
    values = dict(pairs)
    if len(values) != len(pairs):
        raise ValueError(prefix)
    return values


def assess(lines, cpu, fps, *, timing="enhanced", end=1120):
    """Report separate failure reasons. The caller must also check exit and path."""
    failures = []
    try:
        w = record(lines, "D13_WINDOW")
        g = record(lines, "D13_GATES")
        r = record(lines, "REALTIME_DISPLAY")
        a = record(lines, "AUDIO_GUI_SMOKE")
        mode, = [line for line in lines if line.startswith("D12_RUNTIME ")]
        size = re.search(r"\| drawable ([1-9]\d*x[1-9]\d*) \|", mode)
        if not size:
            raise ValueError("drawable")
        if (w["start"], w["end"], a["frame"], a["pause"]) != ("800", str(end), str(end), "true"):
            failures.append("field-window")
        if g["engine"] != cpu or a["engine"] != cpu:
            failures.append("cpu")
        if g["audioOK"] != "true" or any(a[key] != "0" for key in ("errors", "coreDrops", "rejected")):
            failures.append("audio-or-render")
        if r["timing"] != timing or float(r["target"]) != fps or r["overlay"] != "true":
            failures.append("settings")
        fields, render, nominal = float(r["fields"]), float(r["render"]), float(g["nominal"])
        if not (g["rateOK"] == "true" and int(g["recent"]) >= 3 and
                abs(nominal - (60 if timing == "ntsc" else 50)) < 1 and abs(fields - nominal) < 3 and 5 < render <= fps + 5):
            failures.append("cadence")
        if (w["stable"] != "true" or w["resized"] != "false" or "| visible true |" not in mode
                or any(w[key] != "0" for key in ("hidden", "hiddenSamples", "changes", "resets", "screens"))):
            failures.append("window")
        n, callbacks, valid, zero, invalid, missing, intervals, visible, focused = (
            int(w[k]) for k in ("submitted", "callbacks", "valid", "zero", "invalid",
                                "unobserved", "intervals", "visible", "focused"))
        # Visibility accumulates across resets. D7 callbacks cover the last generation only.
        hidden, resets = int(w["hidden"]), int(w["resets"])
        totals_ok = visible + hidden >= n if resets else visible + hidden == n
        if not (0 <= focused <= visible and totals_ok and
                min(hidden, resets, zero, invalid, missing, valid) >= 0 and
                callbacks == valid + zero + invalid and n == callbacks + missing and
                intervals == max(0, valid - 1)):
            failures.append("counters")
        if not (w["coverageOK"] == "true" and n >= 150 and intervals >= 149 and
                valid * 100 >= 95 * n and visible == n and resets == 0):
            failures.append("coverage")
        else:
            p50, p95 = float(w["p50ms"]), float(w["p95ms"])
            if not (0 < p50 <= p95 and math.isfinite(p95)):
                failures.append("intervals")
        return failures, size.group(1)
    except (ValueError, KeyError, OverflowError):
        return failures + ["malformed-or-missing"], None
