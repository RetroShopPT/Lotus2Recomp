#!/usr/bin/env python3
"""Compare two local reference workers in memory. Emit aggregate counts only."""
import argparse
from contextlib import contextmanager
from pathlib import Path
import signal
import subprocess


@contextmanager
def worker(executable, reference):
    proc = subprocess.Popen([str(executable.resolve()), "--pal", str(reference.resolve())],
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                            stderr=subprocess.DEVNULL)
    try:
        if proc.stdout.readline(128) != b"READY 1 320 200 48000\n":
            raise RuntimeError("Reference or worker rejected")
        yield proc
        proc.stdin.write(b"QUIT\n")
        proc.stdin.flush()
        if proc.stdout.readline(128) != b"BYE\n" or proc.wait(timeout=5) != 0:
            raise RuntimeError("Worker did not stop cleanly")
    finally:
        if proc.poll() is None:
            proc.kill()
        proc.wait()
        proc.stdin.close()
        proc.stdout.close()


def read_frame(proc):
    header = proc.stdout.readline(128).split()
    if len(header) != 7 or header[0] != b"FRAME":
        raise RuntimeError("Invalid frame")
    result, field, steps, cycles, size, samples = map(int, header[1:])
    if result != 0 or size not in (0, 256000) or not 0 <= samples <= 16384:
        raise RuntimeError("Invalid frame dimensions or incomplete step")
    image = proc.stdout.read(size)
    pcm = proc.stdout.read(samples * 4)
    if len(image) != size or len(pcm) != samples * 4:
        raise RuntimeError("Truncated payload")
    return (field, steps, cycles), image, pcm


def compare(original, candidate):
    matched = added = samples = 0
    for i in range(160 + 3000):
        if i < 160:
            command = b"STEP 16 0 8\n" if 50 <= i < 53 else b"STEP 0 0 8\n"
        else:
            command = b"STEP 0 0 1\n" if i < 163 else b"STEP 1 16 1\n"
        for proc in (original, candidate):
            proc.stdin.write(command)
            proc.stdin.flush()
        before, image, pcm = read_frame(original)
        after, updated, audio = read_frame(candidate)
        expected = 8 * (i + 1) if i < 160 else 1281 + i - 160
        if before != after or before[0] != expected or pcm != audio:
            raise RuntimeError(f"Timing or audio mismatch at field {expected}")
        if image and image != updated:
            raise RuntimeError(f"Existing image changed at field {expected}")
        if i >= 160:
            if not updated:
                raise RuntimeError(f"No candidate image at field {expected}")
            matched += bool(image)
            added += not image
            samples += len(pcm) // 4
    print(f"PASS paired workers: {matched} identical live images, {added} restored, "
          f"{samples} matching live stereo frames, timing and PCM equal over 4280 fields")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("reference", type=Path)
    args = parser.parse_args()
    def timeout(_signum, _frame):
        raise TimeoutError("Worker comparison exceeded three minutes")

    signal.signal(signal.SIGALRM, timeout)
    signal.alarm(180)
    try:
        with worker(args.original, args.reference) as a, worker(args.candidate, args.reference) as b:
            compare(a, b)
    finally:
        signal.alarm(0)
