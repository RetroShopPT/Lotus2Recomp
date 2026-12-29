#!/usr/bin/env python3
"""Aggregate private NC comparison logs. Never export frame or input records."""
import argparse
import contextlib
import io
import json
import math
from pathlib import Path
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"faithful"))
import realtime

START, END = 2260,14783


def require(cond, message):
    if not cond:
        raise ValueError(message)


def stats(values):
    ordered = sorted(values)
    require(ordered and all(math.isfinite(x) and x >= 0 for x in ordered), "bad durations")
    result = {"n": len(ordered), "max": round(ordered[-1],4)}
    for pct in (50,95,99):
        result["p"+str(pct)] = round(ordered[math.ceil(pct*len(ordered)/100)-1],4)
    return result


def records(lines,tag):
    return [dict(t.split("=",1) for t in s.split()[1:] if "=" in t)
            for s in lines if s.startswith(tag+" ")]


def flow_stats(rows):
    samples=[(int(r["field"]),*(float(r[k]) for k in ("queued","port","ready","accepted")))
             for r in rows if START<=int(r["field"])<=END]
    require([r[0] for r in samples]==list(range(START,END+1)),"incomplete field timing")
    spans={"dispatch_to_port":[],"worker":[],"main_handoff":[],"between_packets":[]}
    previous=None
    for field,q,p,r,a in samples:
        require(0<q<=p<=r<=a and math.isfinite(a),"invalid worker timing")
        if previous is not None:
            require(previous<=q,"overlapping packets")
            spans["between_packets"].append((1000*(q-previous),field))
        for label,seconds in (("dispatch_to_port",p-q),("worker",r-p),("main_handoff",a-r)):
            spans[label].append((1000*seconds,field))
        previous=a
    result={}
    for label,values in spans.items():
        worst,field=max(values)
        result[label]=dict(stats(v for v,_ in values),max=round(worst,4),
                           worst_field=field,over_50ms=sum(v>50 for v,_ in values))
    return result


def draw_stats(rows, totals):
    require(len(totals)==1 and int(totals[0]["overflow"])==0
            and int(totals[0]["count"])==len(rows),"incomplete draw timing")
    acquire,encode=[],[]
    previous=last=0
    for row in rows:
        field=int(row["field"])
        start,ready,end=(float(row[k]) for k in ("begin","acquired","submitted"))
        require(previous<field and 0<start<=ready<=end and math.isfinite(end)
                and start>=last,"invalid draw timing")
        previous,last=field,end
        if START<=field<=END:
            acquire.append((ready-start)*1000)
            encode.append((end-ready)*1000)
    return {"drawable_acquire":stats(acquire),"encode_submit":stats(encode)}


def windowed(path, version):
    lines=path.read_text().splitlines()
    require(records(lines,"NC_COMPAT")==[{"version":version}],"wrong NC build")
    # Retain all original full-stage gates including guest cadence and audio.
    cadence_ok=True
    try:
        with contextlib.redirect_stdout(io.StringIO()):
            realtime.check(lines,require_stage=True)
    except ValueError as exc:
        # This specific final gate runs after all data and finish checks.
        # Keep its failure visible and return a nonzero process status.
        if str(exc)!="cadence outside tolerance":
            raise
        cadence_ok=False
    fps=[r for r in records(lines,"NEO_FPS") if START<=int(r["field"])<=END]
    require(len(fps)>=3 and int(fps[0]["field"])<START+120
            and int(fps[-1]["field"])>END-120, "short driving trace")
    first,last=fps[0],fps[-1]
    require(all(int(r["target"])==60 and int(r["interpolated"])==0 for r in fps),
            "require 60 FPS target with interpolation off")
    delta=float(last["time"])-float(first["time"])
    def change(key):
        return int(last[key])-int(first[key])
    early,shown,preencode={},{},{}
    for r in records(lines,"NC_PRESENT"):
        field=int(r["field"])
        if not START<=field<=END:
            continue
        a,b,c=(float(r[k]) for k in ("port","submit","end"))
        require(field not in early and 0<a<=b and math.isfinite(b),"invalid field or command clock")
        early[field]=(b-a)*1000
        preencode[field]=b
        if math.isfinite(c) and c>=b:
            shown[field]=(c-a)*1000
    require(early and min(early)<START+120 and max(early)>END-120,"missing latency coverage")
    result={"version":version,"cadence_passed":cadence_ok,"first":int(first["field"]),"last":int(last["field"]),
            "guest_hz":round(change("field")/delta,4),"render_fps":round(change("rendered")/delta,4),
            "nonrepeat_fps":round((change("rendered")-change("repeated"))/delta,4),
            "port_to_preencode_ms":stats(early.values()),"unobserved_fields":END-START+1-len(early),
            "valid_presentations":len(shown),"port_to_present_ms":None}
    flow=records(lines,"NC_FLOW")
    if flow:
        result["flow_ms"]=flow_stats(flow)
    draws,totals=records(lines,"NC_DRAW"),records(lines,"NC_DRAW_TOTAL")
    submissions=len(early)
    if draws or totals:
        result["draw_ms"]=draw_stats(draws,totals)
        # One NC_DRAW per successful first submission. A missing callback
        # must not silently improve the presentation validity ratio.
        timed={int(d["field"]):d for d in draws if START<=int(d["field"])<=END}
        require(preencode.keys()<=timed.keys(),"callback without a draw")
        for field,stamp in preencode.items():
            d=timed[field]
            require(float(d["acquired"])<=stamp<=float(d["submitted"]),
                    "pre-encode clock outside draw")
        submissions=len(timed)
        result["missing_callbacks"]=submissions-len(early)
        result["valid_draws_pct"]=round(100*len(shown)/submissions,4)
        if flow:
            accepted={int(r["field"]):float(r["accepted"]) for r in flow}
            result["draw_ms"]["accepted_to_draw"]=stats(
                (float(d["begin"])-accepted[f])*1000 for f,d in timed.items())
    result["fps_intervals"]=len(fps)-1
    result["below_50_fps"]=sum(
        (int(y["rendered"])-int(x["rendered"]))/(float(y["time"])-float(x["time"]))<50
        for x,y in zip(fps,fps[1:]))
    # Callback validity and sampling coverage have different denominators.
    total=END-START+1
    result["observed_fields_pct"]=round(100*len(early)/total,4)
    result["valid_callbacks_pct"]=round(100*len(shown)/len(early),4)
    result["presented_fields_pct"]=round(100*len(shown)/total,4)
    if cadence_ok and len(shown)*100>=95*submissions:
        result["port_to_present_ms"]=stats(shown.values())
    return result


def offscreen(path, version):
    lines=path.read_text().splitlines()
    require(any("firstFinish=14783 finishFields=305 commands=e8e03d28bfc2e6c" in l for l in lines)
            and any("faithful pal fields=15300 valid=13956 dropped=0 inputs=23 retired=219024896" in l
                    for l in lines),"incomplete or divergent stage")
    rows=[]
    for s in lines:
        if s.startswith("NC_GPU "):
            _,field,a,b,c,gpu=s.split()
            if START<=int(field)<=END:
                rows.append((int(field),float(a),float(b),float(c),float(gpu)))
    require([r[0] for r in rows]==list(range(START,END+1)),"missing raster")
    require(all(0<a<=b<=c and math.isfinite(c) and gpu>=0 and math.isfinite(gpu)
                for _,a,b,c,gpu in rows),"invalid GPU clock")
    require(all(x[3]<=y[1] for x,y in zip(rows,rows[1:])),"overlapping fields")
    elapsed=rows[-1][3]-rows[0][3]
    require(elapsed>0,"empty GPU interval")
    return {"version":version,"throughput_fps":round((len(rows)-1)/elapsed,4),
            "over_20ms":sum(c-a>0.020 for _,a,_,c,_ in rows),
            "port_to_rgba_ms":stats((b-a)*1000 for _,a,b,_,_ in rows),
            "port_to_metal_done_ms":stats((c-a)*1000 for _,a,_,c,_ in rows),
            "gpu_ms":stats(g for *_,g in rows if g>0) if any(r[-1]>0 for r in rows) else None}


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode",choices=("windowed","offscreen"))
    parser.add_argument("version",choices=("28","29"))
    parser.add_argument("log",type=Path)
    parser.add_argument("--require-present", action="store_true",
                        help="fail a windowed run without reliable Metal presentation timestamps")
    opt=parser.parse_args()
    if opt.require_present and opt.mode!="windowed":
        parser.error("--require-present needs a windowed run")
    action=windowed if opt.mode=="windowed" else offscreen
    report=action(opt.log,opt.version)
    print(json.dumps(report,sort_keys=True))
    if report.get("cadence_passed") is False:
        sys.exit(8)
    if opt.require_present and report["port_to_present_ms"] is None:
        sys.exit(9)
