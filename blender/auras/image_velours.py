"""Fumée royale de la King's Aura : coeur noir, bords rouge braise (éclairée par derrière), fins fils d'or emportés par le même air.
Même simulation que image_brume.py (grains portés par un courant d'air), en haute définition et avec la couleur dans l'image.
Planche 2048 (4x4, cases de 512). Calcul réparti sur plusieurs processus.
Usage (python de Blender, pour numpy) : python.exe image_velours.py sortie.png [graine] [millions de grains] [réserve.raw] [royale|cendre|jade|encre|eclipse|theatre|aurore|spectre]
réserve : garde la simulation (longue) pour régler ensuite les couleurs en quelques secondes
cendre : même fumée en noir et ivoire, éclairée par la lune, pour l'aura « Lune aux corbeaux »
jade : encre noire aux crêtes de jade, pour l'aura « Dragon de jade »
encre : encre de Kraken aux crêtes violettes, pour l'aura « Appel des abysses »
eclipse : fumée d'onyx aux bords rouge sang et fils incandescents, pour l'aura « Éclipse »
theatre : velours noir aux plis prune et fils de soie rose, pour l'aura « Le Marionnettiste »
aurore : brume turquoise aux crêtes claires et veines roses, pour l'aura « Le Gardien recollé »
spectre : brume améthyste aux crêtes lilas et fils blancs, pour l'aura « Samouraï des âmes »"""
import os
import subprocess
import sys
import tempfile

ICI, C, PARTS, FILS = os.path.dirname(os.path.abspath(__file__)), 1024, 12, 18

def outils(graine, grains, part):
    """Fonctions de image_brume.py (ce fichier dessine dès qu'on le lance : on n'en prend que le début)."""
    src = open(f"{ICI}/image_brume.py", encoding="utf-8").read()
    argv, sys.argv = sys.argv, ["", "velours", "", str(graine), str(grains)]
    o = {"__name__": "brume"}
    exec(src[:src.index("\ncases = []")].replace("default_rng(99)", f"default_rng({99 + part})").replace("C, L = ", "_, L = ").replace("f32 = np.float32", f"f32 = np.float32\nC = {C}"), o)
    sys.argv = argv
    return o

def grains(dossier, graine, n, part):
    o = outils(graine, n, part)
    np, f32, tir, lisse = o["np"], o["f32"], o["tirage"], o["lisse"]
    masses = [(.44, 182, 36, .45, .15), (.14, 288, 18, .52, .11), (.22, 106, 26, .53, .11), (.08, 55, 14, .58, .07), (.12, 200, 70, .48, .22)]
    x, y = [], []
    for p, angle, ouvre, rayon, epais in masses:
        m = round(n * p)
        a, r = np.radians(angle + ouvre * tir.standard_normal(m)), rayon + epais * tir.standard_normal(m)
        x.append(r * np.cos(a)), y.append(r * np.sin(a))
    x, y = np.concatenate(x), np.concatenate(y)
    fils, tf = np.random.default_rng(graine + 50), []  # fils d'or : arcs très fins posés dans la fumée
    m = n // 12
    for k in range(FILS):
        a0, long, r0, pente = fils.uniform(95, 265), fils.uniform(50, 120), fils.uniform(.28, .66), fils.uniform(-.12, .12)
        t = tir.random(m // FILS) - .5
        a, r = np.radians(a0 + long * t), r0 + pente * t + .0022 * tir.standard_normal(t.size)
        tf.append(np.stack([r * np.cos(a), r * np.sin(a), np.cos(np.pi * t) ** 1.5 * fils.uniform(.5, 1)]))
    tf = np.concatenate(tf, 1)
    nx = x.size
    x, y = np.concatenate([x, tf[0]]).astype(f32), np.concatenate([y, tf[1]]).astype(f32)
    p = .15 + o["grumeaux"](x[:nx], y[:nx], -1.1, 1.3, 4, 9, 18, 36)
    p, q = p / p.mean(), tf[2].astype(f32)
    tours = [(f, o["pente_de"](o["champ"](k, 2))) for f, k in ((.0042, 3.4), (.0024, 8), (.0014, 18), (.0007, 36))]
    pas = lambda v: tuple(c + w for c, w in zip(v, o["remous"](*v, tours, .005)))
    H = lambda a, b, w, m: np.histogram2d(b, a, bins=C, range=[[-1, 1], [-1, 1]], weights=w)[0].astype(f32) * (C * C / m)
    for _ in range(13):
        x, y = pas((x, y))
    s = []
    for _ in range(16):
        s += [H(x[:nx], y[:nx], p, nx), H(x[nx:], y[nx:], q, nx)]
        for _ in range(3):
            x, y = pas((x, y))
    np.stack(s).tofile(f"{dossier}/{part}.raw")

def main():
    from concurrent.futures import ThreadPoolExecutor
    sortie, graine, mil = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "3", float(sys.argv[3]) if len(sys.argv) > 3 else 5
    reserve, etapes = (sys.argv + [""] * 2)[4], range(16)
    jade = sys.argv[5:] == ["jade"]
    encre = sys.argv[5:] == ["encre"]
    eclipse = sys.argv[5:] == ["eclipse"]
    theatre = sys.argv[5:] == ["theatre"]
    aurore = sys.argv[5:] == ["aurore"]
    spectre = sys.argv[5:] == ["spectre"]
    cendre = jade or encre or eclipse or theatre or aurore or spectre or sys.argv[5:] == ["cendre"]  # même éclairage que la cendre
    o = outils(int(graine), 1000, 0)
    np = o["np"]
    if reserve and os.path.exists(reserve):
        D = np.fromfile(reserve, np.float32).reshape(16, 2, C, C)
    else:
        with tempfile.TemporaryDirectory() as d:
            jobs = [subprocess.Popen([sys.executable, __file__, "--part", d, graine, str(int(mil * 1e6 / PARTS)), str(k)]) for k in range(PARTS)]
            assert not any([j.wait() for j in jobs])
            D = sum(np.fromfile(f"{d}/{k}.raw", np.float32) for k in range(PARTS)).reshape(16, 2, C, C) / PARTS
        if reserve:
            D.tofile(reserve)
    flou, lisse, bord = o["flou"], o["lisse"], o["bord"]
    rampe = lambda v, pts: np.stack([np.interp(v, [q[0] for q in pts], [q[1][c] / 255 for q in pts]) for c in range(3)], -1)
    FUMEE = [(0, (255, 34, 48)), (.25, (214, 16, 36)), (.5, (132, 8, 24)), (.76, (48, 4, 12)), (1, (16, 2, 6))]  # mince -> épais
    OR = [(0, (196, 96, 14)), (.35, (250, 168, 40)), (.75, (255, 214, 112)), (1, (255, 248, 218))]
    if cendre:
        FUMEE = [(0, (128, 122, 122)), (.12, (78, 74, 80)), (.30, (32, 30, 38)), (.55, (12, 11, 16)), (1, (3, 3, 6))]
        OR = [(0, (150, 142, 138)), (.4, (214, 204, 186)), (1, (255, 250, 236))]
    if jade:
        FUMEE = [(0, (34, 128, 104)), (.12, (14, 74, 62)), (.30, (5, 34, 32)), (.55, (2, 13, 15)), (1, (0, 4, 6))]
        OR = [(0, (24, 140, 104)), (.4, (86, 226, 172)), (1, (214, 255, 236))]
    if encre:
        FUMEE = [(0, (92, 40, 168)), (.12, (54, 20, 108)), (.30, (22, 9, 52)), (.55, (9, 4, 24)), (1, (3, 1, 9))]
        OR = [(0, (128, 40, 196)), (.4, (206, 92, 246)), (1, (252, 214, 255))]
    if eclipse:
        FUMEE = [(0, (150, 12, 20)), (.12, (78, 5, 13)), (.30, (24, 3, 8)), (.55, (9, 2, 5)), (1, (2, 1, 3))]
        OR = [(0, (190, 14, 20)), (.4, (255, 48, 40)), (1, (255, 206, 176))]
    if theatre:
        FUMEE = [(0, (112, 34, 84)), (.12, (56, 16, 46)), (.30, (20, 7, 20)), (.55, (8, 3, 9)), (1, (2, 1, 3))]
        OR = [(0, (196, 30, 110)), (.4, (255, 84, 166)), (1, (255, 220, 240))]
    if aurore:
        FUMEE = [(0, (178, 255, 246)), (.12, (132, 244, 236)), (.30, (88, 226, 228)), (.55, (52, 198, 212)), (1, (30, 156, 186))]
        OR = [(0, (226, 70, 160)), (.4, (255, 132, 200)), (1, (255, 226, 244))]
    if spectre:
        FUMEE = [(0, (150, 108, 255)), (.12, (112, 66, 238)), (.30, (70, 32, 178)), (.55, (36, 14, 108)), (1, (16, 5, 56))]
        OR = [(0, (138, 96, 255)), (.4, (204, 180, 255)), (1, (250, 246, 255))]
    crete = np.array([206, 184, 255] if spectre else [214, 255, 250] if aurore else [255, 44, 46] if eclipse else [214, 96, 168] if theatre else [92, 232, 182] if jade else [158, 96, 255] if encre else [236, 226, 204]) / 255
    fin = 1.1 if aurore else .6 if eclipse else .55 if theatre else .5 if jade or encre else .35 if cendre else 1  # fils : discrets dans la cendre

    def case(n):
        f, g = D[n]
        d = .46 * flou(f, 24) + .32 * flou(f, 8) + .22 * flou(f, 2.6)
        al = .92 * (1 - np.exp(-(.52 if cendre else .34) * np.clip(d - .10, 0, None)))
        # un peu de relief, doux : la lumière vient d'en haut à gauche
        gy, gx = np.gradient(np.log1p(.6 * flou(f, 14) + .4 * flou(f, 5)))
        relief = np.clip((.6 * gx + .8 * gy) * 22, -1, 1)
        col = rampe(np.clip(al / .92 - .10 * relief, 0, 1), FUMEE) * (1 + .28 * relief)[..., None]
        if cendre:  # la lune éclaire les crêtes et les bords de la fumée
            lune = .58 * np.clip(relief * 1.25 - .16, 0, 1) ** 1.2 * lisse(.03, .30, al) * (1 - .45 * lisse(.6, .92, al))
            col = col * (1 - lune[..., None]) + crete * lune[..., None]
            al = np.maximum(al, lune * .62)
        fil = 1 - np.exp(-fin * (.20 * flou(g, 1.7) + .14 * flou(g, 3.4)))
        lueur = .55 * fin * (1 - np.exp(-.24 * flou(g, 12)))
        a = 1 - (1 - al) * (1 - lueur * .6) * (1 - fil)
        col = col * (1 - lueur[..., None]) + rampe(lueur * .5, OR) * lueur[..., None]
        col = np.clip(col * (1 - fil[..., None]) + rampe(fil, OR) * fil[..., None], 0, 1)
        a = a * bord
        im = np.concatenate([col * a[..., None], a[..., None]], -1).reshape(512, 2, 512, 2, 4).mean((1, 3))
        im[..., :3] /= np.maximum(im[..., 3:], 1e-3)
        assert max(im[:3, :, 3].max(), im[-3:, :, 3].max(), im[:, :3, 3].max(), im[:, -3:, 3].max()) < .02, "débordement"
        return im, f"{n + 1} couverture {(im[..., 3] > .1).mean():.2f} opacite {im[..., 3].max():.2f} or {(fil > .3).mean():.3f}"

    cote = 4 if len(etapes) > 4 else 2
    feuille = np.zeros((cote * 512, cote * 512, 4))
    with ThreadPoolExecutor(8) as ex:
        for k, (im, note) in enumerate(ex.map(case, etapes)):
            feuille[k // cote * 512:k // cote * 512 + 512, k % cote * 512:k % cote * 512 + 512] = im
            if k % 5 == 0:
                print(note)
    f = np.round(np.clip(feuille, 0, 1) * 255).astype(np.uint8)
    f[f[..., 3] == 0] = (84, 44, 190, 0) if spectre else (90, 220, 220, 0) if aurore else (70, 5, 12, 0) if eclipse else (72, 20, 54, 0) if theatre else (20, 60, 52, 0) if jade else (48, 20, 92, 0) if encre else (60, 56, 60, 0) if cendre else (60, 6, 16, 0)
    src = open(f"{ICI}/image_brume.py", encoding="utf-8").read()
    exec(src[src.index("def png("):src.index("\nim = ")].replace("1024, 1024", f"{cote * 512}, {cote * 512}").replace("lignes, 9", "lignes, 5"), o)
    o["png"](sortie, f)

if sys.argv[1] == "--part":
    grains(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]))
else:
    main()
