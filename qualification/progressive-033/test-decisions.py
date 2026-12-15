#!/usr/bin/env python3
"""Check all 15 effective launch pairs and all restart translations using Swift."""
from pathlib import Path
import tempfile,subprocess
root=Path(__file__).resolve().parents[2]
def section(file,start,end):
    s=(root/file).read_text()
    return s[s.index(start):s.index(end,s.index(start))]
# Only the two-value constructor and comparison need a configured launch.
source="import Foundation\n"
source+=section("interface/InterfaceLanguage.swift","public enum InterfaceLanguage","    public var nativeName")+"}\n"
source+=section("preview/GameConfiguration.swift","enum AmigaCPUEngine:","    var musashiModel")+"}\n"
source+=section("preview/GameConfiguration.swift","enum AmigaVideoStandard:","    var title")+"}\n"
source+=section("preview/LotusRestart.swift","struct LotusLaunchChoice:","    init(_ c:")
source+=section("preview/LotusRestart.swift","    func needsPrompt","    var summary")+"}\n"
source+=section("preview/LotusRestart.swift","struct LotusRestartText","enum LotusRelaunch")
source+="""
let options=AmigaCPUEngine.allCases.filter{$0 != .hybrid}.flatMap{cpu in
    AmigaVideoStandard.allCases.map{LotusLaunchChoice(cpu,$0)}
}
precondition(options.count==15)
var checks=0
for active in options {for previous in options {for target in options{
    let different=previous.cpu != target.cpu || previous.video != target.video
    let pending=active.cpu != target.cpu || active.video != target.video
    precondition(target.needsPrompt(from:previous,active:active)==(different && pending))
    checks+=1
}}}
for language in InterfaceLanguage.allCases{
    let t=LotusRestartText(language)
    precondition(![t.title,t.now,t.later,t.save,t.warning].contains("") && t.now != t.later)
}
print("PASS",checks,"restart decisions and",InterfaceLanguage.allCases.count,"translations")
"""
with tempfile.TemporaryDirectory() as work:
    src=Path(work)/"Decision.swift"
    src.write_text(source)
    subprocess.run(["swift",src],check=True)
