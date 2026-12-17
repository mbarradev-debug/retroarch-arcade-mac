#!/usr/bin/env bash
# Measure how fast RetroArch renders with a shader at the panel's native resolution.
#
#   tools/bench-shader.sh <preset.slangp|none> <core.dylib> <content>
#
# Runs the game through /Applications/Arcade.app (2560x1606 output) with vsync, audio sync and
# audio off, so RetroArch renders as fast as it can. Hard GPU sync makes the CPU wait for the GPU
# every frame, so the shader's GPU time adds to the measured frame time instead of overlapping it. Two runs (SHORT and LONG frames) cancel the
# start-up time: fps = (LONG - SHORT) / (time LONG - time SHORT). Prints fps and ms per frame.
set -euo pipefail
preset="$1" core="$2" content="$3"
SHORT=600 LONG=${LONG:-6000}
cfg="$(mktemp -t bench).cfg"
printf 'video_vsync = "false"\naudio_sync = "false"\naudio_enable = "false"\nvideo_frame_delay = "0"\nvideo_hard_sync = "true"\nvideo_hard_sync_frames = "0"\nvideo_shader_enable = "true"\n' > "$cfg"
shader_arg=(--set-shader="")
[[ "$preset" != "none" ]] && shader_arg=(--set-shader="$preset")
run() {
  local start end
  start=$(perl -MTime::HiRes=time -e 'printf "%.4f", time')
  /Applications/Arcade.app/Contents/MacOS/Arcade -L "$core" "$content" --appendconfig="$cfg" "${shader_arg[@]}" --max-frames="$1" >/dev/null 2>&1
  end=$(perl -MTime::HiRes=time -e 'printf "%.4f", time')
  echo "$end - $start" | bc -l
}
t1=$(run $SHORT); t2=$(run "$LONG")
echo "$preset" | awk -v a="$t1" -v b="$t2" -v n=$((LONG - SHORT)) '{ fps = n/(b-a); printf "%-40s %7.1f fps  %6.2f ms/frame\n", $0, fps, 1000/fps }'
rm -f "$cfg"
# The run must have compiled the preset's passes; otherwise the number is meaningless.
if [[ "$preset" != "none" ]]; then
  passes=$(grep -c 'Compiling shader' "$HOME/RetroArch-Library/logs/retroarch.log" || true)
  [[ "$passes" -gt 1 ]] || { echo "  WARNING: the shader did not load (see retroarch.log)" >&2; exit 1; }
  echo "  ($passes shader passes compiled)"
fi
