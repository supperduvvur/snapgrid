import AppKit
import SnapgridCore
import SwiftUI

/// A field that shows a shortcut and records a new one when clicked.
///
/// While recording: press a key combination to set it, Esc to cancel,
/// ⌫ or ⌦ (with no modifiers) to remove the shortcut.
final class ShortcutRecorderView: NSView {
    var action: WindowAction = .leftHalf
    var combo: KeyCombo? { didSet { needsDisplay = true; updateAccessibility() } }

    private var isRecording = false { didSet { needsDisplay = true; updateAccessibility() } }
    private var liveModifiers: Modifiers = []
    private var message: String?
    private var messageTimer: Timer?
    private var resignObserver: NSObjectProtocol?

    override var intrinsicContentSize: NSSize { NSSize(width: 150, height: 24) }
    override var acceptsFirstResponder: Bool { true }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6).fill()
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        focusRingType = .exterior
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)
        (isRecording ? NSColor.controlAccentColor.withAlphaComponent(0.12) : NSColor.controlBackgroundColor).setFill()
        path.fill()
        (isRecording ? NSColor.controlAccentColor : NSColor.separatorColor).setStroke()
        path.lineWidth = 1
        path.stroke()

        let text: String
        let color: NSColor
        if let message {
            text = message
            color = .systemRed
        } else if isRecording {
            text = liveModifiers.isEmpty ? "Type shortcut…" : KeyCombo.symbols(for: liveModifiers) + "…"
            color = .secondaryLabelColor
        } else if let combo {
            text = combo.displayString
            color = .labelColor
        } else {
            text = "Click to record"
            color = .tertiaryLabelColor
        }

        let font = combo != nil && !isRecording && message == nil
            ? NSFont.systemFont(ofSize: 13, weight: .medium)
            : NSFont.systemFont(ofSize: 12)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingTail
        let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph])
        let height = attributed.size().height
        attributed.draw(in: NSRect(x: 6, y: (bounds.height - height) / 2, width: bounds.width - 12, height: height))
    }

    // MARK: Recording

    override func mouseDown(with event: NSEvent) {
        if isRecording {
            window?.makeFirstResponder(nil)
        } else {
            window?.makeFirstResponder(self)
        }
    }

    override func becomeFirstResponder() -> Bool {
        isRecording = true
        liveModifiers = []
        clearMessage()
        ShortcutStore.shared.isPaused = true
        // Stop recording if the window loses focus.
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: window, queue: .main
        ) { [weak self] _ in self?.window?.makeFirstResponder(nil) }
        return true
    }

    override func resignFirstResponder() -> Bool {
        isRecording = false
        liveModifiers = []
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        ShortcutStore.shared.isPaused = false
        return true
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil, isRecording { _ = resignFirstResponder() }
        super.viewWillMove(toWindow: newWindow)
    }

    override func flagsChanged(with event: NSEvent) {
        guard isRecording else { return super.flagsChanged(with: event) }
        liveModifiers = KeyCombo(event: event).modifiers
        clearMessage()
        needsDisplay = true
    }

    // ⌘-combinations arrive here before keyDown.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isRecording else { return super.performKeyEquivalent(with: event) }
        record(event)
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            // Space or Return starts recording when focused with the keyboard.
            if [KeyCode.space, KeyCode.returnKey].contains(Int(event.keyCode)) {
                window?.makeFirstResponder(self)
            } else {
                super.keyDown(with: event)
            }
            return
        }
        record(event)
    }

    private func record(_ event: NSEvent) {
        let typed = KeyCombo(event: event)
        if typed.modifiers.isEmpty {
            switch typed.keyCode {
            case KeyCode.escape:
                window?.makeFirstResponder(nil)
                return
            case KeyCode.delete, KeyCode.forwardDelete:
                ShortcutStore.shared.set(nil, for: action)
                window?.makeFirstResponder(nil)
                return
            default:
                break
            }
        }
        if let error = ShortcutStore.shared.set(typed, for: action) {
            NSSound.beep()
            show(message: error)
        } else {
            window?.makeFirstResponder(nil)
        }
    }

    private func show(message: String) {
        self.message = message
        needsDisplay = true
        messageTimer?.invalidate()
        messageTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in self?.clearMessage() }
    }

    private func clearMessage() {
        messageTimer?.invalidate()
        messageTimer = nil
        if message != nil {
            message = nil
            needsDisplay = true
        }
    }

    private func updateAccessibility() {
        setAccessibilityLabel("\(action.title) shortcut")
        setAccessibilityValue(isRecording ? "Recording" : combo?.displayString ?? "None")
    }
}

/// SwiftUI wrapper for `ShortcutRecorderView`.
struct ShortcutRecorder: NSViewRepresentable {
    let action: WindowAction
    let combo: KeyCombo?

    func makeNSView(context: Context) -> ShortcutRecorderView {
        let view = ShortcutRecorderView()
        view.action = action
        view.combo = combo
        return view
    }

    func updateNSView(_ view: ShortcutRecorderView, context: Context) {
        view.action = action
        view.combo = combo
    }
}
