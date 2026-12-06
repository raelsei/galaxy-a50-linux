#!/usr/bin/env bash
# Re-enables the packages in a list file and restores 1x animations.
#   ./revert.sh                          # disable-list.txt (default)
#   ./revert.sh disable-google.txt       # or any other list
cd "$(dirname "$0")"
LIST=${1:-disable-list.txt}
grep -oE '^[a-z][a-zA-Z0-9_.]+' "$LIST" | while read -r p; do adb shell -n pm enable "$p" >/dev/null && echo "enabled $p"; done
if [ "$LIST" = disable-list.txt ]; then
  for k in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $k 1.0; done
fi
