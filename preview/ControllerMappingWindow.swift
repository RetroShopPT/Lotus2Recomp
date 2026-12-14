import Cocoa

/// Main-thread mapping editor. Captures one input after neutral, edits a
/// draft per model, and commits only through Save. No gameplay is run here.
final class AmigaControllerMappingWindow:NSWindowController,NSWindowDelegate {
    private var draft:AmigaControllerProfiles
    private let sampler:()->[AmigaControllerSample],saved:(AmigaControllerProfiles)->Void,closed:()->Void
    private let hidFire:Int
    private let diagnose:((AmigaControllerSample)->String)?
    private let pressure:((AmigaControllerSample)->String)?,rumble:((AmigaControllerSample)->String)?
    private let adapterInfo=NSTextField(labelWithString:"")
    private let adapterControls=NSStackView()
    private var adapterReports:[String:String]=[:]
    private var samples:[AmigaControllerSample]=[],selected:String?
    private var populated=false
    private var slot=0,captureIndex:Int?,wizard=false,capture=AmigaInputCapture()
    private var tester=AmigaControllerRuntime()
    private var timer:Timer?
    private let devices=NSPopUpButton(),rows=NSStackView(),live=NSTextField(labelWithString:"Connect a controller"),prompt=NSTextField(labelWithString:"Select a controller.")
    private var labels:[NSButton]=[]
    init(profiles:AmigaControllerProfiles,hidFire:Int,sampler:@escaping()->[AmigaControllerSample],saved:@escaping(AmigaControllerProfiles)->Void,diagnose:((AmigaControllerSample)->String)?=nil,pressure:((AmigaControllerSample)->String)?=nil,rumble:((AmigaControllerSample)->String)?=nil,closed:@escaping()->Void){
        draft=profiles;self.hidFire=hidFire;self.sampler=sampler;self.saved=saved;self.diagnose=diagnose;self.pressure=pressure;self.rumble=rumble;self.closed=closed
        let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:940,height:555),styleMask:[.titled,.closable,.utilityWindow],backing:.buffered,defer:false)
        panel.title="AmigaRecompKit — Controller Mapping";panel.isReleasedWhenClosed=false
        super.init(window:panel);panel.delegate=self;AmigaDemosceneTheme.apply(panel)
        let title=NSTextField(labelWithString:"Define Joystick Buttons")
        AmigaDemosceneTheme.heading(title)
        devices.target=self;devices.action=#selector(deviceChanged(_:))
        devices.widthAnchor.constraint(greaterThanOrEqualToConstant:380).isActive=true
        let tabs=NSSegmentedControl(labels:["Primary","Alternate"],trackingMode:.selectOne,target:self,action:#selector(slotChanged(_:)));tabs.selectedSegment=0
        let tools=NSStackView(views:[NSButton(title:"Define all",target:self,action:#selector(defineAll)),NSButton(title:"Skip",target:self,action:#selector(skip)),NSButton(title:"Cancel assign",target:self,action:#selector(cancelAssign)),NSView(),tabs])
        tools.orientation = .horizontal
        rows.orientation = .vertical;rows.alignment = .leading;rows.spacing=9
        prompt.font=NSFont.systemFont(ofSize:13,weight:.medium)
        live.font=NSFont.monospacedSystemFont(ofSize:11,weight:.regular)
        live.lineBreakMode = .byTruncatingTail
        let info=NSTextField(wrappingLabelWithString:"Hold: press to repeat, release to stop; Classic AutoFire = 3 on / 3 off frames. Toggle: tap on/off. Timed Hold: minimum on-time after a tap. Use separate manual and turbo bindings. For Bliss-Box host turbo, disable adapter turbo separately; adapter-owned mode bypasses all host macros.")
        info.font=NSFont.systemFont(ofSize:11);info.textColor = .secondaryLabelColor
        let footer=NSStackView(views:[NSButton(title:"Reset this model",target:self,action:#selector(resetModel)),NSView(),NSButton(title:"Cancel",target:self,action:#selector(cancel)),NSButton(title:"Save",target:self,action:#selector(save))])
        footer.orientation = .horizontal
        (footer.arrangedSubviews.last as? NSButton)?.keyEquivalent="\r"
        adapterControls.orientation = .horizontal;adapterControls.spacing=8
        adapterInfo.font=NSFont.monospacedSystemFont(ofSize:11,weight:.regular)
        adapterInfo.lineBreakMode = .byTruncatingTail
        let rule=AmigaDemosceneTheme.rule()
        let root=NSStackView(views:[title,rule,devices,adapterControls,adapterInfo,tools,rows,prompt,live,info,NSView(),footer])
        root.orientation = .vertical;root.alignment = .leading;root.spacing=11;root.edgeInsets=NSEdgeInsets(top:20,left:22,bottom:20,right:22)
        panel.contentView=root
        for v in [rule,adapterControls,adapterInfo,tools,rows,prompt,live,info,footer]{v.widthAnchor.constraint(equalTo:root.widthAnchor,constant:-44).isActive=true}
        poll()
        let t=Timer(timeInterval:1.0/30,repeats:true){[weak self] _ in self?.poll()}
        RunLoop.main.add(t,forMode:.common);timer=t
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    private var current:AmigaControllerSample?{samples.first{$0.connection==selected}}
    private func profile(_ sample:AmigaControllerSample)->AmigaControllerProfile{draft.models[sample.model] ?? .defaults(for:sample,hidFire:hidFire)}
    private func edit(_ index:Int,_ change:(inout AmigaInputBinding)->Void){
        guard let sample=current,(0..<10).contains(index) else{return}
        var p=profile(sample);change(&p.bindings[index]);p.normalize();draft.models[sample.model]=p
        tester.reset()
    }
    private func menu(_ values:[String],index:Int,tag:Int,action:Selector,width:CGFloat)->NSPopUpButton{
        let p=NSPopUpButton();p.addItems(withTitles:values);p.selectItem(at:index);p.tag=tag;p.target=self;p.action=action
        p.widthAnchor.constraint(equalToConstant:width).isActive=true;return p
    }
    private func button(_ title:String,index:Int,action:Selector,width:CGFloat)->NSButton{
        let b=NSButton(title:title,target:self,action:action);b.tag=index
        b.widthAnchor.constraint(equalToConstant:width).isActive=true;return b
    }
    private func render(){
        for v in rows.arrangedSubviews{rows.removeArrangedSubview(v);v.removeFromSuperview()};labels=[]
        for v in adapterControls.arrangedSubviews{adapterControls.removeArrangedSubview(v);v.removeFromSuperview()}
        adapterControls.isHidden=true;adapterInfo.isHidden=true
        guard let sample=current else{
            rows.addArrangedSubview(NSTextField(labelWithString:"No controller detected on the selected backend."));return
        }
        let p=profile(sample)
        if let port=sample.blissBoxPort {
            adapterControls.isHidden=false;adapterInfo.isHidden=false
            let read=NSButton(title:"Read adapter status",target:self,action:#selector(readAdapter))
            read.isEnabled=diagnose != nil
            let owner=NSButton(checkboxWithTitle:"Adapter turbo only (disable host macros)",target:self,action:#selector(ownerChanged(_:)))
            owner.state=p.adapterManagedTurbo==true ? .on:.off
            adapterControls.addArrangedSubview(read)
            let pressureButton=NSButton(title:"Pressure snapshot",target:self,action:#selector(readPressure))
            pressureButton.isEnabled=pressure != nil
            let rumbleButton=NSButton(title:"Rumble test",target:self,action:#selector(testRumble))
            rumbleButton.isEnabled=rumble != nil
            adapterControls.addArrangedSubview(pressureButton);adapterControls.addArrangedSubview(rumbleButton);adapterControls.addArrangedSubview(owner)
            adapterInfo.stringValue=adapterReports[sample.connection] ?? "Bliss-Box USB port "+String(port)+" • status not read; use HID mode"
        }
        let bypass=p.adapterManagedTurbo==true && sample.blissBoxPort != nil
        for action in AmigaInputAction.allCases {
            let i=action.rawValue+slot*5,b=p.bindings[i]
            let name=NSTextField(labelWithString:action.title);name.widthAnchor.constraint(equalToConstant:58).isActive=true
            let source=b.sources.isEmpty ? "Unassigned":b.sources.map{sample.label($0)}.joined(separator:" / ")
            let assign=button(source,index:i,action:#selector(assign(_:)),width:185);assign.toolTip="Press to assign a physical input";labels.append(assign)
            let mode=menu(AmigaButtonMode.allCases.map{$0.title},index:AmigaButtonMode.allCases.firstIndex(of:b.mode)!,tag:i,action:#selector(modeChanged(_:)),width:125)
            let rate=menu(["AutoFire off"]+(1...25).map{"\($0) Hz"}+["Classic AutoFire"],index:b.classicCadence==true ? 26:b.autoFireHz,tag:i,action:#selector(rateChanged(_:)),width:157)
            let duration=menu(Self.holdChoices.map{"Hold \($0) ms"},index:Self.holdChoices.firstIndex(of:b.holdMs) ?? 2,tag:i,action:#selector(durationChanged(_:)),width:125)
            mode.isEnabled = !bypass;rate.isEnabled = !bypass;duration.isEnabled = !bypass && b.mode == .hold
            let line=NSStackView(views:[name,assign,button("Clear",index:i,action:#selector(clear(_:)),width:65),mode,rate,duration])
            line.orientation = .horizontal;line.alignment = .centerY;line.spacing=8
            rows.addArrangedSubview(line)
        }
    }
    private static let holdChoices=[20,100,250,500,1000,2000,5000]
    private func begin(_ index:Int,all:Bool){
        guard current != nil else{return}
        captureIndex=index;wizard=all;capture=AmigaInputCapture()
        prompt.stringValue="Release all inputs, then press "+AmigaInputAction.allCases[index%5].title+"."
    }
    private func advance(){
        guard let i=captureIndex else{return}
        if wizard && i%5<4{begin(i+1,all:true)}
        else{captureIndex=nil;wizard=false;prompt.stringValue="Assignment ready. Save to apply."}
        render()
    }
    private func poll(){
        let next=sampler()
        if !populated || samples.map({$0.connection}) != next.map({$0.connection}){
            populated=true
            let previous=selected
            samples=next
            adapterReports=adapterReports.filter{pair in samples.contains{$0.connection==pair.key}}
            if !samples.contains(where:{$0.connection==previous}){selected=samples.first?.connection;captureIndex=nil;wizard=false;tester.reset()}
            devices.removeAllItems()
            if samples.isEmpty{devices.addItem(withTitle:"No controller connected");devices.isEnabled=false}
            else {
                devices.isEnabled=true
                devices.addItems(withTitles:samples.enumerated().map{"\($0.offset+1). \($0.element.name)  [\($0.element.model)]"})
                if let i=samples.firstIndex(where:{$0.connection==selected}){devices.selectItem(at:i)}
            }
            render()
        } else {samples=next}
        guard let sample=current else{live.stringValue="No controller • output neutral";return}
        if window?.isKeyWindow==true{captureSample(sample)}
        else{tester.reset()}
        let frame=UInt64(max(0,ProcessInfo.processInfo.systemUptime)*50)
        let output=tester.output(sample,profile:profile(sample),frame:frame)
        let active=sample.active.sorted().map{sample.label($0)}.joined(separator:", ")
        let virtual=AmigaInputAction.allCases.filter{output & $0.mask != 0}.map{$0.title}.joined(separator:", ")
        live.stringValue="INPUT: \(active.isEmpty ? "—":active)     OUTPUT: \(virtual.isEmpty ? "—":virtual)"
    }
    private func captureSample(_ sample:AmigaControllerSample){
        guard let i=captureIndex,sample.connection==selected else{return}
        if let code=capture.next(sample.active){edit(i){$0.sources=[code]};advance()}
    }
    @objc private func deviceChanged(_ p:NSPopUpButton){
        guard samples.indices.contains(p.indexOfSelectedItem) else{return}
        selected=samples[p.indexOfSelectedItem].connection;cancelAssign();tester.reset();render()
    }
    @objc private func slotChanged(_ s:NSSegmentedControl){slot=max(0,min(1,s.selectedSegment));cancelAssign();render()}
    @objc private func defineAll(){begin(slot*5,all:true)}
    @objc private func assign(_ b:NSButton){begin(b.tag,all:false)}
    @objc private func skip(){advance()}
    @objc private func cancelAssign(){captureIndex=nil;wizard=false;prompt.stringValue="Choose an action or Define all."}
    @objc private func clear(_ b:NSButton){edit(b.tag){$0.sources=[]};render()}
    @objc private func modeChanged(_ p:NSPopUpButton){
        guard AmigaButtonMode.allCases.indices.contains(p.indexOfSelectedItem) else{return}
        edit(p.tag){$0.mode=AmigaButtonMode.allCases[p.indexOfSelectedItem];if $0.mode == .classicHold{$0.classicCadence=true;$0.autoFireHz=0}}
        render()
    }
    @objc private func rateChanged(_ p:NSPopUpButton){
        let n=p.indexOfSelectedItem;guard (0...26).contains(n) else{return}
        edit(p.tag){b in
            b.classicCadence=n==26 ? true:nil
            b.autoFireHz=n==26 ? 0:n
            if n==26 && b.mode == .normal{b.mode = .classicHold}
            if n==0 && b.mode == .classicHold{b.mode = .normal}
        };render()
    }
    @objc private func ownerChanged(_ button:NSButton){
        guard let sample=current,sample.blissBoxPort != nil else{return}
        var p=profile(sample);p.adapterManagedTurbo=button.state == .on
        draft.models[sample.model]=p;tester.reset();cancelAssign();render()
    }
    @objc private func readAdapter(){
        guard let sample=current,sample.blissBoxPort != nil,let diagnose=diagnose else{return}
        cancelAssign();tester.reset()
        let result=diagnose(sample);adapterReports[sample.connection]=result
        adapterInfo.stringValue=result
    }
    @objc private func readPressure(){
        guard let sample=current,sample.blissBoxPort != nil,let pressure=pressure else{return}
        cancelAssign();tester.reset();adapterInfo.stringValue=pressure(sample)
    }
    @objc private func testRumble(){
        guard let sample=current,sample.blissBoxPort != nil,let rumble=rumble else{return}
        cancelAssign();tester.reset();adapterInfo.stringValue=rumble(sample)
    }
    @objc private func durationChanged(_ p:NSPopUpButton){edit(p.tag){$0.holdMs=Self.holdChoices[p.indexOfSelectedItem]}}
    @objc private func resetModel(){guard let sample=current else{return};draft.models.removeValue(forKey:sample.model);cancelAssign();tester.reset();render()}
    @objc private func cancel(){window?.close()}
    @objc private func save(){draft.normalize();saved(draft);window?.close()}
    func windowWillClose(_ notification:Notification){timer?.invalidate();timer=nil;closed()}
    deinit{timer?.invalidate()}
    static func selfTest(){
        _=NSApplication.shared
        let s=AmigaControllerSample(model:"HID:1234:5678",connection:"test",name:"Synthetic",buttons:0,directions:0,gameController:false)
        var saved:AmigaControllerProfiles?,closed=0
        let panel=AmigaControllerMappingWindow(profiles:AmigaControllerProfiles(),hidFire:1,sampler:{[s]},saved:{saved=$0},closed:{closed+=1})
        precondition(panel.current==s && panel.labels.count==5)
        panel.defineAll();precondition(panel.captureIndex==0)
        let press=AmigaControllerSample(model:s.model,connection:s.connection,name:s.name,buttons:1<<63,directions:0,gameController:false)
        panel.captureSample(press);precondition(panel.captureIndex==0)
        panel.captureSample(s);panel.captureSample(press);precondition(panel.captureIndex==1)
        panel.captureSample(press);precondition(panel.captureIndex==1)
        panel.skip();precondition(panel.captureIndex==2);panel.cancelAssign()
        panel.edit(4){$0.mode = .toggle;$0.autoFireHz=10}
        panel.slot=1;panel.render();panel.edit(9){$0.sources=[2];$0.mode = .hold;$0.holdMs=500}
        panel.window?.contentView?.layoutSubtreeIfNeeded()
        panel.save()
        precondition(saved?.models[s.model]?.bindings[0].sources==[64] && saved?.models[s.model]?.bindings[4].autoFireHz==10)
        precondition(saved?.models[s.model]?.bindings[9].holdMs==500 && closed==1)
        var cancelledSave=false
        let absent=AmigaControllerMappingWindow(profiles:AmigaControllerProfiles(),hidFire:1,sampler:{[]},saved:{_ in cancelledSave=true},closed:{})
        precondition(absent.current==nil && absent.devices.numberOfItems==1 && !absent.devices.isEnabled)
        absent.cancel();precondition(!cancelledSave)
        let gpa=AmigaControllerSample(model:"HID:16D0:0D04",connection:"GPA",name:"GPA.1",buttons:0,directions:0,gameController:false)
        var calls=0,pressureCalls=0,rumbleCalls=0,gpaSaved:AmigaControllerProfiles?
        let adapter=AmigaControllerMappingWindow(profiles:AmigaControllerProfiles(),hidFire:0,sampler:{[gpa]},saved:{gpaSaved=$0},diagnose:{_ in calls+=1;return "GPA-class • FW 4.86 • type 07"},pressure:{_ in pressureCalls+=1;return "Pressure snapshot"},rumble:{_ in rumbleCalls+=1;return "Rumble submitted"},closed:{})
        precondition(!adapter.adapterInfo.isHidden && calls==0)
        adapter.readAdapter();precondition(calls==1 && adapter.adapterInfo.stringValue.contains("4.86"))
        precondition(pressureCalls==0 && rumbleCalls==0)
        adapter.readPressure();precondition(pressureCalls==1 && adapter.adapterInfo.stringValue=="Pressure snapshot")
        adapter.testRumble();precondition(rumbleCalls==1 && adapter.adapterInfo.stringValue=="Rumble submitted")
        precondition(BlissBoxNativeInfo.name(27)=="SNES" && BlissBoxNativeInfo.name(255)=="Unknown type")
        precondition(BlissBoxNativeInfo.pressureText(Array(repeating:255,count:12)).contains("R2:255"))
        precondition(BlissBoxNativeInfo.pressureText([])=="Pressure unavailable")

        let owner=NSButton();owner.state = .on;adapter.ownerChanged(owner)
        adapter.save();precondition(gpaSaved?.models[gpa.model]?.adapterManagedTurbo==true)
        print("PASS: GPA status UI, explicit read callback and adapter turbo ownership")
        print("PASS: AppKit controller editor, physical-input capture, draft, wizard, skip/cancel, alternate, no-device and save")
    }
}
