# Step 00: check the machine and the repository before changing anything.
# shellcheck shell=bash

info "macOS $(sw_vers -productVersion) on $(sysctl -n machdep.cpu.brand_string)"

curl -fsS -o /dev/null --max-time 15 https://buildbot.libretro.com/ \
  || die "No connection to buildbot.libretro.com. Check the network and run again."

# systems.tsv: 7 TAB-separated columns per row, unique uppercase systems, ARCADE on mame2010 only.
bad="$(systems_rows | awk -F'\t' 'NF!=7 {print NR": "$0}')"
[[ -z "$bad" ]] || die "config/systems.tsv rows without 7 TAB-separated columns: $bad"
dupes="$(systems_list | sort | uniq -d)"
[[ -z "$dupes" ]] || die "config/systems.tsv lists a system twice: $dupes"
while IFS= read -r system; do
  [[ "$system" =~ ^[A-Z0-9]+$ ]] || die "System folder names must be uppercase letters and digits: $system"
done < <(systems_list)
[[ "$(systems_get ARCADE core)" == "mame2010" ]] || die "ARCADE must use mame2010 (see README, arcade rule)."

ok "$(systems_list | wc -l | tr -d " ") systems in config/systems.tsv"
