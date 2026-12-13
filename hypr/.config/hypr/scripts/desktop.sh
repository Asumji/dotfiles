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
#   desktop.sh go N     switch every monitor to desktop N (the cursor stays where it is,
#                       the window under it gets the focus)
#   desktop.sh next     next existing desktop, after the last one back to the first
#   desktop.sh prev     previous existing desktop, before the first one to the last
#   desktop.sh new      create the first free desktop and switch to it
#   desktop.sh move N   move the focused window to desktop N, on the same monitor
#   desktop.sh list     show all desktops with their windows per monitor (alias: desktops)
#   desktop.sh reset    move every window back to desktop 1 (same monitor), so the other
#                       desktops disappear; minimized windows and pinned ones stay put
#
# Needs: jq. Used by SUPER + PLUS, SUPER + CTRL + LEFT/RIGHT, SUPER + [1-0], SUPER + scroll.

# monitor:offset, in the order the monitors are switched (left to right)
MONITORS="DP-1:10 HDMI-A-2:0 DP-2:20"
# Friendly names for "desktop.sh list"
LABELS="DP-1:DELL HDMI-A-2:MSI DP-2:HP"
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

# Monitor (name) Bongo Cat is on, empty if it isn't running
bongo_monitor() {
    id=$(hyprctl clients -j | jq -r '.[] | select(.class == "BongoCat.x86_64") | .monitor' | head -1)
    [ -n "$id" ] && printf '%s' "$monitors_json" | jq -r --argjson id "$id" '.[] | select(.id == $id) | .name'
}

go() {   # go N: switch every monitor in one hyprctl call, then put the cursor back
    n=$1
    { [ "$n" -ge 1 ] && [ "$n" -le "$MAX" ]; } 2>/dev/null || return 1
    lua=""
    for pair in $MONITORS; do
        name=${pair%%:*} off=${pair#*:}
        printf '%s' "$monitors_json" | jq -e --arg m "$name" 'any(.[]; .name == $m)' >/dev/null || continue
        # Focus the monitor first: a workspace that doesn't exist yet is created on the focused
        # monitor, so this puts it on the right screen even if a workspace rule is missing
        lua="${lua}hl.dispatch(hl.dsp.focus({ monitor = \"$name\" })); hl.dispatch(hl.dsp.focus({ workspace = \"$((off + n))\" })); "
    done
    # Switching workspaces warps the cursor to each monitor in turn. Put it back where it was;
    # moving the cursor there also gives the focus to whatever window is under it.
    pos=$(hyprctl cursorpos -j | jq -r '"x = \(.x), y = \(.y)"')
    [ -n "$pos" ] && lua="${lua}hl.dispatch(hl.dsp.cursor.move({ $pos }))"
    hyprctl eval "$lua" >/dev/null
    # Bongo Cat is pinned (it follows every workspace change of the monitor it belongs to).
    # After it was clicked, Hyprland can count it to the monitor that switches while it has
    # focus history there (seen: the MSI takes it along to its new workspace). So after every
    # switch: if it isn't on the screen bongocat-fit.sh last put it on, put it back there.
    home=$(cat "${XDG_RUNTIME_DIR:-/tmp}/bongocat-monitor" 2>/dev/null)
    now=$(bongo_monitor)
    if [ -n "$home" ] && [ -n "$now" ] && [ "$now" != "$home" ]; then
        "$(dirname "$0")/bongocat-fit.sh" "$home"
    fi
}

case "$1" in
    go)   go "$2" ;;
    next|prev)
        cur=$(current)
        # Wraps around: past the last desktop to the first one, and back
        if [ "$1" = next ]; then
            target=$(existing | awk -v c="$cur" 'NR == 1 { first = $1 } $1 > c && !t { t = $1 } END { print (t ? t : first) }')
        else
            target=$(existing | awk -v c="$cur" '$1 < c { t = $1 } { last = $1 } END { print (t ? t : last) }')
        fi
        [ -n "$target" ] && [ "$target" != "$cur" ] && go "$target"; exit 0 ;;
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
    list)
        if [ -t 1 ]; then
            C=$(printf '\033[38;5;161m') C2=$(printf '\033[38;5;204m') G=$(printf '\033[32m')
            D=$(printf '\033[2m') B=$(printf '\033[1m') R=$(printf '\033[0m')
        else
            C='' C2='' G='' D='' B='' R=''
        fi
        cur=$(current)
        clients=$(hyprctl clients -j)
        printf '\n%s  ╭──────────────────────────────╮%s\n' "$C" "$R"
        printf '%s  │  %s✦  Virtual desktops%s%s         │%s\n' "$C" "$B$C2" "$R" "$C" "$R"
        printf '%s  ╰──────────────────────────────╯%s\n' "$C" "$R"
        shown=0
        for n in $(existing; echo "$cur"); do echo "$n"; done | sort -nu | while read -r n; do
            if [ "$n" = "$cur" ]; then
                printf '\n  %s▶ Desktop %s%s  %s(current)%s\n' "$B$C2" "$n" "$R" "$G" "$R"
            else
                printf '\n  %s  Desktop %s%s\n' "$B" "$n" "$R"
            fi
            for pair in $MONITORS; do
                name=${pair%%:*} off=${pair#*:}
                ws=$((off + n))
                label=$name
                for l in $LABELS; do [ "${l%%:*}" = "$name" ] && label=${l#*:}; done
                titles=$(printf '%s' "$clients" | jq -r --argjson ws "$ws" \
                    '[.[] | select(.workspace.id == $ws) | .class] | if length == 0 then "" else join(", ") end')
                count=$(printf '%s' "$clients" | jq --argjson ws "$ws" '[.[] | select(.workspace.id == $ws)] | length')
                if [ "$count" -eq 0 ]; then
                    printf '    %s%-5s ws %-3s empty%s\n' "$D" "$label" "$ws" "$R"
                else
                    printf '    %s%-5s%s %sws %-3s%s %s%d window(s)%s  %s%s%s\n' "$C" "$label" "$R" "$D" "$ws" "$R" "$B" "$count" "$R" "$D" "$titles" "$R"
                fi
            done
        done
        echo ;;
    reset)
        # Desktop-1 workspace of the monitor block a workspace belongs to: 1-10 -> 1, 11-20 -> 11, ...
        hyprctl clients -j | jq -r --argjson max "$MAX" \
            '.[] | select(.workspace.id > 0 and (.pinned | not)) | "\(.address) \(.workspace.id)"' |
        while read -r addr ws; do
            target=$(( (ws - 1) / MAX * MAX + 1 ))
            [ "$ws" -ne "$target" ] &&
                hyprctl eval "hl.dispatch(hl.dsp.window.move({ workspace = \"$target\", window = \"address:$addr\" }))" >/dev/null
        done
        go 1 ;;
    *)
        echo "usage: $0 go N | next | prev | new | move N | list | reset" >&2; exit 1 ;;
esac
