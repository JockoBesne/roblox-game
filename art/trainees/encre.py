"""Dessins de la traînée Ink Stroke (#160), blancs à teinter dans Roblox, planches 4 x 4.
  EncreCoup1    : un coup de pinceau en 16 étapes (posé, plein, poils secs, déchiré) ; le haut = le sens du dash (2048 px).
  EncreTaches1  : 16 éclaboussures différentes (1024 px).
Usage : python art/trainees/encre.py   (calcul avec le Python de Blender, qui a numpy ; PIL enregistre)"""
import os
import subprocess
import sys
import tempfile

ICI = os.path.dirname(os.path.abspath(__file__))
BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"
C, S = 512, 1  # côté d'une case, suréchantillonnage (1 suffit : les bords sont déjà adoucis)


def calcul(quoi, sortie):
    import numpy as np
    R = np.random.RandomState(7 if quoi == "EncreCoup1" else 21)
    N = C * S
    x, y = np.meshgrid((np.arange(N) + 0.5) / N * 2 - 1, 1 - (np.arange(N) + 0.5) / N * 2)  # -1..1, y vers le haut
    lisse = lambda a, b, v: (lambda q: q * q * (3 - 2 * q))(np.clip((v - a) / (b - a), 0, 1))

    def bruit(u, v, fu, fv):
        """bruit doux entre 0 et 1, fu et fv motifs par unité dans chaque sens"""
        a, b = u * fu + 50, v * fv + 50
        i, j = np.floor(a).astype(int), np.floor(b).astype(int)
        g = R.rand(256, 256)
        p, q = a - i, b - j
        p, q = p * p * (3 - 2 * p), q * q * (3 - 2 * q)
        G = lambda di, dj: g[(i + di) % 256, (j + dj) % 256]
        return (G(0, 0) * (1 - p) + G(1, 0) * p) * (1 - q) + (G(0, 1) * (1 - p) + G(1, 1) * p) * q

    def reduit(a):
        return a.reshape(C, S, C, S).mean((1, 3))

    planche = np.zeros((4 * C, 4 * C, 2), np.float32)  # clarté, opacité

    def ranger(k, clair, opaque):
        l, c = divmod(k, 4)
        o = reduit(opaque)
        bord = max(o[0].max(), o[-1].max(), o[:, 0].max(), o[:, -1].max())
        assert bord < 0.02, f"case {k} : le dessin touche le bord ({bord:.2f})"
        planche[l * C:(l + 1) * C, c * C:(c + 1) * C, 0] = reduit(clair * opaque) / np.maximum(o, 1e-4)
        planche[l * C:(l + 1) * C, c * C:(c + 1) * C, 1] = o

    if quoi == "EncreCoup1":
        t = (0.9 - y) / 1.8  # 0 en tête (côté joueur), 1 au bout de la queue
        axe = 0.2 * np.sin(2.9 * t - 0.5) - 0.06
        u = (x - axe) / 0.25  # -1..1 en travers du pinceau
        # poils : très étirés le long du trait, serrés en travers ; quelques touffes plus chargées que les autres
        poils = 0.5 * bruit(u, t, 9, 1.1) + 0.3 * bruit(u, t, 24, 2.2) + 0.2 * bruit(u, t, 60, 5)
        touffe = bruit(u, t * 0, 3.2, 1)
        grain = bruit(x, y, 46, 46)
        # chaque touffe finit à sa propre longueur : la queue se fend en mèches
        fin = np.minimum(0.97, 0.55 + 0.62 * bruit(u, t * 0, 7, 1) + 0.12 * bruit(u, t * 0, 25, 1))
        largeur = lisse(-0.02, 0.2, t) ** 0.6 * (1 - 0.35 * lisse(0.45, 1.05, t))
        gouttes = [(R.uniform(-1, 1), R.uniform(0.15, 1), R.uniform(0.006, 0.02), R.uniform(1.5, 4.5), R.uniform(0.5, 1)) for _ in range(46)]
        for k in range(16):
            pose, use = min(1, (k + 1) / 4), max(0, (k - 5) / 10)  # le trait se pose, puis s'use
            plein = 0.95 - 0.55 * abs(u / np.maximum(largeur, 0.02)) ** 2.4  # plein au milieu, sec aux bords
            sec = 0.5 * lisse(0.25, 1, t) + 0.95 * use ** 1.1 + 0.16
            champ = plein - sec + 0.95 * (poils - 0.5) + 0.3 * (touffe - 0.5) + 0.12 * (grain - 0.5)
            o = lisse(0.0, 0.1, champ) * lisse(0, 0.05, fin * (1 - 0.35 * use) - t) * lisse(0.03, 0.0, t - 0.02 - 1.08 * pose + 0.1 * poils)
            o = o * (abs(u) < largeur * 1.25) * lisse(-0.02, 0.0, t)
            for g, h, r, long, part in gouttes:  # gouttes qui s'écartent du trait en restant étirées
                e = (0.35 + 0.65 * k / 15) * part
                gx, gy = 0.2 * np.sin(2.9 * h - 0.5) - 0.06 + np.sign(g) * (0.13 + 0.3 * abs(g) * e), 0.9 - 1.8 * min(0.95, h * (0.86 + 0.1 * e))
                if pose < h or k > 7 + 9 * part:
                    continue
                r2 = r * (1 - 0.6 * max(0, (k - 9) / 6))
                o = np.maximum(o, lisse(1.15, 0.85, np.hypot((x - gx) / r2, (y - gy) / (r2 * long))))
            lavis = 0.72 + 0.28 * lisse(0.1, 0.55, champ)  # moins chargé : encre plus transparente
            ranger(k, 0.72 + 0.28 * poils, np.clip(o * lavis, 0, 1))
    else:
        angle, rayon = np.arctan2(y, x), np.hypot(x, y)
        for k in range(16):
            base, sens = R.uniform(0.09, 0.19), R.uniform(-np.pi, np.pi)
            ecart = lambda a0: abs((angle - a0 + np.pi) % (2 * np.pi) - np.pi)
            bosse = base * (0.7 + 0.7 * bruit(np.cos(angle), np.sin(angle), 1.9, 1.9)) * (1 + 0.5 * np.cos(angle - sens))
            for _ in range(R.randint(9, 16)):  # jets : large pied fondu dans le coeur, bout fin ; plus longs du côté du choc
                a0 = sens + R.normal(0, 1.3)
                long, pied = R.uniform(0.1, 0.42) * (1.25 + 0.6 * np.cos(a0 - sens)), R.uniform(0.12, 0.34)
                bosse = np.maximum(bosse, base * 0.7 + long * np.clip(1 - ecart(a0) / pied, 0, 1) ** 2.6)
            o = lisse(0.012, -0.012, rayon - np.minimum(bosse, 0.84))
            for _ in range(R.randint(16, 30)):  # gouttes projetées, étirées vers l'extérieur ; beaucoup de fines, peu de grosses
                a0, d0, r = sens + R.normal(0, 1.2), R.uniform(0.28, 0.82), 0.006 + 0.034 * R.rand() ** 3
                px, py = x - d0 * np.cos(a0), y - d0 * np.sin(a0)
                le, tr = px * np.cos(a0) + py * np.sin(a0), -px * np.sin(a0) + py * np.cos(a0)
                o = np.maximum(o, lisse(1.15, 0.85, np.hypot(le / (r * R.uniform(1.3, 3.2)), tr / r)))
            ranger(k, np.full_like(x, 0.92), o)
    (np.clip(np.dstack([planche[..., :1]] * 3 + [planche[..., 1:]]), 0, 1) * 255 + 0.5).astype(np.uint8).tofile(sortie)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--calcul"]:
        calcul(*sys.argv[2:])
    else:
        from PIL import Image
        with tempfile.TemporaryDirectory() as d:
            noms = ("EncreCoup1", "EncreTaches1")
            taches = [subprocess.Popen([BLENDER, os.path.abspath(__file__), "--calcul", n, f"{d}/{n}"]) for n in noms]
            assert not any([p.wait() for p in taches])
            for n in noms:
                image = Image.frombytes("RGBA", (4 * C, 4 * C), open(f"{d}/{n}", "rb").read())
                if n == "EncreTaches1":  # une seule grande planche par effet : mémoire du téléphone
                    image = image.resize((1024, 1024), Image.LANCZOS)
                image.save(f"{ICI}/{n}.png", optimize=True)
                print(n)
