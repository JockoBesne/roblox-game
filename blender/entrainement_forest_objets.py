# Les objets de l'arène libre Forest (#310), un par palier. Montage, couleurs, planches et export : entrainement_forest.py.
# Repère : z vers le haut, face visible vers -Y ; z = 0 : le point posé sur le dos du joueur. Le bas de chaque objet se resserre
# (racines, pointe de roche, nuage…) pour que le joueur reste visible, et chaque objet a son propre support.
from formes import *  # noqa: F403
from formes import I, V, T, arch, ball, band, beam, bmesh, box, disc, fin, hull, lathe, limb, loft, math, ovals, path, peau, polar, random, relief, revolve, rod, rot, slab, smooth, tine, tube, wheel  # noqa: F401
from mathutils import Matrix
from objets import lerp


def oak(p, at, length: float, turn: float, lift: float = 0.35, w: float = 0.3):
    """Feuille de chêne : bords en lobes, nervure en relief."""
    m = T(at) @ rot("Z", turn)
    spine = [(length * t, 0, lift * length * math.sin(2.4 * t)) for t in (i / 12 for i in range(13))]
    half = [length * w * (0.2 + math.sin(math.pi * min(1, 0.08 + t * 0.92) ** 1.25)) * (1 if i % 2 else 0.66) for i, t in enumerate(i / 12 for i in range(13))]
    half[0] = half[-1] = 0.01
    fin(p("Leaf"), spine, half, (0, 1, 0), 0.03 * length, m)
    tube(p("Bark"), [m @ (V(q) + V((0, 0, 0.022 * length))) for q in spine[::3]], 0.03 * length, 0.008 * length, 4)


def gland(p):  # gland de chêne, pointe en bas : cupule d'écailles, deux feuilles
    nut = [(0, 0), (0.02, 0.06), (0.1, 0.1), (0.22, 0.3), (0.48, 0.52), (0.82, 0.62), (1.12, 0.6), (1.14, 0)]
    lathe(p("Nut"), nut, segs=20)
    for i in range(9):  # veines du bois
        a = 40 * i + 12
        tube(p("Vein"), [polar(a, r + 0.004, z) for z, r in ((0.24, 0.32), (0.48, 0.52), (0.82, 0.62), (1.05, 0.605))], 0.012, 0.02, 3)
    cap = [(1.0, 0), (0.98, 0.66), (1.06, 0.73), (1.2, 0.69), (1.36, 0.53), (1.48, 0.3), (1.54, 0.1), (1.55, 0)]
    lathe(p("Cap"), cap, segs=20)
    for z, r, n, k in ((1.04, 0.715, 16, 1.0), (1.17, 0.69, 16, 1.0), (1.29, 0.6, 14, 0.95), (1.4, 0.45, 11, 0.9), (1.48, 0.28, 7, 0.85)):  # écailles
        for i in range(n):
            a = 360 * (i + (0.5 if round(z * 100) % 2 else 0)) / n
            q = polar(a, r, z)
            d = (polar(a, 1, 0.45 + (z - 1.04) * 1.6)).normalized()
            rod(p("Scale"), q - d * 0.03, q + d * 0.055, 0.115 * k, 0.03, 4)
    tube(p("Bark"), smooth([(0, 0, 1.5), (0.03, 0, 1.68), (0.14, 0, 1.82), (0.3, 0, 1.88)]), 0.06, 0.075, 7)
    oak(p, (0.08, 0.02, 1.7), 0.95, 188, 0.34)
    oak(p, (0.16, 0.0, 1.8), 0.72, 38, 0.3)


def hibou(p):  # grand-duc perché sur une souche tordue
    with peau(p, "Bark", 620, 0.03, 1) as b:  # la souche : une racine qui se tord, plus large en haut
        limb(b, (0.02, 0, 0.05), (-0.06, 0, 0.3), (0.0, 0, 0.62), r0=0.1, r1=0.3, segs=10)
        limb(b, (0, 0, 0.6), (0.46, -0.04, 0.68), (0.78, 0.0, 0.92), r0=0.2, r1=0.07, segs=8)
        limb(b, (0, 0, 0.55), (-0.42, 0.02, 0.6), (-0.66, 0, 0.5), r0=0.2, r1=0.08, segs=8)
        limb(b, (-0.04, 0, 0.32), (-0.26, -0.06, 0.2), r0=0.1, r1=0.03, segs=6)
        ball(b, (0, 0, 0.66), (0.36, 0.32, 0.12))
    for x, z, r in ((-0.5, 0.67, 0.12), (-0.36, 0.72, 0.08), (0.66, 0.93, 0.07)):  # mousse et feuilles de la branche
        ball(p("Leaf"), (x, -0.04, z), (r, r, r * 0.5), segs=8, rings=5)
    for turn, k in ((10, 0.3), (-32, 0.24)):
        fin(p("Leaf"), [(0.76 + k * t * math.cos(math.radians(turn)), k * t * 0.5 * math.sin(math.radians(turn)) - 0.02, 0.92 + 0.12 * math.sin(2.6 * t)) for t in (0, 0.35, 0.7, 1)],
            [0.01, 0.07, 0.055, 0.004], (0, 1, 0.3), 0.015)
    with peau(p, "Feather", 1050, 0.026, 2) as b:
        ball(b, (0, 0.02, 1.2), (0.44, 0.36, 0.55))
        ball(b, (0, 0.0, 1.78), (0.41, 0.35, 0.31))
        for s in (-1, 1):
            limb(b, (s * 0.24, -0.04, 1.96), (s * 0.38, -0.06, 2.24), r0=0.13, r1=0.035, segs=7)
        limb(b, (0, 0.24, 0.95), (0, 0.42, 0.42), r0=0.2, r1=0.12, segs=8)
    front = lambda x, z: -0.36 * math.sqrt(max(0.02, 1 - (x / 0.46) ** 2 - ((z - 1.2) / 0.57) ** 2)) + 0.0  # surface du ventre
    ball(p("Cream"), (0, -0.07, 1.18), (0.33, 0.315, 0.46), segs=14, rings=9)
    for j, z in enumerate((0.86, 0.98, 1.1, 1.22, 1.34)):  # chevrons du ventre
        n = 4 if j % 2 else 3
        for i in range(n):
            x = (i - (n - 1) / 2) * 0.145
            y = -0.07 - 0.32 * math.sqrt(max(0.05, 1 - (x / 0.35) ** 2 - ((z - 1.18) / 0.48) ** 2))
            slab(p("Wing"), [(-0.05, 0.04), (0, -0.05), (0.05, 0.04), (0, 0.01)], 0.04, T((x, y, z)))
    for s in (-1, 1):
        ball(p("Cream"), (s * 0.18, -0.235, 1.79), (0.2, 0.13, 0.2), segs=14, rings=8)  # disques de la face
        disc(p("Eye"), (s * 0.17, -0.35, 1.81), (s * 0.12, -1, 0.02), 0.125, 0.06, 16)
        disc(p("Dark"), (s * 0.172, -0.385, 1.81), (s * 0.12, -1, 0.02), 0.066, 0.03, 12)
        ball(p("Cream"), (s * 0.172 - 0.03, -0.4, 1.845), 0.018, segs=5, rings=4)
        fin(p("Wing"), [(s * 0.02, -0.4, 1.86), (s * 0.18, -0.37, 1.99), (s * 0.34, -0.26, 2.12), (s * 0.43, -0.1, 2.33)], [0.03, 0.06, 0.05, 0.008], (0, -0.5, 1), 0.035)  # sourcils
        for i, (y, z, l, w) in enumerate(((-0.12, 1.5, 0.92, 0.15), (0.03, 1.46, 0.98, 0.16), (0.17, 1.42, 0.96, 0.15))):  # ailes repliées, trois rangs
            fin(p("Wing" if i % 2 == 0 else "Feather"), [(s * (0.34 + 0.02 * i), y, z), (s * (0.45 - 0.02 * i), y + 0.02, z - l * 0.4), (s * (0.4 - 0.05 * i), y + 0.12, z - l * 0.78), (s * (0.34 - 0.06 * i), y + 0.22, z - l)],
                [0.09, w, w * 0.75, 0.02], (0, 1, 0.15), 0.045)
        for e in (-0.06, 0, 0.06):  # serres
            tine(p("Claw"), (s * 0.17 + e, -0.2, 0.8), (s * 0.17 + e * 1.4, -0.32, 0.77), (s * 0.17 + e * 1.5, -0.35, 0.66), r0=0.035, r1=0.012, segs=5)
    tine(p("Claw"), (0, -0.33, 1.78), (0, -0.43, 1.74), (0, -0.41, 1.62), r0=0.06, r1=0.008, segs=6)


def epee(p):  # l'épée plantée dans le rocher moussu
    import entrainement as e  # la forme du rocher validée en décembre
    inner = {}
    e.forest_1(lambda c: inner.setdefault(c, bmesh.new()))
    for color, bm in inner.items():
        bmesh.ops.transform(bm, matrix=Matrix.Scale(1 / 7.2, 4) @ rot("Z", 200), verts=bm.verts)
        relief.join(p({"Rock": "Stone"}.get(color, color)), bm)
    m = T((0, -0.02, 1.6)) @ rot("Y", 7) @ rot("X", 4) @ Matrix.Scale(1.25, 4)
    blade = [(0.0, 0.17), (0.55, 0.155), (1.12, 0.14)]
    loft(p("Steel"), [[(-w, 0, z), (0, -0.05, z), (w, 0, z), (0, 0.05, z)] for z, w in blade], m)
    for z in (0.34, 0.5, 0.66, 0.82):  # runes de la lame
        box(p("Rune"), (0, -0.047, z), (0.028, 0.02, 0.1), m)
        box(p("Rune"), (0.035 if round(z * 100) % 4 else -0.035, -0.044, z + 0.03), (0.07, 0.02, 0.026), m, rot("Y", 35))
    for s in (-1, 1):  # garde en feuilles
        fin(p("Gold"), [(0, 0, 1.14), (s * 0.2, 0, 1.19), (s * 0.4, 0, 1.17), (s * 0.55, 0, 1.03)], [0.075, 0.09, 0.075, 0.01], (0, 0, 1), 0.055, m)
        fin(p("Gold"), [(s * 0.1, 0, 1.2), (s * 0.24, 0, 1.3), (s * 0.38, 0, 1.32)], [0.03, 0.05, 0.006], (0, 0, 1), 0.03, m)
    lathe(p("Gold"), [(1.08, 0), (1.09, 0.1), (1.16, 0.14), (1.24, 0.08), (1.25, 0)], m, 10)
    lathe(p("Grip"), [(1.2, 0), (1.21, 0.062), (1.38, 0.075), (1.58, 0.058), (1.6, 0)], m, 9)
    for z in (1.27, 1.35, 1.43, 1.51):
        lathe(p("Gold"), [(z, 0.05), (z + 0.006, 0.083), (z + 0.022, 0.083), (z + 0.028, 0.05)], m, 9)
    lathe(p("Gold"), [(1.57, 0), (1.58, 0.08), (1.62, 0.12), (1.68, 0.12), (1.72, 0.07), (1.73, 0)], m, 10)
    ball(p("Rune"), m @ V((0, -0.08, 1.65)), 0.065, segs=8, rings=6)
    for a, l in ((200, 0.55), (262, 0.7), (318, 0.5), (20, 0.5), (110, 0.6)):  # la roche se fend autour de la lame
        d = polar(a, 1)
        tube(p("Rune"), [m @ V((0, 0, 0.03)) + d * 0.1, V((0, 0, 1.62)) + d * l * 0.55 + V((0, 0, 0.13)), V((0, 0, 1.72)) + d * l], 0.035, 0.01, 4)


def maison_champignon(p):  # amanite géante habitée : porte, balcon, lucarne, et sa petite sœur
    lathe(p("Cream"), [(0.16, 0), (0.18, 0.2), (0.34, 0.42), (0.55, 0.5), (0.85, 0.45), (1.15, 0.37), (1.4, 0.4), (1.42, 0)], segs=20)
    for i in range(9):  # racines qui se rejoignent en pointe
        a = 40 * i + 8
        tube(p("Bark"), smooth([polar(a, 0.42, 0.52), polar(a + 6, 0.5, 0.3), polar(a + 14, 0.27, 0.13), polar(a + 26, 0.05, 0.0)]), 0.085, 0.045, 6)
    revolve(p("Moss"), [(0.36, 0.42), (0.28, 0.76), (0.35, 0.84), (0.45, 0.62), (0.48, 0.42)], segs=18)
    lathe(p("Gill"), [(1.42, 0), (1.36, 0.36), (1.27, 0.7), (1.23, 1.04), (1.3, 1.04), (1.32, 0)], segs=28)
    for i in range(12):  # lamelles, là où la caméra peut les voir
        box(p("Cream"), (0.7, 0, 1.3), (0.62, 0.02, 0.08), rot("Z", 195 + 150 * i / 11), rot("Y", 11))
    cap = [(1.24, 0), (1.21, 1.04), (1.27, 1.12), (1.38, 1.1), (1.6, 0.95), (1.82, 0.66), (1.96, 0.33), (2.0, 0)]
    lathe(p("Red"), cap, segs=28)
    rng = random.Random(5)
    for a, z, r in ((250, 1.5, 0.16), (292, 1.76, 0.19), (214, 1.72, 0.14), (330, 1.45, 0.13), (180, 1.5, 0.15), (130, 1.66, 0.19), (60, 1.5, 0.17), (20, 1.72, 0.14), (95, 1.38, 0.1), (262, 1.92, 0.13), (350, 1.36, 0.08), (228, 1.37, 0.09)):  # pastilles
        prof = [(1.27, 1.12), (1.38, 1.1), (1.6, 0.95), (1.82, 0.66), (1.96, 0.33), (2.0, 0.02)]
        rad = lerp(prof, z)
        up = V(polar(a, 1, 0.15 + (z - 1.3) * 1.9)).normalized()
        m = T(polar(a, rad, z)) @ up.to_track_quat("Z", "Y").to_matrix().to_4x4() @ rot("Z", rng.uniform(0, 60))
        lathe(p("White"), [(-0.03, 0), (-0.03, r), (0.025, r * 0.82), (0.045, 0)], m, 9)
    door = T((0, -0.5, 0.42))
    slab(p("Wood"), arch(0.34, 0.56, 6), 0.1, door @ T((0, 0.02, 0)))
    slab(p("Dark"), [(x * 1.28, z * 1.13 - 0.01) for x, z in arch(0.34, 0.56, 6)], 0.16, door @ T((0, 0.09, 0)))
    for x in (-0.085, 0, 0.085):
        box(p("Dark"), (x, -0.032, 0.24), (0.012, 0.01, 0.46), door)
    ball(p("Lamp"), door @ V((0.11, -0.07, 0.25)), 0.026, segs=6, rings=4)
    for i in range(3):  # marches de pierre
        disc(p("Stone"), (0.02 * i, -0.64 - 0.09 * i, 0.4 - 0.035 * i), (0, 0, 1), 0.17 - 0.015 * i, 0.07, 9)
    for a, z in ((322, 0.8), (150, 1.0)):  # fenêtres rondes, jamais deux de front : avec la porte, elles feraient un visage
        d = polar(a, 1)
        r = lerp([(0.55, 0.5), (0.85, 0.45), (1.15, 0.37), (1.4, 0.4)], z)
        k = 1.1
        disc(p("Wood"), d * r + V((0, 0, z)), d, 0.135 * k, 0.09, 12)
        disc(p("Lamp"), d * (r + 0.02) + V((0, 0, z)), d, 0.1 * k, 0.09, 12)
        box(p("Wood"), (0, 0, 0), (0.2 * k, 0.02, 0.022), T(d * (r + 0.07) + V((0, 0, z))) @ rot("Z", a + 90))
        box(p("Wood"), (0, 0, 0), (0.022, 0.02, 0.2 * k), T(d * (r + 0.07) + V((0, 0, z))) @ rot("Z", a + 90))
    q = T((0.36, -0.86, 1.52)) @ rot("Z", 22)  # lucarne dans le chapeau
    slab(p("Cream"), [(-0.15, -0.14), (0.15, -0.14), (0.15, 0.1), (0, 0.24), (-0.15, 0.1)], 0.3, q @ T((0, 0.12, 0)))
    slab(p("Lamp"), arch(0.17, 0.22, 4), 0.03, q @ T((0, -0.04, -0.11)))
    for s in (-1, 1):
        box(p("Wood"), (s * 0.1, 0.1, 0.175), (0.27, 0.4, 0.035), q, rot("Y", s * 43))
    box(p("Stone"), (-0.46, 0.18, 1.94), (0.17, 0.17, 0.42))  # cheminée
    box(p("Dark"), (-0.46, 0.18, 2.17), (0.21, 0.21, 0.05))
    s2 = T((-0.72, -0.14, 0.33))  # la petite sœur
    tube(p("Bark"), [s2 @ V((0, 0, 0.03)), V((-0.5, -0.1, 0.2)), V((-0.2, -0.04, 0.12))], 0.07, 0.05, 6)
    lathe(p("Cream"), [(0, 0), (0.0, 0.13), (0.18, 0.13), (0.42, 0.09), (0.44, 0)], s2, 10)
    lathe(p("Red"), [(0.4, 0), (0.36, 0.3), (0.42, 0.33), (0.54, 0.25), (0.64, 0.1), (0.66, 0)], s2, 14)
    for a, z, r in ((240, 0.5, 0.055), (310, 0.55, 0.05), (170, 0.5, 0.05)):
        ball(p("White"), s2 @ polar(a, lerp([(0.42, 0.33), (0.54, 0.25), (0.64, 0.1)], z), z), (r, r, r * 0.6), segs=7, rings=4)
    slab(p("Lamp"), arch(0.1, 0.16, 4), 0.04, s2 @ T((0, -0.125, 0.06)))
    a, b = V((0.52, -0.42, 0.42)), V((0.6, -0.5, 0.98))  # lanterne sur sa tige de fougère
    tube(p("Leaf"), smooth([a, a.lerp(b, 0.6), b, b + V((0.1, -0.06, 0.06)), b + V((0.17, -0.1, -0.02))]), 0.022, 0.012, 5)
    ball(p("Lamp"), b + V((0.17, -0.1, -0.1)), (0.06, 0.06, 0.085), segs=8, rings=6)
    for a, h in ((236, 0.19), (304, 0.17), (342, 0.22), (70, 0.2)):  # fougères
        for e in (-38, 0, 38):
            d = polar(a + e, 1)
            c = polar(a, 0.6, 0.4)
            fin(p("Leaf"), [c, c + d * h * 0.5 + V((0, 0, h * 0.7)), c + d * h * 1.2 + V((0, 0, h * 0.62))], [0.025, 0.045, 0.004], d.cross(V((0, 0, 1))), 0.012)


def baleine(p):  # baleine céleste : une forêt pousse sur son dos, elle nage sur les nuages
    body = [(-1.52, 0.0, 1.02, 0.1, 0.09), (-1.42, 0, 0.94, 0.3, 0.24), (-1.12, 0, 0.86, 0.47, 0.42), (-0.7, 0, 0.82, 0.56, 0.52), (-0.2, 0, 0.82, 0.57, 0.53),
            (0.3, 0, 0.88, 0.48, 0.45), (0.7, 0, 1.0, 0.32, 0.32), (1.0, 0, 1.2, 0.19, 0.2), (1.2, 0, 1.46, 0.12, 0.12), (1.26, 0, 1.62, 0.07, 0.06)]
    loft(p("Skin"), ovals(body, 14))
    k = 9
    ang = [math.radians(200 + 140 * i / k) for i in range(k + 1)]  # ventre clair, plissé
    rings = []
    for x, y, z, ry, rz in [(-1.5, 0, 1.0, 0.13, 0.1)] + body[1:7] + [(0.98, 0, 1.17, 0.13, 0.13)]:
        rings.append([(x, ry * 1.025 * math.cos(a), z + rz * 1.03 * math.sin(a)) for a in ang] + [(x, ry * 0.85 * math.cos(a), z + rz * 0.85 * math.sin(a)) for a in reversed(ang)])
    loft(p("Belly"), rings)
    for a in (-152, -138, -124, -110):  # sillons de la gorge, côté caméra
        r = math.radians(a)
        path(p("Skin"), [(x, ry * 1.03 * math.cos(r), z + rz * 1.035 * math.sin(r)) for x, _, z, ry, rz in body[1:6]], 0.014, 3)
    for s in (-1, 1):
        ball(p("Dark"), (-1.12, s * 0.45, 0.93), (0.085, 0.05, 0.08), segs=10, rings=6)
        ball(p("Glow"), (-1.13, s * 0.487, 0.935), (0.042, 0.022, 0.042), segs=8, rings=5)
        fin(p("Skin"), [(-1.27, s * 0.42, 0.96), (-1.12, s * 0.485, 1.02), (-0.98, s * 0.5, 0.97)], [0.02, 0.035, 0.01], (0, 1, 0.4), 0.02)  # paupière
        path(p("Dark"), smooth([(-1.5, s * 0.1, 0.96), (-1.38, s * 0.33, 0.83), (-1.16, s * 0.47, 0.79), (-0.94, s * 0.52, 0.84)]), 0.014, 4)  # bouche
        fin(p("Skin"), [(-0.72, s * 0.42, 0.62), (-0.6, s * 0.72, 0.46), (-0.4, s * 0.94, 0.42), (-0.14, s * 1.06, 0.52)], [0.17, 0.17, 0.12, 0.012], (1, 0, 0), 0.05)
        fin(p("Skin"), [(1.24, 0, 1.56), (1.2 + s * 0.24, -0.06, 1.86), (1.16 + s * 0.5, -0.12, 2.0), (1.12 + s * 0.78, -0.12, 1.93)], [0.1, 0.17, 0.13, 0.01], (s * -0.5, 0, 1), 0.05)  # queue dressée, vue de face
        for i in range(6):  # constellation sur le flanc
            x = -0.8 + 0.25 * i
            z = 0.98 + 0.1 * math.sin(i * 1.9)
            _, _, zc, ry, rz = min(body, key=lambda q: abs(q[0] - x))
            y = s * ry * math.sqrt(max(0.05, 1 - ((z - zc) / rz) ** 2)) * 1.0
            ball(p("Glow"), (x, y, z), 0.032 if i % 3 else 0.05, segs=5, rings=4)
    top = lambda x, y: lerp([(q[0], q[2]) for q in body], x) + lerp([(q[0], q[4]) for q in body], x) * math.sqrt(max(0, 1 - (y / lerp([(q[0], q[3]) for q in body], x)) ** 2))
    k = 10
    for color, grow, up, x0, x1 in (("Moss", 0.3, 0.05, -0.98, 0.72),):  # tapis de mousse qui déborde sur les flancs
        rings = []
        for i in range(11):
            x = x0 + (x1 - x0) * i / 10
            zc, ry, rz = (lerp([(q[0], q[j]) for q in body], x) for j in (2, 3, 4))
            e = math.sin(math.pi * i / 10) ** 0.5 if 0 < i < 10 else 0.12
            half = (62 + (9 if i % 2 else -5)) * e
            arc = [math.radians(90 - half + 2 * half * j / k) for j in range(k + 1)]
            rings.append([(x, (ry + up) * math.cos(a), zc + (rz + up) * math.sin(a)) for a in arc] + [(x, ry * 0.93 * math.cos(a), zc + rz * 0.93 * math.sin(a)) for a in reversed(arc)])
        loft(p(color), rings)
    rng = random.Random(8)
    for x, y, h in ((-0.74, 0.12, 0.42), (-0.5, -0.2, 0.5), (-0.36, 0.2, 0.66), (0.12, 0.18, 0.62), (0.3, -0.12, 0.46), (0.46, 0.08, 0.36), (-0.2, 0.3, 0.44), (-0.84, -0.14, 0.3)):  # sapins
        z = top(x, y) + 0.02
        rod(p("Bark"), (x, y, z - 0.03), (x, y, z + h * 0.35), h * 0.07, h * 0.05, 5)
        for z0, z1, r in ((0.2, 0.62, 0.3), (0.42, 0.82, 0.23), (0.62, 1.04, 0.16)):
            lathe(p("Leaf"), [(z + z0 * h, 0), (z + (z0 + 0.03) * h, r * h), (z + z1 * h, 0)], T((x, y, 0)) @ rot("Z", rng.uniform(0, 50)), 6)
    x, y = -0.1, -0.12  # cabane éclairée
    z = top(x, y) + 0.02
    box(p("Cream"), (x, y, z + 0.11), (0.28, 0.24, 0.26))
    for s in (-1, 1):
        box(p("Bark"), (x + s * 0.095, y, z + 0.3), (0.26, 0.34, 0.035), I, T((0, 0, 0)) @ rot("Y", s * 42))
    slab(p("Cream"), [(-0.13, 0), (0.13, 0), (0, 0.13)], 0.22, T((x, y, z + 0.235)))
    box(p("Lamp"), (x + 0.055, y - 0.115, z + 0.13), (0.085, 0.03, 0.09))
    box(p("Bark"), (x - 0.06, y - 0.115, z + 0.075), (0.085, 0.03, 0.15))
    for x, y, a in ((0.54, -0.2, 20), (0.63, -0.1, -14), (0.44, -0.26, 4)):  # cristaux
        z = top(x, y)
        d = V((math.sin(math.radians(a)) * 0.5, -0.25, 1)).normalized()
        rod(p("Glow"), V((x, y, z - 0.04)), V((x, y, z)) + d * 0.15, 0.035, 0.045, 5)
        rod(p("Glow"), V((x, y, z)) + d * 0.15, V((x, y, z)) + d * 0.25, 0.045, 0.004, 5)
    for i, (x, l) in enumerate(((-0.78, 0.2), (-0.5, 0.42), (-0.12, 0.3), (0.16, 0.5), (0.46, 0.26))):  # lianes et lanternes
        zc, ry, rz = (lerp([(q[0], q[j]) for q in body], x) for j in (2, 3, 4))
        pts = [(x + 0.02 * math.sin(j * 2 + i), -(ry + 0.045) * math.cos(a), zc + (rz + 0.045) * math.sin(a)) for j, a in enumerate(math.radians(40 - 26 * j * l / 0.4) for j in range(4))]
        path(p("Leaf"), pts, 0.014, 3)
        for j, (a, b) in enumerate(zip(pts, pts[1:])):
            for u, e in ((0.3, 1), (0.8, -1)):
                q = V(a).lerp(V(b), u)
                rod(p("Leaf"), q, q + V((e * 0.085, -0.02, -0.035)), 0.04, 0.004, 3)
        if i % 2:
            ball(p("Lamp"), V(pts[-1]) + V((0, -0.02, -0.06)), (0.04, 0.04, 0.055), segs=6, rings=5)
    for a, h in ((-60, 0.3), (-20, 0.42), (25, 0.4), (65, 0.28)):  # jet de lumière
        r = math.radians(a)
        tube(p("Glow"), smooth([(-1.12, 0, top(-1.12, 0) - 0.03), (-1.12 + 0.05 * math.sin(r), 0, 1.36 + h * 0.7), (-1.12 + 0.22 * math.sin(r), 0.0, 1.38 + h), (-1.12 + 0.36 * math.sin(r), 0, 1.3 + h * 0.8)]), 0.035, 0.012, 5)
    for x, y, z, r in ((-0.3, 0, 0.13, 0.2), (-0.66, -0.05, 0.27, 0.24), (0.06, -0.02, 0.28, 0.24), (-1.0, 0.0, 0.38, 0.17), (0.4, 0.02, 0.4, 0.17), (-0.28, -0.18, 0.27, 0.23)):  # nuages qui la portent
        ball(p("Cloud"), (x, y, z), (r * 1.15, r, r * 0.78), segs=8, rings=5)


# --- Petits outils de la forêt -------------------------------------------------------------------------------------------
def feuille(p, at, length: float, turn: float, lift: float = 0.3, w: float = 0.22, color: str = "Leaf"):
    fin(p(color), [(length * t, 0, lift * length * math.sin(2.6 * t)) for t in (0, 0.3, 0.65, 1)], [0.012, length * w, length * w * 0.8, 0.004], (0, 1, 0), 0.025 * length, T(at) @ rot("Z", turn))


def fougere(p, at, h: float, n: int = 5, a0: float = 0, color: str = "Leaf"):
    for i in range(n):
        d = polar(a0 + 360 * i / n, 1)
        c = V(at)
        fin(p(color), [c, c + d * h * 0.45 + V((0, 0, h * 0.75)), c + d * h * 1.1 + V((0, 0, h * 0.6))], [h * 0.1, h * 0.17, 0.004], d.cross(V((0, 0, 1))), h * 0.05)


def bille(p, color: str, at, r, segs: int = 6, rings: int = 4):
    ball(p(color), at, r, segs=segs, rings=rings)


def sapin(p, at, h: float, turn: float = 0, leaf: str = "Leaf"):
    x, y, z = at
    rod(p("Bark"), (x, y, z - h * 0.06), (x, y, z + h * 0.35), h * 0.07, h * 0.05, 5)
    for z0, z1, r in ((0.2, 0.62, 0.3), (0.42, 0.82, 0.23), (0.62, 1.04, 0.16)):
        lathe(p(leaf), [(z + z0 * h, 0), (z + (z0 + 0.03) * h, r * h), (z + z1 * h, 0)], T((x, y, 0)) @ rot("Z", turn + z0 * 90), 6)


def feuillu(p, at, h: float, leaf: str = "Leaf", k: float = 1.0):
    x, y, z = at
    rod(p("Bark"), (x, y, z - h * 0.06), (x, y, z + h * 0.55), h * 0.08, h * 0.05, 5)
    for dx, dz, r in ((0, 0.74, 0.3), (0.2, 0.6, 0.2), (-0.19, 0.62, 0.2)):
        bille(p, leaf, (x + dx * h * k, y - 0.03 * h, z + dz * h), (r * h * k, r * h * k, r * h * 0.85), 7, 5)


def bosquet(p, at, h: float, leaf: str = "Leaf"):
    """Petit arbre rond, vu de loin (60 triangles)."""
    x, y, z = at
    rod(p("Bark"), (x, y, z - h * 0.06), (x, y, z + h * 0.5), h * 0.08, h * 0.05, 4)
    lathe(p(leaf), [(h * 0.36, 0), (h * 0.44, h * 0.28), (h * 0.7, h * 0.32), (h * 0.96, h * 0.16), (h, 0)], T(at), 6)


def champi(p, at, h: float, cap: str = "Red", dots: str = "White", stem: str = "Cream"):
    m = T(at)
    lathe(p(stem), [(-0.05 * h, 0), (-0.05 * h, 0.15 * h), (0.65 * h, 0.1 * h), (0.66 * h, 0)], m, 7)
    lathe(p(cap), [(0.6 * h, 0), (0.55 * h, 0.42 * h), (0.66 * h, 0.44 * h), (0.86 * h, 0.27 * h), (0.97 * h, 0)], m, 10)
    if dots:
        for a in (250, 310, 200, 30, 120):
            bille(p, dots, m @ V(polar(a, 0.31 * h, 0.81 * h)), 0.06 * h, 5, 3)


def lanterne(p, at, r: float):
    x, y, z = at
    bille(p, "Lamp", (x, y, z), (r * 0.8, r * 0.8, r))
    rod(p("Dark"), (x, y, z + r * 0.8), (x, y, z + r * 1.4), r * 0.7, r * 0.15, 6)
    rod(p("Dark"), (x, y, z - r * 1.15), (x, y, z - r * 0.75), r * 0.35, r * 0.6, 6)


def cadre(p, m, outline, thick: float = 0.05, wide: float = 1.25, frame: str = "Wood", inside: str = "Lamp", cross: bool = True):
    """Fenêtre ou porte : contour (u, v) posé contre un mur, face vers -Y de m."""
    cu, cv = sum(u for u, _ in outline) / len(outline), sum(v for _, v in outline) / len(outline)
    slab(p(frame), [(cu + (u - cu) * wide, cv + (v - cv) * (1 + (wide - 1) * 0.6)) for u, v in outline], thick, m)
    slab(p(inside), outline, thick, m @ T((0, -thick * 0.4, 0)))
    if cross:
        w, h = max(u for u, _ in outline) - min(u for u, _ in outline), max(v for _, v in outline) - min(v for _, v in outline)
        t = min(w, h) * 0.1
        box(p(frame), (cu, -thick * 0.95, cv), (t, thick * 0.3, h), m)
        box(p(frame), (cu, -thick * 0.95, cv), (w, thick * 0.3, t), m)


def rond(r: float, n: int = 10):
    return [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def porte(p, m, w: float, h: float, frame: str = "Dark", wood: str = "Wood"):
    cadre(p, m, arch(w, h, 5), 0.06, 1.25, frame, wood, False)
    for e in (-0.25, 0.0, 0.25):
        box(p(frame), (e * w, -0.056, h * 0.43), (0.05 * w, 0.01, h * 0.8), m)
    bille(p, "Lamp", m @ V((w * 0.33, -0.07, h * 0.45)), w * 0.08)


def lierre(p, pts, size: float = 0.07, r: float = 0.014, color: str = "Leaf"):
    pts = [V(q) for q in pts]
    path(p(color), pts, r, 3)
    for a, b in zip(pts, pts[1:]):
        side = (b - a).cross(V((0, 1, 0))).normalized()
        for u, e in ((0.3, 1), (0.8, -1)):
            q = a.lerp(b, u)
            rod(p(color), q, q + side * e * size + V((0, -0.25 * size, -0.3 * size)), size * 0.5, 0.004, 3)


def terre(p, rx: float, ry: float, deep: float, seed: int = 1, top: str = "Moss", rock: str = "Stone", segs: int = 16, tip: float = 0.14, thick: float = 0.07,
          steps=((0.94, 0.8), (0.82, 0.58), (0.58, 0.34), (0.32, 0.13))):
    """Morceau de terrain arraché : pointe en z = 0, dessus plat en z = deep."""
    rng = random.Random(seed)
    edge = [1 + rng.uniform(-0.07, 0.07) for _ in range(segs)]

    def ring(k, z, wob=0.0):
        return [(rx * (k + rng.uniform(-wob, wob)) * e * math.cos(2 * math.pi * i / segs), ry * (k + rng.uniform(-wob, wob)) * e * math.sin(2 * math.pi * i / segs), z + rng.uniform(-wob, wob) * deep * 0.6)
                for i, e in enumerate(edge)]

    loft(p(rock), [[(0, 0, 0)], ring(tip, 0.015), *[ring(k, deep * u, 0.06) for k, u in reversed(steps)], ring(0.96, deep - thick * 0.6), [(0, 0, deep - thick * 0.6)]])
    loft(p(top), [[(0, 0, deep - thick)], ring(1.0, deep - thick), ring(1.03, deep - thick * 0.4), ring(0.97, deep), [(0, 0, deep)]])


def socle(bm, rx: float, ry: float, h: float, at=(0, 0), sous=(0, 0), seed: int = 1, segs: int = 14, wob: float = 0.05, bord: float = 0.35):
    """Sous un objet à pattes ou à roues : dalle dont le dessus est en z = 0, resserrée jusqu'au dos du joueur, en `sous`, z = -h."""
    rng = random.Random(seed)
    edge = [1 + rng.uniform(-wob, wob) for _ in range(segs)]
    rings = []
    for k, z in ((0.96, 0), (1, -0.12 * bord), (0.97, -bord), (0.62, -0.5 - bord / 2), (0.3, -0.88), (0.17, -1)):
        u = min(1, max(0, (1 - k) / 0.8))
        rings.append([(lerp([(0, at[0]), (1, sous[0])], u) + rx * k * e * math.cos(2 * math.pi * i / segs), lerp([(0, at[1]), (1, sous[1])], u) + ry * k * e * math.sin(2 * math.pi * i / segs),
                       h * z * (1 + (rng.uniform(-wob, wob) if -1 < z < 0 else 0))) for i, e in enumerate(edge)])
    loft(bm, rings)


def racines(p, r: float, z: float, n: int = 8, w: float = 0.08, seed: int = 1, color: str = "Bark", ry: float = 0):
    """Racines qui partent du bord (rayon r, hauteur z) et se rejoignent en pointe en z = 0."""
    rng = random.Random(seed)
    k = (ry or r) / r
    for i in range(n):
        a = 360 * i / n + rng.uniform(-9, 9)
        pts = [polar(a, r * 0.8, z), polar(a + 6, r * rng.uniform(0.92, 1.08), z * 0.68), polar(a + 16, r * 0.5, z * 0.3), polar(a + 30, r * 0.08, 0.0)]
        tube(p(color), smooth([(x, y * k, h) for x, y, h in pts], 2), w, w * 0.55, 5)


# --- Paliers 2 à 18 ------------------------------------------------------------------------------------------------------
def pomme_de_pin(p):
    prof = [(0.02, 0.1), (0.2, 0.34), (0.5, 0.5), (0.85, 0.47), (1.2, 0.33), (1.5, 0.14), (1.6, 0.03)]
    lathe(p("Dark"), [(0, 0)] + [(z, r * 0.8) for z, r in prof] + [(1.62, 0)], segs=12)
    for i in range(88):
        t = (i + 0.5) / 88
        z, a = 0.05 + 1.5 * t, 137.5 * i
        k = 0.5 + 0.75 * math.sin(math.pi * min(1, t * 0.85 + 0.12))
        d, q = V(polar(a, 1, 0.15 + 0.95 * t)).normalized(), V(polar(a, lerp(prof, z) * 0.72, z))
        s = polar(a + 90, 1)
        fin(p("Scale"), [q, q + d * 0.18 * k, q + d * 0.28 * k], [0.07 * k, 0.13 * k, 0.06 * k], s, 0.035 * k)
        rod(p("Tip"), q + d * 0.23 * k, q + d * 0.31 * k, 0.055 * k, 0.012, 4)
    tube(p("Bark"), smooth([(0, 0, 1.55), (0.02, 0, 1.72), (0.16, 0, 1.85)]), 0.07, 0.06, 6)
    for turn, l, up in ((200, 0.95, 0.2), (-15, 0.8, 0.3)):  # rameaux d'aiguilles
        d = V((math.cos(math.radians(turn)), -0.15, up)).normalized()
        a = V((0.1, 0, 1.78))
        rod(p("Bark"), a, a + d * l, 0.035, 0.012, 5)
        for i in range(26):
            q = a + d * l * (0.15 + 0.85 * i / 25)
            e = (d * 0.8 + V((0, math.cos(2.4 * i), math.sin(2.4 * i)))).normalized()
            rod(p("Leaf"), q, q + e * 0.24, 0.018, 0.006, 3)


def clochettes(p):  # champignons lumineux en cloche
    with peau(p, "Stone", 420, 0.04, 0) as b:
        ball(b, (0, 0, 0.24), (0.36, 0.32, 0.23))
        ball(b, (0.24, -0.06, 0.32), (0.24, 0.22, 0.16))
        ball(b, (-0.22, 0.04, 0.34), (0.26, 0.24, 0.16))
    for c, r in (((0, 0, 0.42), (0.36, 0.3, 0.09)), ((0.26, -0.08, 0.45), (0.22, 0.2, 0.07)), ((-0.26, 0.02, 0.46), (0.22, 0.2, 0.07))):
        ball(p("Moss"), c, r, segs=10, rings=5)
    for x, y, h, r, lx in ((0.0, 0.05, 1.62, 0.46, -0.1), (0.42, -0.02, 1.12, 0.33, 0.24), (-0.4, -0.02, 1.0, 0.31, -0.28), (0.14, -0.24, 0.78, 0.2, 0.1), (-0.18, -0.24, 0.66, 0.17, -0.06)):
        top = V((x + lx, y, h))
        pts = smooth([(x * 0.5, y * 0.6, 0.38), (x * 0.75 + lx * 0.2, y, 0.38 + (h - 0.38) * 0.45), top], 3)
        tube(p("Cream"), pts, r * 0.2, r * 0.13, 6)
        m = T(top) @ rot("Y", lx * 55)
        lathe(p("Cap"), [(-0.32 * r, 0), (-0.42 * r, 1.0 * r), (-0.3 * r, 1.05 * r), (0.05 * r, 0.9 * r), (0.5 * r, 0.66 * r), (0.9 * r, 0.36 * r), (1.08 * r, 0)], m, 13)
        lathe(p("Glow"), [(-0.5 * r, 0), (-0.5 * r, 0.82 * r), (-0.37 * r, 0.9 * r), (-0.3 * r, 0)], m, 11)
        for i in range(9):  # pastilles de lumière
            z = (-0.02, 0.32, 0.62)[i % 3]
            q = V(polar(200 + 47 * i, lerp([(-0.3, 1.05), (0.05, 0.86), (0.5, 0.6), (0.95, 0.3)], z) * r, z * r))
            bille(p, "Glow", m @ q, (0.1 - 0.015 * (i % 3)) * r, 5, 3)
        for i in range(7):  # franges du bord
            q = V(polar(360 / 7 * i, 0.98 * r, -0.4 * r))
            rod(p("Cap"), m @ q, m @ (q + V((0, 0, -0.2 * r))), 0.09 * r, 0.015, 4)
    fougere(p, (0.4, -0.2, 0.4), 0.24, 4, 20)
    fougere(p, (-0.44, -0.16, 0.44), 0.2, 4, 60)


def escargot(p):
    with peau(p, "Skin", 700, 0.03, 2) as b:
        limb(b, (0.95, 0, 0.09), (0.3, 0, 0.18), (-0.5, 0, 0.2), r0=0.05, r1=0.2, segs=10)
        limb(b, (-0.45, 0, 0.2), (-0.86, 0, 0.42), (-0.98, 0, 0.72), r0=0.21, r1=0.17, segs=10)
        ball(b, (0.1, 0, 0.12), (0.8, 0.27, 0.12))
        for s in (-1, 1):
            limb(b, (-1.0, s * 0.08, 0.82), (-1.14, s * 0.2, 1.2), r0=0.06, r1=0.035, segs=6)
            limb(b, (-1.08, s * 0.07, 0.6), (-1.17, s * 0.13, 0.5), r0=0.05, r1=0.035, segs=6)
    for s in (-1, 1):
        bille(p, "Dark", (-1.15, s * 0.205, 1.23), 0.062, 8, 6)
    c, n = V((0.16, 0, 0.84)), 34  # coquille : spirale qui grossit
    pts, rad = [], []
    for i in range(n + 1):
        t = i / n
        a = math.radians(48 - 900 * t)
        r = 0.05 + 0.5 * t ** 1.25
        pts.append(c + V((r * math.cos(a), (0.17 * (1 - t)) * -1, r * math.sin(a))))
        rad.append(0.05 + 0.24 * t ** 1.1)
    tube(p("Shell"), pts, 0, 0, 9, rads=rad)
    tube(p("Shell"), [q + V((0, 0.2 * (1 - i / n), 0)) for i, q in enumerate(pts[:22])], 0, 0, 7, rads=rad[:22])
    path(p("Stripe"), [q + V((0, -r * 0.93, 0)) for q, r in zip(pts, rad)], 0.034, 4)
    for i in range(12, n + 1, 3):  # bandes de la coquille
        q, r = pts[i], rad[i]
        out = (q - c).normalized()
        path(p("Stripe"), [q + out * r * 0.98 + V((0, 0.1 * r, 0)), q + out * r * 0.75 + V((0, -r * 0.68, 0)), q + V((0, -r * 1.0, 0))], 0.024, 3)
    top = max(q.z + r for q, r in zip(pts, rad))
    for x, z, r in ((0.2, top - 0.03, 0.17), (0.02, top - 0.05, 0.12)):
        bille(p, "Moss", (x, 0, z), (r, r, r * 0.45), 7, 4)
    champi(p, (0.17, 0, top), 0.34)
    champi(p, (0.0, -0.06, top - 0.02), 0.2)


def nid(p):
    rng = random.Random(3)
    lathe(p("Dark"), [(0.34, 0), (0.36, 0.3), (0.55, 0.62), (0.86, 0.78), (0.9, 0.62), (0.72, 0.42), (0.64, 0)], segs=16)
    for i in range(170):  # brindilles entrelacées
        z = 0.42 + 0.5 * (i % 10) / 9
        r = lerp([(0.4, 0.42), (0.6, 0.68), (0.8, 0.82), (0.95, 0.76)], z) + rng.uniform(-0.03, 0.04)
        a = 137.5 * i
        d, t = polar(a, 1), polar(a + 90, 1)
        q, l = d * r + V((0, 0, z)), rng.uniform(0.26, 0.42)
        e = (t + V((0, 0, rng.uniform(-0.35, 0.35))) + d * rng.uniform(-0.05, 0.22)).normalized()
        rod(p(("Twig", "Straw", "Bark")[i % 3]), q - e * l, q + e * l, 0.026, 0.014, 3)
    for x, y, tilt in ((-0.24, -0.12, 14), (0.25, -0.1, -12), (0.02, 0.24, 4)):  # œufs mouchetés
        m = T((x, y, 0.94)) @ rot("Y", tilt) @ rot("X", -8)
        lathe(p("Egg"), [(-0.34, 0), (-0.3, 0.14), (-0.12, 0.25), (0.04, 0.25), (0.24, 0.15), (0.33, 0)], m, 14)
        for i in range(9):
            z = -0.02 + 0.03 * i
            bille(p, "Speck", m @ V(polar(150 + 76 * i, lerp([(-0.12, 0.25), (0.04, 0.25), (0.24, 0.15), (0.33, 0.02)], z), z)), 0.026, 5, 3)
    with peau(p, "Bark", 560, 0.035, 1) as b:  # la fourche qui le porte
        limb(b, (0, 0, 0.06), (0.02, 0, 0.26), r0=0.12, r1=0.16, segs=9)
        for a, l, h in ((190, 1.02, 0.86), (350, 1.0, 1.0), (80, 0.9, 0.8), (285, 0.72, 0.52)):
            limb(b, (0, 0, 0.22), V(polar(a, l * 0.55, 0.32)), V(polar(a, l, h)), r0=0.14, r1=0.05, segs=7)
    for a, l, h in ((190, 1.02, 0.86), (350, 1.0, 1.0), (285, 0.72, 0.52)):
        for e in (-35, 30):
            feuille(p, polar(a, l * 0.98, h), 0.34, a + e, 0.35)
    fin(p("White"), [(0.42, 0.1, 0.9), (0.62, 0.02, 1.2), (0.7, -0.04, 1.5)], [0.02, 0.09, 0.01], (1, 0.2, -0.3), 0.012)  # une plume


def lanterne_fees(p):
    hexa = rot("Z", 30)
    lathe(p("Wood"), [(0, 0), (0.02, 0.12), (0.12, 0.2), (0.2, 0.5), (0.32, 0.56), (0.36, 0.5), (0.36, 0)], hexa, 6)
    lathe(p("Gold"), [(0.3, 0.4), (0.3, 0.6), (0.37, 0.6), (0.37, 0.4)], hexa, 6)
    for i in range(6):
        a = 60 * i + 30
        rod(p("Wood"), polar(a, 0.48, 0.34), polar(a, 0.48, 1.2), 0.045, 0.045, 5)
        for z0, z1 in ((0.36, 0.58), (1.18, 0.98)):  # équerres en volute
            path(p("Gold"), [polar(a + 4, 0.47, z1), polar(a + 14, 0.44, (z0 + z1) / 2), polar(a + 26, 0.42, z0)], 0.016, 3)
            path(p("Gold"), [polar(a - 4, 0.47, z1), polar(a - 14, 0.44, (z0 + z1) / 2), polar(a - 26, 0.42, z0)], 0.016, 3)
    lathe(p("Lamp"), [(0.38, 0), (0.42, 0.13), (0.62, 0.24), (0.86, 0.2), (1.12, 0.05), (1.2, 0)], segs=10)  # la lumière des fées
    for a in (250, 300, 180, 40, 110):
        q = V(polar(a, 0.34, 0.56 + (a % 7) * 0.08))
        bille(p, "Glow", q, 0.045)
        for s in (-1, 1):
            fin(p("Glow"), [q, q + V((s * 0.05, 0, 0.06)), q + V((s * 0.11, 0, 0.08))], [0.01, 0.035, 0.005], (0, 0.3, 1), 0.006)
    lathe(p("Wood"), [(1.16, 0), (1.16, 0.58), (1.23, 0.6), (1.24, 0)], hexa, 6)
    for rank, (r0, z0, r1, z1, n) in enumerate(((0.66, 1.18, 0.3, 1.5, 9), (0.42, 1.4, 0.06, 1.72, 7))):  # toit de feuilles
        for i in range(n):
            a = 360 * (i + rank * 0.5) / n
            fin(p("Leaf" if (i + rank) % 2 else "Moss"), [polar(a, r1, z1), polar(a, (r0 + r1) / 2, (z0 + z1) / 2 + 0.07), polar(a, r0, z0), polar(a, r0 + 0.09, z0 - 0.09)], [0.05, 0.19 - 0.04 * rank, 0.13, 0.005], polar(a + 90, 1), 0.025)
    lathe(p("Gold"), [(1.62, 0), (1.62, 0.1), (1.72, 0.12), (1.78, 0.05), (1.82, 0)], segs=8)
    band(p("Gold"), 0.17, 0.2, 0.026, T((0, 0, 1.98)) @ rot("X", 90), 14, 5)
    lierre(p, [polar(200, 0.58, 0.34), polar(215, 0.56, 0.55), polar(208, 0.56, 0.78), polar(222, 0.57, 1.0), polar(214, 0.6, 1.18)], 0.11, 0.02)


def cotes(r: float, z: float, n: int = 10, segs: int = 60, deep: float = 0.13):
    """Anneau à côtes de citrouille."""
    return [polar(360 * i / segs, r * (1 - deep + deep * abs(math.cos(math.pi * n * i / segs)) ** 0.6), z) for i in range(segs)]


def citrouille(p):
    prof = [(0.02, 0.2), (0.0, 0.34), (0.12, 0.66), (0.4, 0.92), (0.7, 0.98), (0.98, 0.84), (1.14, 0.56), (1.15, 0.3), (1.06, 0.12)]
    loft(p("Skin"), [cotes(r, z) for z, r in prof])
    for i in range(10):  # sillons
        a = 36 * i + 18
        path(p("Vein"), [polar(a, r * 0.885, z + 0.004) for z, r in prof[1:-1]], 0.016, 3)
    tube(p("Stem"), smooth([(0, 0, 1.02), (0, 0, 1.26), (0.07, 0, 1.44), (0.22, 0.02, 1.52)]), 0, 0, 7, rads=[0.22, 0.17, 0.13, 0.11, 0.1, 0.1, 0.1, 0.11, 0.12, 0.13])
    for i in range(7):
        a = 360 / 7 * i
        path(p("Stem"), [polar(a, 0.1, 1.24), polar(a, 0.2, 1.13), polar(a, 0.36, 1.13)], 0.04, 4)
    for at, l, turn, lift in (((0.04, -0.05, 1.2), 0.85, 215, 0.42), ((0.08, 0, 1.22), 0.75, -30, 0.4), ((0.0, 0.05, 1.2), 0.6, 110, 0.4)):  # feuilles à cinq pointes
        m = T(at) @ rot("Z", turn)
        rod(p("Stem"), at, m @ V((l * 0.35, 0, l * lift * 0.8)), 0.03, 0.022, 5)
        c = m @ V((l * 0.35, 0, l * lift * 0.8))
        for e, k in ((0, 0.65), (58, 0.5), (-58, 0.5), (118, 0.36), (-118, 0.36)):
            d = V((math.cos(math.radians(turn + e)), math.sin(math.radians(turn + e)), -0.12))
            fin(p("Leaf"), [c, c + d * l * k * 0.5 + V((0, 0, 0.03)), c + d * l * k], [0.05, l * 0.17, 0.004], d.cross(V((0, 0, 1))), 0.014)
    for a0, s in ((302, 1), (236, -1)):  # vrilles en tire-bouchon
        base = V(polar(a0, 0.5, 1.2))
        pts = [V(polar(a0, 0.12, 1.25)), base] + [base + V((s * 0.05 * i, -0.03 * i, 0.1 - 0.004 * i)) + V((0.09 * math.cos(1.05 * i), 0, 0.09 * math.sin(1.05 * i))) for i in range(1, 15)]
        tube(p("Leaf"), pts, 0.03, 0.012, 4)


def buche(p):  # billot, hache plantée, bois fendu
    lathe(p("Bark"), [(0.0, 0), (0.0, 0.22), (0.16, 0.42), (0.3, 0.52), (1.0, 0.5), (1.02, 0)], segs=16)
    for i in range(16):
        a = 22.5 * i + 5
        tube(p("Bark"), [polar(a, 0.26, 0.05), polar(a, 0.46, 0.2), polar(a, 0.53, 0.45), polar(a + 3, 0.51, 1.0)], 0.05, 0.045, 4)
    lathe(p("Heart"), [(0.98, 0), (0.98, 0.47), (1.04, 0.45), (1.045, 0)], segs=16)
    for r in (0.12, 0.23, 0.35):
        revolve(p("Ring"), [(1.03, r - 0.012), (1.03, r + 0.012), (1.053, r + 0.012), (1.053, r - 0.012)], segs=14)
    m = T((0.05, -0.05, 1.0)) @ rot("Z", -12) @ rot("Y", -38)
    hull(p("Steel"), [(-0.1, 0.14), (0.02, 0.02), (0.16, -0.12), (0.34, -0.1), (0.32, 0.06), (0.24, 0.24), (0.2, 0.42), (-0.06, 0.42), (-0.14, 0.3)], -0.05, 0.05, 0.02, 0.92, m)
    slab(p("Edge"), [(0.14, -0.16), (0.36, -0.14), (0.34, -0.06), (0.14, -0.07)], 0.05, m)
    tube(p("Wood"), [m @ V(q) for q in smooth([(-0.18, 0, 0.32), (0.4, 0, 0.34), (0.9, 0, 0.42), (1.3, 0, 0.38), (1.42, 0, 0.3)])], 0.055, 0.06, 7)
    for u in (0.95, 1.03, 1.11):
        band(p("Red"), 0.062, 0.062, 0.02, m @ T((u, 0, 0.41)) @ rot("Y", 90), 8, 4)
    for x, y, z, turn in ((-0.62, -0.3, 0.3, 30), (0.66, -0.24, 0.26, -24), (-0.56, -0.38, 0.52, -10)):  # bûches fendues, retenues par les racines
        q = T((x, y, z)) @ rot("Z", turn)
        slab(p("Heart"), [(-0.12, -0.1), (0.14, -0.1), (0.1, 0.06), (0, 0.13)], 0.56, q)
        slab(p("Bark"), [(-0.14, -0.13), (0.16, -0.13), (0.15, -0.08), (-0.13, -0.08)], 0.55, q)
    racines(p, 0.62, 0.3, 9, 0.07, 4)
    for a, z, h in ((205, 0.7, 0.2), (218, 0.56, 0.15), (330, 0.8, 0.18)):  # polypores
        q = polar(a, 0.52, z)
        lathe(p("Cap"), [(-0.03, 0), (-0.02, h), (0.03, h * 0.9), (0.06, 0)], T(q), 9)
    bille(p, "Moss", (-0.34, 0.1, 1.05), (0.17, 0.14, 0.06), 8, 4)
    fougere(p, (-0.34, 0.1, 1.05), 0.17, 4, 30)


def ruche(p):  # ruche en paille tressée, miel et abeilles
    for i in range(9):
        z, r = 0.55 + 0.125 * i, 0.62 * math.sqrt(max(0.04, 1 - (i / 8.6) ** 2.4))
        band(p("Straw" if i % 2 else "Twig"), r, r, 0.082, T((0, 0, z)), 16, 4)
    lathe(p("Straw"), [(0.5, 0), (0.5, 0.6), (1.0, 0.56), (1.4, 0.36), (1.56, 0)], segs=16)
    path(p("Twig"), smooth([(-0.1, 0, 1.6), (-0.08, 0, 1.78), (0.08, 0, 1.78), (0.1, 0, 1.6)]), 0.03, 5)
    slab(p("Dark"), arch(0.26, 0.26, 5), 0.2, T((0.02, -0.6, 0.56)))
    lathe(p("Wood"), [(0.4, 0), (0.4, 0.8), (0.5, 0.82), (0.51, 0)], segs=8)  # plateau
    with peau(p, "Bark", 520, 0.035, 1) as b:  # pied noueux
        limb(b, (0, 0, 0.05), (0.03, 0, 0.42), r0=0.13, r1=0.22, segs=9)
        for a in (20, 140, 255):
            limb(b, (0, 0, 0.16), V(polar(a, 0.55, 0.38)), r0=0.12, r1=0.07, segs=6)
    for x, l, w in ((-0.06, 0.34, 0.06), (0.08, 0.4, 0.075), (0.2, 0.25, 0.05), (-0.42, 0.3, 0.06), (-0.52, 0.18, 0.045)):  # coulées de miel
        y = -math.sqrt(max(0.01, 0.8 ** 2 - x * x)) - 0.0
        tube(p("Honey"), [(x, y * 0.76, 0.56), (x, y * 0.98, 0.53), (x, y * 1.03, 0.46), (x, y * 1.03, 0.5 - l)], w * 0.9, w * 0.75, 6)
        bille(p, "Honey", (x, y * 1.03, 0.49 - l), (w * 1.2, w * 1.2, w * 1.5), 7, 5)
    for a, z, turn in ((215, 0.95, 30), (318, 0.78, -40), (286, 1.28, 80), (20, 1.0, 0), (252, 0.58, -20)):  # abeilles
        r = 0.62 * math.sqrt(max(0.04, 1 - ((z - 0.55) / 0.125 / 8.6) ** 2.4)) + 0.1
        d = polar(a, 1)
        m = T(d * r + V((0, 0, z))) @ rot("Z", a + 90) @ rot("Y", turn)
        for x, c, k in ((-0.09, "Honey", 0.075), (-0.03, "Dark", 0.085), (0.035, "Honey", 0.08), (0.1, "Dark", 0.055)):
            ball(p(c), m @ V((x, 0, 0)), k, segs=6, rings=3)
        for s in (-1, 1):
            fin(p("White"), [m @ V(q) for q in ((0, -0.04, s * 0.03), (-0.04, -0.12, s * 0.12), (-0.09, -0.15, s * 0.2))], [0.02, 0.055, 0.02], d.cross(V((0, 0, 1))), 0.008)
    for a, c in ((200, "Red"), (236, "White"), (340, "White"), (318, "Red")):  # fleurs du plateau
        q = V(polar(a, 0.76, 0.52))
        rod(p("Leaf"), q, q + V((0, 0, 0.16)), 0.014, 0.012, 4)
        for i in range(5):
            rod(p(c), q + V((0, 0, 0.18)), q + V((0.085 * math.cos(1.257 * i), -0.02, 0.18 + 0.085 * math.sin(1.257 * i))), 0.012, 0.038, 4)
        bille(p, "Honey", q + V((0, -0.045, 0.18)), 0.028, 5, 3)


def pierre_gravee(p):  # la pierre ronde validée en décembre (l'Inferno s'en sert aussi), gravée d'une spirale
    import entrainement as e
    inner = {}
    e.forest_0(lambda c: inner.setdefault(c, bmesh.new()))
    bm = inner["Rock"]
    bmesh.ops.transform(bm, matrix=Matrix.Scale(1.7, 4), verts=bm.verts)
    ground = e.Ground(bm, 1.0)
    pts = []
    for i in range(46):  # spirale
        t = i / 45
        a, r = math.radians(90 + 900 * t), 0.06 + 0.46 * t
        at, n = ground.front(r * math.cos(a), 0.92 + r * math.sin(a))
        if at is not None:
            pts.append(at + n * 0.004)
    path(p("Rune"), pts, 0.03, 4)
    for k in range(5):  # points entre les bras
        at, n = ground.front(0.72 * math.cos(math.radians(200 + 35 * k)), 0.95 + 0.72 * math.sin(math.radians(200 + 35 * k)))
        if at is not None:
            bille(p, "Rune", at, 0.04)
    e.skin(p("Moss"), bm, 1.0, 0.6, 1.2, 0.04)
    relief.join(p("Rock"), bm)
    fougere(p, (0.3, 0.1, 1.66), 0.28, 5)
    for q, l, t in (((-0.4, 0.0, 1.62), 0.4, 200), ((-0.36, 0.05, 1.62), 0.32, 130)):
        feuille(p, q, l, t, 0.5)


def panier(p):  # panier d'osier plein de champignons
    prof = [(0, 0.4), (0.3, 0.62), (0.62, 0.72)]
    lathe(p("Dark"), [(0, 0), (0, 0.38), (0.3, 0.59), (0.6, 0.69), (0.61, 0)], segs=20)
    for i in range(6):  # tressage en damier
        z = 0.06 + 0.105 * i
        for k in range(18):
            if (i + k) % 2:
                q = polar(20 * k, lerp(prof, z) + 0.005, z)
                box(p("Straw"), (0, 0, 0), (0.06, 0.25, 0.09), T(q) @ rot("Z", 20 * k) @ rot("Y", 28 if z < 0.3 else 16))
            else:
                rod(p("Twig"), polar(20 * k, lerp(prof, z) - 0.02, z - 0.05), polar(20 * k, lerp(prof, z) + 0.01, z + 0.06), 0.03, 0.03, 4)
    for z, r in ((0.67, 0.74), (0.74, 0.73)):
        band(p("Twig"), r, r, 0.045, T((0, 0, z)), 22, 5)
    for y in (-0.03, 0.03):
        path(p("Twig"), smooth([(-0.73, y, 0.66), (-0.66, y, 1.2), (-0.3, y, 1.62), (0.3, y, 1.62), (0.66, y, 1.2), (0.73, y, 0.66)]), 0.036, 5)
    for x in (-0.2, 0, 0.2):
        box(p("Red"), (x, 0, 1.655), (0.11, 0.13, 0.09))
    for x, y, h, tx, ty, cap, dots in ((-0.32, -0.24, 0.72, -18, 16, "Red", "White"), (0.3, -0.26, 0.66, 20, 18, "Cap", ""), (0.02, -0.05, 0.86, 0, 6, "Cap", ""), (-0.08, -0.44, 0.48, -4, 34, "Gold", ""), (-0.38, 0.22, 0.7, -22, -8, "Gold", ""),
                                       (0.4, 0.2, 0.74, 22, -8, "Red", "White"), (0.54, -0.1, 0.46, 34, 4, "Gold", "")):
        sub = {}
        champi(lambda c: sub.setdefault(c, bmesh.new()), (0, 0, 0), h, cap, dots)
        for c, bm in sub.items():
            bmesh.ops.transform(bm, matrix=T((x, y, 0.55)) @ rot("Y", tx) @ rot("X", ty), verts=bm.verts)
            relief.join(p(c), bm)
    cloth_ = [(-0.62, -0.42), (-0.2, -0.62)]
    for i, x in enumerate((-0.62, -0.5, -0.38, -0.26)):  # torchon à carreaux qui dépasse
        y = -math.sqrt(max(0, 0.77 ** 2 - x * x))
        for j in range(4):
            box(p("White" if (i + j) % 2 else "Red"), (x, y - 0.02 + 0.045 * j * 0.6, 0.72 - 0.1 * j), (0.125, 0.035, 0.105), I, rot("Z", 38 - 14 * i))


def carquois(p):  # carquois de cuir, flèches et arc
    m = rot("Y", 12)
    lathe(p("Leather"), [(0, 0), (0.0, 0.1), (0.1, 0.2), (0.5, 0.27), (1.3, 0.34), (1.32, 0)], m, 14)
    for z, r in ((0.12, 0.215), (0.62, 0.29), (1.22, 0.345)):
        revolve(p("Gold"), [(z, r - 0.03), (z, r + 0.02), (z + 0.08, r + 0.028), (z + 0.08, r - 0.03)], m, 14)
    for i in range(7):  # couture et feuille gravée
        rod(p("Cream"), m @ V((0.1, -0.29 - 0.006 * i, 0.72 + 0.07 * i)), m @ V((0.17, -0.27 - 0.006 * i, 0.75 + 0.07 * i)), 0.012, 0.012, 3)
    slab(p("Rune"), [(0, 0.0), (0.09, 0.14), (0.07, 0.26), (0, 0.38), (-0.07, 0.26), (-0.09, 0.14)], 0.05, m @ T((-0.05, -0.3, 0.7)) @ rot("X", 5))
    rng = random.Random(2)
    for i, (x, y) in enumerate(((0, -0.16), (-0.17, -0.08), (0.17, -0.06), (-0.08, 0.1), (0.1, 0.12), (0.01, 0.02))):  # flèches
        top = V((x * 1.8, y * 1.8, 1.92 + 0.1 * (i % 3)))
        a = m @ V((x, y, 1.2))
        b = m @ top
        rod(p("Wood"), a, b, 0.02, 0.02, 5)
        d = (b - a).normalized()
        for k in range(3):
            s = (rot("Z", 120 * k + 25 * i) @ V((1, 0, 0))).normalized()
            fin(p("Red" if i % 2 else "White"), [b - d * 0.4 + s * 0.02, b - d * 0.3 + s * 0.06, b - d * 0.06 + s * 0.07, b - d * 0.02 + s * 0.08], [0.01, 0.06, 0.065, 0.03], s, 0.012)
        bille(p, "Gold", b, 0.03, 5, 3)
    q = T((0.05, 0.3, 1.02)) @ rot("Y", -34)  # arc
    arc = [(0.0, -1.18), (0.2, -1.05), (0.36, -0.7), (0.34, -0.3), (0.24, 0), (0.34, 0.3), (0.36, 0.7), (0.2, 1.05), (0.0, 1.18)]
    pts = smooth([(-u, 0, v) for u, v in arc], 2)
    tube(p("Wood"), [q @ V(v) for v in pts], 0, 0, 6, rads=[0.025 + 0.045 * math.sin(math.pi * i / (len(pts) - 1)) for i in range(len(pts))])
    rod(p("Cream"), q @ V((0, 0, -1.17)), q @ V((0, 0, 1.17)), 0.01, 0.01, 4)
    tube(p("Leather"), [q @ V((-u, 0, v)) for u, v in ((0.28, -0.15), (0.24, 0), (0.28, 0.15))], 0.085, 0.085, 7)
    for s in (-1, 1):
        for t in (0.62, 0.8):
            feuille(p, q @ V((-0.34, -0.03, s * t)), 0.22, 200 if s > 0 else 160, 0.5)
    tube(p("Leather"), [m @ V(v) for v in smooth([(-0.34, 0, 1.24), (-0.62, -0.06, 0.9), (-0.5, -0.05, 0.42), (-0.2, 0, 0.22)])], 0.035, 0.035, 5)  # sangle


def harpe(p):  # harpe de bois vivant
    lathe(p("Stone"), [(-0.3, 0), (-0.3, 0.17), (-0.24, 0.3), (-0.13, 0.7), (-0.03, 0.76), (0.03, 0.74), (0.03, 0)], T((0.4, 0, 0)), 16)  # dalle ronde gravée
    lathe(p("Gold"), [(0.0, 0.6), (0.045, 0.62), (0.045, 0.67), (0.0, 0.69)], T((0.4, 0, 0)), 16)
    for a, r in ((205, 0.2), (338, 0.17), (90, 0.22)):  # mousse du bord
        ball(p("Moss"), V(polar(a, 0.66, 0.02)) + V((0.4, 0, 0)), (r, r * 0.7, 0.06), segs=8, rings=4)
    fougere(p, (0.4 + 0.5, -0.45, 0.02), 0.18, 5, 20)
    m = rot("Z", 0)
    frame = smooth([(0.62, 0, 0.32), (0.86, 0, 1.0), (0.94, 0, 1.6), (0.72, 0, 1.92), (0.3, 0, 1.82), (-0.1, 0, 1.86), (-0.52, 0, 2.12), (-0.74, 0, 2.02), (-0.7, 0, 1.84)], 3)
    tube(p("Wood"), frame, 0, 0, 8, rads=[lerp([(0, 0.13), (0.5, 0.09), (0.85, 0.08), (1, 0.035)], i / (len(frame) - 1)) for i in range(len(frame))])
    body = [(-0.62, 0, 1.86, 0.1, 0.08), (-0.46, 0, 1.4, 0.15, 0.1), (-0.2, 0, 0.92, 0.2, 0.12), (0.14, 0, 0.5, 0.24, 0.15), (0.44, 0, 0.27, 0.2, 0.15), (0.66, 0, 0.24, 0.12, 0.14)]
    loft(p("Wood"), [[(x - rz * math.sin(a) * 0.88, ry * math.cos(a), z - rz * math.sin(a) * 0.47) for a in (2 * math.pi * k / 10 for k in range(10))] for x, _, z, ry, rz in body])
    for i in range(13):  # cordes de lumière
        t = i / 12
        a = V((-0.46 + 1.08 * t, 0, lerp([(-0.62, 1.95), (-0.46, 1.6), (-0.2, 1.1), (0.14, 0.72), (0.44, 0.48), (0.66, 0.4)], -0.46 + 1.08 * t)))
        x = -0.44 + 1.2 * t
        b = V((x, 0, min((abs(q.x - x), q.z) for q in map(V, frame) if q.z > 1.7)[1]))
        rod(p("String"), a, b, 0.013, 0.013, 4)
        bille(p, "Gold", b + V((0, -0.06, 0)), 0.03, 5, 3)
    with peau(p, "Bark", 560, 0.032, 1) as b:  # pied : quatre racines qui se posent
        ball(b, (0.44, 0, 0.26), (0.34, 0.24, 0.16))
        for q in ((-0.02, -0.12, 0.05), (1.0, -0.08, 0.06), (0.62, 0.36, 0.05), (0.42, -0.42, 0.05)):
            limb(b, (0.44, 0, 0.22), V((0.44, 0, 0.24)).lerp(V(q), 0.6), q, r0=0.13, r1=0.05, segs=6)
    for i in range(3, len(frame) - 2, 3):  # feuillage du cadre
        q = V(frame[i])
        for e in (-1, 1):
            feuille(p, q + V((0, -0.05, 0.05)), 0.27, 90 + e * 55 + 20 * i, 0.55)
    for x, z in ((0.92, 1.35), (0.56, 1.93), (-0.3, 2.05)):  # fleurs
        for k in range(5):
            bille(p, "White", (x + 0.07 * math.cos(1.257 * k), -0.12, z + 0.07 * math.sin(1.257 * k)), 0.05, 5, 3)
        bille(p, "Gold", (x, -0.16, z), 0.036, 5, 3)
    for u, w in ((0.16, 0.12), (0.42, 0.16), (0.68, 0.2)):  # filets d'or sur la caisse
        q = V((-0.62 + 1.2 * u, 0, lerp([(0, 1.86), (0.2, 1.4), (0.42, 0.92), (0.7, 0.5), (1, 0.27)], u)))
        band(p("Gold"), w * 0.75, w * 1.12, 0.022, T(q) @ rot("Y", 60 + 20 * u) @ rot("Z", 90) @ rot("X", 90) @ rot("X", 90), 12, 4)


def herisson(p):
    socle(p("Bark"), 0.86, 0.62, 0.32, seed=4)  # motte couverte de feuilles mortes
    rng = random.Random(8)
    for i in range(22):
        q = polar(360 * i / 22 + rng.uniform(-9, 9), 1)
        k = rng.uniform(0.7, 0.98)
        feuille(p, (q.x * 0.84 * k, q.y * 0.6 * k, -0.005), rng.uniform(0.22, 0.32), rng.uniform(0, 360), rng.uniform(0.1, 0.35), 0.3, ("Autumn", "Red", "Gold")[i % 3])
    with peau(p, "Skin", 700, 0.03, 2) as b:
        ball(b, (0.12, 0, 0.62), (0.74, 0.52, 0.5))
        ball(b, (-0.56, 0, 0.5), (0.34, 0.33, 0.32))
        limb(b, (-0.7, 0, 0.48), (-1.08, 0, 0.44), r0=0.2, r1=0.075, segs=9)
        for x, s in ((-0.4, -1), (-0.44, 1), (0.42, -1), (0.4, 1)):
            limb(b, (x, s * 0.26, 0.26), (x - 0.04, s * 0.3, 0.06), r0=0.12, r1=0.09, segs=7)
        for s in (-1, 1):
            ball(b, (-0.5, s * 0.26, 0.78), (0.06, 0.09, 0.1))
    bille(p, "Dark", (-1.14, 0, 0.46), 0.075, 8, 6)
    for s in (-1, 1):
        bille(p, "Dark", (-0.79, s * 0.2, 0.6), 0.055, 8, 6)
        bille(p, "White", (-0.81, s * 0.235, 0.625), 0.017, 4, 3)
    n = 0
    for i in range(290):  # piquants
        t = (i + 0.5) / 290
        z, a = 1 - 1.75 * t, 2.39996 * i
        r = math.sqrt(max(0, 1 - z * z))
        d = V((r * math.cos(a), r * math.sin(a), z))
        if d.x < -0.8 or d.z < -0.4 or (d.x < -0.3 and d.z < 0.25 - 0.3 * (d.x + 0.3) * 4):
            continue
        q = V((0.12 + 0.7 * d.x, 0.49 * d.y, 0.62 + 0.47 * d.z))
        e = (V((d.x / 0.74, d.y / 0.52, d.z / 0.5)).normalized() + V((0.35, 0, 0.12))).normalized()
        rod(p("Spike" if i % 3 else "Tip"), q, q + e * 0.34, 0.062, 0.004, 3)
        n += 1
    m = T((0.2, -0.12, 1.24))  # pomme et feuille piquées
    lathe(p("Red"), [(-0.2, 0), (-0.21, 0.08), (-0.13, 0.2), (0.04, 0.25), (0.16, 0.19), (0.2, 0.09), (0.15, 0)], m, 12)
    rod(p("Dark"), m @ V((0, 0, 0.14)), m @ V((0.03, 0, 0.32)), 0.018, 0.022, 4)
    feuille(p, m @ V((0.02, 0, 0.24)), 0.26, 10, 0.3)
    fin(p("Autumn"), [(0.42, -0.5, 0.95), (0.56, -0.62, 1.08), (0.78, -0.64, 1.16), (0.96, -0.6, 1.14)], [0.02, 0.12, 0.1, 0.004], (-0.4, 0, 1), 0.02)  # une feuille piquée
    rod(p("Dark"), (0.36, -0.44, 0.9), (0.45, -0.54, 0.97), 0.012, 0.016, 4)


def tambour(p):  # tambour du chaman, en gobelet
    lathe(p("Wood"), [(0, 0), (0.0, 0.26), (0.06, 0.32), (0.3, 0.2), (0.55, 0.2), (0.85, 0.46), (1.3, 0.62), (1.34, 0)], segs=18)
    lathe(p("Skin"), [(1.26, 0.6), (1.26, 0.655), (1.36, 0.65), (1.4, 0.58), (1.41, 0)], segs=18)
    revolve(p("Dark"), [(1.18, 0.56), (1.18, 0.65), (1.26, 0.67), (1.26, 0.56)], segs=18)
    revolve(p("Gold"), [(0.52, 0.17), (0.52, 0.25), (0.6, 0.27), (0.6, 0.17)], segs=14)
    for i in range(14):  # cordes en zigzag
        a = 360 * i / 14
        for e in (-1, 1):
            path(p("Cream"), [polar(a, 0.655, 1.2), polar(a + e * 6.4, 0.6, 0.95), polar(a + e * 12.8, 0.27, 0.57)], 0.014, 3)
    for i in range(3):  # triangles de lumière sur le pied et la peau
        lathe(p("Rune"), [(0, 0), (0, 0.045), (0.03, 0.03), (0.03, 0)], T(polar(230 + 40 * i, 0.32, 0.07)), 5)
    for r, n in ((0.42, 10), (0.18, 0)):
        if n:
            for k in range(n):
                bille(p, "Rune", polar(36 * k, r, 1.41), (0.045, 0.045, 0.015), 6, 3)
        else:
            revolve(p("Rune"), [(1.4, r - 0.02), (1.4, r + 0.02), (1.425, r + 0.02), (1.425, r - 0.02)], segs=14)
    for a, z in ((215, 1.2), (240, 1.18), (300, 1.2), (326, 1.18), (30, 1.2), (150, 1.2)):  # plumes et perles
        d = polar(a, 1)
        q = d * 0.68 + V((0, 0, z))
        bille(p, "Rune", q, 0.045)
        fin(p("Red" if a % 4 else "White"), [q, q + d * 0.07 + V((0, 0, -0.2)), q + d * 0.05 + V((0, 0, -0.42)), q + d * 0.02 + V((0, 0, -0.52))], [0.02, 0.07, 0.055, 0.004], d.cross(V((0, 0, 1))), 0.014)
    for s, turn in ((-1, 28), (1, -40)):  # mailloches
        m = T((s * 0.1, -0.06 * s, 1.5)) @ rot("Z", turn) @ rot("Y", s * 9)
        rod(p("Bone"), m @ V((-s * 0.5, 0, 0.02)), m @ V((s * 0.72, 0, 0.05)), 0.03, 0.03, 6)
        ball(p("Leather"), m @ V((-s * 0.5, 0, 0.03)), (0.13, 0.1, 0.1), segs=9, rings=6)
        for k in range(3):
            band(p("Red"), 0.034, 0.034, 0.018, m @ T((s * (0.4 + 0.08 * k), 0, 0.045)) @ rot("Y", 90), 7, 3)


def renard(p):
    socle(p("Bark"), 0.96, 0.86, 0.56, (0.18, -0.06), (0.08, 0), 6, 18, 0.04, 0.3)  # assis sur une vieille souche coupée
    lathe(p("Heart"), [(-0.01, 0), (-0.01, 0.88), (0.02, 0.86), (0.02, 0)], T((0.18, -0.06, 0)) @ Matrix.Diagonal((1, 0.89, 1, 1)), 18)
    for r in (0.34, 0.58, 0.78):
        revolve(p("Ring"), [(0.015, r), (0.026, r), (0.026, r + 0.025), (0.015, r + 0.025)], T((0.18, -0.06, 0)) @ Matrix.Diagonal((1, 0.89, 1, 1)), 16)
    for a, r in ((228, 0.19), (300, 0.13)):
        ball(p("Moss"), (0.18 + 0.86 * math.cos(math.radians(a)), -0.06 + 0.78 * math.sin(math.radians(a)), 0.0), (r, r * 0.6, 0.07), segs=8, rings=4)
    with peau(p, "Fur", 1500, 0.026, 2) as b:
        ball(b, (0, 0.12, 0.62), (0.35, 0.4, 0.48))
        ball(b, (0, -0.1, 0.88), (0.28, 0.27, 0.34))
        limb(b, (0, -0.08, 1.0), (0, -0.16, 1.36), r0=0.23, r1=0.2, segs=10)
        ball(b, (0, -0.2, 1.46), (0.31, 0.27, 0.24))
        limb(b, (0, -0.36, 1.4), (0, -0.74, 1.33), r0=0.16, r1=0.06, segs=9)
        for s in (-1, 1):
            ball(b, (s * 0.27, 0.12, 0.33), (0.2, 0.34, 0.29))
            limb(b, (s * 0.15, -0.24, 0.8), (s * 0.13, -0.32, 0.4), r0=0.12, r1=0.085, segs=8)
            limb(b, (s * 0.3, -0.12, 0.12), (s * 0.3, -0.34, 0.08), r0=0.1, r1=0.09, segs=7)
            rod(b, (s * 0.18, -0.12, 1.58), (s * 0.3, -0.1, 2.02), 0.14, 0.02, 7)
        tube(b, smooth([(0.1, 0.44, 0.3), (0.5, 0.46, 0.22), (0.78, 0.16, 0.26), (0.72, -0.24, 0.3)]), 0, 0, 9, rads=[0.1, 0.13, 0.17, 0.2, 0.22, 0.24, 0.25, 0.24, 0.23, 0.2])
    ball(p("Cream"), (0, -0.2, 0.9), (0.2, 0.2, 0.33), segs=12, rings=8)  # plastron
    tine(p("Cream"), (0.72, -0.22, 0.31), (0.6, -0.46, 0.32), (0.42, -0.6, 0.36), r0=0.2, r1=0.02, segs=9)  # bout de la queue
    for s in (-1, 1):
        ball(p("Cream"), (s * 0.1, -0.42, 1.355), (0.115, 0.17, 0.075), segs=9, rings=6)
        limb(p("Dark"), (s * 0.13, -0.32, 0.42), (s * 0.13, -0.35, 0.09), r0=0.095, r1=0.09, segs=8)
        ball(p("Dark"), (s * 0.13, -0.41, 0.065), (0.1, 0.14, 0.07), segs=8, rings=5)
        slab(p("Dark"), [(-0.065, 0), (0.065, 0), (0.0, 0.27)], 0.03, T((s * 0.215, -0.245, 1.65)) @ rot("Y", s * 15) @ rot("X", -18))
        ball(p("Eye"), (s * 0.135, -0.44, 1.52), (0.055, 0.03, 0.045), segs=8, rings=5)
        ball(p("Dark"), (s * 0.14, -0.462, 1.52), (0.026, 0.02, 0.04), segs=6, rings=4)
        fin(p("Dark"), [(s * 0.06, -0.465, 1.535), (s * 0.14, -0.445, 1.572), (s * 0.23, -0.37, 1.585)], [0.006, 0.013, 0.004], (0, -0.4, 1), 0.012)
    ball(p("Dark"), (0, -0.79, 1.345), (0.055, 0.045, 0.045), segs=8, rings=5)
    for q, l, t in (((-0.3, -0.42, 0.05), 0.34, 200), ((-0.4, -0.2, 0.05), 0.3, 170), ((0.3, -0.62, 0.05), 0.3, -40)):
        feuille(p, q, l, t, 0.3, 0.28, "Autumn")


# --- Paliers 19 à 32 -----------------------------------------------------------------------------------------------------
# Signes inventés, à la place des vraies runes de objets.RUNES (l'une d'elles, « algiz », est reprise par des groupes extrémistes).
SIGNES = [[((-0.34, -0.2), (0.34, -0.2)), ((0.34, -0.2), (0, 0.36)), ((0, 0.36), (-0.34, -0.2)), ((-0.24, -0.42), (0.24, -0.42))],
          [((0, -0.28), (0.3, 0.06)), ((0.3, 0.06), (0, 0.4)), ((0, 0.4), (-0.3, 0.06)), ((-0.3, 0.06), (0, -0.28)), ((-0.2, -0.44), (0.2, -0.44))],
          [((-0.32, -0.32), (0.32, -0.32)), ((0.32, -0.32), (0.32, 0.32)), ((0.32, 0.32), (-0.32, 0.32)), ((-0.32, 0.32), (-0.32, -0.04)), ((-0.32, -0.04), (0.04, -0.04))]]


def vieille(i: int):
    """Une des pierres validées en décembre (entrainement.forest_2 à 7), ramenée à un rayon de 1."""
    def draw(p):
        import entrainement as e
        inner, runes = {}, e.o.RUNES
        e.o.RUNES = SIGNES
        try:
            getattr(e, f"forest_{i}")(lambda c: inner.setdefault(c, bmesh.new()))
        finally:
            e.o.RUNES = runes
        for c, bm in inner.items():
            bmesh.ops.transform(bm, matrix=Matrix.Scale(2 / e.wide({6: 55, 7: 59}.get(i, 10 * i)), 4), verts=bm.verts)
            relief.join(p(c), bm)
    return draw


def rondin(p, m, l: float, r: float, segs: int = 9):
    """Rondin couché le long de X de m, bouts clairs."""
    m = m @ rot("Y", 90)
    lathe(p("Bark"), [(-l / 2, 0), (-l / 2, r), (l / 2, r), (l / 2, 0)], m, segs)
    for s in (-1, 1):
        lathe(p("Heart"), [(-0.012, 0), (-0.012, r * 0.84), (0.012, r * 0.8), (0.012, 0)], m @ T((0, 0, s * (l / 2 + 0.008))), segs)
        revolve(p("Bark"), [(-0.004, r * 0.42), (-0.004, r * 0.52), (0.004, r * 0.52), (0.004, r * 0.42)], m @ T((0, 0, s * (l / 2 + 0.022))), segs)


def charrette(p):
    for i in range(9):  # plancher de rondins refendus, empilés en croix jusqu'au dos
        box(p("Wood" if i % 2 else "Bark"), (-0.62 + 0.18 * i, 0, -0.045), (0.165, 1.5 - 0.06 * (i % 3), 0.09))
    for y in (-0.46, 0, 0.46):
        box(p("Bark"), (0.1, y, -0.135), (1.3, 0.16, 0.09))
    for x in (-0.2, 0.4):
        box(p("Wood"), (x, 0, -0.225), (0.16, 0.78, 0.09))
    for y in (-0.13, 0.13):
        box(p("Bark"), (0.1, y, -0.315), (0.6, 0.17, 0.09))
    box(p("Wood"), (0.1, 0, -0.39), (0.34, 0.36, 0.07))
    for y in (-0.5, 0.5):  # deux grandes roues : elles seules touchent le dos
        wheel(p, T((0.1, y, 0.53)) @ rot("X", 90), 0.53, 0.085, 8, "Dark", "Wood", "Gold")
    rod(p("Dark"), (0.1, -0.62, 0.53), (0.1, 0.62, 0.53), 0.055, 0.055, 6)
    for i in range(5):  # plancher et ridelles
        box(p("Wood"), (0.02, -0.32 + 0.16 * i, 0.72), (1.7, 0.145, 0.06))
    for y in (-1, 1):
        for z, l in ((0.86, 1.72), (1.05, 1.8)):
            box(p("Wood"), (0.02, y * (0.41 + (z - 0.8) * 0.3), z), (l, 0.045, 0.12))
        for x in (-0.72, -0.25, 0.25, 0.75):
            beam(p("Bark"), (x, y * 0.4, 0.68), (x * 1.03, y * 0.55, 1.2), 0.07)
        tube(p("Wood"), smooth([(-0.7, y * 0.3, 0.7), (-1.1, y * 0.28, 0.72), (-1.55, y * 0.24, 0.9)]), 0.05, 0.04, 6)
    rod(p("Bark"), (-1.42, -0.32, 0.85), (-1.42, 0.32, 0.85), 0.04, 0.04, 6)
    for row, z in ((3, 0.93), (2, 1.19), (1, 1.45)):  # le chargement
        for i in range(row):
            rondin(p, T((0.04 + 0.05 * ((i + row) % 2), (i - (row - 1) / 2) * 0.31, z)), 1.9 - 0.08 * (3 - row), 0.155)
    for x in (-0.45, 0.55):  # cordes
        path(p("Cream"), [(x, -0.56, 1.08), (x, -0.47, 1.12), (x, -0.3, 1.34), (x, -0.12, 1.6), (x, 0.12, 1.6), (x, 0.3, 1.34), (x, 0.47, 1.12), (x, 0.56, 1.08)], 0.028, 5)
    for x, y, z, r in ((-0.1, -0.05, 1.6, 0.17), (0.12, 0.02, 1.61, 0.13), (-0.62, -0.33, 1.08, 0.12)):
        bille(p, "Moss", (x, y, z), (r * 1.3, r, r * 0.4), 8, 4)
    champi(p, (-0.08, -0.05, 1.63), 0.3)
    champi(p, (0.12, -0.08, 1.63), 0.2)
    fougere(p, (0.3, 0, 1.6), 0.2, 4, 40)
    rod(p("Dark"), (0.88, -0.44, 1.12), (1.06, -0.46, 1.16), 0.02, 0.02, 4)
    lanterne(p, (1.04, -0.46, 0.96), 0.11)


def moellon(bm, w: float, d: float, h: float, m):
    """Pierre de maçonnerie, façade cassée vers -Y (20 triangles)."""
    def ring(y, k):
        return [(-w / 2 * k, y, -h / 2 * k), (w / 2 * k, y, -h / 2 * k), (w / 2 * k, y, h / 2 * k), (-w / 2 * k, y, h / 2 * k)]
    loft(bm, [ring(d / 2, 0.98), ring(-d * 0.25, 1.0), ring(-d / 2, 0.8)], m)


def puits(p):  # puits aux souhaits
    rng = random.Random(4)
    for j, (z, r, n) in enumerate(((0.1, 0.3, 7), (0.28, 0.42, 9), (0.46, 0.53, 11), (0.64, 0.6, 12), (0.82, 0.63, 12))):  # pierres, de plus en plus serrées vers le bas
        for i in range(n):
            a = 360 * (i + 0.5 * (j % 2)) / n + rng.uniform(-2, 2)
            w = 2 * math.pi * r / n
            moellon(p("Stone" if rng.random() < 0.7 else "Pale"), w * 0.97, 0.2, 0.18, T(polar(a, r * rng.uniform(0.97, 1.03), z)) @ rot("Z", a + 90))
    lathe(p("Dark"), [(0, 0), (0.02, 0.26), (0.5, 0.52), (0.85, 0.58), (0.86, 0)], segs=12)
    revolve(p("Pale"), [(0.9, 0.52), (0.9, 0.76), (1.0, 0.78), (1.0, 0.5)], segs=14)
    lathe(p("Glow"), [(0.9, 0), (0.9, 0.53), (0.95, 0.53), (0.96, 0)], segs=14)
    for s in (-1, 1):
        beam(p("Wood"), (s * 0.6, 0, 0.9), (s * 0.6, 0, 1.78), 0.11)
        beam(p("Wood"), (s * 0.6, 0, 1.5), (s * 0.34, 0, 1.76), 0.07)
        tube(p("Bark"), [(s * 0.68, -0.02, 0.95), (s * 0.7, -0.08, 1.2), (s * 0.63, -0.09, 1.45)], 0.02, 0.014, 4)
    rod(p("Bark"), (-0.6, 0, 1.38), (0.78, 0, 1.38), 0.065, 0.065, 8)  # treuil, manivelle, corde
    path(p("Dark"), [(0.76, 0, 1.38), (0.8, 0, 1.38), (0.8, -0.14, 1.28), (0.92, -0.14, 1.28)], 0.022, 5)
    for x in (-0.08, -0.02, 0.04):
        band(p("Cream"), 0.075, 0.075, 0.028, T((x, 0, 1.38)) @ rot("Y", 90), 8, 4)
    rod(p("Cream"), (0.0, -0.06, 1.38), (0.0, -0.06, 1.24), 0.016, 0.016, 4)
    m = T((0.0, -0.06, 1.0))  # seau plein de pièces
    lathe(p("Wood"), [(0, 0), (0, 0.1), (0.2, 0.14), (0.2, 0)], m, 9)
    for z, r in ((0.04, 0.115), (0.15, 0.14)):
        band(p("Dark"), r, r, 0.014, m @ T((0, 0, z)), 9, 3)
    path(p("Dark"), [m @ V(q) for q in ((-0.14, 0, 0.18), (-0.09, 0, 0.26), (0, 0, 0.29), (0.09, 0, 0.26), (0.14, 0, 0.18))], 0.012, 3)
    for i in range(7):
        disc(p("Gold"), m @ V((0.08 * math.cos(2.4 * i), 0.08 * math.sin(2.4 * i), 0.2 + 0.012 * i)), (0.3 * math.cos(i), -0.3, 1), 0.05, 0.02, 8)
    for a in (238, 262, 300, 322):  # pièces au bord
        disc(p("Gold"), polar(a, 0.66, 1.015), (0, 0, 1), 0.055, 0.025, 8)
    for s in (-1, 1):  # toit de bardeaux
        side = T((0, 0, 2.2)) @ (rot("Y", 42) if s > 0 else rot("Z", 180) @ rot("Y", 42))
        box(p("Wood"), (0.52, 0, 0), (1.08, 1.0, 0.045), side)
        for j in range(5):
            for i in range(5):
                k = i + 0.5 * (j % 2)
                if k <= 4.4:
                    box(p("Red" if (3 * i + j) % 4 else "Tile"), (0.14 + 0.21 * j, -0.44 + 0.21 * k, 0.045), (0.25, 0.19, 0.035), side, rot("Y", 4) @ rot("Z", rng.uniform(-4, 4)))
    beam(p("Wood"), (0, -0.56, 2.22), (0, 0.56, 2.22), 0.09)
    slab(p("Wood"), [(-0.62, 1.68), (0.62, 1.68), (0, 2.18)], 0.08, T((0, -0.36, 0)))
    bille(p, "Moss", (-0.36, -0.1, 1.98), (0.2, 0.22, 0.07), 8, 4)
    racines(p, 0.5, 0.34, 7, 0.05, 2, "Bark")
    lierre(p, [(-0.6, -0.36, 0.62), (-0.66, -0.3, 0.86), (-0.68, -0.12, 1.05), (-0.66, -0.08, 1.3), (-0.64, -0.08, 1.55)], 0.13, 0.02)
    lierre(p, [(0.3, -0.6, 0.35), (0.42, -0.58, 0.6), (0.36, -0.68, 0.85), (0.44, -0.66, 0.98)], 0.12, 0.018)


def canoe(p):  # canoë d'écorce porté par une vague
    n = 22
    out, ins = [], []
    for i in range(n + 1):
        u = -1 + 2 * i / n
        x = 1.5 * u
        w = 0.36 * (1 - abs(u) ** 2.6) + 0.012
        low, top = 0.62 + 0.3 * abs(u) ** 4, 1.02 + 0.42 * abs(u) ** 3.2
        arcs = [math.pi * k / 6 for k in range(7)]
        out.append([(x, w * math.cos(a), top - (top - low) * math.sin(a) ** 0.8) for a in arcs])
        ins.append([(x * 0.985, max(0.004, w - 0.035) * math.cos(a), top + 0.004 - (top - low - 0.05) * math.sin(a) ** 0.8) for a in reversed(arcs)])
    loft(p("Birch"), [a + b for a, b in zip(out, ins)])
    for k, c in ((0, "Wood"), (6, "Wood")):  # plats-bords
        tube(p(c), [V(r[k]) + V((0, 0, 0.012)) for r in out], 0.03, 0.03, 5)
    for u in (-0.62, -0.36, -0.1, 0.16, 0.42, 0.66):  # coutures et marques de l'écorce
        i = round((u + 1) * n / 2)
        path(p("Dark"), [V(q) * 1.0 + V((0, -0.006, 0)) for q in out[i][3:]], 0.012, 3)
    for i, u in enumerate((-0.5, -0.23, 0.03, 0.29, 0.55)):
        slab(p("Red"), [(-0.075, 0), (0, -0.09), (0.075, 0), (0, 0.09)], 0.03, T((1.5 * u, -0.36 * (1 - abs(u) ** 2.6) * 0.97 - 0.004, 0.86 + 0.1 * abs(u) ** 3)))
    for x in (-0.75, 0.0, 0.75):
        box(p("Wood"), (x, 0, 1.03 + 0.03 * abs(x)), (0.13, 0.62 - 0.12 * abs(x), 0.035))
    m = T((0.38, 0, 1.12))  # couverture roulée, panier, pagaies
    lathe(p("Red"), [(-0.24, 0), (-0.24, 0.13), (0.24, 0.13), (0.24, 0)], m @ rot("X", 90), 10)
    for y in (-0.12, 0.12):
        band(p("Cream"), 0.132, 0.132, 0.018, m @ T((0, y, 0)) @ rot("X", 90), 10, 3)
    for s in (-1, 1):
        a, b = V((-0.75 * s - 0.1, 0.12 * s, 1.05)), V((0.62 * s - 0.1, -0.18 * s, 1.95))
        d = (b - a).normalized()
        rod(p("Wood"), a, b, 0.03, 0.03, 6)
        fin(p("Wood"), [b - d * 0.03, b + d * 0.12, b + d * 0.36, b + d * 0.5], [0.03, 0.12, 0.13, 0.05], (0, 0, 1) if abs(d.z) < 0.4 else (1, 0, -0.6), 0.03)
        fin(p("Red"), [b + d * 0.37, b + d * 0.5, b + d * 0.515], [0.134, 0.058, 0.03], (0, 0, 1) if abs(d.z) < 0.4 else (1, 0, -0.6), 0.034)
    path(p("Dark"), smooth([(-1.4, 0, 1.38), (-1.5, 0, 1.66), (-1.66, 0, 1.68)]), 0.022, 5)  # lanterne de proue
    lanterne(p, (-1.67, 0, 1.5), 0.115)
    fougere(p, (-0.36, 0, 1.03), 0.24, 5, 10)
    with peau(p, "Water", 760, 0.035, 2) as b:  # la vague
        limb(b, (0, 0, 0.06), (0.05, 0, 0.3), (0, 0, 0.62), r0=0.12, r1=0.4, segs=10)
        ball(b, (0, 0, 0.64), (0.98, 0.3, 0.15))
        for s in (-1, 1):
            limb(b, (s * 0.5, -0.05, 0.6), (s * 1.0, -0.14, 0.66), (s * 1.3, -0.16, 0.9), (s * 1.2, -0.2, 1.08), r0=0.2, r1=0.045, segs=7)
            limb(b, (s * 0.2, -0.24, 0.5), (s * 0.45, -0.42, 0.56), (s * 0.56, -0.46, 0.74), r0=0.14, r1=0.04, segs=6)
    for x, y, z, r in ((1.2, -0.22, 1.12, 0.07), (1.08, -0.24, 1.17, 0.045), (-1.2, -0.22, 1.12, 0.07), (-1.06, -0.26, 1.18, 0.05), (0.56, -0.48, 0.79, 0.06), (-0.56, -0.48, 0.79, 0.06), (0.44, -0.5, 0.84, 0.035), (1.36, -0.2, 1.0, 0.04)):
        bille(p, "White", (x, y, z), r, 6, 4)


def souche(p):  # vieille souche aménagée : échelle, porte, balcon
    prof = [(0.0, 0.2), (0.2, 0.42), (0.45, 0.56), (0.9, 0.5), (1.35, 0.5)]
    rng = random.Random(9)
    segs = 18
    wob = [1 + rng.uniform(-0.05, 0.05) for _ in range(segs)]
    crown = [1.5 + 0.5 * max(0, math.sin(math.radians(20 * i + 20))) + (0.24 if i % 3 == 0 else -0.06 * (i % 3)) + rng.uniform(-0.05, 0.08) for i in range(segs)]  # bord cassé, plus haut derrière
    rings = [[polar(20 * i, r * wob[i], z) for i in range(segs)] for z, r in prof] + [[polar(20 * i, 0.52 * wob[i], crown[i]) for i in range(segs)],
                                                                                     [polar(20 * i, 0.4 * wob[i], crown[i] - 0.05) for i in range(segs)], [polar(20 * i, 0.38, 1.3) for i in range(segs)]]
    loft(p("Bark"), [[(0, 0, 0)]] + rings + [[(0, 0, 1.3)]])
    for i in range(segs):  # côtes de l'écorce
        if i % 2 and i not in (13,):
            tube(p("Bark"), [polar(20 * i, lerp(prof, z) * wob[i] + 0.012, z) for z in (0.18, 0.5, 0.95, 1.3)] + [polar(20 * i, 0.52 * wob[i], crown[i] - 0.04)], 0.05, 0.035, 4)
    lathe(p("Heart"), [(1.28, 0), (1.28, 0.41), (1.34, 0.41), (1.35, 0)], segs=14)
    racines(p, 0.62, 0.42, 9, 0.085, 7)
    porte(p, T((-0.04, -0.56, 0.44)) @ rot("X", -3), 0.3, 0.52, "Wood", "Red")
    for z, y in ((0.41, -0.68), (0.3, -0.72), (0.19, -0.68)):  # marches de champignons
        lathe(p("Cap"), [(-0.05, 0), (-0.02, 0.17), (0.03, 0.17), (0.05, 0)], T((-0.04 + (0.41 - z) * 1.3, y, z)), 9)
    fin(p("Leaf"), [(-0.04, -0.5, 1.13), (-0.04, -0.7, 1.12), (-0.04, -0.9, 1.0)], [0.12, 0.24, 0.02], (1, 0, 0), 0.03)  # auvent
    cadre(p, T((0.27, -0.45, 1.1)) @ rot("Z", 30), rond(0.12, 10), 0.05, 1.35)
    m = T((0.42, -0.3, 0.98)) @ rot("Z", 52)  # balcon sur le côté
    box(p("Wood"), (0, -0.12, -0.04), (0.56, 0.42, 0.05), m)
    for x in (-0.26, -0.09, 0.09, 0.26):
        rod(p("Wood"), m @ V((x, -0.31, -0.02)), m @ V((x, -0.31, 0.2)), 0.02, 0.02, 4)
    rod(p("Wood"), m @ V((-0.29, -0.31, 0.21)), m @ V((0.29, -0.31, 0.21)), 0.026, 0.026, 5)
    beam(p("Bark"), m @ V((0, -0.28, -0.05)), m @ V((0, 0.06, -0.36)), 0.06)
    a, b = V((0.8, -0.66, 0.12)), V((0.72, -0.56, 0.98))  # échelle
    for s in (-0.1, 0.1):
        rod(p("Wood"), a + V((s, 0, 0)), b + V((s, 0, 0.12)), 0.022, 0.022, 4)
    for i in range(6):
        q = a.lerp(b, (i + 0.5) / 6)
        rod(p("Wood"), q + V((-0.1, 0, 0)), q + V((0.1, 0, 0)), 0.018, 0.018, 4)
    tube(p("Dark"), [(0.12, 0.14, 1.3), (0.12, 0.14, 1.86), (0.2, 0.12, 2.0)], 0.06, 0.06, 7)  # tuyau de poêle
    lathe(p("Dark"), [(0, 0), (0, 0.11), (0.06, 0.1), (0.12, 0)], T((0.24, 0.12, 2.03)) @ rot("Y", 25), 8)
    for i, (x, z, r) in enumerate(((0.36, 2.2, 0.07), (0.48, 2.34, 0.1), (0.66, 2.46, 0.13))):
        bille(p, "White", (x, 0.12, z), r, 7, 5)
    tube(p("Bark"), smooth([(-0.42, 0, 1.4), (-0.72, 0, 1.62), (-0.86, 0, 1.94)]), 0.1, 0.035, 6)  # la branche qui vit encore
    for q, turn in (((-0.86, 0, 1.92), 200), ((-0.86, 0, 1.94), 320), ((-0.84, 0, 1.94), 80), ((-0.72, 0, 1.64), 170), ((-0.6, -0.04, 1.54), 260)):
        feuille(p, q, 0.46, turn, 0.4, 0.3)
    lanterne(p, (-0.84, 0, 1.5), 0.1)
    rod(p("Dark"), (-0.84, 0, 1.6), (-0.8, 0, 1.76), 0.01, 0.01, 3)
    for a, r, z, k in ((225, 0.56, 1.3, 0.13), (200, 0.52, 1.02, 0.11), (315, 0.52, 0.62, 0.13)):
        lathe(p("Cap"), [(-0.03, 0), (-0.02, k), (0.03, k * 0.9), (0.06, 0)], T(polar(a, r, z)), 8)
    for a, z, k in ((290, 1.43, 1.0), (240, 0.86, 0.8), (345, 0.5, 1.0), (205, 0.5, 0.9)):
        bille(p, "Moss", polar(a, 0.53, z), (0.2 * k, 0.13 * k, 0.1 * k), 8, 4)


def sanglier(p):  # il charge, défenses en avant
    socle(p("Earth"), 1.12, 0.64, 0.42, (0.27, 0), (0.12, 0), 9, 14, 0.08)  # terre labourée par ses défenses
    for x, y, r in ((1.0, -0.36, 0.24), (-0.55, -0.3, 0.2), (0.2, 0.46, 0.3)):
        ball(p("Moss"), (x, y, -0.02), (r, r * 0.6, 0.06), segs=9, rings=4)
    for x, y, h, a in ((1.12, -0.3, 0.24, 10), (-0.62, -0.24, 0.2, 40), (0.36, -0.5, 0.16, 0)):
        fougere(p, (x, y, 0), h, 5, a)
    with peau(p, "Fur", 1500, 0.03, 2) as b:
        ball(b, (-0.2, 0, 1.0), (0.62, 0.42, 0.56))
        ball(b, (0.5, 0, 0.92), (0.58, 0.36, 0.44))
        limb(b, (-0.5, 0, 1.0), (-0.95, 0, 0.84), (-1.34, 0, 0.62), r0=0.42, r1=0.15, segs=11)
        for s in (-1, 1):
            limb(b, (-0.36, s * 0.24, 0.75), (-0.62, s * 0.26, 0.44), (-0.5, s * 0.26, 0.12), r0=0.22, r1=0.075, segs=8)
            limb(b, (0.74, s * 0.2, 0.78), (0.86, s * 0.22, 0.42), (1.06, s * 0.22, 0.14), r0=0.25, r1=0.07, segs=8)
            rod(b, (-0.74, s * 0.22, 1.16), (-0.72, s * 0.4, 1.46), 0.13, 0.02, 6)
        tube(b, smooth([(1.02, 0, 1.1), (1.24, 0, 1.2), (1.3, 0, 1.02)]), 0.045, 0.03, 5)
    lathe(p("Skin"), [(0, 0), (0, 0.16), (0.06, 0.17), (0.09, 0.12), (0.09, 0)], T((-1.32, 0, 0.63)) @ rot("Y", -120), 10)  # groin
    for s in (-1, 1):
        bille(p, "Dark", (-1.42, s * 0.055, 0.585), (0.02, 0.03, 0.04), 6, 4)
        tine(p("Tusk"), (-1.12, s * 0.14, 0.58), (-1.22, s * 0.3, 0.62), (-1.24, s * 0.34, 0.86), r0=0.062, r1=0.01, segs=6)
        tine(p("Tusk"), (-1.0, s * 0.19, 0.62), (-1.06, s * 0.31, 0.68), (-1.05, s * 0.33, 0.82), r0=0.045, r1=0.01, segs=5)
        bille(p, "Eye", (-0.95, s * 0.27, 0.98), (0.05, 0.035, 0.035), 7, 4)
        fin(p("Dark"), [(-1.05, s * 0.25, 0.98), (-0.94, s * 0.3, 1.035), (-0.82, s * 0.3, 1.06)], [0.008, 0.024, 0.006], (0, s, 1), 0.02)
        for x, y, z, k in ((-0.5, 0.26, 0.07, 1), (1.08, 0.22, 0.08, 1)):  # sabots
            rod(p("Dark"), (x, s * y, z - 0.07), (x - 0.005, s * y, z + 0.09), 0.1, 0.075, 6)
    for i in range(26):  # crinière hérissée
        u = i / 25
        x = -0.86 + 1.5 * u
        z = lerp([(-0.86, 1.16), (-0.5, 1.4), (-0.2, 1.53), (0.2, 1.42), (0.64, 1.3)], x)
        for y in (-0.09, 0.05):
            rod(p("Dark"), (x, y, z - 0.09), (x + 0.2, y * 1.6, z + 0.26 * math.sin(math.pi * min(1, u * 0.8 + 0.2))), 0.055, 0.004, 3)
    for x, y, z, r in ((0.52, -0.3, 1.2, 0.16), (0.7, -0.27, 1.12, 0.1)):
        bille(p, "Moss", (x, y, z), (r, r * 0.6, r * 0.5), 7, 4)
    fougere(p, (0.56, -0.24, 1.26), 0.2, 4, 30)


def bloc_brut(bm, c, size, seed: int, turn: float = 0, tilt: float = 0, tip: float = 0.75):
    """Pierre levée : prisme irrégulier, plus étroit en haut."""
    rng = random.Random(seed)
    x, y, z = size
    base = [(a + rng.uniform(-9, 9), rng.uniform(0.9, 1.08)) for a in range(0, 360, 45)]
    rings = []
    for u, k in ((0, 0.86), (0.06, 1), (0.5, 0.97), (0.9, tip + 0.08), (1, tip - 0.1)):
        rings.append([(x / 2 * k * r * math.copysign(abs(math.cos(math.radians(a))) ** 0.6, math.cos(math.radians(a))) + rng.uniform(-0.02, 0.02) * x,
                       y / 2 * k * r * math.copysign(abs(math.sin(math.radians(a))) ** 0.6, math.sin(math.radians(a))) + rng.uniform(-0.02, 0.02) * y, z * u + rng.uniform(-0.02, 0.02) * z) for a, r in base])
    loft(bm, rings, T(c) @ rot("Z", turn) @ rot("Y", tilt))


def dolmen(p):
    terre(p, 0.98, 0.72, 0.62, 3)
    for c, size, seed, turn, tilt in (((-0.58, -0.12, 0.56), (0.42, 0.46, 0.98), 1, 12, 5), ((0.56, -0.16, 0.56), (0.46, 0.42, 0.96), 2, -8, -6), ((0.02, 0.42, 0.56), (0.7, 0.3, 0.92), 3, 0, 0)):
        bloc_brut(p("Slab"), c, size, seed, turn, tilt)
    hull(p("Slab"), [(-1.0, 1.52), (-0.9, 1.44), (0.1, 1.42), (0.86, 1.46), (1.02, 1.56), (0.98, 1.74), (0.6, 1.84), (-0.3, 1.88), (-0.88, 1.78)], -0.56, 0.58, 0.12, 0.88)
    hull(p("Moss"), [(-0.8, 1.76), (0.3, 1.8), (0.72, 1.76), (0.5, 1.87), (-0.3, 1.93), (-0.72, 1.86)], -0.5, 0.5, 0.1, 0.8)
    lathe(p("Glow"), [(0.6, 0), (0.6, 0.3), (0.66, 0.26), (0.67, 0)], T((0, -0.06, 0)), 12)  # le cercle qui s'éveille
    lathe(p("Glow"), [(0, 0), (0.12, 0.1), (0.34, 0.13), (0.62, 0.05), (0.72, 0)], T((0, -0.06, 0.8)), 6)
    for s, x, seed in ((-1, -0.57, 0), (1, 0.57, 1)):  # glyphes des montants
        for j, z in enumerate((0.8, 1.0, 1.2)):
            y = -0.37 if s < 0 else -0.385
            if (j + seed) % 2:
                slab(p("Rune"), [(-0.07, 0), (0, -0.07), (0.07, 0), (0, 0.07)], 0.06, T((x + s * 0.0, y, z)))
            else:
                slab(p("Rune"), [(-0.08, -0.05), (0.08, -0.05), (0, 0.08)], 0.06, T((x, y, z)))
    path(p("Rune"), [(-0.34, -0.575, 1.62), (-0.2, -0.58, 1.72), (-0.06, -0.58, 1.6), (0.08, -0.58, 1.72), (0.22, -0.58, 1.6), (0.36, -0.575, 1.7)], 0.022, 4)
    for x, y, h, t_ in ((-0.92, -0.3, 0.2, 20), (0.92, -0.22, 0.22, 60), (0.2, -0.58, 0.16, 0)):
        fougere(p, (x, y, 0.6), h, 5, t_)
    champi(p, (-0.3, -0.56, 0.6), 0.2)
    champi(p, (-0.42, -0.5, 0.6), 0.14)
    lierre(p, [(0.92, -0.42, 1.74), (0.84, -0.57, 1.55), (0.8, -0.42, 1.3), (0.78, -0.4, 1.05)], 0.12, 0.018)
    lierre(p, [(-0.86, -0.5, 1.7), (-0.8, -0.6, 1.5), (-0.84, -0.42, 1.28)], 0.12, 0.018)
    for a, l in ((210, 0.34), (262, 0.26), (320, 0.4), (150, 0.3), (30, 0.3)):  # racines sous la motte
        q = polar(a, 0.6, 0.42)
        tube(p("Bark"), [q, V((q.x * 0.9, q.y * 0.86, 0.26)), V((q.x * 0.7, q.y * 0.66, 0.42 - l))], 0.035, 0.01, 4)


def roulotte(p):
    socle(p("Wood"), 1.2, 0.8, 0.5, (-0.03, 0), (0, 0), 11, 16)  # clairière du campement
    lathe(p("Moss"), [(-0.05, 0), (-0.05, 1.0), (-0.015, 1.03), (0.02, 0.97), (0.02, 0)], T((-0.03, 0, 0)) @ Matrix.Diagonal((1.19, 0.8, 1, 1)), 16)
    for x, y, h, a in ((-0.95, 0.4, 0.24, 0), (1.05, -0.28, 0.24, 30), (0.0, -0.68, 0.18, 10)):
        fougere(p, (x, y, 0), h, 5, a, "Moss")
    for x, r in ((0.55, 0.4), (-0.62, 0.32)):
        for y in (-0.42, 0.42):
            wheel(p, T((x, y, r)) @ rot("X", 90), r, 0.065, 8, "Gold", "Red", "Gold")
        rod(p("Dark"), (x, -0.44, r), (x, 0.44, r), 0.04, 0.04, 6)
    box(p("Wood"), (0, 0, 0.62), (2.0, 0.7, 0.1))
    hull(p("Paint"), [(-0.8, 0.66), (0.8, 0.66), (0.96, 1.42), (-0.96, 1.42)], -0.4, 0.4, 0.02, 0.985)  # caisse évasée
    for i in range(8):  # couvre-joints
        u = -0.77 + 0.22 * i
        if abs(u - 0.33) > 0.24:
            beam(p("Trim"), (u, -0.41, 0.68), (u * 1.18, -0.41, 1.4), 0.026)
    for z, w in ((0.68, 1.64), (1.4, 1.94)):
        box(p("Gold"), (0, -0.41, z), (w, 0.04, 0.05))
    roof = [(-0.58, 1.36), (-0.6, 1.46), (-0.46, 1.68), (-0.2, 1.82), (0, 1.85), (0.2, 1.82), (0.46, 1.68), (0.6, 1.46), (0.58, 1.36)]  # toit bombé
    loft(p("Roof"), [[(x, y * k, 1.36 + (z - 1.36) * k) for y, z in roof] for x, k in ((-1.14, 0.97), (-1.12, 1.0), (1.12, 1.0), (1.14, 0.97))])
    for x in (-1.12, -0.56, 0, 0.56, 1.12):
        path(p("Gold"), [(x, y * 1.02, 1.36 + (z - 1.36) * 1.03) for y, z in roof], 0.024, 4)
    for i in range(11):  # lambrequin
        x = -1.05 + 0.21 * i
        slab(p("Gold" if i % 2 else "Red"), [(-0.1, 0), (0, -0.12), (0.1, 0)], 0.03, T((x, -0.6, 1.4)))
    m = T((0.34, -0.42, 0.9))  # fenêtre, volets, jardinière
    cadre(p, m, [(-0.14, 0), (0.14, 0), (0.14, 0.3), (-0.14, 0.3)], 0.05, 1.2, "Gold")
    for s in (-1, 1):
        box(p("Red"), (s * 0.24, -0.03, 0.16), (0.13, 0.03, 0.36), m)
    box(p("Wood"), (0, -0.06, -0.07), (0.44, 0.13, 0.09), m)
    for i in range(6):
        bille(p, ("Red", "White", "Honey")[i % 3], m @ V((-0.17 + 0.07 * i, -0.08, 0.01 + 0.02 * (i % 2))), 0.045, 5, 3)
    m = T((-0.93, 0, 0.7)) @ rot("Z", -90) @ rot("X", -6)  # porte à l'avant, marches
    porte(p, m, 0.34, 0.66, "Gold", "Red")
    for i in range(3):
        box(p("Wood"), (-1.12 - 0.12 * i, 0, 0.54 - 0.15 * i), (0.16, 0.4, 0.04))
    lanterne(p, (-1.18, -0.3, 1.2), 0.09)
    rod(p("Dark"), (-1.18, -0.3, 1.3), (-1.12, -0.3, 1.42), 0.012, 0.012, 3)
    tube(p("Dark"), [(0.62, 0.12, 1.7), (0.62, 0.12, 2.02)], 0.055, 0.055, 7)
    lathe(p("Dark"), [(0, 0), (0, 0.12), (0.09, 0)], T((0.62, 0.12, 2.06)), 8)
    for x, z, r in ((0.7, 2.24, 0.07), (0.82, 2.37, 0.1)):
        bille(p, "White", (x, 0.12, z), r, 7, 5)
    for i, x in enumerate((-0.5, -0.36, -0.2)):  # pots pendus sous la caisse
        lathe(p("Gold" if i % 2 else "Dark"), [(0, 0), (0, 0.05), (0.09, 0.055), (0.09, 0)], T((x, -0.3, 0.42 + 0.02 * i)), 7)
    slab(p("Gold"), rond(0.16, 6), 0.03, T((-0.42, -0.42, 1.05)))  # médaillon : une feuille
    slab(p("Leaf"), [(0, -0.12), (0.07, -0.02), (0.05, 0.07), (0, 0.13), (-0.05, 0.07), (-0.07, -0.02)], 0.03, T((-0.42, -0.445, 1.05)))


def rose(p):
    lathe(p("Stone"), [(-0.56, 0), (-0.56, 0.2), (-0.5, 0.21), (-0.45, 0.12), (-0.38, 0.14), (-0.26, 0.4), (-0.1, 0.53), (-0.05, 0.6), (0.05, 0.6), (0.06, 0.52), (0, 0.5), (0, 0)], T((0, -0.03, 0)), 16)  # vasque de pierre
    lathe(p("Thorn"), [(-0.01, 0), (-0.01, 0.5), (0.03, 0.48), (0.045, 0)], T((0, -0.03, 0)), 12)
    lathe(p("Moss"), [(-0.2, 0.44), (-0.15, 0.52), (-0.12, 0.53), (-0.12, 0.44)], T((0, -0.03, 0)), 16)
    m = T((0, -0.02, 1.62)) @ rot("X", 24)
    for rank, (n, r, h, w, open_, a0) in enumerate(((3, 0.1, 0.5, 0.16, 0.05, 0), (4, 0.2, 0.52, 0.22, 0.12, 40), (5, 0.33, 0.52, 0.29, 0.26, 10), (6, 0.46, 0.46, 0.34, 0.5, 35), (7, 0.58, 0.36, 0.36, 0.85, 5))):
        for i in range(n):  # pétales, du bouton aux plus ouverts
            a = a0 + 360 * i / n
            d, t_ = polar(a, 1), polar(a + 90, 1)
            up = V((0, 0, 1))
            rows = []
            for u, wide_, out, z in ((0, 0.35, 0.25, -0.18), (0.4, 0.85, 0.85, h * 0.25), (0.75, 1.0, 1.0 + open_ * 0.3, h * 0.72), (1, 0.72, 1.0 + open_ * 0.75, h * (1 - open_ * 0.18))):
                c = d * r * out + up * z
                bend = 0.35 * w * wide_
                line = [c - t_ * w * wide_ - d * bend, c - t_ * w * wide_ * 0.5 - d * bend * 0.25, c, c + t_ * w * wide_ * 0.5 - d * bend * 0.25, c + t_ * w * wide_ - d * bend]
                rows.append(line + [q - d * 0.028 - up * 0.004 for q in reversed(line)])
            loft(p("Red" if rank % 2 else "Petal"), rows, m)
    for i in range(5):  # sépales
        a = 72 * i + 20
        fin(p("Leaf"), [m @ V(polar(a, 0.1, -0.22)), m @ V(polar(a, 0.42, -0.26)), m @ V(polar(a, 0.72, -0.42))], [0.08, 0.1, 0.004], (m.to_3x3() @ polar(a + 90, 1)), 0.02)
    ball(p("Leaf"), m @ V((0, 0, -0.2)), (0.17, 0.17, 0.16), segs=9, rings=6)
    stem = smooth([(0.0, 0.08, 1.42), (0.08, 0.12, 1.1), (-0.12, 0.1, 0.8), (0.1, 0.04, 0.52), (0.36, -0.06, 0.36), (0.3, -0.26, 0.2), (0.0, -0.26, 0.12), (-0.24, -0.06, 0.09), (-0.1, 0.16, 0.07), (0.12, 0.1, 0.05)], 3)
    tube(p("Stem"), stem, 0.06, 0.075, 7)  # la tige s'enroule pour se poser
    for i in range(2, len(stem) - 2, 2):  # épines
        q, d = V(stem[i]), (V(stem[i + 1]) - V(stem[i - 1])).normalized()
        e = (rot("Z", 97 * i) @ V((1, 0, 0.25)))
        e = (e - d * e.dot(d)).normalized()
        tine(p("Thorn"), q + e * 0.03, q + e * 0.13 + d * 0.0, q + e * 0.22 - d * 0.06, r0=0.055, r1=0.004, segs=4)
    for i, (k, l, turn, lift) in enumerate(((4, 0.78, 200, 0.3), (6, 0.8, -15, 0.28), (9, 0.62, 160, 0.35), (12, 0.5, -30, 0.4))):  # feuilles dentées par trois
        q = V(stem[k])
        d = polar(turn, 1, 0.45).normalized()
        e = q + d * l * 0.45
        rod(p("Stem"), q, e, 0.03, 0.022, 5)
        for off, s in ((0, 1.0), (62, 0.72), (-62, 0.72)):
            v = polar(turn + off, 1, 0.22 * (off == 0)).normalized()
            fin(p("Leaf"), [e, e + v * l * 0.22 * s + V((0, 0, 0.05)), e + v * l * 0.42 * s + V((0, 0, 0.04)), e + v * l * 0.62 * s - V((0, 0, 0.03))], [0.02, l * 0.19 * s, l * 0.15 * s, 0.004], v.cross(V((0, -0.55, 1))), 0.025)
    for a, r, z in ((250, 0.62, 0.42), (300, 0.7, 0.3), (215, 0.74, 0.62)):  # pétales qui tombent
        fin(p("Petal"), [polar(a, r, z), polar(a + 9, r + 0.05, z + 0.05), polar(a + 18, r, z + 0.03)], [0.03, 0.09, 0.05], (0, -0.3, 1), 0.02)
    for q in ((0.2, -0.52, 1.95), (-0.3, -0.62, 1.78), (0.42, -0.6, 1.62)):  # rosée
        bille(p, "Glow", q, 0.04, 6, 4)


PATTES = {-1: (-0.98, -0.37, 2.18), 1: (0.84, -0.64, 1.56)}


def ours(p):  # dressé, griffes sorties
    socle(p("Stone"), 0.9, 0.74, 0.6, (0.04, -0.18), (0.02, 0), 5, 9, 0.1, 0.27)  # rocher plat
    for x, y, r in ((-0.55, -0.62, 0.22), (0.72, -0.3, 0.2), (0.1, 0.32, 0.3)):
        ball(p("Moss"), (x, y, -0.01), (r, r * 0.65, 0.06), segs=9, rings=4)
    fougere(p, (-0.66, -0.5, 0), 0.2, 5, 15)
    with peau(p, "Fur", 1750, 0.032, 2) as b:
        ball(b, (0, 0.05, 0.86), (0.6, 0.48, 0.6))
        ball(b, (0, 0.0, 1.36), (0.6, 0.42, 0.42))
        limb(b, (0, -0.04, 1.6), (0, -0.14, 1.94), r0=0.34, r1=0.3, segs=10)
        ball(b, (0, -0.16, 2.0), (0.33, 0.3, 0.27))
        limb(b, (0, -0.36, 1.95), (0, -0.6, 1.92), r0=0.17, r1=0.12, segs=9)
        limb(b, (0, -0.32, 1.8), (0, -0.55, 1.66), r0=0.13, r1=0.09, segs=8)
        for s in (-1, 1):
            ball(b, (s * 0.25, -0.08, 2.24), (0.11, 0.07, 0.11))
            limb(b, (s * 0.46, 0, 1.5), *((-0.9, -0.12, 1.62), (-0.98, -0.34, 2.12)) if s < 0 else ((0.86, -0.2, 1.32), (0.84, -0.6, 1.5)), r0=0.26, r1=0.17, segs=9)
            ball(b, PATTES[s], (0.2, 0.16, 0.19))
            limb(b, (s * 0.32, 0.02, 0.6), (s * 0.36, -0.05, 0.16), r0=0.3, r1=0.22, segs=9)
            ball(b, (s * 0.38, -0.2, 0.12), (0.2, 0.32, 0.12))
    for s in (-1, 1):
        for i in range(4):  # griffes
            e = (i - 1.5) * 0.085
            tine(p("Claw"), V(PATTES[s]) + V((e, -0.09, 0.13)), V(PATTES[s]) + V((e * 1.15, -0.22, 0.24)), V(PATTES[s]) + V((e * 1.2, -0.34, 0.18)), r0=0.04, r1=0.006, segs=4)
            tine(p("Claw"), (s * 0.38 + e, -0.46, 0.13), (s * 0.38 + e, -0.58, 0.1), (s * 0.38 + e, -0.63, 0.03), r0=0.034, r1=0.008, segs=4)
        ball(p("Claw"), V(PATTES[s]) + V((0, -0.135, -0.03)), (0.11, 0.05, 0.09), segs=8, rings=5)
        bille(p, "Eye", (s * 0.14, -0.41, 2.07), (0.055, 0.04, 0.035), 7, 5)
        fin(p("Claw"), [(s * 0.05, -0.45, 2.07), (s * 0.15, -0.44, 2.125), (s * 0.25, -0.35, 2.17)], [0.012, 0.03, 0.008], (0, -0.3, 1), 0.03)
        ball(p("Cream"), (s * 0.25, -0.13, 2.235), (0.065, 0.04, 0.065), segs=7, rings=5)
        tine(p("White"), (s * 0.09, -0.63, 1.87), (s * 0.092, -0.65, 1.75), r0=0.032, r1=0.004, segs=4)
        tine(p("White"), (s * 0.055, -0.6, 1.7), (s * 0.055, -0.615, 1.79), r0=0.026, r1=0.004, segs=4)
    ball(p("Cream"), (0, -0.55, 1.93), (0.155, 0.17, 0.105), segs=10, rings=7)
    ball(p("Claw"), (0, -0.7, 1.985), (0.08, 0.055, 0.055), segs=8, rings=5)
    ball(p("Mouth"), (0, -0.5, 1.775), (0.1, 0.14, 0.07), segs=8, rings=5)
    path(p("Rune"), smooth([(-0.24, -0.405, 1.44), (-0.12, -0.43, 1.34), (0, -0.437, 1.3), (0.12, -0.43, 1.34), (0.24, -0.405, 1.44)], 2), 0.026, 4)  # croissant sur le poitrail
    for x, y, z, r in ((-0.52, 0.0, 1.74, 0.17), (0.5, 0.04, 1.75, 0.15), (0.0, 0.3, 1.72, 0.2)):  # mousse sur les épaules
        bille(p, "Moss", (x, y, z), (r * 1.2, r * 1.1, r * 0.45), 8, 4)
    fougere(p, (-0.52, 0, 1.78), 0.2, 4, 15)


def trone(p):  # trône de racines, dossier en ramure
    with peau(p, "Bark", 1300, 0.032, 1) as b:
        limb(b, (0, 0.02, 0.06), (0, 0.02, 0.44), r0=0.16, r1=0.5, segs=12)
        box(b, (0, -0.02, 0.62), (1.04, 0.84, 0.26))
        for x, h in ((-0.4, 1.9), (-0.14, 2.12), (0.14, 2.12), (0.4, 1.9)):
            limb(b, (x, 0.32, 0.6), (x * 1.1, 0.4, 1.2), (x * 0.86, 0.42, h), r0=0.17, r1=0.09, segs=7)
        for s in (-1, 1):
            limb(b, (s * 0.5, 0.3, 0.98), (s * 0.58, -0.1, 1.02), (s * 0.56, -0.44, 0.98), r0=0.1, r1=0.1, segs=7)
            limb(b, (s * 0.56, -0.42, 0.98), (s * 0.6, -0.5, 0.78), (s * 0.46, -0.44, 0.52), r0=0.1, r1=0.1, segs=7)
            limb(b, (s * 0.38, 0.42, 1.8), (s * 0.74, 0.42, 2.02), (s * 0.82, 0.4, 2.36), r0=0.1, r1=0.03, segs=6)
            limb(b, (s * 0.6, 0.42, 1.95), (s * 0.96, 0.4, 1.98), r0=0.07, r1=0.025, segs=6)
            limb(b, (s * 0.15, 0.42, 2.0), (s * 0.34, 0.42, 2.26), (s * 0.3, 0.4, 2.56), r0=0.08, r1=0.025, segs=6)
    box(p("Moss"), (0, -0.06, 0.77), (0.84, 0.7, 0.07))
    for i in range(5):  # coussin de mousse et dossier de feuilles
        bille(p, "Moss", (-0.3 + 0.15 * i, -0.1 - 0.05 * (i % 2), 0.8), (0.17, 0.28, 0.07), 8, 4)
    for j, z in enumerate((0.95, 1.13, 1.31, 1.49, 1.67)):
        for i in range(4 - j % 2):
            x = (i - (3 - j % 2) / 2) * 0.22
            fin(p("Leaf"), [(x, 0.28 + 0.02 * j, z + 0.2), (x, 0.2 + 0.02 * j, z + 0.05), (x * 1.05, 0.2 + 0.02 * j, z - 0.12)], [0.05, 0.12, 0.005], (1, 0, 0), 0.03)
    m = T((0, 0.24, 2.03))  # le cristal du dossier
    for x, h, r in ((0, 0.34, 0.12), (-0.15, 0.22, 0.075), (0.15, 0.22, 0.075)):
        lathe(p("Glow"), [(-0.1, 0), (0, r), (h * 0.65, r * 0.8), (h, 0)], m @ T((x, 0, 0)) @ rot("Y", x * 150), 6)
    for s in (-1, 1):
        lathe(p("Glow"), [(-0.03, 0), (0.02, 0.07), (0.1, 0.05), (0.17, 0)], T((s * 0.57, -0.46, 1.07)), 6)
        for q, turn in (((s * 0.82, 0.4, 2.36), 90 - s * 40), ((s * 0.96, 0.4, 1.98), 90 - s * 90), ((s * 0.3, 0.4, 2.56), 90 - s * 20), ((s * 0.62, 0.38, 2.0), 270 + s * 50)):
            for e in (-50, 10, 60):
                feuille(p, q, 0.26, turn + e, 0.5, 0.26)
        lierre(p, [(s * 0.42, 0.24, 1.75), (s * 0.5, 0.22, 1.4), (s * 0.44, 0.2, 1.1), (s * 0.58, 0.05, 1.08)], 0.12, 0.018)
        for k in range(3):  # fleurs au pied
            q = V((s * (0.3 + 0.13 * k), -0.45 - 0.0 * k, 0.5 + 0.07 * k))
            for i in range(5):
                rod(p("White"), q, q + V((0.075 * math.cos(1.257 * i), -0.03, 0.075 * math.sin(1.257 * i))), 0.012, 0.036, 4)
            bille(p, "Gold", q + V((0, -0.04, 0)), 0.028, 5, 3)
    racines(p, 0.7, 0.5, 9, 0.08, 12, "Root", 0.6)


def carrosse(p):  # carrosse citrouille
    socle(p("Stone"), 1.3, 0.86, 0.56, seed=2, segs=16, wob=0.0, bord=0.22)  # rond-point du palais, allée claire
    lathe(p("Pale"), [(-0.01, 0), (-0.01, 0.92), (0.025, 0.9), (0.025, 0)], Matrix.Diagonal((1.22, 0.79, 1, 1)), 16)
    c = V((0, 0, 1.18))
    prof = [(-0.6, 0.12), (-0.56, 0.36), (-0.34, 0.68), (0, 0.8), (0.34, 0.7), (0.56, 0.42), (0.6, 0.14)]
    loft(p("Skin"), [[V(q) + c for q in cotes(r, z, 10, 40, 0.12)] for z, r in prof])
    for i in range(10):
        path(p("Gold"), [V(polar(36 * i + 18, r * 0.895, z)) + c for z, r in prof[1:-1]], 0.022, 3)
    m = T((0, -0.74, 0.84))  # portière vitrée
    cadre(p, m, arch(0.5, 0.74, 6), 0.12, 1.16, "Gold", "Skin", False)
    cadre(p, m @ T((0, -0.115, 0.3)), arch(0.32, 0.36, 6), 0.06, 1.2, "Gold", "Lamp")
    path(p("Gold"), [m @ V(q) for q in smooth([(-0.15, -0.115, 0.16), (-0.06, -0.115, 0.08), (0, -0.115, 0.2), (0.06, -0.115, 0.08), (0.15, -0.115, 0.16)], 2)], 0.018, 4)
    bille(p, "Gold", m @ V((0.2, -0.12, 0.24)), 0.032)
    for a in (205, 335):  # hublots des côtés
        cadre(p, T(polar(a, 0.77, 1.26)) @ rot("Z", a + 90), rond(0.14, 10), 0.05, 1.3, "Gold")
    tube(p("Stem"), smooth([(0, 0, 1.72), (0, 0, 1.92), (0.08, 0, 2.06), (0.2, 0, 2.08)]), 0, 0, 7, rads=[0.2, 0.15, 0.1, 0.08, 0.075, 0.075, 0.08, 0.085, 0.09, 0.09])
    revolve(p("Gold"), [(1.74, 0.3), (1.74, 0.36), (1.84, 0.38), (1.84, 0.33)], segs=16)  # couronne
    for i in range(8):
        lathe(p("Gold"), [(0, 0), (0, 0.05), (0.16, 0)], T(polar(45 * i, 0.355, 1.82)), 5)
        bille(p, "Glow", polar(45 * i, 0.36, 2.0), 0.04, 4, 3)
    for s in (-1, 1):
        for y in (-0.44, 0.44):
            r = 0.4 if s > 0 else 0.34
            wheel(p, T((s * 0.82, y, r)) @ rot("X", 90), r, 0.05, 7, "Gold", "Stem", "Gold")
        rod(p("Gold"), (s * 0.82, -0.48, 0.38 if s > 0 else 0.34), (s * 0.82, 0.48, 0.38 if s > 0 else 0.34), 0.035, 0.035, 6)
        for y in (-0.3, 0.3):  # lianes qui portent la caisse
            tube(p("Stem"), smooth([(s * 0.1, y, 0.5), (s * 0.5, y, 0.42), (s * 0.86, y, 0.46), (s * 1.06, y, 0.66), (s * 0.98, y, 0.82), (s * 0.88, y, 0.74)], 2), 0.05, 0.022, 5)
        feuille(p, (s * 1.06, -0.3, 0.78), 0.32, 90 - s * 70, 0.4, 0.28)
        feuille(p, (s * 0.12, -0.05, 1.76), 0.52, 90 - s * 95, 0.25, 0.3)
        lanterne(p, (s * 0.52, -0.72, 1.62), 0.085)
        path(p("Gold"), smooth([(s * 0.36, -0.5, 1.62), (s * 0.44, -0.66, 1.76), (s * 0.52, -0.72, 1.74)], 2), 0.014, 3)
    tube(p("Stem"), smooth([(-0.6, 0, 0.44), (-1.1, 0, 0.42), (-1.42, 0, 0.62), (-1.36, 0, 0.8), (-1.24, 0, 0.72)], 3), 0.055, 0.025, 6)  # timon en vrille
    lathe(p("Skin"), [(0.44, 0), (0.46, 0.3), (0.6, 0.38), (0.62, 0)], segs=12)
    for i in range(3):
        box(p("Gold"), (0, -0.7 - 0.05 * i, 0.72 - 0.11 * i), (0.36, 0.14, 0.03))


# --- Paliers 33 à 46 -----------------------------------------------------------------------------------------------------
def pont(p):  # pont de pierre au-dessus d'un ruisseau qui tombe
    terre(p, 1.2, 0.62, 0.72, 5, segs=18)
    n = 12
    def arc(r, a):
        return (r * 1.06 * math.cos(a), 0.7 + r * 0.92 * math.sin(a))
    for i in range(n):  # voûte de pierres taillées
        a0, a1 = (math.pi * (i + e) / n for e in (0.03, 0.97))
        quad = [arc(0.52, a0), arc(0.74, a0), arc(0.74, a1), arc(0.52, a1)]
        k = 0.44 if i % 2 else 0.42
        slab(p("Pale" if i % 3 == 0 else "Stone"), quad, 2 * k)
    deck = [arc(0.73, math.pi * i / 10) for i in range(11)]
    hull(p("Stone"), [(1.16, 0.7), (0.98, 1.1)] + [(x, z + 0.06) for x, z in deck[2:9]] + [(-0.98, 1.1), (-1.16, 0.7)] + [(x, z) for x, z in reversed(deck)], -0.37, 0.37, 0.02, 1.0)
    for i in range(7):  # pavés et parapet
        a = math.pi * (0.14 + 0.72 * i / 6)
        x, z = arc(0.8, a)
        turn = -math.degrees(math.atan2(0.92 * math.cos(a), 1.06 * math.sin(a))) if i != 3 else 0
        for y in (-0.4, 0.4):
            box(p("Pale" if i % 2 else "Stone"), (x * 1.03, y, z + 0.09), (0.3, 0.13, 0.2), I, rot("Y", -turn))
    for s in (-1, 1):
        for y in (-0.42, 0.42):
            box(p("Pale"), (s * 1.02, y, 0.98), (0.19, 0.19, 0.62))
            lathe(p("Stone"), [(0, 0), (0, 0.15), (0.05, 0.15), (0.13, 0)], T((s * 1.02, y, 1.28)) @ rot("Z", 45), 4)
        lanterne(p, (s * 1.02, -0.42, 1.52), 0.095)
    w = [(-0.34, 0.36), (-0.3, 0.33), (-0.26, 0.3)]
    loft(p("Water"), [[(x * k, y, z), (-x * k, y, z), (-x * k, y + 0.03, z - 0.05), (x * k, y + 0.03, z - 0.05)] for x, k, y, z in
                      ((-0.36, 1, 0.6, 0.745), (-0.36, 1, 0.0, 0.745), (-0.36, 1, -0.58, 0.745), (-0.34, 1, -0.68, 0.68), (-0.3, 1, -0.7, 0.42), (-0.2, 1, -0.68, 0.16))])
    for x, l in ((-0.22, 0.5), (0.0, 0.62), (0.2, 0.46)):  # filets d'écume
        path(p("White"), [(x, -0.4, 0.755), (x, -0.62, 0.74), (x, -0.715, 0.62), (x, -0.735, 0.72 - l)], 0.022, 3)
    for x, y, r in ((-0.5, -0.46, 0.1), (0.52, -0.42, 0.12), (0.46, -0.56, 0.07)):
        bille(p, "Stone", (x, y, 0.75), (r, r * 0.8, r * 0.7), 6, 4)
    lierre(p, [(-0.5, -0.47, 1.42), (-0.62, -0.49, 1.26), (-0.72, -0.48, 1.08), (-0.78, -0.48, 0.86)], 0.13, 0.02)
    lierre(p, [(0.3, -0.48, 1.5), (0.42, -0.48, 1.34), (0.38, -0.47, 1.18)], 0.12, 0.018)
    for x, z, k in ((-0.32, 1.61, 0.2), (0.5, 1.5, 0.17)):
        bille(p, "Moss", (x, -0.4, z), (k, 0.12, 0.05), 8, 4)
    for x, y, h, a in ((-0.94, -0.44, 0.2, 20), (0.86, -0.5, 0.22, 60), (-0.66, -0.52, 0.16, 0)):
        fougere(p, (x, y, 0.72), h, 5, a)
    sapin(p, (-1.0, 0.18, 0.72), 0.62)
    sapin(p, (0.98, 0.26, 0.72), 0.5, 30)


def cerf(p):  # grand cerf sur son rocher
    with peau(p, "Fur", 1350, 0.026, 2) as b:
        ball(b, (0.1, 0, 1.3), (0.52, 0.25, 0.27))
        ball(b, (-0.3, 0, 1.36), (0.3, 0.25, 0.32))
        ball(b, (0.5, 0, 1.34), (0.27, 0.24, 0.27))
        limb(b, (-0.38, 0, 1.44), (-0.56, 0, 1.78), (-0.6, 0, 2.08), r0=0.24, r1=0.13, segs=9)
        limb(b, (-0.58, 0, 2.1), (-0.76, 0, 2.08), (-0.98, 0, 1.98), r0=0.145, r1=0.07, segs=9)
        for s in (-1, 1):
            limb(b, (-0.52, s * 0.1, 2.16), (-0.42, s * 0.3, 2.2), r0=0.055, r1=0.02, segs=6)
            fore = ((-0.36, s * 0.13, 1.2), (-0.38, s * 0.14, 0.86), (-0.36, s * 0.14, 0.5)) if s > 0 else ((-0.36, s * 0.13, 1.2), (-0.6, s * 0.14, 1.0), (-0.5, s * 0.14, 0.74))
            limb(b, *fore, r0=0.13, r1=0.048, segs=7)
            limb(b, (0.52, s * 0.13, 1.24), (0.44, s * 0.14, 0.98), (0.6, s * 0.14, 0.78), (0.54, s * 0.14, 0.5), r0=0.18, r1=0.045, segs=7)
        limb(b, (0.74, 0, 1.42), (0.86, 0, 1.32), r0=0.08, r1=0.04, segs=6)
    ball(p("Cream"), (-0.47, 0, 1.55), (0.17, 0.2, 0.3), segs=10, rings=7)  # collier clair
    ball(p("Cream"), (0.73, 0, 1.3), (0.08, 0.14, 0.15), segs=8, rings=5)
    bille(p, "Dark", (-1.02, 0, 1.99), (0.05, 0.05, 0.04), 7, 4)
    for s in (-1, 1):
        bille(p, "Dark", (-0.7, s * 0.115, 2.13), 0.035, 6, 4)
        a = [V((-0.54, s * 0.07, 2.2)), V((-0.44, s * 0.26, 2.42)), V((-0.34, s * 0.52, 2.66)), V((-0.4, s * 0.58, 2.96)), V((-0.52, s * 0.5, 3.2))]
        a = smooth(a, 2)  # bois
        tube(p("Antler"), a, 0.055, 0.02, 6)
        for i, d in ((1, (-0.3, 0.02, 0.2)), (3, (-0.26, 0.1, 0.24)), (4, (0.16, 0.24, 0.2)), (6, (-0.28, 0.06, 0.18)), (6, (0.1, 0.26, 0.18))):
            q, e = a[i], V((d[0], s * d[1], d[2]))
            tine(p("Antler"), q, q + e * 0.6 + V((0, 0, -0.02)), q + e, r0=0.036, r1=0.008, segs=5)
            bille(p, "Glow", q + e, 0.038, 5, 4)
        for i in (2, 5):
            feuille(p, a[i], 0.18, 90 * s + 20 * i, 0.4, 0.26)
        for x, z in ((-0.36, 0.46), (0.54, 0.46)) if s > 0 else ((-0.49, 0.68), (0.54, 0.46)):
            rod(p("Dark"), (x, s * 0.14, z - 0.04), (x, s * 0.14, z + 0.08), 0.06, 0.05, 6)
    for i, (x, z) in enumerate(((0.05, 1.42), (0.2, 1.36), (0.34, 1.44), (0.12, 1.28), (0.28, 1.24), (0.44, 1.32))):
        bille(p, "Cream", (x, -0.245, z), (0.035, 0.02, 0.035), 5, 3)
    with peau(p, "Stone", 420, 0.045, 0) as b:  # son rocher
        limb(b, (0.02, 0, 0.1), (0.04, 0, 0.24), r0=0.1, r1=0.2, segs=9)
        ball(b, (0.06, 0, 0.26), (0.48, 0.28, 0.14))
        ball(b, (0.1, 0, 0.33), (0.72, 0.36, 0.15))
        ball(b, (-0.52, 0.02, 0.36), (0.26, 0.24, 0.12))
    ball(p("Moss"), (0.14, 0, 0.43), (0.66, 0.32, 0.07), segs=12, rings=5)
    ball(p("Moss"), (-0.44, 0.02, 0.44), (0.26, 0.24, 0.06), segs=9, rings=5)
    fougere(p, (0.02, -0.26, 0.46), 0.2, 5, 20)
    fougere(p, (0.72, -0.1, 0.44), 0.18, 5, 60)
    champi(p, (0.22, -0.28, 0.45), 0.17)


def moulin(p):  # moulin à eau
    terre(p, 0.98, 0.66, 0.58, 8, segs=14)
    hull(p("Stone"), [(-0.62, 0.52), (0.52, 0.52), (0.5, 0.98), (-0.6, 0.98)], -0.34, 0.42, 0.03, 0.96)  # soubassement
    rng = random.Random(3)
    for i in range(12):
        moellon(p("Pale"), rng.uniform(0.13, 0.2), 0.06, 0.1, T((-0.5 + 0.085 * i + 0.02 * (i % 2), -0.35, 0.64 + 0.12 * (i % 3))))
    box(p("Plaster"), (-0.05, 0.04, 1.3), (1.06, 0.72, 0.66))
    for x in (-0.55, -0.2, 0.12, 0.45):  # colombages
        box(p("Wood"), (x, -0.33, 1.3), (0.065, 0.06, 0.66))
    for z in (0.99, 1.3, 1.62):
        box(p("Wood"), (-0.05, -0.335, z), (1.1, 0.06, 0.065))
    beam(p("Wood"), (-0.52, -0.34, 1.02), (-0.24, -0.34, 1.28), 0.05)
    beam(p("Wood"), (0.42, -0.34, 1.02), (0.15, -0.34, 1.28), 0.05)
    slab(p("Plaster"), [(-0.4, 0), (0.4, 0), (0, 0.52)], 1.04, T((-0.05, 0.04, 1.62)) @ rot("Z", 90))
    for s in (-1, 1):  # toit de chaume épais
        m = T((-0.05, 0.04, 2.2)) @ rot("Z", 90 * s) @ rot("Y", 53)
        hull(p("Straw"), [(0, -0.03), (0.78, -0.03), (0.82, 0.05), (0.76, 0.13), (0, 0.13)], -0.62, 0.62, 0.05, 0.96, m)
        for j in (0.26, 0.52):
            box(p("Twig"), (j, 0, 0.135), (0.035, 1.22, 0.03), m)
    box(p("Twig"), (-0.05, 0.04, 2.24), (1.26, 0.16, 0.1))
    cadre(p, T((-0.04, -0.34, 1.36)), [(-0.09, 0), (0.09, 0), (0.09, 0.2), (-0.09, 0.2)], 0.05, 1.25)
    porte(p, T((-0.38, -0.36, 0.56)), 0.24, 0.42, "Wood", "Red")
    c = V((0.72, -0.12, 0.92))  # la roue, face à la caméra
    m = T(c) @ rot("X", 90) @ rot("Y", 0)
    for y in (-0.13, 0.13):
        band(p("Wood"), 0.56, 0.56, 0.055, m @ T((0, 0, y)), 16, 4)
        for i in range(4):
            beam(p("Wood"), c + V((0.55 * math.cos(math.pi * i / 4), -y, 0.55 * math.sin(math.pi * i / 4))), c - V((0.55 * math.cos(math.pi * i / 4), y, 0.55 * math.sin(math.pi * i / 4))), 0.05)
    for i in range(12):
        a = 30 * i + 8
        box(p("Bark"), (0.6, 0, 0), (0.2, 0.3, 0.035), T(c) @ rot("Y", -a))
    rod(p("Dark"), c + V((0, -0.24, 0)), c + V((0, 0.4, 0)), 0.075, 0.075, 8)
    beam(p("Wood"), (0.3, 0.02, 1.7), (1.3, -0.1, 1.66), 0.07)  # chenal et chute d'eau
    box(p("Wood"), (0.86, -0.1, 1.6), (0.9, 0.24, 0.05))
    loft(p("Water"), [[(x, y - 0.1, z), (x, y + 0.1, z), (x + d, y + 0.1, z - 0.04), (x + d, y - 0.1, z - 0.04)] for x, y, z, d in
                      ((0.42, -0.1, 1.67, 0), (1.18, -0.1, 1.66, 0), (1.32, -0.11, 1.56, -0.05), (1.38, -0.12, 1.2, -0.06), (1.32, -0.12, 0.8, -0.06), (1.1, -0.12, 0.52, -0.02), (0.96, -0.14, 0.26, 0.0))])
    for x, z, r in ((1.12, 0.52, 0.1), (1.22, 0.62, 0.07), (1.0, 0.42, 0.08), (1.3, 1.6, 0.05)):
        bille(p, "White", (x, -0.18, z), r, 6, 4)
    box(p("Pale"), (-0.42, 0.18, 2.3), (0.18, 0.18, 0.5))
    for z, r in ((2.68, 0.07), (2.82, 0.1)):
        bille(p, "White", (-0.4 + (z - 2.62) * 0.4, 0.18, z), r, 7, 5)
    for i in range(3):  # sacs de farine
        bille(p, "Cream", (-0.76 + 0.13 * (i % 2), -0.36 - 0.02 * i, 0.64 + 0.1 * (i // 2)), (0.09, 0.075, 0.1), 7, 5)
    feuillu(p, (-0.82, 0.2, 0.58), 0.78)
    fougere(p, (0.1, -0.5, 0.58), 0.16, 5, 10)


def serre(p):  # serre des elfes : cage d'or, jardin et fleurs de lumière
    lathe(p("Pale"), [(0, 0), (0.0, 0.16), (0.08, 0.22), (0.2, 0.16), (0.32, 0.2), (0.5, 0.62), (0.58, 0.86), (0.66, 0.88), (0.68, 0)], segs=16)
    for i in range(8):  # feuilles d'or du socle
        a = 45 * i + 22
        fin(p("Gold"), [polar(a, 0.2, 0.3), polar(a, 0.5, 0.42), polar(a, 0.74, 0.58)], [0.05, 0.13, 0.01], polar(a + 90, 1), 0.02)
    revolve(p("Gold"), [(0.6, 0.8), (0.6, 0.93), (0.68, 0.93), (0.68, 0.8)], segs=16)
    lathe(p("Moss"), [(0.62, 0), (0.62, 0.76), (0.7, 0.7), (0.78, 0.3), (0.8, 0)], segs=14)
    dome = [(0.66, 0.86), (1.05, 0.88), (1.35, 0.84), (1.62, 0.7), (1.85, 0.44), (1.98, 0.14)]
    for i in range(8):  # nervures
        path(p("Gold"), [polar(45 * i + 22.5, r, z) for z, r in dome], 0.03, 5)
    for z in (1.18, 1.62):
        revolve(p("Gold"), [(z - 0.022, lerp(dome, z) - 0.03), (z - 0.022, lerp(dome, z) + 0.03), (z + 0.022, lerp(dome, z) + 0.03), (z + 0.022, lerp(dome, z) - 0.03)], segs=16)
    for i in range(8):  # arcs en feuille entre les nervures
        a = 45 * i + 22.5
        if i not in (5, 6):
            path(p("Gold"), smooth([polar(a, 0.86, 0.72), polar(a + 9, 0.87, 0.98), polar(a + 22.5, 0.86, 1.16), polar(a + 36, 0.87, 0.98), polar(a + 45, 0.86, 0.72)], 1), 0.016, 3)
    lathe(p("Gold"), [(1.94, 0), (1.94, 0.18), (2.0, 0.2), (2.06, 0.1), (2.12, 0.05), (2.2, 0.09), (2.28, 0.05), (2.46, 0)], segs=10)
    m = T((0, -0.8, 0.7))
    path(p("Gold"), [m @ V((u, 0, v)) for u, v in arch(0.42, 0.62, 6)[1:]] + [m @ V((-0.21, 0, 0))], 0.036, 5)
    for i in range(3):
        box(p("Pale"), (0, -0.92 - 0.09 * i, 0.62 - 0.07 * i), (0.5 - 0.06 * i, 0.14, 0.07))
    tube(p("Bark"), smooth([(0, 0.05, 0.75), (0.08, 0.05, 1.0), (-0.04, 0.05, 1.22), (0.02, 0.05, 1.4)]), 0.09, 0.05, 7)  # l'arbre du milieu
    for x, y, z, r in ((0, 0.05, 1.52, 0.3), (0.26, 0.02, 1.36, 0.19), (-0.26, 0.05, 1.34, 0.2)):
        bille(p, "Leaf", (x, y, z), (r, r, r * 0.75), 8, 5)
    for x, y, h, c in ((-0.36, -0.3, 0.44, "Red"), (0.36, -0.32, 0.4, "Glow"), (-0.14, -0.42, 0.28, "Glow"), (0.2, -0.46, 0.24, "Red"), (0.5, 0.05, 0.5, "Red"), (-0.52, 0.05, 0.46, "Glow")):
        q = V((x, y, 0.76))
        rod(p("Leaf"), q, q + V((0, 0, h)), 0.018, 0.014, 4)
        for i in range(5):
            a = 72 * i
            fin(p(c), [q + V((0, 0, h)), q + V((0, 0, h + 0.05)) + polar(a, 0.08), q + V((0, 0, h + 0.03)) + polar(a, 0.15)], [0.015, 0.05, 0.006], polar(a + 90, 1), 0.012)
        fougere(p, q - V((0, 0, 0.02)), 0.14, 4, x * 90)
    for a, z in ((250, 1.05), (292, 1.32), (200, 1.45), (330, 1.55)):  # lucioles
        bille(p, "Lamp", polar(a, 0.55, z), 0.035, 5, 3)
    lierre(p, [polar(204, 0.9, 0.72), polar(206, 0.92, 1.0), polar(203, 0.9, 1.3), polar(205, 0.78, 1.56)], 0.13, 0.018)
    lierre(p, [polar(338, 0.9, 0.72), polar(336, 0.92, 0.95), polar(339, 0.92, 1.2)], 0.13, 0.018)


def montgolfiere(p):  # ballon de feuilles cousues, nacelle d'osier
    c, n = 1.62, 12
    prof = [(-0.78, 0.14), (-0.62, 0.34), (-0.3, 0.68), (0.05, 0.84), (0.4, 0.74), (0.66, 0.42), (0.76, 0.12)]
    for i in range(n):  # fuseaux alternés, bombés
        a0, a1 = 360 * i / n, 360 * (i + 1) / n
        rows = []
        for z, r in prof:
            rows.append([polar(a0, r, c + z), polar((a0 + a1) / 2, r * 1.06, c + z), polar(a1, r, c + z), (0, 0, c + z * 0.9)])
        loft(p(("Leaf", "Lime", "Autumn")[i % 3]), rows)
        path(p("Cream"), [polar(a0, r + 0.004, c + z) for z, r in prof], 0.014, 3)
    for z, r in ((-0.16, 0.795), (0.3, 0.8)):
        revolve(p("Gold"), [(c + z - 0.03, r - 0.02), (c + z - 0.03, r + 0.05), (c + z + 0.03, r + 0.05), (c + z + 0.03, r - 0.02)], segs=24)
    for i in range(12):  # guirlande de feuilles sur la ceinture
        a = 30 * i + 15
        fin(p("Gold"), [polar(a, 0.86, c - 0.16), polar(a, 0.86, c - 0.28), polar(a, 0.8, c - 0.42)], [0.05, 0.08, 0.006], polar(a + 90, 1), 0.016)
    for q, turn in (((0, 0, c + 0.76), 30), ((0, 0, c + 0.76), 150), ((0, 0, c + 0.76), 270)):
        feuille(p, q, 0.42, turn, 0.5, 0.3)
    lathe(p("Straw"), [(0, 0), (0, 0.17), (0.1, 0.25), (0.34, 0.29), (0.35, 0)], segs=10)  # nacelle
    for z, r in ((0.07, 0.245), (0.19, 0.275), (0.36, 0.3)):
        band(p("Twig"), r, r, 0.03, T((0, 0, z)), 12, 4)
    for i in range(8):
        a = 45 * i + 10
        rod(p("Cream"), polar(a, 0.29, 0.36), polar(a, 0.33, c - 0.62), 0.011, 0.011, 3)
        rod(p("Twig"), polar(a, 0.2, 0.03), polar(a, 0.3, 0.36), 0.02, 0.02, 4)
    lathe(p("Lamp"), [(0, 0), (0.05, 0.085), (0.14, 0.06), (0.26, 0)], T((0, 0, 0.6)), 7)  # brûleur
    lathe(p("Dark"), [(0, 0), (0, 0.08), (0.08, 0.1), (0.09, 0)], T((0, 0, 0.53)), 7)
    for a in (200, 340, 270):  # sacs de lest et lanternes
        q = V(polar(a, 0.34, 0.2))
        bille(p, "Cream", q, (0.065, 0.065, 0.085), 6, 4)
        rod(p("Twig"), q, polar(a, 0.3, 0.37), 0.012, 0.012, 3)
    for a in (228, 312):
        lanterne(p, polar(a, 0.4, 0.3), 0.06)
        rod(p("Dark"), polar(a, 0.4, 0.36), polar(a, 0.31, 0.4), 0.01, 0.01, 3)
    tube(p("Twig"), smooth([(0.28, 0, 0.3), (0.56, 0, 0.26), (0.7, 0, 0.36)]), 0.02, 0.012, 4)  # hélice de feuilles
    for i in range(3):
        a = math.radians(120 * i + 20)
        fin(p("Red"), [(0.7, 0, 0.36), (0.71, 0.13 * math.cos(a), 0.36 + 0.13 * math.sin(a)), (0.7, 0.26 * math.cos(a), 0.36 + 0.26 * math.sin(a))], [0.015, 0.05, 0.01], (0.6, -math.sin(a), math.cos(a)), 0.01)


def saule(p):  # saule pleureur au bord de sa mare
    terre(p, 0.92, 0.72, 0.5, 11, segs=16)
    lathe(p("Water"), [(0, 0), (0, 0.46), (0.02, 0.44), (0.021, 0)], T((0.3, -0.34, 0.5)) @ Matrix.Diagonal((1.0, 0.55, 1, 1)), 14)
    with peau(p, "Bark", 620, 0.034, 1) as b:
        limb(b, (-0.12, 0.08, 0.46), (-0.2, 0.08, 0.86), (0.02, 0.06, 1.3), (0.0, 0.05, 1.7), r0=0.24, r1=0.14, segs=9)
        for q in ((-0.56, 0.02, 1.9), (0.55, 0.0, 1.86), (0.08, 0.48, 1.86), (0.0, -0.4, 1.84)):
            limb(b, (0.0, 0.05, 1.48), V((0.0, 0.05, 1.6)).lerp(V(q), 0.55) + V((0, 0, 0.1)), q, r0=0.13, r1=0.05, segs=6)
        for a in (200, 250, 320, 80):
            limb(b, (-0.12, 0.08, 0.62), V(polar(a, 0.34, 0.53)) + V((-0.12, 0.08, 0)), V(polar(a, 0.52, 0.46)) + V((-0.12, 0.08, 0)), r0=0.1, r1=0.035, segs=5)
    for x, y, z, r in ((0, 0.05, 2.02, 0.5), (-0.5, 0.02, 1.88, 0.36), (0.5, 0, 1.86, 0.36), (0.05, 0.42, 1.86, 0.36), (0.0, -0.36, 1.86, 0.34)):
        bille(p, "Leaf", (x, y, z), (r, r, r * 0.55), 9, 5)
    rng = random.Random(6)
    for i in range(44):  # rideaux de feuilles
        a = 360 * i / 44 + rng.uniform(-3, 3)
        r = 0.86 + 0.12 * math.sin(math.radians(3 * a)) + rng.uniform(-0.05, 0.05)
        front = 215 < a % 360 < 325
        l = rng.uniform(0.45, 0.75) if front else rng.uniform(0.85, 1.2)
        q = V(polar(a, r * 0.8, 1.98))
        fin(p("Lime" if i % 3 == 0 else "Leaf"), [q, V(polar(a, r, 1.82)), V(polar(a, r * 1.08, 1.82 - l * 0.5)), V(polar(a + 2, r * 1.05, 1.82 - l))], [0.05, 0.085, 0.07, 0.006], polar(a + 90, 1), 0.022)
        if i % 5 == 0:
            bille(p, "Glow", polar(a + 2, r * 1.05, 1.78 - l), 0.035, 5, 3)
    for x, y, r in ((0.16, -0.3, 0.07), (0.44, -0.4, 0.085), (0.36, -0.24, 0.06)):  # nénuphars
        lathe(p("Lime"), [(0, 0), (0, r), (0.012, r * 0.9), (0.013, 0)], T((x, y, 0.522)), 8)
    lathe(p("Petal"), [(0, 0), (0.01, 0.05), (0.06, 0.04), (0.09, 0)], T((0.44, -0.4, 0.53)), 6)
    for x, y, h in ((0.72, -0.24, 0.34), (0.66, -0.34, 0.26), (-0.12, -0.5, 0.3)):  # roseaux
        rod(p("Leaf"), (x, y, 0.5), (x + 0.02, y, 0.5 + h), 0.014, 0.01, 3)
        rod(p("Bark"), (x + 0.02, y, 0.46 + h), (x + 0.022, y, 0.56 + h), 0.026, 0.022, 5)
    fougere(p, (-0.6, -0.36, 0.5), 0.18, 5, 20)
    champi(p, (-0.46, -0.42, 0.5), 0.16)


def cabane(p):  # cabane dans l'arbre
    with peau(p, "Bark", 820, 0.036, 1) as b:
        limb(b, (0, 0, 0.06), (0, 0.02, 0.4), r0=0.14, r1=0.3, segs=10)
        limb(b, (0, 0.02, 0.36), (0.05, 0.08, 0.95), (-0.02, 0.12, 1.6), (0.05, 0.14, 2.1), r0=0.3, r1=0.13, segs=10)
        for q, r in (((-0.84, 0.1, 1.72), 0.13), ((0.86, 0.12, 1.86), 0.13), ((0.5, 0.2, 2.4), 0.1), ((-0.44, 0.3, 2.34), 0.1)):
            limb(b, (0.0, 0.1, 1.25 if q[2] < 2 else 1.75), V((0, 0.1, 1.5)).lerp(V(q), 0.6), q, r0=r, r1=0.05, segs=6)
        for a in (10, 100, 190, 250, 310):
            limb(b, (0, 0, 0.36), V(polar(a, 0.42, 0.3)), V(polar(a, 0.6, 0.12)), r0=0.13, r1=0.04, segs=6)
    for x, y, z, r in ((0.06, 0.16, 2.5, 0.46), (-0.5, 0.3, 2.36, 0.34), (0.55, 0.24, 2.4, 0.36), (-0.9, 0.12, 1.86, 0.27), (0.94, 0.14, 2.0, 0.28), (0.1, 0.5, 2.2, 0.36)):
        bille(p, "Leaf", (x, y, z), (r, r, r * 0.72), 9, 5)
        bille(p, "Lime", (x - 0.04, y - 0.1, z + 0.16 * r / 0.4), (r * 0.7, r * 0.7, r * 0.55), 8, 4)
    box(p("Wood"), (-0.02, -0.16, 1.14), (1.36, 0.92, 0.07))  # plate-forme
    for s in (-1, 1):
        beam(p("Bark"), (s * 0.56, -0.5, 1.1), (s * 0.14, -0.1, 0.7), 0.07)
    box(p("Plank"), (-0.1, -0.14, 1.48), (0.72, 0.6, 0.62))
    for i in range(6):
        box(p("Wood"), (-0.43 + 0.13 * i, -0.45, 1.48), (0.022, 0.02, 0.62))
    slab(p("Plank"), [(-0.36, 0), (0.36, 0), (0, 0.34)], 0.58, T((-0.1, -0.14, 1.79)))
    for s in (-1, 1):
        m = T((-0.1, -0.16, 2.16)) @ (rot("Y", 43) if s > 0 else rot("Z", 180) @ rot("Y", 43))
        for j in range(4):
            box(p("Roof"), (0.09 + 0.15 * j, 0, 0.02), (0.19, 0.8, 0.04), m, rot("Y", 5))
    porte(p, T((-0.26, -0.45, 1.18)), 0.2, 0.4, "Wood", "Red")
    cadre(p, T((0.08, -0.45, 1.38)), [(-0.09, 0), (0.09, 0), (0.09, 0.2), (-0.09, 0.2)], 0.05, 1.25)
    cadre(p, T((-0.1, -0.44, 1.9)), rond(0.055, 8), 0.04, 1.4)
    for x in (-0.66, -0.4, 0.36, 0.62):  # garde-corps
        rod(p("Bark"), (x, -0.58, 1.14), (x, -0.58, 1.38), 0.024, 0.024, 4)
    for x0, x1 in ((-0.68, -0.38), (0.34, 0.64)):
        rod(p("Bark"), (x0, -0.58, 1.36), (x1, -0.58, 1.36), 0.022, 0.022, 4)
    a, b_ = V((-0.02, -0.66, 0.16)), V((-0.02, -0.62, 1.16))  # échelle de corde
    for s in (-0.11, 0.11):
        rod(p("Cream"), a + V((s, 0, 0)), b_ + V((s, 0, 0)), 0.014, 0.014, 3)
    for i in range(7):
        q = a.lerp(b_, (i + 0.4) / 7)
        rod(p("Wood"), q - V((0.13, 0, 0)), q + V((0.13, 0, 0)), 0.022, 0.022, 4)
    for x, z in ((0.5, 0.86), (-0.74, 1.4)):
        rod(p("Dark"), (x, -0.56, z + 0.1), (x, -0.56, z + 0.24), 0.008, 0.008, 3)
        lanterne(p, (x, -0.56, z), 0.085)
    for x in (0.74, 0.96):  # balançoire
        rod(p("Cream"), (x, 0.02, 0.66), (x, 0.08, 1.88), 0.011, 0.011, 3)
    box(p("Wood"), (0.85, 0.02, 0.66), (0.3, 0.13, 0.035))
    for a_ in (205, 290, 340):
        fougere(p, polar(a_, 0.5, 0.2), 0.16, 4, a_)


def portail(p):  # portail des fées : anneau de racines, tourbillon de lumière
    c = V((0, 0, 1.36))
    for k, (r, w, ph) in enumerate(((0.92, 0.1, 0), (0.95, 0.08, 120), (0.93, 0.07, 240))):  # trois racines torsadées
        pts = []
        for i in range(37):
            a = -82 + 344 * i / 36
            tw = math.radians(ph + a * 4)
            q = V(polar(a, r + 0.1 * math.cos(tw)))
            pts.append(c + V((q.x, 0.1 * math.sin(tw), q.y)))
        tube(p("Bark" if k < 2 else "Root"), pts, 0, 0, 5, rads=[w * (0.7 + 0.5 * abs(math.cos(math.radians(-82 + 344 * i / 36) / 2 + 0.8))) for i in range(37)])
    with peau(p, "Root", 420, 0.04, 1) as b:  # la souche qui les porte
        limb(b, (0, 0, 0.06), (0, 0, 0.4), r0=0.14, r1=0.36, segs=9)
        for q in ((-0.6, -0.1, 0.34), (0.62, -0.1, 0.36), (0.2, 0.4, 0.26), (-0.2, -0.42, 0.28)):
            limb(b, (0, 0, 0.36), V((0, 0, 0.42)).lerp(V(q), 0.6), q, r0=0.16, r1=0.05, segs=6)
    lathe(p("Veil"), [(-0.02, 0), (-0.02, 0.84), (0.02, 0.84), (0.02, 0)], T(c) @ rot("X", 90), 24)  # voile de lumière
    for k in range(3):  # bras du tourbillon
        pts = [c + V((r * math.cos(a), -0.045, r * math.sin(a))) for r, a in ((0.08 + 0.7 * u, math.radians(120 * k + 250 * u)) for u in (i / 12 for i in range(13)))]
        tube(p("Glow"), pts, 0, 0, 4, rads=[0.012 + 0.04 * math.sin(math.pi * min(1, i / 12 * 0.9 + 0.06)) for i in range(13)])
    bille(p, "White", c + V((0, -0.05, 0)), (0.1, 0.05, 0.1), 8, 5)
    for i, a in enumerate((20, 52, 88, 128, 160, 200, 335)):  # feuilles et fleurs
        q = c + V((1.04 * math.cos(math.radians(a)), -0.06, 1.04 * math.sin(math.radians(a))))
        for e in (-40, 30):
            d = math.radians(a + e)
            fin(p("Leaf"), [q, q + V((0.16 * math.cos(d), -0.05, 0.16 * math.sin(d))), q + V((0.32 * math.cos(d), -0.02, 0.32 * math.sin(d)))], [0.02, 0.075, 0.005], (math.sin(d), -0.3, -math.cos(d)), 0.02)
        if i % 2 == 0:
            for j in range(5):
                rod(p("Petal"), q + V((0, -0.06, 0)), q + V((0.085 * math.cos(1.257 * j), -0.09, 0.085 * math.sin(1.257 * j))), 0.012, 0.04, 4)
            bille(p, "Lamp", q + V((0, -0.1, 0)), 0.032, 5, 3)
    for x, y, h in ((-0.42, -0.24, 0.34), (-0.3, -0.36, 0.22), (0.44, -0.24, 0.3), (0.56, -0.14, 0.2)):
        champi(p, (x, y, 0.34), h)
    for i, (x, z, k) in enumerate(((-0.5, 1.9, 1), (0.42, 0.95, 0.8), (0.7, 2.1, 0.8), (-0.95, 0.75, 0.9), (1.15, 1.2, 0.7))):  # fées
        q = V((x, -0.32, z))
        bille(p, "Lamp", q, (0.03 * k, 0.03 * k, 0.05 * k), 5, 4)
        for s in (-1, 1):
            for dz, l in ((0.1, 0.15), (-0.05, 0.1)):
                fin(p("White"), [q, q + V((s * l * 0.5, 0.01, dz * 0.7)) * k, q + V((s * l, 0.02, dz)) * k], [0.008, 0.035 * k, 0.012], (0, 0, 1), 0.006)


def terrier(p):  # maison dans la colline, porte ronde
    terre(p, 1.1, 0.78, 0.52, 14, segs=18)
    hill = bmesh.new()
    for at, k in (((0, 0.12, 0.52), (0.98, 0.62, 0.72)), ((0.55, 0.16, 0.5), (0.46, 0.44, 0.42)), ((-0.6, 0.2, 0.5), (0.42, 0.42, 0.34))):
        ball(hill, at, k)
    hill = relief.fuse(hill, 0.05, 640, soft=1)
    for v in hill.verts:  # la colline s'arrête au sol
        v.co.z = max(v.co.z, 0.47)
    relief.join(p("Moss"), hill)
    m = T((-0.16, -0.5, 0.86))
    lathe(p("Pale"), [(-0.12, 0), (-0.12, 0.4), (0.1, 0.4), (0.1, 0)], m @ rot("X", 90), 16)  # façade de pierre, porte ronde
    revolve(p("Wood"), [(0.02, 0.27), (0.02, 0.35), (0.15, 0.35), (0.15, 0.27)], m @ rot("X", 90), 16)
    lathe(p("Door"), [(0, 0), (0, 0.28), (0.12, 0.28), (0.12, 0)], m @ rot("X", 90), 16)
    for i in range(5):
        x = -0.18 + 0.09 * i
        h = 2 * math.sqrt(0.26 ** 2 - x * x)
        box(p("Wood"), (x, -0.125, 0), (0.014, 0.012, h), m)
    bille(p, "Gold", m @ V((0, -0.15, 0)), 0.04, 7, 5)
    for x, z, r in ((0.52, 0.86, 0.15), (-0.74, 0.76, 0.12)):  # hublots
        q = T((x, -0.42 if x > 0 else -0.34, z)) @ rot("Z", 12 if x > 0 else -20)
        lathe(p("Pale"), [(-0.3, 0), (-0.3, r * 1.5), (0.0, r * 1.5), (0.0, 0)], q @ rot("X", 90), 12)
        cadre(p, q @ T((0, -0.02, 0)), rond(r, 12), 0.05, 1.25)
    for i, (x, y, w) in enumerate(((-0.14, -0.7, 0.34), (-0.08, -0.79, 0.3))):  # seuil
        box(p("Pale"), (x, y, 0.53 - 0.03 * i), (w, 0.12, 0.05))
    for s, x0, x1 in ((-1, -0.86, -0.4), (1, 0.16, 0.86)):  # barrière
        n = 4 if s < 0 else 5
        for i in range(n):
            x = x0 + (x1 - x0) * i / (n - 1)
            y = -0.68 + 0.36 * abs(x) ** 2.2
            slab(p("White"), [(-0.03, 0), (0.03, 0), (0.03, 0.2), (0, 0.25), (-0.03, 0.2)], 0.03, T((x, y, 0.5)))
            if i < n - 1:
                x2 = x0 + (x1 - x0) * (i + 1) / (n - 1)
                rod(p("White"), (x, y, 0.62), (x2, -0.68 + 0.36 * abs(x2) ** 2.2, 0.62), 0.016, 0.016, 4)
    lathe(p("Pale"), [(0, 0), (0, 0.1), (0.34, 0.085), (0.34, 0.12), (0.4, 0.12), (0.4, 0)], T((0.5, 0.14, 0.86)), 8)  # cheminée
    for z, r in ((1.42, 0.07), (1.57, 0.1), (1.76, 0.13)):
        bille(p, "White", (0.5 + (z - 1.35) * 0.35, 0.14, z), r, 7, 5)
    with peau(p, "Bark", 260, 0.035, 1) as b:  # le chêne du sommet
        limb(b, (-0.2, 0.14, 1.12), (-0.24, 0.14, 1.5), (-0.14, 0.14, 1.8), r0=0.14, r1=0.08, segs=8)
        limb(b, (-0.22, 0.14, 1.5), (-0.5, 0.14, 1.72), r0=0.07, r1=0.035, segs=6)
        for a in (200, 330, 70):
            limb(b, (-0.2, 0.14, 1.22), V(polar(a, 0.26, 1.14)) + V((-0.2, 0.14, 0)), r0=0.07, r1=0.03, segs=5)
    for x, z, r in ((-0.12, 2.02, 0.4), (-0.52, 1.84, 0.28), (0.24, 1.86, 0.27)):
        bille(p, "Leaf", (x, 0.14, z), (r, r * 0.95, r * 0.72), 9, 5)
    for i in range(9):  # fleurs dans l'herbe
        a, r = 200 + 18 * i, 0.7 + 0.1 * (i % 3)
        q = V((r * 1.2 * math.cos(math.radians(a)), r * 0.72 * math.sin(math.radians(a)), 0.54))
        bille(p, ("Red", "Gold", "White")[i % 3], q + V((0, 0, 0.06)), 0.035, 5, 3)
        rod(p("Leaf"), q - V((0, 0, 0.03)), q + V((0, 0, 0.05)), 0.01, 0.01, 3)
    for a, l in ((215, 0.3), (268, 0.24), (318, 0.34), (160, 0.3), (20, 0.3)):
        q = polar(a, 0.62, 0.36)
        tube(p("Bark"), [q, V((q.x * 0.9, q.y * 0.8, 0.22)), V((q.x * 0.66, q.y * 0.6, 0.36 - l))], 0.035, 0.01, 4)


def cromlech(p):  # cercle de pierres levées
    terre(p, 1.24, 1.0, 0.5, 21, segs=18, top="Moss", rock="Earth")
    n, r, ry = 9, 0.94, 0.72
    pos = []
    for i in range(n):
        a = 90 + 360 * i / n + 20
        pos.append((V((r * math.cos(math.radians(a)), ry * math.sin(math.radians(a)), 0.46)), a))
    tall = [1.1, 1.02, 1.08, 0.86, 0.4, 0.5, 0.84, 1.06, 1.12]
    for i, (q, a) in enumerate(pos):
        if i == 5:  # une pierre est tombée
            bloc_brut(p("Slab"), q + V((0.1, -0.02, 0.08)), (0.24, 0.2, 0.62), 30 + i, 0, 82)
        else:
            bloc_brut(p("Slab"), q, (0.27, 0.23, tall[i]), 30 + i, a + 90, 3 * math.sin(3 * i), 0.8)
    for i in (0, 7):  # linteaux du fond
        (u, _), (v, _) = pos[i], pos[(i + 1) % n]
        a, b = u + V((0, 0, tall[i] + 0.03)), v + V((0, 0, tall[(i + 1) % n] + 0.03))
        c, d = (a + b) / 2, b - a
        box(p("Slab"), (0, 0, 0.07), (d.length + 0.3, 0.27, 0.17), T(c) @ rot("Z", math.degrees(math.atan2(d.y, d.x))) @ rot("Y", -math.degrees(math.asin(d.z / d.length))))
    for k, (rr, w) in enumerate(((0.52, 0.03), (0.34, 0.022))):  # cercle de lumière au sol
        revolve(p("Rune"), [(0.49, rr - w), (0.49, rr + w), (0.525, rr + w * 0.7), (0.525, rr - w * 0.7)], Matrix.Diagonal((1, 0.78, 1, 1)), 20)
    for i in range(8):
        a = 45 * i
        rod(p("Rune"), V((0.36 * math.cos(math.radians(a)), 0.28 * math.sin(math.radians(a)), 0.51)), V((0.5 * math.cos(math.radians(a)), 0.39 * math.sin(math.radians(a)), 0.51)), 0.018, 0.018, 3)
    lathe(p("Pale"), [(0.46, 0), (0.46, 0.2), (0.6, 0.17), (0.62, 0)], segs=8)  # autel et cristal
    lathe(p("Glow"), [(0.66, 0), (0.84, 0.1), (1.12, 0.12), (1.46, 0.04), (1.54, 0)], segs=6)
    for i in range(6):
        q = polar(60 * i + 20, 0.27, 0.9 + 0.09 * (i % 3))
        lathe(p("Pale"), [(-0.05, 0), (0, 0.035), (0.05, 0)], T(q), 5)
    for i in (1, 3, 8):  # marques sur les pierres
        q, a = pos[i]
        d = V((-q.x, -q.y, 0)).normalized() if q.y > 0 else V((0, -1, 0))
        for j in range(3):
            m = T(q + d * 0.11 + V((0, 0, 0.3 + 0.2 * j))) @ rot("Z", math.degrees(math.atan2(d.y, d.x)) + 90)
            slab(p("Rune"), [(-0.045, 0), (0, -0.045), (0.045, 0), (0, 0.045)] if (i + j) % 2 else [(-0.05, -0.012), (0.05, -0.012), (0.05, 0.012), (-0.05, 0.012)], 0.05, m)
    for x, y, h, a in ((-1.05, -0.3, 0.17, 20), (0.98, -0.42, 0.18, 50), (-0.4, -0.78, 0.15, 0), (0.44, -0.8, 0.16, 30)):
        fougere(p, (x, y, 0.49), h, 4, a)
    for i in (0, 2, 7):
        q, _ = pos[i]
        bille(p, "Moss", q + V((0, -0.02, tall[i] + (0.17 if i != 2 else 0))), (0.13, 0.12, 0.04), 7, 3)


def loup(p):  # loup hurlant devant la pleine lune
    lathe(p("Moon"), [(-0.05, 0), (-0.05, 0.88), (0.0, 0.92), (0.05, 0.88), (0.05, 0)], T((0.06, 0.46, 1.92)) @ rot("X", 90), 28)
    for x, z, r in ((-0.44, 0.34, 0.14), (0.42, 0.42, 0.1), (0.52, -0.2, 0.17), (-0.58, -0.12, 0.08), (0.12, 0.62, 0.08)):  # cratères
        lathe(p("Crater"), [(0, 0), (0, r), (0.02, r * 0.85), (0.02, 0)], T((0.06 + x, 0.4, 1.92 + z)) @ rot("X", 90), 10)
    with peau(p, "Fur", 1150, 0.026, 2) as b:
        ball(b, (0.36, 0, 1.12), (0.27, 0.22, 0.27))
        limb(b, (0.34, 0, 1.16), (0.0, 0, 1.42), (-0.2, 0, 1.54), r0=0.25, r1=0.25, segs=10)
        limb(b, (-0.2, 0, 1.58), (-0.26, 0, 1.86), (-0.3, 0, 2.04), r0=0.23, r1=0.15, segs=9)
        limb(b, (-0.3, 0, 2.06), (-0.42, 0, 2.28), (-0.5, 0, 2.48), r0=0.14, r1=0.05, segs=8)
        limb(b, (-0.36, 0, 2.06), (-0.52, 0, 2.2), (-0.62, 0, 2.32), r0=0.08, r1=0.035, segs=7)
        for s in (-1, 1):
            limb(b, (-0.24, s * 0.12, 1.46), (-0.28, s * 0.13, 1.16), (-0.3, s * 0.13, 0.94), r0=0.13, r1=0.06, segs=7)
            limb(b, (-0.3, s * 0.13, 0.95), (-0.42, s * 0.13, 0.93), r0=0.065, r1=0.05, segs=6)
            limb(b, (0.4, s * 0.14, 1.06), (0.2, s * 0.17, 1.02), (0.3, s * 0.17, 0.92), r0=0.17, r1=0.07, segs=7)
            limb(b, (0.28, s * 0.17, 0.93), (0.1, s * 0.17, 0.92), r0=0.06, r1=0.05, segs=6)
            rod(b, (-0.18, s * 0.08, 2.14), (0.04, s * 0.12, 2.24), 0.075, 0.012, 6)
        tube(b, smooth([(0.55, 0, 1.06), (0.8, 0, 0.98), (0.98, 0, 1.12), (1.08, 0, 1.3)]), 0, 0, 7, rads=[0.07, 0.09, 0.11, 0.13, 0.13, 0.12, 0.1, 0.07, 0.04, 0.015])
    ball(p("Cream"), (-0.32, 0, 1.68), (0.17, 0.16, 0.28), segs=9, rings=6)
    bille(p, "Dark", (-0.51, 0, 2.5), (0.045, 0.045, 0.04), 7, 4)
    for s in (-1, 1):
        fin(p("Dark"), [(-0.36, s * 0.115, 2.2), (-0.31, s * 0.13, 2.16), (-0.26, s * 0.125, 2.15)], [0.005, 0.018, 0.004], (0.5, 0, 0.8), 0.012)
        for i in range(4):  # poils du cou
            z = 1.5 + 0.12 * i
            tine(p("Fur"), (-0.12 + 0.02 * i, s * 0.12, z + 0.06), (0.04, s * 0.16, z), (0.16, s * 0.16, z - 0.1), r0=0.07, r1=0.005, segs=4)
    with peau(p, "Stone", 620, 0.045, 0) as b:  # l'éperon rocheux
        limb(b, (0.1, 0.05, 0.06), (0.12, 0.05, 0.4), r0=0.15, r1=0.44, segs=9)
        limb(b, (0.42, 0.05, 0.6), (-0.3, 0, 0.72), (-0.74, 0, 0.84), r0=0.36, r1=0.13, segs=8)
        limb(b, (0.3, 0.08, 0.5), (0.72, 0.08, 0.72), r0=0.34, r1=0.24, segs=8)
        limb(b, (0.0, -0.1, 0.4), (-0.42, -0.12, 0.42), r0=0.26, r1=0.08, segs=7)
    ball(p("Moss"), (0.34, 0.02, 0.9), (0.46, 0.27, 0.07), segs=11, rings=4)
    ball(p("Moss"), (-0.5, 0, 0.9), (0.24, 0.13, 0.04), segs=9, rings=4)
    sapin(p, (0.86, 0.2, 0.86), 0.66)
    sapin(p, (0.66, 0.34, 0.86), 0.9, 30)
    sapin(p, (-0.62, 0.3, 0.62), 0.6, 10)
    fougere(p, (0.6, -0.2, 0.88), 0.16, 5, 10)
    for x, z in ((0.1, 0.42), (0.3, 0.3), (-0.12, 0.3)):
        slab(p("Rune"), [(-0.05, 0), (0, -0.07), (0.05, 0), (0, 0.07)], 0.05, T((x, -0.37 + 0.25 * (0.42 - z), z)))


def tour_guet(p):  # tour de guet des gardes forestiers
    for sx in (-1, 1):  # quatre pieds qui s'écartent vers le haut
        for sy in (-1, 1):
            rod(p("Bark"), (sx * 0.16, sy * 0.14, 0.02), (sx * 0.46, sy * 0.36, 1.46), 0.065, 0.05, 6)
    for k, z in enumerate((0.34, 0.74, 1.14)):
        x, y = 0.16 + 0.3 * z / 1.46, 0.14 + 0.22 * z / 1.46
        for s in (-1, 1):
            rod(p("Wood"), (-x - 0.05, s * y, z), (x + 0.05, s * y, z), 0.036, 0.036, 5)
            rod(p("Wood"), (s * x, -y - 0.05, z), (s * x, y + 0.05, z), 0.036, 0.036, 5)
        z2 = z + 0.36
        x2, y2 = 0.16 + 0.3 * z2 / 1.46, 0.14 + 0.22 * z2 / 1.46
        for s in (-1, 1):
            rod(p("Wood"), (-x * s, -y, z), (x2 * s, -y2, z2), 0.026, 0.026, 4)
            rod(p("Cream"), (s * x - 0.05, -y - 0.02, z - 0.02), (s * x + 0.05, -y - 0.02, z + 0.03), 0.05, 0.05, 5)
    box(p("Wood"), (0, 0, 1.5), (1.34, 1.06, 0.08))
    for i in range(8):
        box(p("Plank"), (-0.58 + 0.166 * i, 0, 1.55), (0.15, 1.1, 0.03))
    for s in (-1, 1):  # palissade
        for i in range(8):
            x = -0.6 + 0.171 * i
            if not (s < 0 and i in (3, 4)):
                lathe(p("Wood"), [(0, 0), (0, 0.06), (0.32, 0.06), (0.42, 0)], T((x, s * 0.5, 1.55)), 5)
        for i in range(4):
            lathe(p("Wood"), [(0, 0), (0, 0.06), (0.32, 0.06), (0.42, 0)], T((s * 0.63, -0.3 + 0.2 * i, 1.55)), 5)
        rod(p("Bark"), (-0.66, s * 0.56, 1.76), (0.66, s * 0.56, 1.76), 0.022, 0.022, 4) if s > 0 else None
        for y in (-0.44, 0.44):
            rod(p("Bark"), (s * 0.56, y, 1.55), (s * 0.5, y * 0.92, 2.4), 0.05, 0.045, 6)
    for rank, (z0, r0, z1, r1) in enumerate(((2.3, 0.92, 2.66, 0.5), (2.58, 0.64, 2.94, 0.22), (2.86, 0.36, 3.14, 0.02))):  # toit de chaume à étages
        lathe(p("Straw" if rank % 2 == 0 else "Thatch"), [(z0 + 0.03, 0), (z0, r0 * 0.96), (z0 + 0.05, r0), (z1, r1), (z1 + 0.01, 0)], rot("Z", 22.5) @ Matrix.Diagonal((1, 0.86, 1, 1)), 8)
    rod(p("Bark"), (0, 0, 3.05), (0, 0, 3.46), 0.026, 0.02, 5)
    loft(p("Red"), [[(0.02, y, 3.44), (0.02, y, 3.2), (0.02, y + 0.02, 3.2), (0.02, y + 0.02, 3.44)] if x == 0 else [(x, y, 3.43 - d), (x, y, 3.21 - d), (x, y + 0.02, 3.21 - d), (x, y + 0.02, 3.43 - d)] for x, y, d in ((0, 0, 0), (0.2, -0.05, 0.01), (0.4, 0.03, 0.03), (0.56, -0.02, 0.05))])
    slab(p("Gold"), [(-0.05, 0), (0, -0.06), (0.05, 0), (0, 0.06)], 0.03, T((0.26, -0.05, 3.31)))
    a, b = V((-0.04, -0.46, 0.1)), V((-0.04, -0.54, 1.56))  # échelle
    for s in (-0.11, 0.11):
        rod(p("Wood"), a + V((s, 0, 0)), b + V((s, 0, 0.2)), 0.024, 0.024, 4)
    for i in range(9):
        q = a.lerp(b, (i + 0.5) / 9)
        rod(p("Wood"), q - V((0.11, 0, 0)), q + V((0.11, 0, 0)), 0.018, 0.018, 4)
    lathe(p("Gold"), [(0, 0), (0, 0.09), (0.13, 0.17), (0.13, 0.12), (0.08, 0)], T((0.0, 0.1, 1.72)), 8)  # brasier d'alerte
    lathe(p("Lamp"), [(0.07, 0), (0.12, 0.12), (0.24, 0.09), (0.42, 0)], T((0.0, 0.1, 1.72)), 7)
    band(p("Gold"), 0.13, 0.13, 0.03, T((0.46, -0.6, 1.5)) @ rot("X", 90), 10, 4)  # cor et bouclier
    lathe(p("Red"), [(0, 0), (0, 0.17), (0.03, 0.15), (0.05, 0)], T((-0.42, -0.57, 1.76)) @ rot("X", 90), 10)
    revolve(p("Gold"), [(0, 0.15), (0, 0.19), (0.035, 0.19), (0.035, 0.15)], T((-0.42, -0.57, 1.76)) @ rot("X", 90), 10)
    lierre(p, [(-0.18, -0.2, 0.1), (-0.27, -0.26, 0.4), (-0.3, -0.3, 0.72), (-0.4, -0.35, 1.05), (-0.42, -0.4, 1.38)], 0.13, 0.02)
    with peau(p, "Stone", 220, 0.045, 0) as b_:
        ball(b_, (0, 0, 0.1), (0.4, 0.34, 0.12))
    bille(p, "Moss", (0.1, -0.12, 0.2), (0.2, 0.16, 0.05), 7, 3)
    lanterne(p, (0.6, -0.62, 1.32), 0.08)
    rod(p("Dark"), (0.6, -0.62, 1.4), (0.6, -0.54, 1.5), 0.01, 0.01, 3)


def observatoire(p):  # observatoire des étoiles
    lathe(p("Pale"), [(0, 0), (0.0, 0.2), (0.3, 0.44), (0.62, 0.5), (1.2, 0.56), (1.24, 0)], segs=12)
    for i in range(12):  # contreforts
        a = 30 * i
        if i % 2 == 0:
            tube(p("Stone"), [polar(a, 0.24, 0.05), polar(a, 0.47, 0.3), polar(a, 0.54, 0.64), polar(a, 0.6, 1.2)], 0.055, 0.05, 4)
    for z, r in ((0.62, 0.53), (1.18, 0.6)):
        revolve(p("Gold"), [(z - 0.03, r - 0.06), (z - 0.03, r + 0.05), (z + 0.03, r + 0.05), (z + 0.03, r - 0.06)], segs=18)
    revolve(p("Stone"), [(1.2, 0.4), (1.2, 0.76), (1.29, 0.78), (1.29, 0.4)], segs=18)  # balcon
    for i in range(18):
        rod(p("Gold"), polar(20 * i, 0.74, 1.28), polar(20 * i, 0.74, 1.43), 0.014, 0.014, 3)
    revolve(p("Gold"), [(1.42, 0.72), (1.42, 0.765), (1.455, 0.765), (1.455, 0.72)], segs=18)
    r, z0 = 0.6, 1.3
    segs, gap = 20, (15 - 1, 15, 15 + 1)  # coupole ouverte devant (-Y = 270°)
    for i in range(segs):
        a0, a1 = 18 * i - 9 + 0.0, 18 * i + 9
        if i in (15,):
            continue
        rows = []
        for e in (0, 22, 44, 66, 86):
            c_, s_ = math.cos(math.radians(e)), math.sin(math.radians(e))
            rows.append([V(polar(a0, r * c_, z0 + 0.12 + r * s_)), V(polar(a1, r * c_, z0 + 0.12 + r * s_)), V(polar(a1, (r - 0.05) * c_, z0 + 0.12 + (r - 0.05) * s_)), V(polar(a0, (r - 0.05) * c_, z0 + 0.12 + (r - 0.05) * s_))])
        loft(p("Dome"), rows)
    lathe(p("Dome"), [(1.2, 0), (1.2, r), (z0 + 0.12, r), (z0 + 0.12, 0)], segs=20)
    for a in (261, 279):  # rails de la fente
        path(p("Gold"), [polar(a, (r + 0.012) * math.cos(math.radians(e)), z0 + 0.12 + (r + 0.012) * math.sin(math.radians(e))) for e in (0, 22, 44, 66, 88)], 0.022, 4)
    for i in range(9):  # étoiles sur la coupole
        a, e = 200 + 40 * (i % 3) + (30 if i > 4 else 0) + 7 * i, 20 + 19 * (i // 3)
        if abs((a % 360) - 270) > 14:
            bille(p, "Glow", polar(a, (r + 0.006) * math.cos(math.radians(e)), z0 + 0.12 + (r + 0.006) * math.sin(math.radians(e))), 0.028, 5, 3)
    d = V((0, -0.72, 0.69)).normalized()  # la lunette
    q = V((0, -0.1, 1.56))
    rod(p("Gold"), q - d * 0.1, q + d * 0.5, 0.1, 0.12, 12)
    rod(p("Dark"), q + d * 0.46, q + d * 0.9, 0.14, 0.15, 12)
    for u in (0.44, 0.9):
        rod(p("Gold"), q + d * (u - 0.03), q + d * (u + 0.04), 0.175, 0.175, 12)
    rod(p("Glow"), q + d * 0.93, q + d * 0.955, 0.13, 0.13, 12)
    porte(p, T((0, -0.53, 0.66)) @ rot("X", 5), 0.24, 0.42, "Gold", "Wood")
    for a in (225, 315):
        cadre(p, T(polar(a, 0.555, 0.8)) @ rot("Z", a + 90) @ rot("X", 5), arch(0.13, 0.24, 5), 0.06, 1.3, "Stone")
    c = V((0.0, 0.0, 2.36))  # sphère armillaire
    rod(p("Gold"), (0, 0, 1.98), (0, 0, 2.2), 0.05, 0.02, 6)
    bille(p, "Lamp", c, 0.08, 8, 5)
    for rx, ry_ in ((90, 0), (20, 30), (70, 60)):
        band(p("Gold"), 0.24, 0.24, 0.02, T(c) @ rot("Z", ry_) @ rot("X", rx), 16, 4)
    for i, (a, rr, z, k, col) in enumerate(((205, 1.0, 1.75, 0.09, "Red"), (335, 1.06, 2.05, 0.12, "Dome"), (180, 0.95, 2.3, 0.06, "Lamp"), (20, 0.98, 2.4, 0.07, "Glow"))):  # planètes
        q = polar(a, rr, z)
        bille(p, col, q, k, 9, 6)
        if i == 1:
            band(p("Gold"), k * 1.6, k * 1.6, 0.02, T(q) @ rot("X", 24) @ rot("Y", 18), 14, 4)
    lierre(p, [polar(238, 0.47, 0.3), polar(240, 0.54, 0.55), polar(236, 0.57, 0.8), polar(240, 0.6, 1.08)], 0.12, 0.02)
    lierre(p, [polar(300, 0.4, 0.22), polar(297, 0.52, 0.44), polar(301, 0.56, 0.62)], 0.12, 0.02)


# --- Paliers 47 à 60 -----------------------------------------------------------------------------------------------------
def tourelle(p, at, h: float, r: float, roof: str = "Roof", wall: str = "Pale", segs: int = 8, lit: bool = True, bulb: bool = True, turn: float = 0):
    """Tour ronde à toit pointu, fenêtre éclairée face à la caméra."""
    m = T(at) @ rot("Z", turn)
    lathe(p(wall), [(-0.05 * h, 0), (-0.05 * h, r * 1.08), (h * 0.72, r * 0.88), (h * 0.8, r * 1.16), (h, r * 1.16), (h, 0)], m, segs)
    if bulb:
        lathe(p(roof), [(h, 0), (h, r * 1.34), (h + r * 0.9, r * 1.0), (h + r * 1.9, r * 0.42), (h + r * 3.6, 0)], m, segs)
    else:
        lathe(p(roof), [(h, 0), (h, r * 1.42), (h + r * 3.0, 0)], m, segs)
    if lit:
        slab(p("Lamp"), arch(r * 0.5, r * 0.95, 3), r * 0.5, m @ T((0, -r * 0.82, h * 0.4)))


def temple(p):  # temple oublié : la pyramide à degrés mangée par un figuier
    terre(p, 1.22, 1.0, 0.56, 31, segs=18, rock="Earth")
    rng = random.Random(8)
    steps = [(1.92, 0.5), (1.5, 0.78), (1.1, 1.06), (0.74, 1.34)]
    for i, (w, z) in enumerate(steps):
        hull(p("Slab"), [(-w / 2, z), (w / 2, z), (w / 2 - 0.05, z + 0.24), (-w / 2 + 0.05, z + 0.24)], -w * 0.42, w * 0.42, 0.03, 0.985)
        box(p("Pale"), (0, 0, z + 0.26), (w * 0.99, w * 0.86, 0.05))
        for k in range(6 - i):  # blocs gravés de la façade, mousse sur les marches
            x = (k - (5 - i) / 2) * w / (6 - i)
            if abs(x) > 0.24:
                box(p("Stone"), (x, -w * 0.42, z + 0.12), (w / (6 - i) * 0.62, 0.05, 0.11))
        for s in (-1, 1):
            bille(p, "Moss", (s * w * rng.uniform(0.32, 0.42), -w * 0.38, z + 0.29), (0.17, 0.12, 0.04), 7, 3)
    for i in range(12):  # escalier
        z = 0.54 + 0.089 * i
        box(p("Pale"), (0, -0.92 + 0.052 * i, z), (0.34, 0.14, 0.09))
    for s in (-1, 1):
        hull(p("Slab"), [(-0.95, 0.5), (-0.24, 1.64), (-0.1, 1.64), (-0.1, 0.5)], -0.05, 0.05, 0.01, 0.99, T((s * 0.23, 0, 0)) @ rot("Z", 90))
        lathe(p("Lamp"), [(0, 0), (0.03, 0.06), (0.09, 0.045), (0.2, 0)], T((s * 0.23, -0.92, 0.62)), 6)
        lathe(p("Stone"), [(0, 0), (0, 0.05), (0.08, 0.09), (0.1, 0)], T((s * 0.23, -0.92, 0.54)), 6)
    box(p("Slab"), (0, 0.04, 1.84), (0.6, 0.46, 0.42))  # sanctuaire
    slab(p("Glow"), [(-0.12, 0), (0.12, 0), (0.09, 0.28), (-0.09, 0.28)], 0.06, T((0, -0.19, 1.64)))
    for s in (-1, 1):
        box(p("Pale"), (s * 0.17, -0.22, 1.79), (0.08, 0.1, 0.32))
    hull(p("Pale"), [(-0.4, 2.0), (0.4, 2.0), (0.34, 2.14), (-0.34, 2.14)], -0.3, 0.36, 0.03, 0.97)
    disc(p("Gold"), (0, -0.31, 2.07), (0, -1, 0), 0.085, 0.05, 10)
    with peau(p, "Bark", 760, 0.036, 1) as b:  # le figuier : tronc sur le sanctuaire, racines qui coulent sur les degrés
        limb(b, (0.06, 0.12, 2.1), (0.1, 0.12, 2.4), (0.02, 0.12, 2.6), r0=0.17, r1=0.1, segs=8)
        for q in ((0.5, 0.1, 2.62), (-0.44, 0.1, 2.66)):
            limb(b, (0.06, 0.12, 2.34), q, r0=0.08, r1=0.04, segs=6)
        for s in (-1, 1):
            for off, y in ((0, -0.24), (0.14, 0.1)):
                limb(b, (s * 0.1, 0.06, 2.2), (s * (0.36 + off), y, 2.08), (s * (0.44 + off), y - 0.1, 1.64), (s * (0.62 + off), y - 0.24, 1.34), (s * (0.78 + off), y - 0.4, 1.04), (s * (0.94 + off * 0.6), y - 0.5, 0.6), r0=0.08, r1=0.04, segs=6)
    for x, y, z, k in ((0.04, 0.12, 2.76, 0.42), (0.56, 0.1, 2.7, 0.3), (-0.52, 0.12, 2.74, 0.31), (0.1, 0.5, 2.6, 0.32)):
        bille(p, "Leaf", (x, y, z), (k, k, k * 0.62), 9, 5)
    for x in (-0.62, -0.3, 0.36, 0.66):  # lianes
        lierre(p, [(x, -0.12, 2.6), (x * 1.02, -0.18, 2.36), (x, -0.16, 2.16)], 0.11, 0.014)
    for x, y, h, a in ((-1.04, -0.36, 0.2, 10), (1.02, -0.42, 0.2, 40), (-0.6, -0.86, 0.17, 0), (0.62, -0.84, 0.18, 30)):
        fougere(p, (x, y, 0.55), h, 5, a)
    bloc_brut(p("Slab"), (0.92, -0.7, 0.5), (0.22, 0.2, 0.42), 4, 20, 14)
    bloc_brut(p("Slab"), (-0.94, -0.62, 0.52), (0.2, 0.18, 0.3), 5, 0, -20)


def cerisier(p):  # cerisier géant en fleurs
    with peau(p, "Stone", 420, 0.05, 0) as b:
        limb(b, (0, 0, 0.1), (0, 0, 0.3), r0=0.12, r1=0.3, segs=9)
        ball(b, (0, 0, 0.42), (0.72, 0.52, 0.2))
        ball(b, (0.4, -0.1, 0.36), (0.36, 0.34, 0.2))
    ball(p("Moss"), (0, 0, 0.58), (0.68, 0.5, 0.09), segs=14, rings=5)
    with peau(p, "Bark", 1050, 0.034, 1) as b:
        limb(b, (-0.05, 0, 0.5), (-0.26, 0, 0.92), (0.1, 0, 1.28), (0.02, 0.02, 1.62), r0=0.26, r1=0.15, segs=10)
        for pts, r0 in ((((0.06, 0, 1.24), (0.52, -0.02, 1.4), (0.95, 0, 1.72)), 0.14), (((0.0, 0, 1.5), (-0.4, 0, 1.66), (-0.88, 0, 1.72)), 0.13), (((0.02, 0, 1.55), (0.12, 0.1, 1.95)), 0.13), (((0.0, 0, 1.5), (0.1, -0.36, 1.74)), 0.1), (((-0.4, 0, 1.64), (-0.5, 0.05, 1.98)), 0.08)):
            limb(b, *pts, r0=r0, r1=0.045, segs=6)
        for a, l in ((195, 0.62), (235, 0.56), (285, 0.5), (335, 0.62), (30, 0.6), (110, 0.5)):  # racines qui serrent le rocher
            limb(b, (-0.06, 0, 0.66), V(polar(a, l * 0.6, 0.64)), V(polar(a, l * 1.12, 0.5)), V(polar(a, l * 1.0, 0.26)), r0=0.12, r1=0.035, segs=6)
    puffs = ((0.05, 0.02, 2.14, 0.6), (-0.56, 0.04, 2.02, 0.46), (0.62, 0.02, 1.98, 0.46), (-1.0, 0.0, 1.8, 0.32), (1.06, 0.0, 1.8, 0.32), (0.1, 0.46, 1.96, 0.46), (0.1, -0.42, 1.86, 0.36), (-0.36, -0.28, 1.86, 0.28))
    for i, (x, y, z, k) in enumerate(puffs):  # nuages de fleurs : ombre rose, dessus clair
        bille(p, "Petal", (x, y, z), (k, k, k * 0.6), 10, 5)
        bille(p, "Bloom", (x - 0.03, y - 0.09 * k, z + 0.17 * k), (k * 0.84, k * 0.84, k * 0.54), 9, 5)
    rng = random.Random(12)
    for i in range(16):  # pétales qui tombent
        q = V((rng.uniform(-1.05, 1.05), rng.uniform(-0.6, 0.1), rng.uniform(0.7, 1.55)))
        e = V((rng.uniform(-1, 1), rng.uniform(-0.4, 0.4), rng.uniform(-1, 1))).normalized() * 0.09
        fin(p("Bloom"), [q - e, q, q + e], [0.008, 0.045, 0.006], e.cross(V((0, 1, 0.2))), 0.012)
    for x, z, l in ((-0.86, 1.36, 0.3), (0.84, 1.3, 0.34), (0.44, 1.12, 0.2)):  # lanternes de papier
        rod(p("Dark"), (x, -0.08, z + 0.12), (x, -0.06, z + 0.12 + l), 0.009, 0.009, 3)
        lathe(p("Lamp"), [(-0.1, 0), (-0.1, 0.05), (0, 0.1), (0.1, 0.05), (0.1, 0)], T((x, -0.08, z)), 8)
        for s in (-1, 1):
            lathe(p("Red"), [(-0.015, 0), (-0.015, 0.056), (0.015, 0.056), (0.015, 0)], T((x, -0.08, z + s * 0.105)), 8)
    for i, (x, y) in enumerate(((0.32, -0.46), (0.2, -0.5), (0.06, -0.5))):  # petit pas de pierre, banc
        box(p("Pale"), (x, y, 0.56 - 0.02 * i), (0.13, 0.1, 0.05), I, rot("Z", 12 * i))
    box(p("Pale"), (0.36, -0.28, 0.76), (0.36, 0.13, 0.04))
    for s in (-1, 1):
        box(p("Pale"), (0.36 + s * 0.12, -0.28, 0.69), (0.05, 0.1, 0.13))
    fougere(p, (-0.5, -0.24, 0.6), 0.16, 5, 0)


def cascade(p):  # grande cascade en fer à cheval
    terre(p, 1.2, 0.86, 0.6, 41, segs=18)
    wallz = [(-1.0, -0.12, 1.24, 0.42), (-0.84, 0.2, 1.62, 0.44), (-0.5, 0.42, 2.0, 0.48), (-0.05, 0.5, 1.9, 0.56), (0.42, 0.44, 2.1, 0.5), (0.8, 0.22, 1.66, 0.46), (1.0, -0.1, 1.14, 0.4)]
    for i, (x, y, top, w) in enumerate(wallz):  # falaise en orgues de pierre
        for k, (dx, dh, q) in enumerate(((-0.28, 0.0, 0.62), (0.22, -0.1, 0.62), (0.0, -0.42, 0.5))):
            bloc_brut(p("Stone" if k != 1 else "Cliff"), (x + dx * w, y - (0.17 if k == 2 else 0), 0.5), (w * q * 1.3, w * 0.9, top - 0.5 + dh), 60 + 3 * i + k, 20 * k, 0, 0.94)
        lathe(p("Moss"), [(-0.05, 0), (-0.04, w * 0.52), (0.02, w * 0.5), (0.06, w * 0.24), (0.07, 0)], T((x - 0.05, y, top)) @ rot("Z", 30 * i), 8)

    def nappe(x, y, z0, z1, w, out=0.12, lip=0.2):  # nappe d'eau et filets d'écume
        rows = []
        for u, dy, dz, k in ((0, lip, 0.02, 0.8), (0, 0.02, 0.02, 0.95), (0.03, -out * 0.7, 0, 1), (0.5, -out, 0, 1.03), (1, -out * 1.1, 0, 1.14)):
            z = z0 + (z1 - z0) * u + dz
            rows.append([(x - w * k, y + dy, z), (x - w * 0.3 * k, y + dy - 0.03, z), (x + w * 0.35 * k, y + dy - 0.012, z), (x + w * k, y + dy, z), (x, y + dy + 0.05, z - 0.03)])
        loft(p("Water"), rows)
        for j in range(max(2, round(w * 11))):
            u = x + w * (-0.8 + 1.6 * (j + 0.5) / max(2, round(w * 11)))
            path(p("White"), [(u, y - out * 0.6 - 0.025, z0 - 0.02), (u, y - out - 0.035, z0 + (z1 - z0) * (0.35 + 0.3 * (j % 2)))], 0.017, 3)

    nappe(-0.04, 0.2, 1.93, 0.62, 0.34)
    nappe(-0.66, 0.0, 1.5, 0.62, 0.1)
    nappe(0.66, 0.02, 1.44, 0.62, 0.12)
    lathe(p("Water"), [(0, 0), (0, 0.8), (0.03, 0.78), (0.035, 0)], T((0, -0.22, 0.585)) @ Matrix.Diagonal((1.0, 0.62, 1, 1)), 18)
    nappe(0.1, -0.76, 0.625, 0.1, 0.22, 0.08)
    for x, y, k in ((-0.3, 0.02, 0.13), (-0.1, -0.02, 0.16), (0.14, -0.02, 0.15), (0.32, 0.03, 0.11), (-0.66, -0.14, 0.1), (0.66, -0.12, 0.11), (0.02, -0.92, 0.07), (0.22, -0.92, 0.06)):  # brume
        z = 0.64 if y > -0.5 else 0.14
        bille(p, "White", (x, y, z), (k, k * 0.8, k * 0.7), 7, 4)
    for x, y, k in ((-0.44, -0.44, 0.1), (0.48, -0.4, 0.12), (0.36, -0.56, 0.07), (-0.24, -0.6, 0.06)):
        bille(p, "Stone", (x, y, 0.62), (k, k * 0.8, k * 0.8), 6, 4)
    for x, y, z, h, a in ((-0.56, 0.5, 2.02, 0.5, 0), (-0.38, 0.6, 2.0, 0.62, 20), (0.5, 0.52, 2.1, 0.56, 0), (0.32, 0.6, 2.08, 0.44, 40), (-0.9, 0.24, 1.64, 0.42, 10), (0.9, 0.24, 1.66, 0.46, 0), (-1.04, -0.12, 1.26, 0.36, 0), (1.04, -0.1, 1.16, 0.4, 30), (-0.92, -0.44, 0.58, 0.4, 0), (0.94, -0.42, 0.58, 0.44, 0)):
        sapin(p, (x, y, z), h, a)
    c = V((0.0, -0.2, 0.6))  # arc-en-ciel
    for r, col in ((0.74, "Red"), (0.69, "Lamp"), (0.64, "Leaf"), (0.59, "Veil")):
        path(p(col), [c + V((r * math.cos(math.radians(a)), -0.1, r * math.sin(math.radians(a)))) for a in range(8, 173, 15)], 0.026, 4)


def dragon(p):  # vieux dragon couvert de mousse, ailes de feuilles
    with peau(p, "Skin", 1620, 0.034, 2) as b:
        ball(b, (0.1, 0, 0.98), (0.46, 0.38, 0.44))
        ball(b, (-0.12, 0, 1.2), (0.36, 0.34, 0.38))
        neck = smooth([(-0.12, 0, 1.3), (-0.34, 0, 1.66), (-0.22, 0, 2.02), (-0.4, 0, 2.34)], 3)
        tube(b, neck, 0.3, 0.15, 10)
        limb(b, (-0.36, 0, 2.38), (-0.62, 0, 2.34), (-0.9, 0, 2.22), r0=0.19, r1=0.085, segs=9)
        limb(b, (-0.46, 0, 2.24), (-0.72, 0, 2.1), r0=0.1, r1=0.055, segs=7)
        for s in (-1, 1):
            limb(b, (-0.14, s * 0.26, 1.08), (-0.26, s * 0.32, 0.76), (-0.4, s * 0.32, 0.5), r0=0.16, r1=0.09, segs=8)
            ball(b, (-0.46, s * 0.32, 0.46), (0.16, 0.12, 0.08))
            ball(b, (0.24, s * 0.3, 0.76), (0.3, 0.16, 0.28))
            ball(b, (0.0, s * 0.38, 0.5), (0.24, 0.13, 0.09))
            limb(b, (0.02, s * 0.2, 1.42), (0.14, s * 0.34, 1.72), r0=0.12, r1=0.07, segs=6)
        tube(b, smooth([(0.42, 0, 0.8), (0.86, 0.05, 0.56), (0.9, -0.36, 0.42), (0.42, -0.56, 0.36), (-0.1, -0.56, 0.36), (-0.5, -0.56, 0.44), (-0.74, -0.52, 0.62)], 3), 0, 0, 8,
             rads=[0.26 - 0.0122 * i for i in range(19)])
    for i in range(11):  # crête de feuilles, de la tête à la queue
        pts = [*neck[::-1][1:9:1], V((0.12, 0, 1.44)), V((0.34, 0, 1.38)), V((0.52, 0, 1.16))]
        q = V(pts[min(i, len(pts) - 1)])
        back = V((1, 0, 0.35)) if i < 8 else V((0.4, 0, 1))
        w = lerp([(0, 0.15), (7, 0.28), (10, 0.36)], i)
        fin(p("Leaf"), [q + back * w * 0.7, q + back * (w + 0.12), q + back * (w + 0.26) + V((0.03, 0, 0.05))], [0.07, 0.085, 0.004], (-0.35, 0, 1), 0.03)
    for s in (-1, 1):  # ailes : trois grandes feuilles sur une ossature de branche
        root, wrist = V((0.12, s * 0.32, 1.68)), V((0.34, s * 0.86, 2.36))
        tine(p("Bark"), root, root.lerp(wrist, 0.5) + V((0.08, 0, 0.05)), wrist, r0=0.07, r1=0.045, segs=6)
        for tip, w in (((0.5, s * 1.86, 2.62), 0.24), ((0.62, s * 1.78, 2.02), 0.27), ((0.66, s * 1.36, 1.52), 0.27), ((0.5, s * 0.82, 1.3), 0.24)):
            tip = V(tip)
            mid = wrist.lerp(tip, 0.5) + V((0.03, 0, 0.09))
            fin(p("Leaf"), [wrist, wrist.lerp(tip, 0.3) + V((0.02, 0, 0.06)), wrist.lerp(tip, 0.7) + V((0.02, 0, 0.06)), tip], [0.05, w, w * 0.92, 0.005], (tip - wrist).cross(V((1, 0, 0.1))), 0.02)
            path(p("Bark"), [wrist, wrist.lerp(tip, 0.25) + V((-0.01, 0, 0.06)), mid + V((-0.03, 0, 0)), tip], 0.02, 3)
        tine(p("Claw"), wrist, wrist + V((-0.08, s * 0.02, 0.1)), wrist + V((-0.16, 0, 0.12)), r0=0.04, r1=0.005, segs=4)
        a = [V((-0.36, s * 0.1, 2.5)), V((-0.18, s * 0.2, 2.68)), V((-0.02, s * 0.32, 2.92)), V((-0.08, s * 0.36, 3.1))]  # bois
        tine(p("Bark"), *a, r0=0.055, r1=0.012, segs=5)
        for q, e in ((a[1], (-0.12, 0.04, 0.2)), (a[2], (0.14, 0.12, 0.12))):
            tine(p("Bark"), q, q + V((e[0], s * e[1], e[2])), r0=0.032, r1=0.006, segs=4)
        bille(p, "Glow", (-0.56, s * 0.15, 2.42), (0.055, 0.03, 0.04), 6, 4)
        fin(p("Dark"), [(-0.68, s * 0.14, 2.42), (-0.56, s * 0.17, 2.48), (-0.42, s * 0.17, 2.52)], [0.01, 0.035, 0.01], (0, s * 0.5, 1), 0.025)
        bille(p, "Dark", (-0.96, s * 0.045, 2.27), 0.02, 5, 3)
        for i in range(3):  # crocs et griffes
            tine(p("Claw"), (-0.66 - 0.1 * i, s * (0.1 - 0.02 * i), 2.22), (-0.67 - 0.1 * i, s * (0.1 - 0.02 * i), 2.13), r0=0.022, r1=0.003, segs=4)
            tine(p("Claw"), (-0.58, s * 0.32 + 0.08 * (i - 1), 0.46), (-0.7, s * 0.32 + 0.09 * (i - 1), 0.4), r0=0.036, r1=0.006, segs=4)
        for x, y, z, k in ((0.02, 0.24, 1.46, 0.17), (0.3, 0.28, 1.0, 0.17)):
            bille(p, "Moss", (x, s * y, z), (k, k * 0.8, k * 0.45), 8, 4)
        bosquet(p, (0.04, s * 0.24, 1.5), 0.34) if s > 0 else sapin(p, (0.02, s * 0.24, 1.5), 0.36)
    ball(p("Belly"), (-0.19, 0, 1.16), (0.32, 0.25, 0.34), segs=10, rings=7)
    for i in range(4):
        fin(p("Moss"), [(-0.66 + 0.06 * i, 0.03 * (-1) ** i, 2.09), (-0.67 + 0.07 * i, 0.03 * (-1) ** i, 1.9 - 0.04 * (i % 2)), (-0.64 + 0.07 * i, 0, 1.74)], [0.04, 0.05, 0.004], (0, 1, 0), 0.03)  # barbe de mousse
    for i, z in enumerate((0.98, 1.14, 1.3)):
        slab(p("Glow"), [(-0.06, 0), (0, -0.075), (0.06, 0), (0, 0.075)], 0.05, T((-0.5 + 0.03 * abs(i - 1), 0, z)) @ rot("Z", -90))
    with peau(p, "Stone", 380, 0.05, 0) as b:
        limb(b, (0, -0.05, 0.08), (0, -0.05, 0.22), r0=0.1, r1=0.2, segs=9)
        ball(b, (0, -0.08, 0.3), (0.72, 0.54, 0.15))
    fougere(p, (0.5, 0.3, 0.38), 0.18, 5, 0)


def hutte(p, at, r: float, h: float, roof: str, turn: float = 0):
    """Hutte ronde à toit pointu sur sa plate-forme."""
    m = T(at) @ rot("Z", turn)
    lathe(p("Wood"), [(-0.06, 0), (-0.06, r * 1.6), (0, r * 1.66), (0.0, 0)], m, 12)
    lathe(p("Plank"), [(0, 0), (0, r), (h, r * 0.96), (h, 0)], m, 10)
    lathe(p(roof), [(h - 0.06, 0), (h - 0.09, r * 1.45), (h + r * 0.55, r * 0.8), (h + r * 1.7, 0)], m, 10)
    slab(p("Wood"), arch(r * 0.55, h * 0.78, 4), 0.05, m @ T((0, -r * 0.98, 0)))
    slab(p("Dark"), arch(r * 0.38, h * 0.66, 4), 0.05, m @ T((0, -r * 1.02, 0)))
    for a in (222, 318):
        slab(p("Lamp"), rond(r * 0.17, 6), 0.05, m @ T(polar(a, r * 0.97, h * 0.55)) @ rot("Z", a + 90))
    for i in range(12):
        if i not in (9,):
            rod(p("Bark"), m @ V(polar(30 * i, r * 1.55, -0.02)), m @ V(polar(30 * i, r * 1.55, h * 0.34)), 0.014, 0.014, 3)


def passerelle(p, a, b, sag: float, n: int):
    a, b = V(a), V(b)
    pts = [a.lerp(b, i / n) - V((0, 0, sag * math.sin(math.pi * i / n))) for i in range(n + 1)]
    side = (b - a).cross(V((0, 0, 1))).normalized() * 0.09
    for u, v in zip(pts, pts[1:]):
        c, d = (u + v) / 2, v - u
        box(p("Plank"), (0, 0, 0), (d.length * 0.72, 0.18, 0.022), T(c) @ rot("Z", math.degrees(math.atan2(d.y, d.x))) @ rot("Y", -math.degrees(math.asin(d.z / d.length))))
    for s in (-1, 1):
        path(p("Cream"), [q + side * s + V((0, 0, 0.13)) for q in pts[::2]], 0.012, 3)


def village(p):  # village perché dans trois arbres géants
    with peau(p, "Bark", 1050, 0.038, 1) as b:
        for (x, y), h, r in (((-0.74, 0.0), 1.72, 0.2), ((0.06, 0.22), 2.5, 0.23), ((0.8, -0.02), 1.4, 0.18)):
            limb(b, (x * 0.42, y * 0.4, 0.3), (x * 0.95, y, 0.66), (x, y, h), r0=r * 1.25, r1=r * 0.72, segs=9)
        limb(b, (0, 0, 0.08), (0, 0, 0.36), r0=0.14, r1=0.36, segs=10)
        for a in (200, 250, 300, 345, 60, 130):
            limb(b, (0, 0, 0.34), V(polar(a, 0.44, 0.36)), V(polar(a, 0.7, 0.16)), r0=0.14, r1=0.04, segs=6)
        for q0, q1 in (((0.06, 0.22, 2.1), (0.5, 0.2, 2.6)), ((0.06, 0.22, 2.2), (-0.4, 0.3, 2.66)), ((-0.74, 0, 1.56), (-1.06, 0.06, 1.92)), ((0.8, 0, 1.3), (1.12, 0.05, 1.62))):
            limb(b, q0, q1, r0=0.09, r1=0.04, segs=6)
    hutte(p, (-0.74, -0.12, 1.02), 0.24, 0.3, "Straw", 8)
    hutte(p, (0.06, 0.06, 1.62), 0.28, 0.34, "Red")
    hutte(p, (0.8, -0.14, 0.86), 0.23, 0.28, "Thatch", -10)
    hutte(p, (0.02, -0.2, 0.74), 0.2, 0.25, "Straw", 0)
    passerelle(p, (-0.42, -0.1, 1.04), (-0.26, -0.04, 1.6), 0.02, 5)
    passerelle(p, (0.48, -0.02, 1.6), (0.62, -0.1, 0.92), 0.02, 6)
    passerelle(p, (-0.52, -0.34, 1.02), (-0.2, -0.42, 0.76), 0.03, 5)
    passerelle(p, (0.24, -0.42, 0.76), (0.54, -0.36, 0.86), 0.03, 5)
    for x, y, z, k in ((0.06, 0.24, 2.76, 0.5), (0.6, 0.22, 2.68, 0.34), (-0.5, 0.32, 2.72, 0.36), (-0.76, 0.04, 2.0, 0.36), (-1.12, 0.08, 1.94, 0.26), (0.84, 0.02, 1.7, 0.33), (1.2, 0.06, 1.66, 0.24)):
        bille(p, "Leaf", (x, y, z), (k, k, k * 0.66), 9, 5)
        bille(p, "Lime", (x - 0.03, y - 0.08, z + 0.2 * k), (k * 0.72, k * 0.72, k * 0.5), 8, 4)
    for x, y, z, l in ((-1.04, -0.12, 1.5, 0.3), (0.42, -0.2, 2.2, 0.28), (1.1, -0.1, 1.2, 0.26), (-0.32, -0.12, 2.24, 0.26)):
        rod(p("Dark"), (x, y, z), (x, y + 0.08, z + l), 0.009, 0.009, 3)
        lanterne(p, (x, y, z - 0.06), 0.07)
    a, b_ = V((0.0, -0.62, 0.1)), V((0.0, -0.54, 0.72))
    for s in (-0.07, 0.07):
        rod(p("Cream"), a + V((s, 0, 0)), b_ + V((s, 0, 0)), 0.01, 0.01, 3)
    for i in range(6):
        q = a.lerp(b_, (i + 0.4) / 6)
        rod(p("Wood"), q - V((0.08, 0, 0)), q + V((0.08, 0, 0)), 0.014, 0.014, 3)


def palais(p):  # palais des elfes : flèches d'ivoire sur une fleur d'or
    lathe(p("Pale"), [(0, 0), (0, 0.1), (0.14, 0.1), (0.3, 0.2), (0.46, 0.6), (0.56, 0.92), (0.62, 0.94), (0.63, 0)], segs=16)
    for rank, (n, r1, z1, w, col) in enumerate(((8, 1.04, 0.66, 0.24, "Gold"), (8, 1.18, 0.48, 0.24, "Leaf"))):  # corolle
        for i in range(n):
            a = 360 * (i + 0.5 * rank) / n
            fin(p(col), [polar(a, 0.12, 0.12), polar(a, 0.5, 0.3 - 0.06 * rank), polar(a, 0.88, 0.46 - 0.07 * rank), polar(a, r1, z1)], [0.05, w * 0.7, w, 0.006], polar(a + 90, 1), 0.03)
    lathe(p("Moss"), [(0.62, 0), (0.62, 0.86), (0.67, 0.82), (0.675, 0)], segs=16)
    lathe(p("Pale"), [(0.6, 0), (0.6, 0.62), (0.86, 0.58), (0.88, 0.64), (0.94, 0.64), (0.94, 0)], segs=12)  # terrasse
    for i in range(12):
        a = 30 * i + 15
        slab(p("Lamp" if i % 2 else "Roof"), [(-0.07, 0), (0.07, 0), (0.07, 0.1), (0, 0.19), (-0.07, 0.1)], 0.04, T(polar(a, 0.6, 0.67)) @ rot("Z", a + 90))
    lathe(p("Pale"), [(0.9, 0), (0.9, 0.36), (1.4, 0.27), (1.46, 0.34), (1.52, 0.34), (1.52, 0.22), (2.02, 0.16), (2.06, 0.24), (2.13, 0.24), (2.13, 0)], segs=10)  # tour maîtresse
    lathe(p("Roof"), [(2.13, 0), (2.12, 0.27), (2.3, 0.2), (2.6, 0.09), (3.0, 0)], segs=10)
    lathe(p("Gold"), [(2.94, 0), (2.97, 0.045), (3.04, 0.02), (3.2, 0)], segs=6)
    for z, r in ((1.49, 0.35), (2.09, 0.25)):
        revolve(p("Gold"), [(z - 0.02, r - 0.03), (z - 0.02, r + 0.02), (z + 0.02, r + 0.02), (z + 0.02, r - 0.03)], segs=10)
    for z, r, w in ((1.06, 0.34, 0.14), (1.62, 0.21, 0.09), (1.84, 0.185, 0.07)):
        for a in (270, 234, 306):
            slab(p("Lamp"), [(-w / 2, 0), (w / 2, 0), (w / 2, w), (0, w * 2.1), (-w / 2, w)], 0.05, T(polar(a, r - 0.005, z)) @ rot("Z", a + 90) @ rot("X", 7))
    for a, rr, h, r in ((215, 0.56, 0.86, 0.13), (325, 0.56, 0.98, 0.13), (180, 0.6, 1.16, 0.12), (0, 0.6, 1.0, 0.12), (145, 0.5, 1.4, 0.12), (40, 0.5, 1.5, 0.12), (248, 0.62, 0.46, 0.09), (292, 0.62, 0.46, 0.09)):
        q = polar(a, rr, 0.9)
        tourelle(p, q, h, r)
        lathe(p("Gold"), [(0, 0), (0.02, 0.022), (0.12, 0)], T(q + V((0, 0, h + r * 3.5))), 5)
    for a0, a1, z in ((180, 215, 1.5), (0, 325, 1.52), (145, 180, 1.8)):  # arches volantes
        u, v = V(polar(a0, 0.58, z)), V(polar(a1, 0.56, z - 0.02))
        path(p("Pale"), [u, u.lerp(v, 0.5) + V((0, 0, 0.1)), v], 0.035, 5)
    for s, a in ((-1, 215), (1, 325)):
        u = V(polar(a, 0.5, 1.6))
        path(p("Pale"), [u, u * 0.6 + V((0, 0, 0.78)), V((s * 0.2, -0.04, 1.56))], 0.035, 5)
    porte(p, T((0, -0.6, 0.62)), 0.22, 0.32, "Gold", "Wood")
    for i in range(4):
        box(p("Pale"), (0, -0.68 - 0.06 * i, 0.64 - 0.045 * i), (0.34 + 0.03 * i, 0.08, 0.045))
    for a in (235, 305, 200, 340, 160, 20, 90):
        bosquet(p, polar(a, 0.74, 0.66), 0.26 if a != 90 else 0.4)
    for x, y in ((-0.3, -0.76), (0.3, -0.76)):
        bille(p, "Glow", (x, y, 0.72), 0.035, 6, 4)


def galion(p):  # galion porté par la cime d'un arbre
    n, out, ins = 16, [], []
    for i in range(n + 1):
        u = -1 + 2 * i / n  # proue à gauche
        x = 1.25 * u
        w = 0.36 * min(1, (1 + u) * 1.35 + 0.03) ** 0.6 * (1 - 0.18 * max(0, u))
        low = 0.72 + 0.42 * max(0, -u - 0.35) ** 1.3 + 0.1 * max(0, u) ** 2
        top = 1.22 + 0.3 * max(0, -u - 0.4) + (0.34 if u > 0.42 else 0.0) + 0.1 * max(0, u)
        arcs = [math.pi * k / 6 for k in range(7)]
        out.append([(x, w * math.copysign(abs(math.cos(a)) ** 0.75, math.cos(a)), top - (top - low) * math.sin(a) ** 0.85) for a in arcs])
        deck = top - 0.09
        ins.append([(x, -w * 0.88, top), (x, -w * 0.86, deck), (x, w * 0.86, deck), (x, w * 0.88, top)])
    loft(p("Plank"), [a + b for a, b in zip(out, ins)])
    for k in (4, 5):  # bordés
        path(p("Wood"), [V(r[k]) + V((0, -0.008, 0)) for r in out[1:]], 0.018, 3)
    for k, c in ((0, "Gold"), (6, "Gold")):
        tube(p(c), [V(r[k]) + V((0, 0, 0.012)) for r in out], 0.026, 0.026, 5)
    for u in (-0.3, -0.06, 0.18):  # sabords et lanternes
        x = 1.25 * u
        cadre(p, T((x, -0.345, 0.98)), [(-0.05, -0.05), (0.05, -0.05), (0.05, 0.05), (-0.05, 0.05)], 0.05, 1.4, "Wood", "Lamp", False)
    hull(p("Plank"), [(0.66, 1.5), (1.3, 1.56), (1.36, 1.86), (0.7, 1.78)], -0.3, 0.3, 0.02, 0.97)  # château arrière
    tube(p("Gold"), [(0.68, -0.31, 1.8), (1.37, -0.31, 1.88), (1.37, 0.31, 1.88), (0.68, 0.31, 1.8)], 0.022, 0.022, 4)
    for x in (0.82, 1.0, 1.18):
        cadre(p, T((x, -0.3, 1.6 + 0.09 * (x - 0.7))), arch(0.1, 0.15, 3), 0.04, 1.3, "Gold", "Lamp", False)
    lanterne(p, (1.44, 0, 2.02), 0.09)
    rod(p("Dark"), (1.36, 0, 1.86), (1.44, 0, 1.94), 0.016, 0.016, 4)
    for x, h, w in ((-0.52, 1.5, 0.52), (0.14, 1.86, 0.64), (0.78, 1.0, 0.42)):  # mâts et voiles en feuilles
        z0 = 1.14 if x < 0.6 else 1.78
        rod(p("Bark"), (x, 0, z0), (x, 0, z0 + h), 0.05, 0.026, 6)
        for u, k in ((0.3, 1.0), (0.7, 0.72)) if x < 0.6 else ((0.45, 1.0),):
            z, l = z0 + h * u, h * (0.4 if x < 0.6 else 0.6)
            rod(p("Bark"), (x, -w * k * 0.9, z + l * 0.42), (x, w * k * 0.9, z + l * 0.42), 0.02, 0.02, 4)
            rows = []
            for v, half, bulge in ((0, 0.5, 0.02), (0.3, 0.98, 0.14), (0.62, 0.9, 0.2), (0.86, 0.55, 0.14), (1.06, 0.05, 0.03)):  # feuille renversée, gonflée vers la proue
                zz = z + l * 0.42 - v * l
                c = w * k * half
                rows.append([(x - 0.03 - bulge * 0.6, -c, zz), (x - 0.05 - bulge, -c * 0.4, zz), (x - 0.05 - bulge, c * 0.4, zz), (x - 0.03 - bulge * 0.6, c, zz), (x - 0.01 - bulge, 0, zz)])
            loft(p("Leaf" if u < 0.5 else "Lime"), rows)
            path(p("Lime" if u < 0.5 else "Leaf"), [(x - 0.055 - b_, 0, z + l * 0.42 - v * l) for v, b_ in ((0, 0.02), (0.3, 0.14), (0.62, 0.2), (0.86, 0.14), (1.04, 0.03))], 0.018, 3)
        fin(p("Red"), [(x, 0, z0 + h - 0.03), (x + 0.16, 0.03, z0 + h - 0.05), (x + 0.36, -0.02, z0 + h - 0.03)], [0.06, 0.05, 0.005], (0, 0, 1), 0.008)
    for a, b_ in (((-0.52, 0, 2.56), (-1.5, 0, 1.62)), ((0.14, 0, 2.92), (-0.52, 0, 2.6)), ((0.14, 0, 2.92), (0.78, 0, 2.74)), ((0.78, 0, 2.74), (1.34, 0, 1.88))):
        rod(p("Cream"), a, b_, 0.009, 0.009, 3)
    tine(p("Bark"), (-1.18, 0, 1.42), (-1.44, 0, 1.56), (-1.78, 0, 1.78), r0=0.055, r1=0.02, segs=6)  # beaupré et bois de la figure de proue
    ball(p("Gold"), (-1.3, 0, 1.3), (0.13, 0.08, 0.09), segs=8, rings=5)
    tine(p("Gold"), (-1.22, 0, 1.2), (-1.28, 0, 1.3), r0=0.09, r1=0.07, segs=6)
    tine(p("Gold"), (-1.38, 0, 1.28), (-1.48, 0, 1.24), r0=0.055, r1=0.03, segs=6)
    for s in (-1, 1):
        tine(p("Gold"), (-1.27, s * 0.05, 1.36), (-1.18, s * 0.16, 1.5), (-1.24, s * 0.24, 1.66), r0=0.026, r1=0.006, segs=4)
        tine(p("Gold"), (-1.19, s * 0.15, 1.48), (-1.32, s * 0.18, 1.58), r0=0.02, r1=0.004, segs=4)
    with peau(p, "Bark", 300, 0.04, 1) as b:  # l'arbre qui le porte
        limb(b, (0, 0, 0.05), (0.04, 0, 0.42), r0=0.12, r1=0.15, segs=8)
        for q in ((-0.6, 0, 0.72), (0.62, 0, 0.72), (0.0, -0.3, 0.68)):
            limb(b, (0.03, 0, 0.36), q, r0=0.12, r1=0.05, segs=6)
    for x, y, z, k in ((0, -0.1, 0.72, 0.44), (-0.6, -0.04, 0.78, 0.36), (0.62, -0.04, 0.78, 0.38), (-1.0, 0, 0.9, 0.25), (1.06, 0, 0.88, 0.27), (0.1, 0.3, 0.74, 0.4), (-0.36, -0.36, 0.74, 0.25), (0.42, -0.36, 0.74, 0.26)):
        bille(p, "Foliage", (x, y, z), (k, k * 0.9, k * 0.56), 9, 5)


def tortue(p):  # tortue-monde : une montagne et sa forêt sur la carapace
    with peau(p, "Skin", 1250, 0.036, 2) as b:
        ball(b, (0.06, 0, 0.62), (0.98, 0.66, 0.26))
        limb(b, (0.0, 0, 0.18), (0.02, 0, 0.5), r0=0.16, r1=0.36, segs=10)
        limb(b, (-0.8, 0, 0.66), (-1.1, 0, 0.74), (-1.28, 0, 0.9), r0=0.27, r1=0.21, segs=9)
        ball(b, (-1.42, 0, 1.0), (0.32, 0.24, 0.23))
        limb(b, (-1.6, 0, 1.0), (-1.7, 0, 0.93), r0=0.15, r1=0.1, segs=8)
        tine(b, (-1.68, 0, 1.03), (-1.8, 0, 0.98), (-1.82, 0, 0.86), r0=0.1, r1=0.03, segs=7)
        limb(b, (0.96, 0, 0.6), (1.36, 0, 0.5), r0=0.1, r1=0.02, segs=6)
    for s in (-1, 1):  # nageoires
        for x, tip, w in ((-0.56, (-0.98, 1.2, 0.3), 0.24), (0.62, (1.0, 0.98, 0.34), 0.18)):
            root, tip = V((x, s * 0.5, 0.58)), V((tip[0], s * tip[1], tip[2]))
            fin(p("Skin"), [root, root.lerp(tip, 0.4) + V((0, 0, 0.1)), root.lerp(tip, 0.75) + V((0.06, 0, 0.07)), tip + V((0.14, 0, 0))], [w * 0.7, w, w * 0.75, 0.03], (1, 0, 0), 0.07)
            for k in range(3):
                bille(p, "Plate", root.lerp(tip, 0.3 + 0.2 * k) + V((0.03 * k, 0, 0.15 - 0.02 * k)), (0.075 - 0.012 * k, 0.07, 0.025), 6, 3)
        bille(p, "Dark", (-1.55, s * 0.205, 1.05), 0.045, 7, 5)
        fin(p("Plate"), [(-1.68, s * 0.17, 1.08), (-1.54, s * 0.22, 1.14), (-1.38, s * 0.22, 1.14)], [0.01, 0.03, 0.01], (0, s * 0.4, 1), 0.025)
    for i in range(4):  # barbe de mousse
        fin(p("Moss"), [(-1.52 + 0.09 * i, 0, 0.84), (-1.5 + 0.09 * i, 0.02 * (-1) ** i, 0.66), (-1.47 + 0.09 * i, 0, 0.48 + 0.05 * (i % 2))], [0.045, 0.05, 0.004], (0.3, 1, 0), 0.03)
    lathe(p("Shell"), [(-0.06, 0), (-0.06, 1.0), (0.0, 1.1), (0.08, 1.06), (0.3, 0.9), (0.34, 0)], T((0.06, 0, 0.66)) @ Matrix.Diagonal((1, 0.74, 1, 1)), 18)
    for i in range(14):  # écailles du bord et dossière
        a = 360 * i / 14
        d = V((math.cos(math.radians(a)), 0.74 * math.sin(math.radians(a)), 0))
        m = T(V((0.06, 0, 0.66)) + d * 1.0 + V((0, 0, 0.14))) @ rot("Z", math.degrees(math.atan2(d.y, d.x)) + 90) @ rot("X", -38)
        hull(p("Plate"), [(-0.17, -0.09), (0.17, -0.09), (0.14, 0.14), (-0.14, 0.14)], -0.05, 0.05, 0.03, 0.8, m)
    lathe(p("Moss"), [(0.2, 0), (0.22, 0.94), (0.34, 0.88), (0.44, 0.6), (0.48, 0)], T((0.06, 0, 0.66)) @ Matrix.Diagonal((1, 0.74, 1, 1)), 16)
    for i, (x, y, w, h) in enumerate(((0.16, 0.12, 0.62, 1.3), (0.44, 0.16, 0.5, 0.92), (-0.14, 0.2, 0.46, 0.86), (0.5, -0.1, 0.36, 0.56))):  # la montagne
        rng = random.Random(70 + i)
        rings = []
        for u, k in ((0, 1.0), (0.3, 0.74), (0.62, 0.42), (0.86, 0.18)):
            rings.append([(x + w * k * rng.uniform(0.8, 1.12) * math.cos(math.radians(45 * j)), y + w * 0.76 * k * rng.uniform(0.8, 1.12) * math.sin(math.radians(45 * j)), 1.02 + h * u) for j in range(8)])
        loft(p("Stone"), rings[:4] + [[(x, y, 1.02 + h)]])
        lathe(p("White"), [(0, 0), (0.0, w * 0.27), (h * 0.3 + 0.02, 0)], T((x, y, 1.02 + h * 0.74)), 8) if i < 3 else None
    for x, y, h, a in ((-0.62, -0.1, 0.44, 0), (-0.5, -0.3, 0.36, 20), (-0.72, 0.14, 0.4, 40), (-0.36, -0.42, 0.42, 0), (-0.1, -0.5, 0.36, 10), (0.62, -0.32, 0.42, 0), (0.8, -0.1, 0.46, 30), (0.78, 0.16, 0.4, 0), (0.46, -0.44, 0.34, 50), (-0.42, 0.3, 0.4, 0), (0.12, 0.5, 0.42, 0)):
        d = math.hypot((x - 0.06), y / 0.74)
        sapin(p, (x, y, 0.66 + lerp([(0, 0.48), (0.6, 0.44), (0.88, 0.34), (0.94, 0.22)], d)), h, a)
    loft(p("Water"), [[(x - w, y, z), (x, y - 0.025, z + 0.01), (x + w, y, z), (x, y + 0.05, z - 0.04)] for x, w, y, z in
                      ((0.12, 0.03, -0.07, 1.86), (0.15, 0.05, -0.21, 1.56), (0.09, 0.07, -0.31, 1.24), (0.12, 0.09, -0.36, 1.15), (0.04, 0.1, -0.5, 1.14), (0.1, 0.1, -0.66, 1.05), (0.1, 0.11, -0.8, 0.86), (0.1, 0.11, -0.86, 0.72), (0.1, 0.1, -0.88, 0.5), (0.1, 0.04, -0.88, 0.3))])
    for x, k in ((0.03, 0.07), (0.17, 0.06), (0.1, 0.08)):
        bille(p, "White", (x, -0.36 - 0.1 * k, 1.17), (k, k * 0.8, k * 0.6), 6, 3)
    box(p("Plank"), (-0.3, -0.4, 1.18), (0.2, 0.17, 0.18))  # une maison
    slab(p("Red"), [(-0.16, 0), (0.16, 0), (0, 0.17)], 0.22, T((-0.3, -0.4, 1.26)))
    slab(p("Lamp"), arch(0.06, 0.09, 3), 0.04, T((-0.3, -0.485, 1.1)))


def crenele(p, c, r: float, h: float, wall: str = "Slab", roof: str = "", segs: int = 10):
    """Tour ronde crénelée, ou coiffée d'un toit pointu."""
    m = T(c)
    lathe(p(wall), [(-0.1, 0), (-0.1, r * 1.1), (h * 0.8, r * 0.94), (h * 0.86, r * 1.16), (h, r * 1.16), (h, 0)], m, segs)
    if roof:
        lathe(p(roof), [(h - 0.02, 0), (h - 0.02, r * 1.4), (h + r * 2.9, 0)], m, segs)
    else:
        for i in range(7):
            a = 360 * i / 7 + 12
            box(p(wall), (r * 1.02, 0, h + 0.045), (r * 0.32, r * 0.5, 0.11), m, rot("Z", a))
    slab(p("Lamp"), arch(r * 0.42, r * 0.8, 3), r * 0.4, m @ T((0, -r * 0.86, h * 0.5)))


def chateau(p):  # château pris dans les racines d'un arbre géant
    terre(p, 1.06, 0.84, 0.6, 51, segs=16)
    for x, y, r, h, roof in ((-0.78, -0.4, 0.17, 0.82, ""), (0.78, -0.4, 0.17, 0.82, ""), (-0.7, 0.42, 0.18, 1.2, "Roof"), (0.7, 0.42, 0.18, 1.32, "Roof"), (-0.24, -0.5, 0.13, 0.74, "Roof"), (0.24, -0.5, 0.13, 0.74, "Roof")):
        crenele(p, (x, y, 0.58), r, h, "Slab", roof)
    for a, b_ in (((-0.78, -0.42), (0.78, -0.42)), ((-0.76, -0.4), (-0.7, 0.42)), ((0.76, -0.4), (0.7, 0.42)), ((-0.7, 0.42), (0.7, 0.42))):  # remparts
        a, b_ = V((*a, 0.8)), V((*b_, 0.8))
        d, m = b_ - a, T((a + b_) / 2) @ rot("Z", math.degrees(math.atan2((b_ - a).y, (b_ - a).x)))
        box(p("Slab"), (0, 0, 0), (d.length, 0.13, 0.56), m)
        for i in range(max(4, round(d.length / 0.19))):
            n = max(4, round(d.length / 0.19))
            box(p("Pale"), ((i + 0.5) / n * d.length - d.length / 2, 0, 0.32), (0.1, 0.14, 0.1), m)
    hull(p("Pale"), [(-0.2, 0.54), (0.2, 0.54), (0.2, 1.1), (-0.2, 1.1)], -0.56, -0.36, 0.02, 0.96)  # porte et herse
    slab(p("Dark"), arch(0.26, 0.42, 5), 0.05, T((0, -0.565, 0.56)))
    for i in range(4):
        box(p("Gold"), (-0.09 + 0.06 * i, -0.6, 0.74), (0.016, 0.016, 0.38 - 0.06 * abs(i - 1.5)))
    for z in (0.66, 0.78, 0.88):
        box(p("Gold"), (0, -0.6, z), (0.24, 0.016, 0.016))
    box(p("Wood"), (0, -0.72, 0.57), (0.28, 0.28, 0.04))
    hull(p("Slab"), [(-0.38, 0.6), (0.38, 0.6), (0.36, 1.62), (-0.36, 1.62)], -0.2, 0.32, 0.02, 0.985)  # donjon
    for i in range(5):
        box(p("Pale"), (-0.3 + 0.15 * i, -0.18, 1.66), (0.09, 0.07, 0.1))
    for x in (-0.18, 0.18):
        cadre(p, T((x, -0.2, 1.24)), arch(0.12, 0.22, 4), 0.05, 1.3, "Pale")
    slab(p("Red"), [(-0.06, 0.1), (0, 0), (0.06, 0.1), (0.06, 0.4), (-0.06, 0.4)], 0.03, T((0, -0.215, 1.12)))
    slab(p("Gold"), [(0, -0.05), (0.03, 0.01), (0, 0.06), (-0.03, 0.01)], 0.03, T((0, -0.23, 1.38)))
    with peau(p, "Bark", 1150, 0.036, 1) as b:  # l'arbre : il sort du donjon et l'enserre
        limb(b, (0.02, 0.08, 1.56), (0.08, 0.1, 1.94), (-0.02, 0.1, 2.3), r0=0.25, r1=0.15, segs=10)
        for q in ((0.62, 0.05, 2.46), (-0.64, 0.08, 2.4), (0.06, 0.5, 2.44), (0.1, -0.3, 2.46)):
            limb(b, (0.02, 0.1, 2.06), V((0.02, 0.1, 2.16)).lerp(V(q), 0.55), q, r0=0.12, r1=0.05, segs=6)
        for pts in (((0.1, -0.1, 1.72), (0.4, -0.26, 1.6), (0.5, -0.36, 1.2), (0.56, -0.54, 0.9), (0.5, -0.62, 0.6), (0.4, -0.6, 0.3)),
                    ((-0.08, -0.1, 1.72), (-0.42, -0.24, 1.62), (-0.5, -0.34, 1.24), (-0.46, -0.52, 0.98), (-0.56, -0.62, 0.64), (-0.44, -0.6, 0.32)),
                    ((0.2, 0.1, 1.74), (0.52, 0.0, 1.62), (0.84, -0.1, 1.2), (0.98, -0.16, 0.8), (0.86, -0.2, 0.42)),
                    ((-0.2, 0.1, 1.74), (-0.54, 0.02, 1.58), (-0.82, -0.06, 1.2), (-0.98, -0.1, 0.8), (-0.84, -0.16, 0.42)),
                    ((0.0, 0.2, 1.7), (0.2, 0.5, 1.5), (0.3, 0.6, 0.9), (0.2, 0.7, 0.4))):
            limb(b, *pts, r0=0.13, r1=0.045, segs=6)
    for x, y, z, k in ((0.0, 0.1, 2.72, 0.54), (0.64, 0.06, 2.56, 0.4), (-0.66, 0.08, 2.52, 0.42), (0.08, 0.52, 2.54, 0.42), (0.1, -0.34, 2.56, 0.34)):
        bille(p, "Leaf", (x, y, z), (k, k, k * 0.62), 9, 5)
    for x, y, z in ((-0.4, -0.3, 2.36), (0.5, -0.28, 2.34), (0.86, 0, 2.34), (-0.9, 0.02, 2.3)):
        bille(p, "Glow", (x, y, z), 0.04, 6, 4)
    for x, z in ((-0.7, 1.86 - 0.02), (0.7, 1.98)):
        fin(p("Red"), [(x, 0.42, z + 0.46), (x + 0.12, 0.42, z + 0.44), (x + 0.28, 0.4, z + 0.47)], [0.05, 0.04, 0.004], (0, 0, 1), 0.008)
        rod(p("Dark"), (x, 0.42, z + 0.3), (x, 0.42, z + 0.52), 0.012, 0.012, 3)


def cite(p):  # cité des elfes : trois terrasses autour d'une flèche de lumière
    rng = random.Random(16)
    lathe(p("Stone"), [(0, 0), (0.02, 0.12), (0.2, 0.34), (0.46, 0.86), (0.6, 1.14), (0.62, 0)], segs=14)
    levels = [(1.3, 0.62, 0.0), (0.86, 1.2, 0.02), (0.5, 1.76, 0.03)]
    for i, (r, z, y) in enumerate(levels):
        m = T((0, y, z))
        lathe(p("Pale"), [(-0.3 if i else -0.06, 0), (-0.3 if i else -0.06, r * 0.42 if i else r * 0.9), (-0.06, r * 0.94), (0.0, r), (0.05, r), (0.05, 0)], m, 16)
        lathe(p("Moss"), [(0.04, r * 0.93), (0.07, r * 0.9), (0.072, 0)], m, 16)
        revolve(p("Gold"), [(0.0, r - 0.02), (0.0, r + 0.03), (0.05, r + 0.03), (0.05, r - 0.02)], m, 16)
        for k in range(round(r * 9)):  # arcades éclairées sous la terrasse
            a = 180 + 180 * (k + 0.5) / round(r * 9)
            if i:
                slab(p("Lamp" if k % 2 else "Roof"), arch(0.09, 0.15, 3), 0.04, m @ T(polar(a, r * 0.7, -0.22)) @ rot("Z", a + 90) @ rot("X", -38))
    lathe(p("Pale"), [(1.8, 0), (1.8, 0.26), (2.2, 0.18), (2.26, 0.25), (2.33, 0.25), (2.33, 0)], T((0, 0.03, 0)), 10)  # la flèche
    lathe(p("Glow"), [(2.3, 0), (2.42, 0.11), (2.72, 0.13), (3.1, 0)], T((0, 0.03, 0)), 6)
    for k in range(5):
        a = 72 * k + 18
        fin(p("Gold"), [polar(a, 0.2, 2.32), polar(a, 0.27, 2.5), polar(a, 0.2, 2.74)], [0.05, 0.06, 0.004], polar(a + 90, 1), 0.016)
    for a in (240, 270, 300):
        slab(p("Lamp"), arch(0.09, 0.2, 3), 0.06, T(polar(a, 0.21, 1.94) + V((0, 0.03, 0))) @ rot("Z", a + 90) @ rot("X", 8))
    spots = [(0, a, rr, h, r) for a, rr, h, r in ((188, 1.12, 0.46, 0.1), (206, 1.14, 0.3, 0.085), (222, 1.08, 0.4, 0.1), (240, 1.14, 0.24, 0.08), (300, 1.14, 0.26, 0.08), (317, 1.08, 0.42, 0.1), (335, 1.14, 0.3, 0.085), (353, 1.12, 0.5, 0.1), (160, 1.05, 0.6, 0.11), (20, 1.05, 0.58, 0.11))]
    spots += [(1, a, rr, h, r) for a, rr, h, r in ((190, 0.7, 0.44, 0.09), (218, 0.72, 0.28, 0.075), (244, 0.7, 0.2, 0.065), (296, 0.7, 0.2, 0.065), (322, 0.72, 0.3, 0.075), (350, 0.7, 0.48, 0.09), (150, 0.66, 0.6, 0.09), (30, 0.66, 0.6, 0.09))]
    spots += [(2, a, rr, h, r) for a, rr, h, r in ((205, 0.38, 0.26, 0.06), (335, 0.38, 0.26, 0.06), (170, 0.38, 0.4, 0.06), (10, 0.38, 0.4, 0.06))]
    for lev, a, rr, h, r in spots:
        r0, z, y = levels[lev]
        m = T(polar(a, rr, z + 0.06) + V((0, y, 0)))
        lathe(p("Pale"), [(-0.03, r), (h * 0.8, r * 0.86), (h * 0.84, r * 1.12), (h, r * 1.12)], m, 6)
        lathe(p("Roof" if rng.random() < 0.7 else "Gold"), [(h, r * 1.36), (h + r * 1.1, r * 0.8), (h + r * 3.4, 0)], m, 6)
        slab(p("Lamp"), [(-r * 0.25, 0), (r * 0.25, 0), (r * 0.25, r * 0.6), (0, r * 0.95), (-r * 0.25, r * 0.6)], 0.03, m @ T((0, -r * 0.86, h * 0.36)))
    for lev, (r, z, y) in enumerate(levels):  # la rivière descend de terrasse en terrasse
        w = 0.1 + 0.03 * (2 - lev)
        zz = 0.1 if lev == 0 else levels[lev - 1][1] + 0.08
        loft(p("Water"), [[(-w, yy, z_), (w, yy, z_), (w * 0.8, yy + 0.04, z_ - 0.03), (-w * 0.8, yy + 0.04, z_ - 0.03)] for yy, z_ in ((y - (0.27 if lev == 2 else levels[min(2, lev + 1)][0] * 0.98), z + 0.09), (y - r * 0.98, z + 0.09), (y - r - 0.06, z + 0.03), (y - r - 0.08, zz))])
        for s in (-1, 1):
            path(p("White"), [(s * w * 0.4, y - r - 0.085, z), (s * w * 0.4, y - r - 0.11, zz + (z - zz) * 0.35)], 0.014, 3)
        bille(p, "White", (0, y - r - 0.1, zz + 0.02), (w * 1.3, 0.09, 0.07), 6, 3)
    for lev, a, rr, h in ((0, 256, 1.12, 0.26), (0, 284, 1.12, 0.26), (0, 176, 1.18, 0.24), (0, 5, 1.18, 0.24), (1, 204, 0.76, 0.2), (1, 336, 0.76, 0.2)):
        bosquet(p, polar(a, rr, levels[lev][1] + 0.06), h)
    racines(p, 0.98, 0.6, 6, 0.065, 5, "Bark")
