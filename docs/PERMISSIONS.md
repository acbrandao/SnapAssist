# Permissions

## Accessibility (required)

macOS lets one app move or resize another app's windows only through the Accessibility API (`AXUIElement`). SnapAssist uses it to:

- read the position and size of the focused window, and the titles of other open windows (Snap Assist and Snap Groups),
- set the position and size of windows you snap,
- receive left-mouse drag events through a passive global monitor (drag-to-snap). The monitor observes only. It never blocks, changes, or records events.

SnapAssist does **not** read window contents or keystrokes. The keyboard shortcuts use Carbon `RegisterEventHotKey`, which needs no permission and only delivers the exact combinations you registered.

### Granting access

1. Launch SnapAssist. If access is missing, the **Permissions** page opens and the menu bar icon shows an amber ⚠.
2. Click **Request Access…**. macOS shows its prompt and adds SnapAssist to the list.
3. Open *System Settings › Privacy & Security › Accessibility* and switch **SnapAssist** on. If it isn't listed, click **+** and pick `SnapAssist.app`.
4. Return to SnapAssist. It detects the change within about 2 seconds, without a restart: the icon turns green, and shortcuts and drag-to-snap start working.

### After rebuilding

macOS ties the permission to the app's code signature. An **ad-hoc signed** build (the default for `scripts/build-app.sh`) gets a new signature on every rebuild, so macOS may show SnapAssist as enabled while it no longer actually is. To fix it, select SnapAssist in the Accessibility list, remove it with **−**, then add it again (or click Request Access).

To avoid this during development, sign every build with the same identity:

```bash
# Any stable identity works: Apple Development, Developer ID, or a self-signed
# "Code Signing" certificate created in Keychain Access.
SIGN_IDENTITY="Apple Development: you@example.com (XXXXXXXXXX)" scripts/build-app.sh
```

You can also reset the permission from Terminal:

```bash
tccutil reset Accessibility com.snapassist.SnapAssist
```

### Running from Terminal or Xcode

When you start the bare executable (`.build/debug/SnapAssist`, `swift run`, or Xcode's Run on `Package.swift`), macOS checks the permission of the *launching* app (Terminal, iTerm, Xcode) instead. Grant Accessibility to that app, or use the bundled `.app`.

## Screen Recording (not required)

SnapAssist never captures the screen. Snap Assist shows app icons and window titles, which come from Accessibility, instead of live thumbnails. Window ordering uses the window server list, reading only owner process and bounds. Neither needs Screen Recording.

## Launch at Login

This uses `SMAppService.mainApp` (ServiceManagement). macOS may ask you to approve it under *System Settings › General › Login Items*. SnapAssist shows a note and opens that pane when approval is pending. It only works from the bundled `.app`, ideally installed in `/Applications`.

## Notifications (optional)

If you turn on "Show a notification when SnapAssist starts", macOS asks once for permission to show alerts.

## Network

None. SnapAssist makes no network connections and has no accounts or telemetry. Settings live in `UserDefaults` (`com.snapassist.SnapAssist`). Layouts and groups are JSON files in `~/Library/Application Support/SnapAssist/`.
