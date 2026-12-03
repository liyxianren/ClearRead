#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="ClearRead"
BUILD_DIR="$ROOT_DIR/build"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$ROOT_DIR/Resources/Info.plist")
PACKAGE=false
ARCH_MODE="universal"

for arg in "$@"; do
  case "$arg" in
    --package) PACKAGE=true ;;
    --arm64)   ARCH_MODE="arm64" ;;
    --x86_64)  ARCH_MODE="x86_64" ;;
    --universal) ARCH_MODE="universal" ;;
    *)
      echo "Unknown option: $arg"
      echo "Usage: ./build.sh [--universal | --arm64 | --x86_64] [--package]"
      exit 1
      ;;
  esac
done

SOURCES=(
  "$ROOT_DIR/Sources/Settings.swift"
  "$ROOT_DIR/Sources/NovelDocument.swift"
  "$ROOT_DIR/Sources/HotKeyManager.swift"
  "$ROOT_DIR/Sources/ReaderWindow.swift"
  "$ROOT_DIR/Sources/LibraryPanel.swift"
  "$ROOT_DIR/Sources/ControlPanels.swift"
  "$ROOT_DIR/Sources/main.swift"
)

FRAMEWORKS=(
  -framework Cocoa
  -framework Carbon
  -framework UniformTypeIdentifiers
)

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

compile_arch() {
  local arch="$1"
  local out="$2"
  echo "Compiling $APP_NAME ($arch)..."
  swiftc \
    -O \
    -swift-version 5 \
    -target "${arch}-apple-macos13.0" \
    "${FRAMEWORKS[@]}" \
    "${SOURCES[@]}" \
    -o "$out"
}

if [ "$ARCH_MODE" = "universal" ]; then
  compile_arch "arm64" "$BUILD_DIR/${APP_NAME}-arm64"
  compile_arch "x86_64" "$BUILD_DIR/${APP_NAME}-x86_64"
  lipo -create \
    "$BUILD_DIR/${APP_NAME}-arm64" \
    "$BUILD_DIR/${APP_NAME}-x86_64" \
    -output "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
  rm -f "$BUILD_DIR/${APP_NAME}-arm64" "$BUILD_DIR/${APP_NAME}-x86_64"
else
  compile_arch "$ARCH_MODE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
fi

cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

# Ad-hoc sign local build for Apple Silicon & macOS execution
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Built successfully: $APP_BUNDLE ($(du -sh "$APP_BUNDLE" | awk '{print $1}'))"

if [ "$PACKAGE" = true ]; then
  mkdir -p "$DIST_DIR"
  TAG="v${VERSION}"
  BASE_NAME="${APP_NAME}-${TAG}-macOS-${ARCH_MODE}"
  ZIP_PATH="$DIST_DIR/${BASE_NAME}.zip"
  DMG_PATH="$DIST_DIR/${BASE_NAME}.dmg"
  STAGING_DIR="$BUILD_DIR/dmg-staging"

  rm -f "$ZIP_PATH" "$DMG_PATH"
  rm -rf "$STAGING_DIR"

  echo "Creating ZIP archive: $ZIP_PATH"
  ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

  echo "Creating DMG image: $DMG_PATH"
  mkdir -p "$STAGING_DIR"
  cp -R "$APP_BUNDLE" "$STAGING_DIR/"
  ln -s /Applications "$STAGING_DIR/Applications"
  hdiutil create \
    -volname "$APP_NAME $TAG" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH" >/dev/null
  rm -rf "$STAGING_DIR"

  echo "Packaged artifacts:"
  ls -lh "$ZIP_PATH" "$DMG_PATH"
fi
