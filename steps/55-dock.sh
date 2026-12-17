# Step 55: put Arcade.app in the Dock, and take RetroArch.app out of it.
#
# Games are always opened with Arcade.app (it sets the display to one pixel per panel pixel);
# opening RetroArch.app directly skips that. Only the Dock's app list changes: other items stay
# where they are, and the Dock restarts only when something changed.
# shellcheck shell=bash

launcher_app="/Applications/Arcade.app"
[[ -d "$launcher_app" ]] || die "Arcade.app is missing (step 50)."

pb=/usr/libexec/PlistBuddy
work="$(mktemp -d -t arcade-dock)"
trap 'rm -rf "$work"' EXIT
plist="$work/dock.plist"
defaults export com.apple.dock "$plist"

# Number of items in the Dock's app list (PlistBuddy has no length command).
app_count() {
  local n=0
  while "$pb" -c "Print :persistent-apps:$n:tile-type" "$plist" >/dev/null 2>&1; do n=$((n + 1)); done
  echo "$n"
}

# Edit an export of the Dock's settings. Sets removed/added; returns 1 when nothing changes.
fix_dock_plist() {
  local i url count n has_arcade=0
  removed=0; added=0
  defaults export com.apple.dock "$plist"
  count="$(app_count)"
  # Backwards, so removing an item keeps the remaining indexes valid.
  for ((i = count - 1; i >= 0; i--)); do
    url="$("$pb" -c "Print :persistent-apps:$i:tile-data:file-data:_CFURLString" "$plist" 2>/dev/null || true)"
    case "$url" in
      */Applications/RetroArch.app/|*/Applications/RetroArch.app)
        "$pb" -c "Delete :persistent-apps:$i" "$plist"; removed=1 ;;
      */Applications/Arcade.app/|*/Applications/Arcade.app)
        has_arcade=1 ;;
    esac
  done
  if [[ $has_arcade -eq 0 ]]; then
    "$pb" -c "Print :persistent-apps" "$plist" >/dev/null 2>&1 || "$pb" -c "Add :persistent-apps array" "$plist"
    n="$(app_count)"
    "$pb" -c "Add :persistent-apps:$n dict" \
          -c "Add :persistent-apps:$n:tile-type string file-tile" \
          -c "Add :persistent-apps:$n:tile-data dict" \
          -c "Add :persistent-apps:$n:tile-data:file-label string Arcade" \
          -c "Add :persistent-apps:$n:tile-data:file-data dict" \
          -c "Add :persistent-apps:$n:tile-data:file-data:_CFURLString string file://$launcher_app/" \
          -c "Add :persistent-apps:$n:tile-data:file-data:_CFURLStringType integer 15" \
          "$plist"
    added=1
  fi
  [[ $removed -eq 1 || $added -eq 1 ]]
}

# The Dock can rewrite its settings while it restarts, so check again after each change.
did_add=0; did_remove=0; settled=0
for _ in 1 2 3; do
  if ! fix_dock_plist; then settled=1; break; fi
  [[ $added -eq 1 ]] && did_add=1
  [[ $removed -eq 1 ]] && did_remove=1
  defaults import com.apple.dock "$plist"
  killall Dock 2>/dev/null || true
  sleep 2
done

[[ $settled -eq 1 ]] || warn "The Dock did not keep the change; drag Arcade from Applications to the Dock."
msg="Dock: Arcade.app"
[[ $did_add -eq 1 ]] && msg+=" added" || msg+=" already there"
[[ $did_remove -eq 1 ]] && msg+="; RetroArch.app removed"
summary_ok "$msg (always open Arcade, not RetroArch)"
