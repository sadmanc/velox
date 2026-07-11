#!/bin/bash
# Build Velox, assemble the .app bundle, sign with the stable "Velox Dev"
# identity, and install to /Applications/Velox.app (fixed path — TCC grants
# are keyed to signature + bundle ID + path, so never run from .build/).
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Velox"
BUNDLE_ID="com.sadman.velox"
CERT_NAME="Velox Dev"
INSTALL_PATH="/Applications/$APP_NAME.app"
CONFIG="${1:-release}"

cd "$PROJECT_DIR"

swift build -c "$CONFIG" --product "$APP_NAME"

BIN="$(swift build -c "$CONFIG" --show-bin-path)/$APP_NAME"
STAGE="$PROJECT_DIR/.build/$APP_NAME.app"

rm -rf "$STAGE"
mkdir -p "$STAGE/Contents/MacOS" "$STAGE/Contents/Resources"
cp "$BIN" "$STAGE/Contents/MacOS/$APP_NAME"
cp "$PROJECT_DIR/Resources/Info.plist" "$STAGE/Contents/Info.plist"
if [ -f "$PROJECT_DIR/Resources/AppIcon.icns" ]; then
    cp "$PROJECT_DIR/Resources/AppIcon.icns" "$STAGE/Contents/Resources/"
fi

# No hardened runtime (--options runtime): it gates mic/input access behind
# entitlements that only matter for notarized distribution. Local dev app.
codesign --force --sign "$CERT_NAME" \
    --identifier "$BUNDLE_ID" "$STAGE"
codesign --verify --strict "$STAGE"

# Replace contents in place rather than deleting the .app dir itself, so the
# inode/path identity stays as stable as possible for TCC.
mkdir -p "$INSTALL_PATH"
rsync -a --delete "$STAGE/" "$INSTALL_PATH/"

echo "Installed $INSTALL_PATH (signed as '$CERT_NAME')"
echo "Run: $INSTALL_PATH/Contents/MacOS/$APP_NAME   (Terminal launch — see first-run notes)"
