#!/bin/bash
# Builds a release binary and wraps it in a signed .app bundle.
# A bundle gives macOS a stable identity so Screen Recording and
# Accessibility permissions attach to the app rather than the terminal.
set -euo pipefail

cd "$(dirname "$0")/.."

swift build -c release

APP="build/WindowSwitcher.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp ".build/release/WindowSwitcher" "$APP/Contents/MacOS/"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"

echo "Built $APP"
