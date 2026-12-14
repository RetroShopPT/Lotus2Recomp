#!/usr/bin/env python3
"""Opt-in source-only menu adapter for the inspected Lotus 0.26 base.
Not a GPU/runtime integration. Refuse unknown blobs and stable/dirty branches.
First commit the SAGA R3 directory to the experimental checkout.
"""
import argparse, hashlib, subprocess
from pathlib import Path
EXPECTED={"preview/InteractivePreview.swift":"465fc546a99c0bca5b3b58edd447170f51acf167","Makefile":"b3fc213dabbf509779a18ebf6583682583112126"}
SWIFT_FILES=["saga/SagaOptions.swift","saga/SagaOptionsView.swift","saga/SagaPreferencesDialog.swift"]
def blob(data):return hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()
def once(s,old,new):
    if s.count(old)!=1:raise ValueError(f"Expected a unique anchor: {old[:100]!r}")
    return s.replace(old,new,1)
def adapt_swift(s):
    anchor='        item.target=self;menu.addItem(item)\n'
    s=once(s,anchor,anchor+'''        if #available(macOS 12.0, *) {
            let sagaItem=NSMenuItem(title:"Graphics Studio — SAGA…",action:#selector(showSagaGraphics),keyEquivalent:"")
            sagaItem.target=self;menu.addItem(sagaItem)
        }
''')
    anchor='    @objc private func showConfiguration(){\n'
    s=once(s,anchor,'''    @MainActor @objc private func showSagaGraphics(){
        guard ready,!closing,!gameOnly,configurationPanel==nil,mappingPanel==nil,NSApp.modalWindow==nil else{return}
        guard #available(macOS 12.0, *) else{return}
        let resume = !paused
        if resume {togglePause()}
        SagaPreferencesDialog.run(defaults:defaults,capabilities:.currentLotus)
        if !closing && resume && paused {togglePause()}
        if !closing {window.makeKeyAndOrderFront(nil);window.makeFirstResponder(game)}
    }
'''+anchor)
    return s
def adapt_make(s):
    # Add inputs to both prerequisites and Swift source arguments. Retain the
    # existing first prerequisite, link objects, flags, and package version.
    lines=s.splitlines(keepends=True)
    n=0
    for i,line in enumerate(lines):
        if line.startswith(('$(BUILD)/InteractivePreview: ','$(BUILD)/InteractivePreviewHybrid: ')) or ('-import-objc-header preview/PreviewBridge.h' in line and 'preview/HostPCMOutput.swift' in line):
            lines[i]=once(line,'preview/HostPCMOutput.swift','preview/HostPCMOutput.swift '+' '.join(SWIFT_FILES));n+=1
    if n!=4:raise ValueError(f"Expected 4 Makefile anchors, got {n}")
    return ''.join(lines)
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('repo',type=Path);p.add_argument('--apply',action='store_true');args=p.parse_args();root=args.repo.resolve()
    def git(*argv):return subprocess.check_output(['git','-C',str(root),*argv],text=True).strip()
    branch=git('branch','--show-current')
    if not branch or not branch.startswith(('feature/','experiment/','saga/','research/')):raise SystemExit('Refusing non-experimental branch')
    if git('status','--porcelain'):raise SystemExit('Refusing dirty checkout; commit R3 files first')
    for f in SWIFT_FILES:
        if not (root/f).is_file():raise SystemExit(f'Missing {f}')
    changes={}
    for f,sha in EXPECTED.items():
        raw=(root/f).read_bytes()
        if blob(raw)!=sha:raise SystemExit(f'{f}: unknown blob; reconcile with newer Interface Studio / 0.28 manually')
        transform=adapt_swift if f.endswith('.swift') else adapt_make
        changes[f]=transform(raw.decode('utf-8')).encode('utf-8')
    if args.apply:
        for f,data in changes.items():(root/f).write_bytes(data)
        print('Applied menu adapter only. Review git diff and run macOS build/tests; no runtime capabilities enabled.')
    else:print('PASS: exact 0.26 blobs, clean experimental branch, all adapter anchors and SAGA sources present; no writes.')
if __name__=='__main__':main()
