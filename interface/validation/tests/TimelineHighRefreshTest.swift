import Foundation
// Compile with the pinned Lotus preview/PresentationTimeline.swift.
@main struct TimelineHighRefreshTest {
 static func main(){
  AmigaPresentationTimeline.selfTest()
  let interval=141648.0/7093790.0
  var total=0
  for hz in [50,60,90,120,144,165,240] {
   var t=AmigaPresentationTimeline(interval:interval),last:Double?=nil
   var next:UInt64=0
   for i in 0..<(hz*10) {
    let now=Double(i)/Double(hz)
    let newest=UInt64((now/interval).rounded(.down))
    while next<=newest{t.push(next,now:Double(next)*interval);next+=1}
    guard let s=t.select(now:now) else{preconditionFailure("missing frame")}
    let position=Double(s.older)+(s.older==s.newer ? 0:s.phase)
    precondition(s.newer<=newest && s.newer-s.older<=1 && s.phase>=0 && s.phase<=1 && t.fields.count<=6)
    if i>hz/2,let p=last{precondition(abs(position-p-1/(Double(hz)*interval))<1e-7)}
    last=position;total+=1
   }
   t.push(next+10,now:11)
   let x=t.select(now:11.1)!;precondition(x.older==x.newer && x.newer==next+10)
  }
  print("PASS Lotus timeline: \(total) requests, 7 refresh rates, bounded adjacent source fields and discontinuities")
 }
}
