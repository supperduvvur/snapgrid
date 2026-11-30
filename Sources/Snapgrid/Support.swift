import AppKit
import ApplicationServices
import ServiceManagement

enum Settings {
    private static let defaults = UserDefaults.standard

    static var snapOnDrag: Bool {
        get { defaults.object(forKey: "snapOnDrag") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "snapOnDrag") }
    }

    /// Space in points between snapped windows and around screen edges.
    static var gap: CGFloat {
        get { CGFloat(defaults.double(forKey: "gap")) }
        set { defaults.set(Double(newValue), forKey: "gap") }
    }

    static let gapChoices: [CGFloat] = [0, 4, 8, 12, 16, 24]
}

enum Permissions {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system dialog that sends the user to the Accessibility settings.
    static func prompt() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func openSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}

enum LaunchAtLogin {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func toggle() {
        do {
            if isEnabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Couldn't change Launch at Login"
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}

enum Icons {
    /// Menu bar icon: a display outline with the left half filled.
    static let menuBar: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 14), flipped: false) { _ in
            NSColor.black.set()
            let outline = NSBezierPath(roundedRect: NSRect(x: 1, y: 1.5, width: 16, height: 11), xRadius: 2.5, yRadius: 2.5)
            outline.lineWidth = 1.4
            outline.stroke()
            NSBezierPath(roundedRect: NSRect(x: 3, y: 3.5, width: 6, height: 7), xRadius: 1, yRadius: 1).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Snapgrid"
        return image
    }()
}
