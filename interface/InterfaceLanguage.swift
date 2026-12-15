import Foundation

/// A host chooses the application language. Persist raw BCP-47 identifiers,
/// not display names. An unsupported preference falls back to English.
public enum InterfaceLanguage: String, CaseIterable, Codable {
    case english = "en"
    case portuguese = "pt-PT"
    case spanish = "es"
    case french = "fr"
    case italian = "it"
    case german = "de"
    case japanese = "ja"
    public var nativeName: String {
        switch self {
        case .english: return "English"
        case .portuguese: return "Português (Portugal)"
        case .spanish: return "Español"
        case .french: return "Français"
        case .italian: return "Italiano"
        case .german: return "Deutsch"
        case .japanese: return "日本語"
        }
    }
    public var locale: Locale { Locale(identifier:rawValue) }
    public static func resolve(_ preferred: [String]) -> Self {
        for tag in preferred {
            let code=tag.replacingOccurrences(of:"_",with:"-").split(separator:"-").first?.lowercased()
            switch code {
            case "en": return .english
            case "pt": return .portuguese
            case "es": return .spanish
            case "fr": return .french
            case "it": return .italian
            case "de": return .german
            case "ja": return .japanese
            default: continue
            }
        }
        return .english
    }
    fileprivate var index: Int {
        switch self {
        case .english: return 0
        case .portuguese: return 1
        case .spanish: return 2
        case .french: return 3
        case .italian: return 4
        case .german: return 5
        case .japanese: return 6
        }
    }
}
/// Shared UI vocabulary; game-specific descriptions and user-entered names
/// remain owned by the host. This is not a translated user manual.
public enum InterfaceText: CaseIterable {
    case menu
    case select
    case back
    case visualStudio
    case search
    case noMatches
    case unavailable
    case current
    case apply
    case cancel
    case previewUnavailable
    case all
    case favorites
    case addFavorite
    case removeFavorite
    case compare
    case proposed
    case profiles
    case profileName
    case saveCurrent
    case rename
    case delete
    case confirmDelete
    case noProfiles
    case display
    case audio
    case controllers
    case saveBackup
    case saveStates
    case trainers
    case gameLibrary
    case help
    case performance
    case readOnly
    case experimental
    case available
    case noMeasurements
    case open
    case notMeasured
    case setting
    case atEntry
    case emptyMenu
    case shadowMasks
    case displayPresets
    case scaleFilters
    case clearSearch
    case bigPicture
    case navigation
    case keyboard
    case letters
    case accents
    case symbols
    case kana
    case shift
    case space
    case cursorLeft
    case cursorRight
    case backspace
    case clear
    case done
    case noticeInfo
    case noticeSuccess
    case noticeWarning
    case noticeError
    case profileSaved, profileRenamed, profileDuplicate, profileLimit, profileStale, profileFailed
    public func text(_ language: InterfaceLanguage) -> String {
        let translations: [String]
        switch self {
        case .menu: translations=["Menu","Menu","Menú","Menu","Menu","Menü","メニュー"]
        case .select: translations=["Select","Selecionar","Seleccionar","Sélectionner","Seleziona","Auswählen","選択"]
        case .back: translations=["Back","Voltar","Volver","Retour","Indietro","Zurück","戻る"]
        case .visualStudio: translations=["Visual Studio","Estúdio visual","Estudio visual","Studio visuel","Studio visivo","Bildstudio","映像スタジオ"]
        case .search: translations=["Search","Pesquisar","Buscar","Rechercher","Cerca","Suchen","検索"]
        case .noMatches: translations=["No matching options","Nenhuma opção encontrada","No hay opciones coincidentes","Aucune option correspondante","Nessuna opzione corrispondente","Keine passenden Optionen","一致する項目がありません"]
        case .unavailable: translations=["Unavailable","Indisponível","No disponible","Indisponible","Non disponibile","Nicht verfügbar","利用不可"]
        case .current: translations=["Current","Atual","Actual","Actuel","Attuale","Aktuell","現在"]
        case .apply: translations=["Apply","Aplicar","Aplicar","Appliquer","Applica","Anwenden","適用"]
        case .cancel: translations=["Cancel","Cancelar","Cancelar","Annuler","Annulla","Abbrechen","キャンセル"]
        case .previewUnavailable: translations=["Preview unavailable","Pré-visualização indisponível","Vista previa no disponible","Aperçu indisponible","Anteprima non disponibile","Vorschau nicht verfügbar","プレビューなし"]
        case .all: translations=["All","Todas","Todas","Toutes","Tutte","Alle","すべて"]
        case .favorites: translations=["Favorites","Favoritos","Favoritos","Favoris","Preferiti","Favoriten","お気に入り"]
        case .addFavorite: translations=["Add favorite","Adicionar aos favoritos","Añadir a favoritos","Ajouter aux favoris","Aggiungi ai preferiti","Zu Favoriten hinzufügen","お気に入りに追加"]
        case .removeFavorite: translations=["Remove favorite","Remover dos favoritos","Quitar de favoritos","Retirer des favoris","Rimuovi dai preferiti","Aus Favoriten entfernen","お気に入りから削除"]
        case .compare: translations=["Compare A/B","Comparar A/B","Comparar A/B","Comparer A/B","Confronta A/B","A/B vergleichen","A/B 比較"]
        case .proposed: translations=["Proposed","Proposta","Propuesta","Proposé","Proposta","Vorschlag","変更案"]
        case .profiles: translations=["Visual profiles","Perfis visuais","Perfiles visuales","Profils visuels","Profili visivi","Bildprofile","映像プロファイル"]
        case .profileName: translations=["Profile name","Nome do perfil","Nombre del perfil","Nom du profil","Nome del profilo","Profilname","プロファイル名"]
        case .saveCurrent: translations=["Save current","Guardar configuração atual","Guardar configuración actual","Enregistrer les réglages actuels","Salva impostazioni attuali","Aktuelle Einstellungen speichern","現在の設定を保存"]
        case .rename: translations=["Rename","Mudar nome","Cambiar nombre","Renommer","Rinomina","Umbenennen","名前を変更"]
        case .delete: translations=["Delete","Eliminar","Eliminar","Supprimer","Elimina","Löschen","削除"]
        case .confirmDelete: translations=["Delete this profile?","Eliminar este perfil?","¿Eliminar este perfil?","Supprimer ce profil ?","Eliminare questo profilo?","Dieses Profil löschen?","このプロファイルを削除しますか？"]
        case .noProfiles: translations=["No saved profiles","Sem perfis guardados","No hay perfiles guardados","Aucun profil enregistré","Nessun profilo salvato","Keine gespeicherten Profile","保存済みプロファイルなし"]
        case .display: translations=["Display","Imagem","Imagen","Image","Schermo","Bild","映像"]
        case .audio: translations=["Audio","Áudio","Audio","Audio","Audio","Audio","オーディオ"]
        case .controllers: translations=["Controllers","Comandos","Mandos","Manettes","Controller","Controller","コントローラー"]
        case .saveBackup: translations=["Save & Backup","Guardar e cópias de segurança","Guardado y copias de seguridad","Sauvegarde et copies","Salvataggio e backup","Speichern und sichern","保存とバックアップ"]
        case .saveStates: translations=["Game save states","Estados de jogo","Estados de juego","États de sauvegarde","Stati di gioco","Spielstände","ステートセーブ"]
        case .trainers: translations=["Trainers","Trainers","Trainers","Trainers","Trainer","Trainer","トレーナー"]
        case .gameLibrary: translations=["Game Library","Biblioteca de jogos","Biblioteca de juegos","Bibliothèque de jeux","Libreria giochi","Spielbibliothek","ゲームライブラリ"]
        case .help: translations=["User Manual","Manual de utilização","Manual de usuario","Manuel d’utilisation","Manuale utente","Benutzerhandbuch","ユーザーマニュアル"]
        case .performance: translations=["Performance","Desempenho","Rendimiento","Performances","Prestazioni","Leistung","パフォーマンス"]
        case .readOnly: translations=["Read only","Só de leitura","Solo lectura","Lecture seule","Sola lettura","Schreibgeschützt","読み取り専用"]
        case .experimental: translations=["Experimental","Experimental","Experimental","Expérimental","Sperimentale","Experimentell","実験的"]
        case .available: translations=["Available","Disponível","Disponible","Disponible","Disponibile","Verfügbar","利用可能"]
        case .noMeasurements: translations=["No measurements","Sem medições","Sin mediciones","Aucune mesure","Nessuna misurazione","Keine Messwerte","測定値なし"]
        case .open: translations=["Open","Abrir","Abrir","Ouvrir","Apri","Öffnen","開く"]
        case .notMeasured: translations=["Not measured","Não medido","Sin medir","Non mesuré","Non misurato","Nicht gemessen","未測定"]
        case .setting: translations=["Setting","Configuração","Ajuste","Réglage","Impostazione","Einstellung","設定"]
        case .atEntry: translations=["At entry","À entrada","Al entrar","À l’ouverture","All’apertura","Beim Öffnen","開始時"]
        case .emptyMenu: translations=["No available actions","Sem ações disponíveis","No hay acciones disponibles","Aucune action disponible","Nessuna azione disponibile","Keine verfügbaren Aktionen","利用可能な操作がありません"]
        case .shadowMasks: translations=["Shadow masks","Máscaras CRT","Máscaras CRT","Masques CRT","Maschere CRT","CRT-Masken","シャドウマスク"]
        case .displayPresets: translations=["Display presets","Predefinições de imagem","Ajustes de imagen","Préréglages d’image","Preimpostazioni video","Bildvorgaben","映像プリセット"]
        case .scaleFilters: translations=["Scaling filters","Filtros de escala","Filtros de escalado","Filtres de mise à l’échelle","Filtri di ridimensionamento","Skalierungsfilter","拡大縮小フィルター"]
        case .clearSearch: translations=["Clear search","Limpar pesquisa","Borrar búsqueda","Effacer la recherche","Cancella ricerca","Suche löschen","検索をクリア"]
        case .bigPicture: translations=["Big Picture","Modo TV","Modo TV","Mode TV","Modalità TV","TV-Modus","テレビモード"]
        case .navigation: translations=["Navigate","Navegar","Navegar","Naviguer","Naviga","Navigieren","移動"]
        case .keyboard: translations=["Keyboard","Teclado","Teclado","Clavier","Tastiera","Tastatur","キーボード"]
        case .letters: translations=["Letters","Letras","Letras","Lettres","Lettere","Buchstaben","文字"]
        case .accents: translations=["Accents","Acentos","Acentos","Accents","Accenti","Akzente","アクセント"]
        case .symbols: translations=["Symbols","Símbolos","Símbolos","Symboles","Simboli","Symbole","記号"]
        case .kana: translations=["Hiragana","Hiragana","Hiragana","Hiragana","Hiragana","Hiragana","ひらがな"]
        case .shift: translations=["Shift","Maiúsculas","Mayúsculas","Majuscules","Maiuscole","Großschreibung","大文字"]
        case .space: translations=["Space","Espaço","Espacio","Espace","Spazio","Leerzeichen","スペース"]
        case .cursorLeft: translations=["Cursor left","Cursor à esquerda","Cursor a la izquierda","Curseur à gauche","Cursore a sinistra","Cursor nach links","カーソルを左へ"]
        case .cursorRight: translations=["Cursor right","Cursor à direita","Cursor a la derecha","Curseur à droite","Cursore a destra","Cursor nach rechts","カーソルを右へ"]
        case .backspace: translations=["Backspace","Apagar carácter","Borrar carácter","Effacer le caractère","Cancella carattere","Zeichen löschen","一文字削除"]
        case .clear: translations=["Clear","Limpar","Borrar","Effacer","Cancella","Leeren","クリア"]
        case .done: translations=["Done","Concluir","Listo","Terminer","Fine","Fertig","完了"]
        case .noticeInfo: translations=["Information","Informação","Información","Information","Informazioni","Information","情報"]
        case .noticeSuccess: translations=["Success","Sucesso","Correcto","Succès","Successo","Erfolg","成功"]
        case .noticeWarning: translations=["Warning","Aviso","Aviso","Avertissement","Avviso","Warnung","警告"]
        case .profileSaved: translations=["Profile saved","Perfil guardado","Perfil guardado","Profil enregistré","Profilo salvato","Profil gespeichert","プロファイルを保存しました"]
        case .profileRenamed: translations=["Profile renamed","Nome do perfil alterado","Perfil renombrado","Profil renommé","Profilo rinominato","Profil umbenannt","プロファイル名を変更しました"]
        case .profileDuplicate: translations=["A profile already has this name","Já existe um perfil com este nome","Ya existe un perfil con este nombre","Ce nom de profil existe déjà","Esiste già un profilo con questo nome","Dieser Profilname ist bereits vergeben","同じ名前のプロファイルがあります"]
        case .profileLimit: translations=["Profile limit reached","Limite de perfis atingido","Límite de perfiles alcanzado","Limite de profils atteinte","Limite di profili raggiunto","Profillimit erreicht","プロファイル数が上限に達しました"]
        case .profileStale: translations=["Settings changed. Reopen profiles.","As definições mudaram. Volta a abrir os perfis.","La configuración cambió. Vuelve a abrir los perfiles.","Réglages modifiés. Rouvrez les profils.","Impostazioni cambiate. Riapri i profili.","Einstellungen geändert. Profile erneut öffnen.","設定が変更されました。プロファイルを開き直してください。"]
        case .profileFailed: translations=["Could not verify the profile","Não foi possível verificar o perfil","No se pudo verificar el perfil","Impossible de vérifier le profil","Impossibile verificare il profilo","Profil konnte nicht überprüft werden","プロファイルを確認できませんでした"]
        case .noticeError: translations=["Error","Erro","Error","Erreur","Errore","Fehler","エラー"]
        }
        return translations[language.index]
    }
}
public extension InterfaceFeature {
    func localizedTitle(_ language: InterfaceLanguage) -> String {
        let key: InterfaceText
        switch self {
        case .display: key = .display
        case .audio: key = .audio
        case .controllers: key = .controllers
        case .saveBackup: key = .saveBackup
        case .saveStates: key = .saveStates
        case .trainers: key = .trainers
        case .gameLibrary: key = .gameLibrary
        case .help: key = .help
        case .performance: key = .performance
        }
        return key.text(language)
    }
}
public extension InterfaceFeatureAccess {
    func localizedTitle(_ language: InterfaceLanguage) -> String {
        let key: InterfaceText
        switch self {
        case .unavailable: key = .unavailable
        case .readOnly: key = .readOnly
        case .experimental: key = .experimental
        case .available: key = .available
        }
        return key.text(language)
    }
}
public extension InterfaceReading {
    func localizedText(_ language: InterfaceLanguage) -> String {
        let key: InterfaceText
        switch origin {
        case .snapshot: key = .atEntry
        case .setting: key = .setting
        case .unavailable: key = .notMeasured
        }
        return "\(label): \(value)  [\(key.text(language))]"
    }
}
