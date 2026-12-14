#!/usr/bin/env python3
"""Render the project's deliberately simple Markdown manual to offline HTML."""
import html
import pathlib
import sys

source, target = map(pathlib.Path, sys.argv[1:])
lines = source.read_text(encoding='utf-8').splitlines()
result = ['<!doctype html><html lang="pt-PT"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Ultimate Lotus 2 — Manual</title><style>body{font:17px/1.65 -apple-system,BlinkMacSystemFont,Arial,sans-serif;max-width:850px;margin:0 auto;padding:36px 26px 70px;background:#fff;color:#182a2b}h1{font-size:2.5rem;color:#17513b;border-bottom:4px solid #deb830;padding-bottom:12px}h2{font-size:1.55rem;color:#17513b;margin-top:2rem}h3{font-size:1.12rem;margin-top:1.4rem}li{margin:.35em 0}p{margin:.8em 0}@media(prefers-color-scheme:dark){body{background:#121c1b;color:#e2e8e4}h1,h2{color:#d4be58}}</style></head><body>']
inside_list = False
for line in lines:
    if line.startswith('- '):
        if not inside_list:
            result.append('<ul>'); inside_list=True
        result.append('<li>'+html.escape(line[2:])+'</li>'); continue
    if inside_list:
        result.append('</ul>');inside_list=False
    if not line.strip():continue
    level=len(line)-len(line.lstrip('#'))
    if 1<=level<=3 and line[level:level+1]==' ':
        result.append(f'<h{level}>'+html.escape(line[level+1:])+f'</h{level}>')
    else:result.append('<p>'+html.escape(line)+'</p>')
if inside_list:result.append('</ul>')
result.append('</body></html>')
target.parent.mkdir(parents=True,exist_ok=True)
target.write_text('\n'.join(result)+'\n',encoding='utf-8')
