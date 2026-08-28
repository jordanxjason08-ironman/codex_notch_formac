#!/usr/bin/env bash
set -euo pipefail

APP_EXECUTABLE="CodexNotch"
APP_DISPLAY_NAME="Codex Notch"
VERSION="0.2.0"
SIGN_IDENTITY="${CODEX_NOTCH_SIGN_IDENTITY:--}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_DISPLAY_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
DMG_PATH="$DIST_DIR/Codex-Notch-$VERSION.dmg"
LEGACY_DEBUG_APP="$DIST_DIR/CodexNotch.app"
LEGACY_RELEASE_DIR="$DIST_DIR/release"

if [[ "$DIST_DIR" != "$ROOT_DIR/dist" ]] ||
   [[ "$APP_BUNDLE" != "$ROOT_DIR/dist/Codex Notch.app" ]] ||
   [[ "$LEGACY_DEBUG_APP" != "$ROOT_DIR/dist/CodexNotch.app" ]] ||
   [[ "$LEGACY_RELEASE_DIR" != "$ROOT_DIR/dist/release" ]]; then
  echo "Refusing to package unexpected paths." >&2
  exit 1
fi

swift build -c release
BUILD_BINARY="$(swift build -c release --show-bin-path)/$APP_EXECUTABLE"
"$ROOT_DIR/script/generate_icon.sh"

PACKAGE_TEMP_DIR="$(mktemp -d "$ROOT_DIR/.build/codex-notch-package.XXXXXX")"
DMG_ROOT="$PACKAGE_TEMP_DIR/dmg-root"
cleanup() {
  rm -rf "$PACKAGE_TEMP_DIR"
}
trap cleanup EXIT

rm -rf "$APP_BUNDLE"
rm -rf "$LEGACY_DEBUG_APP"
rm -rf "$LEGACY_RELEASE_DIR"
find "$DIST_DIR" -maxdepth 1 -type f -name 'Codex-Notch-*.dmg' -delete
mkdir -p "$APP_MACOS" "$APP_RESOURCES" "$DMG_ROOT"

cp "$BUILD_BINARY" "$APP_MACOS/$APP_EXECUTABLE"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_CONTENTS/Info.plist"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_RESOURCES/AppIcon.icns"
chmod +x "$APP_MACOS/$APP_EXECUTABLE"
xattr -cr "$APP_BUNDLE"

if [[ "$SIGN_IDENTITY" == "-" ]]; then
  codesign --force --options runtime --sign - "$APP_BUNDLE"
else
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
fi
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

cp -R "$APP_BUNDLE" "$DMG_ROOT/"
cp "$ROOT_DIR/Resources/安装说明.txt" "$DMG_ROOT/安装说明.txt"
ln -s /Applications "$DMG_ROOT/Applications"

hdiutil create \
  -volname "$APP_DISPLAY_NAME" \
  -srcfolder "$DMG_ROOT" \
  -ov \
  -format UDZO \
  "$DMG_PATH"
hdiutil verify "$DMG_PATH"

echo "$DMG_PATH"
