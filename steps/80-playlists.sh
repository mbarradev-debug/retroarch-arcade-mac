# One playlist per system with games, written from what is in ~/ROMs.
#
# Each playlist is named after the system's libretro database (systems.tsv), which is also
# the libretro-thumbnails repository the game snaps come from. Every entry carries the core,
# so RetroArch never asks which core to use. Arcade games get their full MAME 2010 name
# (config/mame2010/games.tsv); BIOS sets such as neogeo.zip and files that are not MAME 2010
# sets are left out. Console games use their file name. ~/ROMs is only read.
# shellcheck shell=bash

playlist_dir="${PLAYLIST_OUT_DIR:-$LIBRARY_DIR/playlists}"   # tools/verify.sh writes to a temp folder
games_tsv="$REPO_DIR/config/mame2010/games.tsv"
mkdir -p "$playlist_dir"

# Display name of a core, as RetroArch shows it, from its .info file.
core_display_name() {
  local info="$RA_SUPPORT_DIR/info/$1_libretro.info"
  [[ -f "$info" ]] || die "Core info file missing: $info (step 40)."
  sed -n 's/^display_name *= *"\(.*\)"$/\1/p' "$info" | head -n 1
}

# Files of a system folder that belong in its playlist: right extension, not hidden, and not
# a disc listed inside an .m3u of the same folder (that game is shown once, through its .m3u).
# Prints "<file name>" lines.
system_files() {
  local folder="$1" extensions="$2"
  find "$folder" -maxdepth 1 -type f ! -name '.*' \
    | sed 's#.*/##' \
    | awk -v exts="$extensions" -v folder="$folder" '
        BEGIN { n = split(tolower(exts), e, "|"); for (i = 1; i <= n; i++) ok[e[i]] = 1 }
        { files[NR] = $0
          if (tolower($0) ~ /\.m3u$/) {
            while ((getline line < (folder "/" $0)) > 0) {
              sub(/\r$/, "", line); if (line == "" || line ~ /^#/) continue
              sub(/.*\//, "", line); listed[line] = 1
            }
            close(folder "/" $0)
          } }
        END { for (i = 1; i <= NR; i++) {
                f = files[i]; ext = tolower(f); sub(/.*\./, "", ext)
                if ((ext in ok) && !(f in listed)) print f } }'
}

total_systems=0
total_games=0
skipped_arcade=()

while IFS=$'\t' read -r system core _core_name database _aspect extensions _shader; do
  folder="$ROMS_DIR/$system"
  playlist="$playlist_dir/$database.lpl"
  core_path="$LIBRARY_DIR/cores/${core}_libretro.dylib"

  files=()
  if [[ -d "$folder" ]]; then
    while IFS= read -r f; do files+=("$f"); done < <(system_files "$folder" "$extensions")
  fi

  # Rows: label TAB absolute path. Arcade labels come from MAME 2010's game list.
  rows="$(
    if [[ ${#files[@]} -eq 0 ]]; then
      :
    elif [[ "$system" == "ARCADE" ]]; then
      printf '%s\n' "${files[@]}" | awk -F'\t' -v folder="$folder" '
        NR == FNR { if ($0 !~ /^#/) { desc[$1] = $2; bios[$1] = $3 }; next }
        { stem = $0; sub(/\.[^.]*$/, "", stem)
          if (!(stem in desc)) { print "SKIP\t" $0; next }
          if (bios[stem] == "yes") next
          print desc[stem] "\t" folder "/" $0 }' "$games_tsv" -
    else
      printf '%s\n' "${files[@]}" | awk -v folder="$folder" '
        { stem = $0; sub(/\.[^.]*$/, "", stem); print stem "\t" folder "/" $0 }'
    fi
  )"

  if [[ "$system" == "ARCADE" ]]; then
    while IFS=$'\t' read -r tag f; do
      [[ "$tag" == "SKIP" ]] && skipped_arcade+=("$f")
    done <<< "$rows"
    rows="$(grep -v '^SKIP'$'\t' <<< "$rows" || true)"
  fi

  if [[ -z "$rows" ]]; then
    rm -f "$playlist"
    continue
  fi

  core_name="$(core_display_name "$core")"
  count="$(wc -l <<< "$rows" | tr -d ' ')"
  LC_ALL=C sort -f -t$'\t' -k1,1 <<< "$rows" | awk -F'\t' \
      -v core_path="$core_path" -v core_name="$core_name" -v db="$database.lpl" '
    function js(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); gsub(/\t/, " ", s); return "\"" s "\"" }
    BEGIN {
      print "{"
      print "  \"version\": \"1.5\","
      print "  \"default_core_path\": " js(core_path) ","
      print "  \"default_core_name\": " js(core_name) ","
      print "  \"label_display_mode\": 0,"
      print "  \"right_thumbnail_mode\": 0,"
      print "  \"left_thumbnail_mode\": 0,"
      print "  \"thumbnail_match_mode\": 0,"
      print "  \"sort_mode\": 0,"
      print "  \"items\": ["
    }
    { if (NR > 1) print "    },"
      print "    {"
      print "      \"path\": " js($2) ","
      print "      \"label\": " js($1) ","
      print "      \"core_path\": " js(core_path) ","
      print "      \"core_name\": " js(core_name) ","
      print "      \"crc32\": \"DETECT\","
      print "      \"db_name\": " js(db) }
    END { if (NR > 0) print "    }"; print "  ]"; print "}" }' > "$playlist.tmp"
  mv -f "$playlist.tmp" "$playlist"

  ok "$system: $count game$([[ $count -eq 1 ]] || echo s) → $database.lpl"
  total_systems=$((total_systems + 1))
  total_games=$((total_games + count))
done < <(systems_rows)

for f in "${skipped_arcade[@]+"${skipped_arcade[@]}"}"; do
  summary_missing "ARCADE: $f is not a MAME 2010 (0.139) romset; left out of the playlist"
done

if [[ $total_systems -eq 0 ]]; then
  summary_missing "Playlists: no games found in $ROMS_DIR"
else
  summary_ok "Playlists: $total_systems system$([[ $total_systems -eq 1 ]] || echo s), $total_games games"
fi
