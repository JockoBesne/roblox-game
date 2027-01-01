"""Planche d'images d'une emote, sans capture : relit dans le journal de Studio la scène relevée (places des pièces, du corps et
des supports, imprimées par relever_emote.luau) et y ajoute les particules des deux fiches, avec les réglages posés.
Usage : python voir_emote.py MARQUE sortie.png [de-à] [hauteur tour [zoom centre_y]]   ex. RELEVE1798127850 a.png 0-14 12 20 28 4.5"""
import glob
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ICI = os.path.dirname(os.path.abspath(__file__))
BLENDER = "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"
W, H, COL = *map(int, os.environ.get("CADRE", "340x480").split("x")), int(os.environ.get("COL", 7))
# par emote : fiches, objets, maillage de chaque pièce, instants où l'emote éteint certaines couches de l'aura
SCENES = {
    "anim_emote_dragon": dict(fiches=("L2_dragon_jade", "L2_emote"), objets="Dragon", eteint={},
                              sorte=lambda n: "Corps" if n.startswith("Corps") else {"Patte1": "PatteG", "Patte2": "PatteD", "Patte3": "PatteG", "Patte4": "PatteD"}.get(n, n)),
    "anim_emote_eclipse": dict(fiches=("M1_eclipse", "M1_emote"), objets="Eclipse", eteint={n: (.15, 12.6) for n in ("Lune", "Rayons", "Diamant", "Foudre", "SolFendu")}, sorte=lambda n: n.rstrip("0123456789")),
    "anim_emote_marionnettiste": dict(fiches=("L3_marionnettiste", "L3_emote"), objets="Marionnettiste", eteint={n: (.10, 14.5) for n in ("CercleBord", "CercleCoeur")}, contour="ff3a96",
                                      sorte=lambda n: n if n.startswith("Paume") else "Phalange" + n[-1]),
    "anim_emote_gardien": dict(fiches=("L4_gardien", "L4_emote"), objets="Gardien", eteint={n: (.50, 14.4) for n in ("CercleBord", "CercleCoeur")}, contour="ff3a96", encre=.92,
                               sorte=lambda n: n if n.startswith("Epee") else ("Torse Tete PecD PecG DosD DosG EpauleD EpauleG BrasD AvantD PoingD BrasG AvantG PoingG".split() + ["Pan"] * 10)[int(n[5:]) - 1]),
    "anim_emote_spectre": dict(fiches=("L5_samourai", "L5_emote"), objets="Spectre", contour="faf4ff", tout=True, sorte=lambda n: n.removesuffix("J"),
                               eteint={n: (.60, 16.2) for n in ("FlammeDos", "FlammeEpaule", "FlammePoing", "CercleBord", "CercleCoeur", "Fumee", "Lisere", "Foudre")} | {"Regard": (.95, 15.95)}
                               | {n: (.60, 2.0) for n in ("Nappe", "FlammePied", "TempeteEclat", "TempeteBrume", "Braises")}),
}

def calcul(d, k, haut, tour, zoom, milieu):
    import numpy as np
    sys.path.insert(0, ICI)
    from dragon import lire
    k, zoom, milieu = int(k), float(zoom), float(milieu)
    data = json.load(open(f"{d}/releve.json"))
    vue, suite, S = data["vues"][k], data["suite"], SCENES[data["emote"]]
    T = vue["e"]
    th, a = np.radians(float(haut)), np.radians(float(tour))
    s, c, ct, st = np.sin(th), np.cos(th), np.cos(a), np.sin(a)
    # caméra : x à droite, y en haut, p = distance (tour 0 : de face, l'avant du personnage est vers -z)
    def vue_de(P):
        x, z = P[..., 0] * -ct + P[..., 2] * st, P[..., 2] * ct + P[..., 0] * st
        return x, P[..., 1] * c + z * s, -P[..., 1] * s + z * c
    hx = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
    CY = milieu * c
    sx, sy = lambda x: x * zoom + W / 2, lambda y: H / 2 - (y - CY) * zoom
    u, v = np.meshgrid((np.arange(W) - W / 2) / zoom, (H / 2 - np.arange(H)) / zoom + CY)
    zs = (v + 3 * c) / s
    sol = zs < 14
    prof = np.where(sol, 3 * s + zs * c, 99.)
    im = np.where(sol[..., None], hx("3f4d78"), hx("262e48")).astype(np.float32)
    R = np.random.default_rng(3)
    jour = np.array([-.35, .8, -.48]) / np.linalg.norm([-.35, .8, -.48])
    def points(P, K):
        x, y, p = vue_de(P)
        i, j = np.round(sx(x)).astype(int), np.round(sy(y)).astype(int)
        q = np.nonzero((i >= 0) & (i < W) & (j >= 0) & (j < H))[0]
        q = q[p[q] < prof[j[q], i[q]]]
        q = q[np.argsort(-p[q])]
        im[j[q], i[q]], prof[j[q], i[q]] = K[q], p[q]
    mat = lambda q: (np.array(q[:3]), np.array(q[3:]).reshape(3, 3))
    peau = np.fromfile(f"{d}/peau.raw", np.uint8).reshape(-1, 1024, 3) / 255.
    peau = peau.reshape(-1, 8, 128, 8, 3).mean((1, 3)).repeat(8, 0).repeat(8, 1)  # vue de loin : sans moyenne, les traits fins mouchettent
    lueur = np.fromfile(f"{d}/lueur.raw", np.uint8).reshape(-1, 1024) / 255.
    for nom, (cf, t) in vue["corps"].items():
        p, M = mat(cf)
        n = int(max(t) * zoom * 1.7) + 2
        g = np.linspace(-.5, .5, n)
        A, B = (q.ravel() for q in np.meshgrid(g, g))
        for axe in range(3):
            for cote in (-.5, .5):
                q = np.empty((n * n, 3))
                q[:, axe], q[:, (axe + 1) % 3], q[:, (axe + 2) % 3] = cote, A, B
                no = M[:, axe] * cote * 2
                points(q * t @ M.T + p, np.broadcast_to((hx(vue["style"]) if vue.get("style") else hx("aab3c8") * (.55 + .5 * max(0, no @ jour))), (n * n, 3)))
    for q in vue.get("fils") or ():  # fils de lumière (Beam) : départ, milieu, arrivée, largeur
        A, B, C, l = np.array(q[:3]), np.array(q[3:6]), np.array(q[6:9]), q[9]
        w = np.linspace(0, 1, 900)[:, None]
        ligne = A * (1 - w) ** 2 + (2 * B - (A + C) / 2) * 2 * w * (1 - w) + C * w ** 2
        for dx in np.linspace(-l / 5, l / 5, 1 + round(l * zoom / 2)):
            points(ligne + np.array([-ct, 0, st]) * dx, np.broadcast_to(hx("ff8cc4") if abs(dx) > l / 9 else hx("ffe2f1"), (900, 3)))
    contour = np.zeros((H, W), bool)
    if vue.get("style"):  # contour d'un Highlight, tracé à la fin par-dessus les effets
        m = np.isin(im @ [1, 256, 65536], [hx(vue["style"]) @ [1, 256, 65536]])
        gros = m.copy()
        for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            gros |= np.roll(m, (dy, dx), (0, 1))
        contour = gros & ~m
    for nom, (cf, t) in dict(vue["pieces"]).items():  # aucune pièce visible : liste vide
        p, M = mat(cf)
        if nom == "Perle":
            b = R.normal(size=(4000, 3))
            b /= np.linalg.norm(b, axis=1, keepdims=True)
            points(p + b * t[0] / 2, np.broadcast_to(hx("ffa070"), (4000, 3)))
            continue
        ve, tr = lire(f"{ICI}/objets/{S['objets']}{S['sorte'](nom)}.mesh")
        tr = tr[ve[tr[:, 0], 6] < S.get("encre", 9)]  # le trait d'encre est une coque retournée : invisible de face
        t = np.array(t)
        q = ve[:, :3] * t
        A, B, C = (q[tr[:, i]] for i in range(3))
        n = np.maximum(1, np.linalg.norm(np.cross(B - A, C - A), axis=1) / 2 * (zoom * 1.35) ** 2).astype(int)
        i = np.repeat(np.arange(len(tr)), n)
        a1, b1 = R.random(i.size), R.random(i.size)
        g = a1 + b1 > 1
        a1[g], b1[g] = 1 - a1[g], 1 - b1[g]
        w = np.stack([1 - a1 - b1, a1, b1], 1)
        mix = lambda col: sum(w[:, [j]] * col[tr[i, j]] for j in range(3))
        no, uv = mix(ve[:, 3:6] / t) @ M.T, mix(ve[:, 6:8])
        no /= np.linalg.norm(no, axis=1, keepdims=True) + 1e-9
        y, x = (np.clip(uv[:, 1], 0, .999) * len(peau)).astype(int), (np.clip(uv[:, 0], 0, .999) * 1024).astype(int)
        if S.get("tout") and vue.get("style"):  # Highlight sur les objets aussi
            points(mix(q) @ M.T + p, np.broadcast_to(hx(vue["style"]), (len(i), 3)))
            continue
        points(mix(q) @ M.T + p, np.clip(peau[y, x] * (.42 + .62 * np.clip(no @ jour, 0, 1) + 1.15 * lueur[y, x])[:, None], 0, 1))

    instant = lambda e: suite[max(0, min(len(suite) - 1, round((e + 1.5) * 30) - 1))]
    support = lambda nom, e: mat(instant(e)[nom])
    it = lambda cl, t, j=1: np.interp(t, [q[0] for q in cl], [q[j] if len(q) > j else 0 for q in cl])
    images, P = {}, []
    R = np.random.default_rng(5)
    for fiche in S["fiches"]:
        for L in json.load(open(f"{ICI}/fiches/{fiche}.json", encoding="utf-8"))["couches"]:
            if L["img"] not in images:
                images[L["img"]] = np.fromfile(f"{d}/{L['img']}.raw", np.uint8).reshape(1024, 1024, 4).astype(np.float32) / 255
            vmax = L["vie"][1]
            e0, e1 = S["eteint"].get(L["nom"], (99, 99)) if fiche == S["fiches"][0] else (99, 99)
            for pt in L["points"]:
                nes = []
                if "quand" in L:
                    for t0, n in L["quand"].get("salves", []):
                        nes += [t0] * n if 0 <= T - t0 < vmax else []
                    for t0, t1 in L["quand"].get("marches", []):
                        nes += [q for q in np.arange(t0 + R.random() / L["rate"], t1, 1 / L["rate"]) if 0 <= T - q < vmax]
                elif L["rate"]:
                    nes = list(np.arange(T - vmax + R.random() / L["rate"], T, 1 / L["rate"]))
                pt = np.array(pt, float)
                if e0 <= T < e1:
                    nes = []
                elif T >= e1:
                    nes = [e1] + [q for q in nes if q > e1]
                for ne in nes:
                    vie, rot, rs, vit = (R.uniform(*L.get(n, z)) for n, z in (("vie", (1, 1)), ("rot", (0, 0)), ("rs", (0, 0)), ("vit", (0, 0))))
                    env, q = R.uniform(-1, 1), R.integers(max(1, L.get("grille", 1) ** 2))
                    age = T - ne
                    t = age / vie
                    if t >= 1:
                        continue
                    nom = L.get("sur") or L.get("porte") or ("Torse" if pt[1] >= -1.3 else None)
                    sp, sR = support(nom, ne if L.get("libre") else T) if nom else (np.zeros(3), np.eye(3))
                    if L.get("porte"):
                        sR = np.eye(3)
                        if instant(ne)[L["porte"]][1] < -3.2 or (L["porte"] == "Queue" and .8 < ne < 5):
                            continue
                    loc = pt - (0, .44, 0) if nom == "Torse" else pt
                    a1, a2 = R.uniform(0, 2 * np.pi), np.radians(L.get("etal", 0)) * np.sqrt(R.random())
                    di = np.array([np.sin(a2) * np.cos(a1), np.cos(a2), np.sin(a2) * np.sin(a1)])
                    if L.get("vers") == "Front":
                        di = np.array([di[0], di[2], -di[1]])
                    dr = L.get("drag", 0) * np.log(2)
                    dist = vit * ((1 - np.exp(-dr * age)) / dr if dr else age)
                    pos = sp + sR @ (loc + di * dist) + np.array([0, L.get("acc", 0) * age * age / 2, 0])
                    x, y, p = vue_de(pos)
                    pose = L.get("pose", "cam")
                    if L.get("ips"):
                        q = int(age * L["ips"]) % L["grille"] ** 2
                    elif L.get("grille") and not L.get("hasard"):
                        q = min(L["grille"] ** 2 - 1, int(t * L["grille"] ** 2))
                    P.append((90 - pos[1] if pose == "sol" else p - L["z"], L, t, q, np.radians(rot + rs * age), pos, max(0, it(L["taille"], t) + env * it(L["taille"], t, 2))))
    for _, L, t, q, rot, pos, ta in sorted(P, key=lambda e: -e[0]):
        if ta < .03:
            continue
        x, y, p = vue_de(pos)
        pose, y0 = L.get("pose", "cam"), pos[1]
        zc = pos[2] * ct + pos[0] * st
        if pose == "sol":
            zz = (v - y0 * c) / s
            pp, b = -y0 * s + zz * c - L["z"], zz - zc
        elif pose == "debout":
            yy = (v - zc * s) / c
            pp, b = -yy * s + zc * c - L["z"], yy - y0
        else:
            pp, b = np.full_like(u, p - L["z"]), v - y
        a = u - x
        a, b = (a * np.cos(rot) - b * np.sin(rot)) / ta, (a * np.sin(rot) + b * np.cos(rot)) / ta
        m = (abs(a) < .99) & (abs(b) < .99) & (pp < prof - 1e-3)
        g = L.get("grille", 1)
        n = 1024 // g
        tx = images[L["img"]][np.clip(((1 - b) * n / 2).astype(int), 0, n - 1) + q // g * n, np.clip(((a + 1) * n / 2).astype(int), 0, n - 1) + q % g * n]
        al = (tx[..., 3] * (1 - it(L["transp"], t)) * m)[..., None]
        col = np.clip(tx[..., :3] * (hx(L["c"][0]) + (hx(L["c"][1]) - hx(L["c"][0])) * t) * L["br"], 0, 1)
        im = np.clip(im * (1 - al * (1 - L["le"])) + col * al, 0, 1)
    im[contour] = hx(S.get("contour", "ff2024"))
    (im * 255).astype(np.uint8).tofile(f"{d}/rendu{k}.raw")

def releve(marque):
    """Relit le relevé dans le journal de Studio (même méthode que lire_export.py)."""
    for log in sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*Studio*.log")), key=os.path.getmtime)[::-1][:8]:
        t = open(log, encoding="utf-8", errors="ignore").read()
        f = re.search(marque + r"FIN\|(\d+)\|(\d+)", t)
        if f:
            L = dict(re.findall(marque + r"\|(\d{4})\|(.*)", t))
            s = "".join(L[f"{i:04d}"].rstrip("\r") for i in range(1, int(f[1]) + 1))
            assert len(s) == int(f[2]), "relevé incomplet"
            return json.loads(s)
    sys.exit("relevé introuvable dans le journal")

if __name__ == "__main__":
    if sys.argv[1] == "--calcul":
        calcul(*sys.argv[2:])
    else:
        from PIL import Image, ImageDraw
        marque, sortie, bornes, haut, tour, zoom, milieu = (sys.argv[1:] + [None, None, "-2-20", "12", "20", "28", "4.5"][len(sys.argv) - 1:])[:7]
        de, a = map(float, re.fullmatch(r"(-?[\d.]+)-([\d.]+)", bornes).groups())
        with tempfile.TemporaryDirectory() as d:
            data = releve(marque)
            data["vues"] = [q for q in data["vues"] if de <= q["e"] <= a]
            S = SCENES[data["emote"]]
            json.dump(data, open(f"{d}/releve.json", "w"))
            for n in {c["img"] for f in S["fiches"] for c in json.load(open(f"{ICI}/fiches/{f}.json", encoding="utf-8"))["couches"]}:
                open(f"{d}/{n}.raw", "wb").write(Image.open(f"{ICI}/images/{n}.png").convert("RGBA").resize((1024, 1024), Image.LANCZOS).tobytes())
            for n, q, m in (("peau", "Peau", "RGB"), ("lueur", "Lueur", "L")):
                open(f"{d}/{n}.raw", "wb").write(Image.open(f"{ICI}/images/{S['objets']}{q}1.png").convert(m).tobytes())
            n = len(data["vues"])
            with ThreadPoolExecutor(6) as ex:
                list(ex.map(lambda k: subprocess.run([BLENDER, os.path.abspath(__file__), "--calcul", d, str(k), haut, tour, zoom, milieu], check=True), range(n)))
            o = Image.new("RGB", (W * min(n, COL), H * -(-n // COL)))
            for k in range(n):
                t = Image.frombytes("RGB", (W, H), open(f"{d}/rendu{k}.raw", "rb").read())
                ImageDraw.Draw(t).text((8, 6), f"{data['vues'][k]['e']:.2f} s", fill="white")
                o.paste(t, (k % COL * W, k // COL * H))
            o.save(sortie)
        print(sortie, n, "images")
