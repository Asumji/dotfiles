#!/bin/sh
# Minimize the active window (SUPER + M on a normal window).
#
# 1. Takes a silent snapshot of the window for the hover preview in the Noctalia
#    "Minimized Windows" widget. grim just writes a file: no flash, sound or notification.
# 2. Remembers the monitor it was on, so restore-window.sh can put it back there.
# 3. Moves the window into the hidden special:minimized workspace.
#
# Snapshots live in $XDG_RUNTIME_DIR (RAM, wiped at logout, reboot and shutdown) and are
# deleted by minimized-windows.sh as soon as the window is restored or closed.

dir="${XDG_RUNTIME_DIR:-/tmp}/minimized-windows"
mkdir -p "$dir"
chmod 700 "$dir"

win=$(hyprctl activewindow -j)
addr=$(printf '%s' "$win" | jq -r '.address // empty')
[ -n "$addr" ] || exit 0

# Monitor the window is on (by name), for restoring it to the same screen later
mon_id=$(printf '%s' "$win" | jq -r '.monitor')
hyprctl monitors -j | jq -r --argjson id "$mon_id" '.[] | select(.id == $id) | .name' \
    > "$dir/${addr#0x}.monitor" 2>/dev/null

# Geometry in global layout coordinates: "X,Y WxH"
geom=$(printf '%s' "$win" | jq -r '"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')

# Old snapshot of this window (if any) goes first; a new file name per capture keeps the
# preview from showing a cached old image
rm -f "$dir/${addr#0x}"-*.jpg
if command -v grim >/dev/null; then
    grim -g "$geom" -t jpeg -q 80 "$dir/${addr#0x}-$(date +%s%N).jpg" 2>/dev/null
fi

hyprctl eval "hl.dispatch(hl.dsp.window.move({ workspace = \"special:minimized\", follow = false, window = \"address:$addr\" }))" >/dev/null
