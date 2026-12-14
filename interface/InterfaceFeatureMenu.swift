import Foundation

/// Ready-to-use launcher for the existing host feature registry. The exact
/// feature action is revalidated by the host; unavailable and read-only
/// capabilities stay visible but cannot activate a feature route.
public enum InterfaceFeatureMenu {
    public static func snapshot(scope: InterfaceMenuScope, host: InterfaceHostSession,
                                language: InterfaceLanguage) -> InterfaceMenuSnapshot? {
        guard scope.isCurrent(host:host), let configuration=host.configuration else { return nil }
        let items=InterfaceFeature.allCases.map { feature -> InterfaceMenuItem in
            let status=configuration.status(feature)
            // Default unavailable detail is already represented by the localized status.
            let prefix=status.access.localizedTitle(language)
            let detail=configuration.features[feature]?.detail ?? ""
            return .init(id:feature.rawValue,title:feature.localizedTitle(language),
                         detail:detail.isEmpty ? prefix : prefix+" • "+detail,
                         enabled:status.access.canInteract)
        }
        return try? .init(scope:scope,items:items)
    }
    public static func ticket(for request: InterfaceMenuRequest, current: InterfaceMenuSnapshot,
                              host: InterfaceHostSession, language: InterfaceLanguage) -> InterfaceActionTicket? {
        guard let authoritative=snapshot(scope:current.scope,host:host,language:language),
              authoritative==current, request.isCurrent(snapshot:current,host:host),
              case .activate(let id)=request.route, let feature=InterfaceFeature(rawValue:id) else { return nil }
        return host.actionTicket(for:feature,actionID:feature.rawValue)
    }
}
