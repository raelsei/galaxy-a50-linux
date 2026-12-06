#!/usr/bin/env bash
# Re-enables everything in disable-list.txt and restores 1x animations.
cd "$(dirname "$0")"
grep -oE '^[a-z][a-zA-Z0-9_.]+' disable-list.txt | while read -r p; do adb shell -n pm enable "$p" >/dev/null && echo "enabled $p"; done
for k in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $k 1.0; done
