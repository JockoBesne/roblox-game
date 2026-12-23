"""Trou noir du combo x500 : anime et colore TrouNoirSource.png (dessin de ChatGPT pour BBCypher).

python art/combos/trou_noir.py  ->  art/combos/TrouNoir.png, planche de 2 x 7 images de 512 x 146, en boucle.
La luminosité devient la transparence. La lumière coule le long des filaments, les côtés ondulent, la boule reste noire.
Lu par ComboFx (SHEETS.Void) : garder COLS, ROWS, W et H identiques des deux côtés.
"""

import math
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
COLS, ROWS, W, H = 2, 7, 512, 146
TOP = 354  # première ligne gardée du dessin (1024 x 1024), qui est réduit de moitié
CX, CY, BALL = 511 / 2, (500 - TOP) / 2, 66 / 2  # la boule, dans une image de la planche
DARK = (6, 0, 16)
# Couleur selon la luminosité : bords bleu violet, filaments violets puis roses, cœur blanc rosé.
RAMP = [(0.0, (70, 30, 255)), (0.3, (140, 30, 255)), (0.6, (255, 45, 200)), (0.85, (255, 150, 235)), (1.0, (255, 240, 255))]


def ramp(v):
    for (a, ca), (b, cb) in zip(RAMP, RAMP[1:]):
        if v <= b:
            k = (v - a) / (b - a)
            return [ca[n] + (cb[n] - ca[n]) * k for n in range(3)]
    return RAMP[-1][1]


def main():
    source = Image.open(HERE / "TrouNoirSource.png").convert("L").crop((0, TOP, 1024, TOP + 2 * H))
    light = source.resize((W, H), Image.LANCZOS).load()

    def sample(x, y):
        x, y = min(max(x, 0), W - 1.001), min(max(y, 0), H - 1.001)
        i, j = int(x), int(y)
        u, v = x - i, y - j
        top = light[i, j] * (1 - u) + light[i + 1, j] * u
        low = light[i, j + 1] * (1 - u) + light[i + 1, j + 1] * u
        return (top * (1 - v) + low * v) / 255

    sheet = Image.new("RGBA", (COLS * W, ROWS * H), RAMP[0][1] + (0,))
    out = sheet.load()
    total = COLS * ROWS
    for y in range(H):
        for x in range(W):
            dx, dy = x - CX, y - CY
            near = math.hypot(dx, dy)
            ball = min(max(BALL + 0.5 - near, 0), 1)
            flat = 0.2 + 0.8 * math.exp(-(((near / 60) ** 2)))  # la lumière tourne en rond près de la boule, à plat au loin
            radius = math.hypot(dx, dy / flat)
            angle = math.atan2(dy / flat, dx)
            far = min(max((abs(dx) - 45) / 200, 0), 1)  # 0 près de la boule, 1 au bout des bras
            border = min(1, min(x, W - 1 - x, y, H - 1 - y) / 4)  # rien ne déborde sur l'image voisine
            for n in range(total):
                t = 2 * math.pi * n / total  # tout avance vers la boule
                wave = 7 * far * math.sin(dx / 24 + math.copysign(t, dx)) + 3 * far * math.sin(dx / 11 + math.copysign(2 * t, dx))
                pull = 9 * far * math.sin(radius / 30 + t)  # les filaments s'étirent et se resserrent
                v = sample(x + math.copysign(pull, dx), y + wave)
                v = max(0, (v - 0.035) / 0.965)
                # Trois vagues de lumière qui tournent, enroulées vers la boule.
                flow = 0.5 + 0.5 * math.sin(3 * angle - radius / 22 - t) * math.sin(2 * angle - radius / 35 - t)
                v = min(1, v * (0.55 + 0.9 * flow))
                a = min(1, 1.25 * v**0.75) * border
                shade = 0.94 * ball * (1 - a)
                alpha = a + shade
                if alpha > 0:
                    c = ramp(v)
                    color = [round((c[k] * a + DARK[k] * shade) / alpha) for k in range(3)]
                    out[n % COLS * W + x, n // COLS * H + y] = (*color, round(255 * alpha))
    sheet.save(HERE / "TrouNoir.png", optimize=True)


if __name__ == "__main__":
    main()
