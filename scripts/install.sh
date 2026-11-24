#!/usr/bin/env bash
# Builds SnapAssist and installs it into /Applications (or ~/Applications with --user).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="/Applications"
[[ "${1:-}" == "--user" ]] && DEST="$HOME/Applications"

"$ROOT/scripts/build-app.sh"

if pgrep -x SnapAssist >/dev/null; then
    echo "==> Quitting running SnapAssist"
    osascript -e 'tell application id "com.snapassist.SnapAssist" to quit' 2>/dev/null || pkill -x SnapAssist || true
    sleep 1
fi

mkdir -p "$DEST"
echo "==> Installing to $DEST/SnapAssist.app"
rm -rf "$DEST/SnapAssist.app"
ditto "$ROOT/build/SnapAssist.app" "$DEST/SnapAssist.app"

echo "==> Launching"
open "$DEST/SnapAssist.app"

cat <<'MSG'

SnapAssist is running in the menu bar.
First launch: grant Accessibility access when asked
(System Settings › Privacy & Security › Accessibility).

Note: an ad-hoc signed build gets a new code signature on every rebuild, so macOS may ask
for Accessibility access again after reinstalling. Sign with a stable identity
(SIGN_IDENTITY=...) to avoid that — see docs/PERMISSIONS.md.
MSG
