import Foundation

// Source-version notification only. Never fetch, launch, or install a binary.
struct AmigaUpdateVersion:Comparable {
    let parts:[Int]
    init?(_ string:String){
        let fields=string.split(separator:".",omittingEmptySubsequences:false)
        guard (2...3).contains(fields.count),
              fields.allSatisfy({!$0.isEmpty && $0.count<=4 && $0.utf8.allSatisfy{(48...57).contains($0)}}) else{return nil}
        let p=fields.compactMap{Int($0)};guard p.count==fields.count else{return nil}
        parts=p+[Int](repeating:0,count:3-p.count)
    }
    static func <(a:Self,b:Self)->Bool{a.parts.lexicographicallyPrecedes(b.parts)}
}
struct AmigaUpdateFeed:Decodable {
    let schema:Int,channel:String,version:String,notes:String
    static func parse(_ data:Data)->Self?{
        guard data.count<=16_384,let feed=try? JSONDecoder().decode(Self.self,from:data),
              feed.schema==1,feed.channel=="hybrid",AmigaUpdateVersion(feed.version) != nil,
              feed.notes.count<=600 else{return nil}
        return feed
    }
}
enum AmigaUpdateCheck {
    static func shouldCheck(enabled:Bool,last:Double,now:Double)->Bool{
        enabled && now.isFinite && (!last.isFinite || last<=0 || now<last || now-last>=86_400)
    }
    static func fetch(from url:URL,completion:@escaping(AmigaUpdateFeed?)->Void){
        guard url.scheme=="https" else{completion(nil);return}
        let c=URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest=8;c.timeoutIntervalForResource=12
        c.httpCookieStorage=nil;c.urlCredentialStorage=nil
        let session=URLSession(configuration:c)
        var request=URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData)
        request.setValue("application/json",forHTTPHeaderField:"Accept")
        session.dataTask(with:request){data,response,error in
            defer{session.finishTasksAndInvalidate()}
            guard error==nil,let h=response as? HTTPURLResponse,h.statusCode==200,h.url==url,
                  let data=data else{completion(nil);return}
            completion(AmigaUpdateFeed.parse(data))
        }.resume()
    }
    static func selfTest(){
        precondition(AmigaUpdateVersion("0.9")! < AmigaUpdateVersion("0.21")!)
        precondition(AmigaUpdateVersion("0.21")! == AmigaUpdateVersion("0.21.0")!)
        precondition(AmigaUpdateVersion("0.21-beta")==nil && AmigaUpdateVersion("1..0")==nil)
        let good=Data(#"{"schema":1,"channel":"hybrid","version":"0.21","notes":"New chrome"}"#.utf8)
        precondition(AmigaUpdateFeed.parse(good)?.version=="0.21")
        precondition(AmigaUpdateFeed.parse(Data(#"{"schema":1,"channel":"other","version":"0.21","notes":""}"#.utf8))==nil)
        precondition(AmigaUpdateFeed.parse(Data(repeating:32,count:16_385))==nil)
        precondition(!shouldCheck(enabled:false,last:0,now:100))
        precondition(shouldCheck(enabled:true,last:0,now:100))
        precondition(!shouldCheck(enabled:true,last:100,now:200))
        precondition(shouldCheck(enabled:true,last:100,now:86_500))
        print("PASS: update version ordering, bounded feed validation, opt-out and daily check policy")
    }
}
