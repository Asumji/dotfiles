#!/bin/sh
# Make a monitor the "primary" one for XWayland (X11) apps.
# Many X11 games, e.g. Bongo Cat, open on and size themselves to the primary monitor.
# Usage: xwayland-primary.sh [HYPRLAND_MONITOR_NAME]   (default: HDMI-A-2, the MSI)

target="${1:-HDMI-A-2}"

# XWayland's outputs, sorted left to right: "x y name" -> name
outputs=$(xrandr --query | awk '$2 == "connected" {
    for (i = 3; i <= NF; i++)
        if ($i ~ /^[0-9]+x[0-9]+\+[0-9]+\+[0-9]+$/) { split($i, g, "+"); print g[2], g[3], $1; break }
}' | sort -n -k1,1 -k2,2 | awk '{ print $3 }')
[ -n "$outputs" ] || exit 1

if printf '%s\n' "$outputs" | grep -qx "$target"; then
    # Newer XWayland uses the same names as Hyprland (DP-2, ...)
    out="$target"
else
    # Otherwise (XWAYLAND0, ...): pick the output at the same left-to-right position
    idx=$(hyprctl monitors -j | jq -r --arg n "$target" 'sort_by(.x, .y) | map(.name) | index($n) // empty')
    [ -n "$idx" ] || exit 1
    out=$(printf '%s\n' "$outputs" | sed -n "$((idx + 1))p")
fi

[ -n "$out" ] && xrandr --output "$out" --primary
