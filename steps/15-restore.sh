# Step 15: restore the personal data that tools/uninstall.sh backed up.
#
# Takes the newest folder in ~/RetroArch-Backup without a .restored file and copies its BIOS
# (system/), saves, states, screenshots and backup/ into ~/RetroArch-Library, never overwriting
# a file that is already there. Then it marks the backup as restored, so a file you delete
# later does not come back on the next run. The backup itself is never deleted.
# Runs before the steps that write MAME's controller files into saves/, so those stay current.
# shellcheck shell=bash

backup_root="$HOME/RetroArch-Backup"
[[ -d "$backup_root" ]] || { info "No backup to restore."; return 0; }

backup=""
while IFS= read -r d; do
  [[ -f "$d/.restored" ]] || { backup="$d"; break; }
done < <(find "$backup_root" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*-[0-9]*' | sort -r)
[[ -n "$backup" ]] || { info "No backup to restore (the ones in ~/RetroArch-Backup are restored already)."; return 0; }

restored=0; skipped=0
for item in system saves states screenshots backup; do
  [[ -d "$backup/$item" ]] || continue
  while IFS= read -r -d '' f; do
    rel="${f#"$backup/$item/"}"
    dest="$LIBRARY_DIR/$item/$rel"
    if [[ -e "$dest" || -L "$dest" ]]; then
      skipped=$((skipped + 1))
    else
      mkdir -p "$(dirname "$dest")"
      cp -pP "$f" "$dest"
      restored=$((restored + 1))
    fi
  done < <(find "$backup/$item" \( -type f -o -type l \) ! -name .DS_Store -print0)
done

date '+%Y-%m-%d %H:%M' > "$backup/.restored"
msg="Restored $restored files (BIOS, saves, states, screenshots) from ${backup/#$HOME/~}"
[[ $skipped -eq 0 ]] || msg+="; kept $skipped newer ones already here"
summary_ok "$msg"
