# Step 50: install /Applications/Arcade.app, the launcher that opens RetroArch with the
# display in its 1:1 mode (see launcher/main.swift).
#
# The launcher is built once with tools/build-launcher.sh and published as a GitHub Release
# asset, so install.sh needs no compiler. To ship a new build, update these two lines.
# shellcheck shell=bash
LAUNCHER_ASSET="Arcade-1.0-arm64.app.zip"
LAUNCHER_SHA256="c6bd013de1c78f6676b58fdf56d21d1e87b8740824f5d42b41e3504e7f612e5a"

LAUNCHER_URL="https://github.com/mbarradev-debug/retroarch-arcade-mac/releases/download/launcher-1.0/${LAUNCHER_ASSET}"
LAUNCHER_APP="/Applications/Arcade.app"
LAUNCHER_STAMP="$LAUNCHER_APP/Contents/Resources/asset.sha256"

if [[ -f "$LAUNCHER_STAMP" && "$(cat "$LAUNCHER_STAMP")" == "$LAUNCHER_SHA256" ]] \
   && codesign --verify --deep --strict "$LAUNCHER_APP" 2>/dev/null; then
  summary_ok "Launcher: /Applications/Arcade.app (already installed)"
  return 0
fi

work="$(mktemp -d -t arcade-launcher)"
trap 'rm -rf "$work"' EXIT
download "$LAUNCHER_URL" "$work/launcher.zip" || die "Download failed: $LAUNCHER_URL"
[[ "$(sha256_of "$work/launcher.zip")" == "$LAUNCHER_SHA256" ]] || die "Launcher checksum mismatch: $LAUNCHER_URL"
ditto -x -k "$work/launcher.zip" "$work" || die "Could not unpack the launcher."
[[ -x "$work/Arcade.app/Contents/MacOS/Arcade" ]] || die "The launcher zip has no Arcade.app."

# RetroArch's own icon, then a fresh ad-hoc signature over the changed bundle.
cp -f "$RA_APP/Contents/Resources/AppIcon.icns" "$work/Arcade.app/Contents/Resources/AppIcon.icns"
printf '%s' "$LAUNCHER_SHA256" > "$work/Arcade.app/Contents/Resources/asset.sha256"
codesign --force --sign - "$work/Arcade.app" 2>/dev/null || die "Could not sign Arcade.app."

if [[ -e "$LAUNCHER_APP" ]]; then rm -rf "$LAUNCHER_APP" 2>/dev/null || as_root rm -rf "$LAUNCHER_APP"; fi
ditto "$work/Arcade.app" "$LAUNCHER_APP" 2>/dev/null || as_root ditto "$work/Arcade.app" "$LAUNCHER_APP"
codesign --verify --deep --strict "$LAUNCHER_APP" 2>/dev/null || die "Arcade.app failed its signature check."
# Let Spotlight and Launchpad see it right away.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$LAUNCHER_APP" >/dev/null 2>&1 || true
summary_ok "Launcher: /Applications/Arcade.app (opens RetroArch at 2560x1664, one pixel per panel pixel)"
