import AppKit
import Carbon.HIToolbox
import SnapgridCore

/// A global keyboard shortcut.
struct Shortcut {
    let keyCode: Int
    let modifiers: NSEvent.ModifierFlags
    /// The character NSMenu uses to display the key.
    let keyEquivalent: String

    var carbonModifiers: UInt32 {
        var flags: UInt32 = 0
        if modifiers.contains(.control) { flags |= UInt32(controlKey) }
        if modifiers.contains(.option) { flags |= UInt32(optionKey) }
        if modifiers.contains(.command) { flags |= UInt32(cmdKey) }
        if modifiers.contains(.shift) { flags |= UInt32(shiftKey) }
        return flags
    }

    /// Default shortcuts: everything is on Control + Option.
    static func `default`(for action: WindowAction) -> Shortcut? {
        let base: NSEvent.ModifierFlags = [.control, .option]
        func key(_ code: Int, _ equivalent: String, _ extra: NSEvent.ModifierFlags = []) -> Shortcut {
            Shortcut(keyCode: code, modifiers: base.union(extra), keyEquivalent: equivalent)
        }
        func arrow(_ functionKey: Int) -> String { String(Character(UnicodeScalar(functionKey)!)) }

        switch action {
        case .leftHalf: return key(kVK_LeftArrow, arrow(NSLeftArrowFunctionKey))
        case .rightHalf: return key(kVK_RightArrow, arrow(NSRightArrowFunctionKey))
        case .topHalf: return key(kVK_UpArrow, arrow(NSUpArrowFunctionKey))
        case .bottomHalf: return key(kVK_DownArrow, arrow(NSDownArrowFunctionKey))
        case .topLeft: return key(kVK_ANSI_U, "u")
        case .topRight: return key(kVK_ANSI_I, "i")
        case .bottomLeft: return key(kVK_ANSI_J, "j")
        case .bottomRight: return key(kVK_ANSI_K, "k")
        case .firstThird: return key(kVK_ANSI_D, "d")
        case .centerThird: return key(kVK_ANSI_F, "f")
        case .lastThird: return key(kVK_ANSI_G, "g")
        case .firstTwoThirds: return key(kVK_ANSI_E, "e")
        case .lastTwoThirds: return key(kVK_ANSI_T, "t")
        case .maximize: return key(kVK_Return, "\r")
        case .almostMaximize: return key(kVK_Return, "\r", .shift)
        case .maximizeHeight: return key(kVK_UpArrow, arrow(NSUpArrowFunctionKey), .shift)
        case .center: return key(kVK_ANSI_C, "c")
        case .larger: return key(kVK_ANSI_Equal, "=")
        case .smaller: return key(kVK_ANSI_Minus, "-")
        case .restore: return key(kVK_Delete, String(Character(UnicodeScalar(NSBackspaceCharacter)!)))
        case .nextDisplay: return key(kVK_RightArrow, arrow(NSRightArrowFunctionKey), .command)
        case .previousDisplay: return key(kVK_LeftArrow, arrow(NSLeftArrowFunctionKey), .command)
        }
    }
}

/// Registers system-wide hotkeys with the Carbon Event Manager. These work
/// without Accessibility permission and never see other keystrokes.
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var nextID: UInt32 = 1
    private var eventHandler: EventHandlerRef?
    private let signature: OSType = 0x534E_4744 // "SNGD"

    /// Returns false if another app already owns the shortcut.
    @discardableResult
    func register(_ shortcut: Shortcut, handler: @escaping () -> Void) -> Bool {
        installHandlerIfNeeded()
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(shortcut.keyCode),
            shortcut.carbonModifiers,
            EventHotKeyID(signature: signature, id: id),
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, let ref else { return false }
        refs[id] = ref
        handlers[id] = handler
        return true
    }

    func unregisterAll() {
        refs.values.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
        handlers.removeAll()
    }

    private func installHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr else { return status }
            HotKeyCenter.shared.handlers[hotKeyID.id]?()
            return noErr
        }, 1, &spec, nil, &eventHandler)
    }
}
