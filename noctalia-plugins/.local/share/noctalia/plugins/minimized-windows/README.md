# Minimized Windows

Noctalia bar widget for Hyprland's `special:minimized` workspace (SUPER + M minimizes).

- One icon per minimized window, with the window title as tooltip
- Hover: a snapshot of the window, taken at the moment it was minimized
- Click: the window comes back to the screen it was minimized on and gets focus
- Muted windows (audio is muted while minimized) show a small red crossed-out speaker;
  Shift + click unmutes the window without restoring it (plain speaker), Shift + click
  again mutes it again
- Right click: closes the window

## Pieces

| File | Role |
|---|---|
| `service.luau` | Watches Hyprland's event socket, publishes the minimized windows |
| `widget.luau` | Bar widget: icons, tooltip, click to restore, hover shows the preview |
| `preview.luau` | Click-through overlay that draws the preview card below the bar |
| `~/.config/hypr/scripts/minimize-window.sh` | SUPER + M: silent `grim` snapshot, then minimize |
| `~/.config/hypr/scripts/minimized-windows.sh` | Deletes snapshots on restore/close/exit, mutes minimized windows, `toggle-mute <address>` for Shift + click |

Snapshots are JPEGs in `$XDG_RUNTIME_DIR/minimized-windows/` (RAM). They are deleted when
the window is restored or closed, when the helper script stops, and at every login; the
folder itself is wiped by the system at logout, reboot and shutdown.

Needs: `socat`, `jq`, `grim`, `pactl`. Shift + click uses Hyprland's `hl.is_key_down`; without it a
Shift + click simply restores the window.
