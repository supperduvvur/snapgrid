import AppKit
import SnapgridCore

/// Snaps a window when it is dragged to a screen edge or corner, showing a
/// preview of where it will land.
///
/// Zones: left/right edge = halves, corners = quarters, top edge = maximize,
/// bottom edge = thirds (left, middle, right part of the edge).
final class DragSnapper {
    private let windowManager: WindowManager
    private let preview = SnapPreview()
    private var monitors: [Any] = []

    private var window: AXWindow?
    private var startFrame: CGRect?
    private var isMoving = false
    private var dragEventsChecked = 0
    private var zone: (action: WindowAction, screen: NSScreen)?

    /// Distance from a screen edge that counts as "at the edge".
    private let edgeMargin: CGFloat = 5
    /// Size of the corner regions along each edge.
    private let cornerSize: CGFloat = 40

    init(windowManager: WindowManager) {
        self.windowManager = windowManager
    }

    var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            isEnabled ? start() : stop()
        }
    }

    private func start() {
        let handlers: [(NSEvent.EventTypeMask, () -> Void)] = [
            (.leftMouseDown, { [weak self] in self?.mouseDown() }),
            (.leftMouseDragged, { [weak self] in self?.mouseDragged() }),
            (.leftMouseUp, { [weak self] in self?.mouseUp() }),
        ]
        monitors = handlers.compactMap { mask, handler in
            NSEvent.addGlobalMonitorForEvents(matching: mask) { _ in handler() }
        }
    }

    private func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        reset()
    }

    private func mouseDown() {
        reset()
        guard Permissions.isTrusted else { return }
        let point = NSScreen.flip(CGRect(origin: NSEvent.mouseLocation, size: .zero)).origin
        window = AXWindow.at(point)
        startFrame = window?.frame
    }

    private func mouseDragged() {
        guard let window, let startFrame else { return }

        if !isMoving {
            // Wait until the window's origin moves while its size stays the same:
            // that is a window drag rather than a resize or a text selection.
            dragEventsChecked += 1
            guard dragEventsChecked <= 60, let frame = window.frame else { return reset() }
            if frame.size != startFrame.size { return reset() }
            guard frame.origin != startFrame.origin else { return }
            isMoving = true
        }

        let newZone = currentZone()
        if newZone?.action != zone?.action || newZone?.screen != zone?.screen {
            zone = newZone
            if let newZone, let frame = window.frame,
               let rect = Layout.targetRect(
                   for: newZone.action,
                   window: frame,
                   screen: newZone.screen.axVisibleFrame,
                   gap: Settings.gap,
                   allowCycling: false
               ) {
                preview.show(axRect: rect)
            } else {
                preview.hide()
            }
        }
    }

    private func mouseUp() {
        if isMoving, let window, let zone {
            let previous = startFrame
            // Let the system finish its own drag before resizing the window.
            DispatchQueue.main.async { [windowManager] in
                windowManager.perform(zone.action, on: window, screen: zone.screen, previousFrame: previous, allowCycling: false)
            }
        }
        reset()
    }

    private func reset() {
        window = nil
        startFrame = nil
        isMoving = false
        dragEventsChecked = 0
        zone = nil
        preview.hide()
    }

    private func currentZone() -> (action: WindowAction, screen: NSScreen)? {
        let mouse = NSEvent.mouseLocation // Cocoa coordinates: y grows upward.
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) else { return nil }
        let f = screen.frame
        let atLeft = mouse.x <= f.minX + edgeMargin
        let atRight = mouse.x >= f.maxX - edgeMargin - 1
        let atTop = mouse.y >= f.maxY - edgeMargin - 1
        let atBottom = mouse.y <= f.minY + edgeMargin
        let nearLeft = mouse.x <= f.minX + cornerSize
        let nearRight = mouse.x >= f.maxX - cornerSize
        let nearTop = mouse.y >= f.maxY - cornerSize
        let nearBottom = mouse.y <= f.minY + cornerSize

        let action: WindowAction?
        if (atLeft && nearTop) || (atTop && nearLeft) {
            action = .topLeft
        } else if (atRight && nearTop) || (atTop && nearRight) {
            action = .topRight
        } else if (atLeft && nearBottom) || (atBottom && nearLeft) {
            action = .bottomLeft
        } else if (atRight && nearBottom) || (atBottom && nearRight) {
            action = .bottomRight
        } else if atLeft {
            action = .leftHalf
        } else if atRight {
            action = .rightHalf
        } else if atTop {
            action = .maximize
        } else if atBottom {
            let position = (mouse.x - f.minX) / f.width
            action = position < 1.0 / 3 ? .firstThird : position < 2.0 / 3 ? .centerThird : .lastThird
        } else {
            action = nil
        }
        return action.map { ($0, screen) }
    }
}

/// The translucent rectangle that previews where a dragged window will snap.
final class SnapPreview {
    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenAuxiliary]

        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 12
        effect.layer?.masksToBounds = true

        let tint = NSView()
        tint.wantsLayer = true
        tint.layer?.cornerRadius = 12
        tint.layer?.borderWidth = 2
        tint.autoresizingMask = [.width, .height]
        effect.addSubview(tint)
        self.tint = tint

        panel.contentView = effect
        return panel
    }()

    private var tint: NSView?

    func show(axRect: CGRect) {
        let frame = NSScreen.flip(axRect).insetBy(dx: 4, dy: 4)
        let accent = NSColor.controlAccentColor
        tint?.layer?.backgroundColor = accent.withAlphaComponent(0.18).cgColor
        tint?.layer?.borderColor = accent.withAlphaComponent(0.8).cgColor

        if panel.isVisible {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                panel.animator().setFrame(frame, display: true)
            }
        } else {
            panel.setFrame(frame, display: true)
            tint?.frame = panel.contentView?.bounds ?? .zero
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                panel.animator().alphaValue = 1
            }
        }
    }

    func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
    }
}
