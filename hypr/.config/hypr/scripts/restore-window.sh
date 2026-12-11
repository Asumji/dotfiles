#!/bin/sh
# Restore a minimized window to the screen it was minimized on, and focus it.
#
#   restore-window.sh [address]    (default: the focused window)
#
# minimize-window.sh remembers the monitor in $XDG_RUNTIME_DIR/minimized-windows/<addr>.monitor.
# The window goes to the workspace that monitor is showing right now. If nothing was
# remembered or that monitor is gone, it goes to the current workspace instead.
# Used by SUPER + M on a minimized window and by a click in the Minimized Windows bar widget.

dir="${XDG_RUNTIME_DIR:-/tmp}/minimized-windows"

addr="${1:-$(hyprctl activewindow -j | jq -r '.address // empty')}"
addr=$(printf '%s' "$addr" | tr -cd '0-9a-fA-Fx')
[ -n "$addr" ] || exit 0
case "$addr" in 0x*) ;; *) addr="0x$addr" ;; esac

monitor=$(cat "$dir/${addr#0x}.monitor" 2>/dev/null)
ws=""
if [ -n "$monitor" ]; then
    ws=$(hyprctl monitors -j | jq -r --arg m "$monitor" '.[] | select(.name == $m) | .activeWorkspace.id')
fi
# Fallback: the workspace that is active right now
[ -n "$ws" ] && [ "$ws" != "null" ] || ws=$(hyprctl activeworkspace -j | jq -r '.id')

hyprctl eval "hl.dispatch(hl.dsp.window.move({ workspace = $ws, window = \"address:$addr\" })); hl.dispatch(hl.dsp.focus({ window = \"address:$addr\" }))" >/dev/null
