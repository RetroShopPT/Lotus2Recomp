"""Audit one completed windowed PAL pair from private local logs, without launching either build."""
import argparse
import json
import math
from pathlib import Path

from analyse import START, END, records, require, stats, windowed


def breakdown(lines, presentation_ok):
    """Split the slowest observed sample at its own boundaries, never at separate maxima."""
    flow = {int(r["field"]): r for r in records(lines, "NC_FLOW")}
    draws = {int(r["field"]): r for r in records(lines, "NC_DRAW")}
    peaks = {}
    for row in records(lines, "NC_PRESENT"):
        field = int(row["field"])
        if not START <= field <= END:
            continue
        require(field in flow, "missing worker sample")
        item = flow[field]
        port, submit, end = (float(row[k]) for k in ("port", "submit", "end"))
        ready, accepted = (float(item[k]) for k in ("ready", "accepted"))
        require(0 < port == float(item["port"]) <= ready <= accepted <= submit
                and math.isfinite(submit), "mismatched field clocks")
        parts = {"worker": ready-port, "main_handoff": accepted-ready}
        if draws:
            require(field in draws, "missing draw sample")
            begin, acquired, returned = (float(draws[field][k])
                                         for k in ("begin", "acquired", "submitted"))
            require(accepted <= begin <= acquired <= submit <= returned
                    and math.isfinite(returned), "mismatched draw clocks")
            parts.update(accepted_to_draw=begin-accepted, drawable_acquire=acquired-begin,
                         acquired_to_preencode=submit-acquired)
            # The CPU can return after presentation. Do not add encoding
            # time to the overlapping pre-encode to presentation span.
        else:
            parts["accepted_to_preencode"] = submit-accepted
        for name, stop in (("preencode", submit), ("presentation", end)):
            if name == "presentation":
                if not presentation_ok or not math.isfinite(end) or end < submit:
                    continue
                parts["preencode_to_present"] = end-submit
            if name not in peaks or stop-port > peaks[name]["total"]:
                peaks[name] = dict(parts, total=stop-port)
    require("preencode" in peaks and (not presentation_ok or "presentation" in peaks),
            "missing peak sample")
    return {name: {k: round(v*1000, 4) for k, v in spans.items()}
            for name, spans in peaks.items()}


def stall_stats(lines):
    """Partition consecutive input samples after windowed() validates the clocks."""
    flow = [(float(r["queued"]), float(r["port"]), float(r["ready"]), float(r["accepted"]))
            for r in records(lines, "NC_FLOW") if START <= int(r["field"]) <= END]
    draws = [(float(r["begin"]), float(r["acquired"])) for r in records(lines, "NC_DRAW")
             if START <= int(r["field"]) <= END]
    # Each input interval ends at the next input. The first dispatch and
    # last worker fall outside this interval. Draws can overlap any part.
    totals = [0.0] * 4
    longest = [0] * 4
    gaps, waits = [], []
    for (_, port, ready, accepted), (queued, following, _, _) in zip(flow, flow[1:]):
        parts = (ready-port, accepted-ready, queued-accepted, following-queued)
        require(min(parts) >= 0, "backwards packet clock")
        gaps.append((following-port)*1000)
        totals = [a+b for a, b in zip(totals, parts)]
        if gaps[-1] > 50:
            longest[parts.index(max(parts))] += 1
        if queued-accepted > .050:
            waits.append((accepted, queued))
    labels = ("worker", "main_handoff", "between_packets", "dispatch_to_port")
    result = {"port_interval_ms": stats(gaps),
              "seconds": dict(zip(labels, (round(t, 4) for t in totals))),
              "over_50ms": sum(longest), "over_100ms": sum(g > 100 for g in gaps),
              "longest_part_over_50ms": dict(zip(labels, longest)),
              "long_waits": len(waits),
              "long_wait_seconds": round(sum(b-a for a, b in waits), 4)}
    if draws:
        # Both sets of spans are ordered and disjoint within each set.
        # Intersect them on the same clock, without pairing unrelated maxima.
        i = j = 0
        overlap = 0.0
        while i < len(waits) and j < len(draws):
            a, b = waits[i]
            start, end = draws[j]
            overlap += max(0.0, min(b, end)-max(a, start))
            if b <= end:
                i += 1
            else:
                j += 1
        result["long_wait_acquire_seconds"] = round(overlap, 4)
        result["acquisitions_over_50ms"] = sum(b-a > .050 for a, b in draws)
    return result


def audit(directory):
    session = json.loads((directory / "visible.json").read_text())
    require(session["state"] == "finished", "pair is not finished")
    report = {}
    for version in ("28", "29"):
        stored = session["results"][version]
        require(stored["version"] == version and stored["exit"] in (0, 8), "unexpected run")
        log = directory / ("visible" + version + ".log")
        row = windowed(log, version)
        for key in ("first", "last", "guest_hz", "render_fps", "cadence_passed",
                    "valid_presentations", "below_50_fps", "fps_intervals", "flow_ms"):
            require(row[key] == stored[key], "session and log disagree on " + key)
        require(stored["exit"] != 8 or not row["cadence_passed"], "inconsistent exit")
        lines = log.read_text().splitlines()
        row["peak_ms"] = breakdown(lines, row["port_to_present_ms"] is not None)
        row["stalls"] = stall_stats(lines)
        report[version] = row
    a, b = report["28"], report["29"]
    latency = None
    if all(r["port_to_present_ms"] is not None for r in (a, b)):
        latency = {k: round(b["port_to_present_ms"][k]-a["port_to_present_ms"][k], 4)
                   for k in ("p50", "p95", "p99", "max")}
    return {"runs": report, "both_cadences_passed": a["cadence_passed"] and b["cadence_passed"],
            "observed_fps_difference": round(b["render_fps"]-a["render_fps"], 4),
            "presentation_difference_ms": latency}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    result = audit(parser.parse_args().directory)
    print(json.dumps(result, indent=2, allow_nan=False))
    if not result["both_cadences_passed"]:
        raise SystemExit(8)
    if result["presentation_difference_ms"] is None:
        raise SystemExit(9)
