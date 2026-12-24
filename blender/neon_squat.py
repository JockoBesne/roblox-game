# Matériel de l'arène libre Néon (#224), 60 paliers (T0 à T59), au squat. Une seule barre sur la nuque, un poids de chaque côté, face à la caméra.
#   Reprend les formes et les couleurs de entrainement_neon.py (un haltère par main), sans y toucher.
#   Change : l'haltère de salle devient une barre chargée (un disque de plus tous les deux paliers) et le quartier flottant
#   devient une ville en deux moitiés, reliées par un pont au-dessus de la tête. Le palier 60 est unique : une seule planète,
#   portée au-dessus de la tête par deux branches de la barre.
# Génère blender/neon_squat.fbx (poids de rayon 1 : NeonSquat_R<forme> à droite du joueur, NeonSquat_L<forme> à gauche,
# en miroir ; Pont ; Berceau, les branches du palier 60, en studs) et les données de blender/neon_squat.luau, qui monte les
# 60 dans Studio (la barre y est faite de cylindres).
# Relancer : blender -b -P blender/neon_squat.py       (aperçu : -- <dossier> <60|echelle|jeu<palier>>)
# Contrat : (0, 0, 0) = Grip, le milieu des deux mains ; ici la droite du joueur est -X, son avant -Y, le beau côté +Y.
import math
import os
import random
import re
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import entrainement_neon as n  # noqa: E402
import objets as o  # noqa: E402
import relief  # noqa: E402

MAX_TRIS = 4000  # l'haltère entier : comme au Stade
FREE = 2.2  # studs libres de chaque côté du centre, pour les mains et la tête (contrat de Paul)
NAPE = (0.68, 3.95)  # la barre sur un personnage de taille 1 debout : derrière lui, hauteur
STEP = 0.37  # d'un disque au suivant (rayon 1)
WORLD = 22.0  # rayon de la planète avec ses anneaux (sphère : 0,64) ; sommet à 40 studs, les lasers passent à 49
FACE = o.rot("Z", 90)  # tête : face visible (+X) -> vers la caméra (+Y)
MIRROR = Matrix.Diagonal((-1, 1, 1, 1))
# Où la barre entre dans chaque forme (rayon 1) : dans une partie pleine, et assez bas pour que le poids ne touche pas le sol.
SEAT = [0, 0, 0, -0.08, -0.2, -0.36, -0.04, -0.44, -0.7, -0.74, -0.58, 0]


def low(tier: int) -> float:
    """Le plus bas permis sous la barre : le rayon des disques d'origine de Paul (2,2 à 6 studs de diamètre)."""
    return (2.2 + 3.8 * tier / 59) / 2


def radius(tier: int) -> float:
    if tier == 59:
        return WORLD
    return 0.72 + 0.25 * tier / 9 if tier < 10 else n.radius(tier)


def plates(tier: int) -> int:
    return 1 + tier // 2


# --- Formes propres au squat ---------------------------------------------------------------------------------------------
def disque(p):  # disque à six pans enfilé sur la barre (axe Z), épais de 0,34, un tube de lumière sur la tranche
    flat = o.rot("Z", 30)
    o.lathe(p("Shell"), [(0, 0), (0, 0.9), (0.06, 1), (0.13, 1), (0.13, 0)], flat, 6)
    o.lathe(p("Glow"), [(0.12, 0), (0.12, 0.95), (0.2, 0.95), (0.2, 0)], flat, 6)
    o.lathe(p("Shell"), [(0.19, 0), (0.19, 1), (0.26, 1), (0.32, 0.9), (0.32, 0)], flat, 6)
    n.ring(p("Flash"), 0.31, 0.35, 0.5, 0.6, 6, flat)
    o.lathe(p("Metal"), [(0.3, 0), (0.3, 0.3), (0.36, 0.26), (0.36, 0)], flat, 6)


def ville(p):  # moitié de ville posée sur sa roche : plus de réacteurs, c'est le joueur qui la porte
    rng = random.Random(7)
    hexa = o.rot("Y", 90) @ o.rot("Z", 30)
    base = o.T((-0.44, 0, 0.45)) @ Matrix.Diagonal((1, 1, 0.6, 1)) @ hexa
    o.lathe(p("Shell"), [(-0.38, 0), (-0.36, 0.3), (-0.24, 0.62), (-0.12, 0.78), (-0.1, 0.94), (0.04, 0.98), (0.04, 0)], base, 6)
    o.lathe(p("Glow"), [(-0.07, 0), (-0.07, 0.985), (-0.01, 1.0), (-0.01, 0)], base, 6)
    o.lathe(p("Flash"), [(-0.27, 0), (-0.27, 0.6), (-0.235, 0.66), (-0.235, 0)], base, 6)
    ground = -0.41
    # y > 0 : côté du joueur. Le grand centre au milieu, la ville descend vers les bords.
    for y, z, w, d, h in ((0.04, 0.42, 0.27, 0.27, 1.2), (-0.24, 0.5, 0.21, 0.22, 0.86), (0.31, 0.36, 0.2, 0.22, 0.98), (-0.47, 0.42, 0.2, 0.24, 0.6),
                          (0.55, 0.45, 0.18, 0.24, 0.7), (-0.68, 0.45, 0.16, 0.22, 0.36), (0.74, 0.42, 0.14, 0.2, 0.44), (0.15, 0.74, 0.18, 0.15, 0.62),
                          (-0.1, 0.78, 0.16, 0.13, 0.42), (-0.12, 0.13, 0.18, 0.14, 0.72), (0.14, 0.12, 0.16, 0.13, 0.5), (0.4, 0.72, 0.15, 0.14, 0.34),
                          (-0.35, 0.74, 0.16, 0.14, 0.28), (0.6, 0.68, 0.12, 0.12, 0.2), (-0.55, 0.7, 0.13, 0.12, 0.17)):
        n.tower(p, rng, (ground, y, z), w, d, h)
    o.lathe(p("Metal"), [(0, 0.15), (0.05, 0.11), (0.1, 0.11), (0.14, 0.04), (0.14, 0)], o.T((ground + 1.2, 0.04, 0.42)) @ o.rot("Y", 90), 6)
    o.rod(p("Metal"), (0.9, 0.04, 0.42), (1.12, 0.04, 0.42), 0.02, 0.006, 5)  # antenne
    o.box(p("Flash"), (1.12, 0.04, 0.42), (0.035, 0.035, 0.035))
    o.box(p("Flash"), (0.3, 0.43, 0.6), (0.4, 0.17, 0.04))  # enseignes
    o.box(p("Shell"), (0.3, 0.43, 0.625), (0.26, 0.05, 0.02))
    o.box(p("Glow"), (0.14, -0.42, 0.64), (0.26, 0.2, 0.04))
    o.box(p("Shell"), (0.14, -0.42, 0.665), (0.05, 0.14, 0.02))


def pont(half: float):
    """Pont entre les deux moitiés, au-dessus de la tête : tablier de lumière, haubans et métro (repère de l'haltère, rayon 1)."""
    def draw(p):
        z, y = 0.62, 0.05  # au-dessus de la barre
        o.box(p("Shell"), (0, y, z), (2 * half, 0.17, 0.05))
        for e in (-1, 1):
            o.box(p("Glow"), (0, y + e * 0.095, z), (2 * half, 0.025, 0.035))
            for s in (-1, 1):  # pylônes et haubans
                o.rod(p("Metal"), (s * half * 0.98, y + e * 0.06, z - 0.03), (s * half * 0.98, y + e * 0.06, z + 0.44), 0.022, 0.014, 4)
                o.box(p("Flash"), (s * half * 0.98, y + e * 0.06, z + 0.45), (0.035, 0.035, 0.03))
                for k in (0.12, 0.32, 0.52):
                    o.rod(p("Metal"), (s * half * k, y + e * 0.08, z), (s * half * 0.98, y + e * 0.06, z + 0.42 * (1 - k * 0.6)), 0.008, 0.008, 3)
        for i, x in enumerate((-0.17, 0, 0.17)):  # trois voitures de métro
            o.box(p("Metal"), (x, y, z + 0.07), (0.155, 0.1, 0.085))
            o.box(p("Flash" if i != 1 else "Glow"), (x, y, z + 0.078), (0.125, 0.106, 0.03))
    return draw


def monde(p):
    """La planète du palier 60, centrée en (0, 0, 0) : bandes de nuages, villes allumées, trois anneaux, deux lunes."""
    tilt = o.rot("Y", 14) @ o.rot("X", -5)  # presque à plat vers la caméra : l'anneau ne passe pas devant le joueur
    def bande(color, *lats, r=0.64):
        o.lathe(p(color), [(r * math.sin(a), r * math.cos(a) if abs(a) < 1.57 else 0) for a in map(math.radians, lats)], tilt, 32)
    for color, *lats in (("Shell", -90, -72, -56, -44), ("Glow", -44, -40), ("Cone", -40, -28, -16, -7), ("Flash", -7, -3), ("Shell", -3, 8, 18),
                         ("Glow", 18, 23), ("Cone", 23, 34, 46), ("Flash", 46, 48.5), ("Shell", 48.5, 60, 74, 90)):
        bande(color, *lats)
    rng = random.Random(4)
    for i, lat in enumerate((-24, 9, 36, 60, 8, -20, 34, 12, -14, 58)):  # villes allumées, en grappes
        lon = 137.5 * i
        for _ in range(7):
            m = tilt @ o.rot("Z", lon + rng.uniform(-7, 7)) @ o.rot("Y", -lat - rng.uniform(-4, 4)) @ o.T((0.638, 0, 0))
            o.box(p("Flash" if i % 3 == 0 else "Glow"), (0, 0, 0), (0.012, rng.uniform(0.01, 0.03), 0.012), m)
    flat = tilt @ Matrix.Diagonal((1, 1, 0.16, 1))
    for color, r, sec in (("Flash", 0.79, 0.06), ("Metal", 0.91, 0.16), ("Cone", 1.02, 0.04), ("Glow", 1.09, 0.06)):
        n.wire(p(color), 0, r, sec, 40, flat)
    for color, at, q in (("Flash", (-0.74, 0.3, 0.62), 0.1), ("Glow", (0.82, 0.35, -0.42), 0.065)):
        o.ball(p(color), at, q, segs=10, rings=6)


def make(name: str, draw, m=o.I):
    parts, objs = {}, []
    draw(lambda c: parts.setdefault(c, bmesh.new()))
    for color, bm in sorted(parts.items()):
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        relief.mark(bm)
        obj = relief.finish(name + color, bm, 0)
        obj.data.set_sharp_from_angle(angle=math.radians(35))
        obj.data.materials.append(n.material(color, "808080"))
        objs.append(obj)
    return objs


def berceau(p):
    """Palier 60 : deux branches qui montent de la barre et prennent la planète par-dessous (en studs)."""
    s, r, up = n.body(59), WORLD, lift(59)
    for e in (-1, 1):
        pts = [Vector((e * 3.3 * s, 0, 0)), Vector((e * 5.2 * s, 0, 1.6 * s)), Vector((e * 0.64 * r * 0.62, 0, up - 0.64 * r * 0.78))]
        o.tine(p("Metal"), *pts, r0=0.34 * s, r1=0.5 * s, segs=8)
        o.ball(p("Metal"), pts[1], 0.42 * s, segs=8, rings=6)
        for t in (0.35, 0.65):
            o.disc(p("Glow"), pts[1].lerp(pts[2], t), (pts[2] - pts[1]).normalized(), 0.62 * s, 0.25 * s, 10)
        o.disc(p("Glow"), pts[2], pts[2] - Vector((0, 0, up)), 1.3 * s, 0.7 * s, 14)


def gap(tier: int, wide: float) -> float:
    """Du milieu de la barre au milieu du poids (au premier disque pour la barre chargée)."""
    if tier < 10:
        return (FREE + 0.12) * n.body(tier)
    return FREE * n.body(tier) + wide * radius(tier)


def bar(tier: int, wide: float):
    """(rayon, bout) des manchons de la barre."""
    r, s = radius(tier), n.body(tier)
    end = gap(tier, 0) + plates(tier) * STEP * r + 0.45 if tier < 10 else 3.3 * s if tier == 59 else gap(tier, wide)
    return 0.17 * s if tier == 59 else max(0.17 * s, 0.045 * r), end


def build():
    """Forme -> (poids à droite, poids à gauche en miroir, demi-largeur), dans le repère : face vers +Y, haut +Z, rayon 1."""
    shapes = []
    for k, (_, draw) in enumerate(n.GEARS):
        if k == 11:
            objs = make("NeonSquat_R11", monde)
            shapes.append((objs, [], 1.12, -0.64))
            continue
        if k == 0:
            objs = make("NeonSquat_R00", disque, o.rot("Y", -90))  # axe le long de la barre, vers l'extérieur (droite du joueur : -X)
        else:
            objs = make(f"NeonSquat_R{k:02d}", ville if draw is n.quartier else draw, FACE @ n.UP)
            back = [v.co for x in objs for v in x.data.vertices]
            mid = (min(v.y for v in back) + max(v.y for v in back)) / 2  # épaisseur centrée sur la barre
            for x in objs:
                x.data.transform(o.T((0, -mid, 0)))
        left = []
        for x in objs:
            c = x.copy()
            c.name, c.data = x.name.replace("_R", "_L"), x.data.copy()
            c.data.transform(MIRROR)
            c.data.flip_normals()
            bpy.context.scene.collection.objects.link(c)
            left.append(c)
        co = [v.co for x in objs for v in x.data.vertices]
        shapes.append((objs, left, max(abs(v.x) for v in co), min(v.z for v in co)))
    first = n.GEARS[10][0]
    bridge = {"Pont": make("NeonSquat_Pont", pont(gap(first, shapes[10][2]) / n.radius(first) - 0.72)), "Berceau": make("NeonSquat_Berceau", berceau)}
    for x in everything((shapes, bridge)):
        x.hide_render = True
    # Contrôle du contrat, palier par palier.
    for tier in range(60):
        k = n.shape(tier)
        objs, _, wide, bottom = shapes[k]
        r = radius(tier)
        tris = (1 if k == 11 else 2) * sum(relief.tris(x) for x in objs) * (plates(tier) if k == 0 else 1) + 200 + (sum(map(relief.tris, bridge["Pont"])) if k == 10 else 0) + (sum(map(relief.tris, bridge["Berceau"])) if k == 11 else 0)
        under = 0.3 if k == 11 else (SEAT[k] - bottom) * r
        if tier in [g[0] for g in n.GEARS] or tier == 9:
            print(f"palier {tier + 1:2d} rayon {r:5.2f} largeur {2 * frame((shapes, bridge), tier)[0]:5.1f} sous la barre {under:4.2f} (permis {low(tier):4.2f}) triangles {tris}")
        assert tris <= MAX_TRIS, f"palier {tier + 1} : {tris} triangles"
        assert under <= low(tier) + 0.1, f"palier {tier + 1} : descend à {under:.2f}, permis {low(tier):.2f}"
    return shapes, bridge


def everything(built):
    shapes, bridge = built
    return [x for s in shapes for x in (*s[0], *s[1])] + bridge["Pont"] + bridge["Berceau"]


def montage(built):
    """Écrit les données du script de montage (repère Roblox du contrat : x = -X, y = Z, z = Y d'ici)."""
    lines = ["-- stylua: ignore start", "local PARTS: { [string]: { number } } = {"]
    for x in everything(built):
        co = [v.co for v in x.data.vertices]
        a, b = (Vector([f(v[i] for v in co) for i in range(3)]) for f in (min, max))
        size, mid = b - a, (a + b) / 2
        lines.append(f"\t{x.name} = {{ " + ", ".join(f"{v:.4f}" for v in (size.x, size.z, size.y, -mid.x, mid.z, mid.y)) + " },")
    lines += ["}", "local TIERS: { [number]: { any } } = {"]
    for tier, (name, *look) in enumerate(n.LOOKS):
        k = n.shape(tier)
        wide = built[0][k][2]
        up = lift(tier) if k == 11 else -SEAT[k] * radius(tier)
        paint = ", ".join(f'{c} = "{h.rstrip("-")}{"*" if n.FINISH[c][2] and h[-1] != "-" else ""}"' for c, h in zip(n.PARTS, look))
        nums = ", ".join(f"{v:.3f}" for v in (radius(tier), 0 if k == 11 else gap(tier, wide), up, n.body(tier), *bar(tier, wide)))
        lines.append(f'\t[{tier}] = {{ {k}, {nums}, {plates(tier) if k == 0 else 1}, {{ {paint} }}, "{name}" }},')
    lines += ["}", f"local STEP = {STEP}", "-- stylua: ignore end"]
    path = os.path.join(HERE, "neon_squat.luau")
    text = open(path, encoding="utf-8").read()
    head, tail = text.index("-- <données>\n") + len("-- <données>\n"), text.index("-- </données>")
    open(path, "w", encoding="utf-8", newline="\n").write(text[:head] + "\n".join(lines) + "\n" + text[tail:])


def export(built):
    """Une forme tous les 4 studs sur X dans le fichier : le script en déduit si l'import a tout retourné."""
    for x in everything(built):
        x.hide_render = False
        at = re.search(r"_[RL](\d\d)", x.name)
        x.location = (4 * int(at[1]), 0, 4 if "_L" in x.name else 0) if at else (0, 30 if "Pont" in x.name else 60, 0)
    relief.export(everything(built), os.path.join(HERE, "neon_squat.fbx"))


def lift(tier: int) -> float:
    """Hauteur du centre de la planète au-dessus de la barre : le bas de la sphère passe juste au-dessus de la tête."""
    return 0.64 * radius(tier) + 3.0 * n.body(tier)


def copy(obj, m, tier: int):
    c = obj.copy()
    bpy.context.scene.collection.objects.link(c)
    c.hide_render = False
    c.matrix_world = m
    color = re.search(r"[A-Z][a-z]+$", obj.name)[0]
    c.material_slots[0].link = "OBJECT"
    c.material_slots[0].material = n.material(color, n.tint(tier, color))


def barbell(built, tier: int, m):
    """Monte la barre du palier, centrée entre les deux mains."""
    shapes, bridge = built
    k, r, s = n.shape(tier), radius(tier), n.body(tier)
    right, left, wide, _ = shapes[k]
    metal, glow, shell = bmesh.new(), bmesh.new(), bmesh.new()
    if k == 0:
        for i in range(plates(tier)):
            for objs, e in ((right, -1), (left, 1)):
                for x in objs:
                    copy(x, m @ o.T((e * (gap(tier, 0) + STEP * r * i), 0, 0)) @ Matrix.Scale(r, 4), tier)
    elif k == 11:
        for x in right:
            copy(x, m @ o.T((0, 0, lift(tier))) @ Matrix.Scale(r, 4), tier)
        for x in bridge["Berceau"]:
            copy(x, m, tier)
    else:
        for objs, e in ((right, -1), (left, 1)):
            for x in objs:
                copy(x, m @ o.T((e * gap(tier, wide), 0, -SEAT[k] * r)) @ Matrix.Scale(r, 4), tier)
        if k == 10:
            for x in bridge["Pont"]:
                copy(x, m @ Matrix.Scale(r, 4), tier)
    grip, sleeve, end = 0.12 * s, *bar(tier, wide)
    o.rod(metal, (-2.1 * s, 0, 0), (2.1 * s, 0, 0), grip, grip, 10)
    o.box(shell, (0, 0, 0), (1.3 * s, 0.4 * s, 0.4 * s))  # mousse sur la nuque
    for e in (-1, 1):
        o.rod(metal, (e * 2.0 * s, 0, 0), (e * end, 0, 0), sleeve, sleeve, 10)
        o.rod(glow, (e * 2.02 * s, 0, 0), (e * 2.12 * s, 0, 0), sleeve * 1.5, sleeve * 1.5, 10)
    for name, bm, color in (("barre", metal, "Metal"), ("bague", glow, "Glow"), ("mousse", shell, "Cone")):
        obj = n.solid(name, bm, "2E3240", m)
        obj.material_slots[0].material = n.material(color, n.tint(tier, color))


def player(tier: int, m, down: bool):
    """Personnage R15 en blocs, vu de dos : debout, ou en bas du squat. Renvoie le milieu de la barre."""
    bm, s, dz = bmesh.new(), n.body(tier), -1.3 if down else 0
    o.box(bm, (0, 0, 3 + dz), (2, 1, 2))
    o.box(bm, (0, -0.05, 4.62 + dz), (1.2, 1.2, 1.2))
    for e in (-1, 1):
        if down:
            o.feather(bm, (e * 0.5, 0.35, 0.95), (e * 1.3, -0.55, 1.25), 0.9, 0.9, (0, 0, 1))
            o.feather(bm, (e * 1.3, -0.45, 1.5), (e * 1.2, -0.1, 0), 0.9, 0.9, (1, 0, 0))
        else:
            o.box(bm, (e * 0.56, 0, 1), (0.92, 0.96, 2))
        o.feather(bm, (e * 1.35, 0, 3.75 + dz), (e * 1.95, 0.35, 2.75 + dz), 0.72, 0.72, (0, 1, 0))  # coudes en bas, mains sur la barre
        o.feather(bm, (e * 1.95, 0.4, 2.7 + dz), (e * 1.7, NAPE[0], NAPE[1] + 0.2 + dz), 0.66, 0.66, (0, 1, 0))
    n.solid("joueur", bm, "C2C6D0", m @ Matrix.Scale(s, 4))
    return m @ o.T((0, NAPE[0] * s, (NAPE[1] + dz) * s))


def pose(built, tier: int, m, down: bool = False):
    barbell(built, tier, player(tier, m, down))


def frame(built, tier: int):
    """(demi-largeur, hauteur) de ce que montre le palier."""
    k, r, s = n.shape(tier), radius(tier), n.body(tier)
    objs, _, wide, _ = built[0][k]
    if k == 11:
        return 1.12 * r, NAPE[1] * s + lift(tier) + 0.76 * r
    top = max(v.co.z for x in objs for v in x.data.vertices)
    half = bar(tier, wide)[1] if k == 0 else gap(tier, wide) + wide * r
    return half, max(5.3 * s, NAPE[1] * s + (top - SEAT[k]) * r)


def view_60(built, path: str):
    cell = 10.0
    for tier in range(60):
        half, high = frame(built, tier)
        fit = cell * min(0.92 / (2 * half), 0.66 / high)
        pose(built, tier, o.T((-(tier % 10) * cell, 0, -(tier // 10) * cell * 0.78)) @ Matrix.Scale(fit, 4))
    n.studio(2400, 1130)
    mid = (-cell * 4.5, 0, -cell * 1.62)
    n.shot(path, (mid[0], 500, mid[2] + 60), mid, ortho=cell * 10.1)


def view_echelle(built, path: str):
    at = 0.0
    for tier, _ in n.GEARS:
        half = frame(built, tier)[0] + 1.2
        at -= half
        pose(built, tier, o.T((at, 0, 0)))
        at -= half
    n.studio(2600, 420)
    n.shot(path, (at / 2, 500, 40), (at / 2, 0, 14), ortho=-at + 4)


def view_jeu(built, path: str, tier: int):
    """Comme en jeu, en bas du squat : caméra dans le dos, mur à 61 studs du centre."""
    pose(built, tier, o.I, down=True)
    ground, wall = bmesh.new(), bmesh.new()
    o.lathe(ground, [(-0.6, 0), (-0.6, 61), (-0.02, 61), (-0.02, 0)], segs=64)
    n.ring(wall, 0, 12, 61, 63, 24)
    n.solid("sol", ground, "20222C")
    n.solid("mur", wall, "2A2D3A")
    half, high = frame(built, tier)
    far = max(12, 1.62 * max(half, high * 0.9)) + radius(tier) / 2
    n.studio(1400, 788)
    n.shot(path, (far * 0.1, far, high * 0.5 + far * 0.12), (0, 0, high * 0.44), 28)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    built = build()
    if "--" in sys.argv:
        folder, view = sys.argv[sys.argv.index("--") + 1:][:2]
        out = os.path.join(folder, f"squat_{view}.png")
        if view.startswith("jeu"):
            view_jeu(built, out, int(view[3:]) - 1)
        else:
            {"60": view_60, "echelle": view_echelle}[view](built, out)
    else:
        montage(built)
        export(built)
