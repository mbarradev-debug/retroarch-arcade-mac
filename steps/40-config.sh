# Step 40: extract RetroArch's bundled assets and write the base configuration.
#
# RetroArch for macOS always reads ~/Library/Application Support/RetroArch/config/retroarch.cfg.
# That config folder is a link to ~/RetroArch-Library/config, so the configuration, overrides
# and remaps all live in the library.
# shellcheck shell=bash

[[ -d "$RA_APP" ]] || die "RetroArch.app is not installed (step 20)."
retroarch_running && die "RetroArch is running. Quit it and run install.sh again."

# --- bundled assets: menu icons, fonts, core info, databases, controller profiles, shaders -------
assets_zip="$RA_APP/Contents/Resources/assets.zip"
[[ -f "$assets_zip" ]] || die "RetroArch.app has no assets.zip."
mkdir -p "$RA_SUPPORT_DIR"
unzip -oq "$assets_zip" -d "$RA_SUPPORT_DIR" || die "Could not extract RetroArch's assets."
for d in assets autoconfig database info shaders; do
  [[ -d "$RA_SUPPORT_DIR/$d" ]] || die "Missing $d after extracting assets.zip."
done
ok "Assets extracted to ~/Library/Application Support/RetroArch"

# --- config folder lives in the library -------------------------------------------------------
config_dir="$LIBRARY_DIR/config"
mkdir -p "$config_dir/remaps"
link="$RA_SUPPORT_DIR/config"
if [[ -L "$link" ]]; then
  [[ "$(readlink "$link")" == "$config_dir" ]] || { rm -f "$link"; ln -s "$config_dir" "$link"; }
else
  rm -rf "$link"
  ln -s "$config_dir" "$link"
fi

cp -f "$REPO_DIR/config/retroarch.cfg" "$config_dir/retroarch.cfg"
mkdir -p "$LIBRARY_DIR/playlists/builtin" "$LIBRARY_DIR/logs/runtime"
summary_ok "Base config: Vulkan, fullscreen, Ozone with playlists and Settings only, no history"
