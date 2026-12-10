# Minimized Windows

Noctalia bar widget for Hyprland's `special:minimized` workspace (SUPER + M minimizes).

- One icon per minimized window, with the window title as tooltip
- Hover: a snapshot of the window, taken at the moment it was minimized
- Click: the window comes back to the current workspace and gets focus

## Pieces

| File | Role |
|---|---|
| `service.luau` | Watches Hyprland's event socket, publishes the minimized windows |
| `widget.luau` | Bar widget: icons, tooltip, click to restore, hover shows the preview |
| `preview.luau` | Click-through overlay that draws the preview card below the bar |
| `~/.config/hypr/scripts/minimize-window.sh` | SUPER + M: silent `grim` snapshot, then minimize |
| `~/.config/hypr/scripts/minimized-windows.sh` | Deletes snapshots on restore/close/exit, mutes minimized windows |

Snapshots are JPEGs in `$XDG_RUNTIME_DIR/minimized-windows/` (RAM). They are deleted when
the window is restored or closed, when the helper script stops, and at every login; the
folder itself is wiped by the system at logout, reboot and shutdown.

Needs: `socat`, `jq`, `grim`.
