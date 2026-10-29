"""Draws the Nuit Blanche key art (affiche.svg): original silhouettes, logo, dating-sim dialogue box.

Run: tools/venv/Scripts/python.exe -I trailer/make_affiche.py
"""
import math
import random
from pathlib import Path

W, H = 1200, 1800
FLOOR = 1300
rng = random.Random(7)

# (x, height, rim colour, hair style, pose)
GIRLS = [
    (175, 560, "#ffb347", "long", "hip_r"),
    (330, 600, "#ff4f9a", "twin", "wave"),
    (470, 575, "#b46bff", "bob", "hip_l"),
    (600, 640, "#ffd9f0", "long", "front"),
    (735, 585, "#ff3b3b", "pony", "hip_r"),
    (870, 605, "#ffe066", "twin", "hip_l"),
    (1025, 570, "#5ee7ff", "bob", "wave"),
]


def girl(x, h, rim, hair, pose, i):
    """One silhouette, feet at (x, FLOOR), drawn in units of its height."""
    def p(px, py):
        return f"{x + px * h:.1f},{FLOOR - py * h:.1f}"

    parts = []
    hx, hy, hr = 0, 0.875, 0.058
    # Hair behind the head
    if hair == "long":
        parts.append(f'<path d="M{p(-0.075, 0.9)} Q{p(-0.1, 0.7)} {p(-0.085, 0.6)} L{p(0.085, 0.6)} Q{p(0.1, 0.7)} {p(0.075, 0.9)} Z"/>')
    elif hair == "twin":
        for s in (-1, 1):
            parts.append(f'<path d="M{p(s * 0.05, 0.92)} Q{p(s * 0.17, 0.85)} {p(s * 0.13, 0.62)} Q{p(s * 0.1, 0.75)} {p(s * 0.05, 0.86)} Z"/>')
    elif hair == "pony":
        parts.append(f'<path d="M{p(0.04, 0.93)} Q{p(0.16, 0.92)} {p(0.12, 0.68)} Q{p(0.09, 0.8)} {p(0.03, 0.88)} Z"/>')
    else:  # bob
        parts.append(f'<ellipse cx="{x:.1f}" cy="{FLOOR - 0.86 * h:.1f}" rx="{0.08 * h:.1f}" ry="{0.07 * h:.1f}"/>')
    parts.append(f'<ellipse cx="{x + hx * h:.1f}" cy="{FLOOR - hy * h:.1f}" rx="{hr * h:.1f}" ry="{hr * 1.12 * h:.1f}"/>')
    # Fringe / top of the hair
    parts.append(f'<path d="M{p(-0.066, 0.87)} Q{p(-0.06, 0.96)} {p(0, 0.952)} Q{p(0.06, 0.96)} {p(0.066, 0.87)} Q{p(0, 0.9)} {p(-0.066, 0.87)} Z"/>')
    # Neck, torso, skirt
    parts.append(f'<rect x="{x - 0.018 * h:.1f}" y="{FLOOR - 0.82 * h:.1f}" width="{0.036 * h:.1f}" height="{0.04 * h:.1f}"/>')
    parts.append(
        f'<path d="M{p(-0.085, 0.79)} Q{p(0, 0.81)} {p(0.085, 0.79)} L{p(0.06, 0.62)} Q{p(0.09, 0.56)} {p(0.085, 0.52)} '
        f'L{p(0.14, 0.4)} Q{p(0, 0.37)} {p(-0.14, 0.4)} L{p(-0.085, 0.52)} Q{p(-0.09, 0.56)} {p(-0.06, 0.62)} Z"/>'
    )
    # Legs
    for s in (-1, 1):
        parts.append(f'<path d="M{p(s * 0.055, 0.41)} L{p(s * 0.03, 0.41)} L{p(s * 0.028, 0.02)} L{p(s * 0.05, 0)} L{p(s * 0.06, 0.02)} Z"/>')
    # Arms
    arm = {
        "front": [((-0.085, 0.78), (-0.11, 0.6), (-0.06, 0.47)), ((0.085, 0.78), (0.11, 0.6), (0.06, 0.47))],
        "hip_r": [((-0.085, 0.78), (-0.11, 0.6), (-0.1, 0.45)), ((0.085, 0.78), (0.16, 0.65), (0.085, 0.56))],
        "hip_l": [((-0.085, 0.78), (-0.16, 0.65), (-0.085, 0.56)), ((0.085, 0.78), (0.11, 0.6), (0.1, 0.45))],
        "wave": [((-0.085, 0.78), (-0.11, 0.6), (-0.1, 0.45)), ((0.085, 0.78), (0.17, 0.86), (0.15, 0.99))],
    }[pose]
    for a, b, c in arm:
        parts.append(f'<path d="M{p(*a)} Q{p(*b)} {p(*c)}" fill="none" stroke="#08040c" stroke-width="{0.03 * h:.1f}" stroke-linecap="round"/>')
    body = "\n    ".join(parts)
    return f"""
  <ellipse cx="{x}" cy="{FLOOR - 0.5 * h:.0f}" rx="{0.25 * h:.0f}" ry="{0.55 * h:.0f}" fill="url(#halo{i})"/>
  <g fill="#08040c" filter="url(#rim{i})">
    {body}
  </g>
  <ellipse cx="{x}" cy="{FLOOR + 4}" rx="{0.13 * h:.0f}" ry="10" fill="{rim}" opacity=".35" filter="url(#soft)"/>"""


def heart(x, y, s, colour, op):
    return (f'<path transform="translate({x},{y}) scale({s})" opacity="{op}" fill="{colour}" filter="url(#soft)" '
            'd="M0,6 C-10,-4 -22,6 -10,18 L0,28 L10,18 C22,6 10,-4 0,6 Z"/>')


defs = []
for i, (_, _, rim, _, _) in enumerate(GIRLS):
    defs.append(f"""
  <radialGradient id="halo{i}"><stop offset="0" stop-color="{rim}" stop-opacity=".45"/><stop offset="1" stop-color="{rim}" stop-opacity="0"/></radialGradient>
  <filter id="rim{i}" x="-50%" y="-20%" width="200%" height="140%">
    <feMorphology in="SourceAlpha" operator="dilate" radius="2.5" result="fat"/>
    <feFlood flood-color="{rim}"/><feComposite in2="fat" operator="in" result="edge"/>
    <feGaussianBlur in="edge" stdDeviation="7" result="glow"/>
    <feMerge><feMergeNode in="glow"/><feMergeNode in="edge"/><feMergeNode in="SourceGraphic"/></feMerge>
  </filter>""")

eyes = []
for ex, ey, s in [(95, 1470, 1), (1105, 1500, 1.2), (250, 1700, .8), (960, 1710, .9)]:
    for d in (-1, 1):
        eyes.append(f'<circle cx="{ex + d * 13 * s}" cy="{ey}" r="{7 * s}" fill="#ff2a1a" filter="url(#glowr)"/>')
        eyes.append(f'<circle cx="{ex + d * 13 * s}" cy="{ey}" r="{2.5 * s}" fill="#ffe0d0"/>')

grid = []
for k in range(1, 14):  # basement floor in perspective
    y = FLOOR + (H - FLOOR) * (k / 13) ** 1.8
    grid.append(f'<line x1="0" y1="{y:.0f}" x2="{W}" y2="{y:.0f}"/>')
for k in range(-12, 13):
    grid.append(f'<line x1="{W / 2 + k * 30}" y1="{FLOOR}" x2="{W / 2 + k * 260}" y2="{H}"/>')

hearts = [heart(rng.uniform(60, 1140), rng.uniform(560, 1000), rng.uniform(.6, 1.6), rng.choice(["#ff4f9a", "#ffb3d1", "#ffcc66"]), round(rng.uniform(.35, .85), 2)) for _ in range(16)]
stars = [f'<circle cx="{rng.uniform(0, W):.0f}" cy="{rng.uniform(0, 700):.0f}" r="{rng.uniform(.6, 2.2):.1f}" fill="#fff" opacity="{rng.uniform(.2, .8):.2f}"/>' for _ in range(120)]
lights = []  # club spotlights from the ceiling
for i, (lx, ang, col) in enumerate([(150, 25, "#ff4f9a"), (450, 8, "#ffcc66"), (750, -8, "#b46bff"), (1050, -25, "#ff4f9a")]):
    a = math.radians(90 + ang)
    ex, ey = lx + math.cos(a) * 1500, math.sin(a) * 1500
    sx, sy = math.cos(a + math.pi / 2) * 170, math.sin(a + math.pi / 2) * 170
    lights.append(f'<polygon points="{lx},0 {ex + sx:.0f},{ey + sy:.0f} {ex - sx:.0f},{ey - sy:.0f}" fill="{col}" opacity=".09"/>')

svg = f"""<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#07020d"/><stop offset=".45" stop-color="#2b0a35"/><stop offset=".72" stop-color="#4a0f3e"/><stop offset=".73" stop-color="#0a0508"/><stop offset="1" stop-color="#000"/>
  </linearGradient>
  <linearGradient id="logo" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff6dc"/><stop offset=".55" stop-color="#ffcc66"/><stop offset="1" stop-color="#ff4f9a"/></linearGradient>
  <linearGradient id="beam" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#fff2c8" stop-opacity=".55"/><stop offset="1" stop-color="#fff2c8" stop-opacity="0"/></linearGradient>
  <linearGradient id="box" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1c0820" stop-opacity=".92"/><stop offset="1" stop-color="#0a030c" stop-opacity=".95"/></linearGradient>
  <filter id="soft"><feGaussianBlur stdDeviation="3"/></filter>
  <filter id="glowr" x="-200%" y="-200%" width="500%" height="500%"><feGaussianBlur stdDeviation="5" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
  <filter id="logoglow" x="-20%" y="-50%" width="140%" height="200%">
    <feGaussianBlur in="SourceAlpha" stdDeviation="14" result="b"/><feFlood flood-color="#ff4f9a" flood-opacity=".9"/><feComposite in2="b" operator="in" result="g"/>
    <feMerge><feMergeNode in="g"/><feMergeNode in="SourceGraphic"/></feMerge>
  </filter>
  <radialGradient id="vig" cx=".5" cy=".5" r=".75"><stop offset=".6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".75"/></radialGradient>
  {''.join(defs)}
</defs>
<rect width="{W}" height="{H}" fill="url(#sky)"/>
{''.join(stars)}
{''.join(lights)}
<g stroke="#ff4f9a" stroke-opacity=".16" stroke-width="2">{''.join(grid)}</g>
<polygon points="{W / 2 - 40},{FLOOR + 60} {W / 2 + 40},{FLOOR + 60} {W / 2 + 330},{FLOOR - 650} {W / 2 - 150},{FLOOR - 650}" fill="url(#beam)"/>
{''.join(eyes)}
{''.join(hearts)}
{''.join(girl(*g, i) for i, g in enumerate(GIRLS))}
<rect x="0" y="{FLOOR - 2}" width="{W}" height="4" fill="#ff4f9a" opacity=".7" filter="url(#soft)"/>

<g font-family="Impact, 'Arial Black', sans-serif" text-anchor="middle" filter="url(#logoglow)">
  <text x="{W / 2}" y="250" font-size="230" letter-spacing="14" fill="url(#logo)">NUIT</text>
  <text x="{W / 2}" y="470" font-size="230" letter-spacing="14" fill="url(#logo)">BLANCHE</text>
</g>
<text x="{W / 2}" y="545" text-anchor="middle" font-family="Georgia, serif" font-style="italic" font-size="44" fill="#ffd1e3">Sept filles. Quatre sous-sols. Une seule nuit.</text>

<g transform="translate(110,1370)">
  <rect width="980" height="230" rx="22" fill="url(#box)" stroke="#ff4f9a" stroke-width="3"/>
  <rect x="34" y="-30" width="220" height="56" rx="12" fill="#ff4f9a"/>
  <text x="144" y="9" text-anchor="middle" font-family="Impact, 'Arial Black', sans-serif" font-size="34" letter-spacing="3" fill="#fff">FRENNI</text>
  <text x="40" y="85" font-family="Georgia, serif" font-size="36" fill="#fff">« Tu es redescendu me chercher… ?</text>
  <text x="40" y="132" font-family="Georgia, serif" font-size="36" fill="#fff">Alors cette nuit, c'est moi qui t'invite. »</text>
  <text x="40" y="196" font-family="Impact, 'Arial Black', sans-serif" font-size="28" letter-spacing="2" fill="#ffcc66">▶ « Suis-moi. »</text>
  <text x="380" y="196" font-family="Impact, 'Arial Black', sans-serif" font-size="28" letter-spacing="2" fill="#bba">Pas ce soir.</text>
  <g transform="translate(700,170)">
    <text x="0" y="26" font-family="Impact, 'Arial Black', sans-serif" font-size="22" letter-spacing="3" fill="#ffd1e3">CONFIANCE</text>
    <rect x="130" y="6" width="130" height="22" rx="11" fill="none" stroke="#ffd1e3" stroke-width="2"/>
    <rect x="133" y="9" width="108" height="16" rx="8" fill="#ff4f9a"/>
  </g>
</g>

<g font-family="Impact, 'Arial Black', sans-serif" text-anchor="middle" letter-spacing="4">
  <text x="{W / 2}" y="1680" font-size="38" fill="#fff">SOLO · COOP JUSQU'À 5 · 59 MOMENTS À DÉBLOQUER</text>
  <text x="{W / 2}" y="1730" font-size="24" fill="#998" letter-spacing="6">DESCENDS. RETROUVE-LA. GAGNE SA CONFIANCE.</text>
</g>
<g transform="translate(1110,1735)">
  <circle r="42" fill="#000" stroke="#ff3b3b" stroke-width="5"/>
  <text y="13" text-anchor="middle" font-family="Impact, 'Arial Black', sans-serif" font-size="34" fill="#fff">18+</text>
</g>
<rect width="{W}" height="{H}" fill="url(#vig)" pointer-events="none"/>
</svg>
"""

if __name__ == "__main__":
    Path(__file__).with_name("affiche.svg").write_text(svg, encoding="utf-8")
    print("affiche.svg written")
