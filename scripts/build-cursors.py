#!/usr/bin/env python3
"""Build the Crimson Orbit cursor theme (XCursor) from the shapes defined below.

Near-black glass bodies with a thin, faint crimson edge and a soft glow; crimson fills only
the "something is happening" bits (busy arc, crosshair dot, badges).

    build-cursors.py [OUTPUT_DIR]     default: ./CrimsonOrbit

The environment variables CURSOR_ACCENT, CURSOR_INNER (#rrggbb) and CURSOR_NAME override the
colours and the theme name; scripts/theme-apply.py uses them to build the wallpaper-coloured
CrimsonOrbit-Live theme.

Needs python3 and rsvg-convert (librsvg). Writes OUTPUT_DIR/index.theme and
OUTPUT_DIR/cursors/* (one file per shape, every other cursor name as a symlink).
Works everywhere XCursor does: Hyprland (falls back to XCursor), XWayland, GTK, Qt.
"""
import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile

ACCENT = os.environ.get("CURSOR_ACCENT", "#d73f4e")
INNER = os.environ.get("CURSOR_INNER", "#05090e")          # body: near-black
NAME = os.environ.get("CURSOR_NAME", "Crimson Orbit")
EDGE_OPACITY = 0.6         # crimson edge
EDGE = 0.65                # crimson edge width (in 24-unit space)
LIGHT = "#f2f4f8"          # thin white line between the body and the crimson edge, so the 
LIGHT_W = 0.45             #   cursor stays visible on dark backgrounds (0 = off)
LIGHT_OPACITY = 0.3        # how strong the white line is (1 = solid white)
GLOW_OPACITY = 0.33
ACCENT_OPACITY = 0.8       # arcs, dots, badge symbols
SIZES = [24, 32, 48, 64]   # nominal sizes in the cursor files
FRAMES, FRAME_MS = 12, 60  # busy animations

P = {
    "arrow": "M4.5 2.5L4.5 19L8.6 15.1L11.3 21.2L14 20L11.3 14L17 14Z",
    "hand": "M9.2 3.4c0-.9.7-1.6 1.6-1.6s1.6.7 1.6 1.6v6.4c.3-.6 1-.9 1.7-.7.6.2 1 .7 1 1.3.4-.5 1.1-.7 1.7-.4.5.2.8.7.8 1.2.4-.3 1-.4 1.5-.1.5.3.8.8.8 1.4V17c0 2.8-2.2 5-5 5h-1.8c-1.6 0-3.1-.8-4-2.2l-3.4-5.1c-.4-.7-.3-1.5.4-1.9.6-.4 1.4-.3 1.9.3l1.2 1.4Z",
    "text": "M8 3h3l1 1 1-1h3v2h-2.2v14H16v2h-3l-1-1-1 1H8v-2h2.2V5H8Z",
    "ring": "M12 4a8 8 0 1 0 0.01 0Z",
    "cross": "M12 3.5V9M12 15v5.5M3.5 12H9M15 12h5.5",
    "move": "M12 2l3.2 3.6H13v5.4h5.4V8.8L22 12l-3.6 3.2V13H13v5.4h2.2L12 22l-3.2-3.6H11V13H5.6v2.2L2 12l3.6-3.2V11H11V5.6H8.8Z",
    "ew": "M2.5 12L7.2 7.4v3.1h9.6V7.4L21.5 12l-4.7 4.6v-3.1H7.2v3.1Z",
    "slash": "M6.4 6.4l11.2 11.2",
    "cell": "M10 4h4v6h6v4h-6v6h-4v-6H4v-4h6Z",
    "palm": "M6.4 11.6H18.8V16.2C18.8 19.4 16.2 22 13 22H11.8C8.8 22 6.4 19.6 6.4 16.6Z",
}

# ---- shapes: (fills, strokes, accents)
# fills: [(path, transform)], strokes: [(path, width, transform)] - both get the crimson edge
# outside and an opaque near-black inside; accents: [(path, width or None for a fill,
# transform)] drawn on top in crimson.
def arc(cx, cy, r, start_deg, sweep_deg):
    a0, a1 = math.radians(start_deg), math.radians(start_deg + sweep_deg)
    x0, y0 = cx + r * math.cos(a0), cy + r * math.sin(a0)
    x1, y1 = cx + r * math.cos(a1), cy + r * math.sin(a1)
    return f"M{x0:.3f} {y0:.3f}A{r} {r} 0 {1 if sweep_deg > 180 else 0} 1 {x1:.3f} {y1:.3f}"

def circle(cx, cy, r):
    return f"M{cx - r} {cy}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0Z"

def badge(symbol):
    """Arrow with a small round badge at the bottom right; symbol drawn in crimson."""
    return ([(P["arrow"], ""), (circle(18, 18, 4.2), "")], [], symbol)

SHAPES = {
    "default": ([(P["arrow"], "")], [], []),
    "pointer": ([(P["hand"], "")], [], []),
    "text": ([(P["text"], "")], [], []),
    "vertical-text": ([(P["text"], "rotate(90 12 12)")], [], []),
    "crosshair": ([], [(P["cross"], 2.4, "")], [(circle(12, 12, 1.4), None, "")]),
    "cell": ([(P["cell"], "")], [], []),
    "move": ([(P["move"], "")], [], []),
    "ew-resize": ([(P["ew"], "")], [], []),
    "ns-resize": ([(P["ew"], "rotate(90 12 12)")], [], []),
    "nwse-resize": ([(P["ew"], "rotate(45 12 12)")], [], []),
    "nesw-resize": ([(P["ew"], "rotate(-45 12 12)")], [], []),
    "not-allowed": ([], [(P["ring"] + " " + P["slash"], 2.8, "")], []),
    "grab": ([(P["palm"], "")],
             [("M7.7 12V5.2M10.97 12V4M14.23 12V5.2M17.5 12.5V7.4M8.6 17.2L4.3 11.9", 2.6, "")], []),
    "grabbing": ([(P["palm"], "")],
                 [("M7.8 12V9.6M10.97 12V9.2M14.23 12V9.6M17.4 12.5v-1.8M8.6 17.4L5.2 13.5", 2.8, "")], []),
    "help": badge([("M16.6 16.6a1.5 1.5 0 1 1 2.1 1.4c-.5.2-.7.6-.7 1.1", 1.0, ""), (circle(18, 20.4, 0.55), None, "")]),
    "context-menu": badge([("M15.9 16.7h4.2M15.9 18.2h4.2M15.9 19.7h4.2", 0.9, "")]),
    "copy": badge([("M18 15.7v4.6M15.7 18h4.6", 1.1, "")]),
    "alias": badge([("M16.2 19.8l3.4-3.4M17.3 16.3h2.4v2.4", 1.0, "")]),
    "zoom-in": ([], [(circle(10, 10, 5.6), 2.4, ""), ("M14.4 14.4l5.4 5.4", 3.2, "")],
                [("M7.6 10h4.8M10 7.6v4.8", 1.2, "")]),
    "zoom-out": ([], [(circle(10, 10, 5.6), 2.4, ""), ("M14.4 14.4l5.4 5.4", 3.2, "")],
                 [("M7.6 10h4.8", 1.2, "")]),
}
# animated: name -> function(frame) returning (fills, strokes, accents)
def busy(f):
    return ([], [(P["ring"], 3.2, "")], [(arc(12, 12, 8, -90 + f * 360 / FRAMES, 90), 1.2, "")])

def working(f):
    return ([(P["arrow"], "")], [(circle(18, 18, 3.5), 1.9, "")],
            [(arc(18, 18, 3.5, -90 + f * 360 / FRAMES, 90), 0.9, "")])

ANIMATED = {"wait": busy, "progress": working}

HOTSPOTS = {  # in 24-unit space
    "default": (4.5, 2.5), "progress": (4.5, 2.5), "help": (4.5, 2.5), "context-menu": (4.5, 2.5),
    "copy": (4.5, 2.5), "alias": (4.5, 2.5), "pointer": (10.8, 1.8),
    "grab": (12, 12), "grabbing": (12, 12), "zoom-in": (10, 10), "zoom-out": (10, 10),
}

ALIASES = {
    "default": "left_ptr arrow top_left_arrow",
    "pointer": "hand hand1 hand2 pointing_hand e29285e634086352946a0e7090d73106 9d800788f1b08800ae810202380a0822",
    "text": "xterm ibeam",
    "wait": "watch",
    "progress": "left_ptr_watch half-busy 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599",
    "crosshair": "cross tcross cross_reverse diamond_cross",
    "cell": "plus",
    "move": "fleur all-scroll size_all dnd-move 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f",
    "ew-resize": "col-resize sb_h_double_arrow h_double_arrow size_hor e-resize w-resize left_side right_side split_h 028006030e0e7ebffc7f7070c0600140 14fef782d02440884392942c11205230",
    "ns-resize": "row-resize sb_v_double_arrow v_double_arrow size_ver n-resize s-resize top_side bottom_side split_v 00008160000006810000408080010102 2870a09082c103050810ffdffffe0204",
    "nwse-resize": "size_fdiag bd_double_arrow nw-resize se-resize top_left_corner bottom_right_corner c7088f0f3e6c8088236ef8e1e3e70000",
    "nesw-resize": "size_bdiag fd_double_arrow ne-resize sw-resize top_right_corner bottom_left_corner fcf1c3c7cd4491d801f1e1c78f100000",
    "not-allowed": "no-drop crossed_circle forbidden circle dnd-no-drop dnd-none 03b6e0fcb3499374a867c041f52298f0",
    "grab": "openhand 5aca4d189052212118709018842178c0 9141b49c8149039304290b508d208c40",
    "grabbing": "closedhand 208530c400c041818281048008011002 fcf21c00b30f7e3f83fe0dfd12e71cff",
    "help": "question_arrow whats_this left_ptr_help d9ce0ab605698f320427677b458ad60b 5c6cd98b3f3ebcb1f9c7f1c204630408",
    "copy": "dnd-copy 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872",
    "alias": "link dnd-link 640fb0e74195791501fd1ed57b41487f 3085a0e285430894940527032f8b26df",
}


def svg(shape, size):
    fills, strokes, accents = shape
    tf = lambda t: f' transform="{t}"' if t else ""

    def edge_layer(color, opacity, extra):
        """Outline of every fill and stroke, `extra` wide outside the body."""
        out = [f'<g stroke="{color}" stroke-opacity="{opacity}" fill="none" stroke-linecap="round" stroke-linejoin="round">']
        out += [f'<path d="{d}" stroke-width="{2 * extra}"{tf(t)}/>' for d, t in fills]
        out += [f'<path d="{d}" stroke-width="{w + 2 * extra}"{tf(t)}/>' for d, w, t in strokes]
        return out + ["</g>"]

    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 24 24">',
             '<defs><filter id="glow" x="-50%" y="-50%" width="200%" height="200%">'
             '<feGaussianBlur stdDeviation="0.45"/></filter></defs>',
             f'<g filter="url(#glow)" opacity="{GLOW_OPACITY}">']
    parts += edge_layer(ACCENT, 1, EDGE + LIGHT_W) + ["</g>"]
    parts += edge_layer(ACCENT, EDGE_OPACITY, EDGE + LIGHT_W)   # crimson, outermost
    if LIGHT_W:
        parts += edge_layer(LIGHT, LIGHT_OPACITY, LIGHT_W)                  # light line, inside the crimson
    parts += [f'<path d="{d}" fill="{INNER}"{tf(t)}/>' for d, t in fills]
    parts += [f'<path d="{d}" fill="none" stroke="{INNER}" stroke-width="{w}" stroke-linecap="round" '
              f'stroke-linejoin="round"{tf(t)}/>' for d, w, t in strokes]
    for d, w, t in accents:
        if w is None:
            parts.append(f'<path d="{d}" fill="{ACCENT}" fill-opacity="{ACCENT_OPACITY}"{tf(t)}/>')
        else:
            parts.append(f'<path d="{d}" fill="none" stroke="{ACCENT}" stroke-opacity="{ACCENT_OPACITY}" '
                         f'stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"{tf(t)}/>')
    return "\n".join(parts + ["</svg>"])


def render(shape, size, tmp):
    src, png = os.path.join(tmp, "c.svg"), os.path.join(tmp, "c.rgba")
    with open(src, "w") as f:
        f.write(svg(shape, size))
    # rsvg-convert -> PNG -> raw RGBA via Python's zlib-free path: ask for PNG and decode
    out = subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), src],
                         check=True, capture_output=True).stdout
    return decode_png(out, size)


def decode_png(data, size):
    """Minimal PNG decoder for rsvg-convert's 8-bit RGBA output."""
    import zlib
    pos, idat = 8, b""
    while pos < len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        if kind == b"IDAT":
            idat += data[pos + 8:pos + 8 + length]
        pos += 12 + length
    raw, stride, out, prev = zlib.decompress(idat), size * 4, bytearray(), bytearray(size * 4)
    for y in range(size):
        ftype, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - 4] if i >= 4 else 0
            b = prev[i]
            c = prev[i - 4] if i >= 4 else 0
            if ftype == 1: line[i] = (line[i] + a) & 255
            elif ftype == 2: line[i] = (line[i] + b) & 255
            elif ftype == 3: line[i] = (line[i] + (a + b) // 2) & 255
            elif ftype == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        out += line
        prev = line
    return bytes(out)


def xcursor(images):
    """images: [(nominal, size, xhot, yhot, delay, rgba)] -> XCursor file bytes."""
    header = struct.pack("<4sIII", b"Xcur", 16, 0x10000, len(images))
    toc, chunks, pos = b"", b"", 16 + 12 * len(images)
    for nominal, size, xh, yh, delay, rgba in images:
        pixels = bytearray()
        for i in range(0, len(rgba), 4):          # RGBA -> premultiplied ARGB, little endian
            r, g, b, a = rgba[i:i + 4]
            pixels += struct.pack("<I", (a << 24) | ((r * a // 255) << 16) | ((g * a // 255) << 8) | (b * a // 255))
        chunk = struct.pack("<IIIIIIIII", 36, 0xFFFD0002, nominal, 1, size, size, xh, yh, delay) + bytes(pixels)
        toc += struct.pack("<III", 0xFFFD0002, nominal, pos)
        chunks += chunk
        pos += len(chunk)
    return header + toc + chunks


def main():
    out = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else "CrimsonOrbit")
    if not shutil.which("rsvg-convert"):
        sys.exit("rsvg-convert is missing: sudo pacman -S librsvg")
    cursors = os.path.join(out, "cursors")
    shutil.rmtree(cursors, ignore_errors=True)
    os.makedirs(cursors)
    with open(os.path.join(out, "index.theme"), "w") as f:
        f.write(f"[Icon Theme]\nName={NAME}\nComment=Near-black glass cursors with a faint crimson edge\n")
    with tempfile.TemporaryDirectory() as tmp:
        for name in list(SHAPES) + list(ANIMATED):
            hx, hy = HOTSPOTS.get(name, (12, 12))
            frames = [SHAPES[name]] if name in SHAPES else [ANIMATED[name](f) for f in range(FRAMES)]
            images = []
            for size in SIZES:
                for shape in frames:
                    delay = FRAME_MS if len(frames) > 1 else 0
                    images.append((size, size, round(hx * size / 24), round(hy * size / 24), delay,
                                   render(shape, size, tmp)))
            with open(os.path.join(cursors, name), "wb") as f:
                f.write(xcursor(images))
            for alias in ALIASES.get(name, "").split():
                os.symlink(name, os.path.join(cursors, alias))
    print(f"Built {len(os.listdir(cursors))} cursor names in {out}")


if __name__ == "__main__":
    main()
