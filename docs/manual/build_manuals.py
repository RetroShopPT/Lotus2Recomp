#!/usr/bin/env python3
"""Build a reproducible offline manual catalogue; private translations stay out of Git."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from render_manual import render

CODES = ("pt-PT", "es", "fr", "it", "de")

def sha(data):
    return hashlib.sha256(data).hexdigest()

def build(source, destination, private=None):
    english = source.read_text(encoding="utf-8")
    digest = sha(english.encode())
    entries = [("en", "English", "Contents", "User manual | English | Offline", english)]
    if private is not None:
        meta = json.loads((private / "translations.json").read_text(encoding="utf-8"))
        if meta["englishSHA256"] != digest or set(meta["languages"]) != set(CODES):
            raise ValueError("Translations are missing or refer to a different English revision")
        for code in CODES:
            details = meta["languages"][code]
            raw = (private / ("Manual-"+code+".md")).read_text(encoding="utf-8")
            if sha(raw.encode()) != details["sourceSHA256"]:
                raise ValueError("Translation source changed without updating its revision: "+code)
            entries.append((code, details["label"], details["index"], details["footer"], raw))
    destination.mkdir(parents=True, exist_ok=True)
    catalogue = []
    # Validate all inputs before publishing any generated files.
    pending = []
    for code, label, index, footer, raw in entries:
        headings = re.findall(r"^## (\d+)\. ", raw, re.M)
        if headings != [str(i) for i in range(1,14)]:
            raise ValueError("Incomplete or out-of-order chapters: "+code)
        if not all(token in raw for token in ("0.36.1", "Monica HD Engine", "IE17.1", "RC7", "A/V", "Max Performance", "Timing T3", "LOTUS_D8_MASK", "F5/F9", ".lotusbackup", "Sparkle", "GameController")):
            raise ValueError("Required manual topics absent: "+code)
        page = render(raw, code, index, footer).encode()
        filename = "Manual-"+code+".html"
        pending.append((filename,page))
        catalogue.append(dict(code=code,label=label,file=filename,sha256=sha(page),sourceSHA256=sha(raw.encode()),chapters=13))
    # Do not keep stale generated languages from a previous build.
    for path in destination.glob("Manual-*.html"):
        if path.name not in {x[0] for x in pending}:path.unlink()
    for filename,page in pending:(destination/filename).write_bytes(page)
    (destination/"manifest.json").write_text(json.dumps(dict(schema=1,edition="0.36.1",englishSHA256=digest,languages=catalogue),ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print("Manual catalogue: "+", ".join(x["code"] for x in catalogue)+"; 13 chapters per language")

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("source",type=Path);p.add_argument("destination",type=Path)
    p.add_argument("--translations",type=Path)
    a=p.parse_args();build(a.source,a.destination,a.translations)
