# Step 30: install one libretro core per system (column "core" of config/systems.tsv).
#
# Cores live in ~/RetroArch-Library/cores and survive clean runs: installed cores are kept,
# so a second run downloads nothing.
#
# Console cores come from this repository's GitHub Release "cores-2026-12-17" (config/cores.tsv
# holds their SHA-256), so a reinstall gets exactly the same builds. The buildbot only serves
# nightly builds that change every day. RA_UPDATE_CORES=1 ./install.sh installs the buildbot's
# latest nightly builds instead.
#
# mame2010 comes from this repository's GitHub Release, not from the buildbot: the buildbot
# build crashes in CPS1/CPS2 games and on quit, and Neo Geo games click on start (see
# tools/build-mame2010.sh). The asset is built once with tools/build-mame2010.sh, so
# install.sh never needs a compiler.
# shellcheck shell=bash

BUILDBOT_CORES_URL="https://buildbot.libretro.com/nightly/apple/osx/arm64/latest"
MAME2010_ASSET="mame2010_libretro-5e05495-patched-arm64.dylib.zip"
MAME2010_SHA256="068bfc83b1bfd0af4a3735cc35d450c8796937284ab755ad759570a482b17215"
MAME2010_URL="https://github.com/mbarradev-debug/retroarch-arcade-mac/releases/download/mame2010-5e05495-patched-r2/${MAME2010_ASSET}"

PINNED_CORES_URL="https://github.com/mbarradev-debug/retroarch-arcade-mac/releases/download/cores-2026-12-17"
PINNED_TSV="$REPO_DIR/config/cores.tsv"

CORES_DIR="$LIBRARY_DIR/cores"
LOCK="$CORES_DIR/cores.lock"   # core<TAB>source<TAB>sha256 of the installed dylib
mkdir -p "$CORES_DIR"
touch "$LOCK"

lock_get() { awk -F'\t' -v c="$1" -v col="$2" '$1==c {print $col}' "$LOCK"; }
lock_set() {
  local tmp; tmp="$(mktemp)"
  awk -F'\t' -v c="$1" '$1!=c' "$LOCK" > "$tmp"
  printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$tmp"
  mv "$tmp" "$LOCK"
}

# True when the core file is the one the lock file recorded from that source.
core_is_current() {
  local core="$1" source="$2" dylib="$CORES_DIR/${1}_libretro.dylib"
  [[ -f "$dylib" ]] || return 1
  [[ "$(lock_get "$core" 2)" == "$source" ]] || return 1
  [[ "$(lock_get "$core" 3)" == "$(sha256_of "$dylib")" ]]
}

# Download a zipped core, check it, and move it into place.
install_core_zip() {
  local core="$1" url="$2" source="$3" expected_sha="${4:-}" work zip dylib
  work="$(mktemp -d -t "core-$core")"
  zip="$work/core.zip"
  download "$url" "$zip" || { rm -rf "$work"; die "Download failed: $url"; }
  if [[ -n "$expected_sha" && "$(sha256_of "$zip")" != "$expected_sha" ]]; then
    rm -rf "$work"; die "$core: checksum mismatch for $url"
  fi
  unzip -oq "$zip" -d "$work" || { rm -rf "$work"; die "$core: the download is not a valid zip"; }
  dylib="$work/${core}_libretro.dylib"
  [[ -f "$dylib" ]] || { rm -rf "$work"; die "$core: ${core}_libretro.dylib not found in $url"; }
  has_arm64 "$dylib" || { rm -rf "$work"; die "$core: not an arm64 core ($(file -b "$dylib" 2>/dev/null))"; }
  mv -f "$dylib" "$CORES_DIR/${core}_libretro.dylib"
  rm -rf "$work"
  lock_set "$core" "$source" "$(sha256_of "$CORES_DIR/${core}_libretro.dylib")"
}

# Unique cores in systems.tsv order. ${cores[*]-}: macOS's bash 3.2 treats an empty array as
# unset under set -u.
cores=()
while IFS= read -r core; do
  [[ " ${cores[*]-} " == *" $core "* ]] || cores+=("$core")
done < <(systems_rows | cut -f2)

for core in "${cores[@]}"; do
  if [[ "$core" == "mame2010" ]]; then
    source="release:${MAME2010_SHA256}"
    if core_is_current "$core" "$source"; then
      ok "$core: patched build already installed"
    else
      info "Downloading $core (patched build from this repository's release)..."
      install_core_zip "$core" "$MAME2010_URL" "$source" "$MAME2010_SHA256"
      ok "$core: patched build installed"
    fi
  else
    pinned_sha="$(awk -F'\t' -v c="$core" '!/^#/ && $1 == c {print $2}' "$PINNED_TSV")"
    if [[ "${RA_UPDATE_CORES:-0}" == "1" || -z "$pinned_sha" ]]; then
      source="buildbot"
      if [[ "${RA_UPDATE_CORES:-0}" != "1" ]] && core_is_current "$core" "$source"; then
        ok "$core: already installed (buildbot)"
      else
        info "Downloading $core from the libretro buildbot (latest nightly)..."
        install_core_zip "$core" "$BUILDBOT_CORES_URL/${core}_libretro.dylib.zip" "$source"
        ok "$core: installed (buildbot nightly)"
      fi
      continue
    fi
    source="release:$pinned_sha"
    if core_is_current "$core" "$source"; then
      ok "$core: pinned build already installed"
    else
      info "Downloading $core (pinned build from this repository's release)..."
      install_core_zip "$core" "$PINNED_CORES_URL/${core}_libretro.dylib.zip" "$source" "$pinned_sha"
      ok "$core: pinned build installed"
    fi
  fi
done

# Remove cores this setup does not use (for example arcade cores other than mame2010).
shopt -s nullglob
for dylib in "$CORES_DIR"/*_libretro.dylib; do
  core="$(basename "$dylib" _libretro.dylib)"
  if [[ " ${cores[*]} " != *" $core "* ]]; then
    rm -f "$dylib"
    awk -F'\t' -v c="$core" '$1!=c' "$LOCK" > "$LOCK.tmp" && mv "$LOCK.tmp" "$LOCK"
    info "removed unused core $core"
  fi
done
shopt -u nullglob

summary_ok "Cores: ${cores[*]}"
