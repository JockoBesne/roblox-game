# Objets de décor des cinq arènes (issue #103), à poser autour du terrain, jamais dessus.
#   Sport      : coupe géante sur socle, dirigeable publicitaire, caméra TV sur trépied.
#   Forest     : pierre à runes lumineuses, lanterne sur poteau, cerf-esprit (translucide dans Studio).
#   Neon       : robot DJ derrière ses platines, drone caméra.
#   Gladiator  : statue de gladiateur en marbre, enseigne romaine à l'aigle d'or.
#   Inferno    : chaîne géante, cage pendue avec son squelette, gargouille aux yeux de braise.
# Génère blender/objets_<Theme>.fbx : un maillage par objet et par couleur, <Theme>_<Objet><Couleur>
# (on n'importe dans une copie d'arène que le fichier de son thème). Les objets sont rangés côte à côte sur X.
# Couleurs « Glow », « Rune », « Cyan », « Magenta », « Eye » : à passer en matière Neon dans Studio ; « Spirit » et
# « Antler » : Transparency 0,4 environ. Décor : ancré, CanCollide, CanTouch et CanQuery désactivés.
# Relancer : blender -b -P blender/objets.py            (aperçus en plus : ... -- --preview chemin.png)
# Ensuite dans Studio : File › Import 3D de blender/objets_<Theme>.fbx.
# Repère Blender : l'avant regarde -Y, +Z = haut, 1 unité = 1 stud, le bas de chaque objet à z = 0.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
I = Matrix.Identity(4)
T = Matrix.Translation
V = Vector

COLORS = {
    "Gold": "E8B62E", "Dark": "24262E", "Grey": "8A8F99", "Red": "C8202E", "White": "F2F2F2", "Lens": "3FA7D6",
    "Stone": "7C7F74", "Rune": "4DFFD2", "Moss": "4E8B3A", "Wood": "6B4A2B", "Iron": "3A3533", "Glow": "FFC857",
    "Spirit": "9EF5E6", "Antler": "E8FFFB", "Metal": "B8C2DA", "Cyan": "00F0FF", "Magenta": "FF2BD6",
    "Marble": "E8E0CC", "Plinth": "BFB49C", "Bone": "EDE3C8", "Gargoyle": "5A5560", "Eye": "FF6A1A",
}
PARTS: dict = {}  # (thème, objet, couleur) → bmesh


def rot(axis: str, deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 4, axis)


def srgb(hexa: str):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(hexa[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


# --- Formes de base (les mêmes que cesar.py) --------------------------------------------------------------------------
def ball(bm, c, r, m=I, turn=I, segs: int = 8, rings: int = 6):
    r = (r, r, r) if isinstance(r, (int, float)) else r
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1,
                              matrix=m @ T(c) @ turn @ Matrix.Diagonal((*r, 1)))


def box(bm, c, size, m=I, turn=I):
    bmesh.ops.create_cube(bm, size=1, matrix=m @ T(c) @ turn @ Matrix.Diagonal((*size, 1)))


def along(p0, p1) -> Matrix:
    """Repère dont +Z va de p0 vers p1 (Y vers le haut autant que possible), centré au milieu."""
    p0, p1 = V(p0), V(p1)
    return T((p0 + p1) / 2) @ (p1 - p0).to_track_quat("Z", "Y").to_matrix().to_4x4()


def rod(bm, p0, p1, r0: float, r1: float, segs: int = 6):
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r0, radius2=r1,
                          depth=(V(p1) - V(p0)).length, matrix=along(p0, p1))


def limb(bm, *pts, r0: float, r1: float, segs: int = 6):
    """Membre arrondi passant par pts, du rayon r0 au rayon r1, avec une boule à chaque articulation."""
    n = len(pts) - 1
    rs = [r0 + (r1 - r0) * i / n for i in range(n + 1)]
    for i in range(n):
        rod(bm, pts[i], pts[i + 1], rs[i], rs[i + 1], segs)
    for p, r in zip(pts, rs):
        ball(bm, p, r, segs=segs, rings=4)


def disc(bm, c, normal, r: float, depth: float, segs: int = 12):
    c, n = V(c), V(normal).normalized()
    rod(bm, c - n * depth / 2, c + n * depth / 2, r, r, segs)


def lathe(bm, profile, m=I, segs: int = 12):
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


def band(bm, a: float, b: float, sec: float, m=I, segs: int = 12):
    """Anneau ovale (demi-axes a sur X, b sur Y) de section carrée sec : maillon, cerceau, anse."""
    rings = []
    for k in range(segs):
        t = 2 * math.pi * k / segs
        c = V((a * math.cos(t), b * math.sin(t), 0))
        n = V((b * math.cos(t), a * math.sin(t), 0)).normalized()
        rings.append([bm.verts.new(m @ (c + n * dr + V((0, 0, dz))))
                      for dr, dz in ((-sec / 2, -sec / 2), (sec / 2, -sec / 2), (sec / 2, sec / 2), (-sec / 2, sec / 2))])
    for k in range(segs):
        r0, r1 = rings[k], rings[(k + 1) % segs]
        for j in range(4):
            bm.faces.new((r0[j], r1[j], r1[(j + 1) % 4], r0[(j + 1) % 4]))


def feather(bm, p0, p1, width: float, thick: float, side):
    """Plume ou pan d'aile : plaque de p0 à p1, large de width dans la direction side, fine ailleurs."""
    p0, p1 = V(p0), V(p1)
    z = (p1 - p0).normalized()
    x = (V(side) - z * V(side).dot(z)).normalized()
    frame = Matrix((x, z.cross(x), z)).transposed().to_4x4()
    box(bm, (p0 + p1) / 2, (width, thick, (p1 - p0).length), turn=frame)


# --- Sport -------------------------------------------------------------------------------------------------------------
def trophy(p):
    dark, gold = p("Dark"), p("Gold")
    box(dark, (0, 0, 0.8), (3, 3, 1.6))
    box(dark, (0, 0, 1.7), (2.4, 2.4, 0.2))
    box(gold, (0, -1.52, 0.8), (1.6, 0.1, 0.6))  # plaque
    # Coupe : pied, tige, bol ouvert (bord épais, fond creux).
    lathe(gold, [(1.8, 0), (1.8, 1.1), (2.1, 1.0), (2.3, 0.45), (3.3, 0.3), (3.6, 0.6), (3.9, 1.2), (4.9, 1.7),
                 (5.9, 1.95), (6.1, 2.0), (6.1, 1.8), (5.4, 0)], segs=16)
    for s in (-1, 1):  # anses
        band(gold, 0.75, 0.9, 0.28, T((s * 2.0, 0, 4.9)) @ rot("X", 90))


def blimp(p):
    white, red, dark = p("White"), p("Red"), p("Dark")
    L, R, ZC = 11.0, 3.6, 4.6
    r = lambda z: R * math.sqrt(max(0.0, 1 - (z / L) ** 2))  # noqa: E731
    axis = T((0, 0, ZC)) @ rot("Y", 90)  # l'axe du ballon est X, nez vers +X
    lathe(white, [(-L, 0)] + [(z, r(z)) for z in (-10.4, -8.8, -6, -2.5, 2.5, 6, 8.8, 10.4)] + [(L, 0)], axis)
    lathe(red, [(-1.5, 0), (-1.5, R + 0.08), (1.5, R + 0.08), (1.5, 0)], axis)  # bande publicitaire
    lathe(red, [(10.0, 0), (10.0, r(10.0) + 0.06), (L + 0.08, 0)], axis)  # nez
    rt = r(-9.6)
    for s in (-1, 1):  # empennage en croix
        box(red, (-9.6, 0, ZC + s * (rt + 0.7)), (2.6, 0.18, 1.8))
        box(red, (-9.6, s * (rt + 0.7), ZC), (2.6, 1.8, 0.18))
    box(dark, (0.6, 0, 0.55), (3.4, 1.4, 0.9))  # nacelle
    for x in (-0.6, 1.8):
        rod(dark, (x, 0, 0.9), (x, 0, 1.3), 0.12, 0.12, 4)


def tv_camera(p):
    dark, grey, red, lens = p("Dark"), p("Grey"), p("Red"), p("Lens")
    for k in range(3):  # trépied
        a = 2 * math.pi * k / 3 + math.pi / 2
        rod(grey, (0, 0, 3.7), (1.3 * math.cos(a), 1.3 * math.sin(a), 0), 0.1, 0.08)
    rod(grey, (0, 0, 3.5), (0, 0, 4.05), 0.16, 0.16)
    box(dark, (0, 0.2, 4.55), (1.0, 2.0, 1.1))  # boîtier, objectif vers -Y
    rod(dark, (0, -0.8, 4.55), (0, -1.5, 4.55), 0.4, 0.48, 10)
    disc(lens, (0, -1.52, 4.55), (0, -1, 0), 0.4, 0.05, 10)
    box(grey, (0.65, 0.6, 4.8), (0.3, 0.8, 0.5))  # viseur
    box(red, (0, 0.5, 5.15), (0.3, 0.3, 0.12))  # voyant « à l'antenne »
    rod(grey, (0, 1.2, 4.4), (0, 2.3, 4.0), 0.06, 0.06, 4)  # manche


# --- Forêt -------------------------------------------------------------------------------------------------------------
RUNES = [  # traits de chaque rune (u, v) dans le plan de la face avant
    [((0, -0.4), (0, 0.4)), ((0, 0.4), (0.35, 0.15)), ((0, 0.1), (0.35, -0.15))],
    [((0, -0.4), (0, 0.4)), ((0, 0.1), (-0.35, 0.4)), ((0, 0.1), (0.35, 0.4))],
    [((0, -0.4), (0.3, 0)), ((0.3, 0), (0, 0.4)), ((0, 0.4), (-0.3, 0)), ((-0.3, 0), (0, -0.4))],
]


def rune_stone(p):
    stone, rune, moss = p("Stone"), p("Rune"), p("Moss")
    r0, r1, h = 1.5, 1.0, 6.0
    bmesh.ops.create_cone(stone, cap_ends=True, segments=6, radius1=r0, radius2=r1, depth=h, matrix=T((0, 0, h / 2)))
    ball(stone, (0, 0, h), (r1, r1, 0.6), segs=6, rings=4)  # sommet arrondi
    # Une face de l'hexagone regarde -Y ; elle penche un peu vers l'arrière en montant.
    lean = math.degrees(math.atan((r0 - r1) * math.cos(math.pi / 6) / h))
    k = 1.5  # taille des runes
    for glyph, z in zip(RUNES, (4.7, 3.2, 1.7)):
        face_y = -(r0 + (r1 - r0) * z / h) * math.cos(math.pi / 6)
        for (u0, v0), (u1, v1) in glyph:
            length = k * math.hypot(u1 - u0, v1 - v0)
            angle = math.degrees(math.atan2(v1 - v0, u1 - u0))
            box(rune, (k * (u0 + u1) / 2, face_y, z + k * (v0 + v1) / 2), (length + 0.18, 0.2, 0.18),
                turn=rot("X", -lean) @ rot("Y", -angle))
    ball(moss, (0.3, 0.1, h + 0.25), (0.9, 0.8, 0.35), segs=8, rings=4)
    ball(moss, (0.9, -0.4, 0.2), (0.9, 0.8, 0.5), segs=8, rings=4)


def lantern(p):
    wood, iron, glow = p("Wood"), p("Iron"), p("Glow")
    rod(wood, (0, 0, 0), (0, 0, 6.8), 0.3, 0.24)
    rod(wood, (0, 0.1, 6.3), (0, -2.1, 6.3), 0.15, 0.12)
    rod(wood, (0, 0, 5.2), (0, -1.2, 6.3), 0.1, 0.1)
    rod(iron, (0, -1.8, 6.2), (0, -1.8, 5.45), 0.05, 0.05, 4)
    c = V((0, -1.8, 4.6))
    rod(glow, c - V((0, 0, 0.5)), c + V((0, 0, 0.5)), 0.42, 0.42)  # flamme
    rod(iron, c + V((0, 0, 0.5)), c + V((0, 0, 0.95)), 0.65, 0.12)  # toit
    ball(iron, c + V((0, 0, 1.0)), 0.12, segs=6, rings=4)
    rod(iron, c - V((0, 0, 0.62)), c - V((0, 0, 0.45)), 0.45, 0.55)  # fond
    for k in range(6):  # montants
        a = 2 * math.pi * k / 6 + math.pi / 6
        d = V((0.5 * math.cos(a), 0.5 * math.sin(a), 0))
        rod(iron, c + d - V((0, 0, 0.5)), c + d + V((0, 0, 0.55)), 0.04, 0.04, 4)


def spirit_stag(p):
    body, antler = p("Spirit"), p("Antler")
    ball(body, (0, 0.1, 3.2), (0.85, 1.8, 0.95))
    ball(body, (0, -1.2, 3.4), (0.9, 0.85, 1.0))  # poitrail
    limb(body, (0, -1.5, 3.8), (0, -2.3, 5.1), r0=0.48, r1=0.36)  # cou
    ball(body, (0, -2.75, 5.25), (0.34, 0.75, 0.38), turn=rot("X", 25))  # tête, museau vers le bas
    for s in (-1, 1):
        ball(body, (s * 0.38, -2.4, 5.6), (0.08, 0.14, 0.28), turn=rot("Y", s * 40), segs=6, rings=4)  # oreilles
        limb(body, (s * 0.45, -1.3, 2.8), (s * 0.5, -1.45, 1.3), (s * 0.5, -1.35, 0.12), r0=0.22, r1=0.11)
        limb(body, (s * 0.5, 1.3, 2.9), (s * 0.5, 1.75, 1.5), (s * 0.5, 1.4, 0.12), r0=0.26, r1=0.11)
        # Bois : une perche qui monte en s'écartant, trois andouillers vers l'avant.
        base = V((s * 0.22, -2.5, 5.62))
        beam = [base, base + V((s * 0.45, 0.15, 0.6)), base + V((s * 0.75, 0.35, 1.3)), base + V((s * 0.9, 0.25, 2.0))]
        limb(antler, *beam, r0=0.09, r1=0.05, segs=5)
        for i, tip in ((1, V((s * 0.2, -0.45, 0.45))), (2, V((s * 0.15, -0.5, 0.5))), (3, V((s * 0.35, -0.1, 0.45)))):
            limb(antler, beam[i], beam[i] + tip, r0=0.06, r1=0.04, segs=5)
    limb(body, (0, 1.85, 3.6), (0, 2.1, 3.9), r0=0.18, r1=0.1)  # queue


# --- Néon --------------------------------------------------------------------------------------------------------------
def dj_robot(p):
    dark, metal, cyan, mag = p("Dark"), p("Metal"), p("Cyan"), p("Magenta")
    box(dark, (0, -0.6, 1.5), (5.6, 2.2, 3.0))  # cabine
    for z in (0.35, 2.75):
        box(cyan, (0, -1.72, z), (5.6, 0.08, 0.15))
    for i, h in enumerate((0.6, 1.1, 0.8, 1.4, 0.9, 1.2, 0.5)):  # égaliseur
        box(mag, (-1.8 + 0.6 * i, -1.72, 0.7 + h / 2), (0.35, 0.08, h))
    for s in (-1, 1):  # platines
        disc(metal, (s * 1.6, -0.6, 3.06), (0, 0, 1), 0.8, 0.12, 14)
        disc(cyan, (s * 1.6, -0.6, 3.13), (0, 0, 1), 0.22, 0.04, 8)
    box(metal, (0, -0.6, 3.08), (1.0, 1.2, 0.16))  # table de mixage
    # Robot derrière la cabine.
    box(metal, (0, 1.2, 4.0), (2.0, 1.2, 2.2))
    disc(cyan, (0, 0.58, 4.3), (0, -1, 0), 0.32, 0.05, 10)
    rod(dark, (0, 1.2, 5.1), (0, 1.2, 5.4), 0.25, 0.25)
    box(metal, (0, 1.1, 5.95), (1.5, 1.2, 1.1))  # tête
    box(mag, (0, 0.48, 6.0), (1.2, 0.1, 0.35))  # visière
    rod(dark, (0, 1.1, 6.5), (0, 1.1, 7.1), 0.04, 0.04, 4)
    ball(mag, (0, 1.1, 7.15), 0.13, segs=6, rings=4)
    arc = [V((0.88 * math.cos(math.radians(a)), 1.1, 5.95 + 0.85 * math.sin(math.radians(a)))) for a in range(0, 181, 30)]
    for a, b in zip(arc, arc[1:]):  # casque
        rod(dark, a, b, 0.09, 0.09, 4)
    for s in (-1, 1):
        ball(dark, (s * 0.85, 1.1, 5.95), (0.22, 0.38, 0.42), segs=8, rings=4)
        limb(metal, (s * 1.15, 1.2, 4.7), (s * 1.65, 0.4, 3.9), (s * 1.55, -0.45, 3.35), r0=0.2, r1=0.16)
        ball(dark, (s * 1.55, -0.55, 3.3), 0.24, segs=6, rings=4)


def drone(p):
    white, dark, cyan = p("White"), p("Dark"), p("Cyan")
    hub = V((0, 0, 1.25))
    ball(white, hub, (0.9, 0.9, 0.4))
    box(cyan, hub + V((0, -0.55, 0.32)), (0.5, 0.25, 0.06))  # voyant
    for k in range(4):
        a = math.radians(45 + 90 * k)
        d = V((math.cos(a), math.sin(a), 0))
        tip = hub + d * 1.7
        rod(white, hub + d * 0.6, tip, 0.11, 0.09)
        rod(dark, tip, tip + V((0, 0, 0.25)), 0.17, 0.17, 8)
        band(cyan, 0.75, 0.75, 0.08, T(tip + V((0, 0, 0.3))))  # garde lumineuse
        box(dark, tip + V((0, 0, 0.32)), (1.2, 0.12, 0.03), turn=rot("Z", 45 + 90 * k + 20))  # hélice
    ball(dark, (0, -0.3, 0.7), 0.35)  # caméra
    disc(cyan, (0, -0.64, 0.7), (0, -1, 0), 0.15, 0.04, 8)
    for s in (-1, 1):  # train d'atterrissage
        rod(dark, (s * 0.45, 0, 1.0), (s * 0.6, 0, 0.08), 0.05, 0.05, 4)
        rod(dark, (s * 0.6, -0.6, 0.05), (s * 0.6, 0.6, 0.05), 0.05, 0.05, 4)


# --- Gladiateur --------------------------------------------------------------------------------------------------------
def statue(p):
    m, base = p("Marble"), p("Plinth")
    box(base, (0, 0, 0.15), (3.4, 3.4, 0.3))
    box(base, (0, 0, 1.4), (2.8, 2.8, 2.2))
    box(base, (0, 0, 2.6), (3.2, 3.2, 0.25))
    z = 2.72  # dessus du socle
    for s, knee, ankle in ((1, (0.6, -0.3, 1.6), (0.65, 0, 0.25)), (-1, (-0.7, 0.3, 1.6), (-0.85, 0.4, 0.25))):
        limb(m, V((s * 0.45, 0, z + 3.0)), V(knee) + V((0, 0, z)), V(ankle) + V((0, 0, z)), r0=0.38, r1=0.25)
        ball(m, V(ankle) + V((0, -0.2, z - 0.07)), (0.28, 0.5, 0.18))
    lathe(m, [(z + 2.4, 0), (z + 2.4, 0.85), (z + 3.3, 0.75), (z + 3.3, 0)])  # pagne
    ball(m, (0, 0, z + 4.2), (0.95, 0.6, 1.15), segs=10)  # torse
    band(m, 0.88, 0.58, 0.22, T((0, 0, z + 3.35)))  # ceinture
    rod(m, (0, 0, z + 5.2), (0, 0, z + 5.65), 0.3, 0.28)
    # Tête casquée : calotte, bord, crête de la nuque au front.
    hz = z + 6.1
    ball(m, (0, -0.05, hz - 0.05), 0.5)
    ball(m, (0, 0, hz + 0.05), (0.58, 0.6, 0.58), segs=10)
    disc(m, (0, 0, hz - 0.2), (0, 0, 1), 0.8, 0.08, 12)
    for t in range(-60, 61, 20):
        tr = math.radians(t)
        box(m, (0, 0.62 * math.sin(tr), hz + 0.05 + 0.62 * math.cos(tr)), (0.12, 0.32, 0.4), turn=rot("X", -t))
    # Bras droit levé, glaive vers le ciel.
    hand = V((-1.6, -0.3, z + 7.0))
    limb(m, (-0.95, 0, z + 4.9), (-1.5, -0.2, z + 5.8), hand, r0=0.28, r1=0.22)
    d = V((0, -0.15, 1)).normalized()
    rod(m, hand - d * 0.35, hand + d * 0.3, 0.07, 0.07)
    ball(m, hand - d * 0.4, 0.12, segs=6, rings=4)
    box(m, hand + d * 0.35, (0.7, 0.15, 0.12))
    bmesh.ops.create_cone(m, cap_ends=True, segments=4, radius1=0.17, radius2=0.02, depth=2.2,
                          matrix=along(hand + d * 0.4, hand + d * 2.6))
    # Bras gauche avancé, bouclier rond.
    limb(m, (0.95, 0, z + 4.9), (1.25, -0.6, z + 4.1), (0.9, -1.15, z + 4.3), r0=0.28, r1=0.22)
    shield = V((0.9, -1.4, z + 4.3))
    disc(m, shield, (0.2, -1, 0), 1.1, 0.15, 14)
    ball(m, shield + V((0.04, -0.12, 0)), 0.25, segs=8, rings=4)


def eagle_standard(p):
    gold, wood, red = p("Gold"), p("Wood"), p("Red")
    rod(wood, (0, 0, 0), (0, 0, 8.6), 0.14, 0.12)
    rod(gold, (0, 0, 0), (0, 0, 0.4), 0.2, 0.2)
    for zz in (3.3, 4.0):  # médaillons
        disc(gold, (0, -0.16, zz), (0, -1, 0), 0.38, 0.1, 10)
    rod(gold, (-1.35, 0, 6.6), (1.35, 0, 6.6), 0.07, 0.07)  # traverse
    box(red, (0, -0.06, 5.6), (2.4, 0.08, 1.9))  # étendard
    box(gold, (0, -0.06, 4.6), (2.4, 0.1, 0.12))  # frange
    band(gold, 0.45, 0.45, 0.14, T((0, 0, 8.2)) @ rot("X", 90))  # couronne
    # L'aigle, ailes déployées vers le haut.
    rod(gold, (0, 0, 8.6), (0, 0, 9.0), 0.18, 0.25)
    ball(gold, (0, 0, 9.5), (0.38, 0.45, 0.6), turn=rot("X", -10))
    ball(gold, (0, -0.32, 10.15), (0.25, 0.3, 0.25))
    bmesh.ops.create_cone(gold, cap_ends=True, segments=5, radius1=0.1, radius2=0.01, depth=0.35,
                          matrix=along((0, -0.5, 10.1), (0, -0.8, 9.95)))  # bec
    feather(gold, (0, 0.35, 9.1), (0, 0.6, 8.6), 0.6, 0.08, (1, 0, 0))  # queue
    for s in (-1, 1):  # ailes : cinq pennes serrées qui se chevauchent, face vers l'avant
        sh = V((s * 0.3, 0.05, 9.75))
        for deg, length in ((12, 1.5), (28, 1.9), (44, 2.1), (60, 2.0), (76, 1.7)):
            a = math.radians(deg)
            d = V((s * math.cos(a), 0.08, math.sin(a)))
            feather(gold, sh, sh + d * length, 0.5, 0.08, (-s * math.sin(a), 0, math.cos(a)))


# --- Inferno -----------------------------------------------------------------------------------------------------------
def link(bm, z: float, a: float, b: float, sec: float, turned: bool):
    band(bm, a, b, sec, T((0, 0, z)) @ rot("Z", 90 if turned else 0) @ rot("X", 90))


def chain(p):
    iron = p("Iron")
    a, b, sec = 0.9, 1.5, 0.38
    for i in range(7):  # maillons alternés, accrochés de haut en bas
        link(iron, b + sec / 2 + i * (2 * b - 2 * sec), a, b, sec, i % 2 == 1)


def cage(p):
    iron, bone, dark = p("Iron"), p("Bone"), p("Dark")
    R, H = 1.5, 3.4
    disc(iron, (0, 0, 0.15), (0, 0, 1), R + 0.1, 0.3, 12)
    for k in range(10):  # barreaux
        a = 2 * math.pi * k / 10
        rod(iron, (R * math.cos(a), R * math.sin(a), 0.3), (R * math.cos(a), R * math.sin(a), H), 0.06, 0.06, 4)
    band(iron, R, R, 0.16, T((0, 0, H)))
    band(iron, R, R, 0.12, T((0, 0, 1.8)))
    lathe(iron, [(H - 0.05, 0), (H - 0.05, R), (H + 0.6, R * 0.8), (H + 1.1, R * 0.4), (H + 1.3, 0)], segs=10)
    for i, zz in enumerate((H + 1.7, H + 2.45, H + 3.2)):  # chaîne de suspension
        link(iron, zz, 0.28, 0.45, 0.1, i % 2 == 1)
    # Squelette assis contre les barreaux du fond, qui regarde vers -Y.
    ball(bone, (0, 0.5, 0.6), (0.4, 0.3, 0.2), segs=8, rings=4)
    rod(bone, (0, 0.6, 0.7), (0, 0.75, 1.95), 0.08, 0.08, 4)
    for zz, w in ((1.25, 0.36), (1.48, 0.42), (1.71, 0.44)):  # côtes
        band(bone, w, w * 0.65, 0.07, T((0, 0.55, zz)), segs=10)
    ball(bone, (0, 0.55, 2.35), (0.36, 0.4, 0.38), turn=rot("X", 15))  # crâne
    ball(bone, (0, 0.3, 2.06), (0.24, 0.2, 0.12), segs=8, rings=4)  # mâchoire
    for s in (-1, 1):
        ball(dark, (s * 0.14, 0.2, 2.38), 0.1, segs=6, rings=4)  # orbites
        limb(bone, (s * 0.2, 0.4, 0.6), (s * 0.35, -0.4, 1.2), (s * 0.35, -0.7, 0.35), r0=0.08, r1=0.07, segs=4)
        limb(bone, (s * 0.45, 0.65, 1.85), (s * 0.9, 0.1, 1.6), (s * 1.05, -1.0, 2.0), r0=0.07, r1=0.06, segs=4)


def gargoyle(p):
    stone, eye = p("Gargoyle"), p("Eye")
    box(stone, (0, 0, 0.75), (2.6, 2.6, 1.5))  # socle
    ball(stone, (0, 0.05, 3.0), (0.75, 0.6, 0.9), turn=rot("X", 25))  # torse penché en avant
    ball(stone, (0, -0.55, 3.9), (0.45, 0.5, 0.42))  # tête
    ball(stone, (0, -0.95, 3.78), (0.28, 0.3, 0.2))  # museau
    for s in (-1, 1):
        ball(eye, (s * 0.18, -0.95, 4.02), 0.09, segs=6, rings=4)
        limb(stone, (s * 0.25, -0.55, 4.2), (s * 0.45, -0.25, 4.55), (s * 0.5, 0.2, 4.6), r0=0.12, r1=0.03,
             segs=5)  # cornes recourbées vers l'arrière
        ball(stone, (s * 0.55, 0.35, 2.2), (0.45, 0.7, 0.55))  # cuisses repliées
        limb(stone, (s * 0.6, 0.0, 2.0), (s * 0.55, -0.5, 1.6), r0=0.2, r1=0.17)
        ball(stone, (s * 0.55, -0.7, 1.6), (0.25, 0.35, 0.12), segs=6, rings=4)  # pied
        limb(stone, (s * 0.6, -0.2, 3.35), (s * 0.85, -0.5, 2.4), (s * 0.55, -1.05, 1.65), r0=0.2, r1=0.14)
        for dx in (-0.12, 0, 0.12):  # griffes sur le bord du socle
            limb(stone, (s * 0.55 + dx, -1.2, 1.55), (s * 0.55 + dx, -1.4, 1.3), r0=0.05, r1=0.02, segs=4)
        sh = V((s * 0.5, 0.4, 3.6))  # ailes repliées dans le dos
        for d, length in (((0.4, 0.6, 0.9), 1.8), ((0.6, 0.7, 0.5), 1.6), ((0.7, 0.8, 0.1), 1.3)):
            dv = V((s * d[0], d[1], d[2])).normalized()
            feather(stone, sh, sh + dv * length, 0.7, 0.08, (0, 0, 1))
    limb(stone, (0, 0.6, 2.0), (0.5, 1.2, 1.6), (1.0, 1.1, 1.55), r0=0.15, r1=0.06)  # queue


THEMES = {
    "Sport": [("Trophy", trophy), ("Blimp", blimp), ("TVCamera", tv_camera)],
    "Forest": [("RuneStone", rune_stone), ("Lantern", lantern), ("SpiritStag", spirit_stag)],
    "Neon": [("DJRobot", dj_robot), ("Drone", drone)],
    "Gladiator": [("Statue", statue), ("EagleStandard", eagle_standard)],
    "Inferno": [("Chain", chain), ("Cage", cage), ("Gargoyle", gargoyle)],
}


# --- Export ------------------------------------------------------------------------------------------------------------
def bounds(bms):
    pts = [v.co for bm in bms for v in bm.verts]
    return [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]


def build(theme: str):
    objs, cursor = [], 0.0
    for name, builder in THEMES[theme]:
        mine = {}
        builder(lambda color: mine.setdefault(color, bmesh.new()))
        lo, hi = bounds(mine.values())
        shift = V((cursor - lo[0], 0, -lo[2]))  # posé à z = 0, côte à côte sur X avec 4 studs d'écart
        cursor += hi[0] - lo[0] + 4
        tris = 0
        for color, bm in sorted(mine.items()):
            bmesh.ops.translate(bm, vec=shift, verts=bm.verts)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            for f in bm.faces:
                f.smooth = False  # facettes plates, comme le reste du décor
            full = f"{theme}_{name}{color}"
            mesh = bpy.data.meshes.new(full)
            bm.to_mesh(mesh)
            bm.free()
            obj = bpy.data.objects.new(full, mesh)
            bpy.context.scene.collection.objects.link(obj)
            mat = bpy.data.materials.new(full)
            mat.diffuse_color = srgb(COLORS[color])
            mesh.materials.append(mat)
            objs.append(obj)
            tris += sum(len(poly.vertices) - 2 for poly in mesh.polygons)
        size = [round(b - a, 1) for a, b in zip(lo, hi)]
        print(f"{theme}_{name} taille {size} triangles {tris} couleurs {sorted(mine)}")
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
        objs = build(theme)
        for o in bpy.data.objects:
            o.select_set(o in objs)
        bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, f"objets_{theme}.fbx"), object_types={"MESH"},
                                 use_selection=True, use_mesh_modifiers=False, bake_space_transform=True,
                                 path_mode="STRIP")
        if "--preview" in argv:
            preview(objs, argv[argv.index("--preview") + 1].replace(".png", f"_{theme}.png"))


main()
