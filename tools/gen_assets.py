#!/usr/bin/env python3
"""Generate BatteryBot Pro bitmap assets: launcher icons, status-bar icons,
widget rings/bars/previews and the in-app mark.

Run from the repo root:

    python3 tools/gen_assets.py

Requires Pillow. Everything generated here is checked in, so a normal build
never needs Python.
"""
from __future__ import annotations

import math
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
FONTS = ROOT / "assets/fonts"
DESIGN = ROOT / "design"
IMAGES = ROOT / "assets/images"

SORA_BOLD = str(FONTS / "Sora-700.ttf")
SORA_BLACK = str(FONTS / "Sora-800.ttf")
SORA_SEMI = str(FONTS / "Sora-600.ttf")
MANROPE_BOLD = str(FONTS / "Manrope-700.ttf")
MANROPE_SEMI = str(FONTS / "Manrope-600.ttf")

INK = (10, 14, 12, 255)
INK_SOFT = (18, 24, 20, 255)
PAPER = (244, 247, 238, 255)
LIME = (201, 243, 74, 255)       # #C9F34A
LIME_HI = (222, 255, 112, 255)   # #DEFF70
MINT = (70, 224, 166, 255)       # #46E0A6
MINT_HI = (120, 239, 196, 255)
AMBER = (245, 194, 75, 255)      # #F5C24B
CORAL = (255, 107, 94, 255)      # #FF6B5E
WHITE = (255, 255, 255, 255)


def ensure(path: Path) -> None:
    path.mkdir(parents=True, exist_ok=True)


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def level_color(level: int, alpha: int = 255):
    if level >= 50:
        c = LIME
    elif level >= 20:
        c = AMBER
    else:
        c = CORAL
    return (c[0], c[1], c[2], alpha)


def gradient_3(c0, c1, c2, t):
    if t < 0.5:
        return lerp(c0, c1, t * 2)
    return lerp(c1, c2, (t - 0.5) * 2)


# --------------------------------------------------------------------------
# Brand mark: an open gauge ring with a lightning bolt. Drawn on a square
# transparent canvas of any size, using 4x supersampling for clean edges.
# --------------------------------------------------------------------------
def draw_mark(size: int = 1024, with_background: bool = False) -> Image.Image:
    S = 3
    W = size * S
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    if with_background:
        # Deep ink rounded square with a soft green glow from below.
        bg = Image.new("RGBA", (W, W), INK)
        glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        cx, cy = W * 0.5, W * 0.58
        for i in range(40, 0, -1):
            r = W * 0.78 * i / 40
            a = int(46 * (1 - i / 40) ** 1.6)
            gd.ellipse([cx - r, cy - r * 0.82, cx + r, cy + r * 0.82], fill=(70, 224, 166, a))
        bg = Image.alpha_composite(bg, glow)
        # subtle top-left sheen
        sheen = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sheen)
        sd.ellipse([-W * 0.35, -W * 0.5, W * 0.75, W * 0.35], fill=(201, 243, 74, 16))
        bg = Image.alpha_composite(bg, sheen)
        mask = Image.new("L", (W, W), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, W - 1, W - 1], radius=int(W * 0.235), fill=255)
        img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        img.paste(bg, (0, 0), mask)
        d = ImageDraw.Draw(img)
        scale = 0.74
    else:
        scale = 1.0

    cx = cy = W / 2
    R = W * 0.305 * scale          # ring centre-line radius
    T = W * 0.098 * scale          # ring thickness
    start_deg, sweep_deg = 136.0, 268.0

    def pt(angle_deg, radius):
        a = math.radians(angle_deg)
        return (cx + radius * math.cos(a), cy + radius * math.sin(a))

    # Ring: many small segments for a smooth LIME -> MINT gradient.
    steps = 220
    for i in range(steps):
        t0 = i / steps
        t1 = (i + 1.3) / steps
        a0 = start_deg + sweep_deg * t0
        a1 = start_deg + sweep_deg * min(t1, 1.0)
        col = gradient_3(LIME_HI, LIME, MINT, t0)
        d.arc(
            [cx - R - T / 2, cy - R - T / 2, cx + R + T / 2, cy + R + T / 2],
            start=a0, end=a1, fill=col, width=int(T),
        )
    # Round caps.
    for ang, tt in ((start_deg, 0.0), (start_deg + sweep_deg, 1.0)):
        px, py = pt(ang, R)
        col = gradient_3(LIME_HI, LIME, MINT, tt)
        rr = T / 2
        d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=col)

    # Lightning bolt.
    bolt = [
        (0.085, -0.235), (-0.155, 0.035), (-0.025, 0.035),
        (-0.085, 0.245), (0.165, -0.055), (0.03, -0.055),
    ]
    pts = [(cx + x * W * scale, cy + y * W * scale) for x, y in bolt]
    # soft glow behind the bolt
    glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.polygon(pts, fill=(222, 255, 112, 70))
    from PIL import ImageFilter
    glow = glow.filter(ImageFilter.GaussianBlur(radius=W * 0.028))
    img = Image.alpha_composite(img, glow)
    d = ImageDraw.Draw(img)
    d.polygon(pts, fill=PAPER)

    return img.resize((size, size), Image.LANCZOS)


def save(img: Image.Image, path: Path) -> None:
    ensure(path.parent)
    img.save(path, "PNG", optimize=True)


# --------------------------------------------------------------------------
# Launcher icons
# --------------------------------------------------------------------------
def gen_launcher() -> None:
    master = draw_mark(1024, with_background=True)
    save(master, DESIGN / "icon-1024.png")
    save(master.resize((512, 512), Image.LANCZOS), DESIGN / "icon-512.png")

    fg = draw_mark(1024, with_background=False)
    save(fg, DESIGN / "icon-foreground-1024.png")
    save(fg.resize((256, 256), Image.LANCZOS), IMAGES / "mark.png")

    legacy_sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    adaptive_sizes = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}

    for dpi, px in legacy_sizes.items():
        icon = master.resize((px, px), Image.LANCZOS)
        out = RES / f"mipmap-{dpi}"
        save(icon, out / "ic_launcher.png")
        # Round variant: circular mask.
        round_img = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        mask = Image.new("L", (px, px), 0)
        ImageDraw.Draw(mask).ellipse([0, 0, px - 1, px - 1], fill=255)
        round_img.paste(master.resize((px, px), Image.LANCZOS), (0, 0), mask)
        save(round_img, out / "ic_launcher_round.png")

    for dpi, px in adaptive_sizes.items():
        out = RES / f"mipmap-{dpi}"
        save(fg.resize((px, px), Image.LANCZOS), out / "ic_launcher_foreground.png")

    # In-app hero logo used on the about screen (slightly smaller).
    save(master, DESIGN / "icon-preview.png")
    save(master.resize((288, 288), Image.LANCZOS), RES / "drawable-nodpi/launch_logo.png")

    # Monochrome foreground for themed icons (Android 13+).
    mono = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    src = fg.resize((1024, 1024), Image.LANCZOS)
    alpha = src.getchannel("A")
    white = Image.new("RGBA", (1024, 1024), (255, 255, 255, 255))
    mono = Image.composite(white, Image.new("RGBA", (1024, 1024), (0, 0, 0, 0)), alpha)
    for dpi, px in adaptive_sizes.items():
        save(mono.resize((px, px), Image.LANCZOS), RES / f"mipmap-{dpi}/ic_launcher_monochrome.png")


# --------------------------------------------------------------------------
# Status-bar notification icons: 3 styles x charging / not, levels 0..100.
# --------------------------------------------------------------------------
def bolt_points(cx, cy, h):
    w = h * 0.62
    pts = [
        (cx + 0.10 * w, cy - 0.5 * h), (cx - 0.55 * w, cy + 0.08 * h),
        (cx - 0.05 * w, cy + 0.08 * h), (cx - 0.30 * w, cy + 0.5 * h),
        (cx + 0.55 * w, cy - 0.10 * h), (cx + 0.05 * w, cy - 0.10 * h),
    ]
    return pts


def draw_bolt(d: ImageDraw.ImageDraw, cx, cy, h, fill):
    d.polygon(bolt_points(cx, cy, h), fill=fill)


def fit_font(path: str, text: str, max_w: int, max_h: int) -> ImageFont.FreeTypeFont:
    lo, hi = 6, 200
    best = lo
    while lo <= hi:
        mid = (lo + hi) // 2
        f = ImageFont.truetype(path, mid)
        b = f.getbbox(text)
        w, h = b[2] - b[0], b[3] - b[1]
        if w <= max_w and h <= max_h:
            best = mid
            lo = mid + 1
        else:
            hi = mid - 1
    return ImageFont.truetype(path, best)


def draw_text_centered(d, cx, cy, text, font, fill, anchor="mm"):
    d.text((cx, cy), text, font=font, fill=fill, anchor=anchor)


def gen_stat_icons() -> None:
    out = RES / "drawable-nodpi"
    ensure(out)
    S = 4
    SIZE = 96
    W = SIZE * S

    for level in range(101):
        text = str(level)

        # ---- plain numbers: large digits, optional bolt underneath
        for charging in (False, True):
            img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
            d = ImageDraw.Draw(img)
            if not charging:
                f = fit_font(SORA_BLACK, text, W - 8 * S, 66 * S)
                b = f.getbbox(text)
                d.text(((W - (b[2] - b[0])) / 2 - b[0], (W - (b[3] - b[1])) / 2 - b[1]),
                       text, font=f, fill=WHITE)
            else:
                f = fit_font(SORA_BLACK, text, W - 14 * S, 44 * S)
                b = f.getbbox(text)
                d.text(((W - (b[2] - b[0])) / 2 - b[0], 34 * S - (b[3] - b[1]) / 2 - b[1]),
                       text, font=f, fill=WHITE)
                draw_bolt(d, W / 2, 79 * S, 27 * S, WHITE)
            suffix = "_chg" if charging else ""
            save(img.resize((SIZE, SIZE), Image.LANCZOS), out / f"ic_stat_plain{suffix}_{level}.png")

        # ---- compact numbers: smaller digits, more breathing room
        for charging in (False, True):
            img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
            d = ImageDraw.Draw(img)
            if not charging:
                f = fit_font(SORA_BLACK, text, W - 26 * S, 52 * S)
                b = f.getbbox(text)
                d.text(((W - (b[2] - b[0])) / 2 - b[0], (W - (b[3] - b[1])) / 2 - b[1]),
                       text, font=f, fill=WHITE)
            else:
                f = fit_font(SORA_BLACK, text, W - 30 * S, 38 * S)
                b = f.getbbox(text)
                d.text(((W - (b[2] - b[0])) / 2 - b[0], 38 * S - (b[3] - b[1]) / 2 - b[1]),
                       text, font=f, fill=WHITE)
                draw_bolt(d, W / 2, 80 * S, 23 * S, WHITE)
            suffix = "_chg" if charging else ""
            save(img.resize((SIZE, SIZE), Image.LANCZOS), out / f"ic_stat_compact{suffix}_{level}.png")

        # ---- battery glyph: outline with proportional inner fill
        for charging in (False, True):
            img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
            d = ImageDraw.Draw(img)
            bx0, bx1 = 10 * S, 78 * S
            by0, by1 = 20 * S, 76 * S
            rad = 9 * S
            stroke = 6 * S
            d.rounded_rectangle([bx0, by0, bx1, by1], radius=rad, outline=WHITE, width=stroke)
            # terminal nub
            d.rounded_rectangle([bx1 + 2 * S, 38 * S, bx1 + 11 * S, 58 * S], radius=3 * S, fill=WHITE)
            inner_l, inner_r = bx0 + stroke + 3 * S, bx1 - stroke - 3 * S
            inner_t, inner_b = by0 + stroke + 3 * S, by1 - stroke - 3 * S
            fill_w = (inner_r - inner_l) * max(level, 4) / 100.0
            d.rounded_rectangle([inner_l, inner_t, inner_l + fill_w, inner_b], radius=4 * S, fill=WHITE)
            if charging:
                # punch a bolt out of the glyph (transparent) so it reads on any fill level
                mask = Image.new("L", (W, W), 0)
                md = ImageDraw.Draw(mask)
                draw_bolt(md, 56 * S, 48 * S, 46 * S, 255)
                img.putalpha(Image.composite(Image.new("L", (W, W), 0), img.getchannel("A"), mask))
            suffix = "_chg" if charging else ""
            save(img.resize((SIZE, SIZE), Image.LANCZOS), out / f"ic_stat_battery{suffix}_{level}.png")

    # Alarm bell
    S = 4
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = W / 2
    d.pieslice([cx - 26 * S, 18 * S, cx + 26 * S, 74 * S], 180, 360, fill=WHITE)
    d.rectangle([cx - 26 * S, 46 * S, cx + 26 * S, 62 * S], fill=WHITE)
    d.polygon([(cx - 34 * S, 64 * S), (cx + 34 * S, 64 * S), (cx + 28 * S, 56 * S), (cx - 28 * S, 56 * S)], fill=WHITE)
    d.ellipse([cx - 5 * S, 14 * S, cx + 5 * S, 24 * S], fill=WHITE)
    d.ellipse([cx - 7 * S, 70 * S, cx + 7 * S, 84 * S], fill=WHITE)
    save(img.resize((SIZE, SIZE), Image.LANCZOS), out / "ic_stat_alarm.png")

    # Generic battery glyph for non-status notifications (e.g. service fallback)
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([14 * S, 24 * S, 76 * S, 72 * S], radius=8 * S, outline=WHITE, width=6 * S)
    d.rounded_rectangle([78 * S, 40 * S, 86 * S, 56 * S], radius=3 * S, fill=WHITE)
    d.rounded_rectangle([22 * S, 32 * S, 52 * S, 64 * S], radius=4 * S, fill=WHITE)
    save(img.resize((SIZE, SIZE), Image.LANCZOS), out / "ic_stat_generic.png")


# --------------------------------------------------------------------------
# Widget art
# --------------------------------------------------------------------------
def draw_ring(level: int, size: int = 360) -> Image.Image:
    S = 3
    W = size * S
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pad = 32 * S
    stroke = 30 * S
    box = [pad, pad, W - pad, W - pad]
    r = (W - 2 * pad) / 2
    cx = cy = W / 2
    # track
    d.arc(box, 0, 360, fill=(255, 255, 255, 26), width=stroke)
    col = level_color(level)
    sweep = 360.0 * level / 100.0
    if level > 0:
        d.arc(box, -90, -90 + sweep, fill=col, width=stroke)
        # rounded caps
        for ang in (-90, -90 + sweep):
            a = math.radians(ang)
            px, py = cx + r * math.cos(a), cy + r * math.sin(a)
            rr = stroke / 2
            d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=col)
    return img.resize((size, size), Image.LANCZOS)


def draw_bar(level: int, width: int = 600, height: int = 36) -> Image.Image:
    S = 3
    W, H = width * S, height * S
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, W - 1, H - 1], radius=H // 2, fill=(255, 255, 255, 30))
    col = level_color(level)
    fw = max(H, int(W * level / 100.0))
    d.rounded_rectangle([0, 0, fw - 1, H - 1], radius=H // 2, fill=col)
    return img.resize((width, height), Image.LANCZOS)


def gen_widgets() -> None:
    out = RES / "drawable-nodpi"
    ensure(out)
    for level in range(101):
        save(draw_ring(level), out / f"widget_ring_{level}.png")
        save(draw_bar(level), out / f"widget_bar_{level}.png")

    # ---- previews (shown in the Android widget picker and docs)
    # Circle preview: 360x360
    card = Image.new("RGBA", (360, 360), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle([0, 0, 359, 359], radius=44, fill=(16, 22, 19, 255), outline=(255, 255, 255, 24), width=2)
    ring = draw_ring(76, 300)
    card.alpha_composite(ring, (30, 12))
    f_big = ImageFont.truetype(SORA_BLACK, 62)
    f_small = ImageFont.truetype(MANROPE_SEMI, 20)
    d = ImageDraw.Draw(card)
    d.text((180, 150), "76", font=f_big, fill=PAPER, anchor="mm")
    d.text((180, 192), "%", font=ImageFont.truetype(SORA_SEMI, 20), fill=(230, 236, 226, 190), anchor="mm")
    d.text((180, 252), "Charging", font=f_small, fill=MINT_HI, anchor="mm")
    save(card, DESIGN / "widget-circle-preview.png")
    save(card, out / "widget_preview_circle.png")

    # Full preview: 640x320
    card = Image.new("RGBA", (640, 320), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle([0, 0, 639, 319], radius=52, fill=(16, 22, 19, 255), outline=(255, 255, 255, 24), width=2)
    f_name = ImageFont.truetype(MANROPE_BOLD, 22)
    f_state = ImageFont.truetype(MANROPE_SEMI, 22)
    d.text((44, 44), "BATTERYBOT", font=f_name, fill=(160, 172, 160, 255))
    f_pct = ImageFont.truetype(SORA_BLACK, 132)
    d.text((40, 76), "76%", font=f_pct, fill=PAPER)
    d.ellipse([408, 58, 424, 74], fill=MINT)
    d.text((436, 66), "Charging", font=f_state, fill=MINT_HI, anchor="lm")
    f_row = ImageFont.truetype(MANROPE_SEMI, 24)
    d.text((44, 236), "32.5°C", font=f_row, fill=(208, 216, 206, 255))
    d.text((170, 236), "4.18 V", font=f_row, fill=(208, 216, 206, 255))
    d.text((300, 236), "Full in 42 min", font=f_row, fill=(208, 216, 206, 255))
    bar = draw_bar(76, 552, 22)
    card.alpha_composite(bar, (44, 278))
    save(card, DESIGN / "widget-full-preview.png")
    save(card, out / "widget_preview_full.png")


def gen_readme_shots_placeholder() -> None:
    ensure(DESIGN)


def main() -> None:
    ensure(DESIGN)
    ensure(IMAGES)
    gen_launcher()
    gen_stat_icons()
    gen_widgets()
    print("assets generated")


if __name__ == "__main__":
    main()
