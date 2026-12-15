import Foundation

/// Studio controls follow the shared UI language. Backend identifiers,
/// audio device names and product names remain stable across locales.
public enum InterfaceStudioText: CaseIterable {
    case cpu
    case experimental
    case compatibility
    case setup
    case review
    case apply
    case cancel
    case preset
    case maximum
    case performance
    case balanced
    case classic
    case enhanced
    case motion
    case motionTip
    case advice
    case automatic
    case metal
    case standard
    case monitor
    case monitorTip
    case sound
    case output
    case capture
    case original
    case headphones
    case applyEQ
    case loadEQ
    case bass
    case mid
    case treble
    case device
    case system
    case refresh
    case buffer
    case active
    case session
    case applyOutput
    case arm
    case stop
    case voices
    case export
    case mastering
    case flac
    case stems
    case discard
    case privacy
    case armed
    case avWaiting, sampleOffset, avFaults, avTip

    public func text(_ language: InterfaceLanguage) -> String {
        let translations: [String]
        switch self {
        case .cpu: translations = ["CPU Engine","Motor de CPU","Motor de CPU","Processeur","Motore CPU","CPU-Engine","CPUエンジン"]
        case .experimental: translations = ["Experimental","Experimental","Experimental","Expérimental","Sperimentale","Experimentell","実験的"]
        case .compatibility: translations = ["Compatibility","Compatibilidade","Compatibilidad","Compatibilité","Compatibilità","Kompatibilität","互換性"]
        case .setup: translations = ["Setup Wizard","Assistente de configuração","Asistente de configuración","Assistant de configuration","Configurazione guidata","Einrichtungsassistent","設定ウィザード"]
        case .review: translations = ["Review your profile before applying.","Confirma o perfil antes de aplicar.","Revisa el perfil antes de aplicarlo.","Vérifiez le profil avant de l’appliquer.","Verifica il profilo prima di applicarlo.","Prüfe das Profil vor der Übernahme.","適用前にプロファイルを確認してください。"]
        case .apply: translations = ["Apply Profile","Aplicar perfil","Aplicar perfil","Appliquer le profil","Applica profilo","Profil anwenden","プロファイルを適用"]
        case .cancel: translations = ["Cancel","Cancelar","Cancelar","Annuler","Annulla","Abbrechen","キャンセル"]
        case .preset: translations = ["Picture profile","Perfil de imagem","Perfil de imagen","Profil d’image","Profilo immagine","Bildprofil","映像プロファイル"]
        case .maximum: translations = ["Max Performance","Desempenho máximo","Rendimiento máximo","Performances maximales","Prestazioni massime","Maximale Leistung","最大パフォーマンス"]
        case .performance: translations = ["Optimal Performance","Desempenho otimizado","Rendimiento óptimo","Performances optimisées","Prestazioni ottimali","Optimierte Leistung","最適パフォーマンス"]
        case .balanced: translations = ["Balanced (Recommended)","Equilibrado (recomendado)","Equilibrado (recomendado)","Équilibré (recommandé)","Bilanciato (consigliato)","Ausgewogen (empfohlen)","バランス（推奨）"]
        case .classic: translations = ["Authentic CRT","CRT autêntico","CRT auténtico","CRT authentique","CRT autentico","Authentischer CRT","クラシックCRT"]
        case .enhanced: translations = ["Enhanced CRT","CRT melhorado","CRT mejorado","CRT amélioré","CRT migliorato","Erweiterter CRT","拡張CRT"]
        case .motion: translations = ["Smooth Motion above 60 Hz","Movimento suave acima de 60 Hz","Movimiento fluido por encima de 60 Hz","Mouvement fluide au-delà de 60 Hz","Movimento fluido sopra 60 Hz","Flüssige Bewegung über 60 Hz","60 Hz超でスムーズモーション"]
        case .motionTip: translations = ["Interpolation adds GPU work.","A interpolação aumenta a carga da GPU.","La interpolación aumenta la carga de la GPU.","L’interpolation sollicite davantage le GPU.","L’interpolazione aumenta il carico della GPU.","Interpolation erhöht die GPU-Last.","補間するとGPUの負荷が増えます。"]
        case .advice: translations = ["CPU, sound and game timing stay unchanged. Restart to finish applying display settings.","O CPU, o som e o ritmo do jogo mantêm-se. Reinicia para concluir os ajustes de imagem.","La CPU, el sonido y el ritmo del juego se mantienen. Reinicia para completar los ajustes de vídeo.","Le processeur, le son et le rythme du jeu sont conservés. Relancez pour appliquer tous les réglages vidéo.","CPU, audio e ritmo del gioco non cambiano. Riavvia per completare le modifiche video.","CPU, Ton und Spieltempo bleiben gleich. Starte die App neu, um alle Bildoptionen zu übernehmen.","CPU、音声、ゲーム速度は変わりません。映像設定の反映には再起動してください。"]
        case .automatic: translations = ["Auto refresh","Frequência automática","Frecuencia automática","Fréquence automatique","Frequenza automatica","Automatische Bildrate","自動リフレッシュ"]
        case .metal: translations = ["Metal texture reuse · Adaptive queue · Cadence protection","Reutilização de texturas Metal · Fila adaptativa · Proteção do ritmo","Texturas Metal reutilizables · Cola adaptativa · Protección de cadencia","Réutilisation des textures Metal · File adaptative · Protection de la cadence","Riutilizzo texture Metal · Coda adattiva · Protezione cadenza","Metal-Texturen wiederverwenden · Adaptive Warteschlange · Taktschutz","Metalテクスチャ再利用・適応キュー・速度保護"]
        case .standard: translations = ["Standard comparison","Comparação normal","Comparación estándar","Comparaison standard","Confronto standard","Standardvergleich","標準比較"]
        case .monitor: translations = ["Live Studio…","Estúdio em direto…","Estudio en directo…","Studio en direct…","Studio dal vivo…","Live-Studio…","ライブスタジオ…"]
        case .monitorTip: translations = ["Return to the game with the meters visible.","Voltar ao jogo com os medidores visíveis.","Volver al juego con los medidores visibles.","Revenir au jeu avec les vumètres.","Torna al gioco con gli indicatori visibili.","Mit sichtbaren Pegeln zum Spiel zurückkehren.","メーターを表示してゲームに戻ります。"]
        case .sound: translations = ["Sound","Som","Sonido","Son","Audio","Klang","サウンド"]
        case .output: translations = ["Output & latency","Saída e latência","Salida y latencia","Sortie et latence","Uscita e latenza","Ausgabe und Latenz","出力と遅延"]
        case .capture: translations = ["Capture","Gravação","Grabación","Enregistrement","Registrazione","Aufnahme","録音"]
        case .original: translations = ["Original stereo","Estéreo original","Estéreo original","Stéréo d’origine","Stereo originale","Originalstereo","オリジナルステレオ"]
        case .headphones: translations = ["Headphones","Auscultadores","Auriculares","Casque","Cuffie","Kopfhörer","ヘッドホン"]
        case .applyEQ: translations = ["Apply Digital HD","Aplicar Digital HD","Aplicar Digital HD","Appliquer Digital HD","Applica Digital HD","Digital HD anwenden","Digital HDを適用"]
        case .loadEQ: translations = ["Load the values and apply Digital HD.","Carrega os valores e aplica Digital HD.","Carga los valores y aplica Digital HD.","Chargez les valeurs et appliquez Digital HD.","Carica i valori e applica Digital HD.","Werte laden und Digital HD anwenden.","値を読み込み、Digital HDを適用します。"]
        case .bass: translations = ["Bass","Graves","Graves","Graves","Bassi","Bässe","低音"]
        case .mid: translations = ["Mid","Médios","Medios","Médiums","Medi","Mitten","中音"]
        case .treble: translations = ["Treble","Agudos","Agudos","Aigus","Alti","Höhen","高音"]
        case .device: translations = ["Device","Dispositivo","Dispositivo","Appareil","Dispositivo","Gerät","デバイス"]
        case .system: translations = ["System default","Predefinição do sistema","Predeterminado del sistema","Par défaut du système","Predefinito di sistema","Systemstandard","システム標準"]
        case .refresh: translations = ["Refresh","Atualizar","Actualizar","Actualiser","Aggiorna","Aktualisieren","更新"]
        case .buffer: translations = ["Buffer","Buffer","Búfer","Tampon","Buffer","Puffer","バッファ"]
        case .active: translations = ["Active","Ativo","Activo","Actif","Attivo","Aktiv","使用中"]
        case .session: translations = ["Session only. Ultra Low Latency is experimental.","Só nesta sessão. A latência ultrabaixa é experimental.","Solo en esta sesión. Latencia ultrabaja experimental.","Pour cette session. La latence très faible est expérimentale.","Solo per la sessione. Latenza ultra bassa sperimentale.","Nur diese Sitzung. Ultraniedrige Latenz ist experimentell.","このセッションのみ。超低遅延は実験的です。"]
        case .applyOutput: translations = ["Apply output & buffer","Aplicar saída e buffer","Aplicar salida y búfer","Appliquer la sortie et le tampon","Applica uscita e buffer","Ausgabe und Puffer anwenden","出力とバッファを適用"]
        case .arm: translations = ["Arm capture","Preparar gravação","Preparar grabación","Préparer la prise","Prepara registrazione","Aufnahme vorbereiten","録音待機"]
        case .stop: translations = ["Stop capture","Parar gravação","Detener grabación","Arrêter la prise","Ferma registrazione","Aufnahme stoppen","録音停止"]
        case .voices: translations = ["Include four chip voices","Incluir os quatro canais","Incluir los cuatro canales","Inclure les quatre voix","Includi le quattro voci","Vier Stimmen einbeziehen","4チャンネルを含める"]
        case .export: translations = ["Master export","Formato de exportação","Formato de exportación","Format d’export","Formato di esportazione","Exportformat","書き出し形式"]
        case .mastering: translations = ["Studio mastering for export","Masterização na exportação","Masterización al exportar","Mastering à l’export","Mastering per l’esportazione","Mastering beim Export","書き出し時にマスタリング"]
        case .flac: translations = ["Export FLAC…","Exportar FLAC…","Exportar FLAC…","Exporter en FLAC…","Esporta FLAC…","FLAC exportieren…","FLAC書き出し…"]
        case .stems: translations = ["Export four voices…","Exportar quatro canais…","Exportar cuatro canales…","Exporter les quatre voix…","Esporta quattro voci…","Vier Stimmen exportieren…","4チャンネル書き出し…"]
        case .discard: translations = ["Discard","Descartar","Descartar","Supprimer","Scarta","Verwerfen","破棄"]
        case .privacy: translations = ["Capture uses original PCM before EQ and spatial processing.","A gravação usa PCM original antes do EQ e do áudio espacial.","La grabación usa PCM original antes del EQ y del audio espacial.","La prise utilise le PCM d’origine avant égalisation et spatialisation.","La registrazione usa il PCM originale prima di EQ e audio spaziale.","Aufnahme des Original-PCM vor EQ und Raumklang.","EQと空間処理前のオリジナルPCMを録音します。"]
        case .avWaiting: translations = ["Waiting for audio","A aguardar áudio","Esperando audio","En attente du son","In attesa di audio","Warte auf Audio","音声を待機中"]
        case .sampleOffset: translations = ["Max offset (samples)","Desvio máx. (amostras)","Desvío máx. (muestras)","Écart max. (échantillons)","Scarto max. (campioni)","Max. Abweichung (Samples)","最大誤差 (サンプル)"]
        case .avFaults: translations = ["Faults","Falhas","Fallos","Erreurs","Errori","Fehler","エラー"]
        case .avTip: translations = ["Checks audio against the emulated clock. Device latency is separate.","Compara o áudio com o relógio emulado. A latência da saída é independente.","Compara el audio con el reloj emulado. La latencia de salida es independiente.","Compare le son à l’horloge émulée. La latence de sortie est indépendante.","Confronta l’audio con il clock emulato. La latenza di uscita è indipendente.","Vergleicht Audio mit der emulierten Uhr. Die Ausgabelatenz ist davon unabhängig.","エミュレートしたクロックと音声を比較します。出力遅延は別の指標です。"]
        case .armed: translations = ["Return to the game to record. Pause to stop.","Volta ao jogo para gravar. Faz pausa para parar.","Vuelve al juego para grabar. Pausa para detener.","Revenez au jeu pour enregistrer. Mettez en pause pour arrêter.","Torna al gioco per registrare. Metti in pausa per fermare.","Zum Aufnehmen zurück zum Spiel. Pause beendet die Aufnahme.","ゲームに戻ると録音し、一時停止で終了します。"]
        }
        let index = InterfaceLanguage.allCases.firstIndex(of: language) ?? 0
        return translations[index]
    }
}
