#!/usr/bin/env python3
import argparse, subprocess, time, resource, re, json, html, pathlib, os
p=argparse.ArgumentParser();p.add_argument('exe');p.add_argument('disk');p.add_argument('out');a=p.parse_args();out=pathlib.Path(a.out);out.mkdir(parents=True,exist_ok=True)
rows=[]
for cpu in ('t3','rc1','musashi'):
 for mode in ('pal','ntsc-force'):
  before=resource.getrusage(resource.RUSAGE_CHILDREN);start=time.monotonic()
  try:
   r=subprocess.run([a.exe,'--race-smoke-test','--cpu-'+cpu,'--'+mode,a.disk],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=240);log=r.stdout;code=r.returncode
  except subprocess.TimeoutExpired as e:
   log=(e.stdout or b'').decode(errors='replace');code=124
  elapsed=time.monotonic()-start;after=resource.getrusage(resource.RUSAGE_CHILDREN);cpu_seconds=after.ru_utime+after.ru_stime-before.ru_utime-before.ru_stime
  (out/f'{cpu}-{mode}.log').write_text(log)
  summary=next((x for x in log.splitlines() if x.startswith('RACE_GUI_SMOKE ')), '')
  v=dict(re.findall(r'(\w+)=(\S+)',summary));valid=code==0 and v.get('engine')==cpu and v.get('errors')=='0' and v.get('drops')=='0' and v.get('inputs')=='31'
  rows.append(dict(cpu=cpu,mode=mode,passed=valid,elapsed_s=round(elapsed,3),cpu_percent=round(100*cpu_seconds/elapsed,2),fields=v.get('frame'),render_errors=v.get('errors'),pcm_drops=v.get('drops'),retired=v.get('neoRetired'),pcm_hash=next(iter(re.findall(r'AUDIO_PARITY hash=(\w+)',log)),None)))
  print(rows[-1],flush=True)
  (out/'results.json').write_text(json.dumps(rows,indent=2))
  keys=list(rows[0]);esc=lambda x:html.escape(str(x) if x is not None else 'Not measured')
  table='<table><thead><tr>'+''.join('<th>'+esc(k)+'</th>' for k in keys)+'</tr></thead><tbody>'+''.join('<tr>'+''.join('<td>'+esc(row[k])+'</td>' for k in keys)+'</tr>' for row in rows)+'</tbody></table>'
  (out/'report.html').write_text('<!doctype html><html lang="en"><meta charset="utf-8"><title>Lotus CPU Benchmark</title><style>body{font:15px system-ui;margin:32px;color:#ddd;background:#171820}table{border-collapse:collapse}td,th{padding:10px;border-bottom:1px solid #555;text-align:left}th{color:#9bcaff}</style><h1>Ultimate Lotus 2 — CPU Benchmark</h1><p>Accelerated race workload. CPU utilisation is process CPU time divided by wall time (100% = one core). Not a real-time pacing or instruction-accuracy qualification. DMA accuracy and audible dropouts are not measured.</p>'+table+'</html>')
