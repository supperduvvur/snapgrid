import AppKit
import SnapgridCore
import SwiftUI

/// Owns the single Settings window.
final class SettingsWindowController {
    private var window: NSWindow?

    func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            window.title = "Snapgrid Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.setFrameAutosaveName("SettingsWindow")
            if !window.setFrameUsingName("SettingsWindow") { window.center() }
            self.window = window
        }
        // Menu bar apps must activate themselves to bring a window to the front.
        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    var body: some View {
        TabView {
            ShortcutsSettings()
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }
            GeneralSettings()
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 500, height: 600)
    }
}

// MARK: - Shortcuts tab

private struct ShortcutsSettings: View {
    @ObservedObject private var store = ShortcutStore.shared

    private static let groupTitles = ["Halves", "Quarters", "Thirds", "Size & Position", "Displays"]

    var body: some View {
        VStack(spacing: 0) {
            Form {
                ForEach(Array(WindowAction.menuGroups.enumerated()), id: \.offset) { index, group in
                    Section(Self.groupTitles[index]) {
                        ForEach(group, id: \.self) { action in
                            ShortcutRow(action: action, combo: store.combo(for: action), unavailable: store.unavailable.contains(action))
                        }
                    }
                }
            }
            .formStyle(.grouped)

            Divider()
            HStack {
                Text("Click a field, then type keys. Esc cancels, ⌫ removes.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Restore Defaults") { store.resetToDefaults() }
                    .disabled(store.map.isDefault)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }
}

private struct ShortcutRow: View {
    let action: WindowAction
    let combo: KeyCombo?
    let unavailable: Bool

    var body: some View {
        // An HStack rather than LabeledContent: the recorder has no text
        // baseline, so baseline alignment would push it below the label.
        HStack(spacing: 6) {
            Text(action.title)
            Spacer()
            if unavailable {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help("macOS or another app already uses this shortcut, so Snapgrid can't.")
                    .accessibilityLabel("Shortcut unavailable")
            }
            ShortcutRecorder(action: action, combo: combo)
                .frame(width: 150, height: 24)
            Button {
                ShortcutStore.shared.set(nil, for: action)
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("Remove shortcut")
            .accessibilityLabel("Remove \(action.title) shortcut")
            .opacity(combo == nil ? 0 : 1)
            .disabled(combo == nil)
        }
    }
}

// MARK: - General tab

/// Launch-at-login state for SwiftUI. (A plain object rather than `@State`,
/// which needs a compiler plugin the Command Line Tools don't ship.)
private final class LaunchAtLoginModel: ObservableObject {
    static let shared = LaunchAtLoginModel()
    @Published var isEnabled = LaunchAtLogin.isEnabled

    func toggle() {
        LaunchAtLogin.toggle()
        isEnabled = LaunchAtLogin.isEnabled
    }

    func refresh() { isEnabled = LaunchAtLogin.isEnabled }
}

private struct GeneralSettings: View {
    @AppStorage("snapOnDrag") private var snapOnDrag = true
    @AppStorage("gap") private var gap = 0.0
    @ObservedObject private var launchAtLogin = LaunchAtLoginModel.shared

    var body: some View {
        Form {
            Section {
                Toggle("Snap windows by dragging them to screen edges", isOn: $snapOnDrag)
                Picker("Gap between windows", selection: $gap) {
                    ForEach(Settings.gapChoices, id: \.self) { choice in
                        Text(choice == 0 ? "None" : "\(Int(choice)) pt").tag(Double(choice))
                    }
                }
            }
            Section {
                Toggle("Launch at login", isOn: Binding(
                    get: { launchAtLogin.isEnabled },
                    set: { _ in launchAtLogin.toggle() }
                ))
            }
            Section {
                LabeledContent("Accessibility access") {
                    if Permissions.isTrusted {
                        Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Open Settings…") {
                            Permissions.prompt()
                            Permissions.openSettings()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { launchAtLogin.refresh() }
    }
}
