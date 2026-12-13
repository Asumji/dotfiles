#!/bin/sh
# Add -silent to the app-menu shortcuts native Steam creates for games, so launching a game
# from the launcher (Noctalia, KDE) starts Steam in the tray instead of opening its window.
# Steam writes new shortcuts without it, so this runs at every login, in Hyprland and Plasma
# (systemd user service steam-silent-shortcuts.service, see systemd/ in the dotfiles).

for f in "$HOME"/.local/share/applications/*.desktop; do
    [ -f "$f" ] || continue
    grep -q '^Exec=steam steam://rungameid/' "$f" || continue
    sed -i 's|^Exec=steam steam://|Exec=steam -silent steam://|' "$f"
done
exit 0
