# Step 60: install the shader presets and apply one per system (column "shader" of systems.tsv).
#
# Presets in shaders/ only reference RetroArch's own slang shaders and set parameters. They
# are copied next to RetroArch's shaders, and each system gets a content-directory preset,
# ~/RetroArch-Library/config/<core name>/<SYSTEM>.slangp, which applies only to games in
# ~/ROMs/<SYSTEM> run with that core. "none" leaves the system without a shader.
# shellcheck shell=bash

shader_dir="$RA_SUPPORT_DIR/shaders/arcade"
mkdir -p "$shader_dir"
cp -f "$REPO_DIR"/shaders/*.slangp "$shader_dir/"
mkdir -p "$shader_dir/candidates"
cp -f "$REPO_DIR"/shaders/candidates/*.slangp "$shader_dir/candidates/"

while IFS=$'\t' read -r system _core core_name _db _aspect _ext shader; do
  preset="$LIBRARY_DIR/config/$core_name/$system.slangp"
  mkdir -p "$(dirname "$preset")"
  if [[ "$shader" == "none" ]]; then
    rm -f "$preset"
    info "$system: no shader"
    continue
  fi
  [[ -f "$shader_dir/$shader" ]] || die "systems.tsv: $system uses $shader, which is not in shaders/."
  printf '#reference "%s"\n' "$shader_dir/$shader" > "$preset"
  info "$system: $shader"
done < <(systems_rows)

summary_ok "Shaders: CRT-Royale flat slot mask (arcade), flat aperture grille (TV), LCD grid (GBA)"
