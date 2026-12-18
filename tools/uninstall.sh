#!/bin/bash
# Remove everything install.sh installs, as if it had never been installed.
#
#   tools/uninstall.sh            show what it removes, ask once, then remove it
#   tools/uninstall.sh --dry-run  only show what it would remove
#   tools/uninstall.sh --yes      no question (for scripted tests)
#
# Before removing anything it copies your BIOS (system/), saves, states, screenshots and backup/
# to ~/RetroArch-Backup/<date>, and checks the copy. The next install.sh restores the newest
# backup. It never touches ~/ROMs, nor anything outside this setup (Homebrew, other apps,
# other user accounts, RetroArch's iCloud Drive folder).
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$REPO"
export REPO_DIR
# shellcheck source=../lib/common.sh
source "$REPO/lib/common.sh"

DRY_RUN=0; ASSUME_YES=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --yes) ASSUME_YES=1 ;;
    -h|--help) sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "Unknown option: $arg (use --dry-run or --yes)" ;;
  esac
done

[[ "$(uname -s)" == "Darwin" ]] || die "This script only runs on macOS."
[[ $EUID -ne 0 ]] || die "Run it as your normal user, not with sudo."
if retroarch_running || pgrep -xq Arcade; then
  die "Quit RetroArch (and Arcade) first."
fi

BACKUP_ROOT="$HOME/RetroArch-Backup"
BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
# Personal data in ~/RetroArch-Library: copied before anything is removed.
BACKUP_ITEMS=(system saves states screenshots backup)
LAUNCHER_ID="io.github.mbarradev-debug.retroarch-arcade"
ICLOUD_DIR="$HOME/Library/Mobile Documents/iCloud~com~libretro~dist~RetroArch"

# --- what is installed -------------------------------------------------------------------------
targets=()
add_target() { [[ -e "$1" || -L "$1" ]] && targets+=("$1"); return 0; }
add_target "/Applications/RetroArch.app"
add_target "/Applications/Arcade.app"
add_target "/Applications/RetroArch Arcade.app"
add_target "/Applications/RetroArch CRT.app"
add_target "$LIBRARY_DIR"
add_target "$RA_SUPPORT_DIR"
add_target "$HOME/Documents/RetroArch"
shopt -s nullglob
for p in "$HOME"/Library/{Preferences,"Saved Application State",Caches,HTTPStorages}/com.libretro.* \
         "$HOME"/Library/{Preferences,"Saved Application State",Caches,HTTPStorages}/"$LAUNCHER_ID"*; do
  add_target "$p"
done
shopt -u nullglob

backups=()
for item in "${BACKUP_ITEMS[@]}"; do
  [[ -d "$LIBRARY_DIR/$item" ]] && backups+=("$item")
done

pb=/usr/libexec/PlistBuddy
dock_work="$(mktemp -d -t arcade-uninstall)"
trap 'rm -rf "$dock_work"' EXIT
dock_plist="$dock_work/dock.plist"
# Indexes of the Dock's Arcade.app and RetroArch.app tiles, highest first.
dock_indexes() {
  local n=0 url
  defaults export com.apple.dock "$dock_plist"
  while "$pb" -c "Print :persistent-apps:$n:tile-type" "$dock_plist" >/dev/null 2>&1; do n=$((n + 1)); done
  for ((n = n - 1; n >= 0; n--)); do
    url="$("$pb" -c "Print :persistent-apps:$n:tile-data:file-data:_CFURLString" "$dock_plist" 2>/dev/null || true)"
    case "$url" in
      */Applications/Arcade.app|*/Applications/Arcade.app/|*/Applications/RetroArch.app|*/Applications/RetroArch.app/) echo "$n" ;;
    esac
  done
}
dock_tiles="$(dock_indexes | wc -l | tr -d ' ')"

rom_count=0
[[ -d "$ROMS_DIR" ]] && rom_count="$(find "$ROMS_DIR" -type f ! -name .DS_Store | wc -l | tr -d ' ')"

# --- show the plan -----------------------------------------------------------------------------
if [[ ${#targets[@]} -eq 0 && "$dock_tiles" == "0" ]]; then
  ok "Nothing to uninstall: this Mac has no trace of the setup."
  exit 0
fi

section "Uninstall RetroArch and Arcade"
if [[ ${#backups[@]} -gt 0 ]]; then
  printf '\n  Copied first to %s (install.sh restores it):\n' "${BACKUP_DIR/#$HOME/~}"
  for item in "${backups[@]}"; do
    n="$(find "$LIBRARY_DIR/$item" -type f ! -name .DS_Store | wc -l | tr -d ' ')"
    printf '    %-12s %6s, %s file%s\n' "$item/" "$(du -sh "$LIBRARY_DIR/$item" | cut -f1)" "$n" "$([[ $n -eq 1 ]] || echo s)"
  done
fi
printf '\n  Removed:\n'
for t in "${targets[@]+"${targets[@]}"}"; do printf '    %s\n' "${t/#$HOME/~}"; done
[[ "$dock_tiles" != "0" ]] && printf '    Arcade and RetroArch from the Dock\n'
printf '    RetroArch'"'"'s and Arcade'"'"'s preferences (defaults)\n'
printf '\n  Not touched:\n'
printf '    ~/ROMs (%s files)\n' "$rom_count"
[[ -d "$ICLOUD_DIR" ]] && printf '    RetroArch'"'"'s iCloud Drive folder (managed by macOS; removing it would sync to iCloud)\n'
printf '    Homebrew, other apps and other user accounts\n\n'

[[ $DRY_RUN -eq 0 ]] || { info "Dry run: nothing was changed."; exit 0; }

if [[ $ASSUME_YES -eq 0 ]]; then
  [[ -t 0 ]] || die "Run it in Terminal to confirm, or pass --yes."
  read -r -p "  Remove all of this? Type yes to continue: " answer
  [[ "$answer" == "yes" ]] || die "Cancelled. Nothing was changed."
fi

# --- back up, and check the copy before removing anything --------------------------------------
if [[ ${#backups[@]} -gt 0 ]]; then
  mkdir -p "$BACKUP_DIR"
  for item in "${backups[@]}"; do
    ditto "$LIBRARY_DIR/$item" "$BACKUP_DIR/$item"
    diff -rq "$LIBRARY_DIR/$item" "$BACKUP_DIR/$item" >/dev/null \
      || die "The backup of $item/ does not match the original. Nothing was removed; the copy is in $BACKUP_DIR."
  done
  cat > "$BACKUP_DIR/README.txt" <<EOF
Backup made by tools/uninstall.sh on $(date '+%Y-%m-%d %H:%M').
BIOS (system/), saves, states, screenshots and backup/ from ~/RetroArch-Library.
install.sh restores the newest backup that has no .restored file, without overwriting.
EOF
  ok "Backup checked: ${BACKUP_DIR/#$HOME/~}"
fi

# --- remove ------------------------------------------------------------------------------------
remove_path() {
  local p="$1"
  [[ -n "$p" && "$p" == /* ]] || die "remove_path: refusing an empty or relative path"
  case "$p" in
    "$ROMS_DIR"|"$ROMS_DIR"/*|"$BACKUP_ROOT"|"$BACKUP_ROOT"/*|"$HOME"|/Applications|/) die "remove_path: refusing to touch $p" ;;
  esac
  rm -rf "$p" 2>/dev/null || sudo rm -rf "$p"
}
for t in "${targets[@]+"${targets[@]}"}"; do remove_path "$t"; done
defaults delete com.libretro.dist.RetroArch >/dev/null 2>&1 || true
defaults delete "$LAUNCHER_ID" >/dev/null 2>&1 || true
ok "Apps, configuration, cores, shaders, playlists and screenshots removed"

if [[ "$dock_tiles" != "0" ]]; then
  # The Dock can rewrite its settings while it restarts: check again after each change.
  for _ in 1 2 3; do
    idx="$(dock_indexes)"
    [[ -n "$idx" ]] || break
    while IFS= read -r i; do "$pb" -c "Delete :persistent-apps:$i" "$dock_plist"; done <<< "$idx"
    defaults import com.apple.dock "$dock_plist"
    killall Dock 2>/dev/null || true
    sleep 2
  done
  if [[ -n "$(dock_indexes)" ]]; then warn "The Dock kept Arcade or RetroArch; drag them out of the Dock."
  else ok "Dock: Arcade and RetroArch removed"; fi
fi

# --- check -------------------------------------------------------------------------------------
left=()
for t in "${targets[@]+"${targets[@]}"}"; do [[ -e "$t" || -L "$t" ]] && left+=("$t"); done
[[ ${#left[@]} -eq 0 ]] || die "Could not remove: ${left[*]}"
section "Done"
printf '  Your games in ~/ROMs were not touched.\n'
[[ ${#backups[@]} -gt 0 ]] && printf '  Backup: %s\n' "${BACKUP_DIR/#$HOME/~}"
printf '  To install again: ./install.sh (it restores the backup).\n'
