#!/usr/bin/env bash
# Build Arcade.app (launcher/) for Apple Silicon and zip it into dist/ for a GitHub Release.
#
# Maintainer tool, not part of install.sh: it needs the Xcode Command Line Tools (swiftc).
# install.sh downloads the released zip, so a freshly installed Mac needs no compiler.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$REPO/build/launcher"
DIST="$REPO/dist"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$REPO/launcher/Info.plist")"
ASSET="Arcade-${VERSION}-arm64.app.zip"

command -v swiftc >/dev/null || { echo "Install the Xcode Command Line Tools: xcode-select --install" >&2; exit 1; }

rm -rf "$OUT" && mkdir -p "$OUT/Arcade.app/Contents/MacOS" "$OUT/Arcade.app/Contents/Resources"
cp "$REPO/launcher/Info.plist" "$OUT/Arcade.app/Contents/Info.plist"
swiftc -O -target arm64-apple-macos13.0 -o "$OUT/Arcade.app/Contents/MacOS/Arcade" "$REPO/launcher/main.swift"
codesign --force --sign - "$OUT/Arcade.app"

mkdir -p "$DIST"
rm -f "$DIST/$ASSET"
(cd "$OUT" && ditto -c -k --keepParent Arcade.app "$DIST/$ASSET")
shasum -a 256 "$DIST/$ASSET" | cut -d' ' -f1 > "$DIST/$ASSET.sha256"
echo "Built $DIST/$ASSET"
echo "SHA-256 $(cat "$DIST/$ASSET.sha256")"
