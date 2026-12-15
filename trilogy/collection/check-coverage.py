#!/usr/bin/env python3
"""Check the scripted PAL raster regression independently of display visibility."""
import argparse
from pathlib import Path
import re


def check(text, layout, require_visible=False):
    def numbers(pattern):
        hits = re.findall("^" + pattern, text, re.MULTILINE)
        if len(hits) != 1:
            raise ValueError(f"{layout}: missing or repeated {pattern.split(':')[0]}")
        return tuple(map(int, hits[0]))

    if text.splitlines().count("Testing Portuguese pause overlay in " + layout) != 1:
        raise ValueError(f"Expected {layout} test")
    if "PASS actual live window GPU drain, black reset, worker restart and stale frame rejection" not in text:
        raise ValueError("Incomplete session")
    fields, gaps = numbers(r"PASS host sample: (\d+) fields, [^\n]+? ms, (\d+) gaps over 30 ms")
    images, missing, longest, rejected, hidden = numbers(
        r"PASS raster accounting: (\d+) with image, (\d+) without, longest empty run (\d+), "
        r"(\d+) unaccepted, (\d+) images while occluded")
    host, uploaded, submitted, presented = numbers(
        r"PASS Metal sample accounting: (\d+) host, (\d+) uploaded, (\d+) submitted, (\d+) presented")
    if fields < 3000 or (host, images, uploaded) != (fields, fields, fields) or any((missing, longest, rejected)):
        raise ValueError(f"{layout}: incomplete raster coverage, {images} images in {fields} fields")
    if not 0 <= presented <= submitted <= uploaded or hidden > images:
        raise ValueError(f"{layout}: inconsistent display counts")
    if require_visible and (hidden or not presented):
        raise ValueError(f"{layout}: window visibility or presentation unconfirmed")
    return (f"PASS {layout} raster coverage {images}/{fields}, {gaps} long host intervals. "
            f"Metal confirmed {presented}/{submitted} submissions. "
            f"Window visibility flag absent for {hidden}/{images} images.")


def self_test():
    sample = """Testing Portuguese pause overlay in standard
PASS host sample: 3000 fields, 49.55 fields/s, p95 22.00 ms, 9 gaps over 30 ms
PASS raster accounting: 3000 with image, 0 without, longest empty run 0, 0 unaccepted, 3000 images while occluded
PASS Metal sample accounting: 3000 host, 3000 uploaded, 2980 submitted, 10 presented
PASS actual live window GPU drain, black reset, worker restart and stale frame rejection"""
    if "10/2980" not in check(sample, "standard"):
        raise ValueError("Presentation count lost")
    for broken in (sample + "\n" + sample, sample.split("PASS actual")[0],
                   sample.replace("3000 with image, 0 without", "2159 with image, 841 without"),
                   sample.replace("0 unaccepted", "1 unaccepted"),
                   sample.replace("10 presented", "3000 presented"),
                   sample.replace("standard", "bigPicture")):
        try:
            check(broken, "standard")
        except ValueError:
            continue
        raise ValueError("Invalid sample accepted")
    try:
        check(sample, "standard", require_visible=True)
    except ValueError:
        pass
    else:
        raise ValueError("Hidden sample passed visible test")
    check(sample.replace("3000 images while occluded", "0 images while occluded"),
          "standard", require_visible=True)
    print("PASS coverage checker, visibility separation and seven rejection cases")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("standard", type=Path)
    parser.add_argument("big_picture", type=Path)
    parser.add_argument("--require-visible", action="store_true",
                        help="Require a visible window throughout and a confirmed presentation in each run")
    args = parser.parse_args()
    self_test()
    for path, layout in [(args.standard, "standard"), (args.big_picture, "bigPicture")]:
        print(check(path.read_text(), layout, args.require_visible))
