#!/bin/sh
# Create app-menu entries for every installed Steam game (Flatpak Steam).
# Flatpak Steam keeps its shortcuts inside its sandbox and points them at a
# `steam` command that doesn't exist outside it, so app launchers never see them.
# This writes host-side entries to ~/.local/share/applications/steam-<appid>.desktop
# and removes entries for games that are no longer installed.

steam_root="$HOME/.var/app/com.valvesoftware.Steam/.local/share"
apps_dir="$HOME/.local/share/applications"
mkdir -p "$apps_dir"

# Steam can have several library folders; collect every steamapps directory
libraries=$(grep -o '"path"[[:space:]]*"[^"]*"' "$steam_root/Steam/steamapps/libraryfolders.vdf" 2>/dev/null \
    | sed 's/.*"\([^"]*\)"$/\1/')
[ -n "$libraries" ] || libraries="$steam_root/Steam"

keep=""
for lib in $libraries; do
    for manifest in "$lib"/steamapps/appmanifest_*.acf; do
        [ -f "$manifest" ] || continue
        appid=$(sed -n 's/^[[:space:]]*"appid"[[:space:]]*"\([0-9]*\)".*/\1/p' "$manifest" | head -1)
        name=$(sed -n 's/^[[:space:]]*"name"[[:space:]]*"\(.*\)".*/\1/p' "$manifest" | head -1)
        [ -n "$appid" ] && [ -n "$name" ] || continue

        # Skip tools that aren't games
        case "$name" in
            "Steam Linux Runtime"*|Proton*|"Steamworks Common Redistributables") continue ;;
        esac

        # Icon: Steam's own shortcut icon if it made one, else the library icon, else Steam's
        icon=$(find "$steam_root/icons/hicolor" -name "steam_icon_$appid.png" 2>/dev/null | sort -V | tail -1)
        [ -n "$icon" ] || icon=$(find "$steam_root/Steam/appcache/librarycache/$appid" -maxdepth 1 -name '*.jpg' 2>/dev/null | head -1)
        [ -n "$icon" ] || icon="com.valvesoftware.Steam"

        cat > "$apps_dir/steam-$appid.desktop" <<EOF
[Desktop Entry]
Name=$name
Comment=Play this game on Steam
Exec=flatpak run com.valvesoftware.Steam steam://rungameid/$appid
Icon=$icon
Terminal=false
Type=Application
Categories=Game;
EOF
        keep="$keep steam-$appid.desktop"
    done
done

# Remove entries of uninstalled games
for f in "$apps_dir"/steam-*.desktop; do
    [ -f "$f" ] || continue
    case " $keep " in
        *" $(basename "$f") "*) ;;
        *) rm -f "$f" ;;
    esac
done

command -v update-desktop-database >/dev/null && update-desktop-database "$apps_dir" 2>/dev/null
exit 0
