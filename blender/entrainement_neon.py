# REMPLACÉ par neon_squat.py (une seule barre, au curl), qui reprend d'ici les formes, les couleurs et les noms. Le montage
#   et le FBX de cette première version ne sont pas gardés.
# Matériel d'exercice de l'arène libre Néon (#224) : l'haltère, un dans chaque main, 60 paliers (T0 à T59).
#   Il change de couleurs à chaque palier (LOOKS) et fait un saut de taille à chaque nouvelle forme (radius() : de 0,9 stud
#   de diamètre à 28). Douze formes (GEARS) : haltère de salle, vinyles, ruche, juke-box, borne d'arcade, échoppe, voiture
#   volante, dirigeable, maison, pagode, quartier flottant, et la planète à anneaux au palier 60.
# Génère blender/entrainement_Neon.fbx : une tête d'haltère par forme et par couleur, Neon_Gear<nn><Couleur>, rayon 1, et
# la poignée, Neon_Grip<Couleur> ; et les données de blender/entrainement_neon.luau, qui monte les 60 haltères dans Studio.
# Relancer : blender -b -P blender/entrainement_neon.py       (aperçu : -- --preview dossier vue, voir preview())
# Contrat : (0, 0, 0) = Grip, le milieu de la poignée ; X = axe de l'haltère, à tenir d'avant en arrière du joueur ; l'avant
# du modèle (-Y ici, -Z dans Roblox) regarde vers l'extérieur du joueur. Un demi-tour donne donc celui de l'autre main.
# Dès que l'haltère est plus gros que l'avant-bras, il monte et s'écarte : la poignée pend dessous, la tête du joueur reste
# visible et les deux haltères ne se touchent pas.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import objets as o  # noqa: E402
import relief  # noqa: E402

MAX_TRIS = 1000  # par tête : il y en a quatre à l'écran
SMALL, GYM, BIG, LAST = 0.45, 0.75, 1.2, 14.0  # rayons : haltère de salle (premier et dernier), vinyles, planète (sous les lasers, à 34 de haut)
GROW = 0.03  # d'une forme à l'autre, un saut toujours égal (+ 24 %) ; dans une même forme, à peine plus gros (+ 3 % en tout)
HAND = (2.35, 5.25)  # main du joueur bras levés : écart au milieu, hauteur (studs, personnage de taille 1)
UP = Matrix(((0, 0, 1, 0), (0, -1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))  # tête : +Z dessiné -> +X, +X dessiné -> haut

# Couleur -> (métal, rugosité, lumineuse) pour l'aperçu ; les teintes sont dans LOOKS.
FINISH = {"Shell": (0.5, 0.45, False), "Metal": (1, 0.45, False), "Cone": (0.2, 0.5, False),
          "Glow": (0, 0.5, True), "Flash": (0, 0.5, True)}


def body(tier: int) -> float:
    """Taille du personnage à ce palier (ExerciseGear.size)."""
    return 1 + 0.3 * tier / 59


def radius(tier: int) -> float:
    k = shape(tier)
    first, after = GEARS[k][0], GEARS[k + 1][0] if k + 1 < len(GEARS) else 60
    t = (tier - first) / max(1, after - 1 - first)
    if k == 0:
        return SMALL + (GYM - SMALL) * t
    return BIG * (LAST / BIG) ** ((k - 1) / (len(GEARS) - 2)) * (1 + GROW * t)


def shape(tier: int) -> int:
    return sum(first <= tier for first, _ in GEARS) - 1


def place(tier: int):
    """(demi-écart entre les deux têtes, vers l'extérieur, vers le haut) : position de l'axe par rapport à la poignée."""
    r = radius(tier)
    return max(0.62 * body(tier), 0.3 * r), max(0.0, r - 1.5), max(0.0, r - 0.95)


# --- Formes : tête de rayon 1, face intérieure à z = 0, face visible vers +Z, +X en haut --------------------------------
def ring(bm, z0: float, z1: float, r0: float, r1: float, segs: int = 24, m=o.I):
    """Anneau fermé de section rectangulaire, entre les rayons r0 et r1."""
    loops = [[bm.verts.new(m @ Vector((r * math.cos(a), r * math.sin(a), z))) for a in (2 * math.pi * k / segs for k in range(segs))]
             for z, r in ((z0, r0), (z1, r0), (z1, r1), (z0, r1))]
    for a, b in zip(loops, loops[1:] + loops[:1]):
        for k in range(segs):
            bm.faces.new((a[k], b[k], b[(k + 1) % segs], a[(k + 1) % segs]))


def wire(bm, z: float, r: float, sec: float, segs: int = 24, m=o.I):
    """Jonc fin (section à trois pans, trois fois plus léger que ring) : tube de lumière, liseré."""
    o.band(bm, r, r, sec, m @ o.T((0, 0, z)), segs, 3)


def around(n: int, start: float = 0.0):
    """Repères répartis autour de l'axe : +X local s'éloigne du centre."""
    return [o.rot("Z", start + 360 * k / n) for k in range(n)]


def salle(p):  # haltère de salle : deux blocs à six pans, un tube de lumière pris entre les deux
    flat = o.rot("Z", 30)
    o.lathe(p("Shell"), [(0, 0), (0, 0.8), (0.12, 1), (0.42, 1), (0.42, 0)], flat, 6)
    o.lathe(p("Glow"), [(0.4, 0), (0.4, 0.93), (0.54, 0.93), (0.54, 0)], flat, 6)
    o.lathe(p("Shell"), [(0.52, 0), (0.52, 1), (0.82, 1), (0.96, 0.82), (0.96, 0.64), (0.88, 0.58), (0.88, 0)], flat, 6)
    ring(p("Flash"), 0.86, 0.92, 0.46, 0.53, 6, flat)
    o.lathe(p("Metal"), [(0.86, 0), (0.86, 0.3), (0.95, 0.26), (0.95, 0)], flat, 6)


def vinyles(p):  # platine de DJ : plateau à points, trois vinyles, bras de lecture
    o.lathe(p("Metal"), [(0, 0), (0, 0.88), (0.05, 0.98), (0.2, 1), (0.24, 0)], segs=22)
    for m in around(12):
        o.box(p("Flash"), (0.98, 0, 0.125), (0.06, 0.12, 0.08), m)
    o.lathe(p("Glow"), [(0.2, 0), (0.2, 0.8), (0.66, 0.8), (0.66, 0)], segs=12)
    for z in (0.34, 0.49, 0.64):
        o.lathe(p("Shell"), [(z, 0), (z, 0.96), (z + 0.05, 0.96), (z + 0.05, 0)], segs=22)
    for r in (0.84, 0.66):  # sillons
        wire(p("Cone"), 0.69, r, 0.07, 22)
    o.lathe(p("Glow"), [(0.68, 0), (0.68, 0.36), (0.715, 0.36), (0.715, 0)], segs=14)
    o.lathe(p("Metal"), [(0.7, 0), (0.7, 0.07), (0.82, 0.05), (0.82, 0)], segs=6)
    o.disc(p("Metal"), (0.62, 0.76, 0.55), (0, 0, 1), 0.13, 0.62, 7)  # pied du bras
    o.tine(p("Metal"), (0.62, 0.76, 0.84), (0.25, 0.84, 0.84), (-0.12, 0.6, 0.8), r0=0.035, r1=0.03, segs=5)
    o.box(p("Flash"), (-0.17, 0.555, 0.77), (0.17, 0.1, 0.08), turn=o.rot("Z", 38))


# Formes dessinées de face, en (u à droite, v en haut, w vers l'extérieur), puis tournées dans le repère des têtes.
FACADE = Matrix(((0, 1, 0, 0), (-1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
PLAN = STAND = o.rot("X", -90)  # slab : contour (u, v), épaisseur sur w ; lathe : axe vers le haut
SIDE = Matrix(((0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 0, 0), (0, 0, 0, 1)))  # slab : contour (w, v), épaisseur sur u


def facade(draw):
    def gear(p):
        parts = {}
        draw(lambda c: parts.setdefault(c, bmesh.new()))
        k = min(1, 1.06 / max(v.co.xy.length for bm in parts.values() for v in bm.verts))  # tient dans le cercle des autres
        for c, bm in parts.items():
            bmesh.ops.transform(bm, matrix=FACADE @ Matrix.Scale(k, 4), verts=bm.verts)
            relief.join(p(c), bm)
        o.rod(p("Metal"), (0, 0, -0.02), (0, 0, 0.2), 0.13, 0.13, 6)
    return gear


@facade
def ruche(p):  # ruche : l'haltère à six pans se multiplie
    cells = [(0, 0, 0.95, 1)] + [(0.575 * math.cos(math.radians(60 * k + 30)), 0.575 * math.sin(math.radians(60 * k + 30)), d, lit)
                                 for k, (d, lit) in enumerate(((0.62, 0), (0.8, 1), (0.55, 0), (0.74, 1), (0.6, 0), (0.86, 1)))]
    for u, v, d, lit in cells:
        m = o.T((u, v, 0))
        r = 0.325
        o.lathe(p("Shell"), [(0, 0), (0, r), (d - 0.06, r), (d, r - 0.06), (d, 0.2), (d - 0.09, 0.17), (d - 0.09, 0)], m, 6)
        o.lathe(p("Glow" if lit else "Flash"), [(d - 0.1, 0.165), (d - 0.05, 0.13), (d - 0.05, 0)], m, 6)
        wire(p("Glow" if lit else "Flash"), d * 0.55, r * 0.985, 0.05, 6, m)
        o.disc(p("Metal"), (u, v, d - 0.03), (0, 0, 1), 0.06, 0.06, 6)


@facade
def juke(p):  # juke-box

    def arch(half, low, spring, n=10):
        return [(half, low)] + [(half * math.cos(math.pi * i / n), spring + half * math.sin(math.pi * i / n)) for i in range(n + 1)] + [(-half, low)]

    o.slab(p("Shell"), arch(0.66, -0.92, 0.3), 0.66, o.T((0, 0, 0.42)) @ PLAN)
    o.box(p("Metal"), (0, -0.93, 0.45), (1.46, 0.14, 0.84))
    for half, color, r in ((0.59, "Glow", 0.055), (0.46, "Flash", 0.045)):
        pts = [Vector((u, v, 0.77)) for u, v in arch(half, -0.82, 0.3)]
        o.tine(p(color), *pts, r0=r, r1=r, segs=4)
    o.slab(p("Cone"), arch(0.38, 0.05, 0.3, 8), 0.05, o.T((0, 0, 0.76)) @ PLAN)
    o.disc(p("Metal"), (0, 0.33, 0.8), (0, 0, 1), 0.27, 0.04, 16)  # disque qui joue
    o.disc(p("Shell"), (0, 0.33, 0.83), (0, 0, 1), 0.245, 0.03, 16)
    o.disc(p("Glow"), (0, 0.33, 0.85), (0, 0, 1), 0.09, 0.03, 10)
    o.box(p("Metal"), (0, -0.03, 0.8), (0.8, 0.07, 0.12))
    for i in range(8):
        o.box(p("Glow" if i % 3 else "Flash"), (-0.31 + 0.089 * i, -0.13, 0.78), (0.055, 0.06, 0.08))
    for i in range(7):  # calandre
        o.box(p("Metal"), (-0.3 + 0.1 * i, -0.51, 0.77), (0.035, 0.58, 0.07))
    o.box(p("Flash"), (0, -0.51, 0.75), (0.7, 0.52, 0.02))
    for s in (-1, 1):
        o.box(p("Metal"), (s * 0.68, -0.3, 0.42), (0.05, 1.1, 0.5))


@facade
def arcade(p):  # borne d'arcade
    body = [(0.04, -0.95), (0.04, 0.95), (0.72, 0.95), (0.8, 0.7), (0.56, 0.6), (0.44, -0.02), (0.92, -0.17), (0.92, -0.32), (0.74, -0.4), (0.7, -0.95)]
    o.slab(p("Shell"), body, 0.98, SIDE)
    fat = [(0.0, -1.0), (0.0, 1.0), (0.78, 1.0), (0.9, 0.68), (0.64, 0.56), (0.56, 0.02), (1.02, -0.12), (1.02, -0.36), (0.82, -0.45), (0.78, -1.0)]
    for s in (-1, 1):
        o.slab(p("Shell"), fat, 0.08, o.T((s * 0.53, 0, 0)) @ SIDE)
        o.tine(p("Glow"), *[Vector((s * 0.585, v, w)) for w, v in fat[2:]], r0=0.028, r1=0.028, segs=4)
    tilt = o.T((0, 0.29, 0.53)) @ o.rot("X", 11)
    o.box(p("Cone"), (0, 0, 0), (0.94, 0.62, 0.05), tilt)
    o.box(p("Glow"), (0, 0, 0.02), (0.8, 0.5, 0.05), tilt)
    for i, h in enumerate((0.12, 0.26, 0.18, 0.34, 0.1, 0.22)):  # horizon de ville sur l'écran
        o.box(p("Shell"), (-0.33 + 0.132 * i, -0.24 + h / 2, 0.05), (0.12, h, 0.02), tilt)
    o.disc(p("Flash"), tilt @ Vector((0.2, 0.12, 0.05)), (0, 0.2, 1), 0.075, 0.02, 10)
    o.box(p("Flash"), (0, 0.82, 0.76), (0.86, 0.17, 0.06), o.I, o.rot("X", -16))  # enseigne
    desk = o.T((0, -0.08, 0.7)) @ o.rot("X", 17)
    o.rod(p("Metal"), desk @ Vector((-0.26, 0, 0)), desk @ Vector((-0.26, 0.2, 0.02)), 0.022, 0.022, 5)
    o.ball(p("Flash"), desk @ Vector((-0.26, 0.23, 0.02)), 0.065, segs=8, rings=5)
    for i in range(6):
        o.disc(p("Glow" if i % 2 else "Flash"), desk @ Vector((0.06 + 0.13 * (i % 3), 0.02, -0.06 + 0.13 * (i // 3))), (0, 1, 0.3), 0.045, 0.05, 6)
    o.box(p("Metal"), (0, -0.68, 0.72), (0.46, 0.4, 0.05))
    for s in (-1, 1):
        o.box(p("Flash"), (s * 0.1, -0.6, 0.755), (0.09, 0.1, 0.02))


@facade
def echoppe(p):  # échoppe de nouilles sur sa charrette
    o.box(p("Metal"), (0, -0.6, 0.47), (1.3, 0.07, 0.64))  # châssis
    for w in (0.12, 0.84):  # deux paires de grandes roues cerclées de lumière
        for u in (-0.36, 0.36):
            m = o.T((u, -0.74, w))
            o.lathe(p("Shell"), [(-0.05, 0), (-0.05, 0.26), (0.05, 0.26), (0.05, 0)], m, 12)
            if w > 0.5:
                wire(p("Glow"), 0.05, 0.215, 0.05, 12, m)
                o.disc(p("Metal"), (u, -0.74, w + 0.06), (0, 0, 1), 0.07, 0.05, 6)
    for w in (0.24, 0.7):  # brancards
        o.tine(p("Metal"), (-0.6, -0.56, w), (-0.86, -0.5, w), (-1.02, -0.36, w), r0=0.03, r1=0.026, segs=4)
    o.rod(p("Flash"), (-1.02, -0.36, 0.2), (-1.02, -0.36, 0.74), 0.03, 0.03, 4)
    o.box(p("Shell"), (0, -0.08, 0.2), (1.24, 0.98, 0.08))
    for s in (-1, 1):
        o.box(p("Shell"), (s * 0.6, -0.08, 0.42), (0.08, 0.98, 0.48))
    o.box(p("Glow"), (0, 0.12, 0.25), (1.08, 0.36, 0.04))
    for i in range(5):  # étagère de bouteilles
        o.box(p("Shell"), (-0.4 + 0.2 * i, 0.08, 0.3), (0.07, 0.2 + 0.05 * (i % 2), 0.05))
    o.box(p("Cone"), (0, -0.38, 0.68), (1.2, 0.4, 0.18))
    o.box(p("Flash"), (0, -0.44, 0.775), (1.06, 0.035, 0.02))
    o.box(p("Metal"), (0, -0.16, 0.72), (1.34, 0.05, 0.34))
    for u in (-0.35, 0.05):  # bols fumants
        o.lathe(p("Flash"), [(0, 0), (0, 0.05), (0.08, 0.1), (0.08, 0)], o.T((u, -0.135, 0.76)) @ STAND, 7)
    for i in range(7):  # auvent rayé
        o.box(p("Flash" if i % 2 else "Cone"), (-0.6 + 0.2 * i, 0.46, 0.68), (0.2, 0.035, 0.68), o.I, o.rot("X", 22))
    o.box(p("Shell"), (0, 0.8, 0.45), (0.96, 0.44, 0.1))  # enseigne au bol
    for v in (0.58, 1.02):
        o.box(p("Glow"), (0, v, 0.46), (1.0, 0.035, 0.12))
    for s in (-1, 1):
        o.box(p("Glow"), (s * 0.49, 0.8, 0.46), (0.035, 0.46, 0.12))
    bowl = [(0.24 * math.cos(math.pi * i / 6), -0.2 * math.sin(math.pi * i / 6)) for i in range(7)]
    o.slab(p("Flash"), bowl, 0.05, o.T((0, 0.8, 0.51)) @ PLAN)
    for a, b in ((0.02, 0.34), (0.1, 0.4)):
        o.rod(p("Glow"), (a, 0.82, 0.52), (b, 0.97, 0.52), 0.014, 0.014, 4)
    for u in (-0.4, 0.0, 0.4):  # lanternes
        o.ball(p("Glow"), (u, 0.2, 0.98), (0.085, 0.11, 0.085), segs=6, rings=3)
    o.box(p("Shell"), (0.74, 0.12, 0.62), (0.17, 0.84, 0.15))  # enseigne verticale
    for i in range(4):
        o.box(p("Glow" if i % 2 else "Flash"), (0.74, 0.42 - 0.2 * i, 0.7), (0.11, 0.13, 0.03))


@facade
def voiture(p):  # voiture volante
    side = [(-0.98, -0.16), (-0.97, 0.02), (-0.62, 0.12), (0.62, 0.16), (0.98, 0.08), (0.99, -0.12), (0.72, -0.24), (-0.72, -0.24)]
    cab = [(-0.56, 0.11), (-0.16, 0.4), (0.32, 0.41), (0.68, 0.15)]

    def shell(bm, pts, w0, w1, c, k):
        rings = [[((u * k), (v * k), w0) for u, v in pts], [(u, v, w0 + c) for u, v in pts], [(u, v, w1 - c) for u, v in pts], [(u * k, v * k, w1) for u, v in pts]]
        o.loft(bm, rings)

    shell(p("Shell"), side, 0.06, 0.94, 0.12, 0.94)
    shell(p("Cone"), cab, 0.16, 0.84, 0.1, 0.93)
    for w in (0.2, 0.8):  # arceaux du cockpit
        o.tine(p("Metal"), *[Vector((u, v + 0.012, w)) for u, v in cab], r0=0.025, r1=0.025, segs=4)
    o.box(p("Metal"), (0.07, 0.41, 0.5), (0.5, 0.03, 0.62))
    o.box(p("Glow"), (0, -0.06, 0.94), (1.5, 0.045, 0.05))
    o.box(p("Glow"), (0, -0.06, 0.06), (1.5, 0.045, 0.05))
    o.box(p("Glow"), (-0.96, -0.05, 0.5), (0.06, 0.05, 0.7))  # phares
    o.box(p("Flash"), (0.98, 0.0, 0.5), (0.05, 0.09, 0.74))  # feux arrière
    for u in (-0.62, 0.62):
        for w in (0.0, 1.0):  # propulseurs à la place des roues
            m = o.T((u, -0.2, w)) @ STAND
            o.lathe(p("Metal"), [(-0.16, 0), (-0.16, 0.17), (0.1, 0.2), (0.14, 0.15), (0.14, 0)], m, 10)
            o.lathe(p("Flash"), [(-0.32, 0), (-0.15, 0.135), (-0.15, 0)], m, 10)
            o.disc(p("Glow"), (u, -0.055, w), (0, 1, 0), 0.1, 0.02, 8)
    for s in (0.16, 0.84):  # aileron
        o.box(p("Metal"), (0.86, 0.24, s), (0.05, 0.2, 0.04))
    o.box(p("Shell"), (0.88, 0.35, 0.5), (0.22, 0.035, 0.96))
    o.box(p("Flash"), (0.99, 0.35, 0.5), (0.02, 0.03, 0.9))


@facade
def dirigeable(p):  # dirigeable publicitaire
    along = o.T((0, 0.12, 0.5)) @ o.rot("Y", 90)
    prof = [(-0.98, 0), (-0.9, 0.16), (-0.68, 0.32), (-0.3, 0.42), (0.2, 0.42), (0.6, 0.31), (0.86, 0.15), (0.98, 0)]
    o.lathe(p("Shell"), prof, along, 12)
    for z, r in ((-0.68, 0.325), (-0.3, 0.425), (0.2, 0.425), (0.6, 0.315)):
        wire(p("Metal"), z, r, 0.035, 12, along)
    for s in (-1, 1):  # écrans géants sur les flancs
        w = 0.5 + s * 0.44
        o.box(p("Metal"), (-0.05, 0.12, w), (1.0, 0.5, 0.06))
        o.box(p("Glow"), (-0.05, 0.12, w + s * 0.02), (0.9, 0.4, 0.05))
        for i, h in enumerate((0.12, 0.24, 0.17, 0.3, 0.2, 0.1)):
            o.box(p("Shell"), (-0.4 + 0.14 * i, -0.06 + h / 2, w + s * 0.045), (0.1, h, 0.02))
    for a in (45, 135, 225, 315):  # empennage
        o.slab(p("Cone"), [(0.55, 0.18), (0.98, 0.42), (1.02, 0.42), (0.92, 0.06)], 0.04, o.T((0, 0.12, 0.5)) @ o.rot("X", a) @ PLAN)
    o.box(p("Shell"), (-0.08, -0.4, 0.5), (0.62, 0.17, 0.26))
    o.box(p("Flash"), (-0.08, -0.37, 0.5), (0.64, 0.05, 0.28))
    for s in (-1, 1):
        m = o.T((0.1, -0.34, 0.5 + s * 0.34)) @ o.rot("Y", 90)
        o.lathe(p("Metal"), [(-0.16, 0), (-0.16, 0.08), (0.12, 0.1), (0.12, 0)], m, 8)
        o.lathe(p("Flash"), [(0.11, 0), (0.11, 0.075), (0.3, 0)], m, 8)
        o.rod(p("Metal"), (0.1, -0.34, 0.5 + s * 0.28), (0.05, -0.2, 0.5 + s * 0.12), 0.03, 0.03, 4)
    for u, v in ((-0.6, 0.72), (-0.25, 0.84), (0.1, 0.84), (0.42, 0.74)):  # antennes
        o.rod(p("Metal"), (u, 0.4, 0.5), (u, v, 0.5), 0.018, 0.006, 4)
        o.box(p("Flash"), (u, v, 0.5), (0.035, 0.035, 0.035))
    o.lathe(p("Glow"), [(-0.42, 0), (-0.42, 0.2), (0, 0.05), (0, 0)], o.T((-0.2, -0.48, 0.5)) @ STAND, 8)  # projecteur


@facade
def maison(p):  # maison néon sur sa parcelle arrachée, cave comprise : pignon vers la caméra, garage, arbre de lumière
    c = 0.52
    o.box(p("Cone"), (0, -0.61, c), (1.9, 0.07, 0.98))  # pelouse carrée, liseré de lumière devant
    o.box(p("Glow"), (0, -0.665, c), (1.86, 0.035, 0.96))
    o.box(p("Shell"), (0, -0.75, c), (1.74, 0.14, 0.88))  # terre en escalier
    o.box(p("Shell"), (0.06, -0.94, c - 0.04), (1.02, 0.26, 0.7))  # la cave, éclairée
    o.box(p("Glow"), (0.06, -0.94, c + 0.32), (0.86, 0.17, 0.03))
    for u, w, h in ((-0.24, 0.13, 0.11), (-0.08, 0.1, 0.07), (0.3, 0.2, 0.09)):  # caisses en ombre chinoise
        o.box(p("Shell"), (u, -1.025 + h / 2, c + 0.335), (w, h, 0.03))
    for e in (-1, 1):  # clôture de chaque côté de l'allée
        o.box(p("Metal"), (e * 0.55 + 0.02, -0.5, c + 0.46), (0.76, 0.02, 0.02))
        for q in range(4):
            o.box(p("Metal"), (e * (0.24 + 0.21 * q) + 0.02, -0.5, c + 0.46), (0.05, 0.16, 0.03))
    o.tine(p("Metal"), (-0.66, -0.78, c + 0.2), (-0.66, -0.98, c + 0.2), (-0.84, -1.0, c + 0.2), r0=0.05, r1=0.05, segs=6)  # tuyau coupé net
    o.disc(p("Flash"), (-0.84, -1.0, c + 0.2), (1, 0.1, 0), 0.036, 0.03, 6)
    o.slab(p("Shell"), [(-0.4, -0.58), (0.56, -0.58), (0.56, 0.16), (0.08, 0.6), (-0.4, 0.16)], 0.72, o.T((0, 0, c - 0.04)) @ PLAN)
    for s in (-1, 1):  # deux pans de toit qui débordent, bordés de lumière
        a, b = Vector((0.08, 0.7)), Vector((0.08 + s * 0.6, 0.15))
        n = Vector((s * (a.y - b.y), abs(b.x - a.x))).normalized() * 0.03
        o.slab(p("Cone"), [tuple(a + n), tuple(b + n), tuple(b - n), tuple(a - n)], 0.92, o.T((0, 0, c)) @ PLAN)
        for w in (c - 0.47, c + 0.47):
            o.rod(p("Flash"), (a.x, a.y, w), (b.x, b.y, w), 0.028, 0.028, 4)
    front = c + 0.33
    o.box(p("Metal"), (0.08, -0.37, front), (0.27, 0.45, 0.05))  # porte et son cadre
    o.box(p("Cone"), (0.08, -0.39, front + 0.02), (0.2, 0.39, 0.05))
    o.box(p("Glow"), (0.08, -0.27, front + 0.04), (0.12, 0.08, 0.03))
    o.box(p("Metal"), (0.08, -0.12, front + 0.09), (0.4, 0.035, 0.2))  # marquise
    o.box(p("Flash"), (0.08, -0.12, front + 0.195), (0.4, 0.03, 0.02))
    for u, v, w, h in ((-0.23, -0.32, 0.22, 0.24), (0.39, -0.32, 0.22, 0.24), (-0.17, 0.08, 0.24, 0.2), (0.33, 0.08, 0.24, 0.2)):  # fenêtres
        o.box(p("Metal"), (u, v, front), (w + 0.05, h + 0.05, 0.04))
        o.box(p("Glow"), (u, v, front + 0.01), (w, h, 0.04))
        o.box(p("Metal"), (u, v, front + 0.03), (0.02, h, 0.02))
        o.box(p("Metal"), (u, v, front + 0.03), (w, 0.02, 0.02))
    o.disc(p("Glow"), (0.08, 0.38, front), (0, 0, 1), 0.085, 0.06, 10)
    for v in (-0.35, 0.05):  # fenêtres du côté
        o.box(p("Glow"), (0.565, v, c), (0.03, 0.18, 0.4))
    o.box(p("Shell"), (-0.64, -0.36, c), (0.5, 0.44, 0.56))  # garage au toit plat
    o.box(p("Metal"), (-0.64, -0.12, c), (0.56, 0.04, 0.64))
    o.box(p("Flash"), (-0.64, -0.12, c + 0.325), (0.56, 0.03, 0.02))
    for i in range(4):
        o.box(p("Metal" if i else "Glow"), (-0.64, -0.23 - 0.09 * i, c + 0.285), (0.4, 0.07, 0.03))
    o.box(p("Shell"), (0.36, 0.58, c - 0.12), (0.13, 0.4, 0.14))  # cheminée
    o.box(p("Glow"), (0.36, 0.79, c - 0.12), (0.16, 0.03, 0.17))
    o.rod(p("Metal"), (-0.12, 0.45, c - 0.2), (-0.12, 0.98, c - 0.2), 0.014, 0.008, 4)  # antenne
    for v, l in ((0.9, 0.12), (0.8, 0.18)):
        o.box(p("Metal"), (-0.12, v, c - 0.2), (l, 0.015, 0.015))
    o.rod(p("Metal"), (0.78, -0.58, 0.66), (0.78, -0.2, 0.66), 0.03, 0.02, 5)  # arbre de lumière
    for u, v, w, q in ((0.78, -0.08, 0.66, 0.17), (0.7, -0.2, 0.72, 0.11), (0.86, -0.19, 0.6, 0.11)):
        o.ball(p("Flash"), (u, v, w), q, segs=6, rings=4)
    for i in range(3):  # allée
        o.box(p("Glow"), (0.08, -0.56, front + 0.09 + 0.075 * i), (0.22, 0.015, 0.035))


@facade
def pagode(p):  # pagode posée sur une fleur de lotus
    c = 0.52
    k = 0.75
    lotus = o.T((0, -0.62, c)) @ Matrix.Diagonal((1, 1, k, 1)) @ STAND
    o.lathe(p("Metal"), [(-0.42, 0), (-0.38, 0.24), (-0.16, 0.5), (0.1, 0.56), (0.1, 0)], lotus, 8)

    def petal(color, turn, base, tip, half, lift, grow=0.0):
        """Pétale pointu, ventru vers l'extérieur ; base et tip = (rayon, hauteur)."""
        spine = [(base[0] + (tip[0] - base[0]) * t, base[1] + (tip[1] - base[1]) * t * t + lift) for t in (0, 0.6, 1 + grow)]
        (r0, h0), (r1, h1), (r2, h2) = spine
        w = half + grow * 0.35
        flat = [Vector(q) for q in ((r0, -w * 0.55, h0), (r1, -w, h1 + 0.05), (r2, 0, h2), (r1, w, h1 + 0.05), (r0, w * 0.55, h0))]
        o.loft(p(color), [flat, [q + Vector((-0.02, 0, 0.03)) for q in flat]], lotus @ o.rot("Z", turn))

    front = [360 * i / 7 - 90 for i in range(7)]
    for turn in front:  # rang du dehors : pétale sombre, bord et dedans en lumière
        petal("Cone", turn, (0.44, -0.33), (0.94, 0.03), 0.165, -0.04)
        petal("Flash", turn, (0.36, -0.36), (1.0, 0.1), 0.24, 0.0, 0.12)
    for turn in front:  # rang du dedans, plus dressé
        petal("Flash", turn + 180 / 7, (0.46, -0.1), (0.8, 0.24), 0.17, 0.0)
    for i in range(4):
        v, b, r = -0.5 + 0.385 * i, 0.4 - 0.07 * i, 0.68 - 0.115 * i
        o.box(p("Shell"), (0, v + 0.13, c), (2 * b, 0.27, 2 * b * k))
        for j in range(3):
            o.box(p("Glow"), (b * (j - 1) * 0.6, v + 0.13, c), (b * 0.38, 0.16, 2 * b * k + 0.03))
        o.box(p("Glow"), (0, v + 0.13, c), (2 * b + 0.03, 0.14, b * 0.7))
        ring = [(1, 0, 0), (1, 0.09, 1), (0, 0, 1), (-1, 0.09, 1), (-1, 0, 0), (-1, 0.09, -1), (0, 0, -1), (1, 0.09, -1)]  # coins relevés

        def loop(s, h, curl=1.0):
            return [(u * s, v + h + e * curl * r / 0.72, c + w * s * k) for u, e, w in ring]

        o.loft(p("Cone"), [loop(b * 0.9, 0.24, 0), loop(r, 0.23), loop(r * 0.55, 0.33, 0.2), loop(b * 0.75, 0.4, 0)])
        o.loft(p("Flash"), [loop(r * 1.02, 0.222), loop(r * 1.02, 0.275)], caps=False)  # liseré du toit
    top = -0.5 + 0.385 * 4
    o.lathe(p("Metal"), [(-0.02, 0), (0, 0.07), (0.06, 0.03), (0.12, 0)], o.T((0, top, c)) @ STAND, 6)
    o.lathe(p("Glow"), [(0.08, 0), (0.12, 0.035), (0.2, 0)], o.T((0, top, c)) @ STAND, 6)


def tower(p, rng, at, w: float, d: float, h: float):
    """Gratte-ciel dressé vers +X depuis `at`, fenêtres allumées sur les deux faces."""
    x, y, z = at
    o.box(p("Shell"), (x + h / 2, y, z), (h, w, d))
    band = p("Glow" if rng.random() < 0.6 else "Flash")
    if rng.random() < 0.5:
        o.box(band, (x + h * 0.52, y + rng.uniform(-0.2, 0.2) * w, z), (h * 0.72, w * 0.22, d + 0.03))
    else:
        for k in (0.45, 0.72):
            o.box(band, (x + h * k, y, z), (0.035, w + 0.03, d + 0.03))


def quartier(p):  # quartier flottant : gratte-ciel, enseignes, réacteurs dessous
    rng = random.Random(11)
    hexa = o.rot("Y", 90) @ o.rot("Z", 30)  # +Z local -> +X (haut)
    base = o.T((-0.3, 0, 0.45)) @ Matrix.Diagonal((1, 1, 0.62, 1)) @ hexa
    o.lathe(p("Shell"), [(-0.34, 0), (-0.34, 0.34), (-0.12, 0.8), (0, 0.86), (0.06, 0.86), (0.06, 0)], base, 6)
    o.lathe(p("Glow"), [(-0.08, 0), (-0.08, 0.86), (-0.02, 0.895), (-0.02, 0)], base, 6)
    for y in (-0.36, 0, 0.36):  # réacteurs qui portent le quartier
        o.lathe(p("Metal"), [(-0.5, 0), (-0.5, 0.15), (-0.2, 0.1), (-0.2, 0)], o.T((-0.3, y, 0.45)) @ hexa, 8)
        o.lathe(p("Flash"), [(-0.62, 0), (-0.49, 0.11), (-0.49, 0)], o.T((-0.3, y, 0.45)) @ hexa, 8)
    for y, z, w, d, h in ((0, 0.45, 0.24, 0.26, 1.02), (-0.25, 0.55, 0.2, 0.22, 0.72), (0.26, 0.38, 0.2, 0.22, 0.84), (-0.47, 0.4, 0.2, 0.24, 0.5),
                          (0.5, 0.52, 0.19, 0.22, 0.56), (-0.67, 0.45, 0.15, 0.2, 0.28), (0.68, 0.42, 0.15, 0.18, 0.32), (0.12, 0.78, 0.17, 0.14, 0.52),
                          (-0.14, 0.8, 0.15, 0.13, 0.36), (-0.12, 0.13, 0.18, 0.14, 0.6), (0.14, 0.12, 0.16, 0.13, 0.42), (0.36, 0.76, 0.14, 0.13, 0.26),
                          (-0.37, 0.76, 0.14, 0.13, 0.22)):
        tower(p, rng, (-0.25, y, z), w, d, h)
    o.rod(p("Metal"), (0.7, 0, 0.45), (0.99, 0, 0.45), 0.02, 0.008, 5)  # antenne
    o.box(p("Flash"), (0.28, 0.4, 0.62), (0.34, 0.16, 0.04))  # enseignes
    o.box(p("Glow"), (0.12, -0.42, 0.68), (0.24, 0.2, 0.04))
    o.rod(p("Metal"), (0, 0, -0.02), (0, 0, 0.3), 0.12, 0.12, 8)  # attache à l'axe


def planete(p):  # la planète à anneaux : bandes de nuages, lignes de lumière, trois anneaux penchés, deux lunes
    c = Vector((0, 0, 0.74))
    tilt = o.T(c) @ o.rot("Z", 17) @ o.rot("Y", 90) @ o.rot("Y", -20)  # +Z local : le pôle nord, penché vers la caméra
    for color, *lats in (("Shell", -90, -66, -45), ("Glow", -45, -40), ("Cone", -40, -23, -7), ("Flash", -7, -3), ("Shell", -3, 17),
                         ("Glow", 17, 24), ("Cone", 24, 44), ("Shell", 44, 66, 90)):
        o.lathe(p(color), [(0.64 * math.sin(a), 0.64 * math.cos(a) if abs(a) < 1.57 else 0) for a in map(math.radians, lats)], tilt, 20)
    flat = tilt @ Matrix.Diagonal((1, 1, 0.16, 1))  # anneaux plats
    for color, r, sec in (("Flash", 0.8, 0.07), ("Metal", 0.92, 0.17), ("Glow", 1.05, 0.07)):
        wire(p(color), 0, r, sec, 26, flat)
    for color, at, q in (("Flash", (0.8, -0.52, 1.0), 0.1), ("Glow", (-0.72, 0.6, 1.05), 0.07)):
        o.ball(p(color), at, q, segs=8, rings=4)
    o.rod(p("Metal"), (0, 0, -0.02), (0, 0, 0.2), 0.1, 0.14, 6)  # attache à l'axe


GEARS = [(0, salle), (10, vinyles), (20, ruche), (24, juke), (28, arcade), (32, echoppe), (36, voiture), (40, dirigeable),
         (44, maison), (49, pagode), (54, quartier), (59, planete)]  # premier palier de chaque forme


def grip(p):  # poignée d'un stud de large : tient dans la main à tous les paliers
    m = o.rot("Y", 90)
    o.lathe(p("Shell"), [(-0.5, 0), (-0.5, 0.12), (-0.2, 0.14), (0.2, 0.14), (0.5, 0.12), (0.5, 0)], m, 10)
    for s in (-1, 1):
        o.lathe(p("Metal"), [(s * 0.46, 0), (s * 0.46, 0.2), (s * 0.6, 0.2), (s * 0.6, 0)], m, 10)
        o.lathe(p("Glow"), [(s * 0.4, 0), (s * 0.4, 0.165), (s * 0.46, 0.165), (s * 0.46, 0)], m, 10)


# Les 60 aspects : nom, puis coque, métal, lumière, seconde lumière, membrane (Shell, Metal, Glow, Flash, Cone).
# « - » : lumière éteinte.
C, M, A, V, B, G, T, R, W = "00E5FF", "FF3FD1", "FF8A1F", "9D4DFF", "2F7BFF", "6BFF3A", "1FFFC0", "FF2E63", "EAF6FF"
LOOKS = [
    ("ÉTEINT", "3B3E47", "6E7480", "50545F-", "50545F-", "2E3240"), ("VEILLE", "24262E", "7C8290", A, "50545F-", "2E3240"),
    ("CYAN", "1B1D26", "8791A3", C, C, "2E3240"), ("MAGENTA", "1B1D26", "8791A3", M, M, "2E3240"), ("ACIDE", "1B1D26", "8791A3", G, G, "2E3240"),
    ("ULTRAVIOLET", "1D1830", "8791A3", V, V, "2E3240"), ("ÉLECTRIQUE", "141C33", "8791A3", B, B, "2E3240"), ("SODIUM", "2A1E18", "A08C78", A, A, "2E3240"),
    ("DOUBLE TUBE", "14161D", "A9B4C6", C, M, "2E3240"), ("CHROME", "AEB9CC", "E2E9F4", C, V, "2E3240"),

    ("45 TOURS", "14151B", "8791A3", C, C, "2A2D38"), ("33 TOURS", "14151B", "8791A3", M, C, "2A2D38"), ("HOUSE", "14151B", "8791A3", A, M, "2A2D38"),
    ("TECHNO", "14151B", "8791A3", W, B, "2A2D38"), ("ACID", "14151B", "8791A3", G, V, "2A2D38"), ("TRANCE", "1E1440", "9A8FC0", T, V, "35256B"),
    ("SYNTHWAVE", "3A0F45", "B08AC0", A, M, "5C1B68"), ("HARDSTYLE", "3A0C18", "A88890", W, R, "631527"),
    ("DISQUE D'ARGENT", "B9C3D3", "E8EEF7", C, B, "8E99AC"), ("DISQUE D'OR", "E0A92E", "FFE08A", M, C, "B07D17"),

    ("GRAPPE", "1B1D26", "A9B4C6", C, V, "2E3240"), ("ESSAIM", "2A1E18", "C8AE98", A, R, "2E3240"), ("ALVÉOLES", "141C33", "A9C0E0", T, B, "2E3240"),
    ("RUCHE DORÉE", "D9A233", "FFE9A8", W, M, "2E3240"),

    ("JUKE-BOX", "2B1238", "D9B8E0", M, A, "14101F"), ("DINER", "14383C", "D3E2E2", T, R, "0C1A1C"), ("ROCK", "4A0F1C", "E0C0C8", R, W, "1C080C"),
    ("MILKSHAKE", "E6C6DC", "FFFFFF", C, M, "5A2C50"),

    ("BORNE", "1A1C2B", "A9B4C6", C, M, "0C0D14"), ("PIXEL", "16281C", "A8D0B0", G, V, "08120B"), ("HIGH SCORE", "3A2412", "E8C89A", A, C, "140C06"),
    ("BOSS FINAL", "0E1016", "F0D080", R, W, "1C0610"),

    ("NOUILLES", "2A1E24", "B09A90", A, R, "4A2030"), ("SUSHI", "1E2740", "A9C0E0", C, W, "2C3B66"), ("THÉ AUX PERLES", "35194A", "D9B8E0", M, T, "5C2B7A"),
    ("CANTINE DE MINUIT", "0E1016", "F0D080", V, A, "2C1A44"),

    ("COUPÉ", "24304E", "C9D6EA", C, R, "0C111E"), ("TAXI", "D99A1E", "3A3F4E", W, R, "16130C"), ("PATROUILLE", "D3D9E2", "5C6678", B, R, "0C1428"),
    ("PROTOTYPE", "101018", "E2E9F4", M, V, "2A0F30"),

    ("RÉCLAME", "262A3C", "A9B4C6", C, A, "3E4562"), ("DERNIÈRE HEURE", "3A1420", "C8A8B0", W, R, "5C2032"), ("CROISIÈRE", "D8D4E4", "8A7FA6", V, M, "8E7FC0"),
    ("ZEPPELIN D'OR", "D9A233", "FFE9A8", M, C, "8E6414"),

    ("PAVILLON", "262338", "B9C0D6", "FFC27A", M, "3B2A5E"), ("MAISON BLEUE", "1C2C4E", "A9C0E0", W, C, "24508A"), ("MAISON DE PLAGE", "E0D4C4", "FFFFFF", T, A, "B0502E"),
    ("MAISON HANTÉE", "14161D", "8791A3", G, V, "2A2140"), ("VILLA", "D8D4E4", "FFFFFF", M, C, "5A3A8E"),

    ("PAGODE", "2A1626", "D8B27A", A, M, "3A1F52"), ("PAGODE DE JADE", "12302A", "D8B27A", T, G, "1C5A4A"), ("PAGODE DE GLACE", "D3E2F0", "F4F8FF", C, B, "4A7AB0"),
    ("PAGODE CÉLESTE", "0E1030", "C9B8FF", W, V, "2A2A78"), ("PAGODE D'OR", "3A0C18", "FFE9A8", A, R, "D9A233"),

    ("RUELLE", "1B1D26", "8791A3", C, M, "2E3240"), ("MARCHÉ DE NUIT", "2E1F2A", "A89098", A, R, "2E3240"), ("PORT SPATIAL", "3A4150", "C9D0DC", T, W, "2E3240"),
    ("CENTRE D'AFFAIRES", "141C33", "A9C0E0", B, C, "2E3240"), ("VILLE HAUTE", "D8D4E4", "FFFFFF", M, V, "2E3240"),

    ("PLANÈTE NÉON", "1C1440", "E0C8FF", C, M, "4B1F7A"),
]
PARTS = ("Shell", "Metal", "Glow", "Flash", "Cone")


def tint(tier: int, color: str) -> str:
    return LOOKS[tier][1 + PARTS.index(color)]


def material(color: str, look: str):
    name = f"M_{color}_{look}"
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    metal, rough, lit = FINISH[color]
    hexa = look.rstrip("-")
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = True  # comme Roblox : une face à l'envers se voit
    b = mat.node_tree.nodes["Principled BSDF"].inputs
    b["Base Color"].default_value = o.srgb(hexa)
    b["Metallic"].default_value, b["Roughness"].default_value = metal * 0.6, rough
    if lit and not look.endswith("-"):
        b["Base Color"].default_value = (0, 0, 0, 1)
        b["Emission Color"].default_value, b["Emission Strength"].default_value = o.srgb(hexa), 1.0
    return mat


def build():
    """Têtes (rayon 1) et poignée, dans le repère de l'haltère : axe +X vers l'extérieur de la tête, haut +Z."""
    objs, wrong = [], []
    for i, builder in enumerate([*(g for _, g in GEARS), grip]):
        name = f"Neon_Gear{i:02d}" if i < len(GEARS) else "Neon_Grip"
        parts, tris = {}, 0
        builder(lambda color: parts.setdefault(color, bmesh.new()))
        for color, bm in sorted(parts.items()):
            if name != "Neon_Grip":
                bmesh.ops.transform(bm, matrix=UP, verts=bm.verts)
            relief.mark(bm)
            obj = relief.finish(name + color, bm, 0)
            obj.data.set_sharp_from_angle(angle=math.radians(35))
            obj.data.materials.append(material(color, "808080"))
            tris += relief.tris(obj)
            objs.append(obj)
        verts = [v.co for x in objs if x.name.startswith(name) for v in x.data.vertices]
        far = max(math.hypot(v.y, v.z) for v in verts)
        print(f"{name} rayon {far:.2f} profondeur {min(v.x for v in verts):.2f} à {max(v.x for v in verts):.2f} triangles {tris} {sorted(parts)}")
        if tris > MAX_TRIS or far > 1.2:
            wrong.append(name)
    assert not wrong, f"trop gros ou trop lourd : {', '.join(wrong)}"
    return objs


def montage(objs):
    """Écrit les données du script de pose (repère Roblox du contrat : x = -X, y = Z, z = Y d'ici)."""
    lines = ["-- stylua: ignore start", "local PARTS: { [string]: { number } } = {"]
    for obj in objs:
        co = [v.co for v in obj.data.vertices]
        low, high = (Vector([f(v[i] for v in co) for i in range(3)]) for f in (min, max))
        size, mid = high - low, (high + low) / 2
        lines.append(f"\t{obj.name} = {{ " + ", ".join(f"{v:.4f}" for v in (size.x, size.z, size.y, -mid.x, mid.z, mid.y)) + " },")
    lines += ["}", "local TIERS: { [number]: { any } } = {"]
    for tier, (name, *look) in enumerate(LOOKS):
        paint = ", ".join(f'{c} = "{h.rstrip("-")}{"*" if FINISH[c][2] and h[-1] != "-" else ""}"' for c, h in zip(PARTS, look))
        nums = ", ".join(f"{v:.3f}" for v in (radius(tier), *place(tier), body(tier)))
        lines.append(f'\t[{tier}] = {{ {shape(tier)}, {nums}, {{ {paint} }}, "{name}" }},')
    lines += ["}", "-- stylua: ignore end"]
    path = os.path.join(HERE, "entrainement_neon.luau")
    text = open(path, encoding="utf-8").read()
    head, tail = text.index("-- <données>\n") + len("-- <données>\n"), text.index("-- </données>")
    open(path, "w", encoding="utf-8", newline="\n").write(text[:head] + "\n".join(lines) + "\n" + text[tail:])


# --- Aperçu ----------------------------------------------------------------------------------------------------------
def copy(obj, m, look: str):
    c = obj.copy()
    bpy.context.scene.collection.objects.link(c)
    c.hide_render = False
    c.matrix_world = m
    c.material_slots[0].link = "OBJECT"
    c.material_slots[0].material = material(obj.name[11 if "Gear" in obj.name else 9:], look)
    return c


def solid(name: str, bm, hexa: str, m=o.I):
    obj = relief.finish(name, bm, 0)
    obj.matrix_world = m
    obj.data.materials.append(material("Cone", hexa))
    return obj


def dumbbell(objs, tier: int, m):
    """Monte l'haltère du palier : poignée, bras, axe, deux têtes. Le script de pose fait la même chose dans Studio."""
    r, s = radius(tier), body(tier)
    gap, out, up = place(tier)
    for x in objs:
        if x.name.startswith("Neon_Grip"):
            copy(x, m @ Matrix.Scale(s, 4), tint(tier, x.name[9:]))
        elif x.name.startswith(f"Neon_Gear{shape(tier):02d}"):
            for turn in (0, 180):
                spin = o.rot("Z", turn)
                copy(x, m @ o.T((0, -out, up)) @ spin @ o.T((gap, 0, 0)) @ Matrix.Scale(r, 4), tint(tier, x.name[11:]))
    metal = bmesh.new()
    o.rod(metal, (-gap - 0.05 * r, -out, up), (gap + 0.05 * r, -out, up), max(0.11, 0.07 * r), max(0.11, 0.07 * r), 8)  # axe
    if up > 0:
        for e in (-1, 1):
            o.rod(metal, (e * 0.53 * s, 0, 0), (e * gap * 0.8, -out, up), 0.14 * s, max(0.12 * s, 0.06 * r), 6)
    solid("axe", metal, tint(tier, "Metal"), m)


def player(tier: int, m):
    """Personnage R15 en blocs, les deux bras levés, face à -Y (la caméra du jeu est derrière lui)."""
    bm, s = bmesh.new(), body(tier)
    for c, size in (((0, 0, 3), (2, 1, 2)), ((0, 0, 4.62), (1.2, 1.2, 1.2)), ((-0.52, 0, 1), (0.96, 1, 2)), ((0.52, 0, 1), (0.96, 1, 2))):
        o.box(bm, c, size)
    for e in (-1, 1):
        o.feather(bm, (e * 1.35, 0, 3.6), (e * HAND[0], 0, HAND[1]), 0.8, 0.8, (0, 1, 0))
    solid("joueur", bm, "C2C6D0", m @ Matrix.Scale(s, 4))


def pose(objs, tier: int, m):
    player(tier, m)
    for e in (-1, 1):
        hand = o.T((e * HAND[0] * body(tier), 0, HAND[1] * body(tier)))
        dumbbell(objs, tier, m @ hand @ o.rot("Z", 90 * e))


def frame(tier: int):
    """(demi-largeur, hauteur) de ce que montre le palier."""
    gap, out, up = place(tier)
    r, s = radius(tier), body(tier)
    return HAND[0] * s + out + r * 1.12, max(5.4 * s, HAND[1] * s + up + r * 1.12)


def studio(width: int, height: int):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 16
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.view_settings.view_transform = "Standard"
    if scene.camera is None:
        world = bpy.data.worlds.new("w")
        world.use_nodes = True
        world.node_tree.nodes["Background"].inputs[0].default_value = (0.016, 0.017, 0.032, 1)
        world.node_tree.nodes["Background"].inputs[1].default_value = 1
        scene.world = world
        for angle, energy in (((55, 0, 150), 3.4), ((60, 0, -130), 2.2), ((40, 0, 10), 1.2)):
            sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
            sun.data.energy, sun.rotation_euler = energy, [math.radians(a) for a in angle]
            scene.collection.objects.link(sun)
        scene.camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        scene.camera.data.clip_end = 3000
        scene.collection.objects.link(scene.camera)
    return scene


def shot(path: str, eye, target, lens: float = 35, ortho: float = 0):
    cam = bpy.context.scene.camera
    cam.data.type = "ORTHO" if ortho else "PERSP"
    cam.data.ortho_scale, cam.data.lens = ortho or 1, lens
    cam.location = eye
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def view_60(objs, path: str):
    """Les 60 paliers, chacun cadré comme si la caméra reculait."""
    cell = 10.0
    for tier in range(60):
        half, high = frame(tier)
        k = cell * 0.88 / max(2 * half, high)
        pose(objs, tier, o.T((-(tier % 10) * cell, 0, -(tier // 10) * cell)) @ Matrix.Scale(k, 4) @ o.rot("Z", 14))
    studio(1900, 1160)
    mid = (-cell * 4.5, 0, -cell * 2.05)
    shot(path, (mid[0], 500, mid[2] + 50), mid, ortho=cell * 10.1)


def view_formes(objs, path: str):
    """Les douze formes, de près."""
    for i, tier in enumerate((8, 16, 20, 24, 28, 32, 36, 40, 44, 49, 56, 59)):
        gap, out, up = place(tier)
        m = o.T((-(i % 4) * 3.4, 0, -(i // 4) * 3.0)) @ o.rot("Z", 38) @ Matrix.Scale(1 / radius(tier), 4)
        dumbbell(objs, tier, m @ o.rot("Z", 90) @ o.T((0, out, -up)))
    studio(1900, 1360)
    shot(path, (-5.1, 500, 120), (-5.1, 0, -3.0), ortho=14.6)


def view_echelle(objs, path: str):
    """Le premier palier de chaque forme, à la même échelle."""
    at = 0.0
    for tier, _ in GEARS:
        half = frame(tier)[0]
        at -= half + 1.5
        pose(objs, tier, o.T((at, 0, 0)))
        at -= half + 1.5
    studio(2400, 520)
    shot(path, (at / 2, 500, 40), (at / 2, 0, 15), ortho=-at + 4)


def view_jeu(objs, path: str, tier: int):
    """Comme en jeu : caméra derrière le joueur, dans l'arène (mur à 61 studs du centre, 12 de haut)."""
    pose(objs, tier, o.I)
    ground, wall = bmesh.new(), bmesh.new()
    o.lathe(ground, [(-0.6, 0), (-0.6, 61), (-0.02, 61), (-0.02, 0)], segs=64)
    ring(wall, 0, 12, 61, 63, 24)
    solid("sol", ground, "20222C")
    solid("mur", wall, "2A2D3A")
    half, high = frame(tier)
    far = max(14, 1.55 * max(half, high * 0.9)) + place(tier)[0] + radius(tier)
    studio(1400, 788)
    shot(path, (far * 0.1, far, high * 0.5 + far * 0.12), (0, 0, high * 0.47), 28)


def preview(objs, folder: str, view: str):
    """view : 60, formes, echelle, ou jeu et un numéro de palier (jeu59)."""
    for x in objs:
        x.hide_render = True
    path = os.path.join(folder, f"neon_{view}.png")
    if view.startswith("jeu"):
        view_jeu(objs, path, int(view[3:]))
    else:
        {"60": view_60, "formes": view_formes, "echelle": view_echelle}[view](objs, path)


if __name__ == "__main__":
    assert len(LOOKS) == 60 and all(len(x) == 6 for x in LOOKS), "il faut 60 aspects de 5 couleurs"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    built = build()
    if "--preview" in argv:
        preview(built, *argv[argv.index("--preview") + 1:][:2])
    else:
        montage(built)
        relief.export(built, os.path.join(HERE, "entrainement_Neon.fbx"))
