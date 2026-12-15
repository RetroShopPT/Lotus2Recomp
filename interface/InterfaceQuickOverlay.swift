import Cocoa

private final class InterfaceQuickDocument: NSView {
    override var isFlipped: Bool { true }
}

/// Generic AppKit overlay: the game supplies a draft and consumes Apply/Cancel.
/// The host owns pausing, settings commits and controller release-to-game policy.
final class InterfaceQuickOverlay: NSView {
    private var draftMenu: InterfaceQuickMenu
    private let palette: InterfacePalette
    private let theme: InterfaceTheme
    private let finishAction: (InterfaceQuickMenu?) -> Void
    private let sampler: (() -> (id: String, mask: UInt8)?)?
    private var finished=false
    private var router=InterfaceInputRouter(), timer:Timer?, monitor:Any?
    private let card=NSView(), scroll=NSScrollView(), list=NSStackView()
    private let status=NSTextField(labelWithString: "")
    private let applyButton=NSButton(title:"Apply & Return",target:nil,action:nil)
    private let cancelButton=NSButton(title:"Cancel",target:nil,action:nil)
    private var rowViews=[NSView](), labels=[NSTextField](), values=[NSTextField]()
    override var acceptsFirstResponder: Bool { true }
    private func color(_ rgb: UInt32) -> NSColor {
        NSColor(srgbRed:CGFloat((rgb>>16)&255)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
    }
    init(menu:InterfaceQuickMenu,theme:InterfaceTheme,sampler:(()->(id:String,mask:UInt8)?)?=nil,
         finished:@escaping(InterfaceQuickMenu?)->Void) {
        self.draftMenu=menu;self.theme=theme;palette=theme.palette;self.sampler=sampler;finishAction=finished
        super.init(frame:.zero)
        wantsLayer=true;layer?.backgroundColor=NSColor.black.withAlphaComponent(0.76).cgColor
        card.wantsLayer=true;card.layer?.cornerRadius=12;card.layer?.backgroundColor=color(palette.background).cgColor
        card.layer?.borderWidth=1;card.layer?.borderColor=color(palette.accent).withAlphaComponent(0.65).cgColor
        setAccessibilityLabel("Quick Settings, game paused")
        makeContents(); refresh()
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    deinit{stopInput()}
    private func label(_ text:String,size:CGFloat,weight:NSFont.Weight = .regular,mono:Bool=false)->NSTextField {
        let t=NSTextField(labelWithString:text);t.font=mono ? .monospacedSystemFont(ofSize:size,weight:weight):.systemFont(ofSize:size,weight:weight)
        t.lineBreakMode = .byTruncatingTail;t.textColor=color(palette.ink)
        return t
    }
    private func adjustButton(_ title:String,index:Int,action:Selector,access:String)->NSButton {
        let b=NSButton(title:title,target:self,action:action);b.tag=index;b.refusesFirstResponder=true
        b.setAccessibilityLabel(access);b.widthAnchor.constraint(equalToConstant:34).isActive=true
        return b
    }
    private func makeContents(){
        let title=label("QUICK SETTINGS",size:22,weight:.heavy,mono:true);title.textColor=color(palette.accent)
        let subtitle=label("INTERFACE ENGINE \(InterfaceEngine.version)  /  GAME PAUSED",size:10,weight:.semibold,mono:true);subtitle.textColor=color(palette.muted)
        let rule=InterfaceCopperRule();rule.theme=theme
        rule.heightAnchor.constraint(equalToConstant:2).isActive=true
        let help=label("↑↓ select   ←→ adjust   A / Return select   B / Esc cancel",size:11,mono:true);help.textColor=color(palette.muted)
        list.orientation = .vertical;list.alignment = .leading;list.spacing=4
        for (i,item) in draftMenu.rows.enumerated(){
            let name=label(item.title,size:13,weight:.medium)
            name.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
            let value=label(item.value.title,size:12,weight:.semibold,mono:true);value.alignment = .right
            value.setAccessibilityLabel(item.title+" value")
            value.widthAnchor.constraint(greaterThanOrEqualToConstant:126).isActive=true
            let left=adjustButton("‹",index:i,action:#selector(decrease(_:)),access:"Decrease "+item.title)
            let right=adjustButton("›",index:i,action:#selector(increase(_:)),access:"Increase "+item.title)
            let line=NSStackView(views:[name,NSView(),left,value,right]);line.orientation = .horizontal;line.alignment = .centerY;line.spacing=6
            line.edgeInsets=NSEdgeInsets(top:3,left:9,bottom:3,right:9)
            line.wantsLayer=true;line.layer?.cornerRadius=6
            list.addArrangedSubview(line);line.widthAnchor.constraint(equalTo:list.widthAnchor).isActive=true
            line.heightAnchor.constraint(equalToConstant:32).isActive=true
            rowViews.append(line);labels.append(name);values.append(value)
        }
        scroll.drawsBackground=false;scroll.hasVerticalScroller=true;scroll.autohidesScrollers=true;scroll.borderType = .noBorder;scroll.scrollerStyle = .overlay
        let document=InterfaceQuickDocument();scroll.documentView=document
        document.translatesAutoresizingMaskIntoConstraints=false;list.translatesAutoresizingMaskIntoConstraints=false
        document.addSubview(list)
        NSLayoutConstraint.activate([
            document.leadingAnchor.constraint(equalTo:scroll.contentView.leadingAnchor),document.trailingAnchor.constraint(equalTo:scroll.contentView.trailingAnchor),document.topAnchor.constraint(equalTo:scroll.contentView.topAnchor),
            list.leadingAnchor.constraint(equalTo:document.leadingAnchor,constant:1),list.trailingAnchor.constraint(equalTo:document.trailingAnchor,constant:-10),list.topAnchor.constraint(equalTo:document.topAnchor),list.bottomAnchor.constraint(equalTo:document.bottomAnchor)
        ])
        status.font=NSFont.systemFont(ofSize:11,weight:.medium);status.textColor=color(palette.muted)
        status.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        for (button,index) in [(applyButton,draftMenu.applyIndex),(cancelButton,draftMenu.cancelIndex)]{
            button.target=self;button.action=#selector(footerAction(_:));button.tag=index;button.refusesFirstResponder=true
            button.wantsLayer=true;button.layer?.cornerRadius=5
        }
        let footer=NSStackView(views:[status,NSView(),cancelButton,applyButton]);footer.orientation = .horizontal;footer.alignment = .centerY;footer.spacing=8
        card.translatesAutoresizingMaskIntoConstraints=false;addSubview(card)
        let preferredWidth=card.widthAnchor.constraint(equalToConstant:620);preferredWidth.priority = .defaultHigh
        let preferredHeight=card.heightAnchor.constraint(equalToConstant:492);preferredHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([card.centerXAnchor.constraint(equalTo:centerXAnchor),card.centerYAnchor.constraint(equalTo:centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo:leadingAnchor,constant:12),card.trailingAnchor.constraint(lessThanOrEqualTo:trailingAnchor,constant:-12),
            card.topAnchor.constraint(greaterThanOrEqualTo:topAnchor,constant:12),card.bottomAnchor.constraint(lessThanOrEqualTo:bottomAnchor,constant:-12),preferredWidth,preferredHeight])
        for v in [title,subtitle,rule,help,scroll,footer]{v.translatesAutoresizingMaskIntoConstraints=false;card.addSubview(v)}
        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo:card.leadingAnchor,constant:18),title.trailingAnchor.constraint(equalTo:card.trailingAnchor,constant:-18),title.topAnchor.constraint(equalTo:card.topAnchor,constant:14),
            subtitle.leadingAnchor.constraint(equalTo:title.leadingAnchor),subtitle.trailingAnchor.constraint(equalTo:title.trailingAnchor),subtitle.topAnchor.constraint(equalTo:title.bottomAnchor,constant:3),
            rule.leadingAnchor.constraint(equalTo:title.leadingAnchor),rule.trailingAnchor.constraint(equalTo:title.trailingAnchor),rule.topAnchor.constraint(equalTo:subtitle.bottomAnchor,constant:8),
            help.leadingAnchor.constraint(equalTo:title.leadingAnchor),help.trailingAnchor.constraint(equalTo:title.trailingAnchor),help.topAnchor.constraint(equalTo:rule.bottomAnchor,constant:7),
            scroll.leadingAnchor.constraint(equalTo:title.leadingAnchor),scroll.trailingAnchor.constraint(equalTo:title.trailingAnchor),scroll.topAnchor.constraint(equalTo:help.bottomAnchor,constant:9),
            footer.leadingAnchor.constraint(equalTo:title.leadingAnchor),footer.trailingAnchor.constraint(equalTo:title.trailingAnchor),footer.bottomAnchor.constraint(equalTo:card.bottomAnchor,constant:-12),scroll.bottomAnchor.constraint(equalTo:footer.topAnchor,constant:-8)
        ])
    }
    private func refresh(){
        for i in draftMenu.rows.indices{
            let selected=draftMenu.focus==i
            rowViews[i].layer?.backgroundColor=color(selected ? palette.selected:palette.sidebar).cgColor
            labels[i].textColor=color(selected ? palette.accent:palette.ink);values[i].textColor=color(selected ? palette.accent:palette.ink)
            values[i].stringValue=draftMenu.rows[i].value.title
        }
        for (b,i) in [(applyButton,draftMenu.applyIndex),(cancelButton,draftMenu.cancelIndex)]{
            let selected=draftMenu.focus==i;b.layer?.borderWidth=selected ? 2:0;b.layer?.borderColor=color(palette.accent).cgColor
            b.contentTintColor=color(selected ? palette.accent:palette.ink)
        }
        status.stringValue=draftMenu.dirty ? "Changes not applied" : "No pending changes"
        if rowViews.indices.contains(draftMenu.focus){let row=rowViews[draftMenu.focus];row.scrollToVisible(row.bounds)}
    }
    @objc private func decrease(_ b:NSButton){if draftMenu.select(b.tag){dispatch(.left)}}
    @objc private func increase(_ b:NSButton){if draftMenu.select(b.tag){dispatch(.right)}}
    @objc private func footerAction(_ b:NSButton){if draftMenu.select(b.tag){dispatch(.confirm)}}
    private func dispatch(_ command:InterfaceCommand){
        guard !finished else{return}
        switch draftMenu.handle(command){
        case .apply:finish(apply:true)
        case .cancel:finish(apply:false)
        default:refresh()
        }
    }
    private func finish(apply:Bool){
        guard !finished else{return};finished=true;stopInput()
        finishAction(apply ? draftMenu:nil)
    }
    private func command(_ key:UInt16,shift:Bool)->InterfaceCommand?{
        switch key{case 123,0:return .left;case 124,2:return .right;case 126,13:return .up;case 125,1:return .down
        case 36,49,76:return .confirm;case 53,122:return .back;case 48:return shift ? .up:.down;default:return nil}
    }
    func startInput(){
        guard monitor==nil,!finished,let w=window else{return}
        // Scoped to the game window only. No global keyboard event monitor.
        monitor=NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp]){[weak self,weak w] event in
            guard let self=self,let w=w,event.window===w,w.isKeyWindow else{return event}
            if !event.modifierFlags.intersection([.command,.control,.option]).isEmpty{return event}
            if event.type == .keyDown,let command=self.command(event.keyCode,shift:event.modifierFlags.contains(.shift)),!event.isARepeat || command.repeats{self.dispatch(command)}
            return nil
        }
        if sampler != nil {
            let t=Timer(timeInterval:1.0/30,repeats:true){[weak self] _ in self?.poll()};timer=t;RunLoop.main.add(t,forMode:.common)
        }
    }
    func stopInput(){
        timer?.invalidate();timer=nil;router.reset()
        if let m=monitor{NSEvent.removeMonitor(m);monitor=nil}
    }
    private func poll(){
        guard !finished,let w=window,w.isVisible,w.isKeyWindow,!w.isMiniaturized,w.attachedSheet==nil,NSApp.isActive else{router.reset();return}
        let sample=sampler?()
        if let action=router.poll(device:sample?.id,mask:sample?.mask ?? 0,now:ProcessInfo.processInfo.systemUptime,active:true){dispatch(action)}
    }
    override func mouseDown(with event:NSEvent){window?.makeFirstResponder(self)}
    override func viewWillMove(toWindow newWindow:NSWindow?){if newWindow==nil{stopInput()};super.viewWillMove(toWindow:newWindow)}
    static func selfTest(){
        _=NSApplication.shared
        let initial=InterfaceQuickMenu((0..<10).map{.init("\($0)","Option \($0)",.percent(0.42))})!
        for size in [NSSize(width:840,height:410),NSSize(width:1440,height:900)] {
            var results=[InterfaceQuickMenu?]()
            let root=NSView(frame:NSRect(origin:.zero,size:size))
            let view=InterfaceQuickOverlay(menu:initial,theme:.demoscene,finished:{results.append($0)})
            view.frame=root.bounds;view.autoresizingMask=[.width,.height];root.addSubview(view);root.layoutSubtreeIfNeeded()
            precondition(view.card.frame.width>0 && view.card.frame.height>0 && view.bounds.insetBy(dx:11,dy:11).contains(view.card.frame))
            precondition(view.scroll.frame.height>100 && view.rowViews.count==10)
            view.dispatch(.right);precondition(results.isEmpty && view.draftMenu.dirty && view.draftMenu.rows[0].value == .percent(0.47))
            view.dispatch(.back);view.dispatch(.back);precondition(results.count==1 && results[0]==nil)
            view.removeFromSuperview()
            let next=InterfaceQuickOverlay(menu:initial,theme:.classic,finished:{results.append($0)})
            next.frame=root.bounds;root.addSubview(next);root.layoutSubtreeIfNeeded()
            let button=NSButton();button.tag=8;next.increase(button)
            next.footerAction(next.applyButton);next.footerAction(next.applyButton)
            precondition(results.count==2 && results[1]?.rows[8].value == .percent(0.47) && results[1]?.changedRows.count==1)
            next.removeFromSuperview()
        }
        print("PASS: native Quick Settings overlay layout, draft adjustment, Apply/Cancel and single close callback")
    }
}
