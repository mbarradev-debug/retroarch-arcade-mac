# Step 45: original aspect ratio per system, always filling the full screen height.
#
# Writes one RetroArch content-directory override per system,
# ~/RetroArch-Library/config/<core name>/<SYSTEM>.cfg, which applies only to games in
# ~/ROMs/<SYSTEM> run with that core. The aspect comes from column "aspect" of systems.tsv:
#   core  the core's own aspect: MAME reports 4:3 for horizontal games and 3:4 for vertical ones
#   4:3, 3:2, 3:4, 8:7  a fixed aspect
# Scaling is not integer, so the picture always uses the full height of the screen
# (1606 pixels below the notch) and black bars only appear at the sides.
# A system with a file config/overrides/<core name>/<SYSTEM>.cfg gets its keys on top: ARCADE
# uses it for vertical integer scaling, frame delay and audio latency (DBO-1417).
# shellcheck shell=bash

aspect_index() {
  # Values of enum aspect_ratio in RetroArch 1.22 (gfx/video_defines.h).
  case "$1" in
    core) echo 22 ;;
    4:3)  echo 0 ;;
    3:2)  echo 7 ;;
    3:4)  echo 8 ;;
    8:7)  echo 15 ;;
    *) die "systems.tsv: unsupported aspect '$1' (use core, 4:3, 3:2, 3:4 or 8:7)" ;;
  esac
}

# Append or replace one key in a RetroArch cfg file.
cfg_set() {
  local file="$1" key="$2" value="$3" tmp
  tmp="$(mktemp)"
  [[ -f "$file" ]] && awk -v k="$key" '$1 != k' "$file" > "$tmp"
  printf '%s = "%s"\n' "$key" "$value" >> "$tmp"
  mv "$tmp" "$file"
}

while IFS=$'\t' read -r system _core core_name _db aspect _ext _shader; do
  override="$LIBRARY_DIR/config/$core_name/$system.cfg"
  mkdir -p "$(dirname "$override")"
  cfg_set "$override" video_scale_integer "false"
  cfg_set "$override" aspect_ratio_index "$(aspect_index "$aspect")"
  extra="$REPO_DIR/config/overrides/$core_name/$system.cfg"
  if [[ -f "$extra" ]]; then
    # Per-system extras (config/overrides/<core name>/<SYSTEM>.cfg) win over the defaults above.
    while IFS= read -r line; do
      [[ "$line" =~ ^([a-z0-9_]+)\ =\ \"(.*)\"$ ]] || continue
      cfg_set "$override" "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
    done < "$extra"
    info "$system: aspect $aspect, plus config/overrides/$core_name/$system.cfg"
  else
    info "$system: aspect $aspect, full height ($core_name/$system.cfg)"
  fi
done < <(systems_rows)

summary_ok "Aspect: original ratio per system, side bars only (ARCADE: vertical integer scale, frame delay 8 ms)"
