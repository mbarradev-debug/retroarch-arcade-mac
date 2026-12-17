# Shared helpers for install.sh and its steps. Sourced, never run directly.
# shellcheck shell=bash

# --- fixed paths ---------------------------------------------------------------------------
ROMS_DIR="$HOME/ROMs"
LIBRARY_DIR="$HOME/RetroArch-Library"
RA_APP="/Applications/RetroArch.app"
RA_SUPPORT_DIR="$HOME/Library/Application Support/RetroArch"
SYSTEMS_TSV="$REPO_DIR/config/systems.tsv"
LOG_DIR="$LIBRARY_DIR/logs"
SUMMARY_FILE="${SUMMARY_FILE:-}"
export ROMS_DIR LIBRARY_DIR RA_APP RA_SUPPORT_DIR SYSTEMS_TSV LOG_DIR

# --- output ------------------------------------------------------------------------------------
if [[ -t 1 ]]; then
  C_BOLD=$'\033[1m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'; C_RESET=$'\033[0m'
else
  C_BOLD=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_RESET=""
fi

section() { printf '\n%s==> %s%s\n' "$C_BOLD" "$1" "$C_RESET"; }
info()    { printf '    %s\n' "$*"; }
ok()      { printf '    %s✓%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()    { printf '    %s!%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
die()     { printf '%sError:%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

# --- summary -----------------------------------------------------------------------------------
# Steps add lines with summary_ok / summary_missing; install.sh prints them at the end.
summary_ok()      { [[ -n "$SUMMARY_FILE" ]] && printf 'OK\t%s\n' "$*" >> "$SUMMARY_FILE"; ok "$*"; }
summary_missing() { [[ -n "$SUMMARY_FILE" ]] && printf 'MISSING\t%s\n' "$*" >> "$SUMMARY_FILE"; warn "$*"; }

print_summary() {
  section "Summary"
  if [[ -z "$SUMMARY_FILE" || ! -s "$SUMMARY_FILE" ]]; then
    info "Nothing to report."
  else
    printf '%sInstalled%s\n' "$C_BOLD" "$C_RESET"
    awk -F'\t' '$1=="OK" {print "  ✓ " $2}' "$SUMMARY_FILE"
    if grep -q '^MISSING' "$SUMMARY_FILE"; then
      printf '%sMissing or pending%s\n' "$C_BOLD" "$C_RESET"
      awk -F'\t' '$1=="MISSING" {print "  ! " $2}' "$SUMMARY_FILE"
    fi
  fi
  printf '\nTo check that every game starts: tools/smoke-test.sh\n'
  printf 'Log: %s\n' "$LOG_FILE"
}

# --- log ---------------------------------------------------------------------------------------
# Everything printed from here on also goes to a dated log in ~/RetroArch-Library/logs.
start_log() {
  mkdir -p "$LOG_DIR"
  # Keep the 10 most recent install logs.
  find "$LOG_DIR" -maxdepth 1 -name 'install-*.log' -print0 2>/dev/null \
    | xargs -0 ls -1t 2>/dev/null | tail -n +10 | while IFS= read -r old; do rm -f "$old"; done
  LOG_FILE="$LOG_DIR/install-$(date +%Y%m%d-%H%M%S).log"
  SUMMARY_FILE="$(mktemp -t retroarch-install-summary)"
  export LOG_FILE SUMMARY_FILE
  exec > >(tee -a "$LOG_FILE") 2>&1
  info "Log: $LOG_FILE"
}

# --- sudo --------------------------------------------------------------------------------------
# Ask for the password once and keep the ticket alive until install.sh exits.
# RA_INSTALL_NO_SUDO=1 skips the prompt (for unattended test runs); as_root then fails loudly.
sudo_once() {
  section "Administrator password (asked once)"
  SUDO_KEEPALIVE_PID=""
  trap '[[ -n "$SUDO_KEEPALIVE_PID" ]] && kill "$SUDO_KEEPALIVE_PID" 2>/dev/null; rm -f "$SUMMARY_FILE"' EXIT
  if [[ "${RA_INSTALL_NO_SUDO:-0}" == "1" ]]; then
    warn "RA_INSTALL_NO_SUDO=1: running without sudo."
    return 0
  fi
  # A Standard account cannot use sudo at all: say so before sudo prints "may not run sudo".
  grep -qx admin <<< "$(id -Gn | tr ' ' '\n')" \
    || die "$(id -un) is not an administrator. Run install.sh from an administrator account, or make this one an administrator in System Settings > Users & Groups."
  sudo -v || die "The administrator password is needed."
  local parent=$$
  ( while kill -0 "$parent" 2>/dev/null; do sudo -n true 2>/dev/null; sleep 30; done ) &
  SUDO_KEEPALIVE_PID=$!
  # Without disown, bash 3.2 prints "Terminated: 15 ( while kill -0 ..." when the EXIT trap
  # stops the loop, as the last line of every install.
  disown "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
  ok "sudo ready"
}

# Run a command as root without prompting (the ticket comes from sudo_once).
as_root() { sudo -n "$@"; }

# --- systems.tsv -------------------------------------------------------------------------------
# Prints the rows of config/systems.tsv without comments or blank lines.
# The header row (first column "system") is skipped too.
systems_rows() { awk -F'\t' '!/^[[:space:]]*(#|$)/ && $1 != "system"' "$SYSTEMS_TSV"; }

# One column of systems.tsv for one system: systems_get SNES core
systems_get() {
  local system="$1" column="$2" idx
  case "$column" in
    system) idx=1 ;; core) idx=2 ;; core_name) idx=3 ;; database) idx=4 ;; aspect) idx=5 ;; extensions) idx=6 ;; shader) idx=7 ;;
    *) die "Unknown systems.tsv column: $column" ;;
  esac
  systems_rows | awk -F'\t' -v s="$system" -v i="$idx" '$1==s {print $i}'
}

systems_list() { systems_rows | cut -f1; }

# --- misc --------------------------------------------------------------------------------------
# Download a URL to a file atomically, retrying on transient errors.
download() {
  local url="$1" dest="$2" tmp
  tmp="$(mktemp "${dest}.XXXXXX")"
  if curl -fsSL --retry 3 --retry-delay 2 -o "$tmp" "$url"; then
    mv -f "$tmp" "$dest"
  else
    rm -f "$tmp"; return 1
  fi
}

sha256_of() { shasum -a 256 "$1" | cut -d' ' -f1; }

# True if a Mach-O file (thin or universal) contains arm64 code. Uses file(1), which ships
# with macOS: lipo is only a stub until the Command Line Tools are installed, and on a fresh
# Mac it fails and opens the dialog to install them.
has_arm64() {
  local desc
  desc="$(file -b "$1" 2>/dev/null)" || return 1
  [[ "$desc" =~ (^|[^[:alnum:]])arm64($|[^[:alnum:]]) ]]
}

retroarch_running() { pgrep -xq RetroArch; }
