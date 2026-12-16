#!/usr/bin/env python3
"""Compare local private checkpoint observations, never publish game hashes."""
import argparse
import pathlib
import subprocess

p=argparse.ArgumentParser()
p.add_argument('exe')
p.add_argument('private_adf')
p.add_argument('out')
p.add_argument('--fields',type=int,default=60)
p.add_argument('--mode',choices=['pal','ntsc'],default='pal')
a=p.parse_args()
if not 1<=a.fields<=600:p.error('fields must be 1..600')
out=pathlib.Path(a.out);out.mkdir(parents=True,exist_ok=True)
records={}
for engine in ('musashi','moira'):
    r=subprocess.run([a.exe,a.private_adf,a.mode,engine,str(a.fields)],capture_output=True,text=True,timeout=80)
    (out/f'{engine}-{a.mode}-{a.fields}.private.log').write_text(r.stdout)
    if r.returncode:raise SystemExit(f'{engine} checkpoint failed exit={r.returncode}: {r.stderr[-300:]}')
    records[engine]=[dict(item.split('=',1) for item in line.split() if '=' in item) for line in r.stdout.splitlines() if line.startswith('field=')]
if len(records['musashi'])!=len(records['moira']):raise SystemExit('checkpoint counts differ')
fields=('cycles','steps','blits','valid','invalid','reads','pc','pcm','pixel','ram')
first={}
for left,right in zip(records['musashi'],records['moira']):
    if left['field']!=right['field']:raise SystemExit('field alignment changed')
    for key in fields:
        if left.get(key)!=right.get(key) and key not in first:
            first[key]=int(left['field'])
print(f'COMPARE mode={a.mode} observations={len(records["musashi"])} examined_fields={a.fields}')
for key in fields:print(f'FIELD {key}: '+(f'first divergent at field {first[key]}' if key in first else 'equal in sampled checkpoints'))
print('PRIVATE_LOGS_ONLY: neither state hashes nor game-derived data are published')
print('EXACT_PARITY='+('PASS' if not first else 'FAIL'))
# A differential investigation is allowed to find a difference, so exit 0 if all probes executed correctly.
