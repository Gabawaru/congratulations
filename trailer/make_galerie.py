"""Draws the Steam-style screenshot gallery (galerie-1..5.svg), 1920x1080, reusing the key-art silhouettes.

Run: tools/venv/Scripts/python.exe -I trailer/make_galerie.py
"""
import importlib.util
import random
from pathlib import Path

HERE = Path(__file__).parent
spec = importlib.util.spec_from_file_location("affiche", HERE / "make_affiche.py")
art = importlib.util.module_from_spec(spec)
spec.loader.exec_module(art)

W, H = 1920, 1080
IMPACT = "Impact, Arial Black, sans-serif"
SERIF = "Georgia, serif"
UI = "Segoe UI, Arial, sans-serif"
PINK, GOLD, RED, GREEN = "#ff4f9a", "#ffcc66", "#ff3b3b", "#6dff9a"
rng = random.Random(3)


def txt(x, y, s, size, fill="#fff", font=IMPACT, anchor="start", extra=""):
    return f'<text x="{x}" y="{y}" font-family="{font}" font-size="{size}" fill="{fill}" text-anchor="{anchor}" {extra}>{s}</text>'


def bar(x, y, w, h, frac, col, label):
    return (txt(x, y - 8, label, 20, "#ddd", IMPACT, extra='letter-spacing="3"')
            + f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{h / 2}" fill="#000" fill-opacity=".5" stroke="#fff" stroke-opacity=".7" stroke-width="2"/>'
            + f'<rect x="{x + 3}" y="{y + 3}" width="{(w - 6) * frac:.0f}" height="{h - 6}" rx="{(h - 6) / 2}" fill="{col}"/>')


def girl_at(floor, x, h, idx, hair, pose):
    art.FLOOR = floor
    return art.girl(x, h, art.GIRLS[idx][2], hair, pose, idx)


def mate(x, floor, h, colour, name):
    """A generic teammate: plain capsule silhouette with a name tag."""
    hw = h * .13
    return (f'<g fill="#0b0b10" stroke="{colour}" stroke-width="3">'
            f'<circle cx="{x}" cy="{floor - h * .88}" r="{h * .1}"/>'
            f'<rect x="{x - hw}" y="{floor - h * .76}" width="{hw * 2}" height="{h * .76}" rx="{hw}"/></g>'
            f'<rect x="{x - 70}" y="{floor - h - 52}" width="140" height="38" rx="8" fill="#000" fill-opacity=".6"/>'
            + txt(x, floor - h - 24, name, 26, colour, IMPACT, "middle", 'letter-spacing="2"'))


def corridor(vx, vy, fw, fh):
    out = [
        f'<polygon points="0,0 {W},0 {vx + fw},{vy - fh} {vx - fw},{vy - fh}" fill="#0a0a0b"/>',
        f'<polygon points="0,{H} {W},{H} {vx + fw},{vy + fh} {vx - fw},{vy + fh}" fill="#2a1e14"/>',
        f'<polygon points="0,0 {vx - fw},{vy - fh} {vx - fw},{vy + fh} 0,{H}" fill="#16231f"/>',
        f'<polygon points="{W},0 {vx + fw},{vy - fh} {vx + fw},{vy + fh} {W},{H}" fill="#121d1b"/>',
        f'<rect x="{vx - fw}" y="{vy - fh}" width="{fw * 2}" height="{fh * 2}" fill="#020202"/>',
    ]
    for k in range(1, 11):
        a = (1 / (1 + (k / 10) * 9) - .1) / .9
        x0, x1 = (vx - fw) * (1 - a), vx + fw + (W - vx - fw) * a
        y0, y1 = (vy - fh) * (1 - a), vy + fh + (H - vy - fh) * a
        out.append(f'<rect x="{x0:.0f}" y="{y0:.0f}" width="{x1 - x0:.0f}" height="{y1 - y0:.0f}" fill="none" stroke="#96aaaa" stroke-opacity="{.12 + .45 * a:.2f}" stroke-width="3"/>')
    return "".join(out)


def eyes(x, y, s, op=1):
    out = []
    for d in (-1, 1):
        out.append(f'<circle cx="{x + d * 13 * s}" cy="{y}" r="{7 * s}" fill="#ff2a1a" opacity="{op}" filter="url(#glowr)"/>')
        out.append(f'<circle cx="{x + d * 13 * s}" cy="{y}" r="{2.5 * s}" fill="#ffe0d0" opacity="{op}"/>')
    return "".join(out)


def token(x, y, r):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{GOLD}" filter="url(#glowy)"/><circle cx="{x}" cy="{y}" r="{r * .45}" fill="#fff8d0"/>'


def page(body, extra_defs=""):
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<defs>
  <filter id="soft"><feGaussianBlur stdDeviation="3"/></filter>
  <filter id="blur12"><feGaussianBlur stdDeviation="12"/></filter>
  <filter id="glowr" x="-200%" y="-200%" width="500%" height="500%"><feGaussianBlur stdDeviation="5" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
  <filter id="glowy" x="-200%" y="-200%" width="500%" height="500%"><feGaussianBlur stdDeviation="6" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
  <filter id="shadow"><feDropShadow dx="0" dy="2" stdDeviation="3" flood-color="#000" flood-opacity=".9"/></filter>
  <radialGradient id="vig" cx=".5" cy=".5" r=".75"><stop offset=".6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".7"/></radialGradient>
  {''.join(art.defs)}
  {extra_defs}
</defs>
{body}
<rect width="{W}" height="{H}" fill="url(#vig)"/>
</svg>"""


def salon():
    floor_back, floor_front = 800, 930
    lights = "".join(
        f'<polygon points="{lx},0 {lx + dx - 260},{H} {lx + dx + 260},{H}" fill="{c}" opacity=".08"/>'
        for lx, dx, c in [(250, 300, PINK), (800, -100, GOLD), (1300, 150, "#b46bff"), (1750, -350, PINK)])
    bokeh = "".join(
        f'<circle cx="{rng.uniform(0, W):.0f}" cy="{rng.uniform(0, 650):.0f}" r="{rng.uniform(8, 34):.0f}" fill="{rng.choice([PINK, GOLD, "#b46bff"])}" opacity="{rng.uniform(.12, .3):.2f}" filter="url(#blur12)"/>'
        for _ in range(40))
    girls = (girl_at(floor_back, 330, 380, 2, "bob", "wave") + girl_at(floor_back, 1560, 390, 6, "bob", "hip_l")
             + girl_at(floor_back, 1150, 370, 4, "pony", "wave")
             + girl_at(floor_front, 560, 520, 0, "long", "hip_r") + girl_at(floor_front, 1380, 500, 5, "twin", "front")
             + girl_at(floor_front, 920, 560, 1, "twin", "hip_l"))
    panel_x, panel_y = 1290, 250
    panel = f"""
<g transform="translate({panel_x},{panel_y})" filter="url(#shadow)">
  <rect width="560" height="420" rx="18" fill="#12051a" fill-opacity=".92" stroke="{PINK}" stroke-width="3"/>
  {txt(30, 60, "CHIKU", 46, PINK, IMPACT, extra='letter-spacing="4"')}
  {txt(30, 100, "« Encore toi ? Tu m'as manqué, tu sais. »", 24, "#fff", SERIF, extra='font-style="italic"')}
  {bar(30, 150, 500, 24, .64, PINK, "CONFIANCE  64 / 100")}
  <rect x="30" y="205" width="500" height="54" rx="10" fill="#fff" fill-opacity=".06"/>
  {txt(50, 241, "[1]  Offrir un cadeau  —  5 jetons", 26, "#fff", UI)}
  <rect x="30" y="270" width="500" height="54" rx="10" fill="#fff" fill-opacity=".06"/>
  {txt(50, 306, "[2]  Tenue suivante", 26, "#fff", UI)}
  <rect x="30" y="335" width="500" height="60" rx="10" fill="{PINK}" fill-opacity=".25" stroke="{PINK}"/>
  {txt(50, 373, "[3]  « Viens… j'ai envie d'un moment avec toi. »", 23, "#ffd1e3", SERIF, extra='font-style="italic"')}
</g>"""
    hud = (txt(50, 80, "SALON", 44, "#fff", IMPACT, extra='letter-spacing="6" filter="url(#shadow)"')
           + txt(50, 120, "JETONS  37   ·   FILLES SAUVÉES  6 / 7", 26, GOLD, IMPACT, extra='letter-spacing="2" filter="url(#shadow)"')
           + txt(W / 2, 1040, "E  parler   ·   Tab  galerie   ·   Ascenseur  →", 26, "#ddd", UI, "middle", 'filter="url(#shadow)"')
           + f'<circle cx="{W / 2}" cy="{H / 2}" r="5" fill="none" stroke="#fff" stroke-width="2"/>')
    body = f"""
<radialGradient id="room" cx=".5" cy=".55" r=".8"><stop offset="0" stop-color="#43124a"/><stop offset="1" stop-color="#07020a"/></radialGradient>
<rect width="{W}" height="{H}" fill="url(#room)"/>
<rect y="{floor_back - 20}" width="{W}" height="{H}" fill="#14060f"/>
<g stroke="{PINK}" stroke-opacity=".14" stroke-width="2">{''.join(f'<line x1="{W / 2 + k * 40}" y1="{floor_back - 20}" x2="{W / 2 + k * 260}" y2="{H}"/>' for k in range(-14, 15))}</g>
{lights}{bokeh}{girls}{panel}{hud}"""
    return page(body)


def nuit():
    vx, vy = 990, 500
    body = f"""
<rect width="{W}" height="{H}" fill="#000"/>
{corridor(vx, vy, 120, 90)}
{token(760, 860, 16)}{token(1180, 690, 9)}{token(940, 600, 6)}
<rect x="1360" y="790" width="34" height="54" rx="6" fill="{GREEN}" filter="url(#glowy)"/><rect x="1370" y="780" width="14" height="10" fill="{GREEN}"/>
<radialGradient id="torch" gradientUnits="userSpaceOnUse" cx="1000" cy="640" r="560"><stop offset="0" stop-color="#000" stop-opacity="0"/><stop offset=".55" stop-color="#000" stop-opacity=".5"/><stop offset="1" stop-color="#000" stop-opacity=".97"/></radialGradient>
<rect width="{W}" height="{H}" fill="url(#torch)"/>
<circle cx="1000" cy="640" r="420" fill="#ffe6b4" opacity=".07"/>
{eyes(1040, 486, 1.3)}{eyes(330, 420, 1.6, .8)}
<radialGradient id="danger" cx=".5" cy=".5" r=".7"><stop offset=".7" stop-color="#ff0000" stop-opacity="0"/><stop offset="1" stop-color="#ff0000" stop-opacity=".35"/></radialGradient>
<rect width="{W}" height="{H}" fill="url(#danger)"/>
{txt(50, 80, "-2  BACKROOM", 44, "#fff", IMPACT, extra='letter-spacing="6" filter="url(#shadow)"')}
{txt(50, 122, "Retrouve Fexa — elle t'attend quelque part dans le noir", 28, "#ffd1e3", SERIF, extra='font-style="italic" filter="url(#shadow)"')}
{txt(1870, 80, "JETONS  4 / 10", 40, GOLD, IMPACT, "end", 'letter-spacing="3" filter="url(#shadow)"')}
{txt(1870, 120, "3 TRAQUEURS", 26, RED, IMPACT, "end", 'letter-spacing="3" filter="url(#shadow)"')}
{bar(50, 950, 360, 26, .62, "#fff3c4", "LAMPE  62 %")}
{bar(50, 1020, 360, 26, .3, "#7fd0ff", "ENDURANCE")}
{txt(W / 2, 1000, "IL T'A VU.  F — braque ta lampe sur lui !", 34, RED, IMPACT, "middle", 'letter-spacing="3" filter="url(#shadow)"')}"""
    return page(body)


def coop():
    vx, vy = 960, 470
    floor = 900
    beams = "".join(
        f'<polygon points="{x},{y} {x + dx - 140},{vy - 40} {x + dx + 140},{vy + 60}" fill="#fff2c8" opacity=".13"/>'
        for x, y, dx in [(455, 700, 480), (895, 730, 60), (1620, 760, -640)])
    downed = f"""
<ellipse cx="1520" cy="{floor - 10}" rx="110" ry="26" fill="#0b0b10" stroke="#7fd0ff" stroke-width="3"/>
<circle cx="1610" cy="{floor - 22}" r="24" fill="#0b0b10" stroke="#7fd0ff" stroke-width="3"/>
<circle cx="1520" cy="{floor - 110}" r="44" fill="none" stroke="#ffffff" stroke-opacity=".25" stroke-width="10"/>
<circle cx="1520" cy="{floor - 110}" r="44" fill="none" stroke="{GREEN}" stroke-width="10" stroke-dasharray="190 400" transform="rotate(-90 1520 {floor - 110})"/>
{txt(1520, floor - 100, "E", 34, "#fff", IMPACT, "middle")}
{txt(1520, floor - 175, "LUCAS EST À TERRE — RELÈVE-LE", 28, "#7fd0ff", IMPACT, "middle", 'letter-spacing="2" filter="url(#shadow)"')}"""
    body = f"""
<rect width="{W}" height="{H}" fill="#000"/>
{corridor(vx, vy, 160, 110)}
<rect width="{W}" height="{H}" fill="#000" opacity=".55"/>
<rect x="{vx - 70}" y="{vy - 80}" width="140" height="170" fill="{GREEN}" opacity=".35" filter="url(#blur12)"/>
{txt(vx, vy - 100, "ASCENSEUR", 26, GREEN, IMPACT, "middle", 'letter-spacing="4"')}
{beams}
{mate(420, floor, 330, GOLD, "HÔTE")}
{mate(860, floor + 40, 360, PINK, "INÈS")}
{girl_at(floor + 40, 1050, 400, 3, "long", "front")}
{txt(1050, floor - 390, "♥ TE SUIT", 26, PINK, IMPACT, "middle", 'letter-spacing="3" filter="url(#shadow)"')}
{downed}
{eyes(250, 470, 1.4, .9)}{eyes(1760, 430, 1.2, .8)}
{txt(50, 80, "-3  PIZZERIA CAUCHEMAR", 44, "#fff", IMPACT, extra='letter-spacing="6" filter="url(#shadow)"')}
{txt(50, 122, "Ramenez Bonfie à l'ascenseur", 28, "#ffd1e3", SERIF, extra='font-style="italic" filter="url(#shadow)"')}
{txt(1870, 80, "COOP · 4 JOUEURS", 40, "#fff", IMPACT, "end", 'letter-spacing="3" filter="url(#shadow)"')}
{txt(1870, 120, "JETONS  7 / 10  (×3)", 28, GOLD, IMPACT, "end", 'letter-spacing="2" filter="url(#shadow)"')}"""
    return page(body)


def galerie():
    names = ["Bonfie", "Chiku", "Fexa", "Frenni", "Marie", "Goldie", "Type 0"]
    cols, rows, cw, ch, gap = 8, 4, 196, 150, 18
    x0, y0 = (W - (cols * cw + (cols - 1) * gap)) / 2, 260
    cards = []
    for r in range(rows):
        for c in range(cols):
            n = r * cols + c
            x, y = x0 + c * (cw + gap), y0 + r * (ch + gap)
            who = names[n % 7]
            colour = art.GIRLS[n % 7][2]
            if n % 3 != 2 and n < 21:
                cards.append(f'<rect x="{x}" y="{y}" width="{cw}" height="{ch}" rx="12" fill="{colour}" fill-opacity=".28" stroke="{colour}" stroke-width="2"/>'
                             f'<circle cx="{x + cw / 2}" cy="{y + 58}" r="34" fill="{colour}" opacity=".45" filter="url(#blur12)"/>'
                             + txt(x + cw / 2, y + 70, "♥", 40, "#fff", UI, "middle")
                             + txt(x + cw / 2, y + 128, f"{who} · n°{n // 7 + 1}", 22, "#fff", IMPACT, "middle", 'letter-spacing="1"'))
            else:
                need = 20 + (n * 37) % 81
                cards.append(f'<rect x="{x}" y="{y}" width="{cw}" height="{ch}" rx="12" fill="#0d0a12" stroke="#3a3040" stroke-width="2"/>'
                             f'<rect x="{x + cw / 2 - 16}" y="{y + 44}" width="32" height="26" rx="4" fill="#5a5060"/>'
                             f'<path d="M{x + cw / 2 - 10},{y + 44} v-8 a10,10 0 0 1 20,0 v8" fill="none" stroke="#5a5060" stroke-width="5"/>'
                             + txt(x + cw / 2, y + 108, f"Confiance {need}", 20, "#998", UI, "middle")
                             + txt(x + cw / 2, y + 132, f"avec {who}", 20, "#998", UI, "middle"))
    tabs = "".join(
        f'<rect x="{220 + i * 210}" y="170" width="190" height="46" rx="23" fill="{art.GIRLS[i][2]}" fill-opacity="{.9 if i == 3 else .18}"/>'
        + txt(315 + i * 210, 202, n, 24, "#000" if i == 3 else "#fff", IMPACT, "middle", 'letter-spacing="2"')
        for i, n in enumerate(names))
    rooms = "   ·   ".join(["Chambre", "Vestiaire", "Bureau", "Boutique", "Salle des skins"])
    body = f"""
<radialGradient id="gbg" cx=".5" cy=".3" r=".9"><stop offset="0" stop-color="#2b0a35"/><stop offset="1" stop-color="#050208"/></radialGradient>
<rect width="{W}" height="{H}" fill="url(#gbg)"/>
{txt(W / 2, 120, "GALERIE   21 / 59", 72, "#fff4dc", IMPACT, "middle", f'letter-spacing="8" filter="url(#shadow)"')}
{tabs}
{''.join(cards)}
{txt(W / 2, 985, "Choisis la pièce :   " + rooms, 30, "#ffd1e3", SERIF, "middle", 'font-style="italic"')}
{txt(W / 2, 1035, "Les moments se jouent seulement dans une pièce privée, et seul celui qui le lance le voit.", 22, "#998", UI, "middle")}"""
    return page(body)


def ascenseur():
    floors = [
        ("-1", "PIZZERIA", "2 traqueurs · jetons ×1", "done"),
        ("-2", "BACKROOM", "3 traqueurs · jetons ×2", "done"),
        ("-3", "PIZZERIA CAUCHEMAR", "4 traqueurs · jetons ×3", "pick"),
        ("-4", "BACKROOM CAUCHEMAR", "6 traqueurs · jetons ×4", "locked"),
    ]
    rows = []
    for i, (n, name, info, state) in enumerate(floors):
        y = 330 + i * 150
        stroke = {"done": "#6a6a70", "pick": GOLD, "locked": "#3a3a40"}[state]
        fill_op = {"done": .05, "pick": .18, "locked": .02}[state]
        colour = {"done": "#bbb", "pick": "#fff", "locked": "#666"}[state]
        tag = {"done": "✓ SAUVÉE", "pick": "▶ DESCENDRE", "locked": "VERROUILLÉ"}[state]
        rows.append(f'<rect x="560" y="{y}" width="800" height="120" rx="14" fill="#fff" fill-opacity="{fill_op}" stroke="{stroke}" stroke-width="3"/>'
                    + txt(610, y + 80, n, 64, RED if state != "locked" else "#553", "Consolas, monospace", extra='font-weight="bold"')
                    + txt(740, y + 58, name, 38, colour, IMPACT, extra='letter-spacing="3"')
                    + txt(740, y + 96, info, 24, "#998", UI)
                    + txt(1330, y + 72, tag, 26, stroke if state != "done" else GREEN, IMPACT, "end", 'letter-spacing="2"'))
    body = f"""
<linearGradient id="metal" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#1c1d21"/><stop offset=".5" stop-color="#3b3e44"/><stop offset="1" stop-color="#1c1d21"/></linearGradient>
<rect width="{W}" height="{H}" fill="url(#metal)"/>
<g stroke="#000" stroke-opacity=".35" stroke-width="2">{''.join(f'<line x1="{x}" y1="0" x2="{x}" y2="{H}"/>' for x in range(0, W, 120))}</g>
<rect x="500" y="110" width="920" height="900" rx="24" fill="#06060a" fill-opacity=".9" stroke="#55585f" stroke-width="4"/>
<rect x="830" y="140" width="260" height="110" rx="10" fill="#000" stroke="#333"/>
{txt(960, 225, "▼ -3", 84, RED, "Consolas, monospace", "middle", 'font-weight="bold" filter="url(#glowr)"')}
{''.join(rows)}
{txt(960, 975, "L'hôte choisit l'étage · plus on descend, plus ça paie", 26, "#ccc", UI, "middle")}"""
    return page(body)


if __name__ == "__main__":
    for i, make in enumerate([salon, nuit, coop, galerie, ascenseur], 1):
        (HERE / f"galerie-{i}.svg").write_text(make(), encoding="utf-8")
    print("galerie-1..5.svg written")
