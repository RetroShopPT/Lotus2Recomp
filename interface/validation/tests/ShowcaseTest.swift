import Foundation
@main struct ShowcaseTest {
 static func main()throws{
  let reviews=LotusPressReview.original1991
  precondition(reviews.count==12 && Set(reviews.map{$0.magazine}).count==12)
  precondition(reviews.allSatisfy{$0.date.contains("1991") && ($0.archive?.scheme ?? "https")=="https"})
  precondition(reviews.first(where:{$0.magazine=="ACE"})?.score=="790/1000")
  precondition(reviews.filter{$0.archive==nil}.count==3)
  let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer{try? FileManager.default.removeItem(at:folder)}
  let press=LotusPressArchive(folder:folder)
  precondition(press.slot(-1)==nil && press.slot(reviews.count)==nil)
  let slots=(0..<reviews.count).map{press.slot($0)!}
  precondition(Set(slots.map{$0.folder}).count==reviews.count)
  for i in slots.indices{let fixture=Data("%PDF-1.7 review fixture \(i)".utf8);let stored=try slots[i].store(fixture,item:.manual);let read=try slots[i].read(stored,item:.manual);precondition(read==fixture)}
  var cases=0
  for k in -2400...2400{
   let t=Double(k)/10,scene=LotusShowcaseTimeline.scene(Double(k)/10)
   precondition((0..<4).contains(scene));precondition(LotusShowcaseTimeline.scene(LotusShowcaseTimeline.nextScene(t))==(scene+1)%4)
   for count in [0,1,7,48,96,97]{let i=LotusShowcaseTimeline.frameIndex(t,count:count);if count==0 || count>96{precondition(i==nil)}else{precondition((0..<count).contains(i!))};cases+=1}
  }
  for t in [Double.nan,.infinity,-.infinity,-1]{precondition(LotusShowcaseTimeline.scene(t)==0);precondition(LotusShowcaseTimeline.frameIndex(t,count:3)==0)}
  let frame=Data(repeating:0x42,count:LotusAttractCapture.bytes),other=Data(repeating:0xFE,count:LotusAttractCapture.bytes)
  var c=LotusAttractCapture()
  precondition(!c.recording && c.frames.isEmpty && !c.offer(frame,now:0,sequence:1,valid:true))
  for t in [Double.nan,.infinity,-.infinity,-1,Double.greatestFiniteMagnitude]{precondition(!c.start(now:t))}
  precondition(c.start(now:10))
  precondition(!c.offer(frame,now:10,sequence:1,valid:false));precondition(!c.offer(Data([0]),now:10,sequence:1,valid:true))
  precondition(c.offer(frame,now:10,sequence:1,valid:true));precondition(!c.offer(other,now:10.1,sequence:2,valid:true));precondition(!c.offer(other,now:10.125,sequence:1,valid:true));precondition(c.offer(other,now:10.125,sequence:2,valid:true))
  precondition(c.frames==[frame,other]);c.stop();precondition(c.frames.count==2 && !c.recording && !c.offer(frame,now:11,sequence:3,valid:true))
  precondition(c.start(now:20));precondition(c.frames.isEmpty);precondition(c.offer(frame,now:20,sequence:10,valid:true));precondition(c.offer(other,now:29,sequence:200,valid:true));precondition(c.frames.count==2);c.expire(now:32);precondition(!c.recording && c.frames.count==2)
  precondition(c.start(now:40))
  for i in 0..<LotusAttractCapture.maxFrames{precondition(c.offer(frame,now:40+Double(i)*LotusAttractCapture.interval,sequence:UInt64(i+1),valid:true));cases+=1}
  precondition(!c.recording && c.frames.count==96 && c.frames.reduce(0,{$0+$1.count})==24_576_000);precondition(!c.offer(other,now:52,sequence:97,valid:true));c.clear();precondition(c.frames.isEmpty)
  precondition(c.start(now:60));c.expire(now:59);precondition(!c.recording);precondition(c.start(now:60));c.expire(now:.nan);precondition(!c.recording)
  print("PASS: showcase press metadata, isolated local review slots, \(cases) timeline/replay/capture cases, immutable RGBA, rate and memory bounds, expiry, no synthetic backfill")
 }
}
