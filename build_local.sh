#!/bin/bash
set -e

APP_NAME="CodeIsland"
BUILD_DIR=".build/release"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
ICON_CATALOG="Assets.xcassets"
ICON_SOURCE="AppIcon.icon"
ICON_INFO_PLIST=".build/AppIcon.partial.plist"

# Detect architecture, allowing the caller to override it for packaging.
if [ -n "$CODEISLAND_ARCH_OVERRIDE" ]; then
    SWIFT_ARCH="$CODEISLAND_ARCH_OVERRIDE"
else
    ARCH=$(uname -m)
    if [ "$ARCH" == "arm64" ]; then
        SWIFT_ARCH="arm64"
    else
        SWIFT_ARCH="x86_64"
    fi
fi

echo "Building $APP_NAME ($SWIFT_ARCH only)..."
swift build -c release --arch $SWIFT_ARCH

echo "Creating app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Helpers"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Local build binary path
BIN_DIR=".build/$SWIFT_ARCH-apple-macosx/release"

cp "$BIN_DIR/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$BIN_DIR/codeisland-bridge" "$APP_BUNDLE/Contents/Helpers/codeisland-bridge"
cp Info.plist "$APP_BUNDLE/Contents/Info.plist"

echo "Compiling app icon assets..."
# Fallback if actool fails (icons are nice but not critical for pure functionality)
xcrun actool \
    --output-format human-readable-text \
    --warnings \
    --errors \
    --notices \
    --platform macosx \
    --target-device mac \
    --minimum-deployment-target 14.0 \
    --app-icon AppIcon \
    --output-partial-info-plist "$ICON_INFO_PLIST" \
    --compile "$APP_BUNDLE/Contents/Resources" \
    "$ICON_CATALOG" \
    "$ICON_SOURCE" || echo "Icon compilation failed, continuing without custom icon..."

# Copy SPM resource bundles
for bundle in .build/*/release/*.bundle; do
    if [ -d "$bundle" ]; then
        cp -R "$bundle" "$APP_BUNDLE/Contents/Resources/"
    fi
done

echo "Ad-hoc code signing..."
codesign --force --sign - "$APP_BUNDLE/Contents/Helpers/codeisland-bridge"
codesign --force --sign - "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

echo "Done: $APP_BUNDLE"
echo "Run: open $APP_BUNDLE"
