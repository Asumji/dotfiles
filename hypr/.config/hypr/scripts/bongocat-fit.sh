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

eval "$(printf '%s' "$mon" | jq -r '"name=\(.name) x=\(.x) y=\(.y) w=\((.width / .scale) | floor) h=\((.height / .scale) | floor)"')"

# Remember the screen, so desktop.sh can put Bongo Cat back if Hyprland moves it away
printf '%s\n' "$name" > "${XDG_RUNTIME_DIR:-/tmp}/bongocat-monitor"

# Hand the window to that monitor first. Only moving it by coordinates would leave it
# belonging to the monitor it opened on (the MSI) while it's drawn over another one; being
# pinned, it then follows that monitor's workspace switches and can jump back over there.
hyprctl eval "hl.dispatch(hl.dsp.window.move({ monitor = \"$name\", follow = false, window = \"$sel\" }))" >/dev/null

# Resize first (Hyprland resizes around the window's centre), then move into place
hyprctl eval "hl.dispatch(hl.dsp.window.resize({ x = $w, y = $h, window = \"$sel\" }))" >/dev/null
hyprctl eval "hl.dispatch(hl.dsp.window.move({ x = $x, y = $y, window = \"$sel\" }))" >/dev/null
