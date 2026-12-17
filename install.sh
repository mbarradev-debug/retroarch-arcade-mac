#!/bin/bash
# install.sh: install and configure RetroArch on this Mac in one run.
#
# Asks for the sudo password once, then never asks anything else. Safe to run again:
# every step either brings the machine to the same state or does nothing.
# Never deletes or changes anything inside ~/ROMs.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export REPO_DIR
# shellcheck source=lib/common.sh
source "$REPO_DIR/lib/common.sh"

[[ "$(uname -s)" == "Darwin" ]] || die "This script only runs on macOS."
[[ "$(uname -m)" == "arm64" ]] || die "This script targets Apple Silicon (arm64)."
[[ $EUID -ne 0 ]] || die "Run it as your normal user, not with sudo: it asks for the password itself."

start_log
sudo_once

# Steps run in file-name order. Each one is a plain bash file sourced in a subshell,
# so a failing step stops the install with its name in the log.
shopt -s nullglob
steps=("$REPO_DIR"/steps/[0-9][0-9]-*.sh)
shopt -u nullglob
[[ ${#steps[@]} -gt 0 ]] || warn "No steps found in steps/."

for step in "${steps[@]+"${steps[@]}"}"; do
  name="$(basename "$step" .sh)"
  section "$name"
  # shellcheck disable=SC1090
  ( source "$step" ) || die "Step $name failed. See $LOG_FILE"
done

print_summary
