"""Planches animées des combos SUPERNOVA, INFINITE AURA, HIGH VOLTAGE et ASCENDED, dessinées par calcul.

blender -b --factory-startup --python art/combos/paliers.py -- Supernova Infini Foudre Ailes
(Blender seulement pour son numpy.) Chaque planche fait 1024 x 1024 au plus, fond transparent, couleurs comprises.
Lues par src/client/Controllers/ComboFx.luau : garder les mêmes découpages des deux côtés.
"""

import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).parent
TAU = 2 * np.pi


# --- Outils ---------------------------------------------------------------------------------------------------------


def noise(u, v, pu, pv, seed):
    """Bruit lisse 0..1, périodique : pu cases en largeur, pv en hauteur (u et v en cases)."""
    grid = np.random.default_rng(seed).random((pv, pu))
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u - i, v - j
    a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    top = grid[j % pv, i % pu] * (1 - a) + grid[j % pv, (i + 1) % pu] * a
    low = grid[(j + 1) % pv, i % pu] * (1 - a) + grid[(j + 1) % pv, (i + 1) % pu] * a
    return top * (1 - b) + low * b


def fbm(u, v, pu, pv, seed, octaves=4, ridged=False):
    total, weight = 0, 0
    for o in range(octaves):
        n = noise(u * 2**o, v * 2**o, pu * 2**o, pv * 2**o, seed + o)
        total = total + (1 - np.abs(2 * n - 1) if ridged else n) * 0.5**o
        weight += 0.5**o
    return total / weight


def blur(image, sigma):
    n = max(1, int(3 * sigma))
    k = np.exp(-0.5 * (np.arange(-n, n + 1) / sigma) ** 2)
    k /= k.sum()
    image = np.apply_along_axis(lambda m: np.convolve(m, k, "same"), 0, image)
    return np.apply_along_axis(lambda m: np.convolve(m, k, "same"), 1, image)


def ramp(v, stops):
    """Couleur (0..1) selon la luminosité."""
    at = [s[0] for s in stops]
    return np.stack([np.interp(v, at, [s[1][c] / 255 for s in stops]) for c in range(3)], -1)


def half(image):
    """Réduit de moitié, en tenant compte de la transparence : pas de liseré sombre."""
    a = image[..., 3:]
    p = np.concatenate([image[..., :3] * a, a], -1)
    h, w = p.shape[:2]
    p = p.reshape(h // 2, 2, w // 2, 2, 4).mean((1, 3))
    return np.concatenate([p[..., :3] / np.maximum(p[..., 3:], 1e-4), p[..., 3:]], -1)


def border(h, w, soft):
    x, y = np.arange(w), np.arange(h)[:, None]
    return np.clip(np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)) / soft, 0, 1)


def save(name, cells, columns):
    rows = -(-len(cells) // columns)
    h, w = cells[0].shape[:2]
    sheet = np.zeros((rows * h, columns * w, 4), np.float32)
    for n, cell in enumerate(cells):
        cell = cell * np.concatenate([np.ones((h, w, 3)), border(h, w, 3)[..., None]], -1)  # rien ne touche la voisine
        r, c = divmod(n, columns)
        sheet[r * h : r * h + h, c * w : c * w + w] = cell
    H, W = sheet.shape[:2]
    out = bpy.data.images.new(name, W, H, alpha=True)
    out.alpha_mode = "STRAIGHT"
    out.pixels.foreach_set(np.clip(sheet[::-1], 0, 1).astype(np.float32).ravel())
    out.filepath_raw = str(HERE / f"{name}.png")
    out.file_format = "PNG"
    out.save()
    print("PLANCHE", name, W, H, len(cells), "images")


# --- SUPERNOVA : 2 x 7 images de 512 x 146, en boucle. L'étoile explose, à plat ; la matière file vers l'extérieur ---

FIRE = [(0, (45, 0, 95)), (0.22, (150, 0, 110)), (0.45, (255, 40, 60)), (0.68, (255, 125, 25)), (0.86, (255, 215, 80)), (1, (255, 252, 225))]


def supernova():
    W, H, N = 512, 146, 14
    y, x = np.mgrid[0:H, 0:W].astype(float)
    dx, dy = x - (W - 1) / 2, y - (H - 1) / 2
    r = np.hypot(dx, dy / 0.31) / 256
    turn = (np.arctan2(dy / 0.31, dx) / TAU) % 1
    depth = np.log(r + 0.12)
    cells = []
    for n in range(N):
        t = n / N
        # La matière coule vers le bord : tout le dessin glisse d'une période par boucle.
        wobble = 0.35 * fbm(turn * 6, depth * 1.5 - 2 * t, 6, 2, 40, 2)
        rays = fbm(turn * 22 + wobble * 5, depth * 1.1 - 2 * t, 22, 2, 3, 3, ridged=True) ** 2.6
        clouds = fbm(turn * 7 + wobble * 3, depth * 2.6 - 3 * t, 7, 3, 11, 4, ridged=True) ** 2
        ragged = 0.80 + 0.32 * fbm(turn * 9, 0 * r + 0.5, 9, 1, 21, 3)  # bord irrégulier, pas une ellipse
        body = np.clip((ragged - r) / 0.45, 0, 1) ** 1.3
        light = (0.95 * rays + 0.75 * clouds) * body
        # Onde de choc : naît au cœur, ralentit, se déchire et s'éteint.
        far = 0.1 + 0.86 * (1 - (1 - t) ** 2.2)
        torn = 0.35 + 1.1 * fbm(turn * 12, 0 * r + t * 2, 12, 2, 31, 3)
        ring = np.exp(-(((r - far * (0.93 + 0.12 * wobble / 0.35)) / (0.018 + 0.05 * t)) ** 2)) * torn
        light += 1.5 * ring * (1 - t) ** 0.8 * np.clip((1 - r) / 0.12, 0, 1)
        inside = np.exp(-(((r - far * 0.8) / 0.16) ** 2)) * (1 - t) ** 1.2  # la matière éclairée derrière l'onde
        light *= 0.62 + 0.9 * inside
        # Cœur et trait de lumière horizontal : forts au départ.
        flash = np.exp(-4.5 * t) + np.exp(-9 * (1 - t)) * 0.5
        light += (0.3 + 0.75 * flash) * np.exp(-((np.hypot(dx, dy / 0.62) / (26 + 26 * flash)) ** 1.5))
        light += 0.95 * flash * np.exp(-np.abs(dy) / 2.2) * np.exp(-((dx / 170) ** 2))
        v = np.clip(light, 0, 1) * (1 - 0.22 * np.exp(-((r / 0.34) ** 4)))  # moins blanc sous le chiffre
        alpha = np.clip(1.35 * np.clip(v - 0.05, 0, 1) ** 0.8, 0, 1)
        color = ramp(v, FIRE)
        # Au loin, la matière refroidit : prune puis bleu.
        cold = np.clip((r - 0.45) / 0.5, 0, 1)[..., None] * (1 - np.clip(ring * (1 - t), 0, 1))[..., None]
        color = color * (1 - 0.55 * cold) + np.array([0.42, 0.12, 0.95]) * 0.55 * cold
        cells.append(np.concatenate([color, (alpha * border(H, W, 8))[..., None]], -1))
    save("Supernova", cells, 2)


# --- INFINITE AURA : 2 x 7 images de 512 x 146, en boucle. Un ruban d'énergie torsadé en « ∞ », deux comètes dedans ----

PINK = [(0, (110, 0, 90)), (0.35, (255, 30, 140)), (0.7, (255, 130, 200)), (1, (255, 245, 255))]
AMBER = [(0, (130, 40, 0)), (0.35, (255, 140, 20)), (0.7, (255, 215, 90)), (1, (255, 252, 230))]


def infini():
    S = 2  # dessiné en double, puis réduit
    W, H, N = 512 * S, 146 * S, 14
    A, B = 208 * S, 47 * S  # demi-largeur et demi-hauteur des boucles (mêmes nombres dans ComboFx, taille du ruban)
    a = np.arange(9000) / 9000 * TAU
    cx, cy = A * np.cos(a), B * np.sin(2 * a)
    tx, ty = -A * np.sin(a), 2 * B * np.cos(2 * a)
    size = np.hypot(tx, ty)
    nx, ny = -ty / size, tx / size

    def splat(layer, px, py, light):
        px, py = px + W / 2, py + H / 2
        i, j = np.floor(px).astype(int), np.floor(py).astype(int)
        fx, fy = px - i, py - j
        for ox, oy, w in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
            ok = (i + ox >= 0) & (i + ox < W) & (j + oy >= 0) & (j + oy < H)
            np.add.at(layer, ((j + oy)[ok], (i + ox)[ok]), (w * light)[ok])

    cells = []
    for n in range(N):
        t = n / N
        # Une comète fait la moitié du tour par boucle ; elles sont deux, à l'opposé : la boucle se referme.
        behind = (t / 2 - a / TAU) % 0.5 * 2  # 0 : juste à la tête, vers 1 : loin derrière
        comet = np.exp(-4.2 * behind) + np.exp(-22 * (1 - behind))
        layers = []
        for face in (0, 1):  # rose, or : les deux bords du ruban
            layer = np.zeros((H, W))
            for q in np.linspace(0.12, 1, 8) * (1 if face else -1):
                off = q * 13 * S * np.cos(2 * a - TAU * t) + 1.5 * S * np.sin(5 * a + TAU * t)
                shade = 0.45 + 0.55 * np.abs(np.sin(2 * a - TAU * t + 0.5 * q))
                bright = (0.16 + 1.25 * comet) * shade * (1.25 if abs(q) > 0.9 else 0.4)
                splat(layer, cx + nx * off, cy + ny * off, bright)
            for k in range(3):  # brins qui s'échappent du ruban
                loose = (9 + 3 * k) * S * np.sin((3 + k) * a + TAU * t * (1 if k % 2 else -1) + 2.1 * k + 3 * face)
                splat(layer, cx + nx * loose, cy + ny * loose, (0.02 + 0.5 * comet**1.5) * 0.5)
            layers.append(0.95 * blur(layer, 0.8 * S) * 2.1 + blur(layer, 3 * S) * 2.6 + blur(layer, 9 * S) * 2.6)
        rose, gold = layers
        v = np.clip(1 - np.exp(-0.62 * (rose + gold)), 0, 1)
        mix = (gold / np.maximum(rose + gold, 1e-4))[..., None]
        mix = mix * mix * (3 - 2 * mix)
        color = ramp(v, PINK) * (1 - mix) + ramp(v, AMBER) * mix
        alpha = np.clip(1.25 * np.clip(v - 0.03, 0, 1) ** 0.75, 0, 1) * border(H, W, 12)
        cells.append(half(np.concatenate([color, alpha[..., None]], -1)))
    save("Infini", cells, 2)


# --- HIGH VOLTAGE : 2 x 8 images de 512 x 128. Une ligne = un éclair : la frappe, puis ce qu'il en reste ---------------


def foudre():
    S = 2
    W, H = 512 * S, 128 * S
    y, x = np.mgrid[0:H, 0:W].astype(float)
    rng = np.random.default_rng(77)

    def zigzag(start, stop, rough, levels):
        """Ligne brisée, de plus en plus cassée : grands coudes francs, petits accrocs."""
        points = [np.array(start, float), np.array(stop, float)]
        for level in range(levels):
            finer = [points[0]]
            for p, q in zip(points, points[1:]):
                d = q - p
                k = rng.uniform(0.32, 0.68)
                side = rng.choice([-1, 1]) * rng.uniform(0.45, 1)
                finer += [p + d * k + np.array([-d[1], d[0]]) * rough * side, q]
            points = finer
            rough *= 1.08
        points = np.array(points)
        room = np.abs(points[:, 1] - H / 2).max() / (H * 0.37)  # resserré s'il sortait du cadre
        points[:, 1] = H / 2 + (points[:, 1] - H / 2) / max(1, room)
        return points

    def draw(points, width, tail):
        """Champ : distance à la ligne / épaisseur locale, et distance nue."""
        solid, near = np.full((H, W), 1e9), np.full((H, W), 1e9)
        total = len(points) - 1
        for i, (p, q) in enumerate(zip(points, points[1:])):
            d = q - p
            k = np.clip(((x - p[0]) * d[0] + (y - p[1]) * d[1]) / max(d @ d, 1e-6), 0, 1)
            gap = np.hypot(x - p[0] - k * d[0], y - p[1] - k * d[1])
            thick = width * (1 - (1 - tail) * (i + k) / total)
            solid, near = np.minimum(solid, gap - thick), np.minimum(near, gap + 2.5 * (width - thick))
        return solid, near

    cells = []
    for row in range(8):
        yellow = row % 2 == 0
        rim, glow = ((255, 214, 20), (255, 150, 0)) if yellow else ((50, 150, 255), (20, 60, 255))
        reach = rng.uniform(0.86, 0.95)
        main = zigzag((14 * S, H / 2 + rng.uniform(-6, 6) * S), (reach * W, H / 2 + rng.uniform(-26, 26) * S), 0.17, 5)
        parts = [(main, 3.7 * S, 0.12)]
        for at in sorted(rng.choice(np.arange(5, 26), rng.integers(3, 6), replace=False)):
            p, way = main[at], main[min(at + 3, 32)] - main[at - 2]
            angle = np.arctan2(way[1], way[0]) * 0.4 + rng.choice([-1, 1]) * rng.uniform(0.45, 0.95)
            long = rng.uniform(55, 125) * S * (1 - at / 45)
            q = p + long * np.array([np.cos(angle), np.sin(angle)])
            q[1] = np.clip(q[1], 8 * S, H - 8 * S)
            branch = zigzag(p, q, 0.2, 3)
            parts.append((branch, 2.1 * S * (1 - at / 60), 0.1))
        solid, near = np.full((H, W), 1e9), np.full((H, W), 1e9)
        for points, width, tail in parts:
            s, d = draw(points, width, tail)
            solid, near = np.minimum(solid, s), np.minimum(near, d)
        torn = fbm(x / (26 * S), y / (26 * S), 64, 64, 90 + row, 3)
        for after in (False, True):
            thin = (1.9 * S + 5 * S * np.clip(torn - 0.4, 0, 1)) if after else 0  # la suite : aminci, coupé par endroits
            core = np.clip(0.5 - (solid + thin) / S, 0, 1)
            edge = np.clip(0.5 - (solid + thin - 2.9 * S) / S, 0, 1) * (0.75 if after else 1)
            halo = 0.62 * np.exp(-near / (8.5 * S)) * (0.55 if after else 1)
            alpha = np.maximum(np.maximum(core, edge), halo)
            color = np.zeros((H, W, 3)) + np.array(glow) / 255
            color += (np.array(rim) / 255 - color) * np.clip(edge * 1.2, 0, 1)[..., None]
            color += (1 - color) * core[..., None] * (0.7 if after else 1)
            cells.append(half(np.concatenate([color, (alpha * border(H, W, 14))[..., None]], -1)))
    save("Foudre", cells, 2)


# --- ASCENDED : 4 x 4 images de 256 x 256. 13 poses de l'aile droite (basse -> haute), l'auréole, deux plumes ----------


def feather(canvas, base, angle, long, wide, bend, tint, dark):
    """Pose une plume sur le dessin (par-dessus). Angle en radians, y vers le haut ; `tint` : 0 blanche, 1 bleu glacé."""
    H, W = canvas.shape[:2]
    y, x = np.mgrid[0:H, 0:W].astype(float)
    dx, dy = x - base[0], H - 1 - y - base[1]
    s = (dx * np.cos(angle) + dy * np.sin(angle)) / long
    n = (-dx * np.sin(angle) + dy * np.cos(angle)) + bend * long * np.clip(s, 0, 1) ** 2
    u = np.clip(s, 0, 1)
    shape = wide * np.sin(np.pi * u**0.8) ** 0.62  # étroite au départ, bout rond
    inside = np.where((s > 0) & (s < 1), shape - np.abs(n), -9)
    alpha = np.clip(inside / 1.6 + 0.5, 0, 1)
    if alpha.max() <= 0:
        return
    side = n / np.maximum(shape, 1e-3)
    barbs = 0.5 + 0.5 * np.sin(u * long / 2.6 + np.abs(n) * 0.9)
    shade = 0.10 * barbs + 0.30 * np.clip(-side, 0, 1) ** 1.5 + 0.38 * np.clip(1 - inside / 3.2, 0, 1) + dark
    white, ice, deep = np.array([1, 1, 1.0]), np.array([0.62, 0.87, 1]), np.array([0.13, 0.38, 0.86])
    color = white + (ice - white) * np.clip(tint * (0.25 + 1.1 * u), 0, 1)[..., None]
    color = color + (deep - color) * np.clip(shade, 0, 0.85)[..., None]
    quill = np.clip(1.3 - np.abs(n) / 1.5, 0, 1) * (s < 0.93)
    color = color + (1 - color) * (0.8 * quill)[..., None]
    a = alpha[..., None]
    over = canvas[..., 3:] * (1 - a)
    total = a + over
    canvas[..., :3] = (color * a + canvas[..., :3] * over) / np.maximum(total, 1e-4)
    canvas[..., 3:] = total


def lit(canvas, sigma, power, color):
    """Halo de lumière derrière le dessin."""
    glow = np.clip(blur(canvas[..., 3], sigma) * power, 0, 1)[..., None] * 0.75
    a = canvas[..., 3:]
    total = a + glow * (1 - a)
    rgb = (canvas[..., :3] * a + np.array(color) * glow * (1 - a)) / np.maximum(total, 1e-4)
    return np.concatenate([rgb, total], -1)


def ailes():
    S = 2
    D = 256 * S
    deg = np.radians
    cells = []
    for n in range(13):
        up = n / 12  # 0 : aile basse, 1 : aile haute
        canvas = np.zeros((D, D, 4))
        shoulder = np.array([16, 88]) * S
        arm = deg(14 + 30 * up)
        wrist = shoulder + 78 * S * np.array([np.cos(arm), np.sin(arm)])
        hand = deg(-20 + 56 * up)
        tip = wrist + 34 * S * np.array([np.cos(hand), np.sin(hand)])
        rng = np.random.default_rng(5)
        jitter = rng.uniform(-1, 1, 64)
        # Grandes plumes, de la plus basse à la plus haute, puis rangées de plus en plus courtes par-dessus.
        for row, (count, long, wide, dark) in enumerate(((9, 124, 11, 0.10), (8, 76, 10.5, 0.03), (7, 46, 9.5, 0))):
            for i in range(count):  # avant-bras : de l'épaule au poignet
                k = i / count
                angle = deg(-84 + 26 * up) + deg(30 + 14 * up) * k + deg(2.5) * jitter[i + 9 * row]
                size = long * (0.40 + 0.38 * k) * S
                feather(canvas, shoulder + (wrist - shoulder) * (k + 0.03), angle, size, wide * S * 0.95, -0.06, 0.45 - 0.2 * row, dark)
            for i in range(count):  # main : l'éventail des grandes plumes
                k = i / (count - 1)
                angle = deg(-54 + 40 * up) + (hand + deg(8) - deg(-54 + 40 * up)) * k**0.9 + deg(1.5) * jitter[30 + i + 9 * row]
                size = long * (0.72 + 0.30 * np.sin(np.pi * (0.25 + 0.5 * k))) * S
                feather(canvas, wrist + (tip - wrist) * k, angle, size, wide * S, -0.07, 0.9 - 0.4 * row, dark)
        cells.append(half(lit(canvas, 7 * S, 0.9, (0.45, 0.8, 1))))
    # Auréole dorée, vue presque de côté : épaisse devant, fine derrière.
    y, x = np.mgrid[0:D, 0:D].astype(float)
    dx, dy = (x - D / 2) / S, (y - D / 2) / S
    r = np.hypot(dx / 102, dy / 26)
    away = np.abs(r - 1) / np.maximum(np.hypot(dx / 102**2, dy / 26**2) / np.maximum(r, 1e-3), 1e-4)
    thick = 3.6 + 2.4 * np.clip(dy / 26, -1, 1)
    core, edge = np.clip(0.5 + thick * 0.45 - away, 0, 1), np.clip(0.5 + thick - away, 0, 1)
    glow = 0.6 * np.exp(-away / 5.5)
    color = np.zeros((D, D, 3)) + np.array([1, 0.72, 0.15])
    color += (np.array([1, 0.88, 0.42]) - color) * edge[..., None]
    color += (1 - color) * core[..., None]
    cells.append(half(np.concatenate([color, (np.maximum(edge, glow) * border(D, D, 12))[..., None]], -1)))
    for bend, wide in ((0.10, 27), (-0.24, 17)):  # deux plumes qui tombent, couchées
        canvas = np.zeros((D, D, 4))
        feather(canvas, np.array([20, 128 + 40 * bend]) * S, 0, 216 * S, wide * S, bend, 0.9, 0)
        cells.append(half(lit(canvas, 6 * S, 0.8, (0.45, 0.8, 1))))
    save("Ailes", cells, 4)


DRAW = {"Supernova": supernova, "Infini": infini, "Foudre": foudre, "Ailes": ailes}
for wanted in sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else DRAW:
    DRAW[wanted]()
