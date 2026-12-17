#!/usr/bin/env bash
# Play a game with one shader preset, through Arcade.app (native resolution). Quit with Esc twice.
#
#   tools/try-shader.sh <preset name or path> [content]
#
# A bare name is looked up in shaders/candidates/ and shaders/. The default content is
# ~/Downloads/sf2hfj.zip if present, otherwise ~/ROMs/ARCADE/tumblep.zip.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SHADERS="$HOME/Library/Application Support/RetroArch/shaders"
name="$1"; content="${2:-}"
if [[ -z "$content" ]]; then
  content="$HOME/Downloads/sf2hfj.zip"; [[ -f "$content" ]] || content="$HOME/ROMs/ARCADE/tumblep.zip"
fi
# Presets reference RetroArch's shaders by relative path: copy them next to RetroArch's shaders.
mkdir -p "$SHADERS/arcade/candidates"
cp -f "$REPO"/shaders/candidates/*.slangp "$SHADERS/arcade/candidates/"
if [[ -f "$name" ]]; then preset="$name"; else preset="$SHADERS/arcade/candidates/${name%.slangp}.slangp"; fi
[[ -f "$preset" ]] || { echo "No preset: $name" >&2; exit 1; }
cfg="$(mktemp -t try-shader).cfg"
printf 'video_shader_enable = "true"\n' > "$cfg"
/Applications/Arcade.app/Contents/MacOS/Arcade -L "$HOME/RetroArch-Library/cores/mame2010_libretro.dylib" \
  "$content" --appendconfig="$cfg" --set-shader="$preset"
rm -f "$cfg"
