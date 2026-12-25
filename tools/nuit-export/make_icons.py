#!/usr/bin/env python3
"""Puts together the icon and the poster of "Save them FNAF Edition" from the game's own characters.

The portraits come from the game: addons/nuit_bake/portraits.gd takes each girl three times on a
transparent background, lit from the front, from behind on the left and from behind on the right.
This script colours those three lights, adds the night behind them and the name of the game.

  godot --path game --script res://addons/nuit_bake/portraits.gd -- --out=build/portraits
  python tools/nuit-export/make_icons.py build/portraits game/icon

Writes: save_them.png (1024, opaque: project, iPhone), save_them.ico (Windows exe), android_main.png
(192), android_fg.png, android_bg.png, android_mono.png (432, adaptive layers), affiche.png (the
poster shown while the game starts, on the colour DARK that fills the rest of the screen) and logo.png
(the name alone, on the title screen).
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

TITLE_FONT = "C:/Windows/Fonts/impact.ttf"
RIBBON_FONT = "C:/Windows/Fonts/ariblk.ttf"
TITLE = "SAVE THEM"
SUBTITLE = "FNAF EDITION"
DARK = (8, 4, 12)  # boot_splash/bg_color of project.godot
STAR = "fexa"  # the one on the icon
# Where things are in a portrait of 2048 pixels: top of the ears or hat, chin, middle of the face.
FACE = {"fexa": (326, 1321, 1040), "frenni": (407, 1336, 1000), "bonfie": (192, 1485, 1000), "chiku": (584, 1341, 1000), "marie": (384, 1459, 1050)}


# --- light ---

def linear(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def screen(a):
    a = np.clip(a, 0, None)
    a = np.clip(a * 1.18 / (1 + a * 0.18), 0, 1)  # a soft shoulder for the bright edges
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def lit(folder, name, size, front=(0.86, 0.78, 0.80), left=(0.80, 0.22, 1.0), right=(1.0, 0.44, 0.08), edges=(4.4, 4.0)):
    """The portrait at size pixels under its three lights."""
    def take(light):
        image = Image.open(os.path.join(folder, "%s-%s.png" % (name, light))).convert("RGBA")
        return np.asarray(image.resize((size, size), Image.LANCZOS), np.float32) / 255

    def edge(image):  # an edge takes the colour of the light more than that of the hair
        c = linear(image[..., :3])
        return c.mean(-1, keepdims=True) * 0.6 + c * 0.4

    f, l, r = take("front"), take("left"), take("right")
    c = linear(f[..., :3]) * np.array(front) + edge(l) * np.array(left) * edges[0] + edge(r) * np.array(right) * edges[1]
    return Image.fromarray((np.concatenate([screen(c), f[..., 3:]], -1) * 255 + 0.5).astype(np.uint8), "RGBA")


def night(w, h, cx, cy, reach, seed=5):
    """The dark, with a stage light behind the heads: a warm heart, a violet halo, a few beams, dust."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = (x - cx) / reach, (y - cy) / reach
    d = np.sqrt(dx * dx + dy * dy)
    angle = np.arctan2(dy, dx)
    beams = 0.5 + 0.5 * np.cos(angle * 11 + 0.7) * np.cos(angle * 5 - 0.4)
    beams = beams ** 2 * np.exp(-d * 1.15)
    out = np.zeros((h, w, 3), np.float32) + linear(np.array(DARK, np.float32) / 255)
    out += np.exp(-(d / 0.60) ** 2)[..., None] * np.array([0.60, 0.07, 0.04]) * 0.42
    out += np.exp(-(d / 0.92) ** 2)[..., None] * np.array([0.20, 0.02, 0.30]) * 0.20
    out += beams[..., None] * np.array([0.55, 0.13, 0.24]) * 0.20
    image = Image.fromarray((screen(out) * 255 + 0.5).astype(np.uint8), "RGB").convert("RGBA")
    rng = random.Random(seed)
    dust = Image.new("RGBA", (w, h))
    draw = ImageDraw.Draw(dust)
    for _ in range(80):
        a, far = rng.random() * math.tau, rng.random() ** 0.6 * 1.3 * reach
        px, py, r = cx + math.cos(a) * far, cy + math.sin(a) * far, reach * rng.choice((0.003, 0.004, 0.007))
        draw.ellipse((px - r, py - r, px + r, py + r), fill=(255, rng.randint(150, 225), 150, rng.randint(40, 170)))
    image.alpha_composite(dust.filter(ImageFilter.GaussianBlur(reach * 0.0015)))
    return image


def eyes(image, x, y, gap, r):
    """Two eyes that shine in the dark."""
    glow = Image.new("RGBA", image.size, (255, 60, 40, 255))
    mask = Image.new("L", image.size)
    draw = ImageDraw.Draw(mask)
    for side in (-1, 1):
        draw.ellipse((x + side * gap - r * 2.2, y - r * 2.2, x + side * gap + r * 2.2, y + r * 2.2), fill=150)
    glow.putalpha(mask.filter(ImageFilter.GaussianBlur(r * 1.5)))
    image.alpha_composite(glow)
    draw = ImageDraw.Draw(image)
    for side in (-1, 1):
        draw.ellipse((x + side * gap - r, y - r * 0.8, x + side * gap + r, y + r * 0.8), fill=(255, 226, 200, 255))


def place(image, folder, name, top, chin, cx, dim=1.0, shade=0.03, fade=None, **light):
    """Puts a portrait so that the top of its head and its chin land on these rows. fade=(from, to):
    the rows between which it melts into what is behind."""
    t, c, m = FACE[name]
    scale = (chin - top) / float(c - t)
    size = round(2048 * scale)
    who = lit(folder, name, size, **light)
    if dim < 1.0:
        a = who.getchannel("A")
        who = Image.blend(Image.new("RGBA", who.size, DARK + (255,)), who, dim)
        who.putalpha(a)
    layer = Image.new("RGBA", image.size)
    layer.paste(who, (round(cx - m * scale), round(top - t * scale)))
    if fade:
        keep = np.clip((fade[1] - np.arange(image.size[1], dtype=np.float32)) / (fade[1] - fade[0]), 0, 1)
        keep = np.repeat((keep * 255).astype(np.uint8)[:, None], image.size[0], 1)
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), Image.fromarray(keep, "L")))
    if shade:
        dark = Image.new("RGBA", image.size, (3, 1, 6, 255))
        dark.putalpha(layer.getchannel("A").filter(ImageFilter.GaussianBlur(image.size[1] * shade)).point(lambda v: v * 0.8))
        image.alpha_composite(dark)
    image.alpha_composite(layer)
    return layer


def sink(image, start, end, most=255):
    """The bottom of the picture goes down into the dark."""
    w, h = image.size
    ramp = np.clip((np.arange(h, dtype=np.float32) - start) / (end - start), 0, 1)
    ramp = ramp * ramp * (3 - 2 * ramp) * most
    veil = Image.new("RGBA", (w, h), DARK + (255,))
    veil.putalpha(Image.fromarray(np.repeat(ramp.astype(np.uint8)[:, None], w, 1), "L"))
    image.alpha_composite(veil)


# --- the name ---

def fit(path, words, width):
    """Largest font at which the words are at most width pixels wide."""
    lo, hi = 4, 3000
    while lo < hi:
        mid = (lo + hi + 1) // 2
        l, _, r, _ = ImageFont.truetype(path, mid).getbbox(words)
        lo, hi = (mid, hi) if r - l <= width else (lo, mid - 1)
    return ImageFont.truetype(path, lo)


def letters(image, words, font, cx, top, colours, edge, glow=None):
    """Words centred on cx, their top on top; returns the row under them."""
    l, t, r, b = font.getbbox(words)
    x, y = cx - (r - l) / 2.0 - l, top - t
    w, h = image.size
    outline = Image.new("L", image.size)
    ImageDraw.Draw(outline).text((x, y), words, font=font, fill=255, stroke_width=edge, stroke_fill=255)
    if glow:
        for spread, much in ((font.size * 0.16, 0.8), (font.size * 0.05, 0.75)):
            light = Image.new("RGBA", image.size, glow)
            light.putalpha(outline.filter(ImageFilter.GaussianBlur(spread)).point(lambda v, m=much: v * m))
            image.alpha_composite(light)
    rim = Image.new("RGBA", image.size, (20, 5, 8, 255))
    rim.putalpha(outline)
    image.alpha_composite(rim)
    inside = Image.new("L", image.size)
    ImageDraw.Draw(inside).text((x, y), words, font=font, fill=255)
    high = b - t
    row = np.clip((np.arange(h, dtype=np.float32) - top) / high, 0, 1)[:, None, None]
    a, m, z = (np.array(c, np.float32) for c in colours)
    fill = np.where(row < 0.5, a + (m - a) * row * 2, m + (z - m) * (row - 0.5) * 2)
    fill = np.repeat(fill, w, 1)
    ink = Image.fromarray(fill.clip(0, 255).astype(np.uint8), "RGB").convert("RGBA")
    ink.putalpha(inside)
    image.alpha_composite(ink)
    shine = ImageChops.subtract(inside, ImageChops.offset(inside, 0, max(1, round(high * 0.022))))  # light from above
    light = Image.new("RGBA", image.size, (255, 255, 235, 255))
    light.putalpha(shine.point(lambda v: v * 0.8))
    image.alpha_composite(light)
    return top + high


def name(image, cx, top, width, ribbon=0.56):
    font = fit(TITLE_FONT, TITLE, width)
    edge = max(2, round(font.size * 0.05))
    under = letters(image, TITLE, font, cx, top, ((255, 240, 150), (255, 184, 44), (240, 92, 6)), edge, (255, 96, 20, 255))
    small = fit(RIBBON_FONT, SUBTITLE, width * ribbon)
    l, t, r, b = small.getbbox(SUBTITLE)
    px, py = (b - t) * 0.75, (b - t) * 0.42
    y = under + edge * 1.9
    box = (cx - (r - l) / 2 - px, y, cx + (r - l) / 2 + px, y + (b - t) + py * 2)
    slant = (box[3] - box[1]) * 0.28
    shape = [(box[0] + slant, box[1]), (box[2] + slant, box[1]), (box[2] - slant, box[3]), (box[0] - slant, box[3])]
    draw = ImageDraw.Draw(image)
    draw.polygon([(x, y + edge * 0.7) for x, y in shape], fill=(20, 5, 8, 255))
    draw.polygon(shape, fill=(190, 16, 40, 255))
    letters(image, SUBTITLE, small, cx, box[1] + py, ((255, 255, 255), (255, 246, 240), (255, 220, 214)), max(1, round(small.size * 0.03)))
    return box[3]


# --- the pictures ---

def icon(folder, size=1024):
    s = size * 2
    image = night(s, s, s * 0.52, s * 0.36, s * 0.62)
    eyes(image, s * 0.082, s * 0.085, s * 0.022, s * 0.0072)
    eyes(image, s * 0.925, s * 0.135, s * 0.018, s * 0.006)
    place(image, folder, STAR, s * 0.02, s * 0.64, s * 0.505, fade=(s * 0.70, s * 0.80))
    sink(image, s * 0.58, s * 0.80)
    name(image, s * 0.5, s * 0.675, s * 0.90)
    return image.resize((size, size), Image.LANCZOS)


def tiny(folder, size=256):
    """The face alone, for the sizes where letters would be mush."""
    s = size * 4
    image = night(s, s, s * 0.52, s * 0.45, s * 0.7)
    place(image, folder, STAR, s * 0.02, s * 0.93, s * 0.51, fade=(s * 0.97, s * 1.1))
    return image.resize((size, size), Image.LANCZOS)


def front(folder, size=432):
    """Android's front layer: everything inside the circle that every launcher keeps (2/3)."""
    s = size * 3
    image = Image.new("RGBA", (s, s))
    place(image, folder, STAR, s * 0.165, s * 0.60, s * 0.512, fade=(s * 0.63, s * 0.71))
    name(image, s * 0.5, s * 0.605, s * 0.50)
    return image.resize((size, size), Image.LANCZOS)


def back(size=432):
    s = size * 2
    return night(s, s, s * 0.5, s * 0.42, s * 0.48).resize((size, size), Image.LANCZOS)


def one_colour(folder, size=432):
    """Android's themed icon: the face drawn in white."""
    s = size * 3
    image = Image.new("RGBA", (s, s))
    layer = place(image, folder, STAR, s * 0.2, s * 0.74, s * 0.512, shade=0, fade=(s * 0.76, s * 0.80), front=(1.7, 1.7, 1.7), edges=(0, 0))
    grey = np.asarray(layer.convert("RGB"), np.float32).max(-1)
    drawn = np.clip((grey - 60) / 60, 0, 1) * np.asarray(layer.getchannel("A"), np.float32)
    white = Image.new("RGBA", (s, s), (255, 255, 255, 255))
    white.putalpha(Image.fromarray(drawn.astype(np.uint8), "L"))
    return white.resize((size, size), Image.LANCZOS)


def poster(folder, w=1600, h=900):
    k = 1.5
    W, H = round(w * k), round(h * k)
    image = night(W, H, W * 0.52, H * 0.40, H * 0.78, seed=9)
    eyes(image, W * 0.325, H * 0.10, H * 0.018, H * 0.006)
    eyes(image, W * 0.80, H * 0.13, H * 0.016, H * 0.0055)
    melt = (H * 0.585, H * 0.70)

    def stand(who, chin, cx, scale, dim):
        t, c, _ = FACE[who]
        place(image, folder, who, H * chin - (c - t) * scale * H / 1350, H * chin, W * cx, dim=dim, fade=melt)

    stand("chiku", 0.565, 0.135, 0.54, 0.75)
    stand("marie", 0.575, 0.875, 0.50, 0.75)
    stand("bonfie", 0.60, 0.285, 0.57, 0.92)
    stand("frenni", 0.595, 0.695, 0.61, 0.92)
    stand(STAR, 0.655, 0.50, 0.66, 1.0)
    sink(image, H * 0.54, H * 0.78)
    name(image, W * 0.5, H * 0.70, W * 0.46, 0.5)
    # its edges are exactly the colour around it on the screens of another shape
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    off = np.minimum(np.minimum(x, W - 1 - x) / (W * 0.10), np.minimum(y, H - 1 - y) / (H * 0.06))
    keep = np.clip(off, 0, 1)
    keep = (keep * keep * (3 - 2 * keep) * 255).astype(np.uint8)
    flat = Image.new("RGBA", (W, H), DARK + (255,))
    image = Image.composite(image, flat, Image.fromarray(keep, "L"))
    return image.resize((w, h), Image.LANCZOS)


def logo(w=960, h=400):
    image = Image.new("RGBA", (w * 2, h * 2))
    name(image, w, h * 0.27, w * 1.68, 0.5)
    y, x = np.mgrid[0:h * 2, 0:w * 2].astype(np.float32)
    keep = np.clip(np.minimum(np.minimum(x, w * 2 - 1 - x), np.minimum(y, h * 2 - 1 - y)) / (h * 0.2), 0, 1)
    image.putalpha(ImageChops.multiply(image.getchannel("A"), Image.fromarray((keep * 255).astype(np.uint8), "L")))
    return image.resize((w, h), Image.LANCZOS)


def main():
    folder, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    big = icon(folder)
    big.convert("RGB").save(os.path.join(out, "save_them.png"))
    big.convert("RGB").resize((192, 192), Image.LANCZOS).save(os.path.join(out, "android_main.png"))
    front(folder).save(os.path.join(out, "android_fg.png"))
    back().convert("RGB").save(os.path.join(out, "android_bg.png"))
    one_colour(folder).save(os.path.join(out, "android_mono.png"))
    poster(folder).convert("RGB").save(os.path.join(out, "affiche.png"))
    logo().save(os.path.join(out, "logo.png"))
    face = tiny(folder)
    frames = [big.resize((s, s), Image.LANCZOS) for s in (256, 128)] + [face.resize((s, s), Image.LANCZOS) for s in (64, 48, 32, 24, 16)]
    frames[0].save(os.path.join(out, "save_them.ico"), format="ICO", sizes=[f.size for f in frames], append_images=frames[1:])
    print("icons written to", out)


if __name__ == "__main__":
    main()
