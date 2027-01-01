#!/bin/sh
# Runs the tests, then builds "build/Farpoint.app". Needs only Apple's command line tools.
set -e
cd "$(dirname "$0")"
mkdir -p build
swiftc -swift-version 5 Sources/Core/*.swift Tests/main.swift -o build/tests
build/tests

APP="build/Farpoint.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp -R Resources/Places Resources/Sounds Resources/AppIcon.icns "$APP/Contents/Resources/"
# The credits go along with every copy of the app, as the elevation data asks.
cp CREDITS.md LICENSE "$APP/Contents/Resources/"
swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx14.0" \
  Sources/Core/*.swift Sources/App/*.swift -o "$APP/Contents/MacOS/Farpoint"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.farpoint.app</string>
  <key>CFBundleName</key><string>Farpoint</string>
  <key>CFBundleExecutable</key><string>Farpoint</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.20.0</string>
  <key>CFBundleVersion</key><string>30</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>LSMultipleInstancesProhibited</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP"
