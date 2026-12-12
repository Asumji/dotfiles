#!/usr/bin/env bash
# Lists every Hyprland keybind with what it does.
#
#   keybinds.sh            all binds
#   keybinds.sh <text>     only binds whose keys, command or description contain <text>
#
# Source of truth is the running Hyprland (hyprctl binds -j), so binds created in loops
# (workspaces) show up too. Descriptions come from the "-- comment" at the end of each
# hl.bind(...) line in conf/binds.lua.
# Needs: jq, a running Hyprland.

set -uo pipefail

filter="${1:-}"
binds_lua="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/conf/binds.lua"

if [[ -t 1 ]]; then
    C=$'\e[38;5;161m' C2=$'\e[38;5;204m' K=$'\e[1;97m' CMD=$'\e[38;5;116m' D=$'\e[2m' B=$'\e[1m' R=$'\e[0m'
else
    C='' C2='' K='' CMD='' D='' B='' R=''
fi

command -v jq >/dev/null || { echo "jq is missing: sudo pacman -S jq" >&2; exit 1; }
json=$(hyprctl binds -j 2>/dev/null) || { echo "Can't reach Hyprland (is it running?)" >&2; exit 1; }

# ---- descriptions from the comments in binds.lua: "MODS+KEY<TAB>comment"
declare -A desc
normalize() {   # "SUPER + shift+m" -> "SUPER+SHIFT+M" (mods in a fixed order)
    local raw="${1^^}" mods="" key="" part
    raw="${raw// /}"
    IFS='+' read -ra parts <<< "$raw"
    for part in "${parts[@]}"; do
        case "$part" in
            SUPER|MOD4|WIN|LOGO) mods+="1SUPER " ;;
            CTRL|CONTROL)        mods+="2CTRL " ;;
            ALT|MOD1)            mods+="3ALT " ;;
            SHIFT)               mods+="4SHIFT " ;;
            MOD5|ALTGR)          mods+="5ALTGR " ;;
            "") ;;
            *) key="$part" ;;
        esac
    done
    local sorted
    sorted=$(printf '%s\n' $mods | sort | sed 's/^[0-9]//' | tr '\n' '+')
    printf '%s%s' "$sorted" "$key"
}
if [[ -f "$binds_lua" ]]; then
    main_mod=$(sed -n 's/^local mainMod *= *"\([^"]*\)".*/\1/p' "$binds_lua" | head -1)
    while IFS= read -r line; do
        [[ "$line" == *"--"* ]] || continue
        comment="${line##*-- }"
        expr="${line#*hl.bind(}"
        expr="${expr%%,*}"                              # first argument: the key expression
        expr="${expr//mainMod ../${main_mod:-SUPER} +}"
        expr="${expr//\"/}"
        expr="${expr//../}"
        [[ "$expr" == *'$'* || "$expr" == *"tostring"* ]] && continue   # computed in a loop
        desc["$(normalize "$expr")"]="$comment"
    done < <(grep -E '^[[:space:]]*hl\.bind\(' "$binds_lua")
fi

# ---- one line per bind: section, mods, key, action, description (separated by \x1f, since
# tabs would merge empty fields when read back)
rows=$(jq -r '
    def mods: [ (if (.modmask / 64 | floor) % 2 == 1 then "SUPER" else empty end),
                (if (.modmask / 4  | floor) % 2 == 1 then "CTRL"  else empty end),
                (if (.modmask / 8  | floor) % 2 == 1 then "ALT"   else empty end),
                (if (.modmask      | floor) % 2 == 1 then "SHIFT" else empty end),
                (if (.modmask / 128| floor) % 2 == 1 then "ALTGR" else empty end) ] | join("+");
    def keyname: if .key == "" and .keycode != 0 then "code:\(.keycode)" else .key end;
    def section:
        if (.submap // "") != "" then "Submap: \(.submap)"
        elif .mouse or (.key | test("^mouse")) then "Mouse"
        elif (.key | test("^XF86|Print"; "i")) then "Media & screenshots"
        elif (.key | test("^[0-9]$")) then "Workspaces"
        else "Keyboard" end;
    def action:
        if .dispatcher == "exec" then .arg
        elif (.dispatcher | test("lua"; "i")) or .dispatcher == "" then "(Lua function)"
        elif (.arg // "") == "" then .dispatcher
        else .dispatcher + " " + .arg end;
    .[] | [section, mods, keyname, action, (.description // "")] | join("\u001f")' <<< "$json")

pretty_key() {   # mouse codes and scroll names in words
    case "$1" in
        mouse:272) echo "Left click" ;;   mouse:273) echo "Right click" ;;
        mouse:274) echo "Middle click" ;; mouse_down) echo "Scroll down" ;;
        mouse_up) echo "Scroll up" ;;
        *) if (( ${#1} <= 6 )); then echo "${1^^}"; else echo "$1"; fi ;;   # SPACE, TAB, M; long names as they are
    esac
}

cols=$(tput cols 2>/dev/null || echo 120)
key_w=30
desc_w=34
cmd_w=$(( cols - key_w - desc_w - 8 ))
(( cmd_w < 20 )) && cmd_w=20

# ---- header
printf '\n%s  ╭──────────────────────────────────────╮\n' "$C"
printf '  │  %s✦  Hyprland keybinds%s%s                │\n' "$B$C2" "$R" "$C"
printf '  ╰──────────────────────────────────────╯%s\n' "$R"
[[ -n "$filter" ]] && printf '  %sfilter:%s %s\n' "$D" "$R" "$filter"

current="" shown=0
while IFS=$'\x1f' read -r section mods key action hdesc; do
    norm=$(normalize "${mods:+$mods+}$key")
    description="${hdesc:-${desc[$norm]:-}}"
    if [[ -z "$description" && "$section" == "Workspaces" ]]; then
        case "$mods" in
            SUPER)       description="Go to workspace $key" ;;
            SUPER+SHIFT) description="Move window to workspace $key" ;;
        esac
    fi
    if [[ -n "$filter" ]]; then
        haystack="${mods} ${key} ${action} ${description}"
        [[ "${haystack,,}" == *"${filter,,}"* ]] || continue
    fi
    if [[ "$section" != "$current" ]]; then
        current="$section"
        title=" $section "
        printf -v pad '%*s' $(( cols - ${#title} - 6 > 4 ? cols - ${#title} - 6 : 4 )) ''
        printf '\n  %s━━%s%s%s%s%s\n' "$C" "$B$C2" "$title" "$R$C" "${pad// /━}" "$R"
    fi
    # key combo: modifiers in crimson, the key itself bright
    combo_plain="${mods:+${mods//+/ + } + }$(pretty_key "$key")"
    combo="${mods:+$C${mods//+/ + }$R$D + $R}$K$(pretty_key "$key")$R"
    printf -v pad_k '%*s' $(( key_w - ${#combo_plain} > 1 ? key_w - ${#combo_plain} : 1 )) ''
    cmd="$action"
    (( ${#cmd} > cmd_w )) && cmd="${cmd:0:cmd_w-1}…"
    printf -v pad_c '%*s' $(( cmd_w - ${#cmd} + 2 > 2 ? cmd_w - ${#cmd} + 2 : 2 )) ''
    printf '  %s%s%s→%s %s%s%s%s%s\n' "$combo" "$pad_k" "$C2" "$R" "$CMD$cmd$R" "$pad_c" "$D" "${description:0:desc_w}" "$R"
    shown=$((shown + 1))
done < <(sort -t$'\x1f' -k1,1 -k2,2 -k3,3 <<< "$rows")

printf '\n  %s%d keybinds%s\n\n' "$D" "$shown" "$R"
