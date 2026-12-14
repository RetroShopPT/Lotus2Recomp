import Foundation
@main struct HighRefreshTest {
 static func main(){
  var n=0
  for display in [0,50,60,90,120,144,165,240] {
   for requested in NEOHighRefresh.rates + [-1,77] {for enhanced in [false,true] {for pro in [false,true] {
    let maximum=display>0 ? display:60
    let valid=NEOHighRefresh.rates.contains(requested) ? requested:0
    let expected=valid==0 ? (enhanced && !pro ? min(60,maximum):maximum):min(valid,maximum)
    precondition(NEOHighRefresh.target(requested:requested,maximum:display,enhanced:enhanced,promotion:pro)==expected);n+=1
   }}}
  }
  for hz in [60,90,120,144,165,240] {
   var c=NEOFrameCounters(),m=NEOFrameRateMeter();precondition(m.sample(now:0,counters:c)==nil)
   var last:Int = -1
   for frame in 0..<hz {
    let src=frame*50/hz
    if src != last {c.sourceFrame(sequence:UInt64(src),pixels:Data([UInt8(src/2)]));last=src}
    c.presented(sequence:UInt64(src),interpolated:frame*50%hz != 0)
   }
   let x=m.sample(now:1,counters:c)!;precondition(x.rendered==Double(hz) && x.changed==24 && x.source==50 && x.interpolated<=x.rendered)
  }
  var c=NEOFrameCounters();c.sourceFrame(sequence:1,pixels:Data([1]));c.sourceFrame(sequence:1,pixels:Data([2]));c.sourceFrame(sequence:2,pixels:Data([1]));c.sourceFrame(sequence:8,pixels:Data([1]));precondition(c.source==3&&c.changed==0)
  c.presented(sequence:8,interpolated:false);c.presented(sequence:8,interpolated:false);c.presented(sequence:8,interpolated:true);precondition(c.rendered==3&&c.repeated==1&&c.interpolated==1)
  var m=NEOFrameRateMeter();precondition(m.sample(now:0,counters:c)==nil);precondition(m.sample(now:Double.nan,counters:c)==nil);precondition(m.sample(now:2,counters:c)==nil)
  print("PASS HighRefresh \(n) rate policies, PAL 50→60/90/120/144/165/240 synthetic counters, gap/duplicate/reset")
 }
}
