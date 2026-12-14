import Cocoa
import PDFKit
import CryptoKit
import ImageIO

// An explicit local-file viewer. No network fetches, no game-state changes.
// Presented as a sheet of Interface Studio so the game remains paused.
final class LotusArchiveReaderWindow:NSObject {
    private let panel:NSPanel
    private weak var parent:NSWindow?
    private let pdfView:PDFView?
    private let coverScroll:NSScrollView?
    private let coverImage:NSImageView?
    private let defaults:UserDefaults
    private let documentID:String?
    private var state:LotusArchiveReaderState
    private var observer:NSObjectProtocol?
    private let pageField=NSTextField(string:"")
    private let pageLabel=NSTextField(labelWithString:"")
    private var backButton:NSButton?,nextButton:NSButton?
    private var closed=false
    private var presented=false
    private let pdfMode=NSPopUpButton(frame:.zero,pullsDown:false)

    static func validatedImage(_ data:Data,maxPixelSize:Int?=nil)->NSImage? {
        guard let source=CGImageSourceCreateWithData(data as CFData,nil),
              CGImageSourceGetCount(source)==1,
              let props=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],
              let w=(props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let h=(props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
              LotusArchiveReaderState.allowedImage(width:w,height:h) else{return nil}
        let maxDimension=min(max(w,h),max(1,maxPixelSize ?? max(w,h)))
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:maxDimension,
            kCGImageSourceShouldCacheImmediately:true]
        guard let cg=CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else{return nil}
        return NSImage(cgImage:cg,size:NSSize(width:CGFloat(cg.width),height:CGFloat(cg.height)))
    }
    static func validatedPDF(_ data:Data)->PDFDocument? {
        guard let document=PDFDocument(data:data),!document.isLocked,document.pageCount>0,document.pageCount<=1000 else{return nil}
        return document
    }
    init(data:Data,item:LotusArchiveItem,parent:NSWindow,defaults:UserDefaults,documentTitle:String?=nil)throws {
        self.parent=parent;self.defaults=defaults
        panel=NSPanel(contentRect:NSRect(x:0,y:0,width:780,height:560),styleMask:[.titled,.resizable],backing:.buffered,defer:false)
        panel.title="Game Archive — "+(documentTitle ?? item.title);panel.isReleasedWhenClosed=false
        panel.contentMinSize=NSSize(width:620,height:380)
        panel.appearance=NSAppearance(named:.darkAqua)
        if item == .manual {
            guard let document=Self.validatedPDF(data) else{throw LotusGameArchive.ArchiveError.unsupportedFile}
            let id=SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
            documentID=id;state=LotusArchiveReaderState.restore(defaults:defaults,documentID:id,pageCount:document.pageCount)
            let view=PDFView();view.document=document;view.displayMode = .singlePage;view.displayDirection = .vertical
            view.autoScales=true;view.backgroundColor=NSColor(white:0.11,alpha:1)
            view.setAccessibilityLabel(documentTitle ?? "Original manual pages")
            pdfView=view;coverScroll=nil;coverImage=nil
        }else{
            guard let image=Self.validatedImage(data) else{throw LotusGameArchive.ArchiveError.unsupportedFile}
            documentID=nil;state=LotusArchiveReaderState(pageCount:0)
            let view=NSImageView(frame:NSRect(origin:.zero,size:image.size));view.image=image
            view.imageScaling = .scaleProportionallyUpOrDown;view.setAccessibilityLabel(item.title)
            let scroll=NSScrollView();scroll.hasVerticalScroller=true;scroll.hasHorizontalScroller=true
            scroll.autohidesScrollers=true;scroll.allowsMagnification=true;scroll.minMagnification=0.01;scroll.maxMagnification=8
            scroll.documentView=view;scroll.backgroundColor=NSColor(white:0.11,alpha:1)
            pdfView=nil;coverScroll=scroll;coverImage=view
        }
        super.init();makeContents()
        if let pdf=pdfView {
            observer=NotificationCenter.default.addObserver(forName:.PDFViewPageChanged,object:pdf,queue:.main){[weak self] _ in self?.syncPage()}
        }
    }
    deinit{if let observer=observer{NotificationCenter.default.removeObserver(observer)}}
    private func button(_ title:String,_ action:Selector)->NSButton{NSButton(title:title,target:self,action:action)}
    private func makeContents(){
        let root=NSView();panel.contentView=root
        let close=button("Return to Archive",#selector(closeReader));close.keyEquivalent="\u{1b}"
        let fit=button("Fit",#selector(fitReader));let less=button("−",#selector(zoomOut));let more=button("+",#selector(zoomIn))
        less.setAccessibilityLabel("Zoom out");more.setAccessibilityLabel("Zoom in")
        var tools:[NSView]=[less,fit,more]
        if pdfView != nil {
            let previous=button("‹",#selector(previousPage));previous.setAccessibilityLabel("Previous page");backButton=previous
            let next=button("›",#selector(nextPage));next.setAccessibilityLabel("Next page");nextButton=next
            pageField.target=self;pageField.action=#selector(jumpPage);pageField.alignment = .center
            pageField.setAccessibilityLabel("Page number");pageField.widthAnchor.constraint(equalToConstant:52).isActive=true
            pageLabel.font=NSFont.monospacedDigitSystemFont(ofSize:12,weight:.medium)
            pdfMode.addItems(withTitles:["Single page","Facing pages","Continuous"]);pdfMode.target=self;pdfMode.action=#selector(changeMode)
            tools += [previous,pageField,next,pageLabel,pdfMode]
        }
        tools += [NSView(),close]
        let toolbar=NSStackView(views:tools);toolbar.orientation = .horizontal;toolbar.alignment = .centerY;toolbar.spacing=6
        guard let documentView:NSView = (pdfView as NSView?) ?? coverScroll else{return}
        for view in [toolbar,documentView]{view.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(view)}
        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo:root.topAnchor,constant:12),toolbar.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:12),toolbar.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-12),
            documentView.topAnchor.constraint(equalTo:toolbar.bottomAnchor,constant:10),documentView.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:8),documentView.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-8),documentView.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-8)
        ])
        refreshButtons()
    }
    func show(){
        guard let parent=parent,parent.attachedSheet==nil,!closed else{return}
        let initial=state.pageIndex
        parent.beginSheet(panel){[weak self] _ in self?.finish()}
        panel.contentView?.layoutSubtreeIfNeeded()
        if pdfView != nil{go(to:initial)}
        fitReader();presented=true
    }
    private func finish(){
        if !closed {
            closed=true;presented=false
            if let id=documentID{state.save(defaults:defaults,documentID:id)}
            if let observer=observer{NotificationCenter.default.removeObserver(observer);self.observer=nil}
        }
        panel.orderOut(nil)
    }
    func close(){
        guard !closed else{return}
        // End the sheet before ordering it out; the completion also handles external dismissal.
        if let parent=parent,parent.attachedSheet === panel{parent.endSheet(panel)}
        finish()
    }
    var isClosed:Bool{closed}
    @objc private func closeReader(){close()}
    private func refreshButtons(){
        pageField.stringValue=state.pageCount>0 ? String(state.pageIndex+1):""
        pageLabel.stringValue=state.pageLabel;backButton?.isEnabled=state.canGoBack;nextButton?.isEnabled=state.canGoForward
    }
    private func syncPage(){
        guard presented,!closed,let pdf=pdfView,let doc=pdf.document,let page=pdf.currentPage else{return}
        let index=doc.index(for:page);guard (0..<state.pageCount).contains(index) else{return}
        state.go(to:index);refreshButtons()
        if let id=documentID{state.save(defaults:defaults,documentID:id)}
    }
    private func go(to index:Int){
        guard let pdf=pdfView,let doc=pdf.document,state.pageCount>0 else{return}
        state.go(to:index);if let page=doc.page(at:state.pageIndex){pdf.go(to:page)}
        refreshButtons();if let id=documentID{state.save(defaults:defaults,documentID:id)}
    }
    @objc private func previousPage(){state.previous();go(to:state.pageIndex)}
    @objc private func nextPage(){state.next();go(to:state.pageIndex)}
    @objc private func jumpPage(){
        if state.go(toPageNumber:pageField.stringValue){go(to:state.pageIndex)}else{refreshButtons();NSSound.beep()}
    }
    @objc private func changeMode(){
        guard let pdf=pdfView else{return}
        let index=state.pageIndex
        presented=false
        switch pdfMode.indexOfSelectedItem{case 1:pdf.displayMode = .twoUp;case 2:pdf.displayMode = .singlePageContinuous;default:pdf.displayMode = .singlePage}
        pdf.autoScales=true;go(to:index);presented=true
    }
    @objc private func fitReader(){
        if let pdf=pdfView{pdf.autoScales=true;return}
        guard let scroll=coverScroll,let image=coverImage,let factor=LotusArchiveReaderState.coverFit(width:Double(image.bounds.width),height:Double(image.bounds.height),viewportWidth:Double(scroll.contentSize.width),viewportHeight:Double(scroll.contentSize.height)) else{return}
        scroll.magnification=CGFloat(factor)
    }
    private func zoom(_ factor:CGFloat){
        if let pdf=pdfView{pdf.autoScales=false;pdf.scaleFactor=min(pdf.maxScaleFactor,max(pdf.minScaleFactor,pdf.scaleFactor*factor));return}
        if let scroll=coverScroll{scroll.magnification=min(scroll.maxMagnification,max(scroll.minMagnification,scroll.magnification*factor))}
    }
    @objc private func zoomOut(){zoom(0.8)}
    @objc private func zoomIn(){zoom(1.25)}
    // Native smoke test: synthetic local media only, no real game archive or I/O.
    static func selfTest(){
        let pixel=Data(base64Encoded:"iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAGUlEQVR4nGPUqHBjIAUwkaR6VMOohiGlAQDypAEGXrArxgAAAABJRU5ErkJggg==")!
        guard let image=validatedImage(pixel,maxPixelSize:32) else{preconditionFailure("ImageIO fixture could not decode")}
        let document=PDFDocument()
        guard let a=PDFPage(image:image),let b=PDFPage(image:image) else{preconditionFailure("PDF fixture could not create pages")}
        document.insert(a,at:0);document.insert(b,at:1)
        guard let data=document.dataRepresentation(),let decoded=validatedPDF(data) else{preconditionFailure("PDF fixture could not decode")}
        precondition(decoded.pageCount==2 && validatedPDF(Data())==nil && validatedImage(Data())==nil)
        print("PASS: native archive PDFKit / ImageIO synthetic decode")
    }
}
