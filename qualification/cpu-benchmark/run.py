#!/usr/bin/env python3
import argparse, subprocess, time, resource, re, json, pathlib, os
from charts import render_report
p=argparse.ArgumentParser();p.add_argument('exe');p.add_argument('disk');p.add_argument('out');p.add_argument('--moira',action='store_true');p.add_argument('--sparkle-dir');p.add_argument('--revision',default='experimental');a=p.parse_args();out=pathlib.Path(a.out);out.mkdir(parents=True,exist_ok=True)
rows=[]
for cpu in ('t3','rc1','musashi') + (('moira',) if a.moira else ()):
 for mode in ('pal','ntsc-force'):
  before=resource.getrusage(resource.RUSAGE_CHILDREN);start=time.monotonic()
  try:
   env=os.environ.copy()
   if a.sparkle_dir:env["DYLD_FRAMEWORK_PATH"]=a.sparkle_dir
   r=subprocess.run([a.exe,'--race-smoke-test','--cpu-'+cpu,'--'+mode,a.disk],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=240,env=env);log=r.stdout;code=r.returncode
  except subprocess.TimeoutExpired as e:
   log=(e.stdout or b'').decode(errors='replace');code=124
  elapsed=time.monotonic()-start;after=resource.getrusage(resource.RUSAGE_CHILDREN);cpu_seconds=after.ru_utime+after.ru_stime-before.ru_utime-before.ru_stime
  (out/f'{cpu}-{mode}.log').write_text(log)
  summary=next((x for x in log.splitlines() if x.startswith('RACE_GUI_SMOKE ')), '')
  v=dict(re.findall(r'(\w+)=(\S+)',summary));valid=code==0 and v.get('engine')==cpu and v.get('errors')=='0' and v.get('drops')=='0' and v.get('inputs')=='31' and v.get('frame')==('3128' if mode=='pal' else '3600')
  rows.append(dict(cpu=cpu,mode=mode,passed=valid,elapsed_s=round(elapsed,3),cpu_percent=round(100*cpu_seconds/elapsed,2),fields=v.get('frame'),render_errors=v.get('errors'),pcm_drops=v.get('drops'),retired=v.get('neoRetired'),pcm_hash=next(iter(re.findall(r'AUDIO_PARITY hash=(\w+)',log)),None)))
  print(rows[-1],flush=True)
  (out/'results.json').write_text(json.dumps(rows,indent=2))
  (out/'report.html').write_text(render_report(rows,revision=a.revision,game_mode='not measured'))
