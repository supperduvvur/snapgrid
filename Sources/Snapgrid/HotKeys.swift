import AppKit
import Carbon.HIToolbox
import SnapgridCore

// MARK: - KeyCombo + AppKit

extension KeyCombo {
    /// The shortcut typed in `event`, keeping only the four shortcut modifiers.
    init(event: NSEvent) {
        var modifiers: Modifiers = []
        let flags = event.modifierFlags
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.command) { modifiers.insert(.command) }
        self.init(keyCode: Int(event.keyCode), modifiers: modifiers)
    }

    var eventModifiers: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers.contains(.control) { flags.insert(.control) }
        if modifiers.contains(.option) { flags.insert(.option) }
        if modifiers.contains(.shift) { flags.insert(.shift) }
        if modifiers.contains(.command) { flags.insert(.command) }
        return flags
    }

    var carbonModifiers: UInt32 {
        var flags: UInt32 = 0
        if modifiers.contains(.control) { flags |= UInt32(controlKey) }
        if modifiers.contains(.option) { flags |= UInt32(optionKey) }
        if modifiers.contains(.shift) { flags |= UInt32(shiftKey) }
        if modifiers.contains(.command) { flags |= UInt32(cmdKey) }
        return flags
    }

    /// For example "⌃⌥←" or "⌘⇧K".
    var displayString: String { Self.symbols(for: modifiers) + KeyNames.displayName(for: keyCode) }

    /// The character NSMenu uses to show this key next to a menu item.
    var menuKeyEquivalent: String { KeyNames.menuKeyEquivalent(for: keyCode) }

    static func symbols(for modifiers: Modifiers) -> String {
        // Apple's standard order.
        (modifiers.contains(.control) ? "⌃" : "") + (modifiers.contains(.option) ? "⌥" : "")
            + (modifiers.contains(.shift) ? "⇧" : "") + (modifiers.contains(.command) ? "⌘" : "")
    }
}

/// Names for physical keys, using the current keyboard layout for character keys.
enum KeyNames {
    private static let special: [Int: (display: String, menu: Int)] = {
        var table: [Int: (String, Int)] = [
            KeyCode.leftArrow: ("←", NSLeftArrowFunctionKey),
            KeyCode.rightArrow: ("→", NSRightArrowFunctionKey),
            KeyCode.upArrow: ("↑", NSUpArrowFunctionKey),
            KeyCode.downArrow: ("↓", NSDownArrowFunctionKey),
            KeyCode.returnKey: ("↩", NSCarriageReturnCharacter),
            KeyCode.delete: ("⌫", NSBackspaceCharacter),
            KeyCode.forwardDelete: ("⌦", NSDeleteFunctionKey),
            KeyCode.tab: ("⇥", NSTabCharacter),
            KeyCode.space: ("Space", 0x20),
            KeyCode.escape: ("⎋", 0x1B),
            KeyCode.home: ("↖", NSHomeFunctionKey),
            KeyCode.end: ("↘", NSEndFunctionKey),
            KeyCode.pageUp: ("⇞", NSPageUpFunctionKey),
            KeyCode.pageDown: ("⇟", NSPageDownFunctionKey),
            kVK_ANSI_KeypadEnter: ("⌤", NSEnterCharacter),
        ]
        for (index, code) in KeyCode.functionKeys.enumerated() {
            table[code] = ("F\(index + 1)", NSF1FunctionKey + index)
        }
        return table
    }()

    static func displayName(for keyCode: Int) -> String {
        if let entry = special[keyCode] { return entry.display }
        return character(for: keyCode)?.uppercased() ?? "Key \(keyCode)"
    }

    static func menuKeyEquivalent(for keyCode: Int) -> String {
        if let entry = special[keyCode], let scalar = UnicodeScalar(entry.menu) { return String(Character(scalar)) }
        return character(for: keyCode)?.lowercased() ?? ""
    }

    /// The character a key types with no modifiers, in the current layout
    /// (falling back to an ASCII layout for layouts such as Russian or Greek).
    static func character(for keyCode: Int) -> String? {
        let sources = [TISCopyCurrentKeyboardLayoutInputSource(), TISCopyCurrentASCIICapableKeyboardLayoutInputSource()]
        for case let source? in sources.map({ $0?.takeRetainedValue() }) {
            guard let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { continue }
            let layoutData = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
            var deadKeyState: UInt32 = 0
            var characters = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = layoutData.withUnsafeBytes { raw -> OSStatus in
                guard let layout = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return OSStatus(paramErr) }
                return UCKeyTranslate(
                    layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                    OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState, characters.count, &length, &characters
                )
            }
            guard status == noErr, length > 0 else { continue }
            let string = String(utf16CodeUnits: characters, count: length)
            // Skip control characters (keys with no printable output).
            if !string.unicodeScalars.contains(where: { $0.value <= 0x20 || $0.value == 0x7F }) { return string }
        }
        return nil
    }
}

// MARK: - Saved shortcuts

/// The user's shortcuts: loads and saves them, and keeps the global hotkeys in sync.
final class ShortcutStore: ObservableObject {
    static let shared = ShortcutStore()
    private static let defaultsKey = "shortcuts"

    @Published private(set) var map: ShortcutMap
    /// Actions whose shortcut couldn't be registered because macOS or another app owns it.
    @Published private(set) var unavailable: Set<WindowAction> = []

    /// Called when a shortcut is pressed.
    var handler: ((WindowAction) -> Void)?

    /// While true no hotkeys are registered, so the shortcut recorder can see every key.
    var isPaused = false {
        didSet { if isPaused != oldValue { registerHotKeys() } }
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
           let saved = try? JSONDecoder().decode(ShortcutMap.self, from: data) {
            map = saved
        } else {
            map = ShortcutMap()
        }
    }

    func combo(for action: WindowAction) -> KeyCombo? { map.combo(for: action) }

    /// Sets a shortcut. Returns an error message instead if the shortcut is not allowed.
    @discardableResult
    func set(_ combo: KeyCombo?, for action: WindowAction) -> String? {
        if let combo {
            guard combo.isValidGlobalShortcut else { return "Add ⌃, ⌥ or ⌘" }
            if let owner = map.action(using: combo, excluding: action) { return "Used by \(owner.title)" }
        }
        map.set(combo, for: action)
        save()
        return nil
    }

    func resetToDefaults() {
        map = ShortcutMap()
        save()
    }

    private func save() {
        if map.isDefault {
            UserDefaults.standard.removeObject(forKey: Self.defaultsKey)
        } else if let data = try? JSONEncoder().encode(map) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
        registerHotKeys()
    }

    func registerHotKeys() {
        HotKeyCenter.shared.unregisterAll()
        var failed: Set<WindowAction> = []
        if !isPaused {
            for action in WindowAction.allCases {
                guard let combo = map.combo(for: action) else { continue }
                let registered = HotKeyCenter.shared.register(combo) { [weak self] in self?.handler?(action) }
                if !registered { failed.insert(action) }
            }
            // Keep the last known state while paused, so warnings don't flicker.
            if failed != unavailable { unavailable = failed }
        }
    }
}

// MARK: - Carbon hotkeys

/// Registers system-wide hotkeys with the Carbon Event Manager. These work
/// without Accessibility permission and never see other keystrokes.
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var nextID: UInt32 = 1
    private var eventHandler: EventHandlerRef?
    private let signature: OSType = 0x534E_4744 // "SNGD"

    /// Returns false if macOS or another app already owns the shortcut.
    func register(_ combo: KeyCombo, handler: @escaping () -> Void) -> Bool {
        installHandlerIfNeeded()
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(combo.keyCode),
            combo.carbonModifiers,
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
