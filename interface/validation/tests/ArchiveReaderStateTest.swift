import Foundation
@main struct ArchiveReaderStateTest {
    static func main(){
        var cases=0
        for count in 0...128 {
            for restored in -2...130 {
                var s=LotusArchiveReaderState(pageCount:count,restoredPage:restored)
                let expected=count>0 ? min(max(0,restored),count-1):0
                precondition(s.pageIndex==expected && s.canGoBack==(count>0 && expected>0) && s.canGoForward==(count>0 && expected<count-1))
                s.previous();precondition(s.pageIndex==max(0,expected-1))
                s.next();precondition(s.pageIndex==(count>0 ? min(max(0,expected-1)+1,count-1):0))
                s.go(to:Int.max);precondition(s.pageIndex==max(0,count-1));s.go(to:Int.min);precondition(s.pageIndex==0)
                for invalid in ["", "0", "-1", "1.5", "99999", "NaN"]{precondition(!s.go(toPageNumber:invalid) && s.pageIndex==0)}
                if count>0{precondition(s.go(toPageNumber:" \(count)\n") && s.pageIndex==count-1)}
                cases+=1
            }
        }
        let suite="LotusArchiveTest."+UUID().uuidString;let defaults=UserDefaults(suiteName:suite)!
        defer{defaults.removePersistentDomain(forName:suite)}
        let idA=String(repeating:"a",count:64),idB=String(repeating:"b",count:64)
        var saved=LotusArchiveReaderState(pageCount:42);saved.go(to:25);saved.save(defaults:defaults,documentID:idA)
        precondition(LotusArchiveReaderState.restore(defaults:defaults,documentID:idA,pageCount:42).pageIndex==25)
        precondition(LotusArchiveReaderState.restore(defaults:defaults,documentID:idA,pageCount:3).pageIndex==2)
        precondition(LotusArchiveReaderState.restore(defaults:defaults,documentID:idB,pageCount:42).pageIndex==0)
        precondition(LotusArchiveReaderState.bookmarkKey(documentID:"/private/file.pdf")==nil)
        precondition(LotusArchiveReaderState.bookmarkKey(documentID:String(repeating:"G",count:64))==nil)
        let widths=[Int.min,-1,0,1,640,2164,8192,16384,16385,Int.max]
        for w in widths{for h in widths{
            let expected=w>0 && h>0 && w<=16384 && h<=16384 && Double(w)*Double(h)<=60_000_000
            precondition(LotusArchiveReaderState.allowedImage(width:w,height:h)==expected);cases+=1
        }}
        precondition(LotusArchiveReaderState.coverFit(width:2000,height:3000,viewportWidth:400,viewportHeight:500)==1.0/6)
        precondition(LotusArchiveReaderState.coverFit(width:1,height:1,viewportWidth:400,viewportHeight:500)==8)
        precondition(LotusArchiveReaderState.coverFit(width:0,height:1,viewportWidth:400,viewportHeight:500)==nil)
        precondition(LotusArchiveReaderState.coverFit(width:1,height:1,viewportWidth:.nan,viewportHeight:500)==nil)
        print("PASS: archive reader \(cases) navigation and dimension scenarios, bookmarks per PDF identity, fit scaling")
    }
}
