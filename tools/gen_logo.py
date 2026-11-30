#!/usr/bin/env python3
"""Draws the ClassCoach project logo: python3 tools/gen_logo.py (needs Pillow).

The logo is the coach's gold ring with a lantern flame inside it, on the deep
night plate of the "Lantern" look: the ring that shows what to press next, and a
guiding light. It holds no text, so it reads at 64 x 64 as well as at 400 x 400
(the size of a CurseForge project picture). Everything is drawn here in code from
plain shapes; no outside artwork or font is used. The output is the same on
every run: docs/logo/logo-400.png and docs/logo/logo-64.png.
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "logo")
BASE = 400   # the master size
OVER = 4     # draw four times too large, then scale down for smooth edges

# The "Lantern" palette: warm gold on deep night.
NIGHT = (14, 15, 19)
NIGHT_WARM = (26, 23, 18)
BRONZE = (90, 74, 46)
GOLD = (240, 194, 75)
GOLD_LIGHT = (255, 231, 163)
GOLD_SHADOW = (138, 100, 36)
AMBER = (240, 164, 91)
EMBER = (232, 116, 59)


def px(v):
    """A length on the 400 grid, in pixels of the large drawing."""
    return v * BASE * OVER / 400.0


def layer(color, mask):
    """A flat colour cut out by a grey mask."""
    img = Image.new("RGBA", mask.size, color + (0,))
    img.putalpha(mask)
    return img


def vertical(size, top, bottom, mask):
    """A top-to-bottom colour gradient cut out by a mask."""
    w, h = size
    grad = Image.new("RGBA", (1, h))
    for y in range(h):
        t = y / (h - 1)
        grad.putpixel((0, y), tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
    grad = grad.resize((w, h))
    grad.putalpha(mask)
    return grad


def mask(size):
    return Image.new("L", size, 0)


def scaled(m, k):
    """A mask with every value multiplied by k (0..1)."""
    return m.point(lambda v: int(v * k))


def flame_mask(size, cx, cy, r, height):
    """A teardrop: a round bottom of radius r whose sides curve up to a point
    `height` above the centre of the round part."""
    m = mask(size)
    pts = []
    steps = 240
    for i in range(steps + 1):
        a = math.pi * i / steps            # 0 .. pi, the upper half from right to left
        # The curve leaves the circle at its sides and narrows to the tip.
        x = math.cos(a)
        y = math.sin(a)
        lift = y ** 1.6
        pts.append((cx + r * x * (1 - 0.92 * lift) ** 0.85, cy - (r * y * (1 - lift) + height * lift)))
    d = ImageDraw.Draw(m)
    d.polygon(pts, fill=255)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    return m


def draw():
    S = BASE * OVER
    size = (S, S)
    img = Image.new("RGBA", size, (0, 0, 0, 0))

    # The plate: a rounded square, night at the top warming toward the bottom.
    plate = mask(size)
    ImageDraw.Draw(plate).rounded_rectangle([0, 0, S - 1, S - 1], radius=px(78), fill=255)
    img.alpha_composite(vertical(size, NIGHT, NIGHT_WARM, plate))

    # A warm pool of light behind the ring, kept inside the plate.
    cx, cy = px(200), px(204)
    pool = mask(size)
    ImageDraw.Draw(pool).ellipse([cx - px(150), cy - px(150), cx + px(150), cy + px(150)], fill=255)
    pool = pool.filter(ImageFilter.GaussianBlur(px(60)))
    img.alpha_composite(layer(AMBER, ImageChops.multiply(scaled(pool, 0.20), plate)))

    # A thin bronze edge just inside the plate.
    edge = mask(size)
    ImageDraw.Draw(edge).rounded_rectangle([px(6), px(6), S - 1 - px(6), S - 1 - px(6)], radius=px(72), outline=255, width=int(px(3)))
    img.alpha_composite(layer(BRONZE, edge))

    # The ring: outer radius 132, stroke 26, with a soft gold glow around it.
    ro, stroke = px(132), px(26)
    ring = mask(size)
    d = ImageDraw.Draw(ring)
    d.ellipse([cx - ro, cy - ro, cx + ro, cy + ro], fill=255)
    ri = ro - stroke
    d.ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=0)
    glow = ring.filter(ImageFilter.GaussianBlur(px(14)))
    img.alpha_composite(layer(GOLD, ImageChops.multiply(scaled(glow, 0.55), plate)))
    img.alpha_composite(vertical(size, GOLD_LIGHT, GOLD_SHADOW, ring))

    # Depth on the ring: a thin dark line on the inside, a bright line on the outside top.
    inner = mask(size)
    ImageDraw.Draw(inner).ellipse([cx - ri, cy - ri, cx + ri, cy + ri], outline=255, width=int(px(4)))
    img.alpha_composite(layer(GOLD_SHADOW, scaled(inner, 0.9)))
    shine = mask(size)
    ImageDraw.Draw(shine).arc([cx - ro + px(5), cy - ro + px(5), cx + ro - px(5), cy + ro - px(5)], 200, 340, fill=255, width=int(px(5)))
    shine = shine.filter(ImageFilter.GaussianBlur(px(2)))
    img.alpha_composite(layer((255, 248, 225), scaled(shine, 0.75)))

    # The flame: an ember glow, an amber body, and a light gold core.
    fy = cy + px(34)
    halo = flame_mask(size, cx, fy, px(44), px(118)).filter(ImageFilter.GaussianBlur(px(18)))
    img.alpha_composite(layer(EMBER, scaled(halo, 0.65)))
    body = flame_mask(size, cx, fy, px(38), px(112))
    img.alpha_composite(vertical(size, GOLD, EMBER, body))
    core = flame_mask(size, cx, fy + px(6), px(20), px(66)).filter(ImageFilter.GaussianBlur(px(2.5)))
    img.alpha_composite(vertical(size, (255, 252, 240), GOLD_LIGHT, core))

    # The guiding mark: a small diamond on the top of the ring.
    dy, dr = cy - ro + stroke / 2, px(17)
    diamond = mask(size)
    ImageDraw.Draw(diamond).polygon([(cx, dy - dr), (cx + dr, dy), (cx, dy + dr), (cx - dr, dy)], fill=255)
    dglow = diamond.filter(ImageFilter.GaussianBlur(px(8)))
    img.alpha_composite(layer(GOLD_LIGHT, scaled(dglow, 0.8)))
    img.alpha_composite(layer((255, 250, 232), diamond))

    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    big = draw()
    for side in (400, 64):
        big.resize((side, side), Image.LANCZOS).save(os.path.join(OUT, "logo-%d.png" % side), optimize=True)
        print("docs/logo/logo-%d.png" % side)


if __name__ == "__main__":
    main()
