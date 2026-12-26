#!/bin/bash
# Builds the app and wraps it in an installer package in executable/.
# Users double-click the .pkg to install TabSwitcher into /Applications.
set -euo pipefail

cd "$(dirname "$0")/.."

./scripts/bundle.sh

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
IDENTIFIER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" Resources/Info.plist)

STAGING="build/pkg-root"
rm -rf "$STAGING"
mkdir -p "$STAGING/Applications"
cp -R build/TabSwitcher.app "$STAGING/Applications/"

OUT_DIR="executable"
PKG="$OUT_DIR/TabSwitcher-$VERSION.pkg"
mkdir -p "$OUT_DIR"
rm -f "$PKG"

pkgbuild \
  --root "$STAGING" \
  --identifier "$IDENTIFIER" \
  --version "$VERSION" \
  --install-location "/" \
  "$PKG"

shasum -a 256 "$PKG" | tee "$PKG.sha256"
echo "Built $PKG"
