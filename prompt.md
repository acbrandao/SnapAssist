# AI DEVELOPMENT PROMPT: Native macOS Snap Assist – Window Management Utility

## Project Overview

Build a polished, lightweight, native macOS application inspired by Windows 11 Snap Assist. The application should bring Windows-style window snapping, positioning, resizing, and multi-window management to macOS.

The application should run quietly in the background and be accessible through a dedicated macOS Menu Bar Extra, with a clear visual indicator showing whether window snapping is enabled or disabled.

The goal is to deliver a seamless, responsive, native macOS experience that feels like an integrated operating system feature rather than a third-party utility.

**Application name:** SnapAssist  
**Platform:** macOS (Apple Silicon and Intel where practical)  
**Development language:** Swift  
**UI framework:** SwiftUI  
**Window management:** macOS Accessibility APIs and Core Graphics  
**Application style:** Minimalist, modern, lightweight, native macOS design.

---

## 1. Core Window Snapping Engine

Implement a reliable window management engine capable of detecting, positioning, and resizing application windows.

Support the following snapping operations:

### Keyboard shortcuts

Implement globally accessible keyboard shortcuts:

| Shortcut | Action |
|---|---|
| Option + Command + Up | Maximize window |
| Option + Command + Down | Restore previous size |
| Option + Command + Left | Snap left half |
| Option + Command + Right | Snap right half |
| Option + Command + 1 | Snap top-left quadrant |
| Option + Command + 2 | Snap top-right quadrant |
| Option + Command + 3 | Snap bottom-left quadrant |
| Option + Command + 4 | Snap bottom-right quadrant |
| Option + Command + 5 | Center window |
| Option + Command + 6 | Snap to left third |
| Option + Command + 7 | Snap to center third |
| Option + Command + 8 | Snap to right third |

All keyboard shortcuts must be globally accessible, configurable, and conflict-aware.

Allow users to customize every keyboard shortcut.

### Window positioning

Support:
- Full-screen usable desktop area.
- Left and right 50% snapping.
- Top and bottom 50% snapping.
- Four-corner quadrant snapping.
- Three-column layouts.
- Centered windows.
- One-third and two-thirds layouts.
- Custom window sizes and positions.
- Multi-monitor support.
- Multiple macOS Spaces where technically supported.

Use the active display's visible working area, respecting the Dock, menu bar, and display scaling.

Preserve the original window size and position so users can easily restore a window.

---

## 2. Interactive Snap Layout Selector

Create an interface inspired by Windows 11 Snap Layouts.

When the user activates a configurable keyboard shortcut or clicks the menu bar icon, display a compact layout selector.

Provide attractive visual previews of the available layouts.

Include these layouts:

1. Two equal vertical columns.
2. Two equal horizontal rows.
3. Left 60% / right 40%.
4. Left 40% / right 60%.
5. Three equal vertical columns.
6. Four equal quadrants.
7. One large window with two smaller stacked windows.
8. One large window with three smaller windows.
9. Custom user-defined layouts.

The layout selector should:
- Display the available layouts as miniature diagrams.
- Highlight the selected layout.
- Use subtle animations.
- Have a clean, translucent macOS-inspired appearance.
- Support keyboard navigation.
- Support mouse selection.
- Appear near the current window or in a configurable screen position.

When a layout is selected, snap the active window into the selected region.

Allow users to populate remaining regions by selecting other currently open application windows.

---

## 3. Mouse-Based Window Snapping

Implement optional drag-to-snap functionality.

When a user drags a window toward:
- The left edge: preview left-half snapping.
- The right edge: preview right-half snapping.
- The top edge: preview maximized snapping.
- The four corners: preview quadrant snapping.

Display a translucent preview showing exactly where the window will be positioned.

When the user releases the mouse, apply the selected layout.

Requirements:
- Configurable edge activation zones.
- Adjustable activation sensitivity.
- Configurable animation speed.
- Optional snapping sounds.
- Ability to disable drag-based snapping independently of keyboard shortcuts.

Use an appropriate supported macOS approach for detecting window movement and implementing edge snapping. Do not assume that unrestricted interception of system window dragging is possible.

---

## 4. macOS Menu Bar Extra

This is a critical component of the application.

Create a persistent macOS Menu Bar Extra using SwiftUI's MenuBarExtra API.

The menu bar icon must provide an immediate visual indication of whether SnapAssist is active.

### Menu bar icon states

Implement three visual states:

**Active**
- Distinctive snapping/grid icon.
- Subtle green indicator or green accent.
- Indicates window snapping is enabled.

**Disabled**
- Same recognizable icon with a muted appearance.
- Indicates window snapping is disabled.

**Permission Required**
- Warning indicator.
- Clicking the icon explains which macOS permission is missing.

### Menu bar dropdown

When clicked, display a polished menu containing:

- SnapAssist status: ON/OFF.
- Enable/Disable toggle.
- Open Snap Layouts.
- Current active layout.
- Keyboard Shortcuts.
- Settings.
- Launch at Login toggle.
- Quit SnapAssist.

The active/inactive state must update immediately when changed.

The menu bar application should remain available even when the main settings window is closed.

---

## 5. Multi-Window Snap Groups

Implement functionality similar to Windows Snap Groups.

Allow users to arrange multiple applications into a coordinated layout.

Example:

- Safari: left 50%.
- Xcode: top-right 50%.
- Terminal: bottom-right 50%.

Remember the group configuration.

Allow users to:
- Save a layout as a named group.
- Restore an entire group.
- Reposition all windows in a group.
- Remove individual applications from a group.
- Automatically restore groups after reopening applications, where supported.

Persist layouts and group configurations locally using JSON or SwiftData.

---

## 6. Settings Interface

Create a modern, attractive native macOS settings window.

Use a sidebar with the following sections:

### General
- Enable SnapAssist.
- Launch at login.
- Show menu bar icon.
- Enable startup notifications.
- Default snapping behavior.

### Keyboard Shortcuts
- Configure every shortcut.
- Display current assignments.
- Detect conflicting shortcuts.
- Restore default shortcuts.

### Snap Layouts
- Enable or disable individual layouts.
- Customize layout proportions.
- Configure window spacing.
- Configure screen margins.
- Create custom layouts.

### Mouse Behavior
- Enable edge snapping.
- Configure edge sensitivity.
- Configure preview appearance.
- Configure snapping animation.

### Displays
- Configure behavior for multiple monitors.
- Select default display behavior.
- Respect Dock and menu bar.
- Configure display-specific layouts.

### Appearance
- Follow macOS appearance.
- Light mode.
- Dark mode.
- Accent color.
- Animation preferences.
- Menu bar icon style.

### Permissions
- Accessibility permission status.
- Screen Recording permission status, if needed.
- Instructions for granting permissions.
- Button to open the relevant macOS System Settings panel.

---

## 7. Technical Architecture

Build the application using modular Swift components.

Suggested architecture:

- `SnapAssistApp.swift` – Application entry point.
- `MenuBarController.swift` – Menu bar interface and state.
- `WindowManager.swift` – Window discovery and positioning.
- `WindowDetector.swift` – Active window detection.
- `SnapEngine.swift` – Snap calculations and execution.
- `KeyboardShortcutManager.swift` – Global shortcut registration.
- `SnapLayoutManager.swift` – Built-in and custom layouts.
- `SnapGroupManager.swift` – Multi-window groups.
- `DisplayManager.swift` – Multi-monitor management.
- `AccessibilityManager.swift` – macOS accessibility integration.
- `SettingsView.swift` – Settings interface.
- `LayoutSelectorView.swift` – Interactive layout selector.
- `PersistenceManager.swift` – Local configuration storage.

### macOS API requirements

Use appropriate native APIs, including:

- SwiftUI MenuBarExtra.
- Accessibility API (AXUIElement).
- Core Graphics display information.
- AppKit window and display utilities.
- Carbon RegisterEventHotKey or another suitable global shortcut implementation.
- ServiceManagement for launch at login.
- UserDefaults or SwiftData for persistence.

Important technical considerations:

1. macOS does not provide the same unrestricted window-management APIs available on Windows. Use Accessibility APIs to inspect and manipulate supported application windows.
2. Request Accessibility permission only when needed and explain why.
3. Handle applications that prohibit or restrict external window positioning.
4. Detect unsupported applications and provide graceful fallbacks.
5. Avoid requiring Screen Recording permission unless an actual feature requires it.
6. Do not attempt to bypass macOS security restrictions.
7. Ensure window positioning respects display coordinates, scaling, and negative coordinates for multiple monitors.

---

## 8. Performance and Reliability

The application must be extremely lightweight.

Requirements:
- Minimal CPU and memory consumption.
- No unnecessary background polling.
- Event-driven window detection wherever practical.
- Efficient keyboard shortcut processing.
- No unnecessary network connections.
- All configuration stored locally.
- No user accounts or cloud dependencies.
- Fast startup.
- No persistent Dock icon when running in menu-bar-only mode.

The application should continue working when its settings window is closed.

Handle sleep, wake, monitor disconnects, display rearrangements, and application restarts gracefully.

---

## 9. Installation and Distribution

Create a complete, reproducible Xcode project.

Provide:

- Full Swift source code.
- Xcode project configuration.
- Build instructions.
- A working development build.
- A release build configuration.
- Application icon.
- Menu bar icons.
- README documentation.
- Permissions and troubleshooting documentation.
- A simple installation script where appropriate.

Support:
- macOS 14 Sonoma and later, unless a required API necessitates a newer minimum version.
- Apple Silicon (M1, M2, M3, M4 and newer).
- Intel Macs where practical.

Prepare the application for code signing and notarization.

---

## 10. Development and Testing Requirements

Do not deliver a mockup or a nonfunctional prototype.

Implement the actual window positioning engine and verify that it works with real macOS applications.

Test with:
- Safari.
- Google Chrome.
- Finder.
- Terminal.
- Xcode.
- System Settings.
- Microsoft Office applications where available.

Test:
- Every keyboard shortcut.
- Every built-in layout.
- Menu bar state changes.
- Accessibility permission handling.
- Multi-monitor positioning.
- Window restoration.
- Application restart.
- Sleep and wake behavior.

Clearly document any limitations imposed by macOS or individual applications.

---

## Final Objective

Deliver a polished, production-quality macOS utility that makes Windows 11-style Snap Assist available on macOS.

The application should feel native, work reliably in the background, offer powerful keyboard-driven window management, provide attractive visual layout previews, and always display its active/inactive state through a dedicated menu bar icon.

**Priority order:**
1. Reliable window snapping engine.
2. Global keyboard shortcuts.
3. Menu bar extra with clear ON/OFF status.
4. Interactive Snap Layout selector.
5. Multi-monitor support.
6. Drag-to-snap functionality.
7. Saved multi-window groups.
8. Customization and visual polish.

Prioritize working functionality over visual demonstrations. Build incrementally, test each subsystem, and deliver complete, compilable source code.