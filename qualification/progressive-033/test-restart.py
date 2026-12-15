#!/usr/bin/env python3
"""Build a test-only companion with the real app delegate and isolated storage."""
import sys, pathlib, subprocess, shlex, os, shutil, tempfile, time, plistlib
P=pathlib.Path
q=P(__file__).resolve().parent
os.chdir(q.parents[1])
root=P(tempfile.mkdtemp(prefix="RestartTrial-",dir=P("build").resolve()))
print("Trial",root,flush=True)
plan=subprocess.check_output(["make","-n","preview"],text=True)
cmd=shlex.split(next(s for s in plan.splitlines() if s.startswith("swiftc ") and "preview/InteractivePreview.swift" in s))
cmd[cmd.index("-O")]="-Onone"
app=root/"Lotus Trial.app"
exe=app/"Contents/MacOS/InteractivePreview"
exe.parent.mkdir(parents=True)
cmd[-1]=str(exe)
source=P("preview/InteractivePreview.swift")
temp=root/source.name
s=source.read_text().split("@main struct PreviewMain")[0]
s=s.replace("static let updatesAllowed=true","static let updatesAllowed=false").replace("if !smoke && !audioSmoke && PreviewBuild.updatesAllowed{","if false{")
temp.write_text(s+"\n"+(q/"RestartTrial.swift").read_text()+"\nlet trialRoot=URL(fileURLWithPath:\""+str(root)+"\")\n")
cmd[cmd.index(str(source))]=str(temp)
for file in ("LotusRestart.swift","LotusSaveStudio.swift"):
    p=P("preview")/file
    s=p.read_text().replace("PrivateGameData.folder.appendingPathComponent","trialRoot.appendingPathComponent").replace("FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent","trialRoot.appendingPathComponent")
    (root/file).write_text(s)
    cmd[cmd.index(str(p))]=str(root/file)
subprocess.run(cmd,check=True)
d=plistlib.loads(P("preview/Info-Hybrid.plist").read_bytes())
d["CFBundleIdentifier"]="com.retroshoppt.lotus.trial."+root.name.replace("_","-")
(app/"Contents/Info.plist").write_bytes(plistlib.dumps(d))
framework=app/"Contents/Frameworks"
framework.mkdir()
subprocess.run(["ditto",os.environ["SPARKLE_DIR"]+"/Sparkle.framework",framework/"Sparkle.framework"],check=True)
subprocess.run(["codesign","-f","-s","-",app],check=True)
for cpu,video in [] if "--window-only" in sys.argv else [("t3","pal"),("68020","ntsc"),("68010","pal"),("rc1","pal"),("musashi","pal")]:
    folder=root/(cpu+video)
    for mode in ["record","restore"]+(["diverge"] if cpu=="t3" else []):
        subprocess.run([exe,folder,cpu,video,os.environ["PRIVATE_ADF"],mode],check=True,timeout=140)
if "--window-only" not in sys.argv: print("PASS replay matrix",flush=True)
(root/"disk").write_text(os.environ["PRIVATE_ADF"])
subprocess.run(["open","-n",app],check=True)
for step in ["deferred","restarted","resumed"]:
    marker=root/step
    for _ in range(90):
        if marker.is_file(): break
        time.sleep(0.5)
    assert marker.is_file(),step
    print("PASS window",step,marker.read_text(),flush=True)
assert int((root/"resumed").read_text())>int((root/"deferred").read_text())
