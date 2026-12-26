#!/bin/bash
# Builds a release binary and wraps it in a signed .app bundle.
# A bundle gives macOS a stable identity so Screen Recording and
# Accessibility permissions attach to the app rather than the terminal.
set -euo pipefail

cd "$(dirname "$0")/.."

swift build -c release

APP="build/TabSwitcher.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp ".build/release/TabSwitcher" "$APP/Contents/MacOS/"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"
# macOS ties Screen Recording and Accessibility grants to the code signature.
# Ad-hoc signing (-) changes on every build, which silently revokes those grants,
# so sign with a stable identity when one is available. Override with SIGN_IDENTITY.
SIGN_IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development|Developer ID Application/ {print $2; exit}')}"
codesign --force --sign "${SIGN_IDENTITY:--}" "$APP"

echo "Built $APP"
