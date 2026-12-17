# Step 20: install the official RetroArch build for macOS (universal: arm64 + x86_64).
#
# To update RetroArch, change these two lines: the version on the libretro buildbot and the
# SHA-256 of its DMG (shasum -a 256 RetroArch_Metal.dmg).
# shellcheck shell=bash
RA_VERSION="1.22.2"
RA_SHA256="81b79121ba26d539064ae13b4d0419a120c3d165afbe656cf5f5412b15fdb434"

RA_URL="https://buildbot.libretro.com/stable/${RA_VERSION}/apple/osx/universal/RetroArch_Metal.dmg"
RA_TEAM_ID="UK699V5ZS8"   # libretro's Apple Developer team

app_is_valid() {
  [[ -d "$RA_APP" ]] || return 1
  [[ "$(defaults read "$RA_APP/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null)" == "$RA_VERSION" ]] || return 1
  codesign --verify --deep --strict "$RA_APP" 2>/dev/null || return 1
  # Capture first: with pipefail, grep -q closing the pipe early would fail the check.
  local sig archs
  sig="$(codesign -dv "$RA_APP" 2>&1)"
  [[ "$sig" == *"TeamIdentifier=$RA_TEAM_ID"* ]] || return 1
  archs="$(lipo -archs "$RA_APP/Contents/MacOS/RetroArch" 2>/dev/null)"
  [[ " $archs " == *" arm64 "* ]]
}

if app_is_valid; then
  summary_ok "RetroArch $RA_VERSION (already installed)"
  return 0
fi

work="$(mktemp -d -t retroarch-dmg)"
mnt="$work/mnt"
cleanup_dmg() { hdiutil detach -quiet "$mnt" 2>/dev/null || true; rm -rf "$work"; }
trap cleanup_dmg EXIT

info "Downloading RetroArch $RA_VERSION..."
download "$RA_URL" "$work/RetroArch.dmg" || die "Download failed: $RA_URL"
got="$(sha256_of "$work/RetroArch.dmg")"
[[ "$got" == "$RA_SHA256" ]] || die "RetroArch DMG checksum mismatch.
    expected $RA_SHA256
    got      $got
    If you changed RA_VERSION, update RA_SHA256 in steps/20-retroarch.sh too."
ok "Checksum verified"

mkdir -p "$mnt"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mnt" "$work/RetroArch.dmg" || die "Could not open the DMG."
[[ -d "$mnt/RetroArch.app" ]] || die "The DMG has no RetroArch.app."

# Install to a temporary name first, so a failed copy never leaves a broken app behind.
staging="/Applications/.RetroArch.app.installing"
rm -rf "$staging" 2>/dev/null || as_root rm -rf "$staging"
ditto "$mnt/RetroArch.app" "$staging" 2>/dev/null || as_root ditto "$mnt/RetroArch.app" "$staging"
if [[ -e "$RA_APP" ]]; then rm -rf "$RA_APP" 2>/dev/null || as_root rm -rf "$RA_APP"; fi
mv "$staging" "$RA_APP" 2>/dev/null || as_root mv "$staging" "$RA_APP"

app_is_valid || die "The installed RetroArch.app failed the signature or version check."
spctl --assess --type execute "$RA_APP" 2>/dev/null \
  || warn "Gatekeeper did not accept RetroArch.app; macOS may ask for confirmation on first launch."
summary_ok "RetroArch $RA_VERSION installed (signature verified)"
