#!/usr/bin/env bash
# Build the MAME 2010 core (MAME 0.139) for Apple Silicon with this repo's patches.
#
# Maintainer tool, not part of install.sh: it needs the Xcode Command Line Tools. Its output
# is uploaded once as a GitHub Release asset, and install.sh downloads that asset.
#
#   tools/build-mame2010.sh            build into build/ and write dist/<asset>.zip + .sha256
#
# Why a local build: the buildbot's mame2010 has two crashes, both still open upstream:
#   0001  RetroArch crashed on quit with a game loaded: the global resource pool's destructor
#         ran in exit()/dlclose() and freed machine_config objects that were no longer valid.
#   0002  CPS1/CPS2 games crash in cps_tm_draw_instance with a NULL destination bitmap
#         (libretro/mame2010-libretro#177).
# and one audio fix:
#   0003  Neo Geo games clicked on start: new sound stream buffers were not zeroed, and the first
#         mix clamped one sample of garbage to full scale.
# Pinned commit: 5e05495 is the last upstream commit that compiles on macOS. 6596f32 renamed
# path_default_slash() in the vendored libretro-common without updating retromain.c. The two
# later commits only swap SHA-1 and CHD code; CPS and Neo Geo sets use neither.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMMIT="5e054957d18c0606b98002c5599dcbd00e1b14e5"
UPSTREAM="https://github.com/libretro/mame2010-libretro.git"
SRC="$REPO/build/mame2010-libretro"
DIST="$REPO/dist"
ASSET="mame2010_libretro-${COMMIT:0:7}-patched-arm64.dylib"

command -v clang >/dev/null || { echo "Install the Xcode Command Line Tools: xcode-select --install" >&2; exit 1; }
SDK="$(xcrun --sdk macosx --show-sdk-path)"

if [[ ! -d "$SRC/.git" ]]; then
  git init -q "$SRC"
  git -C "$SRC" remote add origin "$UPSTREAM"
fi
if [[ "$(git -C "$SRC" rev-parse -q --verify HEAD 2>/dev/null || true)" != "$COMMIT" ]]; then
  git -C "$SRC" fetch -q --depth 1 origin "$COMMIT"
  git -C "$SRC" checkout -q -f FETCH_HEAD
fi
git -C "$SRC" reset -q --hard "$COMMIT"
for p in "$REPO"/patches/mame2010/*.patch; do
  git -C "$SRC" apply "$p"
  echo "Applied $(basename "$p")"
done

make -C "$SRC" -f Makefile -j"$(sysctl -n hw.ncpu)" \
  platform=osx arch=arm CROSS_COMPILE=1 \
  LIBRETRO_APPLE_PLATFORM=arm64-apple-macos10.15 LIBRETRO_APPLE_ISYSROOT="$SDK" \
  CC=clang++ CXX=clang++ CC_AS=clang AR=ar NATIVELD=ld LD=ld

OUT="$SRC/mame2010_libretro.dylib"
[[ "$(lipo -archs "$OUT")" == *arm64* ]] || { echo "Built core is not arm64" >&2; exit 1; }

mkdir -p "$DIST"
cp -f "$OUT" "$DIST/mame2010_libretro.dylib"
(cd "$DIST" && rm -f "$ASSET.zip" && zip -q "$ASSET.zip" mame2010_libretro.dylib && rm mame2010_libretro.dylib)
shasum -a 256 "$DIST/$ASSET.zip" | cut -d' ' -f1 > "$DIST/$ASSET.zip.sha256"
echo "Built $DIST/$ASSET.zip"
echo "SHA-256 $(cat "$DIST/$ASSET.zip.sha256")"
