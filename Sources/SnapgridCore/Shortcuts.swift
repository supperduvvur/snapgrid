/// Modifier keys of a shortcut. Stored as its own type so the core stays free of AppKit.
public struct Modifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let control = Modifiers(rawValue: 1 << 0)
    public static let option = Modifiers(rawValue: 1 << 1)
    public static let shift = Modifiers(rawValue: 1 << 2)
    public static let command = Modifiers(rawValue: 1 << 3)
}

/// A key plus modifiers. `keyCode` is the physical key (a `kVK_` virtual key
/// code), so shortcuts stay on the same keys whatever the keyboard layout.
public struct KeyCombo: Codable, Hashable, Sendable {
    public var keyCode: Int
    public var modifiers: Modifiers

    public init(keyCode: Int, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public var isFunctionKey: Bool { KeyCode.functionKeys.contains(keyCode) }

    /// A shortcut must use Control, Option or Command (Shift alone would block
    /// normal typing). F-keys may be used on their own.
    public var isValidGlobalShortcut: Bool {
        isFunctionKey || !modifiers.intersection([.control, .option, .command]).isEmpty
    }
}

/// Virtual key codes (same values as Carbon's `kVK_` constants).
public enum KeyCode {
    public static let a = 0x00, s = 0x01, d = 0x02, f = 0x03, g = 0x05, c = 0x08
    public static let e = 0x0E, t = 0x11, u = 0x20, i = 0x22, j = 0x26, k = 0x28
    public static let equal = 0x18, minus = 0x1B
    public static let returnKey = 0x24, tab = 0x30, space = 0x31, delete = 0x33, escape = 0x35
    public static let home = 0x73, pageUp = 0x74, forwardDelete = 0x75, end = 0x77, pageDown = 0x79
    public static let leftArrow = 0x7B, rightArrow = 0x7C, downArrow = 0x7D, upArrow = 0x7E

    /// F1 through F20, in order.
    public static let functionKeys: [Int] = [
        0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65, 0x6D,
        0x67, 0x6F, 0x69, 0x6B, 0x71, 0x6A, 0x40, 0x4F, 0x50, 0x5A,
    ]
}

extension WindowAction {
    /// Built-in shortcuts: everything on Control + Option.
    public var defaultShortcut: KeyCombo? {
        let base: Modifiers = [.control, .option]
        func key(_ code: Int, _ extra: Modifiers = []) -> KeyCombo {
            KeyCombo(keyCode: code, modifiers: base.union(extra))
        }
        switch self {
        case .leftHalf: return key(KeyCode.leftArrow)
        case .rightHalf: return key(KeyCode.rightArrow)
        case .topHalf: return key(KeyCode.upArrow)
        case .bottomHalf: return key(KeyCode.downArrow)
        case .topLeft: return key(KeyCode.u)
        case .topRight: return key(KeyCode.i)
        case .bottomLeft: return key(KeyCode.j)
        case .bottomRight: return key(KeyCode.k)
        case .firstThird: return key(KeyCode.d)
        case .centerThird: return key(KeyCode.f)
        case .lastThird: return key(KeyCode.g)
        case .firstTwoThirds: return key(KeyCode.e)
        case .lastTwoThirds: return key(KeyCode.t)
        case .maximize: return key(KeyCode.returnKey)
        case .almostMaximize: return key(KeyCode.returnKey, .shift)
        case .maximizeHeight: return key(KeyCode.upArrow, .shift)
        case .center: return key(KeyCode.c)
        case .larger: return key(KeyCode.equal)
        case .smaller: return key(KeyCode.minus)
        case .restore: return key(KeyCode.delete)
        case .nextDisplay: return key(KeyCode.rightArrow, .command)
        case .previousDisplay: return key(KeyCode.leftArrow, .command)
        }
    }
}

/// The user's shortcuts, stored as changes from the defaults so new defaults
/// in later versions reach users who never touched them.
public struct ShortcutMap: Codable, Equatable, Sendable {
    /// Shortcuts the user changed, keyed by `WindowAction.rawValue`.
    public var overrides: [String: KeyCombo] = [:]
    /// Actions whose shortcut the user removed.
    public var disabled: Set<String> = []

    public init() {}

    public func combo(for action: WindowAction) -> KeyCombo? {
        if disabled.contains(action.rawValue) { return nil }
        return overrides[action.rawValue] ?? action.defaultShortcut
    }

    /// Sets (or, with nil, removes) the shortcut for `action`.
    public mutating func set(_ combo: KeyCombo?, for action: WindowAction) {
        let key = action.rawValue
        if let combo {
            disabled.remove(key)
            overrides[key] = combo == action.defaultShortcut ? nil : combo
        } else {
            overrides[key] = nil
            disabled.insert(key)
        }
    }

    /// The action other than `excluded` that already uses `combo`, if any.
    public func action(using combo: KeyCombo, excluding excluded: WindowAction? = nil) -> WindowAction? {
        WindowAction.allCases.first { $0 != excluded && self.combo(for: $0) == combo }
    }

    public var isDefault: Bool { overrides.isEmpty && disabled.isEmpty }
}
