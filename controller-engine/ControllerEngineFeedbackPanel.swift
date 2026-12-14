// Dev 10: reusable native settings panel. Review preferences, never actuate.
#if canImport(AppKit)
import AppKit

struct AmigaFeedbackReviewRequest {
    let generation:UUID
    let revision:UUID
    let draft:AmigaFeedbackSettingsDraft
}

/// Translations are selected by the host. No device discovery or output I/O.
/// The host must revalidate generation/revision and each physical capability
/// before presenting a separate per-session consent step.
final class AmigaFeedbackSettingsPanel:NSViewController {
    struct Labels {
        let title,description,player,controller,intensity,custom,review,cancel:String
        let presets:[String]
        let availability:[String]
        static let english=Self(title:"Controller feedback",description:"Preferences only. Review does not activate a controller.",
            player:"Player",controller:"Controller",intensity:"Maximum rumble",custom:"Custom",
            review:"Review settings",cancel:"Cancel",
            presets:["Original — off","Subtle rumble","Road and impacts","Racing wheel — experimental"],
            availability:["Original — no extra feedback","Invalid settings","Required game telemetry is unavailable",
                          "Confirm controller capabilities first","Required actuator is unavailable","Ready for session review"])
        static let portuguese=Self(title:"Feedback dos comandos",description:"Apenas preferências. A revisão não ativa nenhum comando.",
            player:"Jogador",controller:"Comando",intensity:"Vibração máxima",custom:"Personalizado",
            review:"Rever definições",cancel:"Cancelar",
            presets:["Original — desligado","Vibração suave","Estrada e impactos","Volante — experimental"],
            availability:["Original — sem feedback adicional","Definições inválidas","O jogo não disponibiliza a telemetria necessária",
                          "Confirme primeiro as capacidades do comando","Atuador necessário indisponível","Pronto para revisão da sessão"])
        var valid:Bool {presets.count==AmigaFeedbackPreset.allCases.count && availability.count==6}
        func text(_ state:AmigaFeedbackSettingsDraft.Availability)->String{
            switch state {
            case .original:return availability[0]
            case .invalid:return availability[1]
            case .missingGameTelemetry:return availability[2]
            case .unknownActuatorCapability:return availability[3]
            case .unsupportedActuator:return availability[4]
            case .readyForReview:return availability[5]
            }
        }
    }

    private let generation:UUID,revision:UUID
    private let contract:AmigaFeedbackGameContract,capabilities:[AmigaFeedbackCapabilities?]
    private let names:[String],labels:Labels
    private let initial:AmigaFeedbackSettingsDraft
    private var draft:AmigaFeedbackSettingsDraft
    private let reviewed:(AmigaFeedbackReviewRequest)->Void,cancelled:()->Void
    private var menus=[NSPopUpButton](),sliders=[NSSlider](),readouts=[NSTextField](),statuses=[NSTextField]()
    private var reviewButton:NSButton!
    private var finished=false

    init(generation:UUID,revision:UUID,contract:AmigaFeedbackGameContract,
         capabilities:[AmigaFeedbackCapabilities?],names:[String],draft:AmigaFeedbackSettingsDraft,
         labels:Labels = .english,reviewed:@escaping(AmigaFeedbackReviewRequest)->Void,cancelled:@escaping()->Void){
        self.generation=generation;self.revision=revision;self.contract=contract
        self.capabilities=capabilities.count==2 ? capabilities:[nil,nil]
        self.names=names.count==2 ? names:["—","—"]
        self.initial=draft;self.draft=draft;self.labels=labels.valid ? labels:.english
        self.reviewed=reviewed;self.cancelled=cancelled
        super.init(nibName:nil,bundle:nil)
    }
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}

    override func loadView(){
        let heading=NSTextField(labelWithString:labels.title)
        heading.font=NSFont.systemFont(ofSize:21,weight:.semibold)
        let description=NSTextField(wrappingLabelWithString:labels.description)
        description.textColor = .secondaryLabelColor
        var rows:[NSView]=[heading,description]
        for i in 0..<2{
            let title=NSTextField(labelWithString:"\(labels.player) \(i+1)")
            title.font=NSFont.systemFont(ofSize:15,weight:.semibold)
            let name=NSTextField(wrappingLabelWithString:"\(labels.controller): \(names[i])")
            let menu=NSPopUpButton()
            menu.addItems(withTitles:labels.presets+[labels.custom]);menu.tag=i
            menu.target=self;menu.action=#selector(presetChanged(_:))
            // Custom is a display state, not a way to select an unknown profile.
            menu.itemArray.last?.isEnabled=false;menu.autoenablesItems=false
            let slider=NSSlider(value:0,minValue:0,maxValue:0.8,target:self,action:#selector(intensityChanged(_:)))
            slider.tag=i;slider.isContinuous=true
            slider.widthAnchor.constraint(greaterThanOrEqualToConstant:180).isActive=true
            let readout=NSTextField(labelWithString:"0%")
            readout.font=NSFont.monospacedDigitSystemFont(ofSize:12,weight:.regular)
            let level=NSStackView(views:[NSTextField(labelWithString:labels.intensity),slider,readout])
            level.orientation = .horizontal;level.spacing=8
            let status=NSTextField(wrappingLabelWithString:"")
            status.textColor = .secondaryLabelColor
            let section=NSStackView(views:[title,name,menu,level,status])
            section.orientation = .vertical;section.alignment = .leading;section.spacing=8
            section.edgeInsets=NSEdgeInsets(top:12,left:12,bottom:12,right:12)
            section.wantsLayer=true;section.layer?.cornerRadius=8
            section.layer?.borderWidth=1;section.layer?.borderColor=NSColor.separatorColor.cgColor
            rows.append(section)
            menus.append(menu);sliders.append(slider);readouts.append(readout);statuses.append(status)
        }
        let cancel=NSButton(title:labels.cancel,target:self,action:#selector(cancelPressed))
        reviewButton=NSButton(title:labels.review,target:self,action:#selector(reviewPressed))
        let footer=NSStackView(views:[NSView(),cancel,reviewButton])
        footer.orientation = .horizontal;footer.spacing=10
        rows.append(footer)
        let root=NSStackView(views:rows)
        root.orientation = .vertical;root.alignment = .leading;root.spacing=14
        root.edgeInsets=NSEdgeInsets(top:20,left:20,bottom:20,right:20)
        let container=NSView(frame:NSRect(x:0,y:0,width:600,height:540))
        container.addSubview(root);root.translatesAutoresizingMaskIntoConstraints=false
        NSLayoutConstraint.activate([root.topAnchor.constraint(equalTo:container.topAnchor),
            root.leadingAnchor.constraint(equalTo:container.leadingAnchor),root.trailingAnchor.constraint(equalTo:container.trailingAnchor),
            root.bottomAnchor.constraint(lessThanOrEqualTo:container.bottomAnchor)])
        for row in rows.dropFirst(2){row.widthAnchor.constraint(equalTo:root.widthAnchor,constant:-40).isActive=true}
        view=container
        refresh()
    }
    private func availability(_ player:Int)->AmigaFeedbackSettingsDraft.Availability{
        draft.availability(player:player,contract:contract,capabilities:capabilities[player])
    }
    private func refresh(){
        for i in 0..<2{
            let p=draft.profiles[i]
            let preset=AmigaFeedbackPreset.allCases.firstIndex(where:{$0.profile==p})
            menus[i].selectItem(at:preset ?? AmigaFeedbackPreset.allCases.count)
            menus[i].isEnabled = !finished
            sliders[i].doubleValue=p.rumbleLimit
            sliders[i].isEnabled = p.enabled && !finished
            readouts[i].stringValue="\(Int((p.rumbleLimit*100).rounded()))%"
            statuses[i].stringValue=labels.text(availability(i))
        }
        reviewButton.isEnabled = !finished && (0..<2).allSatisfy{availability($0) == .original || availability($0) == .readyForReview}
    }
    @objc private func presetChanged(_ sender:NSPopUpButton){
        guard !finished,menus.indices.contains(sender.tag),
              AmigaFeedbackPreset.allCases.indices.contains(sender.indexOfSelectedItem) else{return}
        _=draft.select(player:sender.tag,preset:AmigaFeedbackPreset.allCases[sender.indexOfSelectedItem])
        refresh()
    }
    @objc private func intensityChanged(_ sender:NSSlider){
        guard !finished,draft.profiles.indices.contains(sender.tag) else{return}
        let p=draft.profiles[sender.tag]
        guard p.enabled else{return}
        let next=AmigaFeedbackProfile(enabled:true,roadGain:p.roadGain,impactGain:p.impactGain,
                                     rumbleLimit:sender.doubleValue,wheel:p.wheel)
        _=draft.set(player:sender.tag,profile:next);refresh()
    }
    @objc private func reviewPressed(){
        guard !finished,reviewButton.isEnabled else{return}
        finished=true;refresh()
        reviewed(.init(generation:generation,revision:revision,draft:draft))
    }
    @objc private func cancelPressed(){
        guard !finished else{return}
        draft=initial;finished=true;refresh();cancelled()
    }

    /// Native target/action test without opening or enumerating any controller.
    static func selfTest(){
        _=NSApplication.shared
        let g=UUID(),r=UUID()
        let rumble=AmigaFeedbackCapabilities(rumble:true,wheelTorque:false)
        var requests=[AmigaFeedbackReviewRequest](),cancels=0
        let digital=Self(generation:g,revision:r,contract:.digitalOnly,capabilities:[rumble,nil],
                         names:["GPA","DualSense"],draft:.init(),labels:.portuguese,
                         reviewed:{requests.append($0)},cancelled:{cancels+=1})
        _=digital.view
        precondition(digital.reviewButton.isEnabled)
        digital.menus[0].selectItem(at:2);digital.presetChanged(digital.menus[0])
        precondition(!digital.reviewButton.isEnabled &&
                     digital.statuses[0].stringValue==Labels.portuguese.availability[2])
        digital.reviewPressed();precondition(requests.isEmpty)
        digital.cancelPressed();digital.cancelPressed()
        precondition(cancels==1 && digital.draft.profiles==[.off,.off])
        let complete=AmigaFeedbackGameContract(roadTelemetry:true,impactTelemetry:true,proportionalInput:true)
        let panel=Self(generation:g,revision:r,contract:complete,capabilities:[rumble,rumble],
                       names:["P1","P2"],draft:.init(),reviewed:{requests.append($0)},cancelled:{cancels+=1})
        _=panel.view
        panel.menus[1].selectItem(at:3);panel.presetChanged(panel.menus[1])
        precondition(!panel.reviewButton.isEnabled && panel.statuses[1].stringValue==Labels.english.availability[4])
        panel.menus[1].selectItem(at:1);precondition(NSApp.sendAction(panel.menus[1].action!,to:panel.menus[1].target,from:panel.menus[1]))
        panel.sliders[1].doubleValue=0.25;panel.intensityChanged(panel.sliders[1])
        precondition(panel.reviewButton.isEnabled && panel.readouts[1].stringValue=="25%" && panel.draft.profiles[0] == .off)
        precondition(NSApp.sendAction(panel.reviewButton.action!,to:panel.reviewButton.target,from:panel.reviewButton));panel.reviewPressed();panel.cancelPressed()
        precondition(requests.count==1 && requests[0].generation==g && requests[0].revision==r &&
                     requests[0].draft.profiles[1].rumbleLimit==0.25 && cancels==1)
        print("PASS: Dev10 native AppKit feedback panel, PT-PT and EN, unavailable states, P1/P2 intensity, cancel and revision-scoped review")
    }
}
#endif
