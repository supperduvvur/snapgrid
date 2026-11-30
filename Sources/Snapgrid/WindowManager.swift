import AppKit
import SnapgridCore

/// Applies window actions and remembers where windows were so they can be restored.
final class WindowManager {
    /// Where each window was before Snapgrid first moved it.
    private var restoreFrames: [AXWindow: CGRect] = [:]
    /// The frame Snapgrid last gave each window, to tell whether the user moved it since.
    private var lastApplied: [AXWindow: CGRect] = [:]

    /// Runs `action` on the focused window of the frontmost app.
    func perform(_ action: WindowAction) {
        guard Permissions.isTrusted else {
            Permissions.prompt()
            return
        }
        guard let window = AXWindow.focused() else {
            NSSound.beep()
            return
        }
        perform(action, on: window)
    }

    /// Runs `action` on `window`. `screen` overrides the display the window is
    /// on (drag-to-snap uses the display under the cursor); `previousFrame`
    /// overrides what Restore goes back to.
    func perform(_ action: WindowAction, on window: AXWindow, screen: NSScreen? = nil, previousFrame: CGRect? = nil, allowCycling: Bool = true) {
        guard let frame = window.frame, let currentScreen = screen ?? NSScreen.best(for: frame) else {
            NSSound.beep()
            return
        }

        let target: CGRect?
        switch action {
        case .restore:
            guard let saved = restoreFrames[window] else {
                NSSound.beep()
                return
            }
            window.setFrame(saved)
            restoreFrames[window] = nil
            lastApplied[window] = nil
            return

        case .nextDisplay, .previousDisplay:
            let displays = NSScreen.ordered
            guard displays.count > 1, let index = displays.firstIndex(of: currentScreen) else {
                NSSound.beep()
                return
            }
            let step = action == .nextDisplay ? 1 : -1
            let destination = displays[(index + step + displays.count) % displays.count]
            target = Layout.move(frame, from: currentScreen.axVisibleFrame, to: destination.axVisibleFrame)

        default:
            target = Layout.targetRect(
                for: action,
                window: frame,
                screen: currentScreen.axVisibleFrame,
                gap: Settings.gap,
                allowCycling: allowCycling
            )
        }

        guard let target else { return }
        rememberRestoreFrame(for: window, current: previousFrame ?? frame)
        window.setFrame(target)
        lastApplied[window] = window.frame ?? target
    }

    /// Records the pre-snap frame, unless the window is still where Snapgrid put
    /// it (so repeated snaps keep the original frame for Restore).
    private func rememberRestoreFrame(for window: AXWindow, current: CGRect) {
        if let last = lastApplied[window], Layout.approximatelyEqual(last, current) { return }
        if restoreFrames.count > 500 {
            restoreFrames.removeAll()
            lastApplied.removeAll()
        }
        restoreFrames[window] = current
    }
}
