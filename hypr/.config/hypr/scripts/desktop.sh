#!/bin/sh
# Virtual desktops across all monitors.
#
# Hyprland's workspaces belong to one monitor each, so a "desktop" here is a group of one
# workspace per monitor that always switches together:
#
#   desktop N = workspace N on the MSI, 10+N on the DELL, 20+N on the HP   (N = 1..10)
#
# monitor.lua pins these workspaces to their monitors. Empty desktops disappear by themselves
# once you leave them (Hyprland removes empty workspaces).
#
#   desktop.sh go N     switch every monitor to desktop N (focus stays on your monitor)
#   desktop.sh next     next existing desktop (nothing happens on the last one)
#   desktop.sh prev     previous existing desktop
#   desktop.sh new      create the first free desktop and switch to it
#   desktop.sh move N   move the focused window to desktop N, on the same monitor
#
# Needs: jq. Used by SUPER + PLUS, SUPER + CTRL + LEFT/RIGHT, SUPER + [1-0], SUPER + scroll.

# monitor:offset, in the order the monitors are switched (left to right)
MONITORS="DP-1:10 HDMI-A-2:0 DP-2:20"
MAX=10

monitors_json=$(hyprctl monitors -j) || exit 1
focused=$(printf '%s' "$monitors_json" | jq -r '.[] | select(.focused) | .name')

offset_of() {   # offset_of MONITOR -> its offset, empty if it isn't one of ours
    for pair in $MONITORS; do
        [ "${pair%%:*}" = "$1" ] && { echo "${pair#*:}"; return; }
    done
}

# Current desktop, from the focused monitor's active workspace (or the first of ours)
current() {
    for name in "$focused" $(for p in $MONITORS; do echo "${p%%:*}"; done); do
        off=$(offset_of "$name")
        [ -n "$off" ] || continue
        id=$(printf '%s' "$monitors_json" | jq -r --arg m "$name" '.[] | select(.name == $m) | .activeWorkspace.id')
        [ -n "$id" ] && [ "$id" != "null" ] && [ "$id" -gt "$off" ] && [ "$id" -le $((off + MAX)) ] && {
            echo $((id - off)); return; }
    done
    echo 1
}

# Desktops that have at least one workspace right now (open windows or visible)
existing() {
    hyprctl workspaces -j | jq -r --argjson max "$MAX" \
        '.[] | .id | select(. >= 1 and . <= ($max * 3)) | ((. - 1) % $max) + 1' | sort -nu
}

go() {   # go N: one hyprctl call, the focused monitor last so focus stays on it
    n=$1
    { [ "$n" -ge 1 ] && [ "$n" -le "$MAX" ]; } 2>/dev/null || return 1
    lua="" last=""
    for pair in $MONITORS; do
        name=${pair%%:*} off=${pair#*:}
        printf '%s' "$monitors_json" | jq -e --arg m "$name" 'any(.[]; .name == $m)' >/dev/null || continue
        step="hl.dispatch(hl.dsp.focus({ workspace = \"$((off + n))\" })); "
        if [ "$name" = "$focused" ]; then last=$step; else lua="$lua$step"; fi
    done
    # Focused monitor isn't one of ours (e.g. a 4th screen): give the focus back to it
    [ -z "$last" ] && [ -n "$focused" ] && last="hl.dispatch(hl.dsp.focus({ monitor = \"$focused\" }))"
    hyprctl eval "$lua$last" >/dev/null
}

case "$1" in
    go)   go "$2" ;;
    next|prev)
        cur=$(current)
        if [ "$1" = next ]; then
            target=$(existing | awk -v c="$cur" '$1 > c { print; exit }')
        else
            target=$(existing | awk -v c="$cur" '$1 < c { t = $1 } END { if (t) print t }')
        fi
        [ -n "$target" ] && go "$target"; exit 0 ;;
    new)
        cur=$(current)
        used=$(existing)
        n=1
        while [ "$n" -le "$MAX" ]; do
            if [ "$n" != "$cur" ] && ! printf '%s\n' "$used" | grep -qx "$n"; then go "$n"; exit; fi
            n=$((n + 1))
        done
        command -v notify-send >/dev/null && notify-send "Desktops" "All $MAX desktops are in use" ;;
    move)
        n=$2
        { [ "$n" -ge 1 ] && [ "$n" -le "$MAX" ]; } 2>/dev/null || exit 1
        win=$(hyprctl activewindow -j)
        mon_id=$(printf '%s' "$win" | jq -r '.monitor // empty')
        [ -n "$mon_id" ] || exit 0
        name=$(printf '%s' "$monitors_json" | jq -r --argjson id "$mon_id" '.[] | select(.id == $id) | .name')
        off=$(offset_of "$name")
        [ -n "$off" ] || off=0
        hyprctl eval "hl.dispatch(hl.dsp.window.move({ workspace = \"$((off + n))\" }))" >/dev/null ;;
    *)
        echo "usage: $0 go N | next | prev | new | move N" >&2; exit 1 ;;
esac
