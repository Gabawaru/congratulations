"""Draws the textures of the levels made for Nuit Blanche (Backrooms, playroom, pools, school, car
park): every pixel comes from this script, nothing is taken from a game or a photo.
    python tools/make_level_textures.py        -> game/assets/textures/*.jpg
Wall textures cover the whole height of a wall (skirting board at the bottom); the others tile."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "textures")


def noise(size, beta, seed):
    """Tiling noise in -1..1; a bigger beta is smoother."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(size) * size
    r = np.hypot(*np.meshgrid(f, f))
    r[0, 0] = 1
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((size, size))) / r ** (beta / 2)).real
    n -= n.mean()
    return n / np.abs(n).max()


def flat(size, rgb):
    return np.ones((size, size, 3)) * np.array(rgb, float)


def stains(img, seed, amount, tint=(0.55, 0.45, 0.3), beta=3.2, level=0.25):
    m = np.clip((noise(img.shape[0], beta, seed) - level) * 3, 0, 1)[..., None] * amount
    return img * (1 - m) + img * np.array(tint) * m


def grain(img, seed, amount, beta=0.6):
    return img * (1 + noise(img.shape[0], beta, seed)[..., None] * amount)


def save(name, img, quality=88):
    if isinstance(img, np.ndarray):
        img = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    img.save(os.path.join(OUT, name + ".jpg"), quality=quality)


def tiles(size, count, rgb, grout, seed, vary=0.06, gap=3, bevel=5):
    img = flat(size, rgb)
    rng = np.random.default_rng(seed)
    step = size // count
    y, x = np.mgrid[0:size, 0:size]
    tone = 1 + (rng.random((count, count)) - 0.5) * 2 * vary
    img *= tone[(y // step) % count, (x // step) % count][..., None]
    dx, dy = np.minimum(x % step, step - 1 - x % step), np.minimum(y % step, step - 1 - y % step)
    edge = np.minimum(dx, dy)
    img *= (1 + 0.10 * np.clip(1 - np.abs(edge - gap - bevel / 2) / bevel, 0, 1))[..., None]
    line = (edge < gap)[..., None]
    return np.where(line, np.array(grout, float), img)


def skirting(img, rgb, height=0.05, line=0.25):
    h = img.shape[0]
    k = int(h * height)
    img[h - k:] = np.array(rgb, float) * (1 + 0.15 * np.linspace(1, -1, k))[:, None, None]
    img[h - k - 3:h - k] *= line
    return img


def grime(img, seed, amount=0.35):
    """Darker towards the floor, with drips from the top."""
    h = img.shape[0]
    y = np.linspace(0, 1, h)[:, None]
    low = np.clip((y - 0.72) * 3, 0, 1) * (0.6 + 0.4 * noise(h, 2.6, seed))
    drip = np.repeat(np.clip(noise(h, 1.4, seed + 1)[:1] - 0.35, 0, 1), h, 0) * np.clip(1 - y * 1.4, 0, 1) * 1.6
    return img * (1 - amount * np.clip(low + drip, 0, 1))[..., None]


def cars():
    """The bodywork, tinted by the level (a side, the top, the two ends: see car() in make_levels.gd),
    and what keeps its own colours: wheel, headlight, rear light, plates, grille, window."""
    K = 2  # drawn bigger, for smooth lines
    im = Image.new("RGB", (1024 * K, 1024 * K), (238, 238, 238))
    d = ImageDraw.Draw(im)
    dark, faint, light = (58, 58, 60), (196, 196, 196), (255, 255, 255)

    def side(x, y):  # metres from the middle, metres from the ground
        return ((x + 2.15) / 4.3 * 1024 * K, (0.95 - y) / 0.8 * 256 * K)

    def top(x, z):
        return ((x + 2.15) / 4.3 * 1024 * K, (512 + z / 0.87 * 256) * K)

    def end(which, z, y):
        return ((which * 512 + 256 + z / 0.87 * 256) * K, (768 + (0.95 - y) / 0.75 * 256) * K)

    def seam(points, wide=5, colour=dark):
        d.line(points, fill=colour, width=wide, joint="curve")

    # the side
    d.line([side(-1.95, 0.665), side(1.9, 0.665)], fill=light, width=5)
    d.line([side(-1.95, 0.648), side(1.9, 0.648)], fill=(188, 188, 190), width=8)
    seam([side(0.82, 0.95), side(0.80, 0.7), side(0.77, 0.335), side(-0.86, 0.335), side(-0.90, 0.46), side(-0.97, 0.62), side(-1.05, 0.80), side(-1.08, 0.95)])
    seam([side(-0.14, 0.95), side(-0.14, 0.335)])
    seam([side(1.78, 0.15), side(1.80, 0.62), side(2.15, 0.66)])
    seam([side(-1.80, 0.15), side(-1.82, 0.60), side(-2.15, 0.62)])
    for x in (-0.03, -0.92):
        a, b = side(x - 0.085, 0.79), side(x + 0.085, 0.745)
        d.rounded_rectangle([a, b], 14, fill=(120, 120, 122))
        d.rounded_rectangle([a[0] + 8, a[1] + 4, b[0] - 8, b[1] - 12], 9, fill=(232, 232, 232))
    a, b = side(-1.63, 0.80), side(-1.49, 0.66)
    d.ellipse([a, b], outline=dark, width=4)
    d.rectangle([side(-2.15, 0.295), side(2.15, 0.15)], fill=(44, 45, 48))
    # the top
    seam([top(2.02, -0.60), top(1.02, -0.735), top(0.98, 0.0), top(1.02, 0.735), top(2.02, 0.60)])
    for z in (-0.36, 0.36):
        d.line([top(1.05, z * 1.1), top(2.0, z * 0.8)], fill=light, width=6)
        d.line([top(1.05, z * 1.1 - 0.012), top(2.0, z * 0.8 - 0.012)], fill=faint, width=6)
    for z in (-0.3, 0.3):
        seam([top(1.07, z + 0.24), top(1.03, z - 0.02), top(1.05, z - 0.26)], 8, (40, 40, 42))
    seam([top(-1.80, -0.66), top(-1.84, 0.0), top(-1.80, 0.66)])
    seam([top(-1.80, -0.66), top(-2.15, -0.60)])
    seam([top(-1.80, 0.66), top(-2.15, 0.60)])
    # the front, then the back
    seam([end(0, -0.87, 0.60), end(0, -0.5, 0.575), end(0, 0.5, 0.575), end(0, 0.87, 0.60)])
    d.rounded_rectangle([end(0, -0.52, 0.42), end(0, 0.52, 0.30)], 16, fill=(26, 27, 30))
    for z in (-0.68, 0.68):
        a = end(0, z, 0.36)
        d.ellipse([a[0] - 26, a[1] - 26, a[0] + 26, a[1] + 26], fill=(70, 72, 76), outline=dark, width=5)
    seam([end(1, -0.60, 0.95), end(1, -0.56, 0.66), end(1, -0.36, 0.585), end(1, 0.36, 0.585), end(1, 0.56, 0.66), end(1, 0.60, 0.95)])
    seam([end(1, -0.87, 0.565), end(1, 0.87, 0.565)])
    d.rounded_rectangle([end(1, -0.32, 0.80), end(1, 0.32, 0.64)], 10, fill=(150, 150, 152))
    for which in (0, 1):
        d.rectangle([end(which, -0.87, 0.275), end(which, 0.87, 0.2)], fill=(44, 45, 48))
    a = np.asarray(im.resize((1024, 1024), Image.LANCZOS), float)
    # years in a damp basement: dust, dirt thrown up by the wheels, drips
    y, x = np.mgrid[0:1024, 0:1024]
    dirt = np.zeros((1024, 1024))
    low = np.clip((y[:256] / 256 - 0.42) * 1.5, 0, 1)
    for wheel in (-1.30, 1.32):
        cx, cy = (wheel + 2.15) / 4.3 * 1024, (0.95 - 0.32) / 0.8 * 256
        r = np.hypot((x[:256] - cx) / 238.0, (y[:256] - cy) / 320.0)  # same scale both ways, in metres
        low = np.maximum(low, np.clip(1.75 - r / 0.36, 0, 1) * 0.9)
    dirt[:256] = low
    dirt[768:] = np.clip(((y[768:] - 768) / 256 - 0.45) * 1.4, 0, 1)
    dirt *= 0.55 + 0.45 * np.clip(noise(1024, 1.8, 70) * 2.2 + 0.5, 0, 1)
    a *= 1 - dirt[..., None] * np.array([0.42, 0.48, 0.56])
    dust = np.clip(noise(1024, 2.4, 71) * 1.6 + 0.25, 0, 1)[..., None]
    a = a * (1 - 0.16 * dust)
    drops = np.clip(noise(1024, 0.9, 72) * 3 - 1.1, 0, 1)[..., None]
    a = a * (1 - 0.22 * drops)
    save("carrosserie", grain(a, 73, 0.03), 90)

    im = Image.new("RGB", (2048, 2048), (24, 25, 28))
    d = ImageDraw.Draw(im)
    # wheel: tyre, rim, five pairs of spokes
    c = 512
    d.ellipse([0, 0, 1023, 1023], fill=(27, 27, 29))
    for r, colour in ((496, (38, 38, 40)), (470, (24, 24, 26)), (380, (40, 40, 42)), (366, (22, 22, 24))):
        d.ellipse([c - r, c - r, c + r, c + r], fill=colour)
    d.ellipse([c - 352, c - 352, c + 352, c + 352], fill=(150, 153, 158))
    d.ellipse([c - 326, c - 326, c + 326, c + 326], fill=(20, 21, 23))
    for k in range(5):
        for turn in (-0.17, 0.17):
            t = 2 * np.pi * k / 5 - np.pi / 2
            p = [(np.cos(t + turn * 0.7) * 70, np.sin(t + turn * 0.7) * 70), (np.cos(t + turn) * 338, np.sin(t + turn) * 338),
                 (np.cos(t + turn * 1.75) * 338, np.sin(t + turn * 1.75) * 338), (np.cos(t + turn * 3.2) * 90, np.sin(t + turn * 3.2) * 90)]
            d.polygon([(c + q[0], c + q[1]) for q in p], fill=(142, 146, 151))
            d.line([(c + p[0][0], c + p[0][1]), (c + p[1][0], c + p[1][1])], fill=(196, 200, 204), width=6)
    d.ellipse([c - 104, c - 104, c + 104, c + 104], fill=(132, 136, 141))
    d.ellipse([c - 52, c - 52, c + 52, c + 52], fill=(52, 54, 58))
    for k in range(5):
        t = 2 * np.pi * k / 5
        q = (c + np.cos(t) * 78, c + np.sin(t) * 78)
        d.ellipse([q[0] - 12, q[1] - 12, q[0] + 12, q[1] + 12], fill=(48, 50, 54))
    # headlight, its indicator on the right
    d.rounded_rectangle([1032, 8, 2040, 504], 60, fill=(66, 70, 76))
    d.rounded_rectangle([1050, 26, 2022, 486], 48, fill=(172, 180, 188))
    for k in range(9):
        d.line([(1070 + k * 82, 40), (1070 + k * 82, 472)], fill=(150, 158, 166), width=10)
    for x0 in (1230, 1560):
        for r, colour in ((190, (112, 118, 126)), (172, (214, 220, 226)), (120, (146, 154, 162)), (70, (246, 248, 250)), (34, (206, 212, 218))):
            d.ellipse([x0 - r, 256 - r, x0 + r, 256 + r], fill=colour)
    d.rounded_rectangle([1800, 50, 2006, 462], 34, fill=(222, 128, 38))
    for k in range(7):
        d.line([(1806, 82 + k * 58), (2000, 82 + k * 58)], fill=(190, 96, 26), width=8)
    # rear light: red, white for going backwards, orange
    d.rounded_rectangle([1032, 520, 2040, 1016], 60, fill=(58, 12, 14))
    d.rounded_rectangle([1052, 540, 2020, 996], 46, fill=(168, 20, 24))
    d.rounded_rectangle([1090, 790, 1390, 966], 24, fill=(214, 216, 214))
    d.rounded_rectangle([1420, 790, 1980, 966], 24, fill=(206, 104, 30))
    for k in range(12):
        d.line([(1070 + k * 82, 560), (1070 + k * 82, 764)], fill=(208, 46, 44), width=16)
    # plates
    try:
        font = ImageFont.truetype("arialbd.ttf", 154)
    except OSError:
        font = ImageFont.load_default(154)
    for k, text in enumerate(("SA-187-VE", "FN-020-AF")):
        oy = 1024 + k * 256
        d.rounded_rectangle([4, oy + 4, 1019, oy + 251], 26, fill=(222, 223, 214), outline=(40, 40, 42), width=8)
        d.rectangle([12, oy + 14, 96, oy + 241], fill=(34, 62, 142))
        d.rectangle([927, oy + 14, 1011, oy + 241], fill=(34, 62, 142))
        d.text((512, oy + 130), text, fill=(26, 26, 30), font=font, anchor="mm")
    # grille
    d.rectangle([0, 1536, 1023, 2047], fill=(18, 19, 21))
    for k in range(9):
        d.rectangle([0, 1552 + k * 58, 1023, 1568 + k * 58], fill=(84, 88, 94))
    d.ellipse([402, 1682, 622, 1902], fill=(176, 180, 184), outline=(70, 72, 76), width=12)
    d.polygon([(512, 1716), (586, 1842), (438, 1842)], fill=(60, 62, 66))
    a = np.asarray(im.resize((1024, 1024), Image.LANCZOS), float)
    a[:512, :512] *= (1 - 0.35 * np.clip(noise(512, 1.8, 74) * 1.6 + 0.4, 0, 1))[..., None] * np.array([1.0, 0.96, 0.9])
    # window: the ceiling in it at the top, a band of light across, dust at the bottom
    v, u = np.mgrid[0:512, 0:512] / 511.0
    glass = 20 + 46 * np.clip(1 - v * 1.5, 0, 1) ** 1.4
    band = np.clip(1 - np.abs((u + v * 0.55) - 0.62) / 0.10, 0, 1) * 14 + np.clip(1 - np.abs((u + v * 0.55) - 0.86) / 0.04, 0, 1) * 10
    haze = np.clip((v - 0.6) * 1.2, 0, 1) * (14 + 10 * noise(512, 2.0, 75))
    g = (glass + band)[..., None] * np.array([0.86, 1.0, 1.12]) + haze[..., None] * np.array([1.0, 0.94, 0.82])
    a[512:, 512:] = g
    save("voiture", grain(a, 76, 0.03), 90)


def van():
    """The pizzeria's van: a side, the back doors, plain paint for the rest, and its sign."""
    K = 2
    im = Image.new("RGB", (1024 * K, 1024 * K), (232, 230, 222))
    d = ImageDraw.Draw(im)
    dark = (60, 60, 62)

    def side(x, y):  # metres from the middle, metres from the ground
        return ((x + 2.4) / 4.85 * 1024 * K, (2.2 - y) / 1.9 * 512 * K)

    def back(z, y):
        return ((z + 0.95) / 1.9 * 512 * K, (512 + (2.2 - y) / 1.9 * 512) * K)

    def seam(points, wide=5):
        d.line(points, fill=dark, width=wide, joint="curve")

    d.rectangle([side(-2.4, 1.04), side(2.45, 0.90)], fill=(168, 38, 34))
    d.rectangle([side(-2.4, 0.875), side(2.45, 0.85)], fill=(214, 160, 52))
    seam([side(0.50, 1.99), side(0.50, 0.46), side(1.05, 0.46), side(1.13, 0.80), side(1.66, 1.02), side(1.72, 1.28)])  # the driver's door
    seam([side(0.50, 1.99), side(1.02, 1.97), side(1.72, 1.28)])
    seam([side(0.36, 1.97), side(0.36, 0.46), side(-0.98, 0.46), side(-0.98, 1.97), side(0.36, 1.97)])  # the sliding one
    seam([side(-2.2, 1.20), side(0.36, 1.20)], 9)
    for x in (0.62, -0.86):
        a, b = side(x, 1.19), side(x + 0.2, 1.125)
        d.rounded_rectangle([a, b], 12, fill=(44, 45, 48))
    d.rectangle([side(-2.4, 0.40), side(2.45, 0.30)], fill=(44, 45, 48))
    d.rectangle([back(-0.95, 1.04), back(0.95, 0.90)], fill=(168, 38, 34))
    d.rectangle([back(-0.95, 0.875), back(0.95, 0.85)], fill=(214, 160, 52))
    seam([back(0, 2.0), back(0, 0.5)], 6)
    seam([back(-0.72, 0.5), back(-0.72, 1.98), back(0.72, 1.98), back(0.72, 0.5), back(-0.72, 0.5)])
    d.rounded_rectangle([back(0.05, 1.22), back(0.13, 1.08)], 8, fill=(44, 45, 48))
    for y in (0.62, 1.78):
        for z in (-0.76, 0.68):
            d.rectangle([back(z, y + 0.05), back(z + 0.08, y - 0.05)], fill=(120, 120, 120))
    # the sign
    d.rectangle([1024, 1536, 2047, 2047], fill=(168, 38, 34))
    d.rounded_rectangle([1050, 1562, 2021, 2021], 60, outline=(240, 214, 150), width=10)
    try:
        big, small = ImageFont.truetype("ariblk.ttf", 158), ImageFont.truetype("segoepr.ttf", 84)
    except OSError:
        big, small = ImageFont.load_default(158), ImageFont.load_default(84)
    d.text((1536, 1722), "PIZZERIA", fill=(250, 236, 200), font=big, anchor="mm")
    d.text((1536, 1896), "ouverte toute la nuit", fill=(246, 196, 84), font=small, anchor="mm")
    a = np.asarray(im.resize((1024, 1024), Image.LANCZOS), float)
    y, x = np.mgrid[0:1024, 0:1024]
    dirt = np.zeros((1024, 1024))
    low = np.clip((y[:512] / 512 - 0.72) * 2.4, 0, 1)
    for wheel in (-1.6, 1.6):
        r = np.hypot((x[:512] - (wheel + 2.4) / 4.85 * 1024) / 211.0, (y[:512] - (2.2 - 0.35) / 1.9 * 512) / 269.5)
        low = np.maximum(low, np.clip(1.8 - r / 0.42, 0, 1) * 0.9)
    dirt[:512] = low
    dirt[512:, :512] = np.clip(((y[512:, :512] - 512) / 512 - 0.6) * 1.9, 0, 1)
    dirt *= 0.55 + 0.45 * np.clip(noise(1024, 1.8, 80) * 2.2 + 0.5, 0, 1)
    a *= 1 - dirt[..., None] * np.array([0.42, 0.48, 0.56])
    a *= 1 - 0.18 * np.clip(noise(1024, 2.4, 81) * 1.6 + 0.25, 0, 1)[..., None]
    rust = np.clip(noise(1024, 1.7, 82) * 3 - 1.5, 0, 1)[..., None] * np.clip(dirt * 1.5 + 0.15, 0, 1)[..., None]
    a = a * (1 - rust) + np.array([118, 66, 34]) * rust
    save("camionnette", grain(a, 83, 0.03), 90)


def shutter():
    """A rolling shutter, whole: curved slats, a hazard band at the foot."""
    N, step, foot = 512, 21, 50
    y, x = np.mgrid[0:N, 0:N]
    t = (y % step) / (step - 1)
    img = flat(N, (142, 148, 154)) * (0.62 + 0.46 * np.sin(np.pi * np.clip(t * 0.9 + 0.08, 0, 1)) ** 0.8)[..., None]
    img[y % step == step - 1] *= 0.4
    band = y >= N - foot
    img[band] = np.where((((x + y) // 32) % 2 == 0)[..., None], (222, 176, 44), (34, 33, 32))[band]
    img[(y >= N - foot - 3) & (y < N - foot)] *= 0.35
    img[y >= N - 6] = (70, 72, 74)
    img[(x < 5) | (x >= N - 5)] *= 0.6
    save("rideau", stains(grain(img, 62, 0.09, 0.9), 63, 0.5, (0.68, 0.52, 0.40), 2.6, 0.3))


def main():
    os.makedirs(OUT, exist_ok=True)
    cars()
    shutter()
    van()
    N = 1024
    y, x = np.mgrid[0:N, 0:N]

    # Backrooms: yellow paper with faint chevrons, damp carpet, office ceiling
    w = flat(N, (196, 176, 96))
    chevron = ((x + np.abs((y % 64) - 32) * 1.0) % 64) < 5
    w[chevron] *= 0.93
    w[(x % 128) < 3] *= 0.9
    w = grime(stains(grain(w, 1, 0.10), 2, 0.55, (0.62, 0.52, 0.30)), 3, 0.35)
    save("papier_jaune", skirting(w, (120, 100, 52)))
    c = grain(grain(flat(N, (146, 126, 74)), 4, 0.55, 0.2), 5, 0.18, 1.6)
    save("moquette", stains(c, 6, 0.6, (0.5, 0.42, 0.3)))
    t = grain(tiles(N, 2, (205, 200, 178), (120, 115, 100), 7, 0.04, 6, 8), 8, 0.05)
    holes = noise(N, 0.1, 9) > 0.62
    t[holes] *= 0.72
    save("dalles_plafond", stains(t, 10, 0.5, (0.78, 0.66, 0.42), level=0.35))
    p = flat(512, (255, 252, 235))
    yy, xx = np.mgrid[0:512, 0:512]
    p[((xx // 16 + yy // 16) % 2) == 0] *= 0.95
    p[(xx < 16) | (xx > 495) | (yy < 16) | (yy > 495)] = (150, 150, 140)
    save("panneau_lumineux", p)

    # Pools: white and teal tiles
    save("carrelage_blanc", stains(grain(tiles(N, 8, (226, 234, 232), (150, 165, 164), 11), 12, 0.03), 13, 0.25, (0.72, 0.85, 0.82)))
    save("carrelage_bleu", stains(grain(tiles(N, 16, (92, 178, 186), (190, 214, 214), 14, 0.14, 2, 3), 15, 0.04), 16, 0.3, (0.6, 0.85, 0.85)))

    # Playroom: foam puzzle floor, painted wall, bright plastic
    cols = np.array([(226, 74, 66), (68, 142, 224), (250, 196, 58), (92, 190, 98)], float)
    half = N // 2
    wob = (np.sin(x / N * np.pi * 16) > 0) * 14
    wob2 = (np.sin(y / N * np.pi * 16) > 0) * 14
    f = cols[(((y + wob) // half) % 2 * 2 + ((x + wob2) // half) % 2).astype(int) % 4]
    seam = (np.minimum((y + wob) % half, half - (y + wob) % half) < 4) | (np.minimum((x + wob2) % half, half - (x + wob2) % half) < 4)
    f[seam] *= 0.55
    dots = (np.hypot((x % 32) - 16, (y % 32) - 16) < 6)
    f[dots] *= 0.92
    save("sol_mousse", stains(grain(f, 17, 0.08), 18, 0.4, (0.6, 0.55, 0.5)))
    im = Image.new("RGB", (N, N), (132, 196, 232))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(19)
    for _ in range(9):  # clouds
        cx, cy = rng.integers(60, N - 60), rng.integers(70, 330)
        for k in range(5):
            r = int(rng.integers(26, 48))
            ox = int(cx + (k - 2) * 34)
            d.ellipse([ox - r, cy - r * 0.7, ox + r, cy + r * 0.7], fill=(238, 246, 250))
    for _ in range(12):  # stars
        cx, cy, r = rng.integers(40, N - 40), rng.integers(40, 420), rng.integers(12, 24)
        pts = [(cx + (r if k % 2 == 0 else r * 0.45) * np.sin(k * np.pi / 5), cy - (r if k % 2 == 0 else r * 0.45) * np.cos(k * np.pi / 5)) for k in range(10)]
        d.polygon(pts, fill=(252, 222, 96))
    for k, col in enumerate([(226, 74, 66), (244, 144, 56), (250, 210, 70), (92, 190, 98), (68, 142, 224), (150, 92, 200)]):
        d.rectangle([0, 470 + k * 26, N, 496 + k * 26], fill=col)
    d.rectangle([0, 626, N, N], fill=(246, 226, 190))
    for k in range(8):  # a picket fence
        d.rounded_rectangle([k * 128 + 14, 690, k * 128 + 114, N + 40], 48, fill=(236, 206, 158), outline=(206, 168, 116), width=5)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(1)), float)
    save("mur_jeux", skirting(grime(stains(grain(a, 20, 0.06), 21, 0.45, (0.6, 0.55, 0.5)), 22, 0.4), (70, 110, 170)))
    save("plastique", stains(grain(flat(512, (236, 236, 236)), 23, 0.05), 24, 0.25, (0.75, 0.72, 0.68)))

    # School: speckled floor, two-tone wall, lockers, blackboard
    save("lino", stains(grain(tiles(N, 8, (176, 172, 150), (120, 116, 100), 25, 0.10, 1, 1), 26, 0.14, 0.2), 27, 0.45, (0.55, 0.5, 0.42)))
    s = flat(N, (214, 206, 178))
    s[int(N * 0.52):] = (92, 132, 112)
    s[int(N * 0.505):int(N * 0.52)] = (58, 82, 72)
    save("mur_ecole", skirting(grime(stains(grain(s, 28, 0.06), 29, 0.4, (0.62, 0.56, 0.46)), 30, 0.45), (48, 44, 40)))
    im = Image.new("RGB", (512, 1024), (84, 112, 138))
    d = ImageDraw.Draw(im)
    d.rectangle([10, 10, 501, 1013], outline=(40, 56, 72), width=8)
    for k in range(6):
        d.rectangle([130, 90 + k * 30, 382, 102 + k * 30], fill=(38, 50, 62))
        d.rectangle([130, 820 + k * 30, 382, 832 + k * 30], fill=(38, 50, 62))
    d.rectangle([420, 470, 452, 590], fill=(178, 182, 186))
    d.rectangle([180, 330, 330, 390], fill=(224, 222, 208))
    a = np.asarray(im.resize((512, 512)), float)
    save("casier", stains(grain(a, 31, 0.06), 32, 0.5, (0.72, 0.5, 0.36)))
    im = Image.new("RGB", (1024, 512), (36, 62, 50))
    d = ImageDraw.Draw(im)
    try:
        font = ImageFont.truetype("segoepr.ttf", 64)
        small = ImageFont.truetype("segoepr.ttf", 36)
    except OSError:
        font = small = ImageFont.load_default(48)
    d.text((70, 60), "Ne restez pas ici\n    la nuit.", fill=(206, 214, 206), font=font)
    d.text((610, 330), "7 + 1 = une de trop", fill=(180, 190, 182), font=small)
    for k in range(7):
        d.line([(700 + k * 34, 120), (706 + k * 34, 210)], fill=(200, 206, 200), width=5)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(0.8)).resize((512, 512)), float)
    save("tableau", a * (1 + 0.25 * noise(512, 2.2, 33)[..., None]))

    # Car park: concrete walls with a painted band, stained floor
    b = grain(stains(flat(N, (142, 142, 138)), 34, 0.45, (0.62, 0.6, 0.56), 2.4, 0.1), 35, 0.16, 1.0)
    joints = (x % 512 < 4)
    b[joints] *= 0.6
    for cx in range(128, N, 256):
        for cy in (200, 620):
            b[np.hypot(x - cx, y - cy) < 9] *= 0.55
    band = (y > N * 0.60) & (y < N * 0.72)
    b[band] = b[band] * 0.35 + np.array((214, 168, 44), float) * 0.62
    save("mur_beton", skirting(grime(b, 36, 0.5), (92, 92, 90)))
    g = grain(stains(stains(flat(N, (112, 112, 112)), 37, 0.6, (0.5, 0.5, 0.52), 2.6, 0.05), 38, 0.8, (0.35, 0.34, 0.36), 3.4, 0.42), 39, 0.22, 0.8)
    crack = np.abs(noise(N, 2.4, 40)) < 0.0035
    g[crack] *= 0.5
    save("sol_beton", g)
    save("plafond_beton", grain(stains(flat(N, (120, 120, 118)), 41, 0.4, (0.6, 0.58, 0.55), 2.6), 42, 0.12, 1.2))

    # Shared: wood, doors, metal, cardboard
    ring = noise(N, 2.2, 43)
    wood = flat(N, (150, 104, 62)) * (1 + 0.16 * np.sin((y / N * 24 + np.repeat(noise(N, 2.0, 44)[:, :1], N, 1) * 3 + ring * 1.2) * 2 * np.pi))[..., None]
    wood[(y % 256) < 4] *= 0.5
    save("bois", grain(wood, 45, 0.10, 0.6))

    def door(rgb, frame, panels, handle, seed):
        im = Image.new("RGB", (512, 1024), rgb)
        d = ImageDraw.Draw(im)
        for r in panels:
            d.rectangle(r, fill=tuple(int(v * 0.86) for v in rgb), outline=tuple(int(v * 0.62) for v in rgb), width=7)
        d.rectangle([0, 0, 511, 1023], outline=frame, width=12)
        d.rectangle([430, 500, 462, 590], fill=handle)
        d.ellipse([424, 520, 468, 564], fill=tuple(min(255, int(v * 1.2)) for v in handle))
        a = np.asarray(im.resize((512, 512)), float)
        return stains(grain(a, seed, 0.09), seed + 1, 0.45, (0.55, 0.5, 0.45))
    save("porte_bois", door((134, 88, 54), (74, 48, 30), [[70, 70, 390, 440], [70, 560, 390, 950]], (188, 160, 86), 46))
    save("porte_metal", door((108, 122, 128), (52, 60, 64), [[150, 120, 362, 330]], (196, 200, 202), 48))
    save("porte_jeux", door((240, 178, 60), (196, 84, 70), [[90, 100, 400, 400], [90, 600, 400, 920]], (80, 140, 214), 50))
    save("metal", stains(grain(flat(512, (128, 132, 136)), 52, 0.10, 0.9), 53, 0.5, (0.72, 0.52, 0.38), 2.8, 0.3))
    card = grain(flat(512, (176, 134, 86)), 54, 0.10, 0.7)
    card[:, 240:272] = (206, 186, 146)
    save("carton", card)

    # Posters and signs, four to a sheet (each a quarter)
    sheet = Image.new("RGB", (1024, 1024))
    d = ImageDraw.Draw(sheet)
    try:
        big, mid = ImageFont.truetype("ariblk.ttf", 76), ImageFont.truetype("arialbd.ttf", 38)
    except OSError:
        big = mid = ImageFont.load_default(60)
    def poster(ox, oy, bg, fg, head, text):
        d.rectangle([ox, oy, ox + 511, oy + 511], fill=bg)
        d.rectangle([ox + 16, oy + 16, ox + 495, oy + 495], outline=fg, width=8)
        font = big
        while hasattr(font, "font_variant") and d.multiline_textbbox((0, 0), head, font=font)[2] > 420:
            font = font.font_variant(size=font.size - 4)
        d.multiline_text((ox + 256, oy + 170), head, fill=fg, font=font, anchor="mm", align="center")
        d.multiline_text((ox + 256, oy + 380), text, fill=fg, font=mid, anchor="mm", align="center")
    poster(0, 0, (16, 96, 60), (236, 250, 240), "SORTIE", "suis la lumiere\nde l'ascenseur")
    poster(512, 0, (236, 196, 52), (30, 26, 20), "ON NE\nCOURT PAS", "il entend\nles pas")
    poster(0, 512, (150, 30, 34), (250, 236, 220), "PERDUE ?", "reste ou tu es,\non vient te chercher")
    poster(512, 512, (34, 44, 82), (240, 222, 130), "FERME\nLES PORTES", "ils ne savent pas\nles ouvrir")
    save("affiches", stains(grain(np.asarray(sheet, float), 55, 0.05), 56, 0.35, (0.7, 0.64, 0.52)))
    sheet = Image.new("RGB", (1024, 1024))
    d = ImageDraw.Draw(sheet)
    poster(0, 0, (24, 74, 160), (240, 244, 250), "P -7", "les dernieres places\nsont pour vous")
    poster(512, 0, (18, 104, 66), (240, 250, 244), "SORTIE", "par l'ascenseur\nuniquement")
    poster(0, 512, (240, 200, 40), (24, 24, 24), "PIETONS", "longez les murs,\neteignez la lampe")
    poster(512, 512, (196, 40, 36), (250, 240, 230), "RIDEAUX\nCOUPE-FEU", "baissez-les\nderriere vous")
    save("panneaux", stains(grain(np.asarray(sheet, float), 57, 0.05), 58, 0.35, (0.7, 0.64, 0.52)))

    # A window on the night: moon, stars, bare trees
    im = Image.new("RGB", (N, N))
    d = ImageDraw.Draw(im)
    for k in range(N):
        t = k / N
        d.line([(0, k), (N, k)], fill=(int(14 + 46 * t), int(22 + 62 * t), int(52 + 84 * t)))
    rng = np.random.default_rng(59)
    for _ in range(90):
        cx, cy = rng.integers(0, N), rng.integers(0, 620)
        d.ellipse([cx, cy, cx + 3, cy + 3], fill=(190, 200, 225))
    for r in range(150, 62, -4):
        k = (150 - r) / 88
        d.ellipse([730 - r, 230 - r, 730 + r, 230 + r], fill=(int(34 + 90 * k), int(46 + 96 * k), int(86 + 90 * k)))
    d.ellipse([668, 168, 792, 292], fill=(236, 238, 226))

    def branch(x0, y0, angle, length, width):
        x1, y1 = x0 + np.cos(angle) * length, y0 - np.sin(angle) * length
        d.line([(x0, y0), (x1, y1)], fill=(8, 10, 18), width=max(1, int(width)))
        if length > 16:
            for turn in (-0.45, 0.35):
                branch(x1, y1, angle + turn + rng.normal(0, 0.12), length * rng.uniform(0.66, 0.8), width * 0.66)
    for foot, size in [(180, 190), (560, 150), (900, 210)]:
        branch(foot, N, np.pi / 2 + rng.normal(0, 0.08), size, 26)
    for r in ([0, 0, N, 34], [0, N - 34, N, N], [0, 0, 34, N], [N - 34, 0, N, N], [N // 2 - 14, 0, N // 2 + 14, N], [0, N // 2 - 12, N, N // 2 + 12]):
        d.rectangle(r, fill=(122, 126, 124))
    save("fenetre", im)

    # Water: the net of light that ripples draw (distance to the two nearest of scattered points), tiling
    yy, xx = np.mgrid[0:512, 0:512].astype(float)
    bend = lambda axis, turns, size, ph: size * np.sin(2 * np.pi * turns * axis / 512 + ph)
    wx, wy = xx + bend(yy, 2, 14, 0.4) + bend(yy, 5, 5, 2.0), yy + bend(xx, 2, 14, 1.7) + bend(xx, 4, 6, 0.9)
    a = np.zeros((512, 512))
    for seed, many, part in [(60, 34, 0.75), (61, 90, 0.35)]:
        pts = np.random.default_rng(seed).random((many, 2)) * 512
        near = np.sort(np.stack([np.hypot((wx - px + 256) % 512 - 256, (wy - py + 256) % 512 - 256) for px, py in pts]), axis=0)[:2]
        a += part * np.exp(-(near[1] - near[0]) / (90 / np.sqrt(many)))
    save("eau", np.repeat(np.clip(30 + a * 215, 0, 255)[..., None], 3, 2))

    # A pool of plastic balls, tiling
    im = Image.new("RGB", (N, N), (40, 34, 60))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(62)
    for k in range(620):
        cx, cy, r = rng.integers(0, N), rng.integers(0, N), 44
        base = [(222, 60, 62), (52, 126, 222), (250, 200, 50), (74, 182, 92), (236, 120, 44), (170, 84, 200)][k % 6]
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                x0, y0 = cx + ox, cy + oy
                if -60 < x0 < N + 60 and -60 < y0 < N + 60:
                    for j in range(5):
                        q = r * (1 - j * 0.17)
                        f_ = 0.55 + j * 0.13
                        d.ellipse([x0 - q - j * 2, y0 - q - j * 3, x0 + q - j * 2, y0 + q - j * 3], fill=tuple(min(255, int(c * f_)) for c in base))
                    d.ellipse([x0 - 20, y0 - 24, x0 - 8, y0 - 14], fill=(250, 246, 240))
    save("balles", grain(np.asarray(im.filter(ImageFilter.GaussianBlur(1)), float), 63, 0.04))

    # A shelf full of books, seen from the front
    im = Image.new("RGB", (N, N), (30, 20, 14))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(64)
    for row in range(5):
        low = 24 + (row + 1) * 196
        cx = 22
        while cx < N - 40:
            w_ = int(rng.integers(16, 44))
            if rng.random() < 0.06:
                cx += w_ * 2
                continue
            h_ = int(rng.integers(118, 168))
            col = np.array([(120, 40, 36), (38, 62, 104), (44, 84, 58), (150, 118, 62), (86, 58, 92), (170, 160, 140), (70, 66, 64)][rng.integers(0, 7)]) * rng.uniform(0.7, 1.15)
            col = tuple(int(min(255, c)) for c in col)
            d.rectangle([cx, low - h_, cx + w_ - 3, low], fill=col)
            d.rectangle([cx, low - h_, cx + 3, low], fill=tuple(int(c * 0.6) for c in col))
            for y_ in (0.18, 0.24, 0.8):
                d.line([(cx + 4, low - h_ + h_ * y_), (cx + w_ - 6, low - h_ + h_ * y_)], fill=(196, 170, 104), width=2)
            cx += w_
        d.rectangle([0, low, N, low + 24], fill=(116, 78, 46))
    for r in ([0, 0, 20, N], [N - 20, 0, N, N], [0, 0, N, 22]):
        d.rectangle(r, fill=(104, 70, 42))
    save("etagere", grain(np.asarray(im, float), 65, 0.08))

    # Screens, four to a sheet: two games, a game that is over, a drinks machine
    sheet = Image.new("RGB", (1024, 1024), (6, 8, 16))
    d = ImageDraw.Draw(sheet)
    alien = ["00100000100", "00010001000", "00111111100", "01101110110", "11111111111", "10111111101", "10100000101", "00011011000"]
    for r_ in range(3):
        for c_ in range(4):
            for j, line in enumerate(alien):
                for i, bit in enumerate(line):
                    if bit == "1":
                        d.rectangle([60 + c_ * 104 + i * 7, 70 + r_ * 92 + j * 7, 66 + c_ * 104 + i * 7, 76 + r_ * 92 + j * 7], fill=[(255, 80, 120), (90, 230, 140), (90, 180, 255)][r_])
    d.polygon([(256, 410), (226, 450), (286, 450)], fill=(120, 240, 255))
    d.rectangle([253, 350, 259, 392], fill=(255, 255, 160))
    for k in range(6):
        d.rounded_rectangle([540 + k * 78, 40, 596 + k * 78, 200], 14, outline=(60, 90, 255), width=7)
        d.rounded_rectangle([540 + k * 78, 300, 596 + k * 78, 470], 14, outline=(60, 90, 255), width=7)
    for k in range(12):
        d.ellipse([548 + k * 38, 246, 558 + k * 38, 256], fill=(255, 220, 160))
    d.pieslice([600, 222, 656, 278], 35, 325, fill=(255, 226, 60))
    d.multiline_text((256, 740), "GAME\nOVER", fill=(255, 60, 60), font=big, anchor="mm", align="center")
    d.text((256, 920), "encore une partie ?", fill=(230, 230, 230), font=mid, anchor="mm")
    d.rectangle([512, 512, 1023, 1023], fill=(200, 224, 236))
    for r_ in range(4):
        for c_ in range(7):
            col = [(210, 40, 44), (40, 120, 200), (240, 170, 40), (60, 160, 84)][(r_ + c_) % 4]
            d.rounded_rectangle([540 + c_ * 66, 540 + r_ * 118, 584 + c_ * 66, 628 + r_ * 118], 10, fill=col)
            d.rectangle([546 + c_ * 66, 568 + r_ * 118, 578 + c_ * 66, 594 + r_ * 118], fill=(240, 240, 240))
        d.rectangle([520, 630 + r_ * 118, 1016, 640 + r_ * 118], fill=(120, 134, 142))
    save("ecrans", sheet, 90)
    print("%d textures, %.1f MB" % (len(os.listdir(OUT)), sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)) / 1e6))


main()
