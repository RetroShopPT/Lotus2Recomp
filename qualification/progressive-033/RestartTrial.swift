// Appended to a temporary copy of the host by test-restart.py, never shipped.
@main struct RestartTrial {
    static func main()throws{
        let args=CommandLine.arguments
        if args.count != 6 || !["record","restore","diverge"].contains(args[5]) {
            try testWindow()
            return
        }
        let folder=URL(fileURLWithPath:args[1],isDirectory:true)
        let engine=AmigaCPUEngine(rawValue:args[2])!,video=AmigaVideoStandard(rawValue:args[3])!
        precondition(lotus_preview_set_ntsc(video == .ntsc ? 1:0) != 0)
        if engine == .t3 {precondition(lotus_preview_select_t3() != 0)}
        if engine == .rc1 {precondition(lotus_preview_select_rc1() != 0)}
        if let m=engine.musashiModel{precondition(lotus_preview_select_musashi_model(m) != 0)}
        precondition(lotus_preview_open(args[4])==0 && lotus_preview_audio_enable() != 0)
        let history=LotusInputHistory()
        let fm=FileManager.default
        if args[5]=="record"{
            var s=LotusPreviewStatus(),audio=[Int16](repeating:0,count:8192)
            for i in 0..<3122 {
                lotus_preview_status(&s)
                var b:UInt32=0
                for (p,n) in [(s.first_prompt,2),(s.menu_prompt,2),(s.game_prompt,150)] {
                    if p != UInt64.max && s.frame>=p+UInt64(n) && s.frame<p+UInt64(n)+3 {b|=16}
                }
                if i>=2260 && i<2720 {b|=16}
                if i>=2370 && i<2400 {b|=1}
                let a:UInt32=i>2800 && i<2840 ? 2:0
                precondition(lotus_preview_step(a,b,1)>=0)
                history.append(a,b)
                while lotus_preview_audio_drain(&audio,4096)>0 {}
            }
            precondition(s.game_prompt<3122)
            let saved=try history.save(engine,video,folder:folder)
            let url=try LotusCheckpoint.find(saved.id,in:folder)
            let good=try Data(contentsOf:url)
            var bad=good;bad[44]^=1
            let corrupt=folder.appendingPathComponent("corrupt")
            try bad.write(to:corrupt)
            precondition((try? LotusCheckpoint.read(corrupt))==nil)
            try fm.removeItem(at:corrupt)
            print("PASS record, both ports, integrity rejection",engine,video,saved.mark.frame)
        }else{
            let urls=try fm.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)
            precondition(urls.count==1)
            let saved=try LotusCheckpoint.read(urls[0])
            if args[5]=="diverge"{
                var bits=saved.ports
                bits.resetBytes(in:0..<bits.count)
                let other=LotusCheckpoint(id:saved.id,engine:engine,video:video,ports:bits,mark:saved.mark)
                do{_=try history.replay(other){_ in};fatalError("divergence missed")}
                catch LotusCheckpoint.Failure.diverged {print("PASS divergence rejected")}
                return
            }
            let image=try history.replay(saved){_ in}
            precondition(image.count==320*200*4 && history.ports==saved.ports)
            precondition(lotus_preview_step(0,0,1)==0)
            let after=try LotusCheckpoint.fingerprint()
            precondition(after.frame==saved.mark.frame+1)
            print("PASS restore, exact RAM and counters, next field",engine,video,after.frame)
        }
    }
}
extension RestartTrial {
    static func testWindow()throws{
        let defaults=UserDefaults(suiteName:Bundle.main.bundleIdentifier!+".settings")!
        let app=NSApplication.shared;app.setActivationPolicy(.accessory)
        var config=AmigaGameConfiguration.load(defaults)
        config.muted=true
        let flag=CommandLine.arguments.dropFirst().first{$0.hasPrefix("--lotus-checkpoint=")}
        var restored:LotusCheckpoint?
        if let arg=flag {
            let id=UUID(uuidString:String(arg.dropFirst("--lotus-checkpoint=".count)))!
            restored=try LotusCheckpoint.read(LotusCheckpoint.find(id))
            config.engine=restored!.engine;config.selectVideo(restored!.video)
        }
        let host=PreviewApp(presenter:try Presenter(),path:try String(contentsOf:trialRoot.appendingPathComponent("disk"),encoding:.utf8),smoke:false,audioSmoke:false,raceSmoke:false,configuration:config,activeEngine:config.engine,defaults:defaults)
        host.restoreOnOpen=restored
        app.delegate=host
        var phase=0
        Timer.scheduledTimer(withTimeInterval:0.25,repeats:true){_ in host.runTrial(&phase,restored != nil)}
        DispatchQueue.main.asyncAfter(deadline:.now()+70){exit(12)}
        app.run()
    }
}
extension PreviewApp {
    func runTrial(_ phase:inout Int,_ restored:Bool){
        guard ready else{return}
        func mark(_ name:String){try! Data(String(status.frame).utf8).write(to:trialRoot.appendingPathComponent(name))}
        if restored {
            if phase==0 {
                precondition(paused && activeEngine == .t3 && status.frame>=20)
                togglePause();phase=1
            }else if !paused && status.fault==0 && !busy{
                mark("resumed");NSApp.terminate(nil)
            }
            return
        }
        guard status.frame>=20 else{return}
        if activeEngine == .m68020 {
            guard phase==0 else{return}
            phase=1;mark("restarted")
            let files=try! FileManager.default.contentsOfDirectory(at:LotusCheckpoint.folder,includingPropertiesForKeys:nil)
            precondition(files.count==1)
            let entry=try! LotusCheckpoint.read(files[0])
            togglePause()
            relaunch(parent:window,save:false,restore:entry)
            return
        }
        switch phase {
        case 0:
            showConfiguration()
            var c=configuration;c.volume=0.1;applyConfiguration(c);phase=1
        case 1:
            precondition(configurationPanel!.window!.attachedSheet==nil)
            var c=configuration;c.engine = .m68020;applyConfiguration(c);phase=2
        case 2,4:
            let parent=configurationPanel!.window!
            guard let sheet=parent.attachedSheet else{return}
            parent.endSheet(sheet,returnCode:phase==2 ? .alertFirstButtonReturn:.alertSecondButtonReturn)
            phase+=1
        case 3:
            guard configurationPanel!.window!.attachedSheet==nil else{return}
            precondition(configuration.engine == .m68020 && activeEngine == .t3)
            mark("deferred");offerRestart();phase=4
        default:break
        }
    }
}
