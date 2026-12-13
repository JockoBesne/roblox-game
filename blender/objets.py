# Objets de décor des cinq arènes (issue #103), à poser autour du terrain, jamais dessus.
#   Sport      : coupe géante sur socle, dirigeable publicitaire, caméra TV sur trépied.
#   Forest     : pierre à runes lumineuses, lanterne sur poteau, cerf-esprit (translucide dans Studio) ;
#                sur le terrain (#135) : bûche moussue, cailloux.
#   Neon       : robot DJ derrière ses platines, drone caméra.
#   Gladiator  : statue de gladiateur en marbre, enseigne romaine à l'aigle d'or ;
#                sur le terrain et les murs (#135) : glaive dans le sable, impact de balle.
#   Inferno    : chaîne géante, cage pendue avec son squelette, gargouille aux yeux de braise.
# Génère blender/objets_<Theme>.fbx : un maillage par objet et par couleur, <Theme>_<Objet><Couleur>
# (on n'importe dans une copie d'arène que le fichier de son thème). Les objets sont rangés côte à côte sur X.
# Relief (blender/relief.py) : les pièces dures ont leurs arêtes arrondies ; les créatures, la statue et la roche sont
# fondues en une seule peau lisse au lieu de formes qui se croisent.
# Couleurs « Glow », « Rune », « Cyan », « Magenta », « Eye », « Wisp » : à passer en matière Neon dans Studio ; « Spirit » et
# « Antler » : Transparency 0,4 environ. Décor : ancré, CanCollide, CanTouch et CanQuery désactivés.
# Relancer : blender -b -P blender/objets.py            (aperçus en plus : ... -- --preview chemin.png)
#            un seul thème : ... -- --only Forest
# Ensuite dans Studio : File › Import 3D de blender/objets_<Theme>.fbx.
# Repère Blender : l'avant regarde -Y, +Z = haut, 1 unité = 1 stud, le bas de chaque objet à z = 0.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import relief  # noqa: E402

I = Matrix.Identity(4)
T = Matrix.Translation
V = Vector

COLORS = {
    "Gold": "E8B62E", "Dark": "24262E", "Grey": "8A8F99", "Red": "C8202E", "White": "F2F2F2", "Lens": "3FA7D6",
    "Stone": "7C7F74", "Rune": "4DFFD2", "Moss": "4E8B3A", "Wood": "6B4A2B", "Iron": "3A3533", "Glow": "FFC857",
    "Spirit": "9EF5E6", "Antler": "E8FFFB", "Wisp": "CFFFF6", "Metal": "B8C2DA", "Cyan": "00F0FF", "Magenta": "FF2BD6",
    "Marble": "E8E0CC", "Plinth": "BFB49C", "Bone": "EDE3C8", "Gargoyle": "5A5560", "Eye": "FF6A1A",
    "Steel": "C3CAD2", "Bronze": "B07A35", "Hilt": "5C3B22", "Sand": "D9B77E", "Soot": "2A2420", "Rubble": "A89E8A",
    "Bark": "4B3626", "Heartwood": "C9A46C", "Fungus": "DCCB9E", "Slate": "5E6259", "Grass": "6A8C40",
}
# Biseau des arêtes vives par objet (ou objet + couleur) : largeur, ou (largeur, segments) pour un arrondi plus fin.
# 0,06 sinon ; 0 pour les brins d'herbe (trop fins pour un biseau).
BEVEL = {"Blimp": 0.12, "Statue": 0.08, "Gargoyle": 0.08, "Sword": (0.012, 2), "Impact": 0.006, "Log": (0.02, 2),
         "Pebbles": 0, "LogGrass": 0}
# Détails posés à plat sur le terrain ou sur un mur (z = 0 = la surface) : tout ce qui passe dessous est coupé,
# l'objet a l'air enfoncé dans le sable, l'herbe ou le marbre au lieu d'être posé dessus.
BURIED = {"Sword", "Impact", "Log", "Pebbles"}


def rot(axis: str, deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 4, axis)


def srgb(hexa: str):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(hexa[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


# --- Formes de base (les mêmes que cesar.py) --------------------------------------------------------------------------
def ball(bm, c, r, m=I, turn=I, segs: int = 0, rings: int = 0):
    r = (r, r, r) if isinstance(r, (int, float)) else r
    if not segs:
        segs = 8 if max(r) < 0.15 else 10 if max(r) < 0.35 else 12
    rings = rings or segs * 2 // 3
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1,
                              matrix=m @ T(c) @ turn @ Matrix.Diagonal((*r, 1)))


def box(bm, c, size, m=I, turn=I):
    bmesh.ops.create_cube(bm, size=1, matrix=m @ T(c) @ turn @ Matrix.Diagonal((*size, 1)))


def along(p0, p1) -> Matrix:
    """Repère dont +Z va de p0 vers p1 (Y vers le haut autant que possible), centré au milieu."""
    p0, p1 = V(p0), V(p1)
    return T((p0 + p1) / 2) @ (p1 - p0).to_track_quat("Z", "Y").to_matrix().to_4x4()


def rod(bm, p0, p1, r0: float, r1: float, segs: int = 8):
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r0, radius2=r1,
                          depth=(V(p1) - V(p0)).length, matrix=along(p0, p1))


def limb(bm, *pts, r0: float, r1: float, segs: int = 8):
    """Membre arrondi passant par pts, du rayon r0 au rayon r1, avec une boule à chaque articulation."""
    n = len(pts) - 1
    rs = [r0 + (r1 - r0) * i / n for i in range(n + 1)]
    for i in range(n):
        rod(bm, pts[i], pts[i + 1], rs[i], rs[i + 1], segs)
    for p, r in zip(pts, rs):
        ball(bm, p, r, segs=segs, rings=6)


def disc(bm, c, normal, r: float, depth: float, segs: int = 16):
    c, n = V(c), V(normal).normalized()
    rod(bm, c - n * depth / 2, c + n * depth / 2, r, r, segs)


def lathe(bm, profile, m=I, segs: int = 16):
    """Tourne un profil [(z, r)] autour de Z (r = 0 : pointe)."""
    rings = []
    for z, r in profile:
        if r == 0:
            rings.append([bm.verts.new(m @ V((0, 0, z)))])
        else:
            rings.append([bm.verts.new(m @ V((r * math.cos(a), r * math.sin(a), z)))
                          for a in (2 * math.pi * k / segs for k in range(segs))])
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            k2 = (k + 1) % segs
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[k2]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[k2]))
            else:
                bm.faces.new((a[k], b[k], b[k2], a[k2]))


def band(bm, a: float, b: float, sec: float, m=I, segs: int = 16, sides: int = 8, arc: float = 1.0):
    """Anneau ovale (demi-axes a sur X, b sur Y), de section ronde ou carrée (sides=4, sec de côté) : maillon, anse.
    arc < 1 : seulement cette part du tour, en partant de +X (arc=0.5 : arceau de casque)."""
    k = math.sqrt(2) if sides == 4 else 1.0
    sec_pts = [(sec / 2 * k * math.cos(2 * math.pi * (j + 0.5) / sides), sec / 2 * k * math.sin(2 * math.pi * (j + 0.5) / sides))
               for j in range(sides)]
    rings, closed = [], arc >= 1
    for i in range(segs if closed else segs + 1):
        t = 2 * math.pi * arc * i / segs
        c = V((a * math.cos(t), b * math.sin(t), 0))
        n = V((b * math.cos(t), a * math.sin(t), 0)).normalized()
        rings.append([bm.verts.new(m @ (c + n * dr + V((0, 0, dz)))) for dr, dz in sec_pts])
    for i in range(segs):
        r0, r1 = rings[i], rings[(i + 1) % len(rings)]
        for j in range(sides):
            bm.faces.new((r0[j], r1[j], r1[(j + 1) % sides], r0[(j + 1) % sides]))
    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


def slab(bm, outline, thick: float, m=I):
    """Plaque découpée : contour [(u, v)] dans le plan XZ local, épaisse de thick sur Y (aileron, lame)."""
    front = [bm.verts.new(m @ V((u, -thick / 2, v))) for u, v in outline]
    back = [bm.verts.new(m @ V((u, thick / 2, v))) for u, v in outline]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(outline)
    for i in range(n):
        bm.faces.new((front[i], back[i], back[(i + 1) % n], front[(i + 1) % n]))


def cloth(bm, w: float, h: float, thick: float, m=I, waves: float = 1.5, amp: float = 0.12, cols: int = 14):
    """Étoffe qui pend : largeur w sur X, hauteur h vers le bas depuis z = 0, plis de plus en plus marqués en bas."""
    rows = 4
    grid = []
    for side in (-1, 1):
        layer = []
        for i in range(rows + 1):
            v = i / rows
            layer.append([bm.verts.new(m @ V((w * (j / cols - 0.5),
                                               amp * (0.25 + v) * math.sin(2 * math.pi * waves * j / cols) + side * thick / 2,
                                               -h * v))) for j in range(cols + 1)])
        grid.append(layer)
    f, b = grid
    for i in range(rows):
        for j in range(cols):
            bm.faces.new((f[i][j], f[i][j + 1], f[i + 1][j + 1], f[i + 1][j]))
            bm.faces.new((b[i][j], b[i + 1][j], b[i + 1][j + 1], b[i][j + 1]))
    for j in range(cols):  # tranches haut et bas
        bm.faces.new((f[0][j], b[0][j], b[0][j + 1], f[0][j + 1]))
        bm.faces.new((f[rows][j], f[rows][j + 1], b[rows][j + 1], b[rows][j]))
    for i in range(rows):  # tranches gauche et droite
        bm.faces.new((f[i][0], f[i + 1][0], b[i + 1][0], b[i][0]))
        bm.faces.new((f[i][cols], b[i][cols], b[i + 1][cols], f[i + 1][cols]))


def feather(bm, p0, p1, width: float, thick: float, side):
    """Plume ou pan d'aile : plaque de p0 à p1, large de width dans la direction side, fine ailleurs."""
    p0, p1 = V(p0), V(p1)
    z = (p1 - p0).normalized()
    x = (V(side) - z * V(side).dot(z)).normalized()
    frame = Matrix((x, z.cross(x), z)).transposed().to_4x4()
    box(bm, (p0 + p1) / 2, (width, thick, (p1 - p0).length), turn=frame)


def tine(bm, *pts, r0: float, r1: float, segs: int = 6):
    """Pointe effilée (andouiller, volute) : cônes bout à bout, sans boule aux coudes."""
    n = len(pts) - 1
    for i in range(n):
        rod(bm, pts[i], pts[i + 1], r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n, segs)


def loft(bm, rings, m=I, caps: bool = True):
    """Tube passant par des anneaux de points [(x, y, z)], tous de même taille ; un anneau d'un seul point = pointe."""
    vs = [[bm.verts.new(m @ V(p)) for p in ring] for ring in rings]
    for a, b in zip(vs, vs[1:]):
        n = max(len(a), len(b))
        for k in range(n):
            k2 = (k + 1) % n
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[k2]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[k2]))
            else:
                bm.faces.new((a[k], b[k], b[k2], a[k2]))
    if caps:
        for ring in (vs[0], vs[-1]):
            if len(ring) > 2:
                bm.faces.new(ring)


def pebble(bm, c, r, rng, turn=I, bumps: float = 0.12, segs: int = 14):
    """Caillou lisse : ovale de demi-axes r, cabossé en douceur (bosses de ± bumps fois sa taille)."""
    seed = V((rng.uniform(-50, 50), rng.uniform(-50, 50), rng.uniform(-50, 50)))
    new = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=segs * 2 // 3, radius=1)["verts"]
    m = T(c) @ turn @ Matrix.Diagonal((*r, 1))
    for v in new:
        v.co = m @ (v.co * (1 + bumps * noise.noise(v.co * 1.3 + seed)))


def dish(bm, profile, rng, rx: float, ry: float = 0.0, c=(0, 0), turn: float = 0.0, segs: int = 24,
         wob: float = 0.2, grain: float = 0.0, freq: float = 3.0):
    """Relief rond posé sur z = 0 : profil [(t, z)] du centre (t = 0) au bord (t ≈ 1, z ≤ 0), demi-axes rx et ry.
    Contour irrégulier (± wob) et bosses de ± grain (environ freq sur le rayon). Fermé dessous ; ground() coupe ce qui
    passe sous la surface. Dune de sable, talus d'herbe, cratère d'impact, éclat de pierre."""
    ry = ry or rx
    seed = rng.uniform(0, 100)
    rings = []
    for t, z in profile:
        if t == 0:
            rings.append([(0, 0, z)])
            continue
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            w = t * (1 + wob * noise.noise(V((math.cos(a) * 1.5, math.sin(a) * 1.5, seed))))
            u, v = w * math.cos(a), w * math.sin(a)
            bump = grain * noise.noise(V((u * freq, v * freq, seed + 7))) if z > 0 else 0.0
            ring.append((rx * u, ry * v, z + bump))
        rings.append(ring)
    rings.append([(0, 0, min(z for _, z in profile) - 0.02)])  # dessous
    loft(bm, rings, T((c[0], c[1], 0)) @ rot("Z", turn), caps=False)


DRIFT = [(0, 1), (0.3, 0.92), (0.55, 0.72), (0.75, 0.45), (0.9, 0.2), (1.0, 0.03), (1.12, -0.4)]  # pente douce


def heap(bm, rng, c, rx: float, ry: float, h: float, turn: float = 0.0, segs: int = 20):
    """Petit tas de sable ou talus d'herbe haut de h, qui rejoint le sol en pente douce."""
    dish(bm, [(t, z * h) for t, z in DRIFT], rng, rx, ry, c, turn, segs, wob=0.25, grain=0.12 * h)


def crack(bm, pts, w0: float, w1: float, h: float, m=I):
    """Fissure : ruban fin posé sur z = 0 le long de pts [(x, y)], large de w0 au départ et de w1 au bout."""
    pts = [V(p) for p in pts]
    n = len(pts)
    left, right = [], []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        side = V((-d.y, d.x)) * (w0 + (w1 - w0) * i / (n - 1)) / 2
        for out, q in ((left, p + side), (right, p - side)):
            out.append((bm.verts.new(m @ V((q.x, q.y, h))), bm.verts.new(m @ V((q.x, q.y, -h)))))
    for i in range(n - 1):
        (lt, lb), (lt2, lb2), (rt, rb), (rt2, rb2) = left[i], left[i + 1], right[i], right[i + 1]
        bm.faces.new((lt, rt, rt2, lt2))
        bm.faces.new((lt, lt2, lb2, lb))
        bm.faces.new((rt, rb, rb2, rt2))
    for (lt, lb), (rt, rb) in ((left[0], right[0]), (left[-1], right[-1])):
        bm.faces.new((lt, lb, rb, rt))
    for i in range(n - 1):  # dessous (le ruban est fermé : normales justes)
        bm.faces.new((left[i][1], right[i][1], right[i + 1][1], left[i + 1][1]))


def zigzag(rng, start, angle: float, length: float, steps: int = 7, wander: float = 0.45):
    """Tracé de fissure : part de start dans la direction angle (radians) et zigzague sur length."""
    pos, pts = V(start), [V(start)]
    for _ in range(steps):
        a = angle + rng.uniform(-wander, wander)
        pos = pos + V((math.cos(a), math.sin(a))) * length / steps * rng.uniform(0.7, 1.3)
        pts.append(pos.copy())
    return pts


def blade(bm, base, h: float, w: float, lean, turn: float):
    """Brin d'herbe : lame effilée haute de h qui se courbe vers lean, assez épaisse pour se voir des deux côtés."""
    rings = []
    for t in (0, 0.4, 0.75):
        c = V(base) + V((lean[0] * t * t, lean[1] * t * t, h * t))
        hw, th = w * (1 - 0.8 * t), 0.012 * (1 - 0.5 * t)
        rings.append([c + rot("Z", turn) @ V(q) for q in ((hw, 0, 0), (0, th, 0), (-hw, 0, 0), (0, -th, 0))])
    rings.append([V(base) + V((lean[0], lean[1], h))])
    loft(bm, rings)


def tuft(bm, rng, c, n: int = 4, h: float = 0.28):
    """Touffe de n brins qui s'écartent du centre c (pris dans le sol : ground() coupe leur pied)."""
    for _ in range(n):
        a = rng.uniform(0, 2 * math.pi)
        out = V((math.cos(a), math.sin(a), 0))
        blade(bm, V((c[0], c[1], -0.03)) + out * rng.uniform(0, 0.05), h * rng.uniform(0.6, 1.1), 0.025,
              out * h * rng.uniform(0.15, 0.4), math.degrees(a) + 90)


def lerp(table, t: float) -> float:
    """Valeur à t d'une courbe donnée par points [(t, valeur)] croissants, reliés en ligne droite."""
    for (t0, v0), (t1, v1) in zip(table, table[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * (t - t0) / (t1 - t0)
    return table[-1][1]


def ground(bm) -> None:
    """Coupe tout ce qui passe sous z = 0 (la surface du sol ou du mur où l'objet est posé)."""
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1),
                           clear_inner=True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_edges], context="VERTS")
    weight = bm.edges.layers.float.get(relief.LAYER)
    if weight:  # pas de biseau sur le bord coupé
        for e in bm.edges:
            if e.is_boundary:
                e[weight] = 0.0


# --- Sport -------------------------------------------------------------------------------------------------------------
def trophy(p):
    dark, gold = p("Dark"), p("Gold")
    # Socle mouluré : plinthe (3 studs de large : repère d'échelle de objets_sport.luau), dé, corniche, plateau.
    box(dark, (0, 0, 0.15), (3, 3, 0.3))
    box(dark, (0, 0, 0.9), (2.7, 2.7, 1.2))
    box(dark, (0, 0, 1.55), (2.9, 2.9, 0.1))
    box(dark, (0, 0, 1.7), (2.4, 2.4, 0.2))
    box(gold, (0, -1.37, 0.9), (1.6, 0.08, 0.6))  # plaque
    # Coupe : pied, nœud sur la tige, bol galbé au bord roulé, creux dedans.
    lathe(gold, [(1.8, 0), (1.8, 1.1), (1.95, 1.12), (2.05, 0.95), (2.3, 0.45), (2.7, 0.3), (2.85, 0.48), (3.05, 0.48),
                 (3.2, 0.3), (3.4, 0.32), (3.7, 0.62), (4.0, 1.2), (4.5, 1.55), (5.0, 1.75), (5.6, 1.92), (6.0, 2.03),
                 (6.1, 2.0), (6.1, 1.84), (5.9, 1.7), (5.5, 1.0), (5.3, 0)], segs=24)
    for s in (-1, 1):  # anses rondes
        band(gold, 0.75, 0.9, 0.26, T((s * 2.0, 0, 4.9)) @ rot("X", 90), segs=18)


def blimp(p):
    white, red, dark, grey, lens = p("White"), p("Red"), p("Dark"), p("Grey"), p("Lens")
    L, R, ZC = 11.0, 3.6, 4.6
    r = lambda z: R * math.sqrt(max(0.0, 1 - (z / L) ** 2))  # noqa: E731
    axis = T((0, 0, ZC)) @ rot("Y", 90)  # l'axe du ballon est X, nez vers +X
    zs = (-10.85, -10.5, -9.9, -9, -7.8, -6, -3.5, 0, 3.5, 6, 7.8, 9, 9.9, 10.5, 10.85)
    lathe(white, [(-L, 0)] + [(z, r(z)) for z in zs] + [(L, 0)], axis, segs=20)
    lathe(red, [(-1.5, 0), (-1.5, r(-1.5) + 0.06), (0, R + 0.06), (1.5, r(1.5) + 0.06), (1.5, 0)], axis, segs=20)  # bande pub
    lathe(red, [(10.0, 0)] + [(z, r(z) + 0.05) for z in (10.0, 10.5, 10.85)] + [(L + 0.06, 0)], axis, segs=20)  # nez
    # Empennage en croix : ailerons en flèche, pied noyé dans le ballon.
    fin = [(-8.0, r(-8.0) - 0.3), (-10.6, r(-10.6) - 0.3), (-10.95, r(-9.6) + 1.6), (-9.8, r(-9.6) + 1.6)]
    for turn in (0, 90, 180, 270):
        slab(red, fin, 0.2, T((0, 0, ZC)) @ rot("X", turn))
    # Nacelle arrondie, hublots, deux moteurs à hélice sur les flancs.
    box(dark, (0.6, 0, 0.55), (3.4, 1.4, 0.9))
    for x in (-0.5, 0.2, 0.9, 1.6):
        for s in (-1, 1):
            box(lens, (x, s * 0.71, 0.65), (0.42, 0.04, 0.34))
    box(lens, (2.31, 0, 0.65), (0.04, 0.9, 0.34))
    for x in (-0.6, 1.8):
        rod(dark, (x, 0, 0.9), (x, 0, 1.3), 0.12, 0.12)
    for s in (-1, 1):
        rod(grey, (-0.2, s * 0.6, 0.6), (-0.2, s * 1.25, 0.75), 0.07, 0.07)
        rod(grey, (0.3, s * 1.35, 0.75), (-0.75, s * 1.35, 0.75), 0.26, 0.18, 12)
        ball(grey, (0.3, s * 1.35, 0.75), (0.12, 0.26, 0.26))
        rod(dark, (-0.75, s * 1.35, 0.75), (-0.85, s * 1.35, 0.75), 0.06, 0.06)
        box(dark, (-0.88, s * 1.35, 0.75), (0.04, 0.12, 1.1), turn=rot("X", 35))  # hélice


def tv_camera(p):
    dark, grey, red, lens = p("Dark"), p("Grey"), p("Red"), p("Lens")
    for k in range(3):  # trépied : jambes, patins, entretoises
        a = 2 * math.pi * k / 3 + math.pi / 2
        d = V((math.cos(a), math.sin(a), 0))
        foot = d * 1.3 + V((0, 0, 0.06))
        rod(grey, (0, 0, 3.6), foot, 0.1, 0.07)
        ball(dark, foot, (0.14, 0.14, 0.07))
        rod(grey, (0, 0, 1.6), d * 0.72 + V((0, 0, 1.6)), 0.04, 0.04, 6)
    rod(grey, (0, 0, 1.4), (0, 0, 3.6), 0.08, 0.08)  # colonne
    rod(dark, (0, 0, 3.5), (0, 0, 3.75), 0.34, 0.3, 16)  # rotule
    rod(grey, (0, 0, 3.75), (0, 0, 4.0), 0.16, 0.16)
    box(grey, (0, 0.2, 4.04), (0.8, 1.6, 0.08))  # plateau
    box(dark, (0, 0.2, 4.55), (1.0, 2.0, 1.0))  # boîtier, objectif vers -Y
    box(grey, (0.51, 0.35, 4.55), (0.04, 1.1, 0.6))  # trappe sur le flanc
    # Objectif : fût, bague, pare-soleil évasé et creux, lentille au fond.
    lathe(dark, [(0, 0), (0, 0.4), (0.3, 0.4), (0.3, 0.37), (0.62, 0.38), (0.82, 0.55), (0.82, 0.5), (0.64, 0.36),
                 (0.64, 0)], T((0, -0.8, 4.55)) @ rot("X", 90), segs=20)
    rod(grey, (0, -0.95, 4.55), (0, -1.08, 4.55), 0.43, 0.43, 20)
    disc(lens, (0, -1.445, 4.55), (0, -1, 0), 0.35, 0.02, 20)
    box(grey, (0.65, 0.65, 4.85), (0.3, 0.7, 0.45))  # viseur
    rod(dark, (0.65, 1.0, 4.85), (0.65, 1.15, 4.85), 0.17, 0.2, 12)  # œilleton
    ball(red, (0, 0.6, 5.08), (0.13, 0.13, 0.08))  # voyant « à l'antenne »
    for y in (-0.4, 0.9):  # poignée de transport
        rod(grey, (0, y, 5.05), (0, y, 5.35), 0.05, 0.05)
    rod(grey, (0, -0.45, 5.35), (0, 0.95, 5.35), 0.07, 0.07)
    rod(grey, (0, 1.2, 4.4), (0, 2.3, 4.0), 0.06, 0.06)  # manche
    rod(dark, (0, 1.95, 4.13), (0, 2.4, 3.96), 0.09, 0.09)  # poignée caoutchouc


# --- Forêt -------------------------------------------------------------------------------------------------------------
RUNES = [  # traits de chaque rune (u, v) dans le plan de la face avant
    [((0, -0.4), (0, 0.4)), ((0, 0.4), (0.35, 0.15)), ((0, 0.1), (0.35, -0.15))],
    [((0, -0.4), (0, 0.4)), ((0, 0.1), (-0.35, 0.4)), ((0, 0.1), (0.35, 0.4))],
    [((0, -0.4), (0.3, 0)), ((0.3, 0), (0, 0.4)), ((0, 0.4), (-0.3, 0)), ((-0.3, 0), (0, -0.4))],
]


def rune_stone(p):
    stone = p("Stone", (0.05, 1800, 0.16, 0.7))  # menhir bosselé
    rune, moss = p("Rune"), p("Moss", (0.05, 500, 0.1, 0.25))
    r0, r1, h = 1.5, 1.0, 6.0
    bmesh.ops.create_cone(stone, cap_ends=True, segments=6, radius1=r0, radius2=r1, depth=h, matrix=T((0, 0, h / 2)))
    ball(stone, (0, 0, h), (r1, r1, 0.6))  # sommet arrondi
    ball(stone, (0.15, 0.2, h - 0.2), (0.85, 0.75, 0.75))  # tête de la pierre un peu de travers
    ball(stone, (0.8, 0.6, 1.3), (0.9, 0.8, 1.4))  # renflements du pied
    ball(stone, (-0.9, 0.3, 0.8), (0.8, 0.9, 1.0))
    # Une face de l'hexagone regarde -Y ; elle penche un peu vers l'arrière en montant.
    lean = math.degrees(math.atan((r0 - r1) * math.cos(math.pi / 6) / h))
    k = 1.5  # taille des runes
    for glyph, z in zip(RUNES, (4.7, 3.2, 1.7)):
        face_y = -(r0 + (r1 - r0) * z / h) * math.cos(math.pi / 6)
        for (u0, v0), (u1, v1) in glyph:
            length = k * math.hypot(u1 - u0, v1 - v0)
            angle = math.degrees(math.atan2(v1 - v0, u1 - u0))
            box(rune, (k * (u0 + u1) / 2, face_y, z + k * (v0 + v1) / 2), (length + 0.18, 0.34, 0.18),
                turn=rot("X", -lean) @ rot("Y", -angle))
    ball(moss, (0.3, 0.1, h + 0.3), (0.95, 0.85, 0.4))
    ball(moss, (-0.4, 0.5, h + 0.1), (0.6, 0.6, 0.35))
    ball(moss, (0.9, -0.4, 0.25), (0.95, 0.85, 0.55))
    ball(moss, (1.3, 0.3, 0.6), (0.5, 0.7, 0.6))


def lantern(p):
    wood, iron, glow, stone = p("Wood"), p("Iron"), p("Glow"), p("Stone", (0.05, 400, 0.12, 0.4))
    ball(stone, (0, 0, 0.15), (0.75, 0.7, 0.45))  # pierre de calage au pied
    rod(wood, (0, 0, 0), (0, 0, 6.8), 0.28, 0.22)
    rod(wood, (0, 0, 6.8), (0, 0, 6.95), 0.22, 0.12)  # tête du poteau taillée
    box(wood, (0, -1.0, 6.3), (0.26, 2.3, 0.26))  # bras équarri
    rod(wood, (0, -0.1, 5.2), (0, -1.15, 6.2), 0.09, 0.09)  # jambe de force
    rod(iron, (0, -1.8, 6.17), (0, -1.8, 5.78), 0.04, 0.04, 6)  # crochet
    band(iron, 0.13, 0.13, 0.05, T((0, -1.8, 5.7)) @ rot("X", 90), segs=10)
    c = V((0, -1.8, 4.6))
    bmesh.ops.create_cone(glow, cap_ends=True, segments=6, radius1=0.44, radius2=0.44, depth=1.0, matrix=T(c))  # vitres
    rod(iron, c + V((0, 0, 0.5)), c + V((0, 0, 0.6)), 0.56, 0.56, 6)  # cadre haut
    bmesh.ops.create_cone(iron, cap_ends=True, segments=6, radius1=0.7, radius2=0.12, depth=0.42,
                          matrix=T(c + V((0, 0, 0.81))))  # toit
    ball(iron, c + V((0, 0, 1.08)), 0.11)
    rod(iron, c - V((0, 0, 0.6)), c - V((0, 0, 0.5)), 0.56, 0.56, 6)  # cadre bas
    rod(iron, c - V((0, 0, 0.78)), c - V((0, 0, 0.6)), 0.18, 0.45, 6)
    for k in range(6):  # montants aux coins
        a = 2 * math.pi * k / 6
        d = V((0.5 * math.cos(a), 0.5 * math.sin(a), 0))
        rod(iron, c + d - V((0, 0, 0.5)), c + d + V((0, 0, 0.5)), 0.045, 0.045, 6)


def spirit_stag(p):
    body, antler, wisp = p("Spirit", (0.035, 2500)), p("Antler", (0.022, 1150)), p("Wisp")
    # Tronc : profil tourné de la croupe (y = 1.9) au poitrail (y = -1.8), plus haut que large.
    lathe(body, [(0, 0), (0.15, 0.55), (0.5, 0.85), (1.1, 0.95), (1.9, 0.98), (2.7, 0.95), (3.3, 0.85), (3.6, 0.6),
                 (3.7, 0)], T((0, 1.9, 3.2)) @ rot("X", 90) @ Matrix.Diagonal((0.7, 0.86, 1.0, 1)), segs=12)
    ball(body, (0, -0.95, 3.95), (0.4, 0.8, 0.32))  # garrot
    for s in (-1, 1):
        ball(body, (s * 0.38, -1.05, 3.25), (0.3, 0.58, 0.75), turn=rot("X", -15))  # épaule
        ball(body, (s * 0.38, 1.3, 3.2), (0.34, 0.72, 0.8), turn=rot("X", 10))  # cuisse
    # Cou dressé, tête haute, museau un peu baissé ; une marque lumineuse sur le front.
    limb(body, (0, -1.3, 3.65), (0, -1.85, 4.85), (0, -2.15, 5.75), r0=0.62, r1=0.4)
    ball(body, (0, -2.4, 6.05), (0.37, 0.52, 0.39), turn=rot("X", -10))  # crâne
    ball(body, (0, -2.78, 5.8), (0.28, 0.46, 0.22))  # mâchoire
    rod(body, (0, -2.65, 5.98), (0, -3.32, 5.66), 0.3, 0.17)  # museau
    ball(body, (0, -3.34, 5.64), (0.18, 0.15, 0.14))  # truffe
    ball(wisp, (0, -2.72, 6.3), (0.07, 0.05, 0.16), turn=rot("X", -60), segs=6, rings=4)  # marque du front
    for s in (-1, 1):
        ball(wisp, (s * 0.29, -2.62, 6.1), 0.075, segs=8, rings=5)  # yeux
        ball(body, (s * 0.45, -2.2, 6.25), (0.1, 0.14, 0.32), turn=rot("Y", s * 60))  # oreilles
    # Collerette : mèches de poils qui pendent sous la gorge et sur le poitrail.
    for i, dx in enumerate((0.12, -0.1, 0.14, -0.12, 0.06, -0.04)):
        t = 0.05 + 0.15 * i
        c = V((dx, -1.3 - 0.85 * t, 3.65 + 2.1 * t)) + V((0, -0.45, -0.35))
        ball(body, c, (0.26 - 0.02 * i, 0.2, 0.5), turn=rot("X", -25))
    # Pattes : avant gauche et arrières posées, avant droite levée.
    legs = [
        ((-0.43, -1.1, 3.0), (-0.42, -0.85, 2.15), (-0.4, -1.05, 1.25), (-0.4, -1.05, 0.45), (0, -0.1, -0.45)),
        ((0.43, -1.1, 3.0), (0.42, -1.15, 2.25), (0.4, -1.85, 1.85), (0.4, -1.7, 1.05), (0, 0.15, -0.4)),
        ((-0.43, 1.35, 2.85), (-0.45, 0.8, 2.0), (-0.4, 1.55, 1.45), (-0.4, 1.3, 0.45), (0, -0.05, -0.45)),
        ((0.43, 1.35, 2.85), (0.45, 1.05, 2.0), (0.4, 1.9, 1.45), (0.4, 1.75, 0.45), (0, -0.05, -0.45)),
    ]
    for top, mid, knee, fet, down in legs:
        limb(body, top, mid, knee, fet, r0=0.27, r1=0.1)
        rod(antler, fet, V(fet) + V(down), 0.1, 0.15)  # sabot
    tine(body, (0, 1.95, 3.75), (0, 2.2, 3.6), (0, 2.3, 3.3), r0=0.18, r1=0.06)  # queue
    # Grands bois : une perche par côté qui s'écarte en V et part vers l'arrière, des andouillers vers l'avant, une couronne en haut.
    for s in (-1, 1):
        b0 = V((s * 0.2, -2.3, 6.3))
        beam = [b0 + V((s * x, y, z)) for x, y, z in
                ((0, 0, 0), (0.5, 0.4, 0.5), (1.05, 0.95, 1.1), (1.45, 1.15, 1.75), (1.65, 1.0, 2.4))]
        limb(antler, *beam, r0=0.13, r1=0.07)
        for i, (mx, my, mz), (tx, ty, tz) in (
                (0, (0.15, -0.55, 0.2), (0.2, -0.78, 0.5)),  # andouiller d'œil
                (1, (0.2, -0.5, 0.3), (0.25, -0.62, 0.62)),
                (2, (0.25, -0.45, 0.35), (0.3, -0.5, 0.7)),
                (3, (0.15, -0.4, 0.35), (0.2, -0.4, 0.65)),
                (4, (0.25, -0.25, 0.4), (0.3, -0.2, 0.7)),  # couronne
                (4, (-0.2, -0.15, 0.45), (-0.3, -0.05, 0.75)),
                (4, (0.35, 0.2, 0.35), (0.5, 0.3, 0.6))):
            a = beam[i]
            tine(antler, a, a + V((s * mx, my, mz)), a + V((s * tx, ty, tz)), r0=0.085, r1=0.04)


# Bout scié de la bûche : cernes en léger relief, du cœur (r = 0) au bord ; [(hauteur, rayon)].
LOG_END = [(0.012, 0), (0.01, 0.05), (0.014, 0.09), (0.008, 0.13), (0.012, 0.17), (0.005, 0.21), (0.004, 0.235),
           (-0.04, 0.235), (-0.04, 0)]


def log(p):
    """Bûche couchée dans l'herbe, à moitié enfoncée : écorce à sillons, bouts sciés aux cernes fendus, chicot de
    branche, coussins de mousse, champignons, touffes d'herbe au pied. 3 studs de long, 0,45 de haut."""
    rng = random.Random(7)
    bark, wood, fungus, grass = p("Bark"), p("Heartwood"), p("Fungus"), p("Grass")
    moss = p("Moss", (0.025, 500, 0.02, 0.08))
    length, R, segs = 3.0, 0.3, 32
    seed = rng.uniform(0, 100)

    def axis(x):  # tronc un peu tordu
        return V((x, 0.05 * math.sin(x * 0.9), 0.12 + 0.025 * noise.noise(V((x * 0.7, seed, 0)))))

    def ring(x, k=1.0):  # neuf sillons d'écorce qui ondulent le long du tronc
        pts = []
        for j in range(segs):
            a = 2 * math.pi * j / segs
            furrow = abs(math.sin(4.5 * a + 1.2 * noise.noise(V((x * 0.8, seed + 5, 0))))) ** 0.5
            r = k * R * (1 + 0.04 * noise.noise(V((x * 0.6, seed + 9, 0)))) * (0.86 + 0.16 * furrow)
            pts.append(axis(x) + V((0, r * math.sin(a), r * math.cos(a))))
        return pts

    xs = [-length / 2 + length * i / 14 for i in range(15)]
    loft(bark, [ring(xs[0], 0.84)] + [ring(x) for x in xs] + [ring(xs[-1], 0.84)])
    for x, turn in ((xs[0], -90), (xs[-1], 90)):  # bouts sciés, fendus du cœur vers le bord
        m = T(axis(x)) @ rot("Y", turn)
        lathe(wood, LOG_END, m, segs=16)
        for _ in range(2):
            a = rng.uniform(0, 2 * math.pi)
            crack(bark, zigzag(rng, (0.02 * math.cos(a), 0.02 * math.sin(a)), a, 0.2, steps=4, wander=0.3),
                  0.02, 0.004, 0.006, m @ T((0, 0, 0.011)))
    base, d = axis(0.55), V((0.25, -0.75, 0.45)).normalized()
    rod(bark, base + d * 0.15, base + d * 0.4, 0.09, 0.065, 12)  # chicot de branche cassée
    disc(wood, base + d * 0.4, d, 0.058, 0.02, 12)
    for x, a, size in ((-1.15, -10, 1.0), (-0.8, 15, 0.8), (-0.45, -5, 0.6), (0.8, 20, 0.7), (1.15, -25, 0.5)):
        up = V((0, -math.sin(math.radians(a)), math.cos(math.radians(a))))
        ball(moss, axis(x) + up * R * 0.95, (0.22 * size, 0.16 * size, 0.05), turn=rot("X", a))
    for x, dz, s in ((0.95, 0, 1.0), (1.08, 0.06, 0.75), (0.86, 0.09, 0.6)):  # champignons en console
        ball(fungus, axis(x) + V((0, -R * 0.93, 0.07 + dz)), (0.1 * s, 0.075 * s, 0.022), segs=8, rings=4)
    for i in range(7):  # l'herbe pousse contre la bûche
        x = -1.4 + 2.8 * i / 6 + rng.uniform(-0.15, 0.15)
        for side in (-1, 1):
            if rng.random() < 0.6:
                tuft(grass, rng, (x, side * rng.uniform(0.3, 0.36)), n=rng.randint(3, 4))
    for x in (-1.58, 1.58):
        tuft(grass, rng, (x, rng.uniform(-0.1, 0.1)), n=3)


def pebbles(p):
    """Cailloux lisses à moitié enfoncés dans l'herbe, quelques brins entre eux. 2,4 studs de large, 0,15 de haut."""
    rng = random.Random(11)
    look = {"Slate": p("Slate"), "Stone": p("Stone")}
    grass = p("Grass")
    for x, y, r, flat, color in ((0, 0, 0.45, 0.5, "Slate"), (0.72, 0.28, 0.3, 0.6, "Stone"),
                                 (-0.68, 0.3, 0.25, 0.65, "Slate"), (0.35, -0.52, 0.18, 0.7, "Stone"),
                                 (-0.32, -0.48, 0.12, 0.75, "Slate"), (1.12, -0.18, 0.1, 0.8, "Stone"),
                                 (-1.02, -0.12, 0.14, 0.7, "Stone")):
        rz = r * flat
        pebble(look[color], (x, y, -0.35 * rz), (r, r * rng.uniform(0.7, 0.9), rz), rng,
               turn=rot("Z", rng.uniform(0, 180)) @ rot("X", rng.uniform(-8, 8)), segs=16 if r > 0.2 else 10)
    for x, y in ((0.45, 0.15), (-0.4, 0.2), (0.9, -0.05), (-0.75, -0.3), (0.1, 0.45), (0.05, -0.5)):
        tuft(grass, rng, (x, y), n=rng.randint(3, 4), h=0.22)


# --- Néon --------------------------------------------------------------------------------------------------------------
def dj_robot(p):
    dark, metal, cyan, mag, arms = p("Dark"), p("Metal"), p("Cyan"), p("Magenta"), p("Metal", (0.04, 450))
    box(dark, (0, -0.6, 1.5), (5.6, 2.2, 3.0))  # cabine
    for z in (0.35, 2.75):
        box(cyan, (0, -1.72, z), (5.6, 0.08, 0.15))
    for i, h in enumerate((0.6, 1.1, 0.8, 1.4, 0.9, 1.2, 0.5)):  # égaliseur
        box(mag, (-1.8 + 0.6 * i, -1.72, 0.7 + h / 2), (0.35, 0.08, h))
    for s in (-1, 1):  # enceintes de façade : membrane, cache central, cerclage lumineux
        sp = V((s * 2.4, -1.7, 1.55))
        lathe(metal, [(0, 0), (0, 0.36), (0.12, 0.22), (0.16, 0.1), (0.2, 0)], T(sp) @ rot("X", 90), segs=16)
        band(cyan, 0.4, 0.4, 0.06, T(sp + V((0, -0.03, 0))) @ rot("X", 90), segs=12)
    for s in (-1, 1):  # platines : plateau, disque, bras de lecture
        disc(metal, (s * 1.6, -0.6, 3.06), (0, 0, 1), 0.8, 0.12, 20)
        disc(dark, (s * 1.6, -0.6, 3.14), (0, 0, 1), 0.7, 0.04, 20)
        disc(cyan, (s * 1.6, -0.6, 3.17), (0, 0, 1), 0.22, 0.04, 12)
        rod(metal, (s * 2.35, -0.05, 3.2), (s * 1.95, -0.75, 3.2), 0.04, 0.04)
    box(metal, (0, -0.6, 3.08), (1.0, 1.2, 0.16))  # table de mixage, boutons
    for x in (-0.3, 0, 0.3):
        rod(dark, (x, -0.8, 3.16), (x, -0.8, 3.26), 0.08, 0.07)
        box(dark, (x, -0.22, 3.18), (0.06, 0.3, 0.04))
    # Robot derrière la cabine.
    box(metal, (0, 1.2, 4.0), (2.0, 1.2, 2.2))
    disc(cyan, (0, 0.58, 4.3), (0, -1, 0), 0.32, 0.05, 12)
    box(dark, (0, 0.6, 3.5), (1.4, 0.06, 0.12))  # grille de ventilation
    box(dark, (0, 0.6, 3.25), (1.4, 0.06, 0.12))
    rod(dark, (0, 1.2, 5.1), (0, 1.2, 5.4), 0.25, 0.25)
    box(metal, (0, 1.1, 5.95), (1.5, 1.2, 1.1))  # tête
    box(mag, (0, 0.48, 6.0), (1.2, 0.1, 0.35))  # visière
    rod(dark, (0, 1.1, 6.5), (0, 1.1, 7.1), 0.05, 0.05)
    ball(mag, (0, 1.1, 7.15), 0.13)
    band(dark, 0.88, 0.85, 0.18, T((0, 1.1, 5.95)) @ rot("X", 90), segs=12, arc=0.5)  # arceau du casque
    for s in (-1, 1):
        ball(dark, (s * 0.85, 1.1, 5.95), (0.22, 0.38, 0.42), segs=10)
        ball(arms, (s * 1.12, 1.2, 4.75), 0.3)  # épaule
        limb(arms, (s * 1.15, 1.2, 4.7), (s * 1.65, 0.4, 3.9), (s * 1.55, -0.45, 3.35), r0=0.2, r1=0.16)
        ball(dark, (s * 1.55, -0.55, 3.3), 0.24)


def drone(p):
    shell, dark, cyan = p("White", (0.03, 1300)), p("Dark"), p("Cyan")
    hub = V((0, 0, 1.25))
    ball(shell, hub, (0.9, 0.9, 0.4))  # coque : corps, batterie, bras d'une seule pièce
    box(shell, hub + V((0, 0.15, 0.3)), (0.8, 1.0, 0.3))
    box(cyan, hub + V((0, -0.55, 0.32)), (0.5, 0.25, 0.06))  # voyant
    for k in range(4):
        a = math.radians(45 + 90 * k)
        d = V((math.cos(a), math.sin(a), 0))
        tip = hub + d * 1.7
        rod(shell, hub + d * 0.6, tip, 0.13, 0.1)
        ball(shell, tip, (0.2, 0.2, 0.14))
        rod(dark, tip, tip + V((0, 0, 0.25)), 0.17, 0.17, 12)  # moteur
        rod(dark, tip + V((0, 0, 0.25)), tip + V((0, 0, 0.36)), 0.05, 0.05)
        band(cyan, 0.75, 0.75, 0.08, T(tip + V((0, 0, 0.3))), segs=16)  # garde lumineuse
        box(dark, tip + V((0, 0, 0.32)), (1.2, 0.14, 0.03), turn=rot("Z", 45 + 90 * k + 20) @ rot("X", 12))  # hélice
    rod(dark, (0, -0.3, 0.95), (0, -0.3, 1.1), 0.12, 0.12)  # nacelle de la caméra
    ball(dark, (0, -0.3, 0.7), 0.35)
    disc(cyan, (0, -0.64, 0.7), (0, -1, 0), 0.15, 0.04, 12)
    for s in (-1, 1):  # train d'atterrissage
        rod(dark, (s * 0.45, 0, 1.0), (s * 0.6, 0, 0.08), 0.05, 0.05)
        rod(dark, (s * 0.6, -0.6, 0.05), (s * 0.6, 0.6, 0.05), 0.05, 0.05)


# --- Gladiateur --------------------------------------------------------------------------------------------------------
def statue(p):
    m, arms, base = p("Marble", (0.04, 2400)), p("Marble"), p("Plinth")
    box(base, (0, 0, 0.15), (3.4, 3.4, 0.3))  # socle mouluré
    box(base, (0, 0, 0.36), (3.1, 3.1, 0.12))
    box(base, (0, 0, 1.4), (2.8, 2.8, 2.0))
    box(base, (0, 0, 2.45), (3.0, 3.0, 0.1))
    box(base, (0, 0, 2.6), (3.2, 3.2, 0.25))
    z = 2.72  # dessus du socle
    for s, knee, ankle in ((1, (0.6, -0.3, 1.6), (0.65, 0, 0.25)), (-1, (-0.7, 0.3, 1.6), (-0.85, 0.4, 0.25))):
        limb(m, V((s * 0.45, 0, z + 3.0)), V(knee) + V((0, 0, z)), V(ankle) + V((0, 0, z)), r0=0.4, r1=0.24)
        ball(m, (V(knee) + V(ankle)) / 2 + V((0, 0.12, z + 0.2)), (0.3, 0.32, 0.5))  # mollet
        ball(m, (V((s * 0.45, 0, 3.0)) + V(knee)) / 2 + V((0, -0.05, z)), (0.42, 0.42, 0.7))  # cuisse
        ball(m, V(ankle) + V((0, -0.2, z - 0.07)), (0.28, 0.5, 0.18))  # pied
        for t in (0.25, 0.6):  # lanières des sandales
            band(m, 0.27, 0.27, 0.06, T(V(ankle) + V((0, 0, z + t))), segs=12)
    lathe(m, [(z + 2.4, 0), (z + 2.4, 0.85), (z + 2.6, 0.88), (z + 3.3, 0.75), (z + 3.3, 0)], segs=16)  # pagne
    ball(m, (0, 0, z + 4.2), (0.95, 0.6, 1.15))  # torse
    for s in (-1, 1):
        ball(m, (s * 0.42, -0.33, z + 4.65), (0.42, 0.28, 0.3))  # pectoraux
        ball(m, (s * 0.98, 0, z + 4.9), 0.36)  # épaules
    ball(m, (0, -0.33, z + 3.85), (0.45, 0.3, 0.5))  # ventre
    band(m, 0.88, 0.6, 0.22, T((0, 0, z + 3.35)), sides=4)  # ceinture
    rod(m, (0, 0, z + 5.2), (0, 0, z + 5.65), 0.3, 0.28)
    # Tête casquée : visage (nez, menton), calotte, bord, crête de la nuque au front.
    hz = z + 6.1
    ball(m, (0, -0.05, hz - 0.05), 0.5)
    ball(m, (0, -0.5, hz - 0.08), (0.08, 0.1, 0.13))
    ball(m, (0, -0.38, hz - 0.42), (0.2, 0.15, 0.13))
    ball(m, (0, 0, hz + 0.05), (0.58, 0.6, 0.58))
    disc(m, (0, 0, hz - 0.2), (0, 0, 1), 0.8, 0.1, 16)
    for t in range(-60, 61, 20):
        tr = math.radians(t)
        box(m, (0, 0.62 * math.sin(tr), hz + 0.05 + 0.62 * math.cos(tr)), (0.14, 0.34, 0.42), turn=rot("X", -t))
    # Bras droit levé, glaive vers le ciel (lame, garde, poignée, pommeau : pièces taillées, arêtes vives).
    hand = V((-1.6, -0.3, z + 7.0))
    limb(m, (-0.95, 0, z + 4.9), (-1.5, -0.2, z + 5.8), hand, r0=0.3, r1=0.22)
    ball(m, hand, (0.24, 0.26, 0.3))  # poing
    d = V((0, -0.15, 1)).normalized()
    rod(arms, hand - d * 0.35, hand + d * 0.3, 0.07, 0.07)
    ball(arms, hand - d * 0.42, 0.12)
    box(arms, hand + d * 0.35, (0.7, 0.15, 0.12))
    slab(arms, [(-0.15, 0), (0.15, 0), (0.12, 1.75), (0, 2.2), (-0.12, 1.75)], 0.06,
         along(hand + d * 0.4, hand + d * 2.6) @ T((0, 0, -1.1)))
    # Bras gauche avancé, bouclier rond : disque, cerclage, umbo.
    limb(m, (0.95, 0, z + 4.9), (1.25, -0.6, z + 4.1), (0.9, -1.15, z + 4.3), r0=0.3, r1=0.22)
    shield = V((0.9, -1.4, z + 4.3))
    n = V((0.2, -1, 0)).normalized()
    disc(arms, shield, n, 1.1, 0.15, 24)
    ring = n.to_track_quat("Z", "Y").to_matrix().to_4x4()
    band(arms, 1.08, 1.08, 0.12, T(shield + n * 0.06) @ ring, segs=24)
    ball(arms, shield + n * 0.12, (0.28, 0.28, 0.28))


def eagle_standard(p):
    gold, wood, red, bird = p("Gold"), p("Wood"), p("Red"), p("Gold", (0.028, 1400))
    rod(wood, (0, 0, 0), (0, 0, 8.6), 0.14, 0.12)
    rod(gold, (0, 0, 0), (0, 0, 0.4), 0.2, 0.18, 12)  # sabot de la hampe
    for zz in (3.3, 4.0):  # médaillons
        disc(gold, (0, -0.16, zz), (0, -1, 0), 0.38, 0.1, 16)
        ball(gold, (0, -0.22, zz), (0.16, 0.06, 0.16))
    rod(gold, (-1.35, 0, 6.6), (1.35, 0, 6.6), 0.07, 0.07)  # traverse
    for s in (-1, 1):
        ball(gold, (s * 1.38, 0, 6.6), 0.12)
    cloth(red, 2.4, 1.85, 0.08, T((0, -0.06, 6.55)))  # étendard qui pend en plis
    for i in range(9):  # franges
        x = -1.1 + 2.2 * i / 8
        rod(gold, (x, -0.06, 4.75), (x, -0.06, 4.5), 0.05, 0.02)
    band(gold, 0.45, 0.45, 0.14, T((0, 0, 8.2)) @ rot("X", 90), segs=20)  # couronne
    # L'aigle, ailes déployées vers le haut : une seule pièce fondue.
    rod(bird, (0, 0, 8.6), (0, 0, 9.0), 0.18, 0.25)
    ball(bird, (0, 0, 9.5), (0.38, 0.45, 0.6), turn=rot("X", -10))
    ball(bird, (0, -0.32, 10.15), (0.25, 0.3, 0.25))
    bmesh.ops.create_cone(bird, cap_ends=True, segments=8, radius1=0.1, radius2=0.02, depth=0.35,
                          matrix=along((0, -0.5, 10.1), (0, -0.8, 9.95)))  # bec
    for s in (-1, 1):
        ball(bird, (s * 0.2, -0.2, 8.95), (0.12, 0.25, 0.1))  # serres
    feather(bird, (0, 0.35, 9.1), (0, 0.6, 8.6), 0.6, 0.1, (1, 0, 0))  # queue
    for s in (-1, 1):  # ailes : cinq pennes serrées qui se chevauchent, face vers l'avant
        sh = V((s * 0.3, 0.05, 9.75))
        for deg, length in ((12, 1.5), (28, 1.9), (44, 2.1), (60, 2.0), (76, 1.7)):
            a = math.radians(deg)
            d = V((s * math.cos(a), 0.08, math.sin(a)))
            feather(bird, sh, sh + d * length, 0.5, 0.1, (-s * math.sin(a), 0, math.cos(a)))


# Glaive : demi-largeur, demi-épaisseur et profondeur de la gorge le long de la lame (0 = garde, 1 = pointe).
GLADIUS_W = [(0, 0.13), (0.15, 0.125), (0.5, 0.115), (0.68, 0.12), (0.78, 0.105), (0.9, 0.055), (1, 0.02)]
GLADIUS_T = [(0, 0.032), (0.7, 0.026), (1, 0.012)]
GLADIUS_F = [(0, 0.55), (0.6, 0.5), (0.8, 0), (1, 0)]


def sword(p):
    """Glaive tombé à plat dans le sable : lame d'acier à gorge centrale, garde et pommeau de bronze, poignée à quatre
    crans. La pointe et un tranchant sont pris dans de petites congères. 2,3 studs de long, 0,16 de haut."""
    rng = random.Random(3)
    steel, bronze, hilt, sand = p("Steel"), p("Bronze"), p("Hilt"), p("Sand")
    m = T((0, 0, 0.035)) @ rot("Y", 2) @ rot("X", 6)  # pointe plantée dans le sable, un tranchant un peu relevé
    length = 1.55
    rings = []
    for i in range(16):
        s = i / 16
        w, t, f = lerp(GLADIUS_W, s), lerp(GLADIUS_T, s), lerp(GLADIUS_F, s)
        sec = [(1, 0), (0.6, 0.75), (0.3, 1), (0.12, 1 - f), (-0.12, 1 - f), (-0.3, 1), (-0.6, 0.75)]
        rings.append([(length * s, w * u, t * v) for u, v in sec + [(-u, -v) for u, v in sec]])
    rings.append([(length, 0, 0)])
    loft(steel, rings, m)
    box(bronze, (-0.012, 0, 0), (0.024, 0.3, 0.085), m)  # plaque de garde
    ball(bronze, (-0.075, 0, 0), (0.06, 0.2, 0.07), m, segs=20, rings=10)  # garde
    grip = []
    for i in range(25):
        k = 1 + 0.12 * (0.5 + 0.5 * math.cos(2 * math.pi * 4 * i / 24))
        grip.append([(-0.13 - 0.4 * i / 24, 0.05 * k * math.cos(a), 0.046 * k * math.sin(a))
                     for a in (2 * math.pi * j / 12 for j in range(12))])
    loft(hilt, grip, m)
    for x in (-0.13, -0.53):  # bagues
        band(bronze, 0.054, 0.058, 0.03, m @ T((x, 0, 0)) @ rot("Y", 90), segs=16, sides=6)
    ball(bronze, (-0.63, 0, 0), (0.1, 0.13, 0.1), m, segs=16, rings=10)  # pommeau
    ball(bronze, (-0.735, 0, 0), 0.03, m, segs=8, rings=6)  # rivet
    heap(sand, rng, (1.45, 0), 0.38, 0.26, 0.06, 10)  # congère sur la pointe
    heap(sand, rng, (0.55, -0.2), 0.65, 0.13, 0.045, -4)  # sable repoussé contre le tranchant
    heap(sand, rng, (-0.5, -0.16), 0.3, 0.12, 0.04, -15)


def impact(p):
    """Impact de balle dans le mur de marbre (z = 0 = la face du mur) : cratère de pierre broyée au cœur noirci,
    éclats soulevés, fissures qui rayonnent. 4 studs de large, dépasse du mur de 0,1 stud."""
    rng = random.Random(135)
    rubble, soot, chips = p("Rubble"), p("Soot"), p("Marble")
    dish(rubble, [(0, 0.012), (0.3, 0.018), (0.5, 0.05), (0.68, 0.085), (0.82, 0.07), (0.95, 0.025), (1.05, 0),
                  (1.15, -0.1)], rng, 1.0, segs=28, wob=0.18, grain=0.012, freq=6)
    dish(soot, [(0, 0.03), (0.6, 0.032), (0.9, 0.022), (1.0, 0.005), (1.1, -0.05)], rng, 0.42, segs=20, wob=0.25)
    for k in range(7):  # éclats de marbre soulevés sur le bord
        a = 2 * math.pi * (k + rng.uniform(-0.3, 0.3)) / 7
        d = rng.uniform(0.72, 0.98)
        pebble(chips, (d * math.cos(a), d * math.sin(a), 0.045), (rng.uniform(0.06, 0.1), rng.uniform(0.04, 0.07), 0.03),
               rng, turn=rot("Z", math.degrees(a)) @ rot("Y", rng.uniform(-25, 25)), bumps=0.35, segs=8)
    for k in range(6):  # fissures, dont la moitié se ramifie
        a = 2 * math.pi * (k + rng.uniform(-0.25, 0.25)) / 6
        path = zigzag(rng, (0.85 * math.cos(a), 0.85 * math.sin(a)), a, rng.uniform(0.7, 1.3))
        crack(soot, path, 0.05, 0.008, 0.01)
        if k % 2 == 0:
            crack(soot, zigzag(rng, path[3], a + rng.choice((-0.6, 0.6)), 0.4, steps=4), 0.025, 0.006, 0.01)


# --- Inferno -----------------------------------------------------------------------------------------------------------
def link(bm, z: float, a: float, b: float, sec: float, turned: bool):
    band(bm, a, b, sec, T((0, 0, z)) @ rot("Z", 90 if turned else 0) @ rot("X", 90), segs=18)


def chain(p):
    iron = p("Iron")
    a, b, sec = 0.9, 1.5, 0.38
    for i in range(7):  # maillons ronds alternés, accrochés de haut en bas
        link(iron, b + sec / 2 + i * (2 * b - 2 * sec), a, b, sec, i % 2 == 1)


def cage(p):
    iron, bone, dark = p("Iron"), p("Bone", (0.022, 1200)), p("Dark")
    R, H = 1.5, 3.4
    disc(iron, (0, 0, 0.15), (0, 0, 1), R + 0.1, 0.3, 20)
    for k in range(10):  # barreaux
        a = 2 * math.pi * k / 10
        rod(iron, (R * math.cos(a), R * math.sin(a), 0.3), (R * math.cos(a), R * math.sin(a), H), 0.07, 0.07)
    band(iron, R, R, 0.16, T((0, 0, H)), segs=20, sides=4)
    band(iron, R, R, 0.12, T((0, 0, 1.8)), segs=20, sides=4)
    lathe(iron, [(H - 0.05, 0), (H - 0.05, R), (H + 0.6, R * 0.8), (H + 1.0, R * 0.48), (H + 1.2, 0.25),
                 (H + 1.32, 0)], segs=20)  # dôme
    for i, zz in enumerate((H + 1.7, H + 2.45, H + 3.2)):  # chaîne de suspension
        link(iron, zz, 0.28, 0.45, 0.1, i % 2 == 1)
    # Squelette assis contre les barreaux du fond, qui regarde vers -Y : une seule pièce d'os.
    ball(bone, (0, 0.5, 0.6), (0.4, 0.3, 0.2))  # bassin
    for i in range(6):  # colonne vertébrale
        ball(bone, (0, 0.62 + 0.025 * i, 0.75 + 0.22 * i), (0.09, 0.09, 0.08))
    rod(bone, (0, 0.6, 0.7), (0, 0.75, 1.95), 0.05, 0.05)
    for zz, w in ((1.25, 0.36), (1.48, 0.42), (1.71, 0.44)):  # côtes
        band(bone, w, w * 0.65, 0.07, T((0, 0.55, zz)), segs=14)
    rod(bone, (0, 0.18, 1.3), (0, 0.17, 1.8), 0.05, 0.06)  # sternum
    ball(bone, (0, 0.55, 2.35), (0.36, 0.4, 0.38), turn=rot("X", 15))  # crâne
    ball(bone, (0, 0.3, 2.06), (0.24, 0.2, 0.12))  # mâchoire
    for s in (-1, 1):
        ball(dark, (s * 0.14, 0.2, 2.38), 0.1)  # orbites
        ball(bone, (s * 0.2, 0.42, 1.95), (0.3, 0.08, 0.06))  # clavicules
        limb(bone, (s * 0.2, 0.4, 0.6), (s * 0.35, -0.4, 1.2), (s * 0.35, -0.7, 0.35), r0=0.08, r1=0.07)
        ball(bone, (s * 0.35, -0.8, 0.33), (0.1, 0.18, 0.06))  # pied
        limb(bone, (s * 0.45, 0.65, 1.85), (s * 0.9, 0.1, 1.6), (s * 1.05, -1.0, 2.0), r0=0.07, r1=0.06)
        for f in (-0.06, 0, 0.06):  # doigts accrochés aux barreaux
            rod(bone, (s * 1.05, -1.0, 2.0), (s * (1.08 + f), -1.2, 2.08 + f), 0.025, 0.02)


def gargoyle(p):
    stone, base, eye = p("Gargoyle", (0.035, 2700, 0.05, 0.3)), p("Gargoyle"), p("Eye")
    box(base, (0, 0, 0.15), (2.8, 2.8, 0.3))  # socle mouluré
    box(base, (0, 0, 0.8), (2.5, 2.5, 1.0))
    box(base, (0, 0, 1.4), (2.7, 2.7, 0.2))
    ball(stone, (0, 0.05, 3.0), (0.75, 0.6, 0.9), turn=rot("X", 25))  # torse penché en avant
    ball(stone, (0, -0.3, 3.3), (0.6, 0.4, 0.5), turn=rot("X", 25))  # poitrail
    for i in range(5):  # échine en bosses
        ball(stone, (0, 0.45 + 0.05 * i, 3.75 - 0.35 * i), (0.14, 0.18, 0.16))
    ball(stone, (0, -0.55, 3.9), (0.45, 0.5, 0.42))  # tête
    ball(stone, (0, -0.95, 3.78), (0.28, 0.3, 0.2))  # museau
    ball(stone, (0, -0.85, 4.1), (0.36, 0.14, 0.09))  # arcades sourcilières
    for s in (-1, 1):
        ball(eye, (s * 0.18, -0.95, 4.02), 0.09)
        rod(stone, (s * 0.12, -1.1, 3.72), (s * 0.13, -1.12, 3.52), 0.045, 0.01, 6)  # crocs
        tine(stone, (s * 0.38, -0.55, 4.05), (s * 0.6, -0.5, 4.2), (s * 0.72, -0.45, 4.38), r0=0.09, r1=0.02)  # oreilles
        limb(stone, (s * 0.25, -0.55, 4.2), (s * 0.45, -0.25, 4.55), (s * 0.5, 0.2, 4.6), r0=0.12, r1=0.04)  # cornes
        ball(stone, (s * 0.55, 0.35, 2.2), (0.45, 0.7, 0.55))  # cuisses repliées
        limb(stone, (s * 0.6, 0.0, 2.0), (s * 0.55, -0.5, 1.6), r0=0.2, r1=0.17)
        ball(stone, (s * 0.55, -0.7, 1.6), (0.25, 0.35, 0.12))  # pied
        limb(stone, (s * 0.6, -0.2, 3.35), (s * 0.85, -0.5, 2.4), (s * 0.55, -1.05, 1.65), r0=0.2, r1=0.14)
        for dx in (-0.12, 0, 0.12):  # griffes sur le bord du socle
            tine(stone, (s * 0.55 + dx, -1.15, 1.58), (s * 0.55 + dx, -1.4, 1.42), (s * 0.55 + dx, -1.45, 1.25),
                 r0=0.06, r1=0.02)
        sh = V((s * 0.5, 0.4, 3.6))  # ailes repliées dans le dos
        for d, length in (((0.4, 0.6, 0.9), 1.8), ((0.6, 0.7, 0.5), 1.6), ((0.7, 0.8, 0.1), 1.3)):
            dv = V((s * d[0], d[1], d[2])).normalized()
            feather(stone, sh, sh + dv * length, 0.7, 0.12, (0, 0, 1))
        limb(stone, sh, sh + V((s * 0.4, 0.6, 0.9)) * 1.0, r0=0.1, r1=0.06)  # os de l'aile
    limb(stone, (0, 0.6, 2.0), (0.5, 1.2, 1.6), (1.0, 1.1, 1.55), r0=0.15, r1=0.06)  # queue
    bmesh.ops.create_cone(stone, cap_ends=True, segments=8, radius1=0.12, radius2=0.01, depth=0.3,
                          matrix=along((1.0, 1.1, 1.55), (1.25, 1.0, 1.55)))  # pointe de la queue


THEMES = {
    "Sport": [("Trophy", trophy), ("Blimp", blimp), ("TVCamera", tv_camera)],
    "Forest": [("RuneStone", rune_stone), ("Lantern", lantern), ("SpiritStag", spirit_stag), ("Log", log),
               ("Pebbles", pebbles)],
    "Neon": [("DJRobot", dj_robot), ("Drone", drone)],
    "Gladiator": [("Statue", statue), ("EagleStandard", eagle_standard), ("Sword", sword), ("Impact", impact)],
    "Inferno": [("Chain", chain), ("Cage", cage), ("Gargoyle", gargoyle)],
}


# --- Export ------------------------------------------------------------------------------------------------------------
def bounds(bms):
    pts = [v.co for bm in bms for v in bm.verts]
    return [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]


def build(theme: str):
    """p(couleur) : pièces dures ; p(couleur, (voxel, triangles[, bosses, grain])) : pièces fondues ensemble."""
    objs, cursor = [], 0.0
    for name, builder in THEMES[theme]:
        hard, soft = {}, {}
        builder(lambda color, fuse=None: hard.setdefault(color, bmesh.new()) if fuse is None
                else soft.setdefault((color, fuse), bmesh.new()))
        for bm in hard.values():
            relief.mark(bm)
        for (color, fuse), bm in soft.items():
            relief.join(hard.setdefault(color, bmesh.new()), relief.fuse(bm, *fuse))
        if name in BURIED:
            for bm in hard.values():
                ground(bm)
        hard = {c: bm for c, bm in hard.items() if bm.verts}
        lo, hi = bounds(hard.values())
        # posé à z = 0 (les détails enfoncés gardent leur hauteur), côte à côte sur X avec 4 studs d'écart
        shift = V((cursor - lo[0], 0, 0 if name in BURIED else -lo[2]))
        cursor += hi[0] - lo[0] + 4
        count = {}
        for color, bm in sorted(hard.items()):
            bmesh.ops.translate(bm, vec=shift, verts=bm.verts)
            bevel = BEVEL.get(name + color, BEVEL.get(name, 0.06))
            obj = relief.finish(f"{theme}_{name}{color}", bm, *(bevel if isinstance(bevel, tuple) else (bevel,)))
            mat = bpy.data.materials.new(obj.name)
            mat.diffuse_color = srgb(COLORS[color])
            obj.data.materials.append(mat)
            objs.append(obj)
            count[color] = relief.tris(obj)
        size = [round(b - a, 1) for a, b in zip(lo, hi)]
        tris = sum(count.values())
        print(f"{theme}_{name} taille {size} triangles {tris} {count}")
        assert tris <= 4000, f"{theme}_{name} : trop de triangles ({tris})"
    return objs


def preview(objs, path: str):
    scene = bpy.context.scene
    cam = scene.camera
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        cam.data.type = "ORTHO"
        scene.collection.objects.link(cam)
        scene.camera = cam
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.display.shading.color_type = "MATERIAL"
        scene.display.shading.light = "STUDIO"
        scene.display.shading.show_backface_culling = True  # comme Roblox
        scene.render.resolution_x, scene.render.resolution_y = 1000, 700
    for o in bpy.data.objects:
        o.hide_render = o.type == "MESH" and o not in objs
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = V([min(p[i] for p in pts) for i in range(3)])
    hi = V([max(p[i] for p in pts) for i in range(3)])
    c = (lo + hi) / 2
    a, e = math.radians(25), math.radians(12)
    cam.location = c + V((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * 80
    cam.rotation_euler = (math.radians(90) - e, 0, a)
    cam.data.ortho_scale = max(hi.x - lo.x, (hi.z - lo.z) * 1.43) * 1.1 + 1
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for theme in THEMES:
        if "--only" in argv and theme != argv[argv.index("--only") + 1]:
            continue
        objs = build(theme)
        relief.export(objs, os.path.join(HERE, f"objets_{theme}.fbx"))
        if "--preview" in argv:
            preview(objs, argv[argv.index("--preview") + 1].replace(".png", f"_{theme}.png"))


main()
