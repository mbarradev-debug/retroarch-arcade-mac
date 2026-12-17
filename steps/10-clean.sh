# Step 10: remove every previous RetroArch configuration and create the folders.
#
# Removed: RetroArch's own folders and preferences, the launchers of earlier setups, and
# everything in ~/RetroArch-Library except the personal data listed in LIBRARY_KEEP.
# ~/ROMs is never touched except to create missing system folders.
# shellcheck shell=bash

# Folders of ~/RetroArch-Library that survive every run: personal data, plus the downloaded
# cores (binaries, not configuration; steps/30-cores.sh checks them by SHA-256) and the
# downloaded screenshots (steps/85-thumbnails.sh downloads only new ones and prunes the rest).
LIBRARY_KEEP=(system saves states screenshots logs backup cores thumbnails)
# Folders this setup creates in ~/RetroArch-Library.
LIBRARY_SUBDIRS=(system saves states screenshots logs config playlists thumbnails cache cores)

# Remove a path only if it is inside $HOME (or one of the known /Applications bundles),
# is not ~/ROMs or inside it, and exists. Never follows a symlink: it removes the link.
safe_rm() {
  local p="$1"
  [[ -n "$p" && "$p" == /* ]] || die "safe_rm: refusing an empty or relative path"
  case "$p" in
    "$ROMS_DIR"|"$ROMS_DIR"/*) die "safe_rm: refusing to touch $p" ;;
    "$HOME"/?*|"/Applications/RetroArch Arcade.app"|"/Applications/RetroArch CRT.app"|"/Applications/RetroArch%20CRT.app") ;;
    *) die "safe_rm: refusing a path outside the home folder: $p" ;;
  esac
  if [[ -e "$p" || -L "$p" ]]; then
    rm -rf "$p" 2>/dev/null || as_root rm -rf "$p"
    info "removed $p"
  fi
}

# --- RetroArch must not be running: it rewrites retroarch.cfg when it quits -------------------
if retroarch_running; then
  info "Quitting RetroArch..."
  osascript -e 'tell application "RetroArch" to quit' >/dev/null 2>&1 || true
  for _ in {1..20}; do retroarch_running || break; sleep 0.5; done
  retroarch_running && { pkill -x RetroArch || true; sleep 1; }
  retroarch_running && die "RetroArch is still running. Quit it and run install.sh again."
fi

# ~/RetroArch-Library must be a real folder and must not live inside ~/ROMs.
if [[ -L "$LIBRARY_DIR" ]]; then
  die "$LIBRARY_DIR is a symbolic link. Make it a normal folder and run again."
fi

# --- RetroArch's own folders and preferences --------------------------------------------------
safe_rm "$HOME/Documents/RetroArch"
safe_rm "$RA_SUPPORT_DIR"
shopt -s nullglob
for p in "$HOME"/Library/Preferences/com.libretro.* \
         "$HOME"/Library/Saved\ Application\ State/com.libretro.* \
         "$HOME"/Library/Caches/com.libretro.* \
         "$HOME"/Library/HTTPStorages/com.libretro.*; do
  safe_rm "$p"
done
shopt -u nullglob
# The preferences daemon caches plists: make it forget the removed ones.
defaults delete com.libretro.dist.RetroArch >/dev/null 2>&1 || true

# --- launchers of earlier setups ------------------------------------------------------------
safe_rm "/Applications/RetroArch Arcade.app"
safe_rm "/Applications/RetroArch CRT.app"
safe_rm "/Applications/RetroArch%20CRT.app"

# --- ~/RetroArch-Library: keep personal data, remove the rest ---------------------------------
if [[ -d "$LIBRARY_DIR" ]]; then
  for entry in "$LIBRARY_DIR"/* "$LIBRARY_DIR"/.[!.]*; do
    [[ -e "$entry" || -L "$entry" ]] || continue
    name="$(basename "$entry")"
    keep=0
    for k in "${LIBRARY_KEEP[@]}"; do [[ "$name" == "$k" ]] && keep=1; done
    [[ $keep -eq 1 ]] || safe_rm "$entry"
  done
fi
ok "Previous RetroArch configuration removed (kept: ${LIBRARY_KEEP[*]})"

# --- folders ------------------------------------------------------------------------------------
for d in "${LIBRARY_SUBDIRS[@]}"; do mkdir -p "$LIBRARY_DIR/$d"; done
mkdir -p "$ROMS_DIR"
created=()
while IFS= read -r system; do
  if [[ ! -d "$ROMS_DIR/$system" ]]; then
    mkdir -p "$ROMS_DIR/$system"
    created+=("$system")
  fi
done < <(systems_list)
if [[ ${#created[@]} -gt 0 ]]; then
  ok "Created ROM folders: ${created[*]}"
else
  ok "ROM folders already in place"
fi
summary_ok "Folders: ~/ROMs/<SYSTEM> and ~/RetroArch-Library"
