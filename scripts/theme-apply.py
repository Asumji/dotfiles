#!/usr/bin/env python3
"""Recolour the Crimson Orbit app theme with Noctalia's current palette.

Noctalia runs this after every palette change (see noctalia-theme/.config/noctalia/
crimson-theme.toml): it renders the palette to ~/.config/noctalia/crimson-palette.json first.

    theme-apply.py                 apply the palette Noctalia rendered last
                                   (the CrimsonOrbit palette if there is none yet)
    theme-apply.py PALETTE.json    apply that palette file instead
    theme-apply.py --check         prove the CrimsonOrbit palette gives back the original
                                   colours exactly (renders everything, writes nothing)
    theme-apply.py --wallpaper PATH   switch Noctalia's desktop widgets and palette style to the
                                   ones saved for this wallpaper (Noctalia's wallpaper_changed
                                   hook runs this)

Settings per wallpaper
----------------------
Every wallpaper has its own desktop widget layout and its own palette style (Settings ->
Theme -> Wallpaper: M3 Tonal Spot, Monochrome, ...), saved in the dotfiles under
noctalia/per-wallpaper/<wallpaper file name>.widgets and .theme. When the wallpaper changes,
the current ones (the [desktop_widgets] part and the PER_WALLPAPER_KEYS of Noctalia's
settings.toml) are saved for the old wallpaper and the ones saved for the new wallpaper are put
in their place. A wallpaper without a saved layout starts with no widgets (see
NEW_WALLPAPER_LAYOUT); without a saved palette style it keeps the current one.

How the colours are mapped
--------------------------
The files under SOURCES are the hand-made Crimson Orbit theme. Every colour in them is tied to
one of Noctalia's palette roles, as it relates to that role in the CrimsonOrbit palette
(noctalia-theme/.config/noctalia/palettes/CrimsonOrbit.json):

  * reds and pinks           -> primary            (accent, borders, selection, links)
  * navy greys, by lightness -> surface, surface_container, outline_variant,
                                on_surface_variant, on_surface
  * pure greys/white/black, the success/warning/error colours and unrelated hues stay as they are

Greys keep their difference to their role (lightness, tint), so "the window background, a
bit lighter" stays exactly that. Accent colours keep their own lightness (so white text on a
selection stays readable) and take the hue of the new primary colour, with its colourfulness
(softened). With the CrimsonOrbit palette every colour comes out exactly as before (--check).
"""
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile

HOME = os.path.expanduser("~")
DOTFILES = os.environ.get("DOTFILES", os.path.join(HOME, "dotfiles"))
REFERENCE = os.path.join(DOTFILES, "noctalia-theme/.config/noctalia/palettes/CrimsonOrbit.json")
RENDERED = os.path.join(HOME, ".config/noctalia/crimson-palette.json")

# (template in the dotfiles, file it becomes, colour notations in it)
SOURCES = [
    ("apptheme/config/kdeglobals", "~/.config/kdeglobals", "kde"),
    ("apptheme/local-share/color-schemes/CrimsonOrbit.colors", "~/.local/share/color-schemes/CrimsonOrbit.colors", "kde"),
    ("apptheme/config/Kvantum/CrimsonOrbit/CrimsonOrbit.kvconfig", "~/.config/Kvantum/CrimsonOrbit/CrimsonOrbit.kvconfig", "hex"),
    ("apptheme/config/Kvantum/CrimsonOrbit/CrimsonOrbit.svg", "~/.config/Kvantum/CrimsonOrbit/CrimsonOrbit.svg", "hex"),
    ("theme/hypr-colors.lua", "~/.config/hypr/conf/theme_colors.lua", "hypr"),
    ("theme/luciole-colors.toml", "~/.config/luciole/colors.toml", "hex"),
]
HYPR_OUTPUT = "~/.config/hypr/conf/theme_colors.lua"

# Cursor: rebuilt (scripts/build-cursors.py) when its two colours change
CURSOR_ACCENT, CURSOR_INNER = "#d73f4e", "#05090e"
CURSOR_THEME = "CrimsonOrbit-Live"
CURSOR_DIR = os.path.join(HOME, ".local/share/icons", CURSOR_THEME)

# Desktop widgets per wallpaper
LAYOUTS = os.path.join(DOTFILES, "noctalia/per-wallpaper")
OLD_LAYOUTS = os.path.join(DOTFILES, "noctalia/desktop-widgets")   # before palette styles were saved too
PER_WALLPAPER_KEYS = [("theme", "wallpaper_scheme")]   # (table, key) in settings.toml


def log(message):
    """Append to ~/.local/state/noctalia/crimson-theme.log (hooks have no terminal)."""
    import time
    try:
        with open(os.path.join(NOCTALIA_STATE, "crimson-theme.log"), "a") as f:
            f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + message + "\n")
    except OSError:
        pass

def set_scheme_live(value, text):
    """Palette style through Noctalia's IPC, so its Settings window shows the new one too (an
    edit of settings.toml alone isn't picked up there). Only while the palette comes from the
    wallpaper; returns False to fall back to editing the file."""
    if value is None or get_key(text, "theme", "source") != '"wallpaper"':
        log(f"palette style {value}: not through IPC (theme source is {get_key(text, 'theme', 'source')})")
        return False
    cmd = ["noctalia", "msg", "color-scheme-set", "wallpaper", value.strip('"')]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=10)
        log(f"{' '.join(cmd)} -> exit {r.returncode}: {(r.stdout + r.stderr).strip()}")
        return r.returncode == 0
    except (OSError, subprocess.SubprocessError) as e:
        log(f"{' '.join(cmd)} -> {e}")
        return False

LIVE_SETTERS = {("theme", "wallpaper_scheme"): set_scheme_live}

def wait_for_key(table, key, value, timeout=3.0):
    """Until Noctalia has saved table.key = value to settings.toml."""
    import time
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        try:
            if get_key(open(SETTINGS).read(), table, key) == value:
                return
        except OSError:
            pass
        time.sleep(0.05)
NOCTALIA_STATE = os.environ.get("NOCTALIA_STATE_HOME") or os.path.join(
    os.environ.get("XDG_STATE_HOME") or os.path.join(HOME, ".local/state"), "noctalia")
SETTINGS = os.path.join(NOCTALIA_STATE, "settings.toml")
LAST_WALLPAPER = os.path.join(NOCTALIA_STATE, "crimson-widgets-wallpaper")   # which layout is shown
NEW_WALLPAPER_LAYOUT = "empty"    # wallpaper without a saved layout: "empty" or "keep" (copy the current one)

# Wallpapers whose app colours are fixed to a palette instead of Noctalia's (wallpaper file name ->
# palette name in noctalia-theme/.config/noctalia/palettes/). The Crimson Orbit wallpaper keeps
# the original red look, whatever palette Noctalia makes from it for the shell.
WALLPAPER_PALETTES = {"CrimsonOrbit.jpg": "CrimsonOrbit"}

ACCENT_ROLES = ["primary"]
NEUTRAL_ROLES = ["surface", "surface_container", "outline_variant", "on_surface_variant", "on_surface"]
KEEP = {"#ff5c6c", "#5fd39a", "#f0b35a",    # error / success / warning: keep their meaning
        "#5a1a24", "#ffd9dc"}               # ... and Luciole's error boxes
NEUTRAL_CHROMA = 0.06                       # below this a colour counts as a (tinted) grey
ACCENT_HUE_RANGE = 45                       # degrees around the accent's hue


# ---------------------------------------------------------------- colour maths (OKLab / OKLCH)
def _lin(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def _gam(c):
    c = 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    return c * 255

def to_oklch(rgb):
    r, g, b = (_lin(v) for v in rgb)
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return L, math.hypot(A, B), math.degrees(math.atan2(B, A)) % 360

def _oklch_to_lin(L, C, H):
    A, B = C * math.cos(math.radians(H)), C * math.sin(math.radians(H))
    l = (L + 0.3963377774 * A + 0.2158037573 * B) ** 3
    m = (L - 0.1055613458 * A - 0.0638541728 * B) ** 3
    s = (L - 0.0894841775 * A - 1.2914855480 * B) ** 3
    return (4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)

def from_oklch(L, C, H):
    L = min(max(L, 0.0), 1.0)
    for _ in range(40):                      # out of gamut: lower the colourfulness
        lin = _oklch_to_lin(L, C, H)
        if all(-1e-6 <= v <= 1 + 1e-6 for v in lin):
            break
        C *= 0.95
    return tuple(max(0, min(255, round(_gam(min(max(v, 0.0), 1.0))))) for v in lin)

def hue_diff(a, b):
    return (a - b + 180) % 360 - 180

def parse_hex(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

def to_hex(rgb):
    return "#%02x%02x%02x" % rgb


# ---------------------------------------------------------------- mapping
class Mapper:
    def __init__(self, ref, new, force=False):
        self.force = force                    # --check: run the maths even for unchanged roles
        self.ref = {k: parse_hex(v) for k, v in ref.items() if isinstance(v, str) and v.startswith("#")}
        self.new = {k: parse_hex(v) for k, v in new.items() if isinstance(v, str) and v.startswith("#")}
        self.cache = {}

    def role_for(self, rgb):
        """The palette role this Crimson Orbit colour belongs to, or None to keep it."""
        if to_hex(rgb) in KEEP or rgb[0] == rgb[1] == rgb[2]:
            return None
        L, C, H = to_oklch(rgb)
        if C < NEUTRAL_CHROMA:
            return min(NEUTRAL_ROLES, key=lambda r: abs(to_oklch(self.ref[r])[0] - L))
        for role in ACCENT_ROLES:
            if abs(hue_diff(H, to_oklch(self.ref[role])[2])) <= ACCENT_HUE_RANGE:
                return role
        return None

    def __call__(self, rgb):
        if rgb in self.cache:
            return self.cache[rgb]
        out = rgb
        role = self.role_for(rgb)
        if role and self.new.get(role) and (self.force or self.new[role] != self.ref[role]):
            Lb, Cb, Hb = to_oklch(self.ref[role])
            Ln, Cn, Hn = to_oklch(self.new[role])
            Lt, Ct, Ht = to_oklch(rgb)
            if role in ACCENT_ROLES:
                # accents keep their own lightness (so text on them stays readable) and take
                # the new accent's hue; colourfulness follows it, softened (square root)
                L = Lt
                C = Ct * math.sqrt(Cn / Cb)
            else:
                # greys move with the palette's greys (lightness, tint)
                L = Ln + (Lt - Lb)
                C = Ct * Cn / Cb if Cb > 0.02 else Ct + (Cn - Cb)
            C = min(max(C, 0.0), max(Ct * 2.5, 0.05))
            out = from_oklch(L, C, Hn + hue_diff(Ht, Hb))
        self.cache[rgb] = out
        return out


# Colour notations used in the source files
HYPR = [
    # rgba(rrggbbaa) and 0xAARRGGBB / 0xRRGGBB
    (re.compile(r"rgba\(([0-9a-fA-F]{6})([0-9a-fA-F]{2})\)"),
     lambda m, f: "rgba(%s%s)" % (to_hex(f(parse_hex(m[1])))[1:], m[2])),
    (re.compile(r"\b0x([0-9a-fA-F]{2})([0-9a-fA-F]{6})\b"),
     lambda m, f: "0x%s%s" % (m[1], to_hex(f(parse_hex(m[2])))[1:])),
    (re.compile(r"\b0x([0-9a-fA-F]{6})\b"),
     lambda m, f: "0x" + to_hex(f(parse_hex(m[1])))[1:]),
]
HEX = [
    # #rrggbb, #rrggbbaa, #rgb
    (re.compile(r"#([0-9a-fA-F]{6})([0-9a-fA-F]{2})?\b"),
     lambda m, f: to_hex(f(parse_hex(m[1]))) + (m[2] or "")),
    (re.compile(r"#([0-9a-fA-F])([0-9a-fA-F])([0-9a-fA-F])\b"),
     lambda m, f: to_hex(f(tuple(int(c * 2, 16) for c in m.groups())))),
]
KDE = [
    # Key=R,G,B
    (re.compile(r"(?m)(?<==)(\d{1,3}),(\d{1,3}),(\d{1,3})$"),
     lambda m, f: "%d,%d,%d" % f(tuple(int(v) for v in m.groups()))),
]

PATTERNS = {"hypr": HYPR + HEX, "hex": HEX, "kde": KDE + HEX}

def recolour(text, mapper, kind):
    def sub(regex, render):
        def repl(m):
            new = render(m, mapper)
            # unchanged colour: keep the original spelling (case, #fff) so the file stays identical
            return m[0] if new.lower() == render(m, lambda c: c).lower() else new
        return regex.sub(repl, text)
    for regex, render in PATTERNS[kind]:
        text = sub(regex, render)
    return text


# ---------------------------------------------------------------- helpers
def load_palette(path):
    with open(path) as f:
        data = json.load(f)
    if "colors" in data:                      # rendered by Noctalia (crimson-theme.json.in)
        return data["colors"]
    return data.get("dark", data)             # a palette file like CrimsonOrbit.json

def write_if_changed(path, text):
    path = os.path.expanduser(path)
    try:
        with open(path) as f:
            if f.read() == text:
                return False
    except FileNotFoundError:
        pass
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(text)
    os.replace(tmp, path)
    return True

def run(*cmd):
    try:
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
    except (OSError, subprocess.SubprocessError):
        pass

def rebuild_cursor(accent, inner):
    stamp = os.path.join(CURSOR_DIR, ".colours")
    want = f"{accent} {inner}\n"
    try:
        if open(stamp).read() == want:
            return False
    except OSError:
        pass
    parent = os.path.dirname(CURSOR_DIR)
    os.makedirs(parent, exist_ok=True)
    build = tempfile.mkdtemp(prefix=".crimson-cursor-", dir=parent)
    env = dict(os.environ, CURSOR_ACCENT=accent, CURSOR_INNER=inner, CURSOR_NAME="Crimson Orbit (live)")
    result = subprocess.run([sys.executable, os.path.join(DOTFILES, "scripts/build-cursors.py"), build],
                            env=env, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    if result.returncode != 0:
        shutil.rmtree(build, ignore_errors=True)
        print("cursor build failed:", result.stderr.strip(), file=sys.stderr)
        return False
    with open(os.path.join(build, ".colours"), "w") as f:
        f.write(want)
    old = CURSOR_DIR + ".old"
    shutil.rmtree(old, ignore_errors=True)
    if os.path.isdir(CURSOR_DIR) and not os.path.islink(CURSOR_DIR):
        os.rename(CURSOR_DIR, old)
    os.rename(build, CURSOR_DIR)
    shutil.rmtree(old, ignore_errors=True)
    return True


# ---------------------------------------------------------------- desktop widgets per wallpaper
HEADER = re.compile(r"^\s*\[([^\[\]]+)\]\s*$")

def split_widgets(text):
    """(lines outside [desktop_widgets...], the [desktop_widgets...] lines, insert position)"""
    rest, block, pos, table = [], [], None, None
    for line in text.splitlines(keepends=True):
        m = HEADER.match(line)
        if m:
            table = m[1].strip()
        if table == "desktop_widgets" or (table or "").startswith("desktop_widgets."):
            if pos is None:
                pos = len(rest)
            block.append(line)
        else:
            rest.append(line)
    return rest, "".join(block), len(rest) if pos is None else pos

def empty_layout(block):
    """The current layout without any widgets (keeps the grid settings)."""
    out, skip = [], False
    for line in block.splitlines(keepends=True):
        m = HEADER.match(line)
        if m:
            skip = m[1].strip().startswith("desktop_widgets.widget.")
        if skip:
            continue
        out.append("widget_order = [ ]\n" if line.startswith("widget_order") else line)
    return "".join(out)

def get_key(text, table, key):
    current = None
    for line in text.splitlines():
        m = HEADER.match(line)
        if m:
            current = m[1].strip()
        elif current == table:
            k, sep, v = line.partition("=")
            if sep and k.strip() == key:
                return v.strip()
    return None

def set_key(text, table, key, value):
    """Set (value = TOML text) or remove (value None) table.key, keeping everything else."""
    lines, out, current, done, header_at = text.splitlines(keepends=True), [], None, False, None
    for line in lines:
        m = HEADER.match(line)
        if m:
            current = m[1].strip()
            if current == table:
                header_at = len(out)
        elif current == table:
            k, sep, _ = line.partition("=")
            if sep and k.strip() == key:
                done = True
                if value is not None:
                    out.append(line[:len(line) - len(line.lstrip())] + f"{key} = {value}\n")
                continue
        out.append(line)
    if not done and value is not None:
        if header_at is None:
            out.append(f"\n[{table}]\n")
            header_at = len(out) - 1
        out.insert(header_at + 1, f"{key} = {value}\n")
    return "".join(out)

def read_theme_file(path):
    values = {}
    try:
        for line in open(path):
            k, sep, v = line.partition("=")
            if sep and "." in k:
                table, key = k.strip().rsplit(".", 1)
                values[(table, key)] = v.strip()
    except OSError:
        return None
    return values

def switch_widgets(wallpaper):
    import fcntl
    name = os.path.basename(wallpaper)
    if not name or not os.path.exists(SETTINGS):
        return 0
    if os.path.isdir(OLD_LAYOUTS) and not os.path.exists(LAYOUTS):
        os.rename(OLD_LAYOUTS, LAYOUTS)
    os.makedirs(LAYOUTS, exist_ok=True)
    # the hook runs once per monitor, often at the same time: one at a time
    with open(os.path.join(NOCTALIA_STATE, ".crimson-widgets.lock"), "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        try:
            last = open(LAST_WALLPAPER).read().strip()
        except OSError:
            last = ""
        if last == name:
            return 0
        log(f"wallpaper {last or '-'} -> {name}")
        text = open(SETTINGS).read()
        rest, block, pos = split_widgets(text)
        if last:
            write_if_changed(os.path.join(LAYOUTS, last + ".widgets"), block)
            write_if_changed(os.path.join(LAYOUTS, last + ".theme"), "".join(
                f"{t}.{k} = {get_key(text, t, k)}\n" for t, k in PER_WALLPAPER_KEYS
                if get_key(text, t, k) is not None))
        saved = os.path.join(LAYOUTS, name + ".widgets")
        if os.path.exists(saved):
            new_block = open(saved).read()
        else:
            new_block = block if NEW_WALLPAPER_LAYOUT == "keep" else empty_layout(block)
        if new_block and not new_block.endswith("\n\n"):
            new_block = new_block.rstrip("\n") + "\n\n"

        # Settings with a live setter first: Noctalia saves its whole settings.toml when they
        # change, so the file edits below must come after (and start from the file it saved)
        saved_theme = read_theme_file(os.path.join(LAYOUTS, name + ".theme")) or {}
        to_change = [(t, k) for t, k in PER_WALLPAPER_KEYS        # no saved value: keep the current one
                     if (t, k) in saved_theme and saved_theme[(t, k)] != get_key(text, t, k)]
        log(f"saved for {name}: {saved_theme}; current: {[get_key(text, t, k) for t, k in PER_WALLPAPER_KEYS]}")
        for t, k in list(to_change):
            setter = LIVE_SETTERS.get((t, k))
            if setter and setter(saved_theme[(t, k)], text):
                to_change.remove((t, k))
                wait_for_key(t, k, saved_theme[(t, k)])

        rest, _, pos = split_widgets(open(SETTINGS).read())
        new_text = "".join(rest[:pos]) + new_block + "".join(rest[pos:])
        for t, k in to_change:
            new_text = set_key(new_text, t, k, saved_theme[(t, k)])
        write_if_changed(SETTINGS, new_text)
        with open(LAST_WALLPAPER, "w") as f:
            f.write(name + "\n")
    print(f"Saved the desktop widgets and palette style for {last or '-'}, loaded the ones for {name}")
    return 0


# ---------------------------------------------------------------- main
def render_all(mapper):
    out = {}
    for src, dest, kind in SOURCES:
        with open(os.path.join(DOTFILES, src)) as f:
            orig = f.read()
        out[dest] = (orig, recolour(orig, mapper, kind))
    return out

def main():
    args = sys.argv[1:]
    if args[:1] == ["--wallpaper"]:
        return switch_widgets(args[1] if len(args) > 1 else os.environ.get("NOCTALIA_WALLPAPER_PATH", ""))

    ref = load_palette(REFERENCE)

    if args[:1] == ["--check"]:
        # every colour goes through the full mapping, as if the palette had changed
        bad = [dest for dest, (orig, new) in render_all(Mapper(ref, ref, force=True)).items() if orig != new]
        for dest in bad:
            print("DIFFERS:", dest)
        print(f"{len(bad)} file(s) differ" if bad else "OK: the CrimsonOrbit palette reproduces every file exactly")
        return 1 if bad else 0

    path = args[0] if args else (RENDERED if os.path.exists(RENDERED) else REFERENCE)
    try:
        image = os.path.basename(json.load(open(path)).get("image", ""))
    except (OSError, ValueError, AttributeError):
        image = ""
    if image in WALLPAPER_PALETTES:
        path = os.path.join(os.path.dirname(REFERENCE), WALLPAPER_PALETTES[image] + ".json")
    mapper = Mapper(ref, load_palette(path))

    changed = [dest for dest, (_, new) in render_all(mapper).items() if write_if_changed(dest, new)]
    if HYPR_OUTPUT in changed and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        run("hyprctl", "reload")

    accent, inner = to_hex(mapper(parse_hex(CURSOR_ACCENT))), to_hex(mapper(parse_hex(CURSOR_INNER)))
    if rebuild_cursor(accent, inner):
        changed.append(CURSOR_DIR)
        if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
            # same name and size: Hyprland only re-reads the files after switching away and back
            run("hyprctl", "setcursor", "Adwaita", "24")
            run("hyprctl", "setcursor", CURSOR_THEME, "24")

    print(f"Palette: {path}")
    print("Updated: " + (", ".join(c.replace(HOME, "~") for c in changed) if changed else "nothing (already up to date)"))
    if any("Kvantum" in c or "kdeglobals" in c or "color-schemes" in c for c in changed):
        print("Restart open Qt/KDE apps (EasyEffects, ...) to see their new colours.")
    return 0

if __name__ == "__main__":
    sys.exit(main())
