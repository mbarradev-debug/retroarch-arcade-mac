# Gameplay screenshots (Named_Snaps) for the games in the playlists, shown beside each game.
#
# Source: the libretro-thumbnails repositories on GitHub, one per libretro database
# (thumbnails.libretro.com answers 404). Only Named_Snaps: no box art, no title screens.
# MAME first, then every other system with a playlist.
#
# Matching: the exact RetroArch file name first. MAME 0.139 and current MAME sometimes
# differ in punctuation or case, so next comes the same title written differently, preferring
# the game's own region, then USA, World, Europe, Japan, Asia. Bootlegs and hacks are never
# used. A game with no screenshot is reported in the summary.
#
# Images are kept between runs (steps/10-clean.sh keeps thumbnails/): a re-run downloads only
# what is new and removes the screenshots of games no longer in a playlist. Each image is
# stretched to its screen's shape (4:3, 3:4 for vertical arcade games, 3:2 for GBA).
# shellcheck shell=bash

thumbs_dir="$LIBRARY_DIR/thumbnails"
index_dir="$thumbs_dir/.index"
playlist_dir="$LIBRARY_DIR/playlists"
mkdir -p "$index_dir"

# RetroArch's file name for a label: these characters become "_".
scrub() { LC_ALL=C sed 's/[&*/:`"<>?\\|]/_/g' <<< "$1"; }

# Percent-encode a path segment for a raw.githubusercontent.com URL.
urlencode() {
  local s="$1" out="" c i
  local LC_ALL=C
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      [a-zA-Z0-9.~_-]) out+="$c" ;;
      *) out+="$(printf '%%%02X' "'$c")" ;;
    esac
  done
  printf '%s' "$out"
}

# Names (without .png) of a repository's Named_Snaps, cached for 7 days. Two GitHub API calls:
# the root folder, then the Named_Snaps folder (the whole tree would be too large).
snap_index() {
  local repo="$1" cache="$index_dir/$1.txt" tmp sha
  if [[ -f "$cache" && -n "$(find "$cache" -mtime -7 2>/dev/null)" ]]; then cat "$cache"; return 0; fi
  tmp="$(mktemp -d)"
  if curl -fsSL --retry 2 -o "$tmp/root.json" "https://api.github.com/repos/libretro-thumbnails/$repo/git/trees/master" \
     && sha="$(plutil -extract tree xml1 -o - "$tmp/root.json" \
               | awk '/<string>Named_Snaps<\/string>/ { f = 1 } f && /<key>sha<\/key>/ { getline; gsub(/.*<string>|<\/string>.*/, ""); print; exit }')" \
     && [[ -n "$sha" ]] \
     && curl -fsSL --retry 2 -o "$tmp/snaps.json" "https://api.github.com/repos/libretro-thumbnails/$repo/git/trees/$sha"; then
    plutil -extract tree xml1 -o - "$tmp/snaps.json" \
      | awk '/<key>path<\/key>/ { getline; sub(/^[ \t]*<string>/, ""); sub(/<\/string>[ \t]*$/, "")
             gsub(/&lt;/, "<"); gsub(/&gt;/, ">"); gsub(/&quot;/, "\""); gsub(/&apos;/, "\047"); gsub(/&amp;/, "\\&")
             if (sub(/\.png$/, "")) print }' > "$cache.tmp" \
      && mv -f "$cache.tmp" "$cache"
  fi
  rm -rf "$tmp"
  # An old index is better than none (for example when GitHub's hourly API limit is reached).
  [[ -f "$cache" ]] && cat "$cache"
}

# For each label (stdin, one per line) print "label TAB source name", or "label TAB" when the
# repository has nothing for it. $1 is the index file.
match_snaps() {
  awk -F'\t' -v regions="USA|US|World|Europe|Euro|Japan|Asia" '
    function scrub(s) { gsub(/[&*\/:`"<>?\\|]/, "_", s); return s }
    function key(s,   b) {
      b = s; sub(/ \(.*$/, "", b); b = tolower(b)
      gsub(/[^a-z0-9]+/, " ", b); gsub(/^ +| +$/, "", b); return b
    }
    function region(s,   r) { return match(s, /\([A-Za-z]+/) ? substr(s, RSTART + 1, RLENGTH - 1) : "" }
    function rank(cand, own,   r, i) {
      if (tolower(cand) ~ /bootleg|hack|phoenix edition|prototype/) return -1
      r = region(cand)
      if (own != "" && r == own) return 0
      for (i = 1; i <= nreg; i++) if (r == reg[i]) return i
      return nreg + 1
    }
    BEGIN { nreg = split(regions, reg, "|") }
    NR == FNR { have[$0] = 1; k = key($0); cands[k] = cands[k] SUBSEP $0; next }
    {
      label = $0; file = scrub(label)
      if (file in have) { print label "\t" file; next }
      best = ""; bestr = 1e9
      n = split(substr(cands[key(file)], 2), c, SUBSEP)
      for (i = 1; i <= n; i++) {
        r = rank(c[i], region(file)); if (r < 0) continue
        if (r < bestr || (r == bestr && length(c[i]) < length(best))) { best = c[i]; bestr = r }
      }
      print label "\t" best
    }' "$1" -
}

# Stretch an image to its screen shape, changing one side only.
#   arcade: 4:3, or 3:4 when the image is taller than wide (vertical games)
#   console: the system aspect from systems.tsv (4:3 or 3:2)
fit_shape() {
  local file="$1" aspect="$2" w h tw th
  w="$(sips -g pixelWidth "$file" 2>/dev/null | awk '/pixelWidth/ {print $2}')"
  h="$(sips -g pixelHeight "$file" 2>/dev/null | awk '/pixelHeight/ {print $2}')"
  [[ -n "$w" && -n "$h" ]] || return 1
  case "$aspect" in
    3:2) tw=$w; th=$((w * 2 / 3)) ;;
    *)   if ((h > w)); then th=$h; tw=$((h * 3 / 4)); else tw=$w; th=$((w * 3 / 4)); fi ;;
  esac
  ((tw == w && th == h)) || sips -z "$th" "$tw" "$file" >/dev/null 2>&1
}

total_new=0; total_have=0; total_missing=0
keep_dbs=()

# Systems in systems.tsv order, ARCADE (MAME) first.
while IFS=$'\t' read -r system _core _core_name database aspect _ext _shader; do
  lpl="$playlist_dir/$database.lpl"
  [[ -f "$lpl" ]] || continue
  keep_dbs+=("$database")
  repo="${database// /_}"
  dest="$thumbs_dir/$database/Named_Snaps"
  mkdir -p "$dest"

  count="$(plutil -extract items raw -o - "$lpl" 2>/dev/null || echo 0)"
  labels="$(for ((i = 0; i < count; i++)); do plutil -extract "items.$i.label" raw -o - "$lpl"; done)"
  [[ -n "$labels" ]] || continue

  index="$(mktemp)"
  snap_index "$repo" > "$index" || true
  if [[ ! -s "$index" ]]; then
    rm -f "$index"
    summary_missing "Screenshots: could not list the $repo repository on GitHub; run install.sh again later"
    continue
  fi

  new=0; have=0; missing=0
  wanted="$(mktemp)"
  while IFS=$'\t' read -r label source; do
    file="$(scrub "$label").png"
    echo "$file" >> "$wanted"
    if [[ -f "$dest/$file" ]]; then have=$((have + 1)); continue; fi
    if [[ -z "$source" ]]; then
      summary_missing "Screenshot: none for \"$label\" ($system)"
      missing=$((missing + 1)); continue
    fi
    url="https://raw.githubusercontent.com/libretro-thumbnails/$repo/master/Named_Snaps/$(urlencode "$source.png")"
    if download "$url" "$dest/$file.part" && [[ "$(head -c 4 "$dest/$file.part" | od -An -c | tr -d ' ')" == '211PNG' ]]; then
      fit_shape "$dest/$file.part" "$aspect" || true
      mv -f "$dest/$file.part" "$dest/$file"
      [[ "$source" == "$(scrub "$label")" ]] || info "$label: screenshot of \"$source\""
      new=$((new + 1))
    else
      rm -f "$dest/$file.part"
      summary_missing "Screenshot: download failed for \"$label\" ($system)"
      missing=$((missing + 1))
    fi
  done < <(match_snaps "$index" <<< "$labels")
  rm -f "$index"

  # Screenshots of games that are no longer in the playlist.
  find "$dest" -maxdepth 1 -type f -name '*.png' | while IFS= read -r f; do
    grep -qxF "$(basename "$f")" "$wanted" || rm -f "$f"
  done
  rm -f "$wanted"

  ok "$system: $((have + new)) screenshots ($new new), $missing missing"
  total_new=$((total_new + new)); total_have=$((total_have + have)); total_missing=$((total_missing + missing))
done < <(systems_rows | awk -F'\t' '$1 == "ARCADE"'; systems_rows | awk -F'\t' '$1 != "ARCADE"')

# Folders of systems that no longer have a playlist.
for d in "$thumbs_dir"/*/; do
  [[ -d "$d" ]] || continue
  name="$(basename "$d")"
  keep=0; for k in "${keep_dbs[@]+"${keep_dbs[@]}"}"; do [[ "$k" == "$name" ]] && keep=1; done
  [[ $keep -eq 1 ]] || rm -rf "$d"
done

summary_ok "Screenshots: $((total_have + total_new)) games ($total_new downloaded now), $total_missing without one"
