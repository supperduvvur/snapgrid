<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Snapgrid icon">
</p>

<h1 align="center">Snapgrid</h1>

<p align="center">
  A free, open-source window manager for macOS.<br>
  Snap windows to halves, quarters and thirds with keyboard shortcuts or by dragging them to a screen edge.
</p>

---

## Download

1. Download **`Snapgrid-x.y.z.zip`** from the [latest release](https://github.com/supperduvvur/snapgrid/releases/latest).
2. Unzip it and drag **Snapgrid.app** to your **Applications** folder.
3. Open it. Because Snapgrid isn't notarized by Apple, macOS will block it the first time:
   - Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to the Snapgrid message.
   - Or run this in Terminal once:
     ```bash
     xattr -dr com.apple.quarantine /Applications/Snapgrid.app
     ```
4. When asked, give Snapgrid **Accessibility** access (System Settings → Privacy & Security → Accessibility). It needs this to move and resize other apps' windows.

Snapgrid lives in the menu bar (no Dock icon). Requires macOS 13 Ventura or later, on Apple Silicon or Intel.

## Keyboard shortcuts

By default all shortcuts use **⌃ Control + ⌥ Option**. You can change any of them in **Settings** (see below).

| Action | Shortcut |
| --- | --- |
| Left / Right half | ⌃⌥ ← / → |
| Top / Bottom half | ⌃⌥ ↑ / ↓ |
| Top left / Top right quarter | ⌃⌥ U / I |
| Bottom left / Bottom right quarter | ⌃⌥ J / K |
| First / Center / Last third | ⌃⌥ D / F / G |
| First / Last two thirds | ⌃⌥ E / T |
| Maximize | ⌃⌥ ↩ |
| Almost maximize (90%) | ⌃⌥⇧ ↩ |
| Maximize height | ⌃⌥⇧ ↑ |
| Center | ⌃⌥ C |
| Make larger / smaller | ⌃⌥ = / − |
| Restore previous size | ⌃⌥ ⌫ |
| Move to next / previous display | ⌃⌥⌘ → / ← |

**Tip:** press a half shortcut again to cycle its width: ½ → ⅔ → ⅓.
Thirds stack vertically on portrait displays.

## Drag to snap

Drag a window by its title bar to a screen edge; a preview shows where it will land.

| Drag to… | Result |
| --- | --- |
| Left or right edge | Left or right half |
| Any corner | That quarter |
| Top edge | Maximize |
| Bottom edge (left / middle / right part) | First / center / last third |

Turn this off from the menu bar icon if you only want shortcuts.

## Settings

Open **Settings…** from the menu bar icon (or press ⌘, while the menu is open).

**Shortcuts tab:** click any shortcut field and press the keys you want.
- Esc cancels, ⌫ removes the shortcut, and the ⓧ button clears it too.
- A shortcut needs ⌃, ⌥ or ⌘ (F-keys can be used on their own).
- Snapgrid won't let two actions share a shortcut. An orange ⚠︎ means macOS or another app already owns that shortcut.
- **Restore Defaults** puts every shortcut back.

**General tab:** drag-to-snap on/off, gap between windows (4–24 pt), launch at login, and Accessibility status.

Every action is also available as a menu item, which shows its current shortcut.

## Build from source

You need Xcode or the Xcode Command Line Tools (Swift 5.9+).

```bash
git clone https://github.com/supperduvvur/snapgrid.git
```

```bash
cd snapgrid && ./scripts/build-app.sh
```

This creates `build/Snapgrid.app` (universal: Apple Silicon + Intel) and a release zip. Run the tests with `swift test`.

Project layout:

- `Sources/SnapgridCore` — window geometry and the shortcut model (defaults, user changes, validation). No AppKit, unit tested.
- `Sources/Snapgrid` — the menu bar app: global hotkeys (Carbon), the Accessibility API, drag-to-snap, and the SwiftUI Settings window.
- `scripts/` — app bundle build script and the icon generator.

> **Note for developers:** builds are ad-hoc signed, so macOS treats each new build as a different app. After rebuilding, remove Snapgrid from the Accessibility list and add it again.

## Privacy

Snapgrid has no network access, analytics or telemetry. Accessibility access is used only to read and set the position and size of windows.

## Acknowledgements

Inspired by great open-source window managers like Spectacle and Rectangle. Snapgrid is an independent project written from scratch.

## License

[MIT](LICENSE)
