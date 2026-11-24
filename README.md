# SnapAssist

Windows 11-style window snapping for macOS. It's a small native menu bar app (Swift, SwiftUI, AppKit, and the Accessibility API) with:

- **Global keyboard shortcuts** for halves, quadrants, thirds, two-thirds, maximize, center, restore, and moving between displays. You can change every shortcut, and the app warns you about conflicts.
- **Snap Layouts selector** (⌥⌘Z or the menu bar). It shows each layout as a miniature with clickable zones and works with the mouse or the keyboard.
- **Snap Assist**: after you snap a window into a layout, it lists your other open windows so you can fill the remaining areas.
- **Drag-to-snap**: drag a window to an edge or corner and a translucent preview shows where it will land.
- **Snap Groups**: save a multi-app arrangement, restore it with one click, and optionally restore it again when an app relaunches.
- **Menu bar extra** with a clear status icon. A green dot means on, a muted icon means off, and an amber warning means permission is missing.
- **Multi-monitor aware**. It handles negative coordinates, the Dock and menu bar, and Retina scaling, and you can set spacing per display.
- **Light on resources**. It is event-driven with no polling (except a 2 s check while Accessibility permission is missing). It makes no network connections and keeps all data on this Mac.

Requires **macOS 14 Sonoma or later**. It runs natively on Apple Silicon and Intel (universal build).

---

## Quick start

```bash
scripts/install.sh            # builds, copies to /Applications, launches
# or
scripts/build-app.sh && open build/SnapAssist.app
```

On first launch SnapAssist opens its **Permissions** page. Click **Request Access…** and switch SnapAssist on under *System Settings › Privacy & Security › Accessibility*. SnapAssist notices the grant within about 2 seconds, so you don't need to restart it.

## Default shortcuts

| Shortcut | Action |
|---|---|
| ⌥⌘↑ | Maximize |
| ⌥⌘↓ | Restore previous size |
| ⌥⌘← / ⌥⌘→ | Left / right half (press again to move to the adjacent display) |
| ⌥⌘1 / 2 / 3 / 4 | Top-left / top-right / bottom-left / bottom-right quadrant |
| ⌥⌘5 | Center window |
| ⌥⌘6 / 7 / 8 | Left / center / right third |
| ⌃⌥⌘↑ / ⌃⌥⌘↓ | Top / bottom half |
| ⌃⌥⌘← / ⌃⌥⌘→ | Move window to previous / next display |
| ⌃⌥⌘T | **Tile Windows**: arrange every visible window on the display (2 → 50/50, 3 → columns or main + two, 4 → quadrants, 5+ → grid) |
| ⌥⌘Z | Open Snap Layouts |
| *(unassigned)* | Left/right two-thirds, enable/disable SnapAssist |

> ⌥⌘← / ⌥⌘→ are also "previous/next tab" in Safari, Chrome and Xcode. The spec asks for these defaults, so SnapAssist uses them and flags the overlap in *Settings › Keyboard Shortcuts*. Rebind them there if you rely on those tab shortcuts.

**In the Snap Layouts selector:** use ←→↑↓ to choose a layout, ⇥ to cycle its zones, 1–9 to pick a zone directly, ↩ to snap, and Esc to close. You can also click any zone.

## Building

You only need the Xcode **Command Line Tools** (Swift 5.9+). A full Xcode install is optional.

| Command | Result |
|---|---|
| `swift build` | Debug build of everything |
| `swift run CoreChecks` | Runs 136 assertions on the geometry, layout, shortcut and drag-zone logic |
| `scripts/build-app.sh` | `build/SnapAssist.app` (release, native architecture, ad-hoc signed) |
| `UNIVERSAL=1 scripts/build-app.sh` | Universal arm64 + x86_64 app |
| `CONFIG=debug scripts/build-app.sh` | Debug app bundle |
| `.build/debug/SnapAssist --self-test` | Tests the real engine against open windows (see below) |
| `.build/debug/SnapAssist --self-test --tile` | Tiles the visible windows, verifies each frame, then restores them |
| `.build/debug/SnapAssist --settings` | Runs the app and opens Settings right away (development) |

### Xcode

There are two ways to work in Xcode:

- **Open `Package.swift`** in Xcode to edit and debug. When it runs this way it isn't a bundled app: it hides its Dock icon itself, but launch-at-login and notifications are unavailable.
- **Generate a full app project** with [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen && xcodegen generate && open SnapAssist.xcodeproj`. `project.yml` sets up the app target, Info.plist, entitlements, Hardened Runtime, and a universal Release archive.

### Signing and notarization

```bash
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" scripts/build-app.sh
# store notary credentials once:
xcrun notarytool store-credentials snapassist-notary --apple-id you@example.com --team-id TEAMID
# then sign + notarize + staple:
SIGN_IDENTITY="Developer ID Application: …" NOTARIZE_PROFILE=snapassist-notary scripts/build-app.sh
```

The app is deliberately **not sandboxed**, because the App Sandbox blocks controlling other apps' windows. That means it ships with Developer ID outside the Mac App Store. Hardened Runtime is enabled and needs no exceptions.

## Self-test against real apps

```bash
swift build
.build/debug/SnapAssist --self-test                       # Safari, Chrome, Finder, Terminal, Xcode, System Settings, TextEdit, Office (whichever are running)
.build/debug/SnapAssist --self-test --apps com.apple.finder,com.apple.Terminal --quick
```

The self-test runs every shortcut action, the restore action, every region of every enabled layout, and (with two or more displays) moving to the next display. It runs them on the first window of each listed app, reads back the actual frame through Accessibility, and reports PASS, ADJUSTED (the app enforced its own size limit and SnapAssist kept the window on-screen), or FAIL. Each window then goes back to where it was. The launching terminal needs Accessibility permission. Results from the development machine are in [docs/TESTING.md](docs/TESTING.md).

## Project layout

```
Package.swift
Sources/
  SnapAssistCore/            Pure logic, no UI. Covered by CoreChecks.
    Geometry.swift           unit rects, gaps/margins, Cocoa↔AX coordinate flip, clamping
    SnapAction.swift         every bindable action and its target region
    SnapLayout.swift         built-in and custom multi-region layouts
    KeyCombo.swift           shortcuts, defaults, conflict detection
    DragZone.swift           edge/corner hit-testing for drag-to-snap
    SnapGroup.swift          saved group and display-override models
  SnapAssist/
    App/SnapAssistApp.swift  entry point (MenuBarExtra scene, --self-test)
    App/AppModel.swift       coordinator: settings → hotkeys/drag, wake, displays, login item
    App/AppSettings.swift    UserDefaults-backed preferences
    App/PersistenceManager.swift  JSON in ~/Library/Application Support/SnapAssist
    App/SelfTest.swift       real-window verification harness
    Engine/AccessibilityManager.swift   permission state (event-driven)
    Engine/WindowElement.swift          AXUIElement wrapper
    Engine/WindowDetector.swift         focused window, visible windows (front-to-back), hit-testing
    Engine/WindowManager.swift          apply frames, size-constraint handling, animation, restore memory
    Engine/SnapEngine.swift             actions → frames (multi-display logic)
    Engine/DisplayManager.swift         displays in AX coordinates, neighbours, shared edges
    Engine/KeyboardShortcutManager.swift  Carbon RegisterEventHotKey
    Engine/SnapLayoutManager.swift      layouts.json
    Engine/SnapGroupManager.swift       groups.json, restore, auto-restore on app launch
    Engine/DragSnapManager.swift        drag detection and preview overlay
    UI/MenuBarController.swift          status icon renderer and menu
    UI/LayoutSelectorView.swift / LayoutSelectorController.swift
    UI/SnapAssistFillController.swift   fill remaining regions
    UI/LayoutThumbnail.swift, UI/Panels.swift (non-activating panels, toast HUD)
    Settings/                           settings window (sidebar), shortcut recorder
  CoreChecks/main.swift
Resources/  Info.plist (LSUIElement), entitlements, AppIcon.icns
scripts/    build-app.sh, install.sh, make-icon.swift
project.yml XcodeGen spec
docs/       PERMISSIONS.md, TROUBLESHOOTING.md, TESTING.md
```

## Limitations imposed by macOS

See [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md#known-limitations) for details. In short:

- Window control goes through the Accessibility API. Apps can enforce minimum or fixed sizes (System Settings, Safari, Chrome), and some apps size in steps (Terminal). SnapAssist respects those limits and keeps the window inside its region or on-screen.
- **Full-screen windows** (green-button full screen) live in their own Space and can't be snapped. Exit full screen first.
- **Spaces**: SnapAssist acts on windows in the current Space. Moving windows *between* Spaces has no public API.
- **Drag-to-snap** watches mouse events passively. It can't block or change the system's own drag, so on macOS 15+ turn off the built-in "Drag windows to screen edges to tile" to avoid seeing two previews.
- Snap Assist identifies windows by app icon and title rather than live thumbnails, because thumbnails would need Screen Recording permission.
