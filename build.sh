#!/bin/zsh
# Builds Lyskant.app (menu bar app) and the `lyskant` CLI.
#   ./build.sh            build, install to ~/Applications and ~/.local/bin, and launch
#   ./build.sh --package  build dist/Lyskant.app, dist/Lyskant.zip and dist/lyskant without installing
set -euo pipefail
cd "${0:A:h}"

MODE=${1:-install}
VERSION=$(cat VERSION 2>/dev/null || echo 0.0.0)
BUILD=$(git rev-list --count HEAD 2>/dev/null || echo 1)
SRC_CORE=(Sources/Core/*.swift Sources/Core/Drivers/*.swift)

mkdir -p build
swiftc -Osize -target arm64-apple-macos26 $SRC_CORE Sources/App/*.swift -o build/LyskantApp
swiftc -Osize -target arm64-apple-macos26 $SRC_CORE Sources/CLI/main.swift -o build/lyskant-cli
strip -x build/LyskantApp build/lyskant-cli

# Assemble the bundle in build/ first.
BUNDLE=build/Lyskant.app
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
cp build/LyskantApp "$BUNDLE/Contents/MacOS/Lyskant"
[[ -f Resources/AppIcon.icns ]] && cp Resources/AppIcon.icns "$BUNDLE/Contents/Resources/AppIcon.icns"
cat > "$BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.lyskant.app</string>
  <key>CFBundleName</key><string>Lyskant</string>
  <key>CFBundleDisplayName</key><string>Lyskant</string>
  <key>CFBundleExecutable</key><string>Lyskant</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD}</string>
  <key>CFBundleURLTypes</key><array><dict>
    <key>CFBundleURLName</key><string>Lyskant</string>
    <key>CFBundleURLSchemes</key><array><string>lyskant</string></array>
  </dict></array>
  <key>NSCalendarsFullAccessUsageDescription</key><string>Lyskant lights your pad in the last minutes before a call.</string>
  <key>NSHumanReadableCopyright</key><string>© 2026 David Khvedelidze. Licensed under FSL-1.1-ALv2.</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$BUNDLE" >/dev/null 2>&1

if [[ $MODE == --package ]]; then
  rm -rf dist && mkdir dist
  cp -R "$BUNDLE" dist/Lyskant.app
  cp build/lyskant-cli dist/lyskant
  ditto -c -k --keepParent dist/Lyskant.app dist/Lyskant.zip
  echo "Packaged dist/Lyskant.zip ($(du -sh dist/Lyskant.app | cut -f1)) and dist/lyskant, version $VERSION ($BUILD)"
  exit 0
fi

APP="$HOME/Applications/Lyskant.app"
mkdir -p "$HOME/Applications" "$HOME/.local/bin"
osascript -e 'tell application id "com.lyskant.app" to quit' 2>/dev/null || true
sleep 0.5
rm -rf "$APP"
cp -R "$BUNDLE" "$APP"
cp build/lyskant-cli "$HOME/.local/bin/lyskant"
open "$APP"
echo "Installed $APP ($(du -sh "$APP" | cut -f1)) and ~/.local/bin/lyskant, version $VERSION"
