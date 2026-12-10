#!/bin/sh
# Resize the Bongo Cat window to cover a whole monitor.
# Usage: bongocat-fit.sh [MONITOR]
#   MONITOR: a name like DP-2, or a number counting screens from left to right (1 = leftmost)
#   default: the monitor the cursor is on
sel='class:^(BongoCat.x86_64)$'
hyprctl clients -j | jq -e '.[] | select(.class == "BongoCat.x86_64")' >/dev/null || exit 0

case "$1" in
    '') mon=$(hyprctl monitors -j | jq -c '.[] | select(.focused)') ;;
    *[!0-9]*) mon=$(hyprctl monitors -j | jq -c --arg n "$1" '.[] | select(.name == $n)') ;;
    *) mon=$(hyprctl monitors -j | jq -c --argjson i "$1" 'sort_by(.x, .y) | .[$i - 1] // empty') ;;
esac
[ -n "$mon" ] || exit 1

eval "$(printf '%s' "$mon" | jq -r '"x=\(.x) y=\(.y) w=\((.width / .scale) | floor) h=\((.height / .scale) | floor)"')"

# Resize first (Hyprland resizes around the window's centre), then move into place
hyprctl eval "hl.dispatch(hl.dsp.window.resize({ x = $w, y = $h, window = \"$sel\" }))" >/dev/null
hyprctl eval "hl.dispatch(hl.dsp.window.move({ x = $x, y = $y, window = \"$sel\" }))" >/dev/null
