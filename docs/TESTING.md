# Test results

These tests ran on the development machine: a MacBook Air (Apple Silicon) with a built-in Retina display (1470×956 pt, @2x) on macOS 14.8, built with Swift 5.10 and the Command Line Tools.

## 1. Core logic: `swift run CoreChecks`

**136 / 136 passed.** The checks cover:

- Cocoa↔AX coordinate flipping, including negative coordinates for displays above or left of the main display
- frames for every action, gaps and margins, thirds that tile with no seam
- centering, clamping, unit-rect round trips, and best-match display selection
- all 8 built-in layouts covering the screen exactly once, plus JSON round trips
- default shortcuts: no duplicates, all valid, correct display strings; duplicate, system-conflict and app-conflict detection
- drag zones: edges, corners, and shared edges between displays being ignored
- Snap Group persistence
- Tile Windows: 1–16 windows in both three-window styles give exactly N regions that cover the screen once; 2 → 50/50 with the frontmost window on the left; capped at 16 windows

## 2. Engine against real windows: `SnapAssist --self-test`

For each app, the self-test runs all 15 positioning actions, the restore action, and every region of all 8 layouts (16 regions), then reads back the actual frame.

| App | Result | Notes |
|---|---|---|
| Finder | All PASS | |
| TextEdit | All PASS | |
| Safari | PASS / ADJUSTED | Minimum width of 574 pt, so thirds come out 574 pt wide and are kept on-screen |
| Google Chrome | PASS / ADJUSTED | Minimum width of 500 pt |
| Terminal | PASS / ADJUSTED | Sizes in character cells. **A first run found a 3 pt overshoot past the screen edge.** This was fixed with a corrective resize, and the window now always stays inside its region. |
| System Settings | ADJUSTED | Fixed width of 715 pt and minimum height of 470 pt. The window is aligned to the region and kept on-screen. |
| Xcode, Microsoft Office | not tested | Not installed on the test machine. The self-test picks them up automatically when they are running. |

After the Terminal fix, there were **0 failures**. Restore returned every window to its exact original frame (within 1 pt).

## 3. End-to-end through the running app

The app was launched, and real key events were sent with System Events. The front TextEdit window started at (200,150)–(900,650):

| Shortcut | Resulting bounds | |
|---|---|---|
| ⌥⌘← | 0,37 – 735,874 | ✓ left half (below the menu bar) |
| ⌥⌘→ | 735,37 – 1470,874 | ✓ right half |
| ⌥⌘1 | 0,37 – 735,456 | ✓ top-left |
| ⌥⌘4 | 735,456 – 1470,875 | ✓ bottom-right |
| ⌥⌘6 / ⌥⌘8 | ⅓ left / ⅓ right | ✓ |
| ⌥⌘5 | centered | ✓ |
| ⌥⌘↑ | 0,37 – 1470,874 | ✓ maximize (Dock respected) |
| ⌥⌘↓ | 200,150 – 900,650 | ✓ exact original restored |
| ⌃⌥⌘↑ | 0,37 – 1470,456 | ✓ top half |
| ⌥⌘Z, then 1 | selector shown; window snapped to the left column; Snap Assist offered the other windows for the right column | ✓ |

The checks also confirmed that:
- A Finder window that is minimized to the Dock is correctly *not* snapped, and that Finder's desktop (reported as an `AXScrollArea`) is never treated as a window.
- The Settings window, the Snap Layouts selector, the Snap Assist fill picker, and the colored menu bar icon render correctly.
- The release build is universal: `lipo -archs` reports `x86_64 arm64`.

## Not covered on this machine

- **Multiple displays**: only one display was connected. The geometry is covered by CoreChecks (negative origins, neighbours, shared edges), and the self-test adds a "Move to Next Display" check automatically when a second display is connected.
- **Sleep and wake**: the code path re-checks permission, re-registers the hotkeys, and re-installs the drag monitor. It was not physically exercised during this session.
- **Drag-to-snap**: a synthetic drag can't reproduce a real title-bar drag reliably. Test it by hand: drag a window's title bar to an edge.
- **Launch at Login**: needs the app installed in `/Applications` and user approval.

## Tile Windows (⌃⌥⌘T): `SnapAssist --self-test --tile`

This test tiled the six windows visible at the time (3 TextEdit, 2 Terminal, 1 Chrome) into a 3×2 grid with the frontmost window first:

- TextEdit ×3: PASS
- Terminal ×2: ADJUSTED (cell sizing makes them 483×413 inside 490×419 regions)
- Chrome: ADJUSTED (its 500 pt minimum width overlaps its neighbour by 10 pt)

All windows were restored afterwards.
