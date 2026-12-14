#!/usr/bin/env python3
"""Summarize manually labelled race-only intervals from --fps-trace logs.
Changed rasters are a proxy, not game logic ticks. No game data exported.
Use matching route/controller replay and field ranges for 1P and 2P.
"""
import argparse, json, math, sys
KEYS=('field','raster','cycles','rendered','interpolated','repeated','target')
def parse(lines):
    out=[]
    for line in lines:
        if not line.startswith('NEO_FPS '):continue
        parts=dict(item.split('=',1) for item in line.split()[1:])
        x={k:int(parts[k]) for k in KEYS};x['time']=float(parts['time'])
        if not math.isfinite(x['time']) or any(x[k]<0 for k in KEYS):raise ValueError('invalid trace values')
        out.append(x)
    return out

def report(rows,start,end):
    s=[r for r in rows if start<=r['field']<=end]
    if len(s)<2:raise ValueError('need at least two samples within race range')
    a,b=s[0],s[-1];dt=b['time']-a['time']
    if dt<=0 or len({r['target'] for r in s})!=1:raise ValueError('mixed timing/target or nonpositive duration')
    for p,q in zip(s,s[1:]):
        if q['time']<=p['time'] or any(q[k]<p[k] for k in KEYS[:-1]):raise ValueError('counter reset or unordered trace')
        if q['raster']-p['raster']>q['field']-p['field']:raise ValueError('inconsistent raster delta')
        if q['interpolated']-p['interpolated']+q['repeated']-p['repeated']>q['rendered']-p['rendered']:raise ValueError('inconsistent render categories')
    return {'first_field':a['field'],'last_field':b['field'],'seconds':round(dt,3),'samples':len(s),'target_fps':a['target'],**{k+'_per_second':round((b[k]-a[k])/dt,3) for k in KEYS[:-1]},'changed_rasters_per_guest_field':round((b['raster']-a['raster'])/max(1,b['field']-a['field']),4)}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('log');p.add_argument('--start-field',type=int,required=True);p.add_argument('--end-field',type=int,required=True);a=p.parse_args()
    try:
        with open(a.log,encoding='utf-8') as f:r=report(parse(f),a.start_field,a.end_field)
    except (ValueError,KeyError,OSError) as e:sys.exit(str(e))
    print(json.dumps(r,indent=2))
if __name__=='__main__':main()
