#!/bin/sh
# Background helper for minimized windows (started from conf/autostart.lua).
# Replaces minimize-audio.sh. Listens to Hyprland's events and:
#   - mutes a window's audio while it is in special:minimized, unmutes it when restored
#     (also mutes sounds a minimized app starts later)
#   - deletes a window's preview snapshot and remembered monitor as soon as it is restored
#     or closed
#   - removes leftover snapshots when it starts, and all snapshots when it stops
# Snapshots are written by minimize-window.sh into $XDG_RUNTIME_DIR/minimized-windows,
# which lives in RAM and is wiped at logout, reboot and shutdown anyway.
#
# Audio streams are matched to a window by process: the window's PID and all its child
# processes. Apps that share one process for several windows (e.g. two browser windows) are
# muted together. Needs: socat, jq, pactl.
#
# Audio state per minimized window, in $state (file names = window address without 0x):
#   <addr>          PIDs of the window's process tree (exists while it is minimized)
#   <addr>.audio    at least one of its streams was muted (shown as a mute icon in the bar)
#   <addr>.unmuted  unmuted by hand (Shift + click in the bar): stays audible until restored
#                   or muted again
#
# "minimized-windows.sh toggle-mute <addr>" unmutes a muted minimized window, or mutes an
# unmuted one again (Shift + click in the bar widget). "unmute <addr>" only unmutes.

snapdir="${XDG_RUNTIME_DIR:-/tmp}/minimized-windows"
state="${XDG_RUNTIME_DIR:-/tmp}/minimized-windows-audio"
sock="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"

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
        [ -n "$pid" ] && grep -qx "$pid" "$pids_file" && pactl set-sink-input-mute "$id" "$mute" && echo "$id"
    done
}

minimize() {   # $1 = window address without 0x
    pid=$(hyprctl clients -j | jq -r --arg a "0x$1" '.[] | select(.address == $a) | .pid')
    [ -n "$pid" ] && [ "$pid" != "null" ] || return
    rm -f "$state/$1.audio" "$state/$1.unmuted"
    pid_tree "$pid" > "$state/$1"
    [ -n "$(set_mute_for "$state/$1" 1)" ] && touch "$state/$1.audio"
}

restore() {    # $1 = window address without 0x
    rm -f "$snapdir/$1"-*.jpg "$snapdir/$1.monitor"
    [ -f "$state/$1" ] || return
    set_mute_for "$state/$1" 0 >/dev/null
    rm -f "$state/$1" "$state/$1.audio" "$state/$1.unmuted"
}

unmute() {     # $1 = window address without 0x; stays minimized but audible
    [ -f "$state/$1" ] || return
    set_mute_for "$state/$1" 0 >/dev/null
    touch "$state/$1.unmuted"
    rm -f "$state/$1.audio"
}

remute() {     # $1 = window address without 0x; undo unmute()
    [ -f "$state/$1" ] || return
    rm -f "$state/$1.unmuted"
    [ -n "$(set_mute_for "$state/$1" 1)" ] && touch "$state/$1.audio"
}

toggle_mute() {
    if [ -f "$state/$1.unmuted" ]; then
        remute "$1"
    elif [ -f "$state/$1.audio" ]; then
        unmute "$1"
    fi   # no audio was muted for this window: nothing to toggle
}

forget() {     # window closed (or its process ended)
    rm -f "$snapdir/$1"-*.jpg "$snapdir/$1.monitor" "$state/$1" "$state/$1.audio" "$state/$1.unmuted"
}

# Called by the bar widget: change one window's mute state and exit (does not touch the
# running helper)
case "${1:-}" in
    unmute|toggle-mute)
        addr=$(printf '%s' "${2:-}" | sed 's/^0x//' | tr -cd '0-9a-fA-F')
        if [ -n "$addr" ]; then
            if [ "$1" = unmute ]; then unmute "$addr"; else toggle_mute "$addr"; fi
        fi
        exit 0
        ;;
esac

# Only one instance at a time (a relogin or manual start replaces the old one)
pidfile="${XDG_RUNTIME_DIR:-/tmp}/minimized-windows.pid"
if [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; then
    kill "$(cat "$pidfile")" 2>/dev/null
    sleep 0.5
fi
echo $$ > "$pidfile"

# Start clean: no leftover snapshots or audio state from an earlier session
rm -rf "$snapdir" "$state"
mkdir -p "$snapdir" "$state"
chmod 700 "$snapdir" "$state"

cleanup() {
    rm -rf "$snapdir" "$state"
    rm -f "$pidfile"
    # Stop the background listeners started below
    pkill -P $$ 2>/dev/null
}
trap 'cleanup; exit 0' INT TERM HUP
trap cleanup EXIT

# New audio streams from an app that is currently minimized get muted right away
pactl subscribe 2>/dev/null | while read -r line; do
    case "$line" in
        "Event 'new' on sink-input #"*)
            id=${line##*#}
            pid=$(streams | awk -v i="$id" '$1 == i { print $2 }')
            [ -n "$pid" ] || continue
            for f in "$state"/*; do
                case "$f" in *.audio|*.unmuted) continue ;; esac
                [ -f "$f.unmuted" ] && continue
                [ -f "$f" ] && grep -qx "$pid" "$f" && { pactl set-sink-input-mute "$id" 1; touch "$f.audio"; break; }
            done
            ;;
    esac
done &

# Hyprland events (runs until Hyprland exits or the script is stopped)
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
            forget "${line#closewindow>>}"
            ;;
    esac
done
