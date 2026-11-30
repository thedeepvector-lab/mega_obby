#!/usr/bin/env python3
"""Draws the launcher icon and splash artwork (blocky smiling hero on sky blue).

    python3 tool/make_branding.py      # writes assets/branding/*.png
"""
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'branding')
os.makedirs(OUT, exist_ok=True)

SKY = (46, 139, 255)
SKIN = (255, 207, 158)
SHIRT = (255, 71, 87)
DARK = (27, 30, 36)
WHITE = (255, 255, 255)
YELLOW = (255, 210, 63)


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def cube(d, cx, cy, s, col):
    """Isometric-ish cube face set: front square + top + side."""
    off = s * 0.22
    front = [(cx - s / 2, cy - s / 2), (cx + s / 2, cy - s / 2), (cx + s / 2, cy + s / 2), (cx - s / 2, cy + s / 2)]
    top = [(cx - s / 2, cy - s / 2), (cx - s / 2 + off, cy - s / 2 - off), (cx + s / 2 + off, cy - s / 2 - off), (cx + s / 2, cy - s / 2)]
    side = [(cx + s / 2, cy - s / 2), (cx + s / 2 + off, cy - s / 2 - off), (cx + s / 2 + off, cy + s / 2 - off), (cx + s / 2, cy + s / 2)]
    d.polygon(top, fill=shade(col, 1.12))
    d.polygon(side, fill=shade(col, 0.78))
    d.polygon(front, fill=col)


def hero(size, bg=True, scale=1.0):
    img = Image.new('RGBA', (size, size), SKY + (255,) if bg else (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = size * 0.5 * scale
    cx, cy = size * 0.47, size * 0.5
    if bg:
        # floating platform
        pw = size * 0.62
        py = cy + s * 0.72
        d.rounded_rectangle([cx - pw / 2, py, cx + pw / 2, py + size * 0.08], radius=size * 0.03, fill=(88, 210, 107))
        d.polygon([(cx - pw / 2 + size * 0.04, py + size * 0.08), (cx + pw / 2 - size * 0.04, py + size * 0.08), (cx, py + size * 0.25)], fill=(139, 94, 52))
        # coin
        r = size * 0.07
        d.ellipse([size * 0.74 - r, size * 0.2 - r, size * 0.74 + r, size * 0.2 + r], fill=YELLOW, outline=(217, 164, 0), width=max(2, size // 90))
    # body
    cube(d, cx, cy + s * 0.42, s * 0.62, SHIRT)
    # head
    cube(d, cx, cy - s * 0.12, s * 0.7, SKIN)
    # face
    e = s * 0.06
    for ex in (-0.13, 0.13):
        d.rounded_rectangle([cx + ex * s - e / 2, cy - s * 0.2 - e, cx + ex * s + e / 2, cy - s * 0.2 + e], radius=e / 3, fill=DARK)
    d.arc([cx - s * 0.16, cy - s * 0.18, cx + s * 0.16, cy + s * 0.04], start=20, end=160, fill=(122, 59, 46), width=max(3, int(s * 0.04)))
    return img


if __name__ == '__main__':
    hero(1024).convert('RGB').save(os.path.join(OUT, 'icon.png'))
    fg = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
    fg.alpha_composite(hero(1024, bg=False, scale=0.62).resize((1024, 1024)))
    fg.save(os.path.join(OUT, 'icon_foreground.png'))
    hero(512, bg=False, scale=0.9).save(os.path.join(OUT, 'splash.png'))
    hero(768, bg=False, scale=0.5).save(os.path.join(OUT, 'splash_android12.png'))
    print('branding written to', os.path.abspath(OUT))
