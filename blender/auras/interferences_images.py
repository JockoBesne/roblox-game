"""Images de l'aura rare « Interférences » : le combattant bugue, son image rouge et son image cyan se décalent.
Pas de carrés (cela ferait pixelisé) : des bandes horizontales nettes, comme une vidéo qui saute.
Usage (python de Blender, pour numpy) : python.exe interferences_images.py dossier nom [nom…]   (noms : voir DESSINS, en bas)"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from communes_images import fini
from eclipse_images import lisse, plan, png, poser, vide

ROUGE, CYAN, BLANC, NOIR = (np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255 for h in ("ff1238", "10e6ff", "f4fbff", "08060c"))

def bandes(R, n, y0, y1, fin, gros):
    """Découpe la hauteur en bandes inégales : pour chaque ligne, le numéro de sa bande."""
    o, y = np.zeros(n, int), y0
    y_l = 1 - (np.arange(n) + .5) / n * 2
    b = 0
    while y < y1:
        h = np.exp(R.uniform(np.log(fin), np.log(gros)))
        o[(y_l >= y) & (y_l < y + h)] = b
        y, b = y + h, b + 1
    return o, b

def corps(k):
    """Un fantôme déchiré à la hauteur du corps ; chaque étape est un autre saut de l'image."""
    n = 1024
    R = np.random.default_rng(700 + k)
    x, y, _, _ = plan(n)
    ligne, nb = bandes(R, n, -.90, .90, .012, .10)
    saut = R.normal(0, .035, nb) + np.where(R.random(nb) < .24, R.uniform(-.24, .24, nb), 0)
    ecart = np.where(R.random(nb) < .3, R.uniform(.05, .10, nb), R.uniform(.018, .04, nb))
    plein = R.random(nb) < .86
    forme = np.interp(y[:, 0], [-.90, -.82, -.30, .05, .36, .46, .80, .90], [.10, .40, .44, .56, .56, .40, .32, .06])  # large aux épaules, étroit à la tête
    # traînées horizontales : du bruit très étiré, coupé net
    rang, rangs = bandes(R, n, -1, 1, .009, .060)
    g, rang = R.standard_normal((rangs, 26)), rang[:, None]
    def signal(d):
        u = x - (saut + d)[ligne][:, None]
        c = np.clip((u + 1.2) / 2.4 * 24, 0, 24.99)
        i = c.astype(int)
        t = lisse(.35, .65, c - i)
        b = g[rang, i] * (1 - t) + g[rang, np.minimum(i + 1, 25)] * t
        f = 1 - abs(u) / forme[:, None]  # 0 au contour
        return lisse(-.02, .03, f) * lisse(-.02, .12, b + .30 - 1.1 * np.clip(f - .18, 0, 1)) * plein[ligne][:, None] * lisse(.985, .94, np.maximum(abs(x), abs(y)))
    r, c, o = signal(ecart), signal(-ecart), signal(2.2 * ecart)
    trame = 1 - .45 * ((np.arange(n) // 8) % 3 == 0)[:, None]
    im = poser(vide(n), NOIR, .80 * o)
    im = poser(im, ROUGE, .95 * r * trame)
    im = poser(im, CYAN, .95 * c * (1 - r) * trame)
    coeur = np.where(R.random(rangs) < .38, 1, 0)[rang]  # surtout du noir : plus menaçant que du blanc
    return fini(poser(im, NOIR + (BLANC - NOIR) * coeur[..., None], .88 * np.minimum(r, c) * trame), n // 2, NOIR)

def tranche(k):
    """Une poignée de lignes arrachées à l'image : coeur blanc ou noir, bord rouge d'un côté, cyan de l'autre."""
    n = 512
    R = np.random.default_rng(900 + k)
    x, y, _, _ = plan(n)
    im = vide(n)
    cy = R.uniform(-.25, .25)
    for i in range(R.integers(4, 8)):
        h = .010 + .055 * R.random() ** 2.2 if i else R.uniform(.06, .10)
        l = R.uniform(.12, .45) if i else R.uniform(.50, .68)
        px, py = R.uniform(-.75 + l, .75 - l) if l < .75 else 0, cy + (R.normal(0, .26) if i else 0)
        py, e = np.clip(py, -.8, .8), R.uniform(.03, .09)
        m = lambda d: lisse(0, .012, l - abs(x - px - d)) * lisse(0, .010, h - abs(y - py))
        trou = 1 - lisse(.0, .02, .02 + .05 * R.random() - abs((x - px + R.uniform(-l, l)) * 1.0)) if l > .3 else 1
        im = poser(im, ROUGE, m(e) * trou)
        im = poser(im, CYAN, m(-e) * trou)
        im = poser(im, NOIR if R.random() < .55 else BLANC, m(0) * trou * lisse(-.1, .2, l - abs(x - px)))
    return fini(im, n // 2, NOIR)

def balayage():
    """La ligne de balayage qui remonte le corps : fil blanc, frange rouge dessus, cyan dessous."""
    n = 1024
    x, y, _, _ = plan(n)
    b = lisse(.94, .30, abs(x)) ** 1.5
    im = poser(vide(n), ROUGE, .75 * b * np.exp(-np.clip(y - .012, 0, 9) / .055) * (y > 0) * lisse(.9, .5, abs(y)))
    im = poser(im, CYAN, .75 * b * np.exp(-np.clip(-y - .012, 0, 9) / .055) * (y <= 0) * lisse(.9, .5, abs(y)))
    return fini(poser(im, BLANC, b * lisse(.022, .008, abs(y))), n // 2, NOIR)

DESSINS = {"GlitchCorps1": (corps, 4), "GlitchTranche1": (tranche, 4), "GlitchBalayage1": (balayage, 1)}

if __name__ == "__main__":
    with ProcessPoolExecutor(8) as pool:
        cases = {nom: [pool.submit(DESSINS[nom][0], *([k] if DESSINS[nom][1] > 1 else [])) for k in range(DESSINS[nom][1] ** 2)] for nom in sys.argv[2:] or DESSINS}
        for nom, l in cases.items():
            g, l = DESSINS[nom][1], [c.result() for c in l]
            png(f"{sys.argv[1]}/{nom}.png", np.concatenate([np.concatenate(l[i * g:i * g + g], 1) for i in range(g)], 0))
            print(nom, g, l[0].shape[0] * g)
