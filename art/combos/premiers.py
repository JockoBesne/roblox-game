"""Images des combos avant SUPERNOVA (issue #362) : flammes (x5), givre (x20), cristaux (x50), soleil (x100), et la jauge.

blender -b --factory-startup --python art/combos/premiers.py -- Flammes Givre Cristal Soleil Jauge
Mêmes outils que paliers.py. Lues par src/client/Controllers/ComboFx.luau : garder les mêmes découpages des deux côtés.
Le milieu reste calme partout : c'est la place du chiffre.
"""

import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).parent
code = (HERE / "paliers.py").read_text(encoding="utf-8")
exec(code[: code.index("# --- SUPERNOVA")])  # seulement ses outils

W, H, N = 512, 146, 14
S = 2  # dessiné en double, puis réduit


def grid():
    y, x = np.mgrid[0 : H * S, 0 : W * S].astype(float)
    return (x - W * S / 2 + 0.5) / S, (y - H * S / 2 + 0.5) / S


def cell(color, alpha):
    return half(np.concatenate([color, np.clip(alpha, 0, 1)[..., None]], -1))


def flammes():
    """Langues de feu pointues qui ondulent : hautes sur les côtés, basses sous le chiffre ; des flammèches s'en détachent."""
    x, y = grid()
    rng = np.random.default_rng(3)
    stops = [(0, (120, 8, 0)), (0.12, (225, 38, 0)), (0.38, (255, 115, 0)), (0.62, (255, 200, 40)), (1, (255, 250, 200))]
    tongues = []
    for k in range(26):
        side = -1 + 2 * (k + 0.5) / 26
        tall = 30 + 78 * np.exp(-(((abs(side) - 0.66) / 0.2) ** 2))
        tongues.append((side * 200 + rng.uniform(-5, 5), 60 - 14 * side * side, tall * rng.uniform(0.7, 1.12), rng.uniform(13, 19), rng.uniform(0, TAU), int(rng.integers(1, 3))))
    cells = []
    for n in range(N):
        t = n / N
        inner = np.full_like(x, -1.0)
        for px, py, tall, wide, phase, turns in tongues:
            high = tall * (0.8 + 0.22 * np.sin(TAU * t * turns + phase))
            k = (py - y) / high  # 0 au pied, 1 à la pointe
            c = np.clip(k, 0, 1)
            lean = (3 + 15 * c) * c * np.sin(3.4 * c - TAU * t * turns + phase)  # l'onde monte dans la langue
            limit = wide * np.where(k < 0.2, np.sqrt(np.clip(1 - ((0.2 - k) / 0.32) ** 2, 0, 1)), np.clip((1 - c) / 0.8, 0, 1) ** 0.85)
            inner = np.maximum(inner, np.where((k > -0.12) & (k < 1), (limit - np.abs(x - px - lean)) / wide, -1))
        for px, py, tall, wide, phase, turns in tongues[2::3]:  # flammèches
            p = (t + phase / TAU) % 1
            size = 0.3 * wide * np.sin(np.pi * p) ** 0.7 + 0.01
            cx, cy = px + 12 * np.sin(phase + 5 * p), py - tall * (0.85 + 0.35 * p)
            inner = np.maximum(inner, (size - np.hypot(x - cx, (y - cy) / 1.7)) / wide)
        body = np.clip(inner * 14 + 0.5, 0, 1)
        heat = np.clip(inner * 1.15, 0, 1)
        flat = 0.4 * heat + 0.6 * np.round(heat * 4) / 4  # aplats, façon dessin animé
        glow = blur(body, 7) * 0.3
        color = np.where((body > 0.3)[..., None], ramp(flat, stops), np.array([255, 90, 10]) / 255)
        cells.append(cell(color, np.maximum(body * 0.96, glow)))
    save("Flammes", cells, 2)


def shard(x, y, px, py, angle, long, wide):
    """Un éclat pointu à facettes ; renvoie (dedans 0..1, clair 0..1)."""
    c, s = np.cos(angle), np.sin(angle)
    a, b = (x - px) * c + (y - py) * s, -(x - px) * s + (y - py) * c
    k = a / long
    limit = wide * np.where(k < 0.22, 0.55 + 0.45 * k / 0.22, np.clip((1 - k) / 0.78, 0, 1))
    inside = np.clip((limit - np.abs(b)) * 1.4 + 0.5, 0, 1) * (k > 0) * (k < 1)
    light = np.where(b < -0.12 * limit, 0.95, np.where(b < 0.45 * limit, 0.62, 0.3)) + 0.2 * (np.abs(np.abs(b) - limit) < 1.6)
    return inside, light


def givre():
    """Deux gerbes de glace qui sortent de derrière le chiffre ; un reflet les parcourt."""
    x, y = grid()
    rng = np.random.default_rng(4)
    pieces = []
    for sign in (-1, 1):
        for i, a in enumerate(np.linspace(-0.62, 0.62, 7)):
            long = (112 - 58 * abs(a) / 0.62) * rng.uniform(0.85, 1.12)
            pieces.append((sign * (112 - 34 * abs(a)), 48 * a / 0.62 * 0.8, (0 if sign > 0 else np.pi) + sign * a, long, rng.uniform(9, 14)))
    pieces.sort(key=lambda p: p[3])
    stops = [(0, (15, 60, 190)), (0.35, (50, 150, 255)), (0.65, (140, 225, 255)), (1, (250, 255, 255))]
    alpha, light = np.zeros_like(x), np.zeros_like(x)
    for p in pieces:
        inside, lit = shard(x, y, *p)
        edge, _ = shard(x, y, p[0] - 3 * np.cos(p[2]), p[1] - 3 * np.sin(p[2]), p[2], p[3] + 8, p[4] + 3)
        light = light * (1 - edge) + 0.02 * edge  # contour foncé
        light = light * (1 - inside) + lit * inside
        alpha = np.maximum(alpha, edge)
    glow = blur(alpha, 9) * 0.45
    cells = []
    for n in range(N):
        sweep = np.exp(-(((np.abs(x) - 0.5 * y - (90 + 260 * n / N)) / 13) ** 2)) * np.sin(np.pi * n / N)
        v = np.clip(light + 0.75 * sweep, 0, 1)
        a = np.maximum(alpha, glow)
        color = np.where((alpha > 0.4)[..., None], ramp(v, stops), np.array([90, 190, 255]) / 255)
        cells.append(cell(color, a))
    save("Givre", cells, 2)


def cristal():
    """Une gemme taillée qui tourne sur elle-même, 8 images de 128 x 128. En gris : le jeu lui donne sa couleur."""
    size = 128 * S
    y, x = np.mgrid[0:size, 0:size].astype(float)
    x, y = (x - size / 2 + 0.5) / S, (y - size / 2 + 0.5) / S
    cells = []
    for n in range(8):
        turn = n / 8 * TAU / 6  # six faces : un sixième de tour boucle
        light, alpha = np.zeros_like(x), np.zeros_like(x)
        along = np.where(y < -18, (y + 56) / 38, np.where(y > 14, (56 - y) / 42, 1))
        for f in range(6):
            a0, a1 = turn + f * TAU / 6, turn + (f + 1) * TAU / 6
            x0, x1 = 26 * np.cos(a0) * np.clip(along, 0, 1), 26 * np.cos(a1) * np.clip(along, 0, 1)
            if np.sin((a0 + a1) / 2) < 0:
                continue  # face de derrière
            lo, hi = np.minimum(x0, x1), np.maximum(x0, x1)
            face = (x >= lo) & (x <= hi) & (np.abs(y) < 56)
            shade = 0.38 + 0.6 * max(np.cos((a0 + a1) / 2 - 2.2), 0)
            shade = shade + np.where(y < -18, 0.22, np.where(y > 14, -0.16, 0))
            edge = np.minimum(np.abs(x - lo), np.abs(x - hi)) < 1.1
            light = np.where(face, np.where(edge, 1, shade), light)
            alpha = np.maximum(alpha, face)
        rim = np.clip(blur(alpha, 3) * 2.2, 0, 1)
        shine = np.exp(-np.abs(x + 8) / 2.2 - np.abs(y + 22) / 9) + np.exp(-np.abs(x + 8) / 9 - np.abs(y + 22) / 2.2)
        v = np.clip(light + 0.8 * shine * (0.5 - 0.5 * np.cos(TAU * n / 8)), 0, 1) * alpha + 0.1 * (1 - alpha)
        cells.append(cell(np.repeat(v[..., None], 3, -1), rim))
    save("Cristal", cells, 4)


def soleil():
    """Couronne de rayons d'or autour du chiffre, à plat ; un grand, un petit, et la lumière qui en fait le tour."""
    x, y = grid()
    r = np.hypot(x, y / 0.285) / 256
    a = np.arctan2(y / 0.285, x) / TAU
    k = 24
    place = (a * k) % 1 - 0.5
    great = np.floor(a * k) % 2 == 0
    stops = [(0, (165, 62, 0)), (0.3, (255, 150, 10)), (0.65, (255, 220, 90)), (1, (255, 254, 235))]
    cells = []
    for n in range(N):
        t = n / N
        beat = 0.04 * np.sin(TAU * t)
        start, end = 0.45, np.where(great, 0.95 + beat, 0.72 - beat)
        along = np.clip((r - start) / (end - start), 0, 1)
        wide = np.where(great, 0.4, 0.27) * np.where(along < 0.18, 0.5 + along / 0.36, (1 - along) / 0.82)
        gap = (wide - np.abs(place)) * r * TAU / k * 256 * 0.6  # en pixels, à peu près
        inside = (r > start) & (r < end)
        edge = np.clip(gap + 2.2, 0, 1) * inside
        ray = np.clip(gap, 0, 1) * inside
        lit = np.where(place < 0, 0.88, 0.5) * (1 - 0.35 * along)  # deux facettes
        lap = np.exp(-(((((a - t * 0.5) * 2) % 1 - 0.5) / 0.09) ** 2))  # deux éclats opposés, un demi-tour par boucle
        v = np.clip(lit + 0.6 * lap, 0, 1) * ray
        glow = np.exp(-(((r - 0.55) / 0.2) ** 2)) * (0.22 + 0.2 * lap)
        color = np.where((edge > 0.4)[..., None], ramp(v, stops), np.array([255, 185, 60]) / 255)
        cells.append(cell(color, np.maximum(edge * 0.95, glow)))
    save("Soleil", cells, 2)


def jauge():
    """Une grande parenthèse blanche, à gauche ; le jeu la retourne pour l'autre côté."""
    h, w = 256 * S, 64 * S
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x, y = (x + 0.5) / S, (y - h / 2 + 0.5) / S
    curve = 17 + 32 * (y / 118) ** 2
    thick = 14 * np.clip(1 - (np.abs(y) / 121) ** 6, 0, 1) * (1 - 0.35 * (np.abs(y) / 121))
    save("Jauge", [cell(np.ones((h, w, 3)), (thick - np.abs(x - curve)) * 1.2)], 1)


if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1 :]:
        {"Flammes": flammes, "Givre": givre, "Cristal": cristal, "Soleil": soleil, "Jauge": jauge}[name]()
