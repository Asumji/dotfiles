#!/bin/sh
# Mute windows while they are minimized (in the special:minimized workspace).
#
# Runs in the background (started from conf/autostart.lua) and listens to Hyprland's events:
#   - a window moves into special:minimized  -> mute its audio streams
#   - it moves anywhere else (restored)      -> unmute the streams this script muted
#   - a minimized app starts a new sound     -> mute that stream too
# Opening the minimized drawer only shows the windows, it doesn't move them, so they stay muted.
#
# Audio streams are matched to a window by process: the window's PID and all its child
# processes. Apps that share one process for several windows (e.g. two browser windows) are
# muted together. Needs: socat, jq, pactl.

state="${XDG_RUNTIME_DIR:-/tmp}/minimize-audio"
sock="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
rm -rf "$state"
mkdir -p "$state"

# PID and all descendants of a process, one per line
pid_tree() {
    printf '%s\n' "$1"
    for child in $(ps -o pid= --ppid "$1" 2>/dev/null); do
        pid_tree "$child"
    done
}

# Sink inputs (audio streams) as "ID PID" lines
streams() {
    pactl -f json list sink-inputs 2>/dev/null |
        jq -r '.[] | "\(.index) \(.properties["application.process.id"] // "")"'
}

# Set mute (1/0) on every stream whose PID is listed in file $1
set_mute_for() {
    pids_file="$1"; mute="$2"
    streams | while read -r id pid; do
        [ -n "$pid" ] && grep -qx "$pid" "$pids_file" && pactl set-sink-input-mute "$id" "$mute"
    done
}

minimize() {   # $1 = window address without 0x
    pid=$(hyprctl clients -j | jq -r --arg a "0x$1" '.[] | select(.address == $a) | .pid')
    [ -n "$pid" ] && [ "$pid" != "null" ] || return
    pid_tree "$pid" > "$state/$1"
    set_mute_for "$state/$1" 1
}

restore() {    # $1 = window address without 0x
    [ -f "$state/$1" ] || return
    set_mute_for "$state/$1" 0
    rm -f "$state/$1"
}

# New audio streams from an app that is currently minimized get muted right away
pactl subscribe 2>/dev/null | while read -r line; do
    case "$line" in
        "Event 'new' on sink-input #"*)
            id=${line##*#}
            pid=$(streams | awk -v i="$id" '$1 == i { print $2 }')
            [ -n "$pid" ] || continue
            for f in "$state"/*; do
                [ -f "$f" ] && grep -qx "$pid" "$f" && { pactl set-sink-input-mute "$id" 1; break; }
            done
            ;;
    esac
done &

# Hyprland events
socat -U - UNIX-CONNECT:"$sock" | while read -r line; do
    case "$line" in
        movewindowv2\>\>*)
            data=${line#movewindowv2>>}
            addr=${data%%,*}
            wsname=${data#*,*,}
            if [ "$wsname" = "special:minimized" ]; then
                minimize "$addr"
            else
                restore "$addr"
            fi
            ;;
        closewindow\>\>*)
            rm -f "$state/${line#closewindow>>}"
            ;;
    esac
done
