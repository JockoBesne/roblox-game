"""Aperçu d'une aura avant de la poser dans Studio : caméra penchée, sol, corps et profondeur (ZOffset compris).
Lit la même fiche (fiches/*.json) que la pose dans Studio, donc les réglages vérifiés sont ceux posés.
Usage : python simuler_aura.py fiche.json sortie.png [film]   (film : planche du mouvement de la cape)
TEMPS=8.2,9.9 (et PX=40, CADRE=660x640, MILIEU=.6 pour une aura géante) devant la commande : deux autres instants (le premier de nuit, le second de jour).
(images dessinées avec PIL, calcul avec le Python de Blender, qui a numpy)"""
import json
import os
import subprocess
import sys
import tempfile

BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"
PX, W, H = int(os.environ.get("PX", 40)), *map(int, os.environ.get("CADRE", "440x420").split("x"))
MILIEU = float(os.environ.get("MILIEU", .47))  # hauteur du centre du corps dans l'image ; plus grand pour une aura très haute
TEMPS = tuple(map(float, os.environ.get("TEMPS", "6.1,7.4").split(",")))
VUES = ((23, 180), (23, 0), (12, 125), (40, 180))  # hauteur de caméra, tour : 180 = de dos, comme en jeu

def cape(t, elan=0):
    """Rubans de la cape à l'instant t : même formule que anim_cape.luau (Cape.pose)."""
    import numpy as np
    from math import cos, radians, sin
    PANS, LONG, OURLET, SOL = 5, 3.95, .1, -2.72
    V = lambda *q: np.array(q, float)
    uni = lambda q: q / np.linalg.norm(q)
    def fil(u):
        w = 2.6 + 3 * elan
        a = radians(20 + 20 * (.5 + .32 * sin(.9 * t) + .18 * sin(2.1 * t + 1)) + 34 * elan)
        bas, dos = V(0, -cos(a), sin(a)), V(0, sin(a), cos(a))
        onde = lambda r, f: f * (sin(w * t - r + .9 * u) + .35 * sin(1.7 * w * t - 1.6 * r - 1.5 * u))
        cote = .3 * sin(.55 * w * t - 1.4)
        p0 = V(1.05 * u, 1 - .1 * u * u, .56 - .12 * u * u)
        p1 = p0 + bas * LONG * .3 + V(.12 * u, 0, 0) + dos * (.18 + onde(.3, .06))
        p2 = p0 + bas * LONG * .66 + V(.45 * u + cote * .6 + .1 * sin(w * t - 1 + 2 * u), 0, 0) + dos * onde(1.5, .34)
        p3 = p0 + bas * LONG + V(.85 * u + cote * 1.5 + .18 * sin(w * t - 2.4 + 2 * u), 0, 0) + dos * onde(2.9, .55)
        p3[1] = max(p3[1], SOL)
        return p0, p1, p2, p3
    def coupe(p0, p1, p2, p3, k):
        a, b, c = p0 + (p1 - p0) * k, p1 + (p2 - p1) * k, p2 + (p3 - p2) * k
        d, e = a + (b - a) * k, b + (c - b) * k
        return a, d, d + (e - d) * k, e, c
    o = {}
    def ruban(nom, u, l0, l1, de, a):
        p0, p1, p2, p3 = fil(u)
        g, d = fil(u - .05), fil(u + .05)
        y0, y1 = uni(d[0] - g[0]), uni(d[3] - g[3])
        if a < 1:
            p1, p2, p3 = coupe(p0, p1, p2, p3, a)[:3]
        elif de > 0:
            p0, p1, p2 = coupe(p0, p1, p2, p3, de)[2:]
            y0 = y1
        x0, x1 = uni(p1 - p0), uni(p3 - p2)
        o[nom] = {"p0": p0, "p1": p3, "x0": x0, "x1": x1, "c0": np.linalg.norm(p1 - p0), "c1": np.linalg.norm(p3 - p2), "y0": uni(y0 - x0 * (y0 @ x0)), "y1": uni(y1 - x1 * (y1 @ x1)),
                  "l0": l0 + (l1 - l0) * de, "l1": l0 + (l1 - l0) * a}
    for i in range(1, PANS + 1):
        u = (2 * i - 1) / PANS - 1
        ruban(f"Pan{i}", u, 2.1 / PANS * 1.32, 3.8 / PANS * 1.32, 0, 1 - OURLET + .02)
        ruban(f"Ourlet{i}", u, 2.1 / PANS * 1.32, 3.8 / PANS * 1.32, 1 - OURLET, 1)
    ruban("Galon1", -1, .13, .2, 0, 1 - OURLET + .02)
    ruban("Galon2", 1, .13, .2, 0, 1 - OURLET + .02)
    return o

def calcul(fiche, dossier, film=0, vue=0):
    import numpy as np
    F = json.load(open(fiche, encoding="utf-8"))
    L, B = F["couches"], F.get("rubans", [])
    img = {n: np.fromfile(f"{dossier}/{n}.raw", np.uint8).reshape(1024, 1024, 4).astype(np.float32) / 255 for n in {c["img"] for c in L + B}}
    hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
    it = lambda k, t, j=1: np.interp(t, [q[0] for q in k], [q[j] if len(q) > j else 0 for q in k])

    def rendu(deg, tour, T, sol, mur, elan=0):
        th, ct, st = np.radians(deg), np.cos(np.radians(tour)), np.sin(np.radians(tour))
        tourne = lambda x, z: (x * ct + z * st, z * ct - x * st)  # l'avant du personnage est vers -z
        s, c = np.sin(th), np.cos(th)
        u, v = np.meshgrid((np.arange(W) - W / 2) / PX, (H * MILIEU - np.arange(H)) / PX)
        z = (v + 3 * c) / s
        prof = np.where(z < 9, 3 * s + z * c, 99)
        im = np.where((z < 9)[..., None], hx(sol), hx(mur)).astype(np.float32)
        def pose_points(x, y, zz, col, al, z=0, ecrit=False):  # nuage de points serré, le plus proche gagne
            nonlocal im, prof
            x, zz = tourne(x, zz)
            pp = (-y * s + zz * c).ravel()
            i, j = np.round(x * PX + W / 2).astype(int).ravel(), np.round(H * MILIEU - (y * c + zz * s) * PX).astype(int).ravel()
            q = np.nonzero((i >= 0) & (i < W) & (j >= 0) & (j < H))[0]
            q = q[(al.ravel()[q] > .02) & (pp[q] - z < prof[j[q], i[q]] - 1e-3)]
            q = q[np.argsort(-pp[q])]
            cc, aa = np.zeros((H, W, 3), np.float32), np.zeros((H, W, 1), np.float32)
            cc[j[q], i[q]], aa[j[q], i[q], 0] = col.reshape(-1, 3)[q], al.ravel()[q]
            im = im * (1 - aa) + cc * aa
            if ecrit:
                prof[j[q], i[q]] = pp[q]
        g = np.linspace(0, 1, 130)
        for x0, y0, x1, y1, ep in ((-1, -1, 1, 1, .5), (-2, -1, -1, 1, .5), (1, -1, 2, 1, .5), (-1, -3, 1, -1, .5), (-.6, 1, .6, 2.1, .55)):
            p, q = np.meshgrid(g, g)
            X, Y, Z = x0 + p * (x1 - x0), y0 + q * (y1 - y0), -ep + 2 * ep * q
            pl = np.ones_like(p)
            for a, b, d, t in ((X, Y, pl * -ep, "9aa3b8"), (X, Y, pl * ep, "8d96ab"), (pl * x0, Y, -ep + 2 * ep * p, "828ba0"), (pl * x1, Y, -ep + 2 * ep * p, "828ba0"), (X, pl * y1, Z, "b4bccd")):
                pose_points(a, b, d, np.broadcast_to(hx(t), (*p.shape, 3)), pl, ecrit=True)
        if F.get("objets"):  # objet 3D animé : module de ce dossier qui donne ses points colorés à l'instant T
            sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
            suivi = lambda nom, t: __import__(F["objets"]).pose(t)[1][nom]
            pt, co, *chair = __import__(F["objets"]).nuage(T, *(np.fromfile(f"{dossier}/{n}.raw", np.uint8).reshape(q).astype(np.float32) / 255 for n, q in (("peau", (-1, 1024, 3)), ("lueur", (-1, 1024)))))
            pose_points(pt[:, 0], pt[:, 1], pt[:, 2], co, np.ones(len(pt)), ecrit=True)
        R, P = np.random.RandomState(4), []
        if F.get("objets") and chair:  # pièces translucides : dessinées parmi les particules, à leur profondeur moyenne
            for n in np.unique(chair[3]):  # une pièce à la fois, comme Roblox
                q, col, al = (e[chair[3] == n] for e in chair[:3])
                if al.min() >= 1:  # pièce pleine : dessinée avant les pièces translucides, comme Roblox
                    pose_points(q[:, 0], q[:, 1], q[:, 2], col, al, ecrit=True)
                    continue
                P.append((float((-q[:, 1] * s + tourne(q[:, 0], q[:, 2])[1] * c).mean()), "chair", (q, col, al)))
        for k in [] if film else L:
            for px, py, pz in k["points"]:
                d0 = R.rand() / k["rate"]
                for i in range(int(T * k["rate"]) + 1):
                    vie, rot, rs, vit, env = (R.uniform(*k.get(n, d)) for n, d in (("vie", (1, 1)), ("rot", (0, 0)), ("rs", (0, 0)), ("vit", (0, 0)), ("", (-1, 1))))
                    q, a1, a2 = R.randint(max(1, k.get("grille", 1) ** 2)), R.uniform(0, 2 * np.pi), np.radians(k.get("etal", 0)) * R.rand()
                    age = T - d0 - i / k["rate"]
                    t = age / vie
                    if not 0 <= t < 1:
                        continue
                    dr = k.get("drag", 0)
                    d = vit * ((1 - np.exp(-dr * age)) / dr if dr else age)
                    x, y, zz = px + d * np.sin(a2) * np.cos(a1), py + d * np.cos(a2) + k.get("acc", 0) * age * age / 2, pz + d * np.sin(a2) * np.sin(a1)
                    if k.get("porte"):  # point accroché à l'objet animé ; `libre` : la particule reste où elle est née
                        s0 = suivi(k["porte"], T - age if k.get("libre") else T)
                        x, y, zz = x + s0[0], y + s0[1], zz + s0[2]
                    x, zz = tourne(x, zz)
                    pose = k.get("pose", "cam")
                    ordre = 90 - y if pose == "sol" else -y * s + zz * c - k["z"]
                    if k.get("ips"):
                        q = int(age * k["ips"]) % k["grille"] ** 2
                    elif k.get("grille") and not k.get("hasard"):
                        q = min(k["grille"] ** 2 - 1, int(t * k["grille"] ** 2))
                    P.append((ordre, k, t, q, np.radians(rot + rs * age), x, y, zz, it(k["taille"], t) + env * it(k["taille"], t, 2)))
        poses = cape(T, elan)
        for k in [{**k, **poses.get(k["nom"], {})} for k in B]:
            m = np.mean([k["p0"], k["p1"]], 0)
            P.append((-m[1] * s + tourne(m[0], m[2])[1] * c - k["z"], k))
        for e in sorted(P, key=lambda p: -p[0]):
            if len(e) == 3:
                q, col, al = e[2]
                pose_points(q[:, 0], q[:, 1], q[:, 2], col, np.full(len(q), al))
                continue
            if len(e) == 2:  # ruban : courbe de Bézier, largeur suivant l'axe Y des points d'attache
                k = e[1]
                t, r = np.meshgrid(np.linspace(0, 1, 300), np.linspace(-.5, .5, 90), indexing="ij")
                p0, p3, x0, x1, y0, y1 = (np.array(k[n], float) for n in ("p0", "p1", "x0", "x1", "y0", "y1"))
                p1, p2, T3 = p0 + x0 * k["c0"], p3 - x1 * k["c1"], t[..., None]
                pt = (1 - T3) ** 3 * p0 + 3 * (1 - T3) ** 2 * T3 * p1 + 3 * (1 - T3) * T3 ** 2 * p2 + T3 ** 3 * p3
                la = y0 * (1 - T3) + y1 * T3
                pt = pt + la / np.linalg.norm(la, axis=2, keepdims=True) * (r * (k["l0"] + (k["l1"] - k["l0"]) * t))[..., None]
                tx = img[k["img"]][((t * k.get("rep", 1) - k.get("defile", 0) * T) % 1 * 1023).astype(int), ((r + .5) * 1023).astype(int)]
                pose_points(pt[..., 0], pt[..., 1], pt[..., 2], np.clip(tx[..., :3] * k["br"], 0, 1), tx[..., 3], k["z"])
                continue
            _, k, t, q, rot, x, y, zz, ta = e
            if ta < .02:
                continue
            pose = k.get("pose", "cam")
            if pose == "sol":
                b = (v - y * c) / s
                pp, b = -y * s + b * c - k["z"], b - zz
            elif pose == "debout":
                b = (v - zz * s) / c
                pp, b = -b * s + zz * c - k["z"], b - y
            else:
                pp, b = np.full_like(u, -y * s + zz * c - k["z"]), v - y * c - zz * s
            a = u - x
            a, b = (a * np.cos(rot) - b * np.sin(rot)) / ta, (a * np.sin(rot) + b * np.cos(rot)) / ta
            m = (abs(a) < .99) & (abs(b) < .99) & (pp < prof - 1e-3)
            g = k.get("grille", 1)
            n = 1024 // g
            tx = img[k["img"]][np.clip(((1 - b) * n / 2).astype(int), 0, n - 1) + q // g * n, np.clip(((a + 1) * n / 2).astype(int), 0, n - 1) + q % g * n]
            al = (tx[..., 3] * (1 - it(k["transp"], t)) * m)[..., None]
            col = np.clip(tx[..., :3] * (hx(k["c"][0]) + (hx(k["c"][1]) - hx(k["c"][0])) * t) * k["br"], 0, 1)
            im = np.clip(im * (1 - al * (1 - k["le"])) + col * al, 0, 1)
        return im

    if film:  # planche de mouvement : la cape de dos puis de trois quarts, à l'arrêt puis en course
        o = np.concatenate([np.concatenate([rendu(20, v, 4 + i * .22, "4a5b8c", "29324a", e) for i in range(6)], 1) for v, e in ((180, 0), (125, 0), (125, 1))], 0)
        return (o * 255).astype(np.uint8).tofile(f"{dossier}/rendu.raw")
    i, vue = divmod(int(vue), len(VUES))
    o = rendu(*VUES[vue], TEMPS[i], *(("4a5b8c", "29324a"), ("b9b4a8", "9fc4e8"))[i])
    (o * 255).astype(np.uint8).tofile(f"{dossier}/rendu{i * len(VUES) + vue}.raw")

if __name__ == "__main__":
    if sys.argv[1] == "--calcul":
        calcul(*sys.argv[2:])
    else:
        from PIL import Image
        ici = os.path.dirname(os.path.abspath(__file__))
        with tempfile.TemporaryDirectory() as d:
            F = json.load(open(sys.argv[1], encoding="utf-8"))
            for n in {c["img"] for c in F["couches"] + F.get("rubans", [])}:
                open(f"{d}/{n}.raw", "wb").write(Image.open(f"{ici}/images/{n}.png").convert("RGBA").resize((1024, 1024), Image.LANCZOS).tobytes())
            if F.get("objets"):
                for n, q, m in (("peau", "Couleur" if F.get("peaux") else "Peau", "RGB"), ("lueur", "Lueur", "L")):
                    open(f"{d}/{n}.raw", "wb").write(Image.open(f"{ici}/images/{F.get('peaux', F['objets'].capitalize())}{q}1.png").convert(m).tobytes())
            cmd = [BLENDER, os.path.abspath(__file__), "--calcul", sys.argv[1], d]
            if sys.argv[3:]:
                subprocess.run(cmd + sys.argv[3:], check=True)
                Image.frombytes("RGB", (W * 6, H * 3), open(f"{d}/rendu.raw", "rb").read()).save(sys.argv[2])
            else:  # une vue par processus
                n = len(VUES) * len(TEMPS)
                assert not any([j.wait() for j in [subprocess.Popen(cmd + ["", str(k)]) for k in range(n)]])
                o = Image.new("RGB", (W * len(VUES), H * len(TEMPS)))
                for k in range(n):
                    o.paste(Image.frombytes("RGB", (W, H), open(f"{d}/rendu{k}.raw", "rb").read()), (k % len(VUES) * W, k // len(VUES) * H))
                o.save(sys.argv[2])
        print(sys.argv[2])
