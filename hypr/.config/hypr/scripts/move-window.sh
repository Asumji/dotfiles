#!/bin/sh
# Move the active window in a direction (SUPER + SHIFT + arrow keys).
# Usage: move-window.sh l|r|u|d
#
# Swaps the window with its neighbours; at a screen edge it moves on to the monitor in that
# direction (see the layout in conf/monitor.lua, no wrap-around). If the window lands on a
# monitor whose workspace has a fullscreen window, that window is taken out of fullscreen so
# both tile normally. Only this move does that; popups and notifications are not affected.

dir="$1"
case "$dir" in
    l|r|u|d) ;;
    *) echo "usage: $0 l|r|u|d" >&2; exit 1 ;;
esac

before=$(hyprctl activewindow -j)
addr=$(printf '%s' "$before" | jq -r '.address // empty')
[ -n "$addr" ] || exit 0
mon_before=$(printf '%s' "$before" | jq -r '.monitor')

hyprctl eval "hl.dispatch(hl.dsp.window.move({ direction = \"$dir\" }))" >/dev/null

after=$(hyprctl clients -j | jq -c --arg a "$addr" '.[] | select(.address == $a)')
[ -n "$after" ] || exit 0
mon_after=$(printf '%s' "$after" | jq -r '.monitor')
ws=$(printf '%s' "$after" | jq -r '.workspace.id')

# Stayed on the same monitor: nothing else to do
[ "$mon_after" != "$mon_before" ] || exit 0

# Other fullscreen/maximized windows on the target workspace
fullscreen=$(hyprctl clients -j | jq -r --argjson ws "$ws" --arg a "$addr" '
    .[] | select(.workspace.id == $ws and .address != $a)
        | select(.fullscreen | if type == "boolean" then . else . > 0 end)
        | .address')

if [ -n "$fullscreen" ]; then
    # Short pause so the move has settled; the unfullscreen is then a normal layout change
    # on that monitor and gets Hyprland's window animation instead of snapping
    sleep 0.15
    for fs in $fullscreen; do
        hyprctl eval "hl.dispatch(hl.dsp.window.fullscreen({ action = \"unset\", window = \"address:$fs\" }))" >/dev/null
    done
fi

# Keep the moved window focused
hyprctl eval "hl.dispatch(hl.dsp.focus({ window = \"address:$addr\" }))" >/dev/null
