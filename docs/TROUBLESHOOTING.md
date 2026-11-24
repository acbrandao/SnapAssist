# Troubleshooting

### The menu bar icon shows an amber ⚠
Accessibility permission is missing, or it was invalidated by a rebuild. See [PERMISSIONS.md](PERMISSIONS.md). Clicking the icon offers **Why SnapAssist Needs Access…** and **Grant Access…**.

### A shortcut does nothing
- Check that the icon isn't muted. A muted icon means SnapAssist is turned off, and only the Enable/Disable shortcut (if you assigned one) stays active.
- Open *Settings › Keyboard Shortcuts*. A red note means another app had already registered that combination, so macOS didn't let SnapAssist have it. Pick a different shortcut.
- The frontmost app may be listed under *General › Excluded Apps*.
- The window may be in full screen. SnapAssist shows a message asking you to exit full screen first.

### ⌥⌘← / ⌥⌘→ no longer switch browser tabs
SnapAssist owns those combinations by default, as the spec requires. Rebind *Left Half / Right Half* in *Settings › Keyboard Shortcuts* (for example to ⌃⌥← / ⌃⌥→).

### The window doesn't fill the whole region
The app enforces a minimum or fixed size, or sizes in steps. SnapAssist positions the window at the region's edge and keeps it inside the screen. Examples:

| App | Behavior |
|---|---|
| System Settings | Fixed width (about 715 pt). It is centered in or aligned to the region instead of resized. |
| Safari | Minimum width about 574 pt, so thirds on a small display come out wider than ⅓ |
| Chrome | Minimum width about 500 pt |
| Terminal | Sizes in character cells. SnapAssist corrects any overshoot so the window stays inside its region. |

### Drag-to-snap doesn't trigger
- *Mouse Behavior › Snap windows by dragging* must be on, and Accessibility must be granted.
- Drag by the **title bar**. Dragging inside window content isn't a window move.
- Push the pointer all the way to the edge. Raise *Edge activation distance* to make this easier.
- Between two displays, the shared edge is ignored on purpose so the pointer can cross it. Use the outer edges or a shortcut.
- On macOS 15 and later, turn off *Desktop & Dock › Drag windows to screen edges to tile* to avoid two competing previews.

### After a display change, windows go to the wrong place
SnapAssist reads display geometry live every time it snaps, so new arrangements apply right away. Snap Groups remember displays by ID and name. If neither matches anymore, the group falls back to the main display.

### Reset everything
```bash
osascript -e 'quit app "SnapAssist"'
defaults delete com.snapassist.SnapAssist
rm -rf ~/Library/Application\ Support/SnapAssist
tccutil reset Accessibility com.snapassist.SnapAssist
```

### Logs
SnapAssist logs persistence problems with `NSLog`:
```bash
log stream --predicate 'process == "SnapAssist"'
```

---

## Known limitations

These come from macOS itself or from individual apps:

1. **Accessibility API only.** macOS has no public API for system-level window control like Windows has. Apps can refuse or limit moves and resizes, and SnapAssist reports these cases with a short on-screen message instead of failing silently.
2. **Full-screen windows** are separate Spaces and can't be repositioned.
3. **Spaces.** Only windows in the current Space are visible to Accessibility. There is no public API to move windows between Spaces, so groups restore the windows in the current Space.
4. **Drag interception.** SnapAssist observes drags but can't take over the system window drag. The snap happens about 50 ms after you release the mouse.
5. **No live thumbnails** in Snap Assist, because they would need Screen Recording permission.
6. **Minimized and hidden windows** aren't offered in Snap Assist. Groups do un-minimize their members when restoring.
7. **Auto-restore of groups** places an app's first window when the app launches. Apps that reopen many windows of their own (state restoration) may arrange them afterwards.
8. **Electron and Java apps** sometimes answer Accessibility slowly. The messaging timeout is 1 s, so an unresponsive app can't freeze SnapAssist.
