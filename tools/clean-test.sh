#!/bin/bash
# Clean-install test, run inside a NEW macOS user account (the closest thing to a format).
#
# Downloads the repository like the README says (no git), then:
#   1. install.sh with an empty ~/ROMs: must finish, create the system folders and warn
#      that games and BIOS are missing.
#   2. copies the games and BIOS staged in $STAGE (copies only), runs install.sh again,
#      opens Arcade.app once, and runs tools/verify.sh and tools/smoke-test.sh.
# Every output goes to $STAGE/results so it can be read from the owner's account.
#
#   bash /Users/Shared/retroarch-test/clean-test.sh [branch]
set -uo pipefail

STAGE="/Users/Shared/retroarch-test"
BRANCH="${1:-main}"
OUT="$STAGE/results"
mkdir -p "$OUT"
log() { printf '\n=== %s ===\n' "$*" | tee -a "$OUT/steps.txt"; }

[[ "$HOME" != "/Users/mbarra" ]] || { echo "Run this in the test account, not in the owner's account." >&2; exit 1; }
[[ ! -e "$HOME/ROMs" && ! -e "$HOME/RetroArch-Library" ]] || { echo "This account is not clean (~/ROMs or ~/RetroArch-Library exists)." >&2; exit 1; }
grep -qx admin <<< "$(id -Gn | tr ' ' '\n')" || { echo "$(id -un) is not an administrator: install.sh needs one. Create the test account as Administrator." >&2; exit 1; }

log "Download the repository ($BRANCH) without git"
cd "$HOME/Downloads" || exit 1
curl -fL "https://github.com/mbarradev-debug/retroarch-arcade-mac/archive/refs/heads/$BRANCH.zip" -o retroarch-arcade-mac.zip || exit 1
rm -rf "retroarch-arcade-mac-${BRANCH//\//-}" && unzip -q -o retroarch-arcade-mac.zip || exit 1
REPO="$HOME/Downloads/retroarch-arcade-mac-${BRANCH//\//-}"
cd "$REPO" || exit 1
command -v git brew python3 gh 2>/dev/null | tee "$OUT/tools-on-path.txt"

log "Phase 1: install.sh with an empty ~/ROMs (it asks for this account's password once)"
./install.sh 2>&1 | tee "$OUT/install-1.txt"; echo "exit=${PIPESTATUS[0]}" | tee -a "$OUT/steps.txt"
ls -1 "$HOME/ROMs" | tee "$OUT/rom-folders.txt"

log "Phase 2: copy the staged games and BIOS (copies only)"
cp -R "$STAGE/ROMs/." "$HOME/ROMs/"
[[ -d "$STAGE/system" ]] && cp -R "$STAGE/system/." "$HOME/RetroArch-Library/system/"
(cd "$HOME/ROMs" && find . -type f ! -name .DS_Store | wc -l) | tee -a "$OUT/steps.txt"

log "install.sh again"
./install.sh 2>&1 | tee "$OUT/install-2.txt"; echo "exit=${PIPESTATUS[0]}" | tee -a "$OUT/steps.txt"

log "Open Arcade.app once (native resolution), then quit"
open -a /Applications/Arcade.app; sleep 12
# Quit normally; if RetroArch does not answer the Apple Event within 10 seconds (no
# Automation permission yet, or a VM), stop it so smoke-test.sh can open it per game.
osascript -e 'with timeout of 10 seconds' -e 'tell application "RetroArch" to quit' -e 'end timeout' >/dev/null 2>&1; sleep 4
pkill -x RetroArch 2>/dev/null; pkill -x Arcade 2>/dev/null; sleep 2

log "tools/verify.sh"
tools/verify.sh 2>&1 | tee "$OUT/verify.txt"; echo "exit=${PIPESTATUS[0]}" | tee -a "$OUT/steps.txt"

log "tools/smoke-test.sh"
tools/smoke-test.sh 2>&1 | tee "$OUT/smoke-test.txt"; echo "exit=${PIPESTATUS[0]}" | tee -a "$OUT/steps.txt"

log "Done. Results in $OUT. Log out of this account."
