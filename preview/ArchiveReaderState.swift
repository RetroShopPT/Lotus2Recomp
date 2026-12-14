import Foundation

// Portable model for an offline manual viewer. PDFKit remains the renderer.
struct LotusArchiveReaderState: Equatable {
    private(set) var pageCount: Int
    private(set) var pageIndex: Int
    init(pageCount: Int, restoredPage: Int = 0) {
        self.pageCount = max(0, pageCount)
        self.pageIndex = self.pageCount > 0 ? min(max(0, restoredPage), self.pageCount-1) : 0
    }
    var canGoBack: Bool { pageCount > 0 && pageIndex > 0 }
    var canGoForward: Bool { pageCount > 0 && pageIndex < pageCount-1 }
    var pageLabel: String { pageCount == 0 ? "No pages" : "\(pageIndex+1) / \(pageCount)" }
    mutating func go(to index: Int) { pageIndex = pageCount > 0 ? min(max(0,index),pageCount-1) : 0 }
    mutating func previous() { if canGoBack { go(to: pageIndex-1) } }
    mutating func next() { if canGoForward { go(to: pageIndex+1) } }
    mutating func go(toPageNumber value: String) -> Bool {
        guard let number=Int(value.trimmingCharacters(in:.whitespacesAndNewlines)),number>0,number<=pageCount else{return false}
        go(to:number-1);return true
    }
    static func bookmarkKey(documentID:String)->String? {
        // Identity is a lowercase SHA-256 string, not a local file path or a URL.
        guard documentID.utf8.count==64, documentID.utf8.allSatisfy({(48...57).contains($0)||(97...102).contains($0)}) else{return nil}
        return "InterfaceStudio.ArchivePage.v1."+documentID
    }
    static func restore(defaults:UserDefaults,documentID:String,pageCount:Int)->Self {
        let saved=bookmarkKey(documentID:documentID).map{defaults.integer(forKey:$0)} ?? 0
        return Self(pageCount:pageCount,restoredPage:saved)
    }
    func save(defaults:UserDefaults,documentID:String){
        guard pageCount>0,let key=Self.bookmarkKey(documentID:documentID) else{return}
        defaults.set(pageIndex,forKey:key)
    }
    // Reject malformed / enormous images before full decode. Division avoids overflow.
    static func allowedImage(width:Int,height:Int)->Bool {
        let limit=60_000_000
        return width>0 && height>0 && width<=16_384 && height<=16_384 && width<=limit/height
    }
    static func coverFit(width:Double,height:Double,viewportWidth:Double,viewportHeight:Double)->Double? {
        guard [width,height,viewportWidth,viewportHeight].allSatisfy({$0.isFinite && $0>0}) else{return nil}
        return min(8,max(0.01,min(viewportWidth/width,viewportHeight/height)))
    }
}
