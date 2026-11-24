#!/usr/bin/env bash
# Builds SnapAssist.app from the Swift package.
#
#   scripts/build-app.sh                 # release, native architecture, ad-hoc signed
#   UNIVERSAL=1 scripts/build-app.sh     # Apple Silicon + Intel universal binary
#   CONFIG=debug scripts/build-app.sh    # debug build
#   SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" scripts/build-app.sh
#   NOTARIZE_PROFILE=my-notary-profile SIGN_IDENTITY=... scripts/build-app.sh
#
# Output: build/SnapAssist.app (and build/SnapAssist.zip when notarizing)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${CONFIG:-release}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
APP="$ROOT/build/SnapAssist.app"
cd "$ROOT"

echo "==> Building ($CONFIG)"
if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    swift build -c "$CONFIG" --product SnapAssist --triple arm64-apple-macosx14.0
    swift build -c "$CONFIG" --product SnapAssist --triple x86_64-apple-macosx14.0
    BIN_ARM="$(swift build -c "$CONFIG" --triple arm64-apple-macosx14.0 --show-bin-path)/SnapAssist"
    BIN_X86="$(swift build -c "$CONFIG" --triple x86_64-apple-macosx14.0 --show-bin-path)/SnapAssist"
    BIN="$ROOT/build/SnapAssist-universal"
    mkdir -p "$ROOT/build"
    lipo -create "$BIN_ARM" "$BIN_X86" -output "$BIN"
else
    swift build -c "$CONFIG" --product SnapAssist
    BIN="$(swift build -c "$CONFIG" --show-bin-path)/SnapAssist"
fi

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/SnapAssist"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
if [[ ! -f "$ROOT/Resources/AppIcon.icns" ]]; then
    swift "$ROOT/scripts/make-icon.swift" "$ROOT/Resources"
fi
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "==> Signing (identity: $SIGN_IDENTITY)"
if [[ "$SIGN_IDENTITY" == "-" ]]; then
    codesign --force --sign - --entitlements "$ROOT/Resources/SnapAssist.entitlements" "$APP"
else
    codesign --force --timestamp --options runtime --sign "$SIGN_IDENTITY" \
        --entitlements "$ROOT/Resources/SnapAssist.entitlements" "$APP"
fi
codesign --verify --strict --verbose=1 "$APP"

if [[ -n "${NOTARIZE_PROFILE:-}" ]]; then
    [[ "$SIGN_IDENTITY" == "-" ]] && { echo "Notarization needs a Developer ID SIGN_IDENTITY"; exit 1; }
    echo "==> Notarizing (keychain profile: $NOTARIZE_PROFILE)"
    ZIP="$ROOT/build/SnapAssist.zip"
    ditto -c -k --keepParent "$APP" "$ZIP"
    xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARIZE_PROFILE" --wait
    xcrun stapler staple "$APP"
    ditto -c -k --keepParent "$APP" "$ZIP"
fi

echo "==> Done: $APP"
lipo -archs "$APP/Contents/MacOS/SnapAssist" | sed 's/^/    architectures: /'
