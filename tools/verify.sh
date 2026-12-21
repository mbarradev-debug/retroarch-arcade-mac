#!/bin/bash
# Verify that this Mac is set up exactly as install.sh leaves it. Read-only.
#
#   tools/verify.sh
#
# Checks RetroArch, Arcade.app and the Dock, the native-resolution settings, shaders, aspect,
# the M30 profile and Select + Start, the button layouts (CPS, Neo Geo Capcom style), the
# cores, the playlists and their cores, the Named_Snaps screenshots and that history is off.
# Each check prints ✓ or ✗; exit code 1 if any check fails. ! lines are warnings that do not
# fail (for example a game without a screenshot in the libretro-thumbnails repository).
# In a virtual machine, checks that need the real hardware (the panel's native resolution)
# print "- omitido en VM" and do not fail; everything else is checked the same way.
# Run tools/smoke-test.sh too, to check that every game starts.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$REPO"
export REPO_DIR
# shellcheck source=../lib/common.sh
source "$REPO/lib/common.sh"

fails=0; warns=0; skips=0
# kern.hv_vmm_present is 1 inside a virtual machine (Tart, UTM, Parallels).
IN_VM=0
[[ "$(sysctl -n kern.hv_vmm_present 2>/dev/null || echo 0)" == "1" ]] && IN_VM=1
pass() { printf '  %s✓%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
fail() { printf '  %s✗%s %s\n' "$C_RED" "$C_RESET" "$*"; fails=$((fails + 1)); }
note() { printf '  %s!%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; warns=$((warns + 1)); }
skip_in_vm() { printf '  - omitido en VM: %s\n' "$*"; skips=$((skips + 1)); }
check() { local msg="$1"; shift; if "$@" >/dev/null 2>&1; then pass "$msg"; else fail "$msg"; fi; }

WORK="$(mktemp -d -t retroarch-verify)"
trap 'rm -rf "$WORK"' EXIT
LIVE_CFG="$RA_SUPPORT_DIR/config/retroarch.cfg"
cfg_value() { awk -v k="$1" '$1 == k { v = $0; sub(/^[^=]*= *"?/, "", v); sub(/"$/, "", v); print v }' "$2" | tail -n 1; }

# --- RetroArch, Arcade.app, Dock ---------------------------------------------------------------
section "Apps and Dock"
ra_version="$(defaults read "$RA_APP/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || true)"
want_version="$(sed -n 's/^RA_VERSION="\(.*\)"$/\1/p' "$REPO/steps/20-retroarch.sh")"
[[ "$ra_version" == "$want_version" ]] && pass "RetroArch $ra_version" || fail "RetroArch is ${ra_version:-missing}, expected $want_version"
check "Arcade.app installed and signed" codesign --verify --deep --strict /Applications/Arcade.app
dock="$(defaults read com.apple.dock persistent-apps 2>/dev/null || true)"
grep -q 'file:///Applications/Arcade.app/' <<< "$dock" && pass "Arcade.app is in the Dock" || fail "Arcade.app is not in the Dock"
grep -q 'file:///Applications/RetroArch.app/' <<< "$dock" && fail "RetroArch.app is in the Dock" || pass "RetroArch.app is not in the Dock"

# --- configuration -----------------------------------------------------------------------------
section "Configuration"
if [[ -L "$RA_SUPPORT_DIR/config" && "$(readlink "$RA_SUPPORT_DIR/config")" == "$LIBRARY_DIR/config" ]]; then
  pass "RetroArch's config folder is ~/RetroArch-Library/config"
else
  fail "RetroArch's config folder is not linked to ~/RetroArch-Library/config"
fi
if [[ -f "$LIVE_CFG" ]]; then
  bad_keys=()
  while IFS= read -r key; do
    want="$(cfg_value "$key" "$REPO/config/retroarch.cfg")"
    [[ "$(cfg_value "$key" "$LIVE_CFG")" == "$want" ]] || bad_keys+=("$key")
  done < <(awk '!/^[[:space:]]*(#|$)/ {print $1}' "$REPO/config/retroarch.cfg" | sort -u)
  if [[ ${#bad_keys[@]} -eq 0 ]]; then
    pass "retroarch.cfg has every setting of config/retroarch.cfg"
  else
    fail "retroarch.cfg differs from the repository in: ${bad_keys[*]}"
  fi
else
  fail "retroarch.cfg is missing"
fi
[[ "$(cfg_value video_driver "$LIVE_CFG")" == "vulkan" && "$(cfg_value video_fullscreen "$LIVE_CFG")" == "true" \
   && "$(cfg_value video_windowed_fullscreen "$LIVE_CFG")" == "false" ]] \
  && pass "Vulkan, real fullscreen (native resolution through Arcade.app)" || fail "video driver or fullscreen settings are wrong"
launcher_log="$LOG_DIR/arcade-launcher.log"
if [[ $IN_VM -eq 1 ]]; then
  skip_in_vm "Arcade.app switching the display to 1280x832 HiDPI (needs the real panel)"
elif [[ -f "$launcher_log" ]] && grep -q -- '-> 1280x832' "$launcher_log"; then
  pass "Arcade.app switched the display to 1280x832 HiDPI (2560x1664 pixels) last time it ran"
else
  note "Arcade.app has not switched the display yet (open Arcade once, then run this again)"
fi
[[ "$(cfg_value history_list_enable "$LIVE_CFG")" == "false" && "$(cfg_value content_show_history "$LIVE_CFG")" == "false" ]] \
  && pass "History is off" || fail "History is on"
[[ "$(cfg_value menu_driver "$LIVE_CFG")" == "ozone" && "$(cfg_value menu_thumbnails "$LIVE_CFG")" == "1" ]] \
  && pass "Ozone menu showing Named_Snaps" || fail "Menu driver or thumbnail type is wrong"

# --- per-system shader and aspect --------------------------------------------------------------
section "Shaders and aspect"
while IFS=$'\t' read -r system _core core_name _db aspect _ext shader; do
  preset="$LIBRARY_DIR/config/$core_name/$system.slangp"
  if [[ "$shader" == "none" ]]; then
    [[ ! -f "$preset" ]] && pass "$system: no shader" || fail "$system: has a shader preset but should have none"
  elif grep -q "shaders/arcade/$shader\"" "$preset" 2>/dev/null && [[ -f "$RA_SUPPORT_DIR/shaders/arcade/$shader" ]] \
       && cmp -s "$REPO/shaders/$shader" "$RA_SUPPORT_DIR/shaders/arcade/$shader"; then
    pass "$system: $shader"
  else
    fail "$system: shader is not $shader"
  fi
  override="$LIBRARY_DIR/config/$core_name/$system.cfg"
  extra="$REPO/config/overrides/$core_name/$system.cfg"
  if [[ -f "$extra" ]]; then
    extra_ok=1
    while IFS= read -r line; do
      [[ "$line" =~ ^[a-z0-9_]+\ =\ \".*\"$ ]] || continue
      grep -qxF "$line" "$override" 2>/dev/null || { fail "$system: override lacks $line"; extra_ok=0; }
    done < "$extra"
    [[ $extra_ok -eq 1 ]] && pass "$system: config/overrides/$core_name/$system.cfg applied"
  else
    grep -q '^video_scale_integer = "false"' "$override" 2>/dev/null || fail "$system: aspect override missing ($aspect)"
  fi
  grep -q '^aspect_ratio_index' "$override" 2>/dev/null || fail "$system: aspect override missing ($aspect)"
done < <(systems_rows)

# --- controller and button layouts -------------------------------------------------------------
section "Controller and button layouts"
autoconfig="$RA_SUPPORT_DIR/autoconfig/mfi/8BitDo_M30_2.4G_mfi.cfg"
check "M30 profile installed (8BitDo M30 2.4G, USB-C, X-input)" cmp -s "$REPO/config/autoconfig/8BitDo_M30_2.4G_mfi.cfg" "$autoconfig"
[[ ! -f "$RA_SUPPORT_DIR/autoconfig/mfi/MFi_Controller.cfg" ]] && pass "RetroArch's generic mfi profile is removed" || fail "the generic MFi_Controller.cfg is still there"
[[ "$(cfg_value input_menu_toggle_gamepad_combo "$LIVE_CFG")" == "4" ]] && pass "Select + Start opens the menu" || fail "Select + Start is not the menu combo"
remaps_ok=1
for rmp in "$REPO"/config/remaps/*/*.rmp; do
  rel="${rmp#"$REPO/config/remaps/"}"
  cmp -s "$rmp" "$LIBRARY_DIR/config/remaps/$rel" || { fail "remap differs or is missing: $rel"; remaps_ok=0; }
done
[[ $remaps_ok -eq 1 ]] && pass "Remaps: $(find "$REPO/config/remaps" -name '*.rmp' | wc -l | tr -d ' ') systems"
mame_dir="$LIBRARY_DIR/saves/MAME 2010/mame2010"
ctrlr="$mame_dir/ctrlr/arcade-m30.cfg"
if cmp -s "$REPO/config/mame2010/ctrlr/arcade-m30.cfg" "$ctrlr"; then
  pass "MAME controller file installed"
else
  fail "MAME controller file differs or is missing"
fi
# CPS: buttons 1-6 = joystick buttons 1-6 (punches X Y Z, kicks A B C).
grep -A3 'name="cps2.c"' "$ctrlr" 2>/dev/null | grep -q 'P1_BUTTON1"><newseq type="standard">JOYCODE_1_BUTTON1<' \
  && pass "CPS layout: punches X Y Z, kicks A B C" || fail "CPS layout is not 6-button"
# Neo Geo Capcom style: A = X or Z, B = A or Z, C = Y or C, D = B or C.
neo="$(sed -n '/name="neodrvr.c"/,/<\/system>/p' "$ctrlr" 2>/dev/null)"
if grep -q 'P1_BUTTON1"><newseq type="standard">JOYCODE_1_BUTTON1 OR JOYCODE_1_BUTTON3<' <<< "$neo" \
   && grep -q 'P1_BUTTON2"><newseq type="standard">JOYCODE_1_BUTTON4 OR JOYCODE_1_BUTTON3<' <<< "$neo" \
   && grep -q 'P1_BUTTON3"><newseq type="standard">JOYCODE_1_BUTTON2 OR JOYCODE_1_BUTTON6<' <<< "$neo" \
   && grep -q 'P1_BUTTON4"><newseq type="standard">JOYCODE_1_BUTTON5 OR JOYCODE_1_BUTTON6<' <<< "$neo"; then
  pass "Neo Geo layout: Capcom style (X=A, Y=C, Z=A+B, A=B, B=D, C=C+D)"
else
  fail "Neo Geo layout is not Capcom style"
fi
ini_ok=1
for ini in "$REPO"/config/mame2010/ini/*.ini; do
  cmp -s "$ini" "$mame_dir/ini/$(basename "$ini")" || ini_ok=0
done
[[ $ini_ok -eq 1 ]] && pass "MAME loads the controller file for every game" || fail "MAME ini files differ or are missing"

# --- cores -------------------------------------------------------------------------------------
section "Cores"
lock="$LIBRARY_DIR/cores/cores.lock"
mame_sha="$(sed -n 's/^MAME2010_SHA256="\(.*\)"$/\1/p' "$REPO/steps/30-cores.sh")"
while IFS= read -r core; do
  dylib="$LIBRARY_DIR/cores/${core}_libretro.dylib"
  if [[ "$core" == "mame2010" ]]; then want="release:$mame_sha"
  else want="release:$(awk -F'\t' -v c="$core" '!/^#/ && $1 == c {print $2}' "$REPO/config/cores.tsv")"; fi
  if [[ -f "$dylib" && "$(awk -F'\t' -v c="$core" '$1 == c {print $2}' "$lock" 2>/dev/null)" == "$want" \
        && "$(awk -F'\t' -v c="$core" '$1 == c {print $3}' "$lock")" == "$(sha256_of "$dylib")" ]]; then
    pass "$core: pinned build"
  else
    fail "$core: not the pinned build (run install.sh)"
  fi
done < <(systems_rows | cut -f2 | awk '!seen[$0]++')

# --- playlists and screenshots -----------------------------------------------------------------
section "Playlists and screenshots"
# What steps/80-playlists.sh would write today, compared with what is installed.
mkdir -p "$WORK/lib/playlists"
( PLAYLIST_OUT_DIR="$WORK/lib/playlists"; SUMMARY_FILE=""; ok() { :; }; warn() { :; }
  # shellcheck disable=SC1091
  source "$REPO/steps/80-playlists.sh" ) >/dev/null 2>&1 || true
shopt -s nullglob
expected=("$WORK/lib/playlists"/*.lpl)
shopt -u nullglob
if [[ ${#expected[@]} -eq 0 ]]; then
  note "No games in ~/ROMs yet: no playlists to check"
fi
for want in "${expected[@]+"${expected[@]}"}"; do
  name="$(basename "$want")"; db="${name%.lpl}"
  have="$LIBRARY_DIR/playlists/$name"
  count="$(plutil -extract items raw -o - "$want")"
  if ! cmp -s "$want" "$have"; then
    fail "$db: playlist missing or out of date (run install.sh)"
    continue
  fi
  core_ok=1
  default_core="$(plutil -extract default_core_path raw -o - "$have")"
  [[ -f "$default_core" ]] || core_ok=0
  missing_snaps=()
  for ((i = 0; i < count; i++)); do
    [[ "$(plutil -extract "items.$i.core_path" raw -o - "$have")" == "$default_core" ]] || core_ok=0
    label="$(plutil -extract "items.$i.label" raw -o - "$have")"
    file="$(LC_ALL=C sed 's/[&*/:`"<>?\\|]/_/g' <<< "$label").png"
    [[ -f "$LIBRARY_DIR/thumbnails/$db/Named_Snaps/$file" ]] || missing_snaps+=("$label")
  done
  [[ $core_ok -eq 1 ]] && pass "$db: $count games, each with its core ($(basename "$default_core"))" \
                       || fail "$db: some games have no core or the wrong one"
  if [[ ${#missing_snaps[@]} -eq 0 ]]; then
    pass "$db: Named_Snaps screenshot for every game"
  elif [[ ${#missing_snaps[@]} -eq "$count" ]]; then
    fail "$db: no screenshots at all"
  else
    note "$db: no screenshot for ${#missing_snaps[@]} games: ${missing_snaps[*]}"
  fi
done
for have in "$LIBRARY_DIR"/playlists/*.lpl; do
  [[ -f "$have" && ! -f "$WORK/lib/playlists/$(basename "$have")" ]] && fail "stale playlist: $(basename "$have")"
done

# --- result ------------------------------------------------------------------------------------
section "Result"
if [[ $fails -eq 0 ]]; then
  printf '  %sEverything matches.%s%s%s\n' "$C_GREEN" "$C_RESET" "$([[ $warns -gt 0 ]] && echo " $warns warning(s) above.")" \
    "$([[ $skips -gt 0 ]] && echo " $skips check(s) omitido en VM.")"
  printf '  Next: tools/smoke-test.sh checks that every game starts.\n'
else
  printf '  %s%d check(s) failed.%s Run install.sh again, then this.\n' "$C_RED" "$fails" "$C_RESET"
fi
[[ $fails -eq 0 ]]
