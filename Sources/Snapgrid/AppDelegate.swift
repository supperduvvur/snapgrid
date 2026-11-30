import AppKit
import SnapgridCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static let projectURL = URL(string: "https://github.com/supperduvvur/snapgrid")!

    private let windowManager = WindowManager()
    private lazy var dragSnapper = DragSnapper(windowManager: windowManager)
    private var statusItem: NSStatusItem!
    private var permissionItems: [NSMenuItem] = []
    private var snapOnDragItem: NSMenuItem!
    private var launchAtLoginItem: NSMenuItem!
    private var gapItems: [NSMenuItem] = []
    private var actionItems: [WindowAction: NSMenuItem] = [:]
    private let settingsWindow = SettingsWindowController()
    private var defaultsObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Don't let one hung app freeze Snapgrid for long.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = Icons.menuBar
        statusItem.button?.toolTip = "Snapgrid"
        statusItem.menu = buildMenu()

        ShortcutStore.shared.handler = { [weak self] action in self?.windowManager.perform(action) }
        ShortcutStore.shared.registerHotKeys()

        dragSnapper.isEnabled = Settings.snapOnDrag
        // The Settings window writes preferences straight to UserDefaults.
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.dragSnapper.isEnabled = Settings.snapOnDrag }

        if !Permissions.isTrusted { Permissions.prompt() }
    }

    // MARK: Menu

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false

        let needsPermission = NSMenuItem(title: "⚠︎ Snapgrid needs Accessibility access", action: nil, keyEquivalent: "")
        needsPermission.isEnabled = false
        let grant = NSMenuItem(title: "Open Accessibility Settings…", action: #selector(openAccessibilitySettings), keyEquivalent: "")
        permissionItems = [needsPermission, grant, .separator()]
        permissionItems.forEach(menu.addItem)

        for (index, group) in WindowAction.menuGroups.enumerated() {
            if index > 0 { menu.addItem(.separator()) }
            for action in group {
                let item = NSMenuItem(title: action.title, action: #selector(runAction(_:)), keyEquivalent: "")
                item.representedObject = action.rawValue
                actionItems[action] = item
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())

        snapOnDragItem = NSMenuItem(title: "Snap Windows by Dragging to Edges", action: #selector(toggleSnapOnDrag), keyEquivalent: "")
        menu.addItem(snapOnDragItem)

        let gapMenu = NSMenu()
        gapItems = Settings.gapChoices.map { gap in
            let item = NSMenuItem(title: gap == 0 ? "None" : "\(Int(gap)) pt", action: #selector(setGap(_:)), keyEquivalent: "")
            item.tag = Int(gap)
            gapMenu.addItem(item)
            return item
        }
        let gapItem = NSMenuItem(title: "Gap Between Windows", action: nil, keyEquivalent: "")
        gapItem.submenu = gapMenu
        menu.addItem(gapItem)

        launchAtLoginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        menu.addItem(launchAtLoginItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "About Snapgrid", action: #selector(showAbout), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Snapgrid on GitHub…", action: #selector(openProjectPage), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Quit Snapgrid", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        for item in menu.items where item.action != nil && item.target == nil && item.action != #selector(NSApplication.terminate(_:)) {
            item.target = self
        }
        gapItems.forEach { $0.target = self }
        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let trusted = Permissions.isTrusted
        permissionItems.forEach { $0.isHidden = trusted }
        snapOnDragItem.state = Settings.snapOnDrag ? .on : .off
        launchAtLoginItem.state = LaunchAtLogin.isEnabled ? .on : .off
        gapItems.forEach { $0.state = CGFloat($0.tag) == Settings.gap ? .on : .off }
        // Show each action's current shortcut next to it.
        for (action, item) in actionItems {
            let combo = ShortcutStore.shared.combo(for: action)
            item.keyEquivalent = combo?.menuKeyEquivalent ?? ""
            item.keyEquivalentModifierMask = combo?.eventModifiers ?? []
        }
    }

    // MARK: Actions

    @objc private func runAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let action = WindowAction(rawValue: raw) else { return }
        windowManager.perform(action)
    }

    @objc private func toggleSnapOnDrag() {
        Settings.snapOnDrag.toggle()
        dragSnapper.isEnabled = Settings.snapOnDrag
    }

    @objc private func setGap(_ sender: NSMenuItem) {
        Settings.gap = CGFloat(sender.tag)
    }

    @objc private func toggleLaunchAtLogin() {
        LaunchAtLogin.toggle()
    }

    @objc private func openAccessibilitySettings() {
        Permissions.prompt()
        Permissions.openSettings()
    }

    @objc private func showSettings() {
        settingsWindow.show()
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let credits = NSAttributedString(
            string: "Keyboard shortcuts and drag-to-snap window tiling.\n\(Self.projectURL.absoluteString)",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]
        )
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    @objc private func openProjectPage() {
        NSWorkspace.shared.open(Self.projectURL)
    }
}
