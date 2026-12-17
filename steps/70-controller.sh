# Step 70: install the 8BitDo M30 profile and the controller hotkeys.
#
# RetroArch's mfi driver gives every controller the same name ("mFi Controller"), so the M30
# profile replaces RetroArch's generic mfi profile. Hotkeys live in config/retroarch.cfg:
# Select + Start opens the menu (macOS does not deliver the M30's Heart button to apps).
# shellcheck shell=bash

autoconfig_dir="$RA_SUPPORT_DIR/autoconfig/mfi"
[[ -d "$autoconfig_dir" ]] || die "RetroArch's autoconfig folder is missing (step 40)."
rm -f "$autoconfig_dir/MFi_Controller.cfg"
cp -f "$REPO_DIR/config/autoconfig/8BitDo_M30_2.4G_mfi.cfg" "$autoconfig_dir/"
summary_ok "Controller: 8BitDo M30 2.4G by USB-C (X-input); Select + Start opens the menu"
