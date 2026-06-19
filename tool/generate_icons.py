#!/usr/bin/env python3
"""Generate platform app icons for the Talk app.

Usage:
    python3 tool/generate_icons.py            # draw master if missing, then fan out
    python3 tool/generate_icons.py --redraw   # always redraw the master icon

The master icon lives at ``assets/app_icon.png`` (1024x1024). To use your own
artwork, drop a square PNG there and run this script again (without --redraw):
every platform icon set is regenerated from it.

Requires: Pillow  (pip install Pillow)
"""

import argparse
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MASTER = os.path.join(ROOT, "assets", "app_icon.png")

# Brand palette: cyan/teal on the left flowing to green on the right.
TEAL = (18, 226, 206)
GREEN = (62, 236, 92)
BG_SQUIRCLE = (4, 14, 11)
BG_CORNER = (0, 0, 0)


def _lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def _hgradient(size, c1, c2):
    """Horizontal gradient image, c1 (left) -> c2 (right)."""
    row = Image.new("RGB", (size, 1))
    px = row.load()
    for x in range(size):
        px[x, 0] = _lerp(c1, c2, x / (size - 1))
    return row.resize((size, size))


def _rounded_rect_mask(size, radius):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)
    return m


def draw_master(out_path, size=1024):
    """Render a faithful recreation of the Talk icon at ``size`` px."""
    ss = 2  # supersample for smooth edges
    S = size * ss
    cx = cy = S / 2

    # --- background: black canvas with a dark rounded squircle on top --------
    img = Image.new("RGB", (S, S), BG_CORNER)
    squircle = Image.new("RGB", (S, S), BG_SQUIRCLE)
    img.paste(squircle, (0, 0), _rounded_rect_mask(S, int(S * 0.22)))

    grad = _hgradient(S, TEAL, GREEN)

    # --- glowing ring --------------------------------------------------------
    ring_r = S * 0.34
    ring_w = int(S * 0.05)
    ring_mask = Image.new("L", (S, S), 0)
    rd = ImageDraw.Draw(ring_mask)
    rd.ellipse(
        [cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r],
        outline=255,
        width=ring_w,
    )

    # outer + inner glow: blurred copies of the ring, additively composited
    for blur, alpha in ((int(S * 0.045), 150), (int(S * 0.018), 200)):
        glow = ring_mask.filter(ImageFilter.GaussianBlur(blur))
        glow = glow.point(lambda v: int(v * alpha / 255))
        img.paste(grad, (0, 0), glow)
    # crisp ring core
    img.paste(grad, (0, 0), ring_mask)

    # --- particle trail along the ring (denser on the green/right side) ------
    rnd = random.Random(7)
    parts = Image.new("L", (S, S), 0)
    pd = ImageDraw.Draw(parts)
    for _ in range(220):
        ang = rnd.uniform(0, 2 * math.pi)
        # bias density toward the right half
        if math.cos(ang) < 0 and rnd.random() < 0.5:
            continue
        rr = ring_r * rnd.uniform(1.02, 1.28)
        x = cx + rr * math.cos(ang)
        y = cy + rr * math.sin(ang)
        dot = S * rnd.uniform(0.002, 0.006)
        a = int(rnd.uniform(60, 210))
        pd.ellipse([x - dot, y - dot, x + dot, y + dot], fill=a)
    parts = parts.filter(ImageFilter.GaussianBlur(int(S * 0.002)))
    img.paste(grad, (0, 0), parts)

    # --- speech-bubble tail at the lower-left of the ring --------------------
    tail = Image.new("L", (S, S), 0)
    td = ImageDraw.Draw(tail)
    ta = math.radians(133)  # lower-left
    bx, by = cx + ring_r * math.cos(ta), cy + ring_r * math.sin(ta)
    td.polygon(
        [
            (bx - S * 0.02, by - S * 0.01),
            (bx + S * 0.02, by + S * 0.02),
            (bx - S * 0.06, by + S * 0.075),
        ],
        fill=255,
    )
    for blur, alpha in ((int(S * 0.02), 160), (0, 255)):
        g = tail.filter(ImageFilter.GaussianBlur(blur)) if blur else tail
        g = g.point(lambda v: int(v * alpha / 255))
        img.paste(grad, (0, 0), g)

    # --- centered audio waveform bars ---------------------------------------
    heights = [0.30, 0.46, 0.70, 1.00, 0.66, 0.50, 0.34]
    n = len(heights)
    bar_w = S * 0.046
    gap = S * 0.034
    total = n * bar_w + (n - 1) * gap
    x0 = cx - total / 2
    max_h = S * 0.40

    bars_mask = Image.new("L", (S, S), 0)
    bd = ImageDraw.Draw(bars_mask)
    for i, h in enumerate(heights):
        bh = max_h * h
        left = x0 + i * (bar_w + gap)
        bd.rounded_rectangle(
            [left, cy - bh / 2, left + bar_w, cy + bh / 2],
            radius=bar_w / 2,
            fill=255,
        )
    for blur, alpha in ((int(S * 0.012), 150), (0, 255)):
        g = bars_mask.filter(ImageFilter.GaussianBlur(blur)) if blur else bars_mask
        g = g.point(lambda v: int(v * alpha / 255))
        img.paste(grad, (0, 0), g)

    img = img.resize((size, size), Image.LANCZOS)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    img.save(out_path)
    print(f"drew master icon -> {os.path.relpath(out_path, ROOT)} ({size}px)")


def _load_master():
    im = Image.open(MASTER).convert("RGB")
    if im.width != im.height:
        s = min(im.size)
        im = im.crop((0, 0, s, s))
    return im


def _resize(master, px):
    return master.resize((px, px), Image.LANCZOS)


def _save(master, rel_path, px):
    p = os.path.join(ROOT, rel_path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    _resize(master, px).save(p)
    print(f"  {rel_path}  ({px}px)")


ANDROID_DENSITIES = (
    ("mdpi", 48, 108),
    ("hdpi", 72, 162),
    ("xhdpi", 96, 216),
    ("xxhdpi", 144, 324),
    ("xxxhdpi", 192, 432),
)


def _android_foreground(master, px, scale=0.86, lo=12, hi=80):
    """Glyph-only foreground for the Android adaptive icon.

    Keys the (near-black) background out of the artwork by luminance so only
    the glowing ring / waveform remain, then centers it inside a transparent
    108dp-equivalent canvas within the adaptive-icon safe zone.
    """
    gray = master.convert("L")
    alpha = gray.point(
        lambda v: 0 if v <= lo else (255 if v >= hi else int((v - lo) / (hi - lo) * 255))
    )
    glyph = master.convert("RGBA")
    glyph.putalpha(alpha)

    canvas = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    s = int(px * scale)
    g = glyph.resize((s, s), Image.LANCZOS)
    canvas.paste(g, ((px - s) // 2, (px - s) // 2), g)
    return canvas


def _generate_android_adaptive(master):
    """Adaptive icon = solid black background layer + glyph foreground.

    This is what makes the launcher fill the whole icon shape with black
    (instead of wrapping the legacy square in a white plate) and float the
    glyph on top — the Huddle-style layout.
    """
    print("Android adaptive icon:")
    for folder, _, fg_px in ANDROID_DENSITIES:
        rel = f"android/app/src/main/res/mipmap-{folder}/ic_launcher_foreground.png"
        p = os.path.join(ROOT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        _android_foreground(master, fg_px).save(p)
        print(f"  {rel}  ({fg_px}px)")

    colors = os.path.join(ROOT, "android/app/src/main/res/values/colors.xml")
    with open(colors, "w") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            "<resources>\n"
            '    <color name="ic_launcher_background">#000000</color>\n'
            "</resources>\n"
        )
    print("  android/app/src/main/res/values/colors.xml")

    anydpi = os.path.join(ROOT, "android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml")
    os.makedirs(os.path.dirname(anydpi), exist_ok=True)
    adaptive = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        "</adaptive-icon>\n"
    )
    with open(anydpi, "w") as f:
        f.write(adaptive)
    print("  android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml")
    # round-mask launchers reuse the same adaptive definition
    anydpi_round = os.path.join(
        ROOT, "android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml"
    )
    with open(anydpi_round, "w") as f:
        f.write(adaptive)
    print("  android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml")


def generate(master):
    # Android legacy bitmaps (used on pre-Android 8 only)
    print("Android:")
    for folder, px, _ in ANDROID_DENSITIES:
        _save(master, f"android/app/src/main/res/mipmap-{folder}/ic_launcher.png", px)

    _generate_android_adaptive(master)

    # iOS (opaque, no alpha)
    print("iOS:")
    ios = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for name, px in (
        ("Icon-App-20x20@1x.png", 20),
        ("Icon-App-20x20@2x.png", 40),
        ("Icon-App-20x20@3x.png", 60),
        ("Icon-App-29x29@1x.png", 29),
        ("Icon-App-29x29@2x.png", 58),
        ("Icon-App-29x29@3x.png", 87),
        ("Icon-App-40x40@1x.png", 40),
        ("Icon-App-40x40@2x.png", 80),
        ("Icon-App-40x40@3x.png", 120),
        ("Icon-App-60x60@2x.png", 120),
        ("Icon-App-60x60@3x.png", 180),
        ("Icon-App-76x76@1x.png", 76),
        ("Icon-App-76x76@2x.png", 152),
        ("Icon-App-83.5x83.5@2x.png", 167),
        ("Icon-App-1024x1024@1x.png", 1024),
    ):
        _save(master, f"{ios}/{name}", px)

    # macOS
    print("macOS:")
    mac = "macos/Runner/Assets.xcassets/AppIcon.appiconset"
    for px in (16, 32, 64, 128, 256, 512, 1024):
        _save(master, f"{mac}/app_icon_{px}.png", px)

    # Web
    print("Web:")
    _save(master, "web/favicon.png", 16)
    _save(master, "web/icons/Icon-192.png", 192)
    _save(master, "web/icons/Icon-512.png", 512)
    _save(master, "web/icons/Icon-maskable-192.png", 192)
    _save(master, "web/icons/Icon-maskable-512.png", 512)

    # Windows .ico (multi-resolution)
    print("Windows:")
    win = os.path.join(ROOT, "windows/runner/resources/app_icon.ico")
    os.makedirs(os.path.dirname(win), exist_ok=True)
    master.save(win, sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("  windows/runner/resources/app_icon.ico  (multi-size)")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--redraw", action="store_true", help="always redraw the master icon")
    args = ap.parse_args()

    if args.redraw or not os.path.exists(MASTER):
        draw_master(MASTER)
    else:
        print(f"using existing master: {os.path.relpath(MASTER, ROOT)}")

    generate(_load_master())
    print("done.")


if __name__ == "__main__":
    main()
