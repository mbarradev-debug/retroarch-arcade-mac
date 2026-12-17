# Step 75: button layouts for the 8BitDo M30.
#
# RetroArch remaps (config/remaps/<core name>/<SYSTEM>.rmp) apply to every game in that
# ~/ROMs folder. In MAME 2010 the remap only gives each M30 button a fixed MAME joystick
# button; the per-board layouts (CPS, Neo Geo with macros, generic) are a MAME controller file
# that the orientation ini files (loaded for every game) select.
# shellcheck shell=bash

remap_dir="$LIBRARY_DIR/config/remaps"
mame_dir="$LIBRARY_DIR/saves/MAME 2010/mame2010"

mkdir -p "$remap_dir"
count=0
for src in "$REPO_DIR"/config/remaps/*/*.rmp; do
    core_dir="$(basename "$(dirname "$src")")"
    mkdir -p "$remap_dir/$core_dir"
    cp -f "$src" "$remap_dir/$core_dir/"
    count=$((count + 1))
done

mkdir -p "$mame_dir/ctrlr" "$mame_dir/ini"
cp -f "$REPO_DIR"/config/mame2010/ctrlr/*.cfg "$mame_dir/ctrlr/"
cp -f "$REPO_DIR"/config/mame2010/ini/*.ini "$mame_dir/ini/"

summary_ok "Button layouts: $count remaps; MAME CPS 6-button, Neo Geo Capcom style with macros"
