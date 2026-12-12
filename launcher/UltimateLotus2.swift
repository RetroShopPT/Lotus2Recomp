// SPDX-License-Identifier: MIT
import Cocoa
import AVFoundation
import UniformTypeIdentifiers

let fm = FileManager.default
let overrideHome = ProcessInfo.processInfo.environment["ULTIMATE_LOTUS2_HOME"]
let support = overrideHome.map { URL(fileURLWithPath:$0) } ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Ultimate Lotus 2", isDirectory:true)
let resources = Bundle.main.resourceURL!
func path(_ name:String)->URL { support.appendingPathComponent(name) }
func ensureFolders() throws { try fm.createDirectory(at:support,withIntermediateDirectories:true); try fm.createDirectory(at:path("Emulator"),withIntermediateDirectories:true) }
enum ImportError:LocalizedError {
 case invalid(String)
 var errorDescription:String? { if case .invalid(let message)=self {return message};return nil }
}
func importFile(_ source:URL, kind:String) throws -> String {
 let size = try source.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
 if kind=="adf" && size != 901120 { throw ImportError.invalid("Escolhe um ADF Amiga de 880 KB (901 120 bytes).") }
 if kind=="rom" && ![262144,524288].contains(size) {throw ImportError.invalid("Escolhe uma ROM Kickstart de 256 ou 512 KB. Para o Lotus 2 recomenda-se Kickstart 1.3.")}
 if kind=="music" && (size==0 || size>32*1024*1024) { throw ImportError.invalid("A música deve ter menos de 32 MB.") }
 try ensureFolders()
 let destination = kind=="adf" ? "Lotus2.adf" : kind=="rom" ? "Kickstart.rom" : "MenuMusic."+source.pathExtension.lowercased()
 let data = try Data(contentsOf:source)
 if kind=="adf" && data.allSatisfy({$0==0}) {throw ImportError.invalid("Este ADF está vazio.")}
 if kind=="rom" {
  var sum:UInt64=0
  for i in stride(from:0,to:data.count,by:4) {sum += UInt64(data[i])<<24 | UInt64(data[i+1])<<16 | UInt64(data[i+2])<<8 | UInt64(data[i+3]);sum=(sum&0xffffffff)+(sum>>32)}
  guard sum==0xffffffff else {throw ImportError.invalid("A ROM Kickstart não passou a verificação de integridade.")}
 }
 try data.write(to:path(destination),options:.atomic)
 return destination
}
func configuration()->String {
 """
 [fs-uae]
 amiga_model = A500
 kickstart_file = \(path("Kickstart.rom").path)
 floppy_drive_0 = \(path("Lotus2.adf").path)
 chip_memory = 512
 slow_memory = 512
 floppy_drive_speed = 100
 floppy_drive_volume = 0
 base_dir = \(path("Emulator").path)
 save_states_dir = \(path("Emulator/Save States").path)
 screenshots_dir = \(path("Emulator/Screenshots").path)
 fullscreen = 0
 window_title = Ultimate Lotus 2 — Amiga
 window_width = 960
 window_height = 720
 joystick_port_0 = mouse
 joystick_port_1 = keyboard
 keyboard_key_space = action_key_space
 keyboard_key_lctrl = action_joy_1_fire_button
 automatic_input_grab = 0
 pause_when_inactive = 1

 """
}
final class Backdrop:NSView {
 override func draw(_ rect:NSRect) {
  NSGradient(starting:NSColor(calibratedRed:0.04,green:0.08,blue:0.12,alpha:1),ending:NSColor(calibratedRed:0.02,green:0.025,blue:0.04,alpha:1))!.draw(in:bounds,angle:-50)
  let road=NSBezierPath();road.move(to:NSPoint(x:bounds.width*0.58,y:0));road.line(to:NSPoint(x:bounds.width*0.85,y:bounds.height));road.line(to:NSPoint(x:bounds.width,y:bounds.height));road.line(to:NSPoint(x:bounds.width*0.95,y:0));road.close()
  NSColor(calibratedRed:0.12,green:0.23,blue:0.24,alpha:0.25).setFill();road.fill()
 }
}
final class App:NSObject,NSApplicationDelegate,NSWindowDelegate {
 var window:NSWindow!, statusLabel:NSTextField!, adfLabel:NSTextField!,romLabel:NSTextField!,musicLabel:NSTextField!,play:NSButton!,stop:NSButton!,musicButton:NSButton!
 var music:AVAudioPlayer?,game:Process?, importing=false
 var prefs:[String:String]=[:]
 var log:FileHandle?
 func label(_ text:String,_ size:CGFloat=13,_ color:NSColor = .secondaryLabelColor)->NSTextField {
  let l=NSTextField(wrappingLabelWithString:text);l.font = .systemFont(ofSize:size);l.textColor=color;l.translatesAutoresizingMaskIntoConstraints=false;return l
 }
 func button(_ title:String,_ action:Selector)->NSButton {let b=NSButton(title:title,target:self,action:action);b.bezelStyle = .rounded;b.controlSize = .large;return b}
 func applicationDidFinishLaunching(_ n:Notification) {
  do {try ensureFolders(); if let d=try? Data(contentsOf:path("Imports.json")){prefs=(try? JSONDecoder().decode([String:String].self,from:d)) ?? [:]}}catch{alert(error.localizedDescription)}
  window=NSWindow(contentRect:NSRect(x:0,y:0,width:780,height:590),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
  window.title="Ultimate Lotus 2";window.delegate=self;window.appearance=NSAppearance(named:.darkAqua);window.center()
  let bg=Backdrop();window.contentView=bg
  let title=label("ULTIMATE LOTUS 2",32,.white);title.font = .systemFont(ofSize:32,weight:.heavy)
  let subtitle=label("AMIGA  •  EMULAÇÃO",12,NSColor.systemMint)
  let intro=label("O clássico, pronto para a estrada. Importa o teu ADF e a ROM Kickstart para começar.",15,.white)
  adfLabel=label("");romLabel=label("");musicLabel=label("")
  let diskRow=NSStackView(views:[button("Importar ADF…",#selector(adf)),adfLabel]);diskRow.spacing=14;diskRow.alignment = .centerY
  let romRow=NSStackView(views:[button("Importar Kickstart…",#selector(rom)),romLabel]);romRow.spacing=14;romRow.alignment = .centerY
  musicButton=button("Ouvir",#selector(toggleMusic))
  let musicRow=NSStackView(views:[button("Importar MP3 / MOD…",#selector(importMusic)),musicButton]);musicRow.spacing=10
  let controls=label("Jogar: setas + Control · Espaço / Enter nas intros e menus\n⌘F: ecrã inteiro · F12: opções e comandos · ⌘Q: regressar ao lançador",12)
  play=button("Jogar — Amiga",#selector(start));play.keyEquivalent="\r";play.bezelColor = .systemGreen
  stop=button("Terminar jogo",#selector(stopGame));stop.isHidden=true
  let actions=NSStackView(views:[play,stop]);actions.spacing=10
  statusLabel=label("",12,NSColor.systemMint)
  let native=label("Versão nativa em desenvolvimento. Esta versão usa FS-UAE para Apple Silicon.",11)
  let stack=NSStackView(views:[subtitle,title,intro,diskRow,romRow,musicRow,musicLabel,controls,actions,statusLabel,native]);stack.orientation = .vertical;stack.alignment = .leading;stack.spacing=15;stack.translatesAutoresizingMaskIntoConstraints=false
  bg.addSubview(stack);NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:bg.leadingAnchor,constant:36),stack.trailingAnchor.constraint(equalTo:bg.trailingAnchor,constant:-36),stack.topAnchor.constraint(equalTo:bg.topAnchor,constant:30)])
  setupMenu();refresh();restoreMusic();window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
 }
 func setupMenu(){let root=NSMenu();let appItem=NSMenuItem();root.addItem(appItem);let menu=NSMenu();menu.addItem(withTitle:"Acerca do Ultimate Lotus 2",action:#selector(about),keyEquivalent:"");menu.addItem(.separator());menu.addItem(withTitle:"Sair",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q");appItem.submenu=menu;NSApp.mainMenu=root}
 @objc func about(){alert("Ultimate Lotus 2 — Amiga por emulação\nFS-UAE 3.2.35 · Frode Solheim e colaboradores\nlibxmp 4.7.4 · Claudio Matsuoka e colaboradores\n\nO jogo, a ROM e a música são importados pelo utilizador. A versão nativa continua em desenvolvimento.")}
 func alert(_ s:String){let a=NSAlert();a.messageText="Ultimate Lotus 2";a.informativeText=s;a.runModal()}
 func save(){if let d=try? JSONEncoder().encode(prefs){try? d.write(to:path("Imports.json"),options:.atomic)}}
 func refresh(){
  let hasADF=fm.fileExists(atPath:path("Lotus2.adf").path),hasROM=fm.fileExists(atPath:path("Kickstart.rom").path)
  adfLabel.stringValue=hasADF ? (prefs["adf"] ?? "ADF importado") : "Ainda não importado"
  romLabel.stringValue=hasROM ? (prefs["rom"] ?? "Kickstart importada") : "Ainda não importada"
  musicLabel.stringValue=prefs["musicName"] ?? "Música do menu opcional · MP3 ou MOD"
  play.isEnabled=hasADF && hasROM && game==nil && !importing
  stop.isHidden=game==nil;musicButton.isEnabled=music != nil && game==nil
  statusLabel.stringValue=game != nil ? "Jogo em execução. Fecha a janela do emulador para regressar." : (hasADF && hasROM ? "Pronto para jogar." : "Importa o ADF e a ROM Kickstart 1.3.")
 }
 func pick(_ exts:[String],message:String)->URL?{let p=NSOpenPanel();p.allowedContentTypes=exts.compactMap{UTType(filenameExtension:$0)};p.allowsMultipleSelection=false;p.canChooseDirectories=false;p.message=message;return p.runModal() == .OK ? p.url : nil}
 @objc func adf(){guard game==nil,let u=pick(["adf"],message:"Escolhe o teu ADF do Lotus Turbo Challenge II (pode incluir trainer).") else{return};do{_=try importFile(u,kind:"adf");prefs["adf"]=u.lastPathComponent;save();refresh()}catch{alert(error.localizedDescription)}}
 @objc func rom(){guard game==nil,let u=pick(["rom","bin"],message:"Escolhe a tua ROM Kickstart 1.3 para Amiga 500.")else{return};do{_=try importFile(u,kind:"rom");prefs["rom"]=u.lastPathComponent;save();refresh()}catch{alert(error.localizedDescription)}}
 func restoreMusic(){guard let file=prefs["musicPlayback"] else{return};music=try? AVAudioPlayer(contentsOf:path(file));music?.numberOfLoops = -1;music?.volume=0.55;music?.prepareToPlay();refresh()}
 @objc func toggleMusic(){guard let m=music,game==nil else{return};if m.isPlaying{m.pause();musicButton.title="Ouvir"}else{m.play();musicButton.title="Pausar"}}
 @objc func importMusic(){
  guard game==nil,!importing,let u=pick(["mp3","mod"],message:"Escolhe a música MP3 ou MOD para o menu.")else{return}
  do{
   let ext=u.pathExtension.lowercased();guard ["mp3","mod"].contains(ext)else{return}
   guard (try u.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0) <= 32*1024*1024 else {throw ImportError.invalid("A música deve ter menos de 32 MB.")}
   let checkedMP3 = ext=="mp3" ? try AVAudioPlayer(contentsOf:u) : nil
   let filename=try importFile(u,kind:"music")
   if ext=="mp3"{let candidate=checkedMP3!;music?.stop();music=candidate;finishMusic(u.lastPathComponent,filename);return}
   importing=true;refresh();statusLabel.stringValue="A preparar a música MOD…"
   let p=Process();p.executableURL=Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("mod-to-wav");p.arguments=[path(filename).path,path("MenuMusic.pending.wav").path]
   p.terminationHandler={process in DispatchQueue.main.async{self.importing=false;if process.terminationStatus==0 {do{let data=try Data(contentsOf:path("MenuMusic.pending.wav"));let candidate=try AVAudioPlayer(data:data);try data.write(to:path("MenuMusic.wav"),options:.atomic);self.music?.stop();self.music=candidate;self.finishMusic(u.lastPathComponent,"MenuMusic.wav")}catch{self.alert(error.localizedDescription)}}else{self.alert("Não foi possível ler este MOD.")};try? fm.removeItem(at:path("MenuMusic.pending.wav"));self.refresh()}}
   try p.run()
  }catch{importing=false;refresh();alert(error.localizedDescription)}
 }
 func finishMusic(_ name:String,_ playback:String){prefs["musicName"]=name;prefs["musicPlayback"]=playback;save();music?.numberOfLoops = -1;music?.volume=0.55;music?.play();musicButton.title="Pausar";refresh()}
 var resumeMusic=false
 @objc func start(){
  guard play.isEnabled else{return}
  do{
   try ensureFolders();try configuration().write(to:path("Lotus2.fs-uae"),atomically:true,encoding:.utf8)
   let p=Process();p.executableURL=resources.appendingPathComponent("Emulator/FS-UAE.app/Contents/MacOS/fs-uae");p.arguments=[path("Lotus2.fs-uae").path,"--base-dir="+path("Emulator").path];p.currentDirectoryURL=support
   fm.createFile(atPath:path("Last-session.log").path,contents:nil);log=try FileHandle(forWritingTo:path("Last-session.log"));p.standardOutput=log;p.standardError=log
   resumeMusic=music?.isPlaying ?? false;music?.pause();musicButton.title="Ouvir"
   p.terminationHandler={process in DispatchQueue.main.async{self.game=nil;try? self.log?.close();self.log=nil;self.refresh();self.window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true);if self.resumeMusic{self.music?.play();self.musicButton.title="Pausar"};if process.terminationStatus != 0 {self.alert("O emulador terminou com um erro. Consulta Last-session.log na pasta dos dados da app.")}}}
   try p.run();game=p;refresh()
  }catch{if resumeMusic{music?.play()};alert(error.localizedDescription)}
 }
 @objc func stopGame(){game?.terminate()}
 func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {if game != nil{let a=NSAlert();a.messageText="Terminar o jogo e sair?";a.addButton(withTitle:"Terminar e sair");a.addButton(withTitle:"Cancelar");if a.runModal() != .alertFirstButtonReturn{return .terminateCancel};game?.terminate()};return .terminateNow}
 func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
if CommandLine.arguments.contains("--self-test") {
 do{try ensureFolders();let c=configuration();guard c.contains("amiga_model = A500"),c.contains("joystick_port_1 = keyboard"),c.contains(path("Kickstart.rom").path)else{exit(2)};print("PASS A500 config, managed paths and keyboard fallback");exit(0)}catch{fputs("\(error)\n",stderr);exit(1)}
}
if let i=CommandLine.arguments.firstIndex(of:"--import-adf"), i+1<CommandLine.arguments.count {
 do{_=try importFile(URL(fileURLWithPath:CommandLine.arguments[i+1]),kind:"adf");print("ADF imported")}catch{fputs("\(error.localizedDescription)\n",stderr);exit(1)};exit(0)
}
if let i=CommandLine.arguments.firstIndex(of:"--import-kickstart"), i+1<CommandLine.arguments.count {
 do{_=try importFile(URL(fileURLWithPath:CommandLine.arguments[i+1]),kind:"rom");print("Kickstart imported")}catch{fputs("\(error.localizedDescription)\n",stderr);exit(1)};exit(0)
}
let app=NSApplication.shared;let delegate=App();app.setActivationPolicy(.regular);app.delegate=delegate;app.run()
