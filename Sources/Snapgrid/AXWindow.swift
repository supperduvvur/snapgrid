import AppKit
import ApplicationServices

/// A window belonging to another app, controlled through the Accessibility API.
/// Frames are in Accessibility coordinates (top-left origin, y grows downward).
struct AXWindow: Hashable {
    let element: AXUIElement

    /// The focused window of the frontmost app.
    static func focused() -> AXWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return nil }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let window: AXUIElement = copy(appElement, attribute) { return AXWindow(element: window) }
        }
        return nil
    }

    /// The window under a point on screen, in Accessibility coordinates.
    static func at(_ point: CGPoint) -> AXWindow? {
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &hit) == .success,
              let hit
        else { return nil }
        let role: String? = copy(hit, kAXRoleAttribute)
        if role == kAXWindowRole { return AXWindow(element: hit) }
        if let window: AXUIElement = copy(hit, kAXWindowAttribute) { return AXWindow(element: window) }
        return nil
    }

    var pid: pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(element, &pid) == .success ? pid : nil
    }

    var frame: CGRect? {
        guard let positionValue: AXValue = Self.copy(element, kAXPositionAttribute),
              let sizeValue: AXValue = Self.copy(element, kAXSizeAttribute)
        else { return nil }
        var origin = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(positionValue, .cgPoint, &origin)
        AXValueGetValue(sizeValue, .cgSize, &size)
        return CGRect(origin: origin, size: size)
    }

    func setFrame(_ frame: CGRect) {
        // Apps with "enhanced user interface" on (turned on by some assistive
        // tools) animate and often ignore programmatic resizes; switch it off
        // for the duration of the move.
        let app = pid.map(AXUIElementCreateApplication)
        let enhancedUI = "AXEnhancedUserInterface" as CFString
        let hadEnhancedUI = app.flatMap { Self.copy($0, enhancedUI as String) as Bool? } ?? false
        if hadEnhancedUI, let app { AXUIElementSetAttributeValue(app, enhancedUI, kCFBooleanFalse) }
        defer { if hadEnhancedUI, let app { AXUIElementSetAttributeValue(app, enhancedUI, kCFBooleanTrue) } }

        // Size, then position, then size again: the first resize can be
        // clamped by the old display's bounds when moving between displays.
        setSize(frame.size)
        setPosition(frame.origin)
        setSize(frame.size)
    }

    private func setPosition(_ point: CGPoint) {
        var point = point
        if let value = AXValueCreate(.cgPoint, &point) {
            AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
        }
    }

    private func setSize(_ size: CGSize) {
        var size = size
        if let value = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value)
        }
    }

    private static func copy<T>(_ element: AXUIElement, _ attribute: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? T
    }

    static func == (lhs: AXWindow, rhs: AXWindow) -> Bool { CFEqual(lhs.element, rhs.element) }
    func hash(into hasher: inout Hasher) { hasher.combine(CFHash(element)) }
}

extension NSScreen {
    /// The whole display, in Accessibility coordinates.
    var axFrame: CGRect { Self.flip(frame) }
    /// The display minus menu bar and Dock, in Accessibility coordinates.
    var axVisibleFrame: CGRect { Self.flip(visibleFrame) }

    /// Converts between Cocoa (bottom-left origin) and Accessibility
    /// (top-left origin) coordinates. The conversion is its own inverse.
    static func flip(_ rect: CGRect) -> CGRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// The display holding most of `rect` (Accessibility coordinates).
    static func best(for rect: CGRect) -> NSScreen? {
        let scored = screens.map { screen -> (NSScreen, CGFloat) in
            let overlap = screen.axFrame.intersection(rect)
            return (screen, overlap.isNull ? 0 : overlap.width * overlap.height)
        }
        if let best = scored.max(by: { $0.1 < $1.1 }), best.1 > 0 { return best.0 }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        return screens.first { $0.axFrame.contains(center) } ?? main
    }

    /// Displays ordered left to right (then top to bottom).
    static var ordered: [NSScreen] {
        screens.sorted { ($0.axFrame.minX, $0.axFrame.minY) < ($1.axFrame.minX, $1.axFrame.minY) }
    }
}
