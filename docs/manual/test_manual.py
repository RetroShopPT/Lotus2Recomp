#!/usr/bin/env python3
from html.parser import HTMLParser
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import json
import os
from render_manual import render
from build_manuals import build

class Audit(HTMLParser):
    def __init__(self):super().__init__();self.ids=[];self.fragments=[];self.tables=0;self.unsafe=[];self.hash=None;self.lang=None
    def handle_starttag(self,tag,attributes):
        a=dict(attributes)
        if tag=="html":self.lang=a["lang"]
        if "id" in a:self.ids.append(a["id"])
        if tag=="a" and a.get("href","").startswith("#"):self.fragments.append(a["href"][1:])
        if tag=="table":self.tables+=1
        if tag in ("script","iframe","img","form","link") or any(k.startswith("on") for k in a):self.unsafe.append(tag)
        if tag=="meta" and a.get("name")=="manual-source-sha256":self.hash=a.get("content")

source=Path(__file__).with_name("Manual-EN.md")
raw=source.read_text();page=render(raw)
assert page==render(raw)
assert "&lt;script&gt;" in render(raw+"\n<script>bad</script>\n")
with TemporaryDirectory() as tmp:
    root=Path(tmp);private=os.environ.get("LOTUS_MANUAL_TRANSLATIONS_DIR")
    build(source,root,Path(private) if private else None)
    m=json.loads((root/"manifest.json").read_text())
    assert len(m["languages"])==(6 if private else 1)
    for entry in m["languages"]:
        data=(root/entry["file"]).read_bytes();p=Audit();p.feed(data.decode())
        assert len(p.ids)==13 and p.fragments==p.ids and len(set(p.ids))==13
        assert p.tables==3 and not p.unsafe and p.hash==entry["sourceSHA256"]
        assert p.lang==entry["code"] and hashlib.sha256(data).hexdigest()==entry["sha256"]
    print("PASS: complete offline manuals, chapter navigation, 3 tables per language, escaping, deterministic rendering and revision binding")
