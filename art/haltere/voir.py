"""Aperçu des effets des haltères sans Studio, vus de dos comme en jeu, pendant le squat.
Usage : python art/haltere/voir.py fonds sortie.png 0-9,13 [film]    fonds = dossier de fonds.py ; film : 6 instants d'un seul haltère
Lit effets_halteres.py : ce qu'on voit ici est ce qui est écrit dans Sport.rbxm. Le contour noir passe devant les particules, comme dans Roblox."""
import json
import math
import os
import subprocess
import sys
import tempfile

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
import effets_halteres as fx  # noqa: E402

BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"  # il a numpy
W, H, N = 720, 512, 1024
T0 = 7.3  # secondes : tout est bien lancé


def dessin(nom):
    for d in ("art/auras", "art/trainees", "art/figures/images", "art/haltere"):
        p = os.path.join(fx.RACINE, d, nom + ".png")
        if os.path.exists(p):
            return p
    raise FileNotFoundError(nom)


def rendre(fonds, dossier, t, temps):
    import numpy as np
    F = np.load(f"{fonds}/T{t}.npz")
    M, foc = np.linalg.inv(F["cam"]), W / 2 / math.tan(float(F["angle"]) / 2)
    k, sol = float(F["taille"]), float(F["sol"])
    art, z = F["art"], F["z"]
    hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
    img = {}

    def ecran(p):  # Roblox (x, y, z) -> Blender (x, -z, y) -> pixels et distance
        c = M @ np.array([p[0], -p[2], p[1], 1])
        return W / 2 + c[0] / -c[2] * foc, H / 2 - c[1] / -c[2] * foc, -c[2]
    v = np.arange(H)[:, None]
    horizon = ecran((0, sol, -400))[1]
    pied = ecran((0, sol, 0))[1]
    f = np.clip((v - horizon) / max(H - horizon, 1), 0, 1)
    ciel = hx("8fb9e4") + (hx("d3e6f7") - hx("8fb9e4")) * np.clip(v / max(horizon, 1), 0, 1)
    im = np.where((v < horizon)[..., None], ciel[:, None], (hx("7fb871") + (hx("5a9c50") - hx("7fb871")) * f)[:, None]).astype(np.float32)
    im = np.broadcast_to(im, (H, W, 3)).copy()
    a = art[..., 3:]
    im = im * (1 - a) + art[..., :3] * a
    # Ce qui déborde : la place du joueur (entre les deux poids) et le tour des poids, élargi de MARGE
    x0, x1, y0, y1, _, _ = fx.cadre(t)
    m = fx.MARGE * fx.taille(t)
    bord = lambda x, y: ecran((x, y, 0))[:2]
    joueur = np.zeros((H, W), bool)
    joueur[:, int(bord(-x0, 0)[0]):int(bord(x0, 0)[0])] = True
    poids = np.zeros((H, W), bool)
    for a, b in ((x0, x1), (-x1, -x0)):
        (g0, h0), (g1, h1) = bord(a - m, y1 + fx.HAUTEUR * fx.taille(t)), bord(b + m, y0 - m)
        poids[max(0, int(h0)):int(h1), max(0, int(g0)):int(g1)] = True
    voile = np.zeros((H, W), np.float32)
    # squat : le poids monte et descend, les particules libres restent où elles sont nées
    squat = lambda q: 0.6 * k * math.cos(2 * math.pi * q / 1.2)
    alea, P = np.random.default_rng(t + 1), []
    for (px, py, pz), c in fx.couches(t):
        g = lambda n, d=(0, 0): alea.uniform(*c.get(n, d))
        d0 = alea.random() / c["rate"]
        for i in range(int(temps * c["rate"]) + 1):
            vie, rot, rs, vit, env, q0 = g("vie"), g("rot"), g("rs"), g("vit"), alea.uniform(-1, 1), int(alea.integers(c.get("grille", 1) ** 2))
            ax, ay = np.radians(alea.uniform(-1, 1, 2) * c.get("etal", 0))
            age = temps - d0 - i / c["rate"]
            u = age / vie
            if not 0 <= u < 1:
                continue
            dr = c.get("drag", 0) * math.log(2)
            dist = vit * ((1 - math.exp(-dr * age)) / dr if dr else age)
            dirx, diry, dirz = math.sin(ax), math.cos(ax) * math.cos(ay), math.sin(ay)
            y = py + dist * diry + c.get("acc", 0) * age * age / 2 + (0 if c.get("suit") else squat(temps - age) - squat(temps))
            it = lambda s, j=1: float(np.interp(u, [p[0] for p in s], [p[j] if len(p) > j else 0 for p in s]))
            n = c.get("grille", 1) ** 2
            cases = [(0, 1)]
            if c.get("fixe"):
                cases = [(q0, 1)]
            elif c.get("ips"):
                cases = [((q0 + int(age * c["ips"])) % n, 1)]
            elif n > 1:
                w = min(u * n, n - 1.001)
                cases = [(int(w), 1 - w % 1), (int(w) + 1, w % 1)]
            X, Y, D = ecran((px + dist * dirx, y, pz + dist * dirz))
            P.append((D - c["z"], X, Y, D, (it(c["taille"]) + env * it(c["taille"], 2)) * foc / D, 1 - it(c["transp"]), np.radians(rot + rs * age), cases, c, u))
    for prof, X, Y, D, R, al, rot, cases, c, u in sorted(P, key=lambda p: -p[0]):
        x0, x1, y0, y1 = max(0, int(X - R * 1.42)), min(W, int(X + R * 1.42) + 2), max(0, int(Y - R * 1.42)), min(H, int(Y + R * 1.42) + 2)
        if R < 0.4 or al <= 0 or x0 >= x1 or y0 >= y1:
            continue
        if c["img"] not in img:
            img[c["img"]] = np.fromfile(f"{dossier}/{c['img']}.raw", np.uint8).reshape(N, N, 4)
        tx, g = img[c["img"]], c.get("grille", 1)
        n = N // g
        xx, yy = np.meshgrid(np.arange(x0, x1) + 0.5 - X, np.arange(y0, y1) + 0.5 - Y)
        co, si = math.cos(rot), math.sin(rot)
        a, b = (xx * co + yy * si) / R, (-xx * si + yy * co) / R
        ok = (abs(a) < 0.99) & (abs(b) < 0.99) & (prof < z[y0:y1, x0:x1])
        ia, ib = np.clip(((a + 1) * n / 2).astype(int), 0, n - 1), np.clip(((b + 1) * n / 2).astype(int), 0, n - 1)
        px = sum(tx[ib + q // g * n, ia + q % g * n].astype(np.float32) / 255 * w for q, w in cases)
        aa = (px[..., 3] * al * ok)[..., None]
        c1, c2 = hx(c.get("c", "ffffff")), hx(c.get("c2") or c.get("c", "ffffff"))
        col = np.clip(px[..., :3] * (c1 + (c2 - c1) * u) * c.get("br", 1), 0, 1)
        zone = im[y0:y1, x0:x1]
        voile[y0:y1, x0:x1] = np.maximum(voile[y0:y1, x0:x1], aa[..., 0])
        im[y0:y1, x0:x1] = np.clip(zone * (1 - aa * (1 - c.get("le", 0))) + col * aa, 0, 1)
    vu = max(float(voile.sum()), 1)
    print(f"T{t} joueur {100 * voile[joueur].sum() / vu:.0f} % dehors {100 * voile[~poids].sum() / vu:.0f} %", flush=True)
    m = F["masque"][..., 0] * F["masque"][..., 3]
    gros = m
    for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2), (1, 1), (-1, 1), (1, -1), (-1, -1)):
        gros = np.maximum(gros, np.roll(m, (dy, dx), (0, 1)))
    trait = (gros - m)[..., None]
    im = im * (1 - trait) + hx("1b1030") * trait
    (im * 255).astype(np.uint8).tofile(f"{dossier}/r_{t}_{temps:.3f}.raw")


if __name__ == "__main__":
    if sys.argv[1] == "--calcul":
        for x in sys.argv[4:]:
            t, temps = x.split("@")
            rendre(sys.argv[2], sys.argv[3], int(t), float(temps))
        sys.exit()
    from PIL import Image, ImageDraw, ImageFont
    fonds, sortie, liste = sys.argv[1:4]
    only = [t for x in liste.split(",") for t in range(int(x.split("-")[0]), int(x.split("-")[-1]) + 1)]
    vues = [(only[0], T0 + i * 0.17) for i in range(6)] if sys.argv[4:] else [(t, T0) for t in only]
    noms = json.load(open(os.path.join(fonds, "noms.json"), encoding="utf-8"))
    with tempfile.TemporaryDirectory() as d:
        for nom in {c["img"] for t in only for _, c in fx.couches(t)}:
            if nom == "Halo":  # fichier de Roblox : une lueur ronde et douce
                im = Image.merge("RGBA", [Image.new("L", (N, N), 255)] * 3 + [Image.radial_gradient("L").resize((N, N)).point(lambda v: int(255 * max(0, 1 - v / 180) ** 1.6))])
            else:
                im = Image.open(dessin(nom)).convert("RGBA").resize((N, N), Image.LANCZOS)
            open(f"{d}/{nom}.raw", "wb").write(im.tobytes())
        jobs = [f"{t}@{s:.3f}" for t, s in vues]
        n = min(6, len(jobs))
        assert not any([p.wait() for p in [subprocess.Popen([BLENDER, os.path.abspath(__file__), "--calcul", fonds, d, *jobs[i::n]]) for i in range(n)]])
        cols, w, h = min(4 if len(vues) > 6 else 3, len(vues)), 500, 500 * H // W
        o = Image.new("RGB", (cols * (w + 8) + 8, -(-len(vues) // cols) * (h + 36) + 8), (28, 24, 44))
        dr, police = ImageDraw.Draw(o), ImageFont.truetype("C:/Windows/Fonts/ariblk.ttf", 20)
        for i, (t, s) in enumerate(vues):
            x, y = 8 + i % cols * (w + 8), 4 + i // cols * (h + 36)
            dr.text((x + 4, y + 2), f"{t + 1}. {noms[str(t)]}", font=police, fill=(255, 224, 102))
            o.paste(Image.frombytes("RGB", (W, H), open(f"{d}/r_{t}_{s:.3f}.raw", "rb").read()).resize((w, h), Image.LANCZOS), (x, y + 30))
        o.save(sortie)
    print(sortie)
