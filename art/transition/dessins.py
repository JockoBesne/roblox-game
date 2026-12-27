"""Dessins du trou noir entre deux arènes (Controllers/Transition), blancs à teinter en jeu, 1024 x 1024.

"C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" art/transition/dessins.py
- TrouNoirDisque1.png : le disque de lumière vu de dessus (filaments en spirale). Trois copies tournent à des vitesses
  différentes. Bord intérieur à INNER du rayon de l'image.
- TrouNoirHalo1.png : ce que la gravité courbe autour de la boule, calculé comme pour un vrai trou noir (rayons de
  lumière déviés, métrique de Schwarzschild) : anneau de photons, arc du dessus, arc du dessous. La boule fait
  1 / HALO du demi-côté de l'image.
"""

import struct
import sys
import zlib
from pathlib import Path

import numpy as np

HERE = Path(__file__).parent
N = 1024
INNER = 0.36  # à garder identique à DISK_INNER dans Transition.luau
HALO = 2.7  # à garder identique à HALO dans Transition.luau
SHADOW = 27**0.5  # rayon apparent de la boule, en masses
TILT = np.radians(9)  # hauteur de l'oeil au-dessus du disque, pour la lumière courbée


def save(name, value, alpha):
    """Blanc plus ou moins gris (value) + transparence, sans PIL."""
    grey = (np.clip(value, 0, 1) * 255 + 0.5).astype(np.uint8)
    a = (np.clip(alpha, 0, 1) * 255 + 0.5).astype(np.uint8)
    rows = np.stack([grey, grey, grey, a], axis=2).reshape(N, -1)
    raw = np.hstack([np.zeros((N, 1), np.uint8), rows]).tobytes()

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    head = struct.pack(">IIBBBBB", N, N, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    (HERE / name).write_bytes(png)
    print(name, len(png) // 1024, "Ko")


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(u, v, nu, nv, seed):
    """Bruit lisse, qui boucle en u (0 à 1) sur nu cases ; v en cases."""
    rng = np.random.default_rng(seed)
    grid = rng.random((nu, nv + 2))
    x = (u % 1) * nu
    y = np.clip(v, 0, 1) * nv
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = grid[i % nu, j] * (1 - fx) + grid[(i + 1) % nu, j] * fx
    b = grid[i % nu, j + 1] * (1 - fx) + grid[(i + 1) % nu, j + 1] * fx
    return a * (1 - fy) + b * fy


def filaments(turn, r, twist, seed):
    """Fils de lumière très allongés dans le sens de la rotation. turn : angle en tours ; r : 0 (dedans) à 1 (dehors)."""
    u = turn + twist * r
    fine = noise(u, r, 5, 110, seed) * 0.55 + noise(u * 1.0, r, 11, 210, seed + 1) * 0.45
    large = noise(u, r, 4, 14, seed + 2)
    return np.clip((fine - 0.36) / 0.42, 0, 1) ** 1.7 * (0.35 + 0.95 * large)


def disk():
    y, x = (np.mgrid[0:N, 0:N] + 0.5) / N * 2 - 1
    rho = np.hypot(x, y)
    turn = np.arctan2(y, x) / (2 * np.pi)
    r = (rho - INNER) / (1 - INNER)
    lines = filaments(turn, np.clip(r, 0, 1), 1.1, 3)
    # Paquets de lumière en spirale : sans eux, on ne verrait pas le disque tourner.
    lines *= 0.25 + 1.5 * step(0.3, 0.75, noise(turn + 0.75 * r, r, 5, 3, 21))
    ragged = 0.13 * noise(turn, r * 0, 9, 1, 8)  # bord extérieur irrégulier
    body = step(0, 0.035, r) * step(1 - ragged, 0.3, r)
    hot = np.exp(-np.clip(r, 0, 1) * 5)  # plein et brûlant au bord intérieur, en fils ensuite
    light = body * np.clip(0.85 * hot + lines * (0.35 + 0.9 * np.exp(-np.clip(r, 0, 1) * 1.6)), 0, 1)
    save("TrouNoirDisque1.png", 0.5 + 0.5 * light, light**0.85)


def halo():
    # Distance r atteinte par un rayon de lumière selon l'angle parcouru, pour chaque écart b au centre (masse = 1).
    bs = np.concatenate([np.linspace(0.5, SHADOW - 1e-3, 500), SHADOW + np.geomspace(1e-3, 24, 1500)])
    np.seterr(all="ignore")  # rayons avalés : ils partent à l'infini, on ne s'en sert plus
    count, dphi = 1500, 3 * np.pi / 1500
    u, du = np.full_like(bs, 1e-3), np.sqrt(np.maximum(1 / bs**2 - 1e-6, 0))
    table = np.zeros((count, bs.size))
    alive = np.ones_like(bs, bool)
    for k in range(count):
        table[k] = np.where(alive, 1 / np.maximum(u, 1e-6), 0)
        half = du + 0.5 * dphi * (3 * u * u - u)
        u = u + dphi * half
        du = half + 0.5 * dphi * (3 * u * u - u)
        alive &= (u > 0) & (u < 0.5)
    S = 2  # suréchantillonnage
    y, x = (np.mgrid[0 : N * S, 0 : N * S] + 0.5) / (N * S) * 2 - 1
    x, y = x * HALO * SHADOW, -y * HALO * SHADOW
    b, a = np.hypot(x, y), np.arctan2(y, x)
    total = np.zeros_like(b)
    rin, rout = 6.0, 15.0
    column = np.interp(b, bs, np.arange(bs.size))
    for order in range(3):
        # Angle parcouru jusqu'au plan du disque : oeil à TILT au-dessus, direction a sur l'écran.
        psi = np.arctan2(-np.sin(TILT), np.sin(a) * np.cos(TILT)) % np.pi + order * np.pi
        row = psi / dphi
        i, j = np.clip(row.astype(int), 0, count - 2), np.clip(column.astype(int), 0, bs.size - 2)
        fi, fj = np.clip(row - i, 0, 1), column - j
        near = np.minimum.reduce([table[i, j], table[i + 1, j], table[i, j + 1], table[i + 1, j + 1]])
        r = (table[i, j] * (1 - fi) + table[i + 1, j] * fi) * (1 - fj) + (table[i, j + 1] * (1 - fi) + table[i + 1, j + 1] * fi) * fj
        r = np.where(near > 0, r, 0)
        t = np.clip((r - rin) / (rout - rin), 0, 1)
        # Point du disque touché, pour y accrocher les filaments.
        px = np.sin(psi) * np.cos(a)
        py = np.cos(psi) * np.cos(TILT) - np.sin(psi) * np.sin(a) * np.sin(TILT)
        lines = filaments(np.arctan2(py, px) / (2 * np.pi), t, 0.55, 3)
        glow = step(rin - 0.4, rin + 0.5, r) * step(rout, rin + 1.5, r) * (0.5 * np.exp(-3 * t) + 0.95 * lines + 0.12)
        # Le devant du disque : c'est le vrai disque 3D qui le montre, l'arc s'efface en le rejoignant.
        back = step(-1.2, 1.6, y) if order == 0 else 1
        side = 1 - 0.35 * np.clip(px, -1, 1)  # le côté qui vient vers nous est plus clair
        total += back * glow * side * (1.0, 0.8, 0.7)[order]
    ring = np.exp(-(((b - SHADOW * 1.035) / 0.17) ** 2)) + 0.4 * np.exp(-np.clip(b - SHADOW, 0, None) / 1.1) * (b > SHADOW)
    haze = 0.16 * np.exp(-np.clip(b - SHADOW, 0, None) / 4.5) * (b > SHADOW)
    edge = step(HALO * SHADOW, HALO * SHADOW * 0.72, b)
    light = np.clip(total + ring + haze, 0, 1.6) * edge
    light = light.reshape(N, S, N, S).mean(axis=(1, 3))
    light = np.clip(light, 0, 1)
    save("TrouNoirHalo1.png", 0.45 + 0.55 * light, light**0.85)


if __name__ == "__main__":
    which = sys.argv[1:] or ["disk", "halo"]
    for name in which:
        globals()[name]()
