"""Aperçu des effets du matériel de l'arène libre sans Studio, vus de dos comme en jeu, pendant l'exercice.
Usage : python art/haltere/voir.py [--pierres | --charge Gladiator] [--pres] fonds sortie.png 0-9,13 [film]
fonds = dossier de fonds.py (celui de art/pierre avec --pierres, de art/charge avec --charge) ; film : 6 instants d'un seul palier ; --pres : cadré sur le matériel
Lit effets_halteres.py, effets_pierres.py ou effets_charges.py : ce qu'on voit ici est ce qui est écrit dans Sport.rbxm ou Forest.rbxm. Le contour noir passe devant les particules, comme dans Roblox."""
import json
import math
import os
import subprocess
import sys
import tempfile

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.join(ICI, "..", "pierre"), os.path.join(ICI, "..", "charge")]
PIERRES = ["--pierres"] if "--pierres" in sys.argv else []
PRES = "--pres" in sys.argv
if PRES:
    sys.argv.remove("--pres")
if PIERRES:
    sys.argv.remove("--pierres")
    import effets_pierres as fx  # noqa: E402
elif "--charge" in sys.argv:
    i = sys.argv.index("--charge")
    PIERRES = sys.argv[i : i + 2]
    del sys.argv[i : i + 2]
    import effets_charges as fx  # noqa: E402
    fx.choisir(PIERRES[1])
else:
    import effets_halteres as fx  # noqa: E402

BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"  # il a numpy
N = 1024
T0 = 7.3  # secondes : tout est bien lancé


def dessin(nom):
    for d in ("art/auras", "art/trainees", "art/figures/images", "art/haltere"):
        p = os.path.join(fx.RACINE, d, nom + ".png")
        if os.path.exists(p):
            return p
    raise FileNotFoundError(nom)


def lire(chemin):
    """Image calculée (.npy : numpy n'est que dans le Python de Blender)."""
    from PIL import Image
    brut = open(chemin, "rb").read()
    fin = 10 + int.from_bytes(brut[8:10], "little")
    h, w = eval(brut[10:fin].decode())["shape"][:2]
    return Image.frombytes("RGB", (w, h), brut[fin:])


def rendre(fonds, dossier, t, temps):
    import numpy as np
    F = np.load(f"{fonds}/T{t}.npz")
    art, z = F["art"], F["z"]
    H, W = z.shape
    M, foc = np.linalg.inv(F["cam"]), max(W, H) / 2 / math.tan(float(F["angle"]) / 2)
    bouge, sol = float(F["bouge"]), float(F["sol"])
    hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
    img = {}

    def ecran(p):  # Roblox (x, y, z) -> Blender (x, -z, y) -> pixels et distance
        c = M @ np.array([p[0], -p[2], p[1], 1])
        return W / 2 + c[0] / -c[2] * foc, H / 2 - c[1] / -c[2] * foc, -c[2]
    v = np.arange(H)[:, None]
    horizon = ecran((0, sol, -400))[1]
    f = np.clip((v - horizon) / max(H - horizon, 1), 0, 1)
    haut, bas, loin, pres = map(hx, getattr(fx, "DECOR", ("8fb9e4", "d3e6f7", "7fb871", "5a9c50")))
    ciel = haut + (bas - haut) * np.clip(v / max(horizon, 1), 0, 1)
    im = np.where((v < horizon)[..., None], ciel[:, None], (loin + (pres - loin) * f)[:, None]).astype(np.float32)
    im = np.broadcast_to(im, (H, W, 3)).copy()
    a = art[..., 3:]
    im = im * (1 - a) + art[..., :3] * a
    # Ce qui déborde : la place du joueur et le tour du matériel, d'après les cadres (x0, x1, y0, y1) de fx.zones
    cadres = {}
    for nom, boites in fx.zones(t).items():
        cadres[nom] = np.zeros((H, W), bool)
        for x0, x1, y0, y1 in boites:
            (g0, h0), (g1, h1) = ecran((x0, y1, 0))[:2], ecran((x1, y0, 0))[:2]
            cadres[nom][max(0, int(h0)):max(0, int(h1)), max(0, int(g0)):max(0, int(g1))] = True
    if PRES:
        ys, xs = np.nonzero(cadres["poids"])
        c = (max(xs[-1] - xs.min(), ys[-1] - ys[0]) + 16) // 2
        gx, gy = [int(min(max((q.min() + q.max()) // 2, c), max(m - c, c))) for q, m in ((xs, W), (ys, H))]
        coupe = slice(max(gy - c, 0), gy + c), slice(max(gx - c, 0), gx + c)
    voile = np.zeros((H, W), np.float32)
    # le matériel monte et descend, les particules libres restent où elles sont nées
    squat = lambda q: bouge * math.cos(2 * math.pi * q / 1.2)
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
            if c.get("vers") == "Back":  # vers la caméra
                diry, dirz = dirz, diry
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
    part = lambda m: f"{100 * voile[m].sum() / vu:.0f} %"
    print(f"T{t} joueur", part(cadres["joueur"]), "dehors", part(~cadres["poids"]), flush=True)
    m = F["masque"][..., 0] * F["masque"][..., 3]
    gros = m
    for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2), (1, 1), (-1, 1), (1, -1), (-1, -1)):
        gros = np.maximum(gros, np.roll(m, (dy, dx), (0, 1)))
    trait = (gros - m)[..., None]
    im = im * (1 - trait) + hx("1b1030") * trait
    im = im[coupe] if PRES else im
    np.save(f"{dossier}/r_{t}_{temps:.3f}.npy", np.ascontiguousarray(im * 255).astype(np.uint8))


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
    noms = getattr(fx, "NOMS", None) or json.load(open(os.path.join(fonds, "noms.json"), encoding="utf-8"))
    with tempfile.TemporaryDirectory() as d:
        for nom in {c["img"] for t in only for _, c in fx.couches(t)}:
            if nom == "Halo":  # fichier de Roblox : une lueur ronde et douce
                im = Image.merge("RGBA", [Image.new("L", (N, N), 255)] * 3 + [Image.radial_gradient("L").resize((N, N)).point(lambda v: int(255 * max(0, 1 - v / 180) ** 1.6))])
            else:
                im = Image.open(dessin(nom)).convert("RGBA").resize((N, N), Image.LANCZOS)
            open(f"{d}/{nom}.raw", "wb").write(im.tobytes())
        jobs = [f"{t}@{s:.3f}" for t, s in vues]
        n = min(6, len(jobs))
        assert not any([p.wait() for p in [subprocess.Popen([BLENDER, os.path.abspath(__file__), *PIERRES, *["--pres"] * PRES, "--calcul", fonds, d, *jobs[i::n]]) for i in range(n)]])
        images = [lire(f"{d}/r_{t}_{s:.3f}.npy") for t, s in vues]
        cols = min((5 if PIERRES else 4) if len(vues) > 6 else 3, len(vues))
        w = 2000 // cols
        h = w if PRES else w * images[0].height // images[0].width
        o = Image.new("RGB", (cols * (w + 8) + 8, -(-len(vues) // cols) * (h + 36) + 8), (28, 24, 44))
        dr, police = ImageDraw.Draw(o), ImageFont.truetype("C:/Windows/Fonts/ariblk.ttf", 20)
        for i, ((t, _), im) in enumerate(zip(vues, images)):
            x, y = 8 + i % cols * (w + 8), 4 + i // cols * (h + 36)
            dr.text((x + 4, y + 2), f"{t + 1}. {noms[str(t)]}", font=police, fill=(255, 224, 102))
            o.paste(im.resize((w, h), Image.LANCZOS), (x, y + 30))
        o.save(sortie)
    print(sortie)
