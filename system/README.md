# System config

Files from `/etc` that were changed for this setup. They are **not** stowed (they belong to
root and other users); `scripts/install.sh --system` shows a diff for each one, backs up the
old file and only then copies it into place.

| File | Purpose |
|---|---|
| `etc/kernel/cmdline` | Kernel command line for the UKIs: `mem_sleep_default=s2idle` (this board doesn't wake from S3), `zswap.enabled=0` (zram is used instead) |
| `etc/mkinitcpio.d/linux.preset`, `linux-lts.preset` | Build unified kernel images into `/boot/EFI/Linux/` for systemd-boot (main + LTS fallback kernel) |
| `etc/systemd/zram-generator.conf` | Compressed swap in RAM, half the RAM size, zstd |
| `etc/sysctl.d/99-vm-zram-parameters.conf` | Swap tuning recommended for zram |
| `etc/timeshift/timeshift.json` | Timeshift: daily + boot snapshots (keep 5 / 3), home folder excluded |
| `etc/greetd/config.toml` | Login screen: greetd starts the Noctalia Greeter, with the user preselected |
| `etc/pam.d/greetd` | greetd's PAM file plus `pam_kwallet5`, so the login password unlocks KWallet |
| `etc/modprobe.d/v4l2loopback.conf`, `etc/modules-load.d/v4l2loopback.conf` | Virtual camera "Webcam Proxy" (`/dev/video10`): loaded at boot, fed by `webcam-proxy.service` |
| `etc/udev/rules.d/70-corsair-hs80.rules` | Lets the logged-in user read the Corsair HS80 MAX receiver, so `hs80-micmute.py` can turn the flip-up boom into a real mic mute and the volume-wheel press into play / pause |

Placeholders filled in by the install script for the machine it runs on:

| Placeholder | Value |
|---|---|
| `@ROOT_PARTUUID@` | `findmnt -no PARTUUID /` |
| `@TIMESHIFT_DEVICE_UUID@` | the backup device of an existing Timeshift config, otherwise the root file system (`findmnt -no UUID /`) |
| `@HOME@` | your home folder |
| `@USER@` | your user name |

Also done by the script (no file here): enabling services (NetworkManager, Bluetooth, CUPS, OpenLinkHub,
Avahi, cronie for Timeshift, ufw, fstrim, NVIDIA suspend/resume/hibernate, ...), switching the
login screen to greetd (disables the previous display manager, sets up the Noctalia Greeter), hiding the
"Hyprland (uwsm-managed)" and "Plasma (Wayland)" login entries through `NoExtract` in
`/etc/pacman.conf`, and an
optional Windows entry for systemd-boot.

Not in this repo on purpose: Secure Boot keys (`/var/lib/sbctl`), `/etc/fstab`, the
hostname, firewall rules. The install script lists what's left to do by hand.
