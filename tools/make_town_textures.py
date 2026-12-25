"""Draws the pictures of Baie-Néon, the town of the story mode: roads, facades, shops, signs, palm leaves.
Every pixel comes from this script, nothing is taken from a game or a photo.
    python tools/make_town_textures.py [name, name...]     -> game/assets/textures/ville/*.png
All are 1024 x 1024 (the town keeps them in one array of layers) but `feuilles`, the cut-out leaves.
Facades and shops: alpha 255 is a window, lit at night by the game; 0 is the wall. Facades hold two
bays (3.5 m) by two floors (3.2 m); their walls are nearly white: the town gives them their colour."""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "textures", "ville")
N = 1024
yy, xx = np.mgrid[0:N, 0:N]


def noise(beta, seed, size=N):
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(size) * size
    r = np.hypot(*np.meshgrid(f, f))
    r[0, 0] = 1
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((size, size))) / r ** (beta / 2)).real
    n -= n.mean()
    return n / np.abs(n).max()


def flat(rgb):
    return np.ones((N, N, 3)) * np.array(rgb, float)


def grain(a, seed, amount, beta=0.6):
    return a * (1 + noise(beta, seed)[..., None] * amount)


def stains(a, seed, amount, tint=(0.6, 0.56, 0.5), beta=3.0, level=0.2):
    m = np.clip((noise(beta, seed) - level) * 3, 0, 1)[..., None] * amount
    return a * (1 - m) + a * np.array(tint) * m


def font(name, size):
    for f in (name, "arialbd.ttf"):
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            pass
    return ImageFont.load_default(size)


def fit(d, text, name, size, width):
    f = font(name, size)
    while size > 12 and d.multiline_textbbox((0, 0), text, font=f)[2] > width:
        size -= 4
        f = font(name, size)
    return f


def save(name, a, alpha=None):
    a = np.asarray(a, float)
    rgb = np.clip(a[..., :3], 0, 255).astype(np.uint8)
    if alpha is None:
        alpha = np.zeros(rgb.shape[:2], np.uint8)
    elif alpha.dtype != np.uint8:
        alpha = np.clip(alpha, 0, 255).astype(np.uint8)
    Image.fromarray(np.dstack([rgb, alpha]), "RGBA").save(os.path.join(OUT, name + ".png"), compress_level=6)


class Draw:
    """A picture and its window mask, drawn together twice as large."""
    def __init__(self, base, k=2):
        self.k = k
        self.im = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).resize((N * k, N * k), Image.BILINEAR)
        self.mask = Image.new("L", (N * k, N * k), 0)
        self.d, self.m = ImageDraw.Draw(self.im), ImageDraw.Draw(self.mask)

    def _s(self, box):
        return [v * self.k for v in box]

    def rect(self, box, fill, glass=None, r=0, line=None, w=0):
        self.d.rounded_rectangle(self._s(box), r * self.k, fill=fill, outline=line, width=w * self.k)
        self.m.rounded_rectangle(self._s(box), r * self.k, fill=glass or 0)

    def ellipse(self, box, fill, glass=None, line=None, w=0):
        self.d.ellipse(self._s(box), fill=fill, outline=line, width=w * self.k)
        self.m.ellipse(self._s(box), fill=glass or 0)

    def poly(self, pts, fill, glass=None):
        pts = [(x * self.k, y * self.k) for x, y in pts]
        self.d.polygon(pts, fill=fill)
        self.m.polygon(pts, fill=glass or 0)

    def text(self, at, text, fill, name="ariblk.ttf", size=60, width=9999, anchor="mm", glass=None, spacing=4):
        f = fit(self.d, text, name, int(size * self.k), width * self.k)
        self.d.multiline_text((at[0] * self.k, at[1] * self.k), text, fill=fill, font=f, anchor=anchor, align="center", spacing=spacing * self.k)
        self.m.multiline_text((at[0] * self.k, at[1] * self.k), text, fill=glass or 0, font=f, anchor=anchor, align="center", spacing=spacing * self.k)

    def pane(self, box, seed, r=0, lit=255):
        """Glass: the sky in it, a curtain or a lamp behind."""
        rng = np.random.default_rng(seed)
        x0, y0, x1, y1 = box
        steps = 24
        for i in range(steps):
            t = i / (steps - 1)
            c = np.array((58, 92, 122)) * (1 - t) + np.array((24, 38, 58)) * t
            self.d.rectangle(self._s([x0, y0 + (y1 - y0) * i / steps, x1, y0 + (y1 - y0) * (i + 1) / steps + 1]), fill=tuple(int(v) for v in c))
        self.d.polygon([(v[0] * self.k, v[1] * self.k) for v in [(x0 + (x1 - x0) * 0.18, y0), (x0 + (x1 - x0) * 0.42, y0), (x0 + (x1 - x0) * 0.12, y1), (x0, y1), (x0, y0 + (y1 - y0) * 0.55)]], fill=(96, 136, 164))
        self.m.rounded_rectangle(self._s(box), r * self.k, fill=lit)
        kind = rng.random()
        if kind < 0.35:  # curtains, darker at night than the bare pane
            w = (x1 - x0) * rng.uniform(0.16, 0.34)
            c = tuple(int(v) for v in np.array([(196, 186, 170), (170, 140, 128), (150, 168, 160)][rng.integers(0, 3)]) * 0.8)
            for a, b in ((x0, x0 + w), (x1 - w, x1)):
                self.d.rectangle(self._s([a, y0, b, y1]), fill=c)
                self.m.rectangle(self._s([a, y0, b, y1]), fill=int(lit * 0.55))
        elif kind < 0.6:  # a blind
            low = y0 + (y1 - y0) * rng.uniform(0.25, 0.7)
            for q in np.arange(y0, low, 7):
                self.d.rectangle(self._s([x0, q, x1, q + 5]), fill=(176, 172, 160))
                self.m.rectangle(self._s([x0, q, x1, q + 5]), fill=int(lit * 0.5))

    def done(self, name, blur=0.6, tone=None):
        im = self.im.resize((N, N), Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur)) if blur else self.im.resize((N, N), Image.LANCZOS)
        a = np.asarray(im, float)
        if tone is not None:
            a = tone(a)
        save(name, a, np.asarray(self.mask.resize((N, N), Image.LANCZOS)))


# --- the ground ---

M = N / 14.0  # pixels per metre of a road tile


def asphalt(seed):
    a = grain(grain(flat((78, 79, 84)), seed, 0.5, 0.15), seed + 1, 0.16, 1.4)
    a = stains(a, seed + 2, 0.55, (0.72, 0.72, 0.74), 2.6, 0.12)
    crack = np.abs(noise(2.5, seed + 3)) < 0.0026
    a[crack] *= 0.62
    return a


def worn(a, where, rgb, seed, strength=0.86):
    """Paint on the road, worn by the tyres."""
    m = where * np.clip(1.15 - np.clip(noise(1.4, seed) * 2.2 - 0.35, 0, 1), 0, 1) * strength
    return a * (1 - m[..., None]) + np.array(rgb, float) * m[..., None]


def route():
    a = asphalt(1)
    x, y = xx / M - 7.0, yy / M
    for lane in (-2.2, 2.2):  # where the tyres pass
        for t in (-0.8, 0.8):
            a *= (1 - 0.13 * np.exp(-((x - lane - t) / 0.24) ** 2))[..., None]
    white = ((np.abs(x) < 0.075) & (y % 7.0 < 3.4)).astype(float)
    white += (np.abs(np.abs(x) - 4.12) < 0.06)
    a = worn(a, np.clip(white, 0, 1), (214, 212, 202), 5)
    save("route", a)


def carrefour():
    a = asphalt(11)
    x, y = xx / M - 7.0, yy / M - 7.0
    z = np.zeros((N, N))
    for u, v in ((x, y), (y, x)):
        stripe = (((u + 100) % 1.1) < 0.56) & (np.abs(u) < 4.2)
        z += stripe & (np.abs(np.abs(v) - 5.75) < 0.95)
    a = worn(a, np.clip(z, 0, 1), (216, 214, 206), 15, 0.9)
    r = np.hypot(x, y)
    a *= (1 - 0.10 * np.exp(-((r - 3.0) / 0.6) ** 2))[..., None]
    save("carrefour", a)


def slabs(rgb, line, step, seed, vary=0.05, gap=3, name=None, offset=False):
    a = flat(rgb)
    rng = np.random.default_rng(seed)
    count = N // step
    row = (yy // step) % count
    x = (xx + (row % 2) * (step // 2)) % N if offset else xx
    col = (x // step) % count
    a *= (1 + (rng.random((count, count)) - 0.5) * 2 * vary)[row, col][..., None]
    e = np.minimum(np.minimum(x % step, step - 1 - x % step), np.minimum(yy % step, step - 1 - yy % step))
    a *= (1 + 0.05 * (e < gap + 5))[..., None]
    a[e < gap] = line
    return a


def trottoir():
    a = slabs((206, 188, 176), (128, 116, 110), 256, 21, 0.05, 3)
    a = stains(grain(a, 22, 0.16, 0.4), 23, 0.5, (0.74, 0.7, 0.66))
    rng = np.random.default_rng(24)
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for _ in range(16):  # old chewing gum
        cx, cy, r = rng.integers(0, N), rng.integers(0, N), rng.integers(4, 9)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(142, 130, 124))
    save("trottoir", np.asarray(im, float))


def sable():
    wave = np.sin((yy / N * 14 + noise(2.6, 31) * 2.4) * 2 * np.pi)
    a = flat((232, 208, 164)) * (1 + 0.045 * wave)[..., None]
    a = grain(stains(a, 32, 0.4, (0.86, 0.82, 0.76), 2.4), 33, 0.24, 0.1)
    save("sable", a)


def herbe():
    a = flat((92, 142, 66)) * (1 + 0.32 * noise(1.0, 41))[..., None]
    blades = noise(0.0, 42)
    a *= (1 + 0.55 * np.asarray(Image.fromarray((blades * 127 + 128).astype(np.uint8)).filter(ImageFilter.BoxBlur(1)), float)[..., None] / 128 - 0.55)
    save("herbe", stains(a, 43, 0.4, (1.15, 1.02, 0.62), 2.4))


def planches():
    step = 128
    row = yy // step
    rng = np.random.default_rng(51)
    a = flat((172, 134, 98)) * (1 + (rng.random(8) - 0.5) * 0.22)[row][..., None]
    streak = np.repeat(noise(1.2, 52)[:, ::1].mean(axis=1, keepdims=True), N, 1)
    a *= (1 + 0.10 * np.sin((yy / 9.0 + noise(2.4, 53) * 9 + streak * 30)))[..., None]
    a[(yy % step) < 7] *= 0.42
    joint = ((xx + row * 397) % N) < 6
    a[joint] *= 0.45
    for ox in (26, 40):  # nails
        a[np.hypot((xx + row * 397) % N - ox, yy % step - 34) < 5] *= 0.5
        a[np.hypot((xx + row * 397) % N - ox, yy % step - 98) < 5] *= 0.5
    save("planches", stains(grain(a, 54, 0.12), 55, 0.4, (0.8, 0.76, 0.7)))


def terrazzo():
    a = flat((236, 222, 214))
    im = Image.fromarray(a.astype(np.uint8))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(61)
    for _ in range(1500):
        cx, cy, r = rng.integers(0, N), rng.integers(0, N), rng.uniform(3, 12)
        c = [(228, 138, 140), (120, 186, 180), (244, 198, 120), (110, 116, 130), (250, 246, 240)][rng.integers(0, 5)]
        ang = np.sort(rng.random(5)) * 2 * np.pi
        d.polygon([(cx + np.cos(t) * r * rng.uniform(0.6, 1), cy + np.sin(t) * r * rng.uniform(0.6, 1)) for t in ang], fill=c)
    a = np.asarray(im, float)
    line = (np.minimum(xx % 512, yy % 512) < 5)
    a[line] = (190, 158, 108)
    save("terrazzo", stains(grain(a, 62, 0.05), 63, 0.3, (0.82, 0.8, 0.78)))


def damier():
    q = ((xx // 256 + yy // 256) % 2)[..., None]
    a = flat((238, 232, 222)) * (1 - q) + flat((44, 40, 48)) * q
    e = np.minimum(np.minimum(xx % 256, 255 - xx % 256), np.minimum(yy % 256, 255 - yy % 256))
    a[e < 3] = (120, 114, 110)
    save("damier", stains(grain(a, 71, 0.05), 72, 0.35, (0.74, 0.72, 0.68)))


def parquet():
    step = 64
    row = yy // step
    piece = ((xx + (row * 611) % N) % N) // 341
    rng = np.random.default_rng(81)
    a = flat((186, 132, 84)) * (1 + (rng.random((16, 4)) - 0.5) * 0.34)[row, piece % 4][..., None]
    a *= (1 + 0.09 * np.sin(yy / 5.0 + noise(2.3, 82) * 12))[..., None]
    a[(yy % step) < 3] *= 0.55
    a[((xx + (row * 611) % N) % N) % 341 < 3] *= 0.55
    save("parquet", grain(a, 83, 0.07))


def toit():
    a = grain(grain(flat((150, 144, 138)), 91, 0.5, 0.05), 92, 0.14, 1.6)
    seam = (xx % 512) < 6
    a[seam] *= 0.7
    save("toit", stains(a, 93, 0.6, (0.62, 0.6, 0.6), 2.6))


# --- the facades: two bays by two floors ---

def stucco(seed, amount=0.05):
    a = grain(flat((236, 232, 226)), seed, amount, 0.7)
    a = stains(a, seed + 1, 0.35, (0.82, 0.79, 0.76), 2.8, 0.25)
    drip = np.clip(np.repeat(noise(1.0, seed + 2)[:1], N, 0) * 1.6 - 0.35, 0, 1) * ((yy % 512) / 512.0)
    return a * (1 - 0.16 * drip)[..., None]


def bays():
    for i in range(4):
        yield i, (i % 2) * 512, (i // 2) * 512


def f_deco():
    p = Draw(stucco(101))
    for i, ox, oy in bays():
        p.rect([ox, oy + 40, ox + 512, oy + 58], (214, 208, 200))  # the eyebrow over the windows
        p.rect([ox, oy + 58, ox + 512, oy + 66], (150, 144, 140))
        p.rect([ox + 96, oy + 108, ox + 416, oy + 396], (250, 248, 244), r=36)
        p.pane([ox + 112, oy + 124, ox + 400, oy + 380], 110 + i, 24)
        for x in (208, 300):
            p.rect([ox + x, oy + 124, ox + x + 7, oy + 380], (244, 240, 234))
        p.rect([ox + 112, oy + 246, ox + 400, oy + 253], (244, 240, 234))
        p.rect([ox + 84, oy + 396, ox + 428, oy + 414], (222, 216, 208))
        for k in range(3):  # flutes
            p.rect([ox + 20 + k * 18, oy + 80, ox + 26 + k * 18, oy + 480], (212, 206, 200))
            p.rect([ox + 444 + k * 18, oy + 80, ox + 450 + k * 18, oy + 480], (212, 206, 200))
    p.done("f_deco")


def f_balcon():
    p = Draw(stucco(121))
    for i, ox, oy in bays():
        p.rect([ox + 60, oy + 70, ox + 452, oy + 470], (246, 244, 240))
        p.pane([ox + 74, oy + 84, ox + 250, oy + 470], 130 + i)
        p.pane([ox + 262, oy + 84, ox + 438, oy + 470], 134 + i)
        p.rect([ox, oy + 470, ox + 512, oy + 512], (208, 202, 196))
        p.rect([ox, oy + 498, ox + 512, oy + 512], (140, 134, 130))
        p.rect([ox + 16, oy + 318, ox + 496, oy + 328], (232, 240, 240))
        for k in range(21):
            p.rect([ox + 18 + k * 24, oy + 328, ox + 23 + k * 24, oy + 470], (232, 240, 240))
        if i in (1, 2):  # somebody lives there
            p.rect([ox + 340, oy + 330, ox + 420, oy + 420], [(214, 88, 86), (72, 140, 170)][i % 2])
            p.rect([ox + 70, oy + 420, ox + 116, oy + 470], (150, 92, 62))
            p.ellipse([ox + 54, oy + 350, ox + 132, oy + 430], (74, 126, 70))
    p.done("f_balcon")


def f_hotel():
    p = Draw(stucco(141))
    for i, ox, oy in bays():
        for k in range(3):
            p.rect([ox, oy + 20 + k * 16, ox + 512, oy + 27 + k * 16], (206, 200, 196))
        p.ellipse([ox + 70, oy + 130, ox + 230, oy + 290], (250, 248, 244))
        p.d.ellipse(p._s([ox + 86, oy + 146, ox + 214, oy + 274]), fill=(54, 84, 112))
        p.d.pieslice(p._s([ox + 86, oy + 146, ox + 214, oy + 274]), 130, 230, fill=(92, 132, 160))
        p.m.ellipse(p._s([ox + 86, oy + 146, ox + 214, oy + 274]), fill=255)
        p.rect([ox + 290, oy + 110, ox + 450, oy + 400], (250, 248, 244), r=10)
        p.pane([ox + 304, oy + 124, ox + 436, oy + 386], 150 + i)
        p.rect([ox + 304, oy + 208, ox + 436, oy + 214], (244, 240, 234))
        p.rect([ox + 276, oy + 400, ox + 464, oy + 416], (216, 210, 204))
    p.done("f_hotel")


def f_bureau():
    a = grain(flat((214, 216, 220)), 161, 0.05)
    p = Draw(a)
    for i, ox, oy in bays():
        p.rect([ox, oy, ox + 512, oy + 120], (196, 200, 206))
        p.rect([ox, oy + 112, ox + 512, oy + 120], (140, 146, 154))
        for k in range(2):
            p.pane([ox + k * 256 + 5, oy + 128, ox + k * 256 + 251, oy + 504], 170 + i * 2 + k)
        p.rect([ox, oy + 392, ox + 512, oy + 398], (120, 128, 138))
    p.done("f_bureau")


def f_brique():
    a = flat((214, 176, 158))
    rng = np.random.default_rng(181)
    row = yy // 32
    x = (xx + (row % 2) * 48) % N
    a *= (1 + (rng.random((32, 12)) - 0.5) * 0.3)[row, np.minimum(x // 96, 11)][..., None]
    a[((yy % 32) < 4) | ((x % 96) < 4)] = (206, 198, 188)
    p = Draw(stains(grain(a, 182, 0.12), 183, 0.5))
    for i, ox, oy in bays():
        p.rect([ox + 60, oy + 80, ox + 452, oy + 440], (52, 56, 62))
        for c in range(4):
            for r in range(3):
                b = [ox + 72 + c * 94, oy + 92 + r * 114, ox + 158 + c * 94, oy + 200 + r * 114]
                p.pane(b, 190 + i * 12 + c + r * 4, lit=255 if (c + r * 3 + i) % 5 else 90)
        p.rect([ox + 44, oy + 440, ox + 468, oy + 460], (198, 190, 180))
        p.rect([ox + 44, oy + 58, ox + 468, oy + 80], (198, 190, 180))
    p.done("f_brique")


def briques():  # those of an oven: as a wall of f_brique, without its windows
    rng = np.random.default_rng(186)
    row = yy // 64
    x = (xx + (row % 2) * 64) % N
    a = flat((206, 138, 108)) * (1 + (rng.random((16, 8)) - 0.5) * 0.34)[row, np.minimum(x // 128, 7)][..., None]
    a = grain(a, 187, 0.16)
    a[((yy % 64) < 6) | ((x % 128) < 6)] = (196, 184, 170)
    save("briques", stains(grain(a, 188, 0.05), 189, 0.5, (0.55, 0.48, 0.44), 2.6, 0.15))


def f_mur():
    a = stains(stucco(201, 0.07), 204, 0.5, (0.72, 0.7, 0.68), 2.6, 0.1)
    p = Draw(a)
    p.rect([700, 90, 800, 220], (240, 238, 232))
    p.pane([710, 100, 790, 210], 205)
    p.rect([690, 224, 810, 238], (214, 208, 200))
    p.rect([150, 0, 172, N], (190, 186, 182))  # a drain pipe
    for y_ in (120, 460, 800):
        p.rect([142, y_, 180, y_ + 14], (160, 156, 152))
    p.done("f_mur")


def f_tole():
    wave = np.cos(xx / N * 2 * np.pi * 24)
    a = flat((186, 192, 198)) * (1 + 0.17 * wave)[..., None]
    a[(yy % 512) < 8] *= 0.6
    save("f_tole", stains(stains(grain(a, 211, 0.07), 212, 0.6, (0.86, 0.6, 0.42), 2.8, 0.34), 213, 0.4, (0.7, 0.7, 0.7)))


def f_fac():
    a = slabs((232, 222, 202), (188, 176, 156), 128, 221, 0.04, 2, offset=True)
    p = Draw(stains(grain(a, 222, 0.06), 223, 0.35))
    for i, ox, oy in bays():
        p.rect([ox + 120, oy + 60, ox + 392, oy + 470], (246, 240, 226), r=130)
        p.rect([ox + 120, oy + 260, ox + 392, oy + 470], (246, 240, 226))
        p.pane([ox + 144, oy + 90, ox + 368, oy + 456], 230 + i, 110)
        p.d.rectangle(p._s([ox + 120, oy + 60, ox + 143, oy + 200]), fill=(246, 240, 226))
        for x in (218, 292):
            p.rect([ox + x, oy + 84, ox + x + 8, oy + 456], (238, 232, 218))
        for y_ in (200, 320):
            p.rect([ox + 144, oy + y_, ox + 368, oy + y_ + 8], (238, 232, 218))
        p.rect([ox + 100, oy + 470, ox + 412, oy + 492], (218, 206, 184))
    p.done("f_fac")


# --- ground floors: each layer holds two shops of 7 m by 3.5 m ---

SHOPS = [  # name, sign colour, letters, wall, awning, what is behind the glass
    ("AU BON GRILLE-PAIN", (180, 98, 40), (255, 244, 220), (246, 226, 196), ((206, 86, 60), (250, 240, 226)), "pain"),
    ("LAVERIE ESSORAGE MORAL", (40, 120, 170), (240, 250, 255), (222, 236, 242), None, "laverie"),
    ("FRIPERIE LE DÉGUISEMENT", (140, 60, 140), (255, 230, 120), (240, 220, 236), ((140, 60, 140), (250, 236, 246)), "habits"),
    ("BIJOUTERIE CARAT & FILS", (28, 44, 60), (236, 200, 110), (226, 226, 230), None, "bijoux"),
    ("FLEURISTE PÉTALE DOUCE", (54, 120, 84), (255, 226, 236), (232, 244, 228), ((90, 164, 116), (250, 250, 244)), "fleurs"),
    ("ÉPICERIE 24 H (OU PRESQUE)", (214, 160, 30), (40, 30, 20), (246, 238, 212), ((230, 180, 50), (250, 246, 230)), "epicerie"),
    ("COIFFEUR COUPE-CIRCUIT", (200, 40, 70), (255, 255, 255), (238, 236, 240), None, "coiffeur"),
    ("LIBRAIRIE PAGE BLANCHE", (70, 60, 50), (240, 230, 210), (232, 222, 204), ((90, 80, 66), (230, 220, 200)), "livres"),
    ("ÉLECTRO-MÉNAGE DE PRINTEMPS", (30, 90, 160), (255, 240, 80), (224, 232, 240), None, "electro"),
    ("PHARMACIE DE LA BAIE", (20, 140, 80), (255, 255, 255), (236, 246, 240), None, "pharmacie"),
    ("AGENCE LOIN D'ICI", (30, 150, 170), (255, 255, 255), (226, 244, 246), ((40, 170, 190), (244, 252, 252)), "voyages"),
    ("BANQUE DU DÉCOUVERT", (50, 54, 70), (220, 226, 240), (214, 216, 224), None, "banque"),
    ("ENCADREMENT DROIT", (110, 80, 50), (250, 236, 210), (238, 226, 210), None, "cadres"),
    ("POISSONNERIE LA BONNE LIGNE", (24, 80, 130), (230, 246, 255), (218, 234, 242), ((40, 110, 170), (244, 250, 255)), "poisson"),
    ("JOUETS PILES NON FOURNIES", (240, 100, 50), (255, 255, 255), (252, 236, 210), ((250, 200, 60), (250, 250, 250)), "jouets"),
    ("À LOUER (VRAIMENT)", (120, 120, 124), (250, 250, 250), (222, 220, 216), None, "vide"),
]


def goods(p, kind, box, seed):
    rng = np.random.default_rng(seed)
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    if kind == "vide":
        for _ in range(3):
            x, y = rng.uniform(x0, x1 - 90), rng.uniform(y0, y1 - 110)
            p.rect([x, y, x + 76, y + 100], (226, 222, 206), 150)
        return
    for row in range(3 if kind not in ("habits", "laverie", "coiffeur", "banque") else 1):
        base = y1 - 8 - row * h * 0.31
        if kind in ("laverie",):
            for k in range(4):
                x = x0 + 14 + k * (w - 20) / 4
                p.rect([x, y1 - h * 0.6, x + w / 4 - 18, y1 - 6], (232, 236, 240), 210, r=6)
                p.ellipse([x + 14, y1 - h * 0.5, x + w / 4 - 32, y1 - h * 0.5 + w / 4 - 46], (90, 140, 170), 255)
            return
        if kind == "habits":
            for k in range(5):
                x = x0 + 26 + k * (w - 40) / 5
                c = [(214, 80, 90), (240, 190, 70), (70, 130, 180), (100, 170, 120), (170, 100, 180)][k]
                p.poly([(x + 30, y0 + 40), (x + 62, y0 + 74), (x + 54, y1 - 40), (x + 6, y1 - 40), (x, y0 + 74)], c, 220)
                p.ellipse([x + 14, y0 + 6, x + 46, y0 + 38], (224, 200, 180), 220)
            return
        if kind == "coiffeur":
            for k in range(2):
                x = x0 + 40 + k * w * 0.48
                p.rect([x, y0 + 20, x + w * 0.3, y0 + h * 0.5], (190, 214, 224), 255)
                p.rect([x + 16, y1 - h * 0.36, x + w * 0.24, y1 - 20], (180, 40, 60), 200, r=10)
            return
        if kind == "banque":
            p.rect([x0 + 20, y1 - h * 0.35, x1 - 20, y1 - 6], (140, 120, 96), 200)
            p.text(((x0 + x1) / 2, y0 + h * 0.3), "TAUX : NON", (250, 240, 200), size=40, width=w * 0.8, glass=255)
            return
        p.rect([x0, base, x1, base + 7], (150, 128, 100), 190)
        x = x0 + 8
        while x < x1 - 40:
            s = rng.uniform(26, 54)
            c = tuple(int(v) for v in rng.integers(70, 245, 3))
            if kind == "pain":
                c = tuple(int(v * rng.uniform(0.8, 1.1)) for v in (214, 158, 92))
                p.ellipse([x, base - s * 0.62, x + s, base], c, 230)
            elif kind == "fleurs":
                p.rect([x + s * 0.3, base - 20, x + s * 0.7, base], (176, 110, 80), 220)
                for _ in range(7):
                    q, r_ = x + rng.uniform(0, s), base - rng.uniform(24, 66)
                    p.ellipse([q - 9, r_ - 9, q + 9, r_ + 9], [(244, 120, 150), (250, 210, 90), (240, 240, 250), (190, 110, 210)][rng.integers(0, 4)], 240)
            elif kind == "bijoux":
                p.ellipse([x, base - 30, x + 30, base - 2], (40, 44, 60), 240)
                p.ellipse([x + 9, base - 24, x + 21, base - 12], (250, 226, 150), 255)
            elif kind == "poisson":
                p.poly([(x, base - 16), (x + s, base - 28), (x + s * 1.3, base - 6), (x + s, base - 4)], (170, 196, 210), 240)
            elif kind == "cadres":
                p.rect([x, base - s * 1.3, x + s, base], (120, 80, 44), 200)
                p.rect([x + 6, base - s * 1.3 + 6, x + s - 6, base - 6], c, 230)
            elif kind == "electro":
                p.rect([x, base - s, x + s, base], (226, 230, 234), 220, r=5)
                p.rect([x + 6, base - s + 8, x + s - 6, base - s * 0.4], (60, 130, 200), 255)
            else:
                p.rect([x, base - s * rng.uniform(0.7, 1.4), x + s * 0.8, base], c, 225, r=3)
            x += s + rng.uniform(4, 16)


def boutiques():
    for sheet in range(len(SHOPS) // 2):
        p = Draw(grain(flat((230, 226, 220)), 300 + sheet, 0.04))
        for k in range(2):
            name, sign, letters, wall, awning, inside = SHOPS[sheet * 2 + k]
            oy = k * 512
            p.rect([0, oy, N, oy + 512], wall)
            p.rect([0, oy + 478, N, oy + 512], tuple(int(v * 0.6) for v in wall))
            left = k % 2 == 0
            door = [60, oy + 170, 236, oy + 500] if left else [788, oy + 170, 964, oy + 500]
            glass = [280, oy + 160, 984, oy + 440] if left else [40, oy + 160, 744, oy + 440]
            for b in (door, glass):
                p.rect([b[0] - 14, b[1] - 14, b[2] + 14, b[3] + (0 if b is door else 14)], tuple(int(v * 0.75) for v in sign))
            p.d.rectangle(p._s(glass), fill=(250, 226, 178))
            p.m.rectangle(p._s(glass), fill=255)
            goods(p, inside, glass, 320 + sheet * 2 + k)
            if inside == "vide":
                p.d.rectangle(p._s(glass), outline=(200, 190, 170), width=30)
            p.poly([(glass[0], glass[3]), (glass[0], glass[1] + 60), (glass[0] + 150, glass[1]), (glass[0] + 210, glass[1]), (glass[0] + 30, glass[3])], (255, 240, 214), 255)
            goods(p, inside, [glass[0] + 6, glass[1] + 10, glass[2] - 6, glass[3]], 320 + sheet * 2 + k)
            p.rect([(glass[0] + glass[2]) / 2 - 4, glass[1], (glass[0] + glass[2]) / 2 + 4, glass[3]], tuple(int(v * 0.75) for v in sign))
            p.pane([door[0], door[1], door[2], door[3] - 90], 340 + sheet * 2 + k)
            p.rect([door[0], door[3] - 90, door[2], door[3]], tuple(int(v * 0.85) for v in sign))
            p.rect([door[2] - 26 if left else door[0] + 14, door[1] + 150, door[2] - 14 if left else door[0] + 26, door[1] + 230], (230, 220, 190))
            p.rect([door[0] + 34, door[1] + 60, door[2] - 34, door[1] + 104], (250, 250, 246), 255, r=6)
            p.text(((door[0] + door[2]) / 2, door[1] + 82), "OUVERT" if inside != "vide" else "FERMÉ", (180, 40, 40), "arialbd.ttf", 22, 100, glass=255)
            p.rect([20, oy + 22, 1004, oy + 128], sign, 0, r=10)
            p.d.rounded_rectangle(p._s([28, oy + 30, 996, oy + 120]), 8 * p.k, outline=letters, width=4 * p.k)
            p.text((512, oy + 75), name, letters, "ariblk.ttf", 62, 900, glass=255)
            if awning:
                for s in range(16):
                    x = s * 64
                    p.poly([(x, oy + 128), (x + 64, oy + 128), (x + 64, oy + 172), (x + 32, oy + 188), (x, oy + 172)], awning[s % 2])
        p.done("boutiques%d" % sheet, 0.5, lambda a, s=sheet: stains(a, 350 + s, 0.25, (0.8, 0.77, 0.74)))


# --- signs and posters ---

BOARDS = [  # what is written, letters, ground, font: four to a layer, each 4 wide by 1 high
    ("FRENNI FAZX\nBURGERS & PIZZA", (255, 226, 120), (150, 26, 34), "ariblk.ttf"),
    ("L'UNDERGROUND  ↓", (255, 70, 190), (18, 8, 26), "ariblk.ttf"),
    ("CAFÉ LE GRAIN", (255, 246, 226), (92, 54, 36), "georgiab.ttf"),
    ("INÈS  MÉCANIQUE & DISCRÉTION", (255, 210, 60), (30, 52, 74), "ariblk.ttf"),
    ("CASINO LE JETON D'OR", (255, 214, 90), (90, 10, 30), "georgiab.ttf"),
    ("SALLE D'ARCADE", (90, 240, 255), (28, 14, 60), "ariblk.ttf"),
    ("LE PETIT NÉON", (30, 30, 34), (240, 236, 226), "georgiab.ttf"),
    ("AÉROPORT DE BAIE-NÉON", (255, 255, 255), (20, 84, 140), "arialbd.ttf"),
    ("UNIVERSITÉ", (90, 66, 30), (236, 226, 200), "georgiab.ttf"),
    ("BRIGADE ANTI-ROBOTS", (240, 246, 255), (24, 44, 96), "arialbd.ttf"),
    ("NÉOTRONIQUE S.A.", (40, 220, 200), (30, 34, 42), "arialbd.ttf"),
    ("RÉSIDENCE LES FLAMANTS", (255, 120, 160), (250, 236, 236), "georgiab.ttf"),
    ("LOCATION DE PARASOLS", (30, 110, 160), (250, 240, 200), "arialbd.ttf"),
    ("GLACES  2 BOULES 2 VIS", (220, 70, 110), (236, 250, 246), "ariblk.ttf"),
    ("SORTIE DES ARTISTES", (240, 240, 240), (60, 60, 66), "arialbd.ttf"),
    ("PLAGE  →", (255, 255, 255), (30, 130, 90), "arialbd.ttf"),
    ("HÔTEL DES VAGUES", (120, 230, 255), (24, 40, 74), "georgiab.ttf"),
    ("LE FLAMBOYANT", (255, 110, 90), (70, 14, 40), "georgiab.ttf"),
    ("MOTEL AZUR  (EAU INCLUSE)", (255, 240, 120), (30, 110, 150), "ariblk.ttf"),
    ("CINÉMA LE MUET", (255, 236, 190), (110, 20, 26), "ariblk.ttf"),
    ("SUPER PAS CHER", (255, 255, 255), (220, 90, 30), "ariblk.ttf"),
    ("STATION L'INSTANT T", (255, 80, 90), (240, 244, 246), "ariblk.ttf"),
    ("PONT EN TRAVAUX DEPUIS 1987", (30, 30, 30), (246, 190, 40), "arialbd.ttf"),
    ("FOURRIÈRE  (SOURIRES INTERDITS)", (240, 244, 255), (60, 66, 80), "arialbd.ttf"),
    ("AUTO NÉON", (255, 255, 255), (20, 20, 30), "ariblk.ttf"),
    ("CLINIQUE DU PHARE", (255, 255, 255), (30, 150, 120), "arialbd.ttf"),
    ("SAPEURS-POMPIERS", (255, 240, 200), (190, 24, 30), "ariblk.ttf"),
    ("LA POSTE (RESTANTE)", (30, 50, 120), (250, 206, 40), "ariblk.ttf"),
    ("LE MUSCLE MOU", (30, 30, 30), (255, 150, 60), "ariblk.ttf"),
    ("ENTREPÔT 7  (RIEN À VOIR)", (220, 226, 230), (70, 74, 80), "arialbd.ttf"),
    ("↓  LES ÉTAGES  ↓", (255, 120, 90), (26, 10, 14), "arialbd.ttf"),
    ("MAIRIE DE BAIE-NÉON", (250, 236, 190), (34, 70, 60), "georgiab.ttf"),
]


def panneaux():
    for sheet in range(len(BOARDS) // 4):
        p = Draw(flat((40, 40, 44)))
        for k in range(4):
            text, ink, ground, face = BOARDS[sheet * 4 + k]
            oy = k * 256
            p.rect([0, oy, N, oy + 256], ground, 40)
            p.d.rectangle(p._s([14, oy + 14, N - 14, oy + 242]), outline=ink, width=8 * p.k)
            p.m.rectangle(p._s([14, oy + 14, N - 14, oy + 242]), outline=255, width=8 * p.k)
            p.text((512, oy + 128), text, ink, face, 92 if "\n" in text else 120, 900, glass=255)
        p.done("panneaux%d" % sheet, 0)


ADS = [  # four to a layer
    ("NUIT\nBLANCHE", "le festival de la plage\nvenez comme vous êtes", (40, 10, 70), (255, 120, 210)),
    ("OREILLES\nSUSPECTES ?", "appelez la BAR\nréponse sous 3 à 5 semaines", (26, 50, 110), (240, 244, 255)),
    ("RAPPEL\nPRODUIT", "modèles 1987 à 1993\nNéotronique vous reprend", (226, 230, 232), (190, 30, 40)),
    ("HUILE\nLUXOR", "la seule qui ne grince pas\n(goût citron)", (246, 196, 60), (60, 34, 10)),
    ("BAIE-NÉON", "320 jours de soleil\n45 de pannes de courant", (30, 160, 180), (255, 246, 220)),
    ("FRENNI\nFAZX", "un burger acheté\naucune question posée", (150, 26, 34), (255, 230, 160)),
    ("LOUEZ\nMOINS CHER", "studio avec vue\nsur les poubelles", (240, 236, 226), (40, 90, 60)),
    ("ELLES SONT\nPARMI NOUS", "conférence annulée,\nl'oratrice était en charge", (20, 20, 26), (120, 255, 140)),
    ("CE SOIR\nFRENNI", "deux spectacles\nzéro pause", (90, 12, 40), (255, 210, 90)),
    ("BONFIE\nÀ LA BASSE", "elle joue juste\ndésolé d'avance", (50, 30, 110), (190, 170, 255)),
    ("AUTO NÉON", "roulez maintenant\non verra après", (16, 18, 28), (90, 240, 255)),
    ("COURS DE\nDANSE", "articulations fournies\ngraisse en supplément", (250, 236, 210), (200, 40, 90)),
]


def affiches():
    for sheet in range(len(ADS) // 4):
        p = Draw(flat((60, 60, 64)))
        for k in range(4):
            head, text, ground, ink = ADS[sheet * 4 + k]
            ox, oy = (k % 2) * 512, (k // 2) * 512
            p.rect([ox, oy, ox + 512, oy + 512], ground, 110)
            p.d.rectangle(p._s([ox + 16, oy + 16, ox + 496, oy + 496]), outline=ink, width=7 * p.k)
            p.text((ox + 256, oy + 190), head, ink, "ariblk.ttf", 92, 430, glass=170)
            p.text((ox + 256, oy + 390), text, ink, "arialbd.ttf", 36, 440, glass=170, spacing=8)
        p.done("affiches%d" % sheet, 0.4, lambda a, s=sheet: stains(a, 370 + s, 0.2, (0.85, 0.82, 0.8)))


# --- inside ---

def papier():
    a = flat((236, 232, 224))
    x, y = xx % 256 - 128, yy % 256 - 128
    fan = np.hypot(x, y + 100)
    a[(np.abs(fan % 44 - 22) < 3) & (np.abs(x) < 120)] *= 0.86
    a[xx % 256 < 4] *= 0.84
    h = int(N * 0.10)
    a[N - h:] = np.array((222, 216, 206)) * (1 + 0.05 * np.linspace(1, -1, h))[:, None, None]
    a[N - h - 6:N - h] *= 0.6
    save("papier", stains(grain(a, 381, 0.04), 382, 0.25, (0.84, 0.82, 0.8)))


def lambris():
    a = flat((228, 230, 226))
    a[int(N * 0.62):] = (198, 206, 204)
    band = (yy > N * 0.60) & (yy < N * 0.62)
    a[band] = (240, 240, 236)
    low = yy > N * 0.62
    a[low & (xx % 128 < 5)] *= 0.75
    a[yy > N * 0.95] *= 0.7
    save("lambris", stains(grain(a, 391, 0.05), 392, 0.3, (0.8, 0.78, 0.74)))


def atelier():
    a = slabs((214, 218, 220), (170, 176, 180), 128, 401, 0.03, 2)
    a[(yy > N * 0.55)] = a[(yy > N * 0.55)] * np.array((0.42, 0.56, 0.72))
    a[(yy > N * 0.53) & (yy < N * 0.55)] = (240, 200, 60)
    p = Draw(stains(grain(a, 402, 0.06), 403, 0.6, (0.55, 0.52, 0.5)))
    rng = np.random.default_rng(404)
    p.rect([560, 150, 960, 470], (150, 120, 84))  # the board with the tools
    for k in range(11):
        x, h = 584 + k * 34, rng.uniform(70, 200)
        p.rect([x, 180, x + 12, 180 + h], [(200, 60, 50), (190, 194, 200), (240, 190, 50)][k % 3], r=5)
        p.ellipse([x - 8, 168, x + 20, 196], (180, 184, 190))
    p.done("atelier")


def moquette():
    a = flat((132, 30, 52))
    x, y = xx % 256 - 128, yy % 256 - 128
    d = np.abs(x) + np.abs(y)
    a[(d < 100) & (d > 88)] = (222, 170, 70)
    a[d < 34] = (222, 170, 70)
    a[(np.hypot(np.abs(x) - 128, np.abs(y) - 128) < 30)] = (40, 70, 110)
    save("tapis", grain(stains(a, 411, 0.3, (0.7, 0.68, 0.66)), 412, 0.34, 0.1))


def ecrans_ville():
    """Four screens: the arcade game, the departures, the radio, the news."""
    p = Draw(flat((8, 10, 18)))
    p.rect([0, 0, 512, 512], (30, 8, 50), 255)
    p.text((256, 170), "NUIT\nBLANCHE", (255, 210, 80), "ariblk.ttf", 100, 430, glass=255)
    p.text((256, 380), "insère une pièce\n(ou une vis)", (140, 240, 255), "arialbd.ttf", 38, 430, glass=255)
    p.rect([512, 0, 1024, 512], (10, 20, 34), 255)
    for i, line in enumerate(["DÉPARTS", "19:40  SHANGHAI   À L'HEURE", "20:15  BANGKOK    PRESQUE", "21:05  PARIS      EN GRÈVE", "23:59  AILLEURS   ANNULÉ"]):
        p.text((540, 60 + i * 88), line, (255, 200, 60) if i else (240, 244, 255), "consolab.ttf", 34 if i else 50, 460, anchor="lm", glass=255)
    p.rect([0, 512, 512, 1024], (20, 24, 26), 255)
    for i in range(20):
        h = 40 + 150 * abs(np.sin(i * 1.7))
        p.rect([30 + i * 23, 900 - h, 46 + i * 23, 900], (60, 230, 160), 255)
    p.text((256, 600), "RADIO SEL 98.7", (240, 250, 244), "arialbd.ttf", 44, 440, glass=255)
    p.rect([512, 512, 1024, 1024], (150, 20, 30), 255)
    p.text((768, 640), "FLASH INFO", (255, 255, 255), "ariblk.ttf", 60, 440, glass=255)
    p.text((768, 800), "« Une lapine de deux\nmètres ? Je n'ai rien vu »\ndéclare toute la ville", (255, 236, 210), "arialbd.ttf", 34, 450, glass=255, spacing=8)
    p.done("ecrans", 0)


def tube():
    """What shines all over: neon tubes, lamp heads."""
    save("tube", flat((255, 255, 255)), np.full((N, N), 255, np.uint8))


def blanc():
    save("blanc", grain(flat((250, 250, 250)), 421, 0.02))


# --- what is cut out: a palm leaf, a hedge, a wire fence, the far away skyline ---

def feuilles():
    k = 2
    im = Image.new("RGBA", (N * k, N * k), (58, 110, 48, 0))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(431)
    # a palm leaf, from left to right, in the upper half: it folds along its spine (make_town.gd), which is in the middle
    many = 76
    for i in range(many):
        t = i / (many - 1)
        x = 10 + t * 974
        long = 246 * (0.40 + 0.60 * np.sin(np.pi * min(1.0, 0.14 + t * 0.74)) ** 0.9) * (1 - 0.6 * t ** 3)
        for side in (-1, 1):
            a = np.radians(76 - 48 * t + rng.uniform(-4, 4))
            out = np.array((np.cos(a), side * np.sin(a)))
            across = np.array((-out[1], out[0])) * (8.5 - 2.5 * t)
            root = np.array((x, 256.0))
            c = rng.uniform(0.82, 1.14)
            col = np.array((74, 142, 58) if side < 0 else (62, 124, 52)) * c
            if rng.random() < 0.10:  # a dry one
                col = np.array((150, 138, 70)) * c
            belly, end = root + out * long * 0.45, root + out * long
            d.polygon([tuple(v * k) for v in (root - across * 0.5, belly - across, end, belly + across, root + across * 0.5)], fill=tuple(int(v) for v in col) + (255,))
            d.line([tuple((root + out * long * 0.05) * k), tuple((root + out * long * 0.8) * k)], fill=tuple(int(v * 0.8) for v in col) + (255,), width=k)
    d.polygon([(8 * k, 249 * k), (1000 * k, 254 * k), (1000 * k, 258 * k), (8 * k, 263 * k)], fill=(158, 154, 82, 255))
    # leaves of a hedge, lower left
    for _ in range(1500):
        x, y = rng.uniform(16, 496), rng.uniform(540, 1008)
        edge = min((x - 0) / 60, (512 - x) / 60, (y - 512) / 80, 1.0)
        if rng.random() > edge:
            continue
        r, a = rng.uniform(9, 20), rng.uniform(0, np.pi)
        c = rng.uniform(0.6, 1.2)
        dx, dy = np.cos(a) * r, np.sin(a) * r
        d.polygon([((x - dx) * k, (y - dy) * k), ((x - dy * 0.45) * k, (y + dx * 0.45) * k), ((x + dx) * k, (y + dy) * k), ((x + dy * 0.45) * k, (y - dx * 0.45) * k)],
            fill=(int(64 * c), int(120 * c), int(54 * c), 255))
    d.rectangle([512 * k, 512 * k, N * k, N * k], fill=(0, 0, 0, 0))
    # a wire fence, lower middle: drawn apart, or its wires would go through the hedge
    wire = Image.new("RGBA", (256 * k, 256 * k), (170, 176, 180, 0))
    e = ImageDraw.Draw(wire)
    for q in range(-256, 256, 32):
        e.line([(q * k, 0), ((q + 256) * k, 256 * k)], fill=(170, 176, 180, 255), width=3 * k)
        e.line([((q + 256) * k, 0), (q * k, 256 * k)], fill=(170, 176, 180, 255), width=3 * k)
    im.paste(wire, (512 * k, 512 * k))
    # flowers, lower right
    for _ in range(170):
        x, y, r = rng.uniform(790, 1004), rng.uniform(790, 1004), rng.uniform(8, 17)
        d.line([(x * k, y * k), (x * k, min(1023, y + 60) * k)], fill=(70, 130, 60, 255), width=3 * k)
        c = [(244, 110, 150), (250, 200, 80), (246, 246, 250), (180, 100, 210)][rng.integers(0, 4)]
        for j in range(5):
            a = j * 2 * np.pi / 5
            d.ellipse([(x + np.cos(a) * r * 0.6 - r * 0.5) * k, (y + np.sin(a) * r * 0.6 - r * 0.5) * k, (x + np.cos(a) * r * 0.6 + r * 0.5) * k, (y + np.sin(a) * r * 0.6 + r * 0.5) * k], fill=c + (255,))
        d.ellipse([(x - r * 0.35) * k, (y - r * 0.35) * k, (x + r * 0.35) * k, (y + r * 0.35) * k], fill=(250, 220, 120, 255))
    a = np.asarray(im.resize((N, N), Image.LANCZOS), float).copy()
    clear = a[..., 3] < 8
    a[clear, :3] = (70, 118, 56)
    a[(clear & (xx >= 512) & (xx < 768) & (yy >= 512) & (yy < 768)), :3] = (170, 176, 180)
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "feuilles.png"))


def horizon():
    """The other side of the bay: towers, dark by day, their windows (alpha) lit at night; the sky is black in it."""
    im = Image.new("RGB", (N, N), (0, 0, 0))
    mask = Image.new("L", (N, N), 0)
    d, m = ImageDraw.Draw(im), ImageDraw.Draw(mask)
    rng = np.random.default_rng(441)
    for row in range(4):  # four different strips
        low = row * 256 + 255
        for layer, tone in ((0, 0.62), (1, 0.8)):
            x = -10
            while x < N:
                w = int(rng.integers(18, 60))
                h = int(rng.integers(40, 130) * (1.5 if layer == 0 else 0.9) * (0.5 + 0.7 * np.sin((x + row * 200) / N * np.pi * 2) ** 2))
                h = min(h, 235)
                c = tuple(int(v * tone) for v in (96, 118, 146))
                d.rectangle([x, low - h, x + w, low], fill=c)
                m.rectangle([x, low - h, x + w, low], fill=0)
                for wy in range(low - h + 6, low - 4, 7):
                    for wx in range(x + 4, x + w - 3, 6):
                        if rng.random() < 0.33:
                            m.rectangle([wx, wy, wx + 2, wy + 3], fill=int(rng.integers(90, 255)))
                x += w + int(rng.integers(0, 14))
    save("horizon", np.asarray(im, float), np.asarray(mask))


def motifs():  # what is printed on T-shirts (addons/nuit_bake/cast.gd): four, on nothing
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    h = N // 2

    def words(text, x, y, size, color):
        f = font("arialbd.ttf", size)
        d.text((x, y), text, font=f, fill=color, anchor="mm")
    # a moon over the town
    d.ellipse([96, 60, 416, 380], fill=(255, 214, 92, 255))
    d.ellipse([190, 30, 480, 320], fill=(0, 0, 0, 0))
    for x, w, t in [(110, 46, 300), (162, 60, 250), (228, 40, 320), (274, 66, 268), (346, 54, 306)]:
        d.rectangle([x, t, x + w, 390], fill=(236, 64, 150, 255))
        for wy in range(t + 14, 380, 26):
            d.rectangle([x + 10, wy, x + 18, wy + 10], fill=(255, 240, 190, 255))
    words("NUIT BLANCHE", 256, 440, 54, (255, 255, 255, 255))
    # a slice
    o = h
    d.polygon([(o + 256, 400), (o + 110, 110), (o + 402, 110)], fill=(255, 200, 70, 255))
    d.pieslice([o + 96, 50, o + 416, 170], 180, 360, fill=(196, 112, 48, 255))
    d.rectangle([o + 104, 108, o + 408, 132], fill=(196, 112, 48, 255))
    for x, y in [(210, 180), (300, 190), (250, 262), (262, 330)]:
        d.ellipse([o + x - 26, y - 26, o + x + 26, y + 26], fill=(206, 44, 40, 255))
    words("CHEZ MAUD", o + 256, 446, 62, (255, 255, 255, 255))
    # a sunset
    d.ellipse([86, o + 50, 426, o + 390], fill=(255, 120, 90, 255))
    for k in range(5):
        d.rectangle([60, o + 236 + k * 32, 450, o + 244 + k * 32 + k * 3], fill=(0, 0, 0, 0))
    d.line([(256, o + 390), (244, o + 300), (262, o + 170)], fill=(40, 22, 60, 255), width=20)
    for a in range(0, 360, 45):
        r = np.radians(a - 12)
        d.line([(262, o + 170), (262 + 105 * np.cos(r), o + 160 + 62 * np.sin(r)), (262 + 140 * np.cos(r), o + 196 + 60 * np.sin(r))], fill=(40, 22, 60, 255), width=18, joint="curve")
    words("BAIE-NÉON", 256, o + 446, 62, (255, 255, 255, 255))
    # a robot in love
    d.rounded_rectangle([o + 110, o + 110, o + 402, o + 340], 40, fill=(120, 226, 232, 255))
    d.rectangle([o + 248, o + 56, o + 264, o + 112], fill=(120, 226, 232, 255))
    d.ellipse([o + 236, o + 36, o + 276, o + 76], fill=(255, 80, 120, 255))
    for x in (190, 322):
        d.ellipse([o + x - 40, o + 170, o + x, o + 210], fill=(255, 60, 110, 255))
        d.ellipse([o + x, o + 170, o + x + 40, o + 210], fill=(255, 60, 110, 255))
        d.polygon([(o + x - 38, o + 200), (o + x + 38, o + 200), (o + x, o + 246)], fill=(255, 60, 110, 255))
    d.rounded_rectangle([o + 190, o + 276, o + 322, o + 300], 10, fill=(24, 40, 60, 255))
    words("100 % HUMAINE", o + 256, o + 420, 58, (255, 255, 255, 255))
    a = np.asarray(im)
    Image.fromarray(a).save(os.path.join(OUT, "motifs.png"))


ALL = [route, carrefour, trottoir, sable, herbe, planches, terrazzo, damier, parquet, toit, f_deco, f_balcon, f_hotel, f_bureau, f_brique, briques, f_mur, f_tole, f_fac,
    boutiques, panneaux, affiches, papier, lambris, atelier, moquette, ecrans_ville, blanc, tube, feuilles, horizon, motifs]

if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    os.makedirs(OUT, exist_ok=True)
    wanted = [f for f in ALL if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]]
    with ProcessPoolExecutor(4) as pool:
        for job in [pool.submit(f) for f in wanted]:
            job.result()
    files = os.listdir(OUT)
    print("%d pictures, %.1f MB" % (len(files), sum(os.path.getsize(os.path.join(OUT, f)) for f in files) / 1e6))
