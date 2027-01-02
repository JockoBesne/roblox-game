# Trophée Treasure Hunter (#209), liste 3 « les intrus » choisie par Gwendal : chaque arène cache un objet venu d'une autre.
#   Glaive (Colisée) -> Stade ; Enceinte moussue (Néon) -> Forêt ; Lanterne (Forêt) -> Néon ;
#   ChauveSouris endormie, tête en bas (Inferno) -> Colisée ; Coupe noircie (Stade) -> Inferno.
# Lancer avec l'atelier du skill modelisation-3d :
#   blender -b -P <skill>/scripts/atelier.py -- blender/tresors.py <dossier> [--fbx]
from formes import *
from objets import lerp

COULEURS = {
    "Steel": "AEB7C1", "Edge": "E4E9EE", "Bronze": "B07A35", "Hilt": "4A2C1A", "Red": "A3202B",
    "Cabinet": "1B1D26", "Cone": "2E3240", "Chrome": "8791A3", "Glow": "00E5FF*", "Moss": "4F6E2C",
    "Root": "5A4330", "Bark": "4B3626", "Lamp": "FFC24A*", "Leaf": "4F7D3A",
    "Fur": "2B1C22", "Wing": "6B2433", "Claw": "D9C7A2", "Eye": "FF6A1A*",
    "Gold": "A97B2B", "Soot": "211C1B", "Lava": "FF5A14*",
}


def glaive(p):
    """Pointe en bas, comme pendu au mur : lame large à gorge, garde ailée, ruban rouge déchiré."""
    # (hauteur, demi-largeur) de la pointe à la garde
    prof = [(0, 0.0), (0.22, 0.13), (0.5, 0.235), (0.8, 0.25), (1.4, 0.215), (2.0, 0.225), (2.5, 0.265)]
    outline = [(-w, z) for z, w in prof[1:]] + [(w, z) for z, w in reversed(prof[1:])] + [(0, 0)]
    slab(p("Edge"), outline, 0.045)
    # corps de la lame : losange épais, laisse voir le tranchant clair ; arête centrale
    rings = [[(x * w * 0.72, y * min(0.13, w * 0.62), z) for x, y in ((-1, 0.15), (-0.24, 1), (0.24, 1), (1, 0.15), (1, -0.15), (0.24, -1), (-0.24, -1), (-1, -0.15))]
             for z, w in [(0.1, 0.004), *prof[1:]]]
    loft(p("Steel"), rings)
    for s in (-1, 1):  # filet de bronze dans la gorge
        slab(p("Bronze"), [(0, 0.75), (0.05, 0.95), (0.05, 2.52), (-0.05, 2.52), (-0.05, 0.95)], 0.03, T((0, s * 0.13, 0)))
    bronze = p("Bronze")
    # garde : deux ailes d'aigle étagées
    box(bronze, (0, 0, 2.55), (0.72, 0.26, 0.16))
    for s in (-1, 1):
        for k, (u, v, r) in enumerate(((0.74, 2.42, 0.085), (0.66, 2.55, 0.08), (0.56, 2.68, 0.07))):
            tine(bronze, (s * 0.16, 0, 2.58 + 0.03 * k), (s * u * 0.68, 0, v + 0.08), (s * u, 0, v - 0.06), r0=r + 0.03, r1=0.02, segs=6)
    lathe(bronze, [(2.6, 0), (2.6, 0.17), (2.7, 0.14), (2.7, 0)], segs=12)
    grip = [(2.66, 0)]
    for k in range(5):
        z = 2.68 + 0.145 * k
        grip += [(z, 0.095), (z + 0.045, 0.125), (z + 0.1, 0.125)]
    lathe(p("Hilt"), [*grip, (3.42, 0.095), (3.42, 0)], segs=10)
    lathe(bronze, [(3.38, 0), (3.38, 0.14), (3.45, 0.14), (3.5, 0.1), (3.56, 0.18), (3.68, 0.215), (3.8, 0.17), (3.86, 0.07), (3.95, 0.055), (3.97, 0)], segs=14)
    ball(p("Red"), (0, -0.2, 3.68), (0.085, 0.045, 0.085), segs=10, rings=6)  # pierre du pommeau
    # ruban noué au bas de la poignée, deux pans effilochés
    red = p("Red")
    band(red, 0.135, 0.135, 0.09, T((0, 0, 2.76)), 12, 5)
    ball(red, (0.13, -0.09, 2.76), (0.09, 0.08, 0.085), segs=8, rings=5)
    for (dx, l, y) in ((0.42, 1.15, -0.15), (-0.12, 0.85, -0.21)):
        rows = []
        for i in range(9):
            u = i / 8
            x, z = 0.13 + dx * u + 0.05 * math.sin(7 * u), 2.76 - l * u
            w, yy = 0.055 + 0.075 * u, y - 0.05 * math.sin(6 * u)
            cut = 0.13 if i == 8 else 0
            rows.append([(x - w, yy, z), (x, yy, z + cut), (x + w, yy, z), (x + w, yy + 0.035, z), (x, yy + 0.035, z + cut), (x - w, yy + 0.035, z)])
        loft(red, rows)


def enceinte(p):
    """Poste portable de Néon que la Forêt a pris dans ses racines ; il marche encore."""
    body, face, chrome, glow = p("Cabinet"), p("Cone"), p("Chrome"), p("Glow")

    def cadre(w, h, c):
        return [(-w + c, -h), (w - c, -h), (w, -h + c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c), (-w, -h + c)]

    mid = T((0, 0, 0.85))
    loft(body, [[(x * k, y, z * k) for x, z in cadre(1.6, 0.8, 0.22)] for y, k in ((-0.42, 0.95), (-0.34, 1), (0.34, 1), (0.42, 0.95))], mid)
    slab(chrome, cadre(1.46, 0.68, 0.18), 0.06, mid @ T((0, -0.42, 0)))
    slab(face, cadre(1.42, 0.64, 0.17), 0.08, mid @ T((0, -0.43, 0)))
    for s in (-1, 1):  # deux haut-parleurs en relief, membrane creuse
        m = T((s * 0.9, -0.46, 0.83)) @ rot("X", 90)
        lathe(chrome, [(-0.02, 0.56), (0.07, 0.55), (0.09, 0.47), (-0.02, 0.45)], m, 20)
        lathe(glow, [(-0.01, 0.46), (0.06, 0.46), (0.06, 0.405), (-0.01, 0.405)], m, 20)
        lathe(body, [(0.05, 0.41), (0.035, 0.34), (0.012, 0.17), (0.05, 0.13), (0.075, 0.06), (0.08, 0)], m, 16)
    # au milieu : cassette, égaliseur, touches
    slab(chrome, cadre(0.29, 0.2, 0.05), 0.05, T((0, -0.485, 1.0)))
    slab(body, cadre(0.25, 0.16, 0.04), 0.05, T((0, -0.5, 1.0)))
    for s in (-1, 1):
        rod(chrome, (s * 0.11, -0.5, 1.0), (s * 0.11, -0.55, 1.0), 0.065, 0.065, 8)
    for i, h in enumerate((0.1, 0.2, 0.3, 0.17, 0.25)):
        box(glow, (-0.2 + 0.1 * i, -0.48, 0.36 + h / 2), (0.065, 0.04, h))
    for i in range(4):
        box(chrome, (0.42 + 0.2 * i, -0.12, 1.68), (0.14, 0.2, 0.1))
    # poignée et antenne tordue
    tube(chrome, smooth([(-1.25, 0.08, 1.5), (-1.22, 0.08, 1.95), (-0.95, 0.08, 2.12), (0.95, 0.08, 2.12), (1.22, 0.08, 1.95), (1.25, 0.08, 1.5)], 2), 0.075, 0.075, 6)
    tube(chrome, [(1.1, 0.3, 1.55), (1.3, 0.3, 2.25), (1.36, 0.3, 2.45), (1.72, 0.28, 2.7)], 0.04, 0.025, 5)
    ball(chrome, (1.72, 0.28, 2.7), 0.055, segs=6, rings=4)
    # racines : elles passent par-dessus et se referment comme des doigts
    for pts, r0, r1 in (
        ([(1.75, 0.95, 0.02), (1.35, 0.66, 0.7), (1.1, 0.5, 1.5), (0.98, 0.1, 1.76), (1.05, -0.44, 1.62), (1.3, -0.6, 1.1), (1.42, -0.6, 0.55), (1.66, -0.75, 0.03)], 0.19, 0.075),
        ([(1.0, 0.1, 1.74), (0.6, -0.36, 1.72), (0.42, -0.58, 1.42), (0.4, -0.6, 1.1), (0.31, -0.58, 0.82)], 0.12, 0.03),
        ([(-1.2, 1.0, 0.02), (-1.4, 0.62, 0.7), (-1.42, 0.48, 1.4), (-1.42, 0.05, 1.66), (-1.44, -0.42, 1.42), (-1.5, -0.58, 0.95), (-1.42, -0.6, 0.5)], 0.15, 0.035),
        ([(2.0, -0.35, 0.03), (1.45, -0.62, 0.14), (0.7, -0.6, 0.22), (0.0, -0.62, 0.12), (-0.7, -0.6, 0.24), (-1.35, -0.64, 0.12), (-1.95, -0.85, 0.02)], 0.17, 0.05),
    ):
        path = smooth(pts, 3)
        rads = [(r0 + (r1 - r0) * i / (len(path) - 1)) * min(1, 0.3 + 0.35 * i) for i in range(len(path))]  # les deux bouts en pointe
        tube(p("Root"), path, 0, 0, 7, rads=rads)
    # mousse : seulement là où elle prend, au creux des racines
    with peau(p, "Moss", 620, voxel=0.04) as bm:
        for x, y, z, a, b, c in ((1.2, 0.1, 1.68, 0.36, 0.42, 0.14), (0.82, 0.25, 1.66, 0.3, 0.26, 0.12), (1.52, 0.0, 1.45, 0.17, 0.4, 0.28), (-1.36, 0.16, 1.64, 0.27, 0.34, 0.12),
                                 (1.5, -0.6, 0.1, 0.4, 0.24, 0.16), (-1.45, -0.6, 0.08, 0.36, 0.24, 0.14), (-1.15, -0.62, 0.1, 0.2, 0.16, 0.1)):
            ball(bm, (x, y, z), (a, b, c), segs=10, rings=6)


def lanterne(p):
    """Goutte de lumière tenue dans une cage de branches torsadées, crochet en crosse, feuilles en coiffe."""
    bark, lamp, leaf = p("Bark"), p("Lamp"), p("Leaf")
    lathe(lamp, [(0.5, 0), (0.56, 0.2), (0.78, 0.44), (1.08, 0.56), (1.4, 0.55), (1.72, 0.42), (2.02, 0.22), (2.25, 0)], segs=14)
    # (hauteur, rayon) de la cage : une goutte
    cage = [(0.05, 0.05), (0.22, 0.2), (0.5, 0.5), (0.85, 0.69), (1.2, 0.72), (1.6, 0.6), (2.0, 0.38), (2.35, 0.19), (2.7, 0.08)]
    for k in range(5):  # grosses branches dans un sens, brindilles dans l'autre
        tube(bark, [polar(72 * k + 125 * (z / 2.7), r, z) for z, r in cage], 0, 0, 6, rads=[0.06, 0.08, 0.09, 0.09, 0.085, 0.085, 0.085, 0.08, 0.07])
        tube(bark, [polar(72 * k + 30 - 95 * (z / 2.7), r * 0.95, z) for z, r in cage[1:-1]], 0.035, 0.035, 4)
    tube(bark, smooth([(0, 0, 2.5), (0.04, 0, 2.85), (-0.1, 0, 3.2), (0.03, 0, 3.55), (0.36, 0, 3.62), (0.55, 0, 3.36), (0.42, 0, 3.14), (0.27, 0, 3.24)], 3), 0.14, 0.045, 7)  # crosse
    tube(bark, smooth([(0.02, 0, 2.6), (0.13, -0.08, 2.9), (-0.02, -0.12, 3.15), (-0.14, 0.02, 3.4)], 3), 0.07, 0.02, 5)  # vrille autour
    tube(bark, smooth([(0, 0, 0.12), (0.02, 0, -0.15), (-0.08, 0, -0.38), (0.03, -0.02, -0.52), (0.1, 0, -0.42)], 2), 0.1, 0.02, 6)  # queue de racine

    def feuille(a, size, base, droop):
        """Grande feuille qui part du col et retombe, pliée le long de sa nervure."""
        rows = []
        for i in range(7):
            t = i / 6
            c = polar(a, 0.1 + size * 0.8 * t, base + 0.12 * math.sin(math.pi * min(1, t * 1.4)) - droop * t**2)
            w = size * 0.32 * math.sin(math.pi * (0.08 + 0.92 * t) ** 0.8) + 0.012
            side = polar(a + 90, 1)
            rows.append([c - side * w + V((0, 0, -0.35 * w)), c, c + side * w + V((0, 0, -0.35 * w)),
                         c + side * w + V((0, 0, -0.35 * w - 0.045)), c - V((0, 0, 0.055)), c - side * w + V((0, 0, -0.35 * w - 0.045))])
        loft(leaf, rows)

    for a, size, base, droop in ((-100, 1.05, 2.5, 0.75), (-35, 0.85, 2.56, 0.45), (20, 1.0, 2.5, 0.7), (85, 0.85, 2.55, 0.5), (145, 1.05, 2.5, 0.8), (205, 0.8, 2.56, 0.4)):
        feuille(a, size, base, droop)
    for a, r, z in ((-70, 0.86, 0.3), (175, 0.84, 1.2), (55, 0.88, 0.75)):  # graines lumineuses au bout d'une tige
        tube(bark, smooth([polar(a, 0.1, 2.5), polar(a, 0.55, 2.42), polar(a, r, 2.0), polar(a, r + 0.02, z + 0.15)], 2), 0.035, 0.022, 4)
        lathe(lamp, [(-0.14, 0), (-0.06, 0.085), (0.03, 0.075), (0.17, 0)], T(polar(a, r + 0.02, z)), 7)


def chauve_souris(p):
    """Endormie, tête en bas, drapée dans ses ailes. Dessinée tête en haut puis retournée ; les griffes finissent en haut."""
    used = {}

    def q(color, flat=False):
        return used.setdefault((color, flat), p(color, flat))

    with peau(q, "Fur", 1300, voxel=0.035) as bm:
        ball(bm, (0, 0.05, 1.5), (0.6, 0.5, 1.15))
        ball(bm, (0, -0.02, 2.35), (0.66, 0.5, 0.42))  # collerette de fourrure
        ball(bm, (0, -0.1, 2.92), (0.47, 0.45, 0.43))
        ball(bm, (0, -0.48, 2.78), (0.24, 0.24, 0.18))  # museau
        ball(bm, (0, -0.68, 2.86), (0.12, 0.08, 0.09))
        for k in range(9):  # mèches du col
            a = -170 + 20 * k
            tine(bm, polar(a, 0.4, 2.5), polar(a, 0.66, 2.35), polar(a, 0.76, 2.1), r0=0.17, r1=0.04)
        for s in (-1, 1):
            limb(bm, (s * 0.22, 0.05, 0.6), (s * 0.24, 0, 0.0), (s * 0.24, 0, -0.2), r0=0.17, r1=0.085)
            # grandes oreilles : le bord en fourrure, l'intérieur couleur d'aile
            tine(bm, (s * 0.25, -0.05, 3.15), (s * 0.44, -0.02, 3.55), (s * 0.6, 0.02, 4.0), r0=0.24, r1=0.03, segs=8)
            tine(bm, (s * 0.34, -0.03, 3.1), (s * 0.58, 0.0, 3.4), (s * 0.6, 0.02, 3.9), r0=0.22, r1=0.03, segs=8)
    for s in (-1, 1):
        ear = [(s * u, v) for u, v in ((0.27, 0.0), (0.5, 0.0), (0.58, 0.25), (0.575, 0.6), (0.42, 0.34))]
        slab(q("Wing"), ear if s > 0 else ear[::-1], 0.1, T((0, -0.21, 3.22)) @ rot("X", -17))
        # paupières closes : un croissant de braise
        tube(q("Eye"), smooth([(s * 0.1, -0.545, 2.98), (s * 0.2, -0.535, 2.93), (s * 0.31, -0.465, 3.0)], 3), 0.03, 0.03, 6, rads=[0.012, 0.03, 0.036, 0.038, 0.036, 0.03, 0.012])
        tine(q("Claw"), (s * 0.08, -0.66, 2.7), (s * 0.08, -0.69, 2.62), (s * 0.075, -0.67, 2.5), r0=0.04, r1=0.008, segs=5)  # crocs
        for j in (-1, 0, 1):  # griffes des pieds, recourbées sur leur prise
            x = s * 0.24 + 0.115 * j
            tube(q("Claw"), smooth([(x - 0.02 * j, 0.0, -0.12), (x, 0.02, -0.33), (x, -0.12, -0.47), (x, -0.27, -0.4), (x, -0.3, -0.27)], 1), 0.062, 0.012, 5)

    # ailes : deux capes autour du corps, bord festonné entre les doigts
    prof = [(0.0, 0.34), (0.35, 0.5), (0.8, 0.66), (1.4, 0.82), (1.9, 0.9), (2.25, 0.88), (2.5, 0.72)]

    def cape(s, u, z, out=0.0):
        """u : 0 dans le dos, 1 devant ; l'ouverture s'élargit vers les épaules."""
        front = -90 + 7 + 26 * max(0.0, (z - 0.9) / 1.6)
        a = 92 + (front - 92) * u
        r = lerp(prof, z) + out
        x = r * math.cos(math.radians(a))
        return V((s * x, r * math.sin(math.radians(a)) * 0.92, z))

    cols, rows = 16, 6
    for s in (-1, 1):
        rings = []
        for i in range(cols + 1):
            u = i / cols
            low = 0.02 + 0.34 * abs(math.sin(math.pi * 4 * u))  # quatre festons
            zs = [low + (2.5 - low) * k / rows for k in range(rows + 1)]
            puff = 0.055 * abs(math.sin(math.pi * 4 * u))  # la peau se creuse entre les doigts
            rings.append([cape(s, u, z, -puff) for z in zs] + [cape(s, u, z, -puff - 0.07) for z in reversed(zs)])
        loft(q("Wing"), rings)
        for k in range(1, 5):  # doigts : partent du poignet et s'écartent vers les pointes
            tube(q("Fur"), [cape(s, k / 4 + (0.8 - k / 4) * 0.55 * t**2, 0.0 + 2.42 * t, -0.02) for t in (j / 7 for j in range(8))], 0.028, 0.06, 5)
        tube(q("Fur"), [cape(s, u, 2.47, 0.02) for u in (0.12, 0.3, 0.5, 0.7, 0.86, 1.0)], 0.1, 0.085, 6)  # avant-bras
        w = cape(s, 1.0, 2.47, 0.03)
        ball(q("Fur"), w, 0.12, segs=8, rings=6)
        tine(q("Claw"), w, w + V((s * 0.02, -0.16, 0.14)), w + V((-s * 0.06, -0.24, 0.02)), r0=0.065, r1=0.012, segs=6)  # pouce
    for bm in used.values():
        bm.transform(rot("Y", 180))


def coupe(p):
    """Coupe du Stade sortie du feu : vasque élancée et calcinée, pétales d'or, bord cassé encore rouge."""
    rng = random.Random(12)
    gold, soot, lava = p("Gold"), p("Soot"), p("Lava")
    # pied : socle rond noirci, colonne d'or à nœud
    lathe(soot, [(0, 0), (0, 0.8), (0.1, 0.84), (0.24, 0.8), (0.28, 0.68), (0.28, 0)], segs=20)
    lathe(gold, [(0.26, 0), (0.26, 0.64), (0.36, 0.62), (0.46, 0.4), (0.66, 0.2), (0.86, 0.15), (0.92, 0.26), (1.02, 0.29), (1.12, 0.26), (1.18, 0.15), (1.34, 0.2), (1.42, 0.3), (1.42, 0)], segs=16)
    prof = [(1.36, 0.16), (1.5, 0.42), (1.75, 0.68), (2.1, 0.86), (2.45, 0.9), (2.8, 0.82), (3.1, 0.71), (3.4, 0.7), (3.7, 0.8), (3.95, 0.98)]
    n, hole, wide = 42, -52, 44  # cassure : milieu et demi-largeur en degrés
    teeth = [rng.uniform(-0.11, 0.11) for _ in range(n)]

    def top(k):
        a = 360 * (k % n) / n
        d = abs((a - hole + 180) % 360 - 180)
        return 3.95 if d > wide else 3.95 - 0.95 * (1 - (d / wide) ** 2) ** 0.7 + teeth[k % n]

    rings = []
    for inside in (0, 1):
        for t in ((1, 0.8, 0.6, 0.45, 0) if inside else (0, 0.06, 0.16, 0.3, 0.44, 0.58, 0.7, 0.8, 0.9, 1)):
            ring = []
            for k in range(n):
                z = 1.36 + (top(k) - 1.36) * t
                z = max(z, 1.46) if inside else z
                flute = 0.022 * math.cos(math.radians(360 * k / n) * 12) * (1 if z > 2.7 else 0)
                ring.append(polar(360 * k / n, max(0.02, lerp(prof, z) + flute - 0.075 * inside), z))
            rings.append(ring)
    loft(soot, rings)
    for k in range(12):  # pétales d'or autour du ventre
        rows = []
        for i in range(6):
            t = i / 5
            z = 1.44 + (2.62 - 0.16 * (k % 2) - 1.44) * t
            half, r = 11.5 * (1 - t**2.6) + 0.5, lerp(prof, z)
            arc = (-1, 0, 1)
            rows.append([polar(30 * k + half * j, r + (0.055 if j == 0 else 0.02), z) for j in arc] + [polar(30 * k + half * j, r - 0.05, z) for j in reversed(arc)])
        loft(gold, rows)
    lip = [k for k in range(n * 2) if hole + wide + 4 <= 360 * k / n <= hole + 360 - wide - 4]
    tube(gold, [polar(360 * k / n, 0.98, 3.95) for k in lip], 0.07, 0.07, 5)  # ourlet, arrêté net à la cassure
    edge = [k for k in range(-n, n) if abs(360 * k / n - hole) <= wide + 3]
    tube(lava, [polar(360 * k / n, lerp(prof, top(k)) - 0.035, top(k)) for k in edge], 0.05, 0.05, 5)  # tranche encore rouge
    # fissures qui descendent de la cassure entre les pétales
    for a0, z1, z0 in ((-61, 2.98, 1.75), (-22, 3.25, 2.0), (140, 3.7, 2.65)):
        path, a = [], a0
        for i in range(7):
            z = z1 + (z0 - z1) * (i + (rng.uniform(-0.3, 0.3) if 0 < i < 6 else 0)) / 6
            path.append(polar(a, lerp(prof, z) + 0.035, z))
            a += rng.uniform(3, 11) * (1 if i in (0, 1, 3) else -1) * (1 if a0 % 2 else -1)
        tube(lava, path, 0.05, 0.014, 4)
    # anses : grandes volutes, l'une a perdu son haut
    full = smooth([(0.8, 0, 2.15), (1.12, 0, 2.08), (1.5, 0, 2.5), (1.62, 0, 3.1), (1.42, 0, 3.62), (1.08, 0, 3.7), (0.82, 0, 3.6)], 3)
    tube(gold, full, 0.1, 0.075, 6)
    tube(gold, smooth([(1.3, 0, 2.2), (1.42, 0, 1.95), (1.3, 0, 1.78), (1.16, 0, 1.88)], 2), 0.07, 0.025, 6)
    half = [V((-q.x, q.y, q.z)) for q in full[:11]]
    tube(gold, half, 0.1, 0.08, 6)
    tube(gold, smooth([(-1.3, 0, 2.2), (-1.42, 0, 1.95), (-1.3, 0, 1.78), (-1.16, 0, 1.88)], 2), 0.07, 0.025, 6)
    ball(lava, half[-1], (0.085, 0.085, 0.07), segs=7, rings=5)


# nom : (dessin, plus grande dimension en studs) ; un joueur fait 5,2
OBJETS = {
    "Glaive": (glaive, 3),
    "Enceinte": (enceinte, 3),
    "Lanterne": (lanterne, 3),
    "Chauvesouris": (chauve_souris, 2.4),
    "Coupe": (coupe, 3),
}
