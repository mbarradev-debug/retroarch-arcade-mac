#!/usr/bin/env bash
# Smoke test: open every game in the playlists, one by one, and report which ones start.
#
#   tools/smoke-test.sh                 every playlist
#   tools/smoke-test.sh ARCADE SNES     only these systems (folder names under ~/ROMs)
#   SMOKE_FRAMES=300 tools/smoke-test.sh  run each game for 300 frames instead of 180 (~3 s)
#
# Each game runs in a small muted window, without shaders, for a few seconds, and RetroArch
# quits by itself (--max-frames). Nothing to press. The resolution is never changed: this
# does not go through Arcade.app.
#
# A game "starts" when RetroArch logs that the content ran. Otherwise the report gives the
# reason from RetroArch's log and the core's output. For MAME 2010 games that fail, it also
# checks the zips against MAME 2010's (0.139) own ROM list and names exactly what is missing:
# the parent set of a clone, the BIOS (such as neogeo.zip), a file missing inside a zip, or
# a file with the wrong CRC.
#
# Reads ~/ROMs only. Writes the report to ~/RetroArch-Library/logs/smoke-test-<date>.txt.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$REPO"
export REPO_DIR
# shellcheck source=../lib/common.sh
source "$REPO/lib/common.sh"

RA_BIN="$RA_APP/Contents/MacOS/RetroArch"
FRAMES="${SMOKE_FRAMES:-180}"
TIMEOUT=90                                   # seconds before a game counts as hung
PLAYLISTS="${SMOKE_PLAYLISTS:-$LIBRARY_DIR/playlists}"   # override for tests
GAMES_TSV="$REPO/config/mame2010/games.tsv"
MAME_COMMIT="5e054957d18c0606b98002c5599dcbd00e1b14e5"
MAME_XML_SHA256="20eb4b0a9404cc2b0df6489d0370e215ec5f3d255c1321f7037df899dfdeec36"
MAME_XML_CACHE="$REPO/build/mame2010-${MAME_COMMIT:0:7}.xml"   # build/ is not in git

[[ -x "$RA_BIN" ]] || die "RetroArch is not installed. Run install.sh first."
retroarch_running && die "Quit RetroArch first: the test opens it once per game."
[[ -d "$PLAYLISTS" ]] || die "No playlists in $PLAYLISTS. Run install.sh first."

WORK="$(mktemp -d -t retroarch-smoke)"
trap 'rm -rf "$WORK"' EXIT
REPORT="$LOG_DIR/smoke-test-$(date +%Y%m%d-%H%M%S).txt"
mkdir -p "$LOG_DIR"

# Settings for the test only, appended on top of the normal config (nothing is saved).
cat > "$WORK/smoke.cfg" <<EOF
video_fullscreen = "false"
video_window_save_positions = "false"
video_windowed_position_width = "640"
video_windowed_position_height = "480"
video_shader_enable = "false"
audio_mute_enable = "true"
savestate_auto_load = "false"
savestate_auto_save = "false"
config_save_on_exit = "false"
pause_nonactive = "false"
EOF

# --- MAME 2010 audit -------------------------------------------------------------------------

# Path of MAME 2010's game list; downloaded once (43 MB) into build/.
mame_xml() {
  local local_xml="$REPO/build/mame2010-libretro/metadata/mame2010.xml"
  if [[ -f "$local_xml" ]]; then echo "$local_xml"; return; fi
  if [[ ! -f "$MAME_XML_CACHE" ]]; then
    mkdir -p "$(dirname "$MAME_XML_CACHE")"
    info "Downloading MAME 2010's ROM list (43 MB, once)..." >&2
    download "https://raw.githubusercontent.com/libretro/mame2010-libretro/$MAME_COMMIT/metadata/mame2010.xml" \
      "$MAME_XML_CACHE" || { warn "Could not download mame2010.xml" >&2; return 1; }
  fi
  if [[ "$(sha256_of "$MAME_XML_CACHE")" != "$MAME_XML_SHA256" ]]; then
    rm -f "$MAME_XML_CACHE"; warn "mame2010.xml checksum mismatch" >&2; return 1
  fi
  echo "$MAME_XML_CACHE"
}

# The set, its parent, the parent's BIOS...: one name per line, following romof.
mame_chain() {
  awk -F'\t' -v s="$1" '
    !/^#/ { romof[$1] = $5; known[$1] = 1 }
    END { n = 0; while (s != "" && n < 5) { print s; s = romof[s]; n++ } }' "$GAMES_TSV"
}

# ROMs of the given sets from the XML: "set TAB rom name TAB crc TAB merge" and
# "set TAB DISK TAB name" lines. One pass over the XML for every set at once.
mame_roms() {
  local xml="$1"; shift
  awk -v want="$*" '
    function attr(s, k) { return match(s, " " k "=\"[^\"]*\"") ? substr(s, RSTART + length(k) + 3, RLENGTH - length(k) - 4) : "" }
    BEGIN { n = split(want, w, " "); for (i = 1; i <= n; i++) wanted[w[i]] = 1 }
    /^\t<game / { cur = attr($0, "name"); keep = (cur in wanted); next }
    /^\t<\/game>/ { keep = 0; next }
    keep && /^\t\t<rom / {
      if (attr($0, "status") == "nodump" || attr($0, "crc") == "") next
      print cur "\t" attr($0, "name") "\t" attr($0, "crc") "\t" attr($0, "merge") }
    keep && /^\t\t<disk / && attr($0, "status") != "nodump" { print cur "\tDISK\t" attr($0, "name") }
  ' "$xml"
}

# Contents of a zip as "crc TAB file name" lines (empty when the zip is absent).
zip_crcs() {
  [[ -f "$1" ]] || return 0
  unzip -v "$1" 2>/dev/null | awk 'NF >= 8 && $7 ~ /^[0-9a-f]{8}$/ {
    name = substr($0, index($0, " " $7 " ") + 10); sub(/^ +/, "", name); print $7 "\t" name }'
}

# Explain why a MAME set cannot run. Prints "- reason" lines and adds needed zips to
# $WORK/need-zip (absent zips) and $WORK/fix-zip (zips to replace).
mame_audit() {
  local set="$1" folder="$2" xml="$3" chain=() s
  while IFS= read -r s; do chain+=("$s"); done < <(mame_chain "$set")
  if [[ ${#chain[@]} -eq 0 ]]; then
    echo "- $set.zip is not a MAME 2010 (0.139) set"
    return
  fi
  : > "$WORK/have"
  local present=""
  for s in "${chain[@]}"; do
    [[ -f "$folder/$s.zip" ]] && present+="$s "
    zip_crcs "$folder/$s.zip" | awk -v z="$s" -F'\t' '{ print z "\t" $1 "\t" $2 }' >> "$WORK/have"
  done
  mame_roms "$xml" "${chain[@]}" > "$WORK/roms"

  awk -F'\t' -v set="$set" -v chain="${chain[*]}" -v present_list="$present" -v games="$GAMES_TSV" \
      -v need="$WORK/need-zip" -v fix="$WORK/fix-zip" '
    BEGIN {
      n = split(chain, c, " ")
      for (i = 1; i <= n; i++) depth[c[i]] = i
      m = split(present_list, p, " "); for (i = 1; i <= m; i++) present[p[i]] = 1
      while ((getline line < games) > 0) { split(line, f, "\t"); bios[f[1]] = f[3]; clone[f[1]] = f[4] }
    }
    FILENAME == ARGV[1] { havecrc[$2] = $1; havename[$1 SUBSEP $3] = $2; if ($1 == set) own[$2] = $3; next }
    $2 == "DISK" { if ($1 == set) disks[$3] = 1; next }
    { owner_depth = depth[$1]
      if (!($3 in deepest) || owner_depth > depth[deepest[$3]]) deepest[$3] = $1
      known[$3] = 1
      if ($1 == set) { roms[$3] = $2 } }
    function role(z) { return z == set ? "" : (bios[z] == "yes" ? " (BIOS)" : " (parent set)") }
    END {
      for (crc in roms) {
        if (crc in havecrc) continue
        owner = deepest[crc]; file = roms[crc]
        bad = ""
        for (i = 1; i <= n; i++) if ((c[i] SUBSEP file) in havename) { bad = c[i]; got = havename[c[i] SUBSEP file] }
        if (bad != "") {
          printf "- %s.zip: %s has CRC %s, MAME 2010 expects %s\n", bad, file, got, crc; reported++
          print bad ".zip" >> fix
        } else if (!(owner in present)) {
          missing_zip[owner]++
        } else {
          printf "- %s.zip%s is missing %s (CRC %s)\n", owner, role(owner), file, crc; reported++
          print owner ".zip" >> fix
        }
      }
      for (z in missing_zip) {
        printf "- needs %s.zip%s: %d of the files the game uses are in it\n", z, role(z), missing_zip[z]
        print z ".zip" >> need; problems++
      }
      for (d in disks) { printf "- needs the CHD disk %s/%s.chd\n", set, d; problems++ }
      for (crc in own) if (!(crc in known)) foreign++
      if (foreign && (problems || reported))
        printf "- %d files in %s.zip are not in MAME 2010'"'"'s set: the zip is probably from another MAME version\n", foreign, set
      if (!problems && !reported) print "- every ROM is there with the right CRC: the failure is not a missing file"
    }' "$WORK/have" "$WORK/roms"
}

# --- run -------------------------------------------------------------------------------------

# Systems chosen on the command line become database names, to pick playlists.
want_db=()
for s in "$@"; do
  db="$(systems_get "$s" database)"
  [[ -n "$db" ]] || die "Unknown system: $s (see config/systems.tsv)"
  want_db+=("$db")
done

declare -a ok_list=() warn_list=() fail_list=()
: > "$WORK/need-zip"; : > "$WORK/fix-zip"; : > "$WORK/details"
mame_xml_path=""

shopt -s nullglob
for lpl in "$PLAYLISTS"/*.lpl; do
  db="$(basename "$lpl" .lpl)"
  if [[ ${#want_db[@]} -gt 0 ]]; then
    match=0; for w in "${want_db[@]}"; do [[ "$w" == "$db" ]] && match=1; done
    [[ $match -eq 1 ]] || continue
  fi
  count="$(plutil -extract items raw -o - "$lpl" 2>/dev/null || echo 0)"
  section "$db ($count games)"
  default_core="$(plutil -extract default_core_path raw -o - "$lpl" 2>/dev/null || true)"

  for ((i = 0; i < count; i++)); do
    path="$(plutil -extract "items.$i.path" raw -o - "$lpl")"
    label="$(plutil -extract "items.$i.label" raw -o - "$lpl" 2>/dev/null || basename "$path")"
    core="$(plutil -extract "items.$i.core_path" raw -o - "$lpl" 2>/dev/null || true)"
    [[ -n "$core" && "$core" != "DETECT" ]] || core="$default_core"

    run="$WORK/run"; rm -rf "$run"; mkdir -p "$run/log"
    printf 'log_dir = "%s"\n' "$run/log" | cat "$WORK/smoke.cfg" - > "$run/smoke.cfg"

    if [[ ! -f "$path" ]]; then
      reason="file not found: $path"
    elif [[ ! -f "$core" ]]; then
      reason="core not found: $core"
    else
      "$RA_BIN" -L "$core" "$path" --appendconfig="$run/smoke.cfg" --max-frames="$FRAMES" \
        > "$run/out.txt" 2>&1 &
      pid=$!
      ( sleep "$TIMEOUT"; kill "$pid" 2>/dev/null ) &
      watchdog=$!
      rc=0; wait "$pid" || rc=$?
      kill "$watchdog" 2>/dev/null || true; wait "$watchdog" 2>/dev/null || true

      log="$run/log/retroarch.log"; [[ -f "$log" ]] || log="$run/out.txt"
      reason=""
      if grep -q '\[Runtime\] Content ran' "$log" "$run/out.txt" 2>/dev/null \
         && ! grep -q '\[ERROR\] \[Content\]' "$log"; then
        reason=""
      elif [[ $rc -ge 128 ]]; then
        reason="RetroArch stopped (signal $((rc - 128)): crash or hung for ${TIMEOUT}s)"
      else
        # The core's own message first (MAME prints missing ROMs to stdout), then RetroArch's.
        reason="$( { grep -hE 'NOT FOUND|WRONG CHECKSUMS|INCORRECT LENGTH|ERROR: ' "$run/out.txt" 2>/dev/null | grep -v 'Ignoring MAME exception' | head -n 6
                     grep -hE '^\[(libretro )?ERROR\]' "$log" 2>/dev/null | grep -viE 'audio|audio driver|controlador de audio' | head -n 3; } \
                   | sed 's/^/  /' )"
        [[ -n "$reason" ]] || reason="  did not start (no error in the log; see $REPORT)"
      fi
    fi

    # MAME 2010: check every set against MAME's ROM list, even when it starts. MAME runs some
    # games with a bad file (for example a sound ROM), so a wrong CRC would go unnoticed.
    audit=""
    if [[ "$(basename "$core")" == mame2010_libretro.dylib && -f "$path" ]]; then
      [[ -n "$mame_xml_path" ]] || mame_xml_path="$(mame_xml || true)"
      if [[ -n "$mame_xml_path" ]]; then
        audit="$(mame_audit "$(basename "$path" .zip)" "$(dirname "$path")" "$mame_xml_path")"
      fi
    fi
    audit_problem="$(grep -v 'every ROM is there' <<< "$audit" | grep '^- ' || true)"

    if [[ -z "$reason" && -z "$audit_problem" ]]; then
      ok "$label"
      ok_list+=("$db | $label")
    elif [[ -z "$reason" ]]; then
      warn "$label (starts, but some files are wrong)"
      warn_list+=("$db | $label")
      { printf '\n%s (%s)\n  Starts, but MAME 2010 (0.139) check:\n' "$label" "$path"
        sed 's/^/  /' <<< "$audit"; } >> "$WORK/details"
    else
      warn "$label"
      fail_list+=("$db | $label")
      {
        printf '\n%s (%s)\n' "$label" "$path"
        printf '%s\n' "$reason"
        if [[ -n "$audit" ]]; then
          echo "  MAME 2010 (0.139) check:"
          sed 's/^/  /' <<< "$audit"
        fi
      } >> "$WORK/details"
    fi
  done
done
shopt -u nullglob

# --- summary ---------------------------------------------------------------------------------
{
  printf 'Smoke test %s (%s frames per game)\n' "$(date '+%Y-%m-%d %H:%M')" "$FRAMES"
  printf '\nStart OK: %d\n' "${#ok_list[@]}"
  for g in "${ok_list[@]+"${ok_list[@]}"}"; do printf '  ✓ %s\n' "$g"; done
  if [[ ${#warn_list[@]} -gt 0 ]]; then
    printf '\nStart, but with wrong files: %d\n' "${#warn_list[@]}"
    for g in "${warn_list[@]}"; do printf '  ~ %s\n' "$g"; done
  fi
  printf '\nFail: %d\n' "${#fail_list[@]}"
  for g in "${fail_list[@]+"${fail_list[@]}"}"; do printf '  ✗ %s\n' "$g"; done
  if [[ -s "$WORK/details" ]]; then
    printf '\nDetails\n'; cat "$WORK/details"
  fi
  if [[ -s "$WORK/need-zip" || -s "$WORK/fix-zip" ]]; then
    printf '\nZips to get (copy them to the same folder as the game)\n'
    sort -u "$WORK/need-zip" | sed 's/^/  + /'
    sort -u "$WORK/fix-zip" | sed 's/^/  ~ replace (missing or bad files): /'
  fi
} > "$REPORT"

section "Summary"
cat "$REPORT"
printf '\nReport: %s\n' "$REPORT"
[[ ${#fail_list[@]} -eq 0 ]]
