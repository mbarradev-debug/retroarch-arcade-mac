# Step 90: check BIOS files and the Neo Geo BIOS set. Read-only: never fails, only warns.
#
# Consoles: each file in config/bios.tsv is looked up in ~/RetroArch-Library/system and its
# MD5 compared with the official one. PSX and Saturn need one BIOS per region; the rest are
# optional. One summary line per system keeps the summary on one screen.
#
# Arcade: MAME 2010 loads the Neo Geo BIOS from ~/ROMs/ARCADE/neogeo.zip. A Neo Geo game also
# starts without it when its own zip carries the BIOS files (non-merged sets), so the warning
# says which games depend on it.
# shellcheck shell=bash

bios_tsv="$REPO_DIR/config/bios.tsv"
system_dir="$LIBRARY_DIR/system"
games_tsv="$REPO_DIR/config/mame2010/games.tsv"

# Does ~/ROMs/<system> hold at least one game file?
has_games() {
  [[ -d "$ROMS_DIR/$1" ]] && [[ -n "$(find "$ROMS_DIR/$1" -maxdepth 1 -type f ! -name '.*' -print -quit)" ]]
}

# --- console BIOS ------------------------------------------------------------------------------
optional_ok=0; optional_total=0
while IFS= read -r system; do
  ok_files=(); missing=(); bad=()
  required=0
  while IFS=$'\t' read -r _ file md5 need desc; do
    [[ "$need" == "required" ]] && required=1
    if [[ "$need" == "optional" ]]; then optional_total=$((optional_total + 1)); fi
    path="$system_dir/$file"
    if [[ ! -f "$path" ]]; then
      if [[ "$need" == "required" ]]; then d="${desc% BIOS}"; missing+=("$file (${d#* })"); fi
    elif [[ "$(md5 -q "$path")" != "$md5" ]]; then
      bad+=("$file")
    else
      if [[ "$need" == "required" ]]; then ok_files+=("$file"); else optional_ok=$((optional_ok + 1)); fi
    fi
  done < <(awk -F'\t' -v s="$system" '!/^#/ && $1 == s' "$bios_tsv")

  for f in "${bad[@]+"${bad[@]}"}"; do
    summary_missing "BIOS $system: $f has the wrong checksum (MD5); replace it"
  done
  [[ $required -eq 1 ]] || continue

  note=""; has_games "$system" || note=" (no $system games yet)"
  # "a.bin (JP), b.bin (US)": join with commas, then add the space.
  missing_list="$(IFS=,; echo "${missing[*]-}")"; missing_list="${missing_list//,/, }"
  if [[ ${#ok_files[@]} -eq 0 ]]; then
    summary_missing "BIOS $system missing$note: $missing_list → ~/RetroArch-Library/system"
  elif [[ ${#missing[@]} -gt 0 ]]; then
    summary_ok "BIOS $system: ${ok_files[*]}"
    summary_missing "BIOS $system: games of other regions need $missing_list"
  else
    summary_ok "BIOS $system: ${ok_files[*]}"
  fi
done < <(awk -F'\t' '!/^#/ && $1 != "system" { if (!seen[$1]++) print $1 }' "$bios_tsv")

summary_ok "Optional BIOS (GBA, Genesis, Master System, SNES chips, Saturn carts): $optional_ok of $optional_total present"

# --- Neo Geo BIOS ------------------------------------------------------------------------------
# Neo Geo games in ~/ROMs/ARCADE: sets whose romof chain reaches neogeo.
arcade="$ROMS_DIR/ARCADE"
if [[ -d "$arcade" && ! -f "$arcade/neogeo.zip" ]]; then
  neo_games=()
  while IFS= read -r set; do neo_games+=("$set"); done < <(
    find "$arcade" -maxdepth 1 -type f -name '*.zip' ! -name '.*' -exec basename {} .zip \; \
      | awk -F'\t' 'NR == FNR { if ($0 !~ /^#/) romof[$1] = $5; next }
          { s = $0; n = 0; while (s != "" && n < 4) { s = romof[s]; n++; if (s == "neogeo") { print $0; break } } }' \
          "$games_tsv" -)
  if [[ ${#neo_games[@]} -gt 0 ]]; then
    # The files MAME 2010 needs from neogeo.zip (default BIOS "euro"): sp-s2.sp1, sm1.sm1,
    # 000-lo.lo and sfix.sfix. A zip that has them all runs without neogeo.zip.
    depend=()
    for set in "${neo_games[@]}"; do
      names="$(unzip -Z1 "$arcade/$set.zip" 2>/dev/null || true)"
      for f in sp-s2.sp1 sm1.sm1 000-lo.lo sfix.sfix; do
        grep -qxF "$f" <<< "$names" || { depend+=("$set"); break; }
      done
    done
    if [[ ${#depend[@]} -eq 0 ]]; then
      summary_missing "ARCADE: neogeo.zip is missing; your Neo Geo games (${#neo_games[@]}) carry the BIOS and start, other Neo Geo sets will need it"
    else
      summary_missing "ARCADE: neogeo.zip is missing; Neo Geo games that need it: ${depend[*]}"
    fi
  fi
fi
