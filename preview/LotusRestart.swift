import Cocoa
import CryptoKit

// Only effective changes need a prompt. Reverting the last pending change cancels it.
extension AmigaCPUEngine {
    #if LOTUS_HYBRID_PREVIEW
    static let restartHybridAvailable=true
    #else
    static let restartHybridAvailable=false
    #endif
}
struct LotusLaunchChoice:Equatable {
    let cpu:AmigaCPUEngine,video:AmigaVideoStandard
    init(_ cpu:AmigaCPUEngine,_ video:AmigaVideoStandard){self.cpu=cpu;self.video=video}
    init(_ c:AmigaGameConfiguration){
        self.init(c.engine.effective(hybrid:AmigaCPUEngine.restartHybridAvailable,neo:AmigaCPUEngine.neoLinked),c.video)
    }
    func needsPrompt(from old:Self,active:Self)->Bool { self != old && self != active }
    var summary:String {cpu.title+" · "+video.shortName}
}

struct LotusRestartText {
    let title,now,later,save,warning:String
    init(_ language:InterfaceLanguage){
        switch language {
        case .portuguese:
            (title,now,later,save,warning)=("Reiniciar o Lotus para aplicar a alteração?","Reiniciar agora","Mais tarde","Guardar ponto de recuperação (experimental)","O jogo começa do início. Podes recuperar a corrida com o CPU e o vídeo originais em Save & Backup. Se adiares, a escolha fica guardada.")
        case .spanish:
            (title,now,later,save,warning)=("¿Reiniciar Lotus para aplicar el cambio?","Reiniciar ahora","Más tarde","Guardar punto de control (experimental)","El juego empieza desde el principio. Recupera la carrera con la CPU y el vídeo originales en Save & Backup. Si lo aplazas, se guarda tu selección.")
        case .french:
            (title,now,later,save,warning)=("Redémarrer Lotus pour appliquer la modification ?","Redémarrer","Plus tard","Créer un point de reprise (expérimental)","Le jeu repart du début. Pour reprendre la course avec le processeur et la vidéo d’origine, utilisez Save & Backup. Votre choix reste enregistré.")
        case .italian:
            (title,now,later,save,warning)=("Riavviare Lotus per applicare la modifica?","Riavvia ora","Più tardi","Salva punto di ripristino (sperimentale)","Il gioco riparte dall’inizio. Riprendi la gara con CPU e video originali da Save & Backup. Se rimandi, la scelta resta salvata.")
        case .german:
            (title,now,later,save,warning)=("Lotus neu starten und Änderung anwenden?","Jetzt neu starten","Später","Kontrollpunkt speichern (experimentell)","Das Spiel startet von vorn. Über Save & Backup lässt sich das Rennen mit der ursprünglichen CPU und Videonorm fortsetzen. Die Auswahl bleibt gespeichert.")
        case .japanese:
            (title,now,later,save,warning)=("変更を適用するために再起動しますか？","今すぐ再起動","後で","チェックポイントを保存（試験機能）","ゲームは最初から始まります。Save & Backup で元の CPU と映像設定のレースを復元できます。後で再起動する場合も選択は保存されます。")
        case .english:
            (title,now,later,save,warning)=("Restart Lotus to apply the change?","Restart Now","Later","Save a race checkpoint (experimental)","The game starts over. Recover a saved race with its original CPU and video timing in Save & Backup. Later keeps your choice for next launch.")
        }
    }
}

enum LotusRelaunch {
    static func prepare(bundle:URL,restore:UUID?)throws->Process{
        guard bundle.pathExtension=="app",let binary=Bundle(url:bundle)?.executableURL,
              FileManager.default.isExecutableFile(atPath:binary.path) else{throw CocoaError(.fileNoSuchFile)}
        // User-controlled paths never become shell syntax. Wait for this PID only.
        let p=Process()
        p.executableURL=URL(fileURLWithPath:"/bin/sh")
        p.arguments=["-c",#"""
        for i in $(/usr/bin/jot 300); do
            if ! kill -0 "$1" 2>/dev/null; then
                if [ -n "$3" ]; then exec /usr/bin/open -n "$2" --args "--lotus-checkpoint=$3"; fi
                exec /usr/bin/open -n "$2"
            fi
            sleep 0.1
        done
        exit 1
        """#,"lotus-restart",String(ProcessInfo.processInfo.processIdentifier),bundle.path,restore?.uuidString ?? ""]
        p.standardInput=FileHandle.nullDevice
        p.standardOutput=FileHandle.nullDevice
        p.standardError=FileHandle.nullDevice
        return p
    }
}


// Confined to the simulation queue. Store physical port bits, never memory or disk data.
final class LotusInputHistory {
    static let limit=216000
    private(set) var ports=Data()
    private var overflow=false
    func append(_ a:UInt32,_ b:UInt32){
        guard ports.count < 2*Self.limit,a<32,b<32 else {overflow=true;return}
        ports.append(UInt8(a));ports.append(UInt8(b))
    }
    func save(_ cpu:AmigaCPUEngine,_ video:AmigaVideoStandard,folder:URL=LotusCheckpoint.folder)throws->LotusCheckpoint {
        guard !overflow,!ports.isEmpty,cpu != .hybrid else{throw LotusCheckpoint.Failure.unavailable}
        let entry=LotusCheckpoint(id:UUID(),engine:cpu,video:video,ports:ports,mark:try LotusCheckpoint.fingerprint())
        try entry.write(to:folder)
        return entry
    }
    func replay(_ entry:LotusCheckpoint,progress:(Int)->Void)throws->Data{
        guard ports.isEmpty else{throw LotusCheckpoint.Failure.unavailable}
        var audio=[Int16](repeating:0,count:8192)
        for i in stride(from:0,to:entry.ports.count,by:2){
            let rc=lotus_preview_step(UInt32(entry.ports[i]),UInt32(entry.ports[i+1]),1)
            guard rc>=0 else{throw LotusCheckpoint.Failure.diverged}
            while lotus_preview_audio_drain(&audio,4096)>0 {}
            if i%500==0 {progress(i*100/entry.ports.count)}
        }
        guard try LotusCheckpoint.fingerprint()==entry.mark else{throw LotusCheckpoint.Failure.diverged}
        ports=entry.ports
        var image=Data(count:320*200*4)
        let copied=image.withUnsafeMutableBytes{lotus_preview_copy_rgba($0.bindMemory(to:UInt8.self).baseAddress,$0.count)}
        return copied==0 ? Data():image
    }
}
struct LotusCheckpoint:Codable,Equatable {
    enum Failure:LocalizedError {
        case unavailable,invalid,diverged
        var errorDescription:String? {
            switch self{
            case .unavailable:return "No complete input history. The limit is 216,000 steps. Choose Later to keep playing."
            case .invalid:return "Checkpoint unreadable, damaged or incompatible with this build."
            case .diverged:return "Replay differs from the original session. Quit and reopen normally."
            }
        }
    }
    struct Mark:Codable,Equatable {
        let frame,cycles,steps,blits,pcm:UInt64
        let pc,reads:UInt32
        let ram:Data
    }
    static func fingerprint()throws->Mark{
        var s=LotusPreviewStatus(),audio=LotusAudioStatus()
        lotus_preview_status(&s);lotus_preview_audio_status(&audio)
        guard s.fault==0,s.frame>0 else{throw Failure.unavailable}
        var sha=[UInt8](repeating:0,count:32)
        lotus_preview_ram_digest(&sha)
        return Mark(frame:s.frame,cycles:s.cycles,steps:s.steps,blits:s.blits,pcm:audio.frames,pc:s.pc,reads:s.disk_reads,ram:Data(sha))
    }
    let id:UUID,engine:AmigaCPUEngine,video:AmigaVideoStandard,ports:Data,mark:Mark
    var format="lotus-progressive-33-v1"
    static var folder:URL {PrivateGameData.folder.appendingPathComponent("Race Checkpoints",isDirectory:true)}
    var fileName:String {
        let stamp=ISO8601DateFormatter().string(from:Date()).replacingOccurrences(of:":",with:"-")
        return "\(stamp) \(engine.rawValue) \(video.rawValue) \(id.uuidString).lotusreplay"
    }
    static func find(_ id:UUID,in folder:URL=folder)throws->URL{
        let suffix=" "+id.uuidString+".lotusreplay"
        let urls=try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil).filter{$0.lastPathComponent.hasSuffix(suffix)}
        guard urls.count==1 else{throw Failure.invalid}
        return urls[0]
    }
    func write(to folder:URL)throws{
        let fm=FileManager.default
        try fm.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        let url=folder.appendingPathComponent(fileName)
        let bytes=try JSONEncoder().encode(self)
        try (Data(SHA256.hash(data:bytes))+bytes).write(to:url,options:.withoutOverwriting)
        try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)
        guard try Self.read(url)==self else{throw Failure.invalid}
    }
    static func read(_ url:URL)throws->Self{
        let meta=try url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey])
        guard meta.isRegularFile==true,meta.isSymbolicLink==false,let size=meta.fileSize,(33...600000).contains(size) else{throw Failure.invalid}
        let raw=try Data(contentsOf:url),body=raw.dropFirst(32)
        guard raw.count==size,Data(SHA256.hash(data:body))==raw.prefix(32) else{throw Failure.invalid}
        let e=try JSONDecoder().decode(Self.self,from:body)
        guard e.format=="lotus-progressive-33-v1",e.engine != .hybrid,e.mark.ram.count==32,
              !e.ports.isEmpty,e.ports.count%2==0,e.ports.count<=2*LotusInputHistory.limit,
              e.ports.allSatisfy({$0<32}) else{throw Failure.invalid}
        return e
    }
}
