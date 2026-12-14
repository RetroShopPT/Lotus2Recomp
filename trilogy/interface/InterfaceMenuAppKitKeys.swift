#if canImport(AppKit)
import AppKit

/// Optional AppKit adapter. Do not install a global monitor. The app forwards
/// only key-down events from its own focused menu window, with text editing
/// (including input-method composition) identified by the host.
public enum InterfaceMenuAppKitKeys {
    public static func command(for event: NSEvent, menuFocused: Bool,
                               textEditing: Bool) -> InterfaceMenuCommand? {
        guard menuFocused, event.type == .keyDown else { return nil }
        let key: InterfaceMenuKey
        switch event.keyCode {
        case 123: key = .left
        case 124: key = .right
        case 125: key = .down
        case 126: key = .up
        case 48: key = .tab
        case 36,76: key = .returnKey
        case 49: key = .space
        case 53: key = .escape
        default: return nil
        }
        let flags=event.modifierFlags
        return key.command(shift:flags.contains(.shift),
            shortcutModifier:!flags.intersection([.command,.control,.option]).isEmpty,
            textEditing:textEditing,isRepeat:event.isARepeat)
    }
}
#endif
