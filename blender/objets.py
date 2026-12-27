# Objets de décor des cinq arènes (issue #103), à poser autour du terrain, jamais dessus.
#   Sport      : coupe géante sur socle, dirigeable publicitaire, caméra TV sur trépied.
#   Forest     : pierre à runes lumineuses, lanterne sur poteau, cerf-esprit (translucide dans Studio) ;
#                sur le terrain (#135) : bûche moussue, cailloux.
#   Neon       : androïde DJ, scène à turbine, enceintes du mur (pans de 15,5 studs), drone caméra.
#   Gladiator  : statue de gladiateur en marbre, enseigne romaine à l'aigle d'or ;
#                sur le terrain et les murs (#135) : glaive dans le sable, impact de balle.
#   Inferno    : chaîne géante, cage pendue avec son squelette, gargouille aux yeux de braise.
#   Boutique   : la maison-boutique du hub, en arc de cercle (posée par blender/boutique_hub.luau).
#   Podium     : île, socle, cadre de carte, couronne ailée et chiffres du podium du hub (#261).
#   Hub        : lampadaire-lanterne, fontaine à vasque, arches des portails, cadre des classements, dessous rocheux de
#                l'île, bannière, banc, vase taillé, cristaux, îlot volant, brasero, caisses, lambrequin, façade du
#                comptoir (posés par blender/hub.luau).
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
import re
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
    "Pearl": "F3F0F8", "Lilac": "DCD2F5", "Violet": "7B4DFF", "Aura": "B48CFF", "Rock": "6E6390", "Leaf": "5E9E4A",
    "Cloth": "7B4DFF", "Velvet": "4A2A9C", "Lamp": "FFF1D6", "Crystal": "9B6BFF", "Water": "9B8CFF", "Pane": "E6F0FF", "Turf": "2E9E4F",
    "Mist": "E9E4FF", "Carbon": "14161D", "Gun": "3A4150", "Chrome": "8791A3", "Cabinet": "1B1D26", "Cone": "2E3240",
    "Flash": "39FF8A", "Amber": "FF8A1F", "Trim": "F2C14E",
}
# Biseau des arêtes vives par objet (ou objet + couleur) : largeur, ou (largeur, segments) pour un arrondi plus fin.
# 0,06 sinon ; 0 pour les brins d'herbe (trop fins pour un biseau).
BEVEL = {"Blimp": 0.12, "Statue": 0.08, "Gargoyle": 0.08, "Sword": (0.012, 2), "Impact": 0.006, "Log": (0.02, 2),
         "Pebbles": 0, "LogGrass": 0, 
         # Hub : 6 lampadaires, 5 arches… posés en nombre sur téléphone, donc biseau sur les grands volumes seulement.
         "Lamp": 0, "Fountain": 0, "PlayArch": 0, "PlayArchViolet": 0.1,
         "PlayArchPearl": 0.06, "BoardFrame": 0, "BoardFramePearl": 0.08, "Island": 0, "Banner": 0, "Bench": 0,
         "BenchPearl": 0.04, "BenchViolet": 0.1, "CrystalCluster": 0, "Islet": 0, "Brazier": 0,
         "ShopHouse": 0, "SportArch": 0, "ForestArch": 0,
         "NeonArch": 0, "GladiatorArch": 0, "InfernoArch": 0, "InfernoChains": 0,
         "DJRobot": 0, "DJRobotGun": 0.05, "DJDiva": 0, "DJStage": 0,
         "SpeakersLowA": 0, "SpeakersLowB": 0, "SpeakersLowC": 0, "SpeakersHighA": 0, "SpeakersHighB": 0,
         "SpeakersHighC": 0, "SpeakerSide": 0,
         "Garland": 0, "FlowerBox": 0, "InfoPanel": 0, "MistLayer": 0,
         "Block": 0, "Frame": 0, "Crown": 0, "One": 0, "Two": 0, "Three": 0}
# Détails posés à plat sur le terrain ou sur un mur (z = 0 = la surface) : tout ce qui passe dessous est coupé,
# l'objet a l'air enfoncé dans le sable, l'herbe ou le marbre au lieu d'être posé dessus.
BURIED = {"Sword", "Impact", "Log", "Pebbles", "CrystalCluster"}
# Pièces pendues sous une surface (dessous rocheux de l'île du hub) : tout ce qui dépasse au-dessus de z = 0 est coupé.
HUNG = {"IslandRock", "IsletRock"}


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


def cloth(bm, w: float, h: float, thick: float, m=I, waves: float = 1.5, amp: float = 0.12, cols: int = 14,
          tail: float = 0.0):
    """Étoffe qui pend : largeur w sur X, hauteur h vers le bas depuis z = 0, plis de plus en plus marqués en bas.
    tail > 0 : bas fendu en queue d'aronde, la pointe de l'entaille remontée de tail au milieu."""
    rows = 4
    grid = []
    for side in (-1, 1):
        layer = []
        for i in range(rows + 1):
            v = i / rows
            layer.append([bm.verts.new(m @ V((w * (j / cols - 0.5),
                                               amp * (0.25 + v) * math.sin(2 * math.pi * waves * j / cols) + side * thick / 2,
                                               -h * v + tail * v * (1 - abs(2 * j / cols - 1))))) for j in range(cols + 1)])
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


def ground(bm, up: float = 1) -> None:
    """Coupe tout ce qui passe sous z = 0 (la surface du sol ou du mur où l'objet est posé) ; up = -1 : au-dessus."""
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, up),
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
# Formes communes du décor cyberpunk.
def octo(z: float, hx: float, y0: float, y1: float, c: float = 0.3, cx: float = 0.0):
    """Section à 8 pans (rectangle aux coins coupés) à la hauteur z : demi-largeur hx, de y0 (avant) à y1 (arrière)."""
    k = c * min(hx, (y1 - y0) / 2)
    return [(cx + x, y, z) for x, y in ((-hx + k, y0), (hx - k, y0), (hx, y0 + k), (hx, y1 - k), (hx - k, y1),
                                        (-hx + k, y1), (-hx, y1 - k), (-hx, y0 + k))]


def sleeve(bm, p0, p1, secs, c: float = 0.35):
    """Blindage à 8 pans enfilé de p0 à p1 : secs = [(part du trajet, demi-largeur, demi-épaisseur)]."""
    n = (V(p1) - V(p0)).length
    loft(bm, [octo((t - 0.5) * n, hx, -hy, hy, c) for t, hx, hy in secs], along(p0, p1))


def mirrored(outline, s: int):
    return [(s * u, v) for u, v in (outline if s > 0 else reversed(outline))]


def bezier(q, t: float):
    while len(q) > 1:
        q = [a.lerp(b, t) for a, b in zip(q, q[1:])]
    return q[0]


def cable(bm, *pts, r: float = 0.1, steps: int = 6, segs: int = 5):
    """Câble souple : courbe lisse qui part de pts[0], arrive à pts[-1], attirée par les points du milieu."""
    pts = [V(p) for p in pts]
    tine(bm, *[bezier(pts, i / steps) for i in range(steps + 1)], r0=r, r1=r, segs=segs)


# Enceintes : l'avant regarde -Y, le dos est au plan y = 0. (x, z) = coin bas gauche, (w, h) = taille, d = profondeur.
def on_front(x: float, z: float, y: float) -> Matrix:
    return T((x, y, z)) @ rot("X", 90)  # +Z local sort de la façade


def tint(lit: bool | str) -> str:
    return lit if isinstance(lit, str) else "Glow"


def driver(p, x: float, z: float, y: float, r: float, sink: float, segs: int = 16, glow: bool | str = False):
    """Haut-parleur creux : membrane en cône, cache-poussière bombé, saladier en acier, anneau lumineux.
    glow (et lit plus bas) : True = maillage Glow, "Flash" = l'autre groupe, pour deux couleurs par pan."""
    m = on_front(x, z, y)
    lathe(p("Cone"), [(-sink - 0.03, 0), (-0.06, r), (0.04, 0.92 * r), (-0.06, 0.8 * r), (-sink, 0.34 * r),
                      (-sink + 0.14 * r, 0.22 * r), (-sink + 0.19 * r, 0)], m, segs)
    lathe(p("Chrome"), [(-0.02, 0.98 * r), (0.09, r), (0.09, 1.08 * r), (-0.02, 1.12 * r)], m, segs)
    if glow:
        lathe(p(tint(glow)), [(-0.02, 1.13 * r), (0.07, 1.13 * r), (0.07, 1.2 * r), (-0.02, 1.2 * r)], m, segs)


def cabinet(p, x, z, w, h, d, r: float, sink: float = 0.0, segs: int = 16, glow: bool | str = False, color: str = "Cabinet"):
    """Caisson percé d'un haut-parleur de rayon r au milieu, façade chanfreinée."""
    bm, cx, cz, c = p(color), x + w / 2, z + h / 2, 0.09
    sink = sink or min(0.7 * d, 0.45 * r)
    ring = []
    for k in range(segs):  # contour rectangulaire vu depuis le centre
        a = 2 * math.pi * k / segs
        u, v = math.cos(a), math.sin(a)
        t = min(w / 2 / max(abs(u), 1e-6), h / 2 / max(abs(v), 1e-6))
        ring.append([u * t, v * t])
    for sx in (-1, 1):  # les 4 coins exacts
        for sz in (-1, 1):
            near = min(range(segs), key=lambda k: (ring[k][0] - sx * w / 2) ** 2 + (ring[k][1] - sz * h / 2) ** 2)
            ring[near] = [sx * w / 2, sz * h / 2]
    hole = [(r * math.cos(2 * math.pi * k / segs), r * math.sin(2 * math.pi * k / segs)) for k in range(segs)]
    fx, fz = 1 - 2 * c / w, 1 - 2 * c / h
    loops = [[(u, 0, v) for u, v in ring], [(u, -d + c, v) for u, v in ring], [(u * fx, -d, v * fz) for u, v in ring],
             [(u, -d, v) for u, v in hole], [(u, -d + sink, v) for u, v in hole]]
    vs = [[bm.verts.new((cx + a, b, cz + e)) for a, b, e in loop] for loop in loops]
    for a, b in zip(vs, vs[1:] + vs[:1]):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((a[k], b[k], b[k2], a[k2]))
    driver(p, cx, cz, -d, r, sink, segs, glow)


def horn(p, x, z, w, h, d, fins: int = 2, lit: bool | str = False, color: str = "Cabinet"):
    """Pavillon : bouche rectangulaire évasée vers une gorge étroite, ailettes en acier, gorge éclairée ou non."""
    bm, cx, cz, c = p(color), x + w / 2, z + h / 2, 0.09
    rings = [(w / 2, h / 2, 0), (w / 2, h / 2, -d + c), (w / 2 - c, h / 2 - c, -d), (w / 2 - 0.22, h / 2 - 0.22, -d),
             (w * 0.24, h * 0.16, -0.15)]
    loft(bm, [[(cx + sx * a, y, cz + sz * b) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, b, y in rings])
    if lit:
        box(p(tint(lit)), (cx, -0.18, cz), (w * 0.44, 0.08, h * 0.26))
    for i in range(fins):
        u = (i + 1) / (fins + 1) - 0.5
        box(p("Chrome"), (cx + u * w * 0.8, -d * 0.62, cz), (0.07, d * 0.6, h - 0.45))


def grille(p, x, z, w, h, d, bars: int = 6, lit: bool | str = False):
    """Caisson de basses fermé par une grille à lames ; lumière derrière les lames ou non."""
    bm, cx, cz, c = p("Cabinet"), x + w / 2, z + h / 2, 0.09
    rings = [(w / 2, h / 2, 0), (w / 2, h / 2, -d + c), (w / 2 - c, h / 2 - c, -d), (w / 2 - 0.25, h / 2 - 0.25, -d),
             (w / 2 - 0.25, h / 2 - 0.25, -d + 0.35)]
    loft(bm, [[(cx + sx * a, y, cz + sz * b) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, b, y in rings])
    if lit:
        box(p(tint(lit)), (cx, -d + 0.33, cz), (w - 0.9, 0.05, 0.16))
    for i in range(bars):
        box(p("Chrome"), (cx, -d + 0.12, z + 0.25 + (h - 0.5) * (i + 0.5) / bars), (w - 0.5, 0.05, (h - 0.5) / bars * 0.55),
            turn=rot("X", 35))


def rack(p, x, z, w, h, d, units: int = 3):
    """Baie d'amplis : tiroirs en acier, boutons, poignées et petites diodes."""
    box(p("Cabinet"), (x + w / 2, -d / 2 + 0.1, z + h / 2), (w, d - 0.2, h))
    uh = h / units
    for i in range(units):
        zc = z + uh * (i + 0.5)
        box(p("Cone"), (x + w / 2, -d + 0.15, zc), (w - 0.3, 0.2, uh - 0.12))
        for k in range(3):
            disc(p("Chrome"), (x + 0.6 + 0.55 * k, -d, zc), (0, -1, 0), 0.17, 0.22, 8)
        box(p("Glow"), (x + w * 0.62, -d + 0.03, zc), (w * 0.28, 0.06, 0.1))
        for u in (0.14, w - 0.14):
            box(p("Chrome"), (x + u, -d - 0.02, zc), (0.1, 0.25, uh * 0.6))


def line_array(p, x, z, w, h, d, lit: bool | str = False):
    """Élément de line array : deux petits haut-parleurs et un pavillon au milieu."""
    cabinet(p, x, z, h, h, d, h * 0.38, segs=8)
    horn(p, x + h, z, w - 2 * h, h, d * 0.9, fins=3, lit=lit)
    cabinet(p, x + w - h, z, h, h, d, h * 0.38, segs=8)


def brackets(p, x, z, w, h, d):
    """Coins de flight-case en acier."""
    for sx in (0, 1):
        for sz in (0, 1):
            box(p("Chrome"), (x + 0.2 + sx * (w - 0.4), -d, z + 0.2 + sz * (h - 0.4)), (0.42, 0.1, 0.42))


# Les pans du mur font 15,5 de large (les pans se touchent en biais) : bas de 5,2 de haut, haut de 6,4.
def speakers_low_a(p):  # deux caissons de 21 pouces, pavillons empilés
    for x, g in ((0, "Flash"), (5.15, True)):
        cabinet(p, x, 0, 5.1, 5.15, 0.95, 2.12, segs=24, glow=g)
        brackets(p, x, 0, 5.1, 5.15, 0.95)
    horn(p, 10.3, 0, 5.2, 2.7, 0.85, fins=3, lit=True)
    cabinet(p, 10.3, 2.75, 2.57, 2.4, 0.75, 0.95, segs=14)
    cabinet(p, 12.92, 2.75, 2.57, 2.4, 0.75, 0.95, segs=14)


def speakers_low_b(p):  # baffle de quatre, grand caisson à lames, colonne fine
    for i in range(2):
        for j in range(2):
            cabinet(p, 2.6 * i, 2.58 * j, 2.57, 2.55, 0.85, 1.04, segs=14, glow="Flash" if i != j else False)
    grille(p, 5.25, 0, 6.6, 5.15, 0.95, bars=7, lit=True)
    brackets(p, 5.25, 0, 6.6, 5.15, 0.95)
    cabinet(p, 11.9, 0, 3.6, 3.5, 0.8, 1.45, segs=18, glow=True)
    horn(p, 11.9, 3.55, 3.6, 1.6, 0.7, fins=2)


def speakers_low_c(p):  # caisson géant, amplis, paire de graves
    cabinet(p, 0, 0, 6.0, 5.15, 0.95, 2.12, segs=24, glow=True)
    brackets(p, 0, 0, 6.0, 5.15, 0.95)
    for i in range(2):
        cabinet(p, 6.05 + 3.2 * i, 0, 3.15, 3.15, 0.8, 1.3, segs=16, glow="Flash")
    rack(p, 6.05, 3.2, 6.35, 1.95, 0.75, units=3)
    for i in range(3):
        cabinet(p, 12.45, 1.73 * i, 3.05, 1.68, 0.9, 0.68, segs=12)


def speakers_high_a(p):  # médiums, pavillon, rangée de line arrays
    cabinet(p, 0, 0, 3.9, 3.9, 0.8, 1.6, segs=18, glow=True)
    horn(p, 3.95, 0, 3.6, 1.93, 0.9, fins=2)
    horn(p, 3.95, 1.97, 3.6, 1.93, 0.9, fins=2, lit=True)
    for i in range(2):
        for j in range(2):
            cabinet(p, 7.6 + 1.97 * i, 1.97 * j, 1.93, 1.93, 0.7, 0.78, segs=8)
    cabinet(p, 11.58, 0, 3.92, 3.9, 0.85, 1.6, segs=18, glow="Flash")
    for i in range(3):
        line_array(p, 5.18 * i, 3.95 + 0.0, 5.13, 1.2, 0.95 - 0.12 * (i % 2), lit="Flash" if i == 1 else False)
    for i in range(2):
        grille(p, 7.78 * i, 5.2, 7.7, 1.15, 0.75, bars=2, lit=i == 0)


def speakers_high_b(p):  # deux colonnes verticales autour d'un gros médium
    for x in (0, 13.4):
        for j in range(4):
            cabinet(p, x, 1.6 * j, 2.1, 1.55, 0.95, 0.64, segs=8, glow=j == 3)
    cabinet(p, 2.15, 0, 4.4, 4.4, 0.8, 1.85, segs=18)
    rack(p, 2.15, 4.45, 4.4, 1.9, 0.7, units=3)
    horn(p, 6.6, 3.2, 3.3, 3.15, 0.9, fins=2, lit=True)
    cabinet(p, 6.6, 0, 3.3, 3.15, 0.9, 1.32, segs=16)
    grille(p, 9.95, 0, 3.4, 2.4, 0.8, bars=4)
    cabinet(p, 9.95, 2.45, 3.4, 3.9, 0.75, 1.42, segs=16, glow="Flash")


def speakers_high_c(p):  # empilement de tailles mélangées
    grille(p, 0, 0, 5.0, 3.0, 0.9, bars=5, lit=True)
    for i in range(2):
        cabinet(p, 2.52 * i, 3.05, 2.48, 3.3, 0.75, 1.0, segs=14)
    cabinet(p, 5.05, 0, 5.4, 5.15, 0.95, 2.15, segs=22, glow=True)
    line_array(p, 5.05, 5.2, 5.4, 1.15, 0.8)
    for i in range(3):
        horn(p, 10.5, 2.13 * i, 2.5, 2.08, 0.85 - 0.1 * i, fins=1, lit="Flash" if i == 1 else False)
    cabinet(p, 13.05, 0, 2.45, 2.45, 0.75, 1.0, segs=14, glow="Flash")
    cabinet(p, 13.05, 2.5, 2.45, 1.4, 0.9, 0.56, segs=12)
    cabinet(p, 13.05, 3.95, 2.45, 2.4, 0.7, 0.98, segs=14)


def speaker_side(p):  # petite pile à côté d'un canon (3,8 de large)
    cabinet(p, 0, 0, 3.8, 3.4, 0.8, 1.42, segs=16, glow=True)
    horn(p, 0, 3.45, 3.8, 1.7, 0.75, fins=2)


def dj_console(p, wing, core):
    """Console des deux DJ : wing et core sont les lumières des ailes et du centre."""
    carbon, gun, chrome = p("Carbon"), p("Gun"), p("Chrome")
    # --- Console : bloc central et deux ailes tournées vers le robot, façade inclinée, fentes lumineuses.
    front = [(-3.3, 0), (-2.9, 4.5), (-3.05, 4.9), (-0.7, 4.9), (-0.7, 0)]  # profil (y, z)
    for s, m, w in ((0, I, 6.4), (-1, T((-3.2, -0.7, 0)) @ rot("Z", -28) @ T((-1.9, 0.7, 0)), 3.8),
                    (1, T((3.2, -0.7, 0)) @ rot("Z", 28) @ T((1.9, 0.7, 0)), 3.8)):
        loft(carbon, [[(x, y, z) for y, z in front] for x in (-w / 2, w / 2)], m)
        box(gun, (0, -3.12, 0.45), (w - 0.3, 0.35, 0.7), m)  # plinthe
        box(gun, (0, -2.95, 4.35), (w - 0.3, 0.3, 0.55), m)  # bandeau
        box(wing if s else core, (0, -3.03, 3.92), (w - 0.5, 0.14, 0.1), m)
        for k in (-1, 1):  # montants boulonnés
            box(chrome, (k * (w / 2 - 0.28), -3.1, 2.3), (0.22, 0.3, 3.1), m, rot("X", -5))
        n = 2 if s == 0 else 1
        for k in range(n):  # graves dans la façade
            x = (k - (n - 1) / 2) * 2.8
            tilt = m @ T((x, -3.45, 2.3)) @ rot("X", -5) @ rot("X", 90)
            lathe(gun, [(-0.3, 0), (0.02, 1.2), (0.06, 1.1), (0, 0.95), (-0.24, 0.42), (-0.1, 0.24), (-0.06, 0)], tilt, 18)
            lathe(chrome, [(-0.05, 1.18), (0.12, 1.2), (0.12, 1.3), (-0.4, 1.36)], tilt, 18)
            if s:
                lathe(wing, [(-0.4, 1.36), (-0.24, 1.38), (-0.24, 1.46), (-0.4, 1.48)], tilt, 18)
        # Dessus : platine (plateau, anneau, disque) sur les ailes, table de mixage au centre.
        if s:
            box(gun, (0, -1.75, 5.0), (3.2, 2.0, 0.22), m)
            disc(chrome, m @ V((0, -1.8, 5.17)), (0, 0, 1), 0.86, 0.14, 20)
            disc(carbon, m @ V((0, -1.8, 5.27)), (0, 0, 1), 0.74, 0.08, 20)
            band(wing, 0.8, 0.8, 0.07, m @ T((0, -1.8, 5.26)), segs=20, sides=4)
            disc(core, m @ V((0, -1.8, 5.33)), (0, 0, 1), 0.2, 0.05, 10)
        else:
            box(gun, (0, -1.75, 5.05), (3.6, 1.9, 0.3))
            for i in range(6):
                box(wing if i % 2 else core, (-1.35 + 0.54 * i, -1.35, 5.23), (0.12, 0.7, 0.05))
                rod(chrome, (-1.35 + 0.54 * i, -2.25, 5.2), (-1.35 + 0.54 * i, -2.25, 5.38), 0.13, 0.1, 6)


def robot_hand(palm_bm, bone, wrist, tips, s: int, bend: float, scale: float = 1.0):
    """Main : paume, quatre doigts de deux phalanges, pouce. tips = direction des doigts, bend = pliure."""
    palm = T(wrist) @ tips.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Scale(scale, 4)
    box(palm_bm, (0, 0, 0.42), (0.74, 0.32, 0.7), palm)
    for i in range(4):
        u = -0.29 + 0.19 * i
        a, b, c = V((u, 0, 0.74)), V((u * 1.25, -bend * 0.4, 1.16)), V((u * 1.35, -bend * 1.5, 1.5 - 0.08 * abs(i - 1.5)))
        rod(bone, palm @ a, palm @ b, 0.09 * scale, 0.08 * scale, 6)
        rod(palm_bm, palm @ b, palm @ c, 0.085 * scale, 0.05 * scale, 6)
    rod(bone, palm @ V((-s * 0.36, 0, 0.3)), palm @ V((-s * 0.72, -0.12, 0.68)), 0.1 * scale, 0.07 * scale, 6)


def dj_robot(p):
    """Androïde DJ de combat : tête blindée à visière fendue, réacteur, quatre bras, câbles, derrière une console."""
    carbon, gun, chrome, cyan, mag = p("Carbon"), p("Gun"), p("Chrome"), p("Cyan"), p("Magenta")
    dj_console(p, cyan, mag)
    # --- Colonne : vertèbres, vérins.
    for i in range(5):
        lathe(chrome if i % 2 else carbon, [(0, 0), (0, 0.62), (0.12, 0.74), (0.34, 0.74), (0.46, 0.62), (0.46, 0)],
              T((0, 1.5, 4.4 + 0.46 * i)), 10)
    for s in (-1, 1):
        rod(chrome, (s * 1.0, 1.1, 4.2), (s * 1.35, 1.0, 6.4), 0.13, 0.13, 8)
        rod(gun, (s * 1.0, 1.1, 4.2), (s * 1.18, 1.05, 5.4), 0.22, 0.22, 8)
        cable(carbon, (s * 0.7, 0.9, 4.3), (s * 1.9, 0.2, 5.2), (s * 1.2, 0.5, 6.9), r=0.12)
    # --- Torse : coque, pectoraux, côtes, réacteur, col montant.
    loft(carbon, [octo(6.3, 1.15, 0.3, 2.3), octo(7.2, 1.7, -0.1, 2.6), octo(8.8, 2.45, -0.35, 2.8), octo(9.9, 2.3, -0.1, 2.7),
                  octo(10.5, 1.2, 0.4, 2.2)])
    for s in (-1, 1):
        m = T((0, -0.6, 0)) @ rot("Z", s * 9)
        slab(gun, mirrored([(0.34, 8.35), (0.9, 7.95), (2.2, 8.5), (2.42, 9.5), (1.7, 10.05), (0.5, 9.75)], s), 0.42, m)
        slab(gun, mirrored([(0.45, 7.75), (1.0, 7.35), (1.85, 7.85), (2.05, 8.25), (0.95, 7.75)], s), 0.36, m)
        slab(gun, mirrored([(0.4, 7.15), (0.85, 6.75), (1.45, 7.1), (1.6, 7.5), (0.92, 7.15)], s), 0.36,
             T((0, 0.12, 0)) @ m)
        rod(mag, m @ V((s * 0.95, -0.2, 7.86)), m @ V((s * 2.15, -0.2, 8.37)), 0.05, 0.05, 6)  # filet sous le pectoral
        # Col : deux lames hautes qui encadrent la tête, liseré lumineux.
        col = T((s * 0.95, 1.55, 10.2)) @ rot("Z", s * 62) @ rot("X", 12)
        slab(gun, mirrored([(-1.05, 0), (1.05, 0), (1.25, 1.7), (0.3, 2.1), (-1.0, 0.95)], s), 0.2, col)
        rod(cyan, col @ V((s * 0.3, 0, 2.16)), col @ V((-s * 1.0, 0, 1.01)), 0.05, 0.05, 6)
        for i in range(3):  # ouïes d'aération sur le flanc
            box(chrome, (s * (1.95 - 0.16 * i), 0.15 + 0.1 * i, 8.0 - 0.32 * i), (0.5, 0.5, 0.08), turn=rot("Z", s * 35))
        cable(chrome, (s * 1.0, -0.15, 7.0), (s * 1.9, -0.9, 6.3), (s * 2.3, 0.2, 7.2), (s * 2.45, 1.0, 8.6), r=0.09)
    heart = T((0, -0.72, 8.85)) @ rot("X", 90)
    lathe(chrome, [(-0.2, 0.62), (0.16, 0.58), (0.16, 0.44), (-0.1, 0.4)], heart, 12)
    lathe(cyan, [(-0.1, 0), (-0.1, 0.4), (0.08, 0.3), (0.12, 0)], heart, 12)
    for k in range(3):
        box(carbon, (0, -0.9, 8.85), (0.06, 0.06, 0.9), turn=rot("Y", 60 * k))
    # --- Dos : réacteur dorsal, deux ailerons, échappements.
    loft(gun, [octo(7.4, 1.1, 2.4, 3.4), octo(9.6, 1.5, 2.4, 3.7), octo(10.6, 1.0, 2.4, 3.2)])
    for s in (-1, 1):
        slab(carbon, mirrored([(0.5, 9.8), (1.1, 9.8), (2.0, 13.2), (1.6, 13.4)], s), 0.16, T((0, 3.2, 0)))
        rod(mag, (s * 1.12, 3.2, 9.95), (s * 2.0, 3.2, 13.15), 0.05, 0.05, 6)
    # --- Cou et tête (légèrement baissée vers les platines).
    rod(chrome, (0, 1.3, 10.3), (0, 0.9, 11.6), 0.5, 0.42, 10)
    for s in (-1, 1):
        rod(carbon, (s * 0.55, 0.7, 10.3), (s * 0.5, 0.5, 11.5), 0.12, 0.12, 6)
    h = T((0, 0.75, 11.15)) @ rot("X", 9) @ Matrix.Scale(0.84, 4)  # petite tête sur de larges épaules : adulte
    loft(carbon, [octo(0.0, 0.42, -0.95, 0.4), octo(0.5, 0.72, -1.05, 0.75), octo(1.25, 0.95, -1.0, 1.05),
                  octo(2.0, 0.92, -0.82, 1.15), octo(2.55, 0.66, -0.4, 0.95), octo(2.75, 0.3, 0.0, 0.6)], h)
    for s in (-1, 1):  # masque en deux moitiés pliées sur l'arête du nez
        f = h @ T((0, -1.16, 0)) @ rot("Z", s * 20)
        slab(gun, mirrored([(0.0, -0.1), (0.3, -0.12), (0.72, 0.42), (0.86, 1.02), (0.0, 0.78)], s), 0.16, f)
        slab(gun, mirrored([(0.0, 1.12), (0.92, 1.5), (0.9, 1.98), (0.45, 2.3), (0.0, 2.05)], s), 0.2, f)
        slab(mag, mirrored([(0.06, 0.86), (0.9, 1.14), (0.94, 1.4), (0.06, 1.05)], s), 0.1, f)  # visière fendue
        for i in range(3):  # ouïes du menton
            box(carbon, (s * 0.34, -0.1, 0.12 + 0.17 * i), (0.36, 0.06, 0.07), f, rot("Y", -s * 22))
        # Casque : coque, anneau, coussin.
        lathe(gun, [(0, 0), (0, 0.72), (0.3, 0.66), (0.42, 0.5), (0.42, 0)], h @ T((s * 0.88, 0.1, 1.25)) @ rot("Y", s * 90), 12)
        lathe(cyan, [(0.36, 0.52), (0.46, 0.5), (0.46, 0.38), (0.36, 0.36)], h @ T((s * 0.88, 0.1, 1.25)) @ rot("Y", s * 90), 12)
    band(chrome, 1.14, 1.66, 0.2, h @ T((0, 0.1, 1.25)) @ rot("X", 90), segs=12, sides=4, arc=0.5)  # arceau
    for k, (x, z, r) in enumerate(((-0.52, 1.78, 0.17), (-0.86, 1.72, 0.1), (-0.52, 2.12, 0.09))):  # capteurs, d'un seul côté
        disc(chrome, h @ V((x, -1.12 + 0.12 * k, z)), (-0.3, -1, 0.1), r + 0.05, 0.24, 8)
        disc(cyan, h @ V((x - 0.03, -1.24 + 0.12 * k, z + 0.01)), (-0.3, -1, 0.1), r, 0.06, 8)
    for dx, top in ((0.0, 3.9), (0.28, 3.2)):  # antennes, de l'autre côté
        rod(chrome, h @ V((1.22, 0.1 + dx, 1.6)), h @ V((1.42, 0.75 + dx, top)), 0.07, 0.03, 5)
    for i in range(9):  # câbles de la nuque, comme des tresses
        a = math.radians(-64 + 16 * i)
        root = h @ V((0.72 * math.sin(a), 0.35 + 0.65 * math.cos(a), 2.25 - 0.3 * abs(math.sin(a))))
        end = V((2.0 * math.sin(a), 2.35 + 0.8 * math.cos(a), 9.7 - 0.5 * (i % 3)))
        cable(chrome if i % 4 == 2 else carbon, root, root + V((0.7 * math.sin(a), 1.3 * math.cos(a) + 0.2, 0.3)),
              end + V((0.2 * math.sin(a), 0.8, 1.2)), end, r=0.13)
    # --- Bras blindés : l'un levé vers la foule, l'autre sur la platine.
    for s, elbow, wrist, tips in ((-1, V((-4.5, 0.5, 11.3)), V((-4.2, -0.5, 14.3)), V((0.12, -0.25, 1))),
                                  (1, V((4.4, 0.7, 7.7)), V((4.35, -1.35, 5.95)), V((-0.1, -1, -0.35)))):
        sh = V((s * 2.75, 1.2, 9.5))
        ball(chrome, sh, 0.62, segs=12)
        pad = T(sh + V((s * 0.35, 0, 0.35))) @ rot("Y", s * 24)  # épaulière : deux plaques superposées
        loft(gun, [octo(-0.75, 0.85, -1.15, 1.15), octo(0.1, 1.15, -1.3, 1.3), octo(0.7, 0.85, -0.95, 0.95),
                   octo(0.9, 0.35, -0.5, 0.5)], pad)
        loft(carbon, [octo(0.35, 1.25, -1.0, 1.0, cx=s * 0.25), octo(0.75, 1.15, -0.9, 0.9, cx=s * 0.3), octo(1.1, 0.5, -0.45, 0.45, cx=s * 0.3)], pad)
        box(mag, (0, -1.29, 0.02), (1.5, 0.12, 0.1), pad)
        rod(chrome, sh, elbow, 0.26, 0.24, 8)
        sleeve(gun, sh.lerp(elbow, 0.3), sh.lerp(elbow, 0.86), [(0, 0.44, 0.42), (0.35, 0.58, 0.55), (1, 0.42, 0.4)])
        rod(carbon, elbow + V((-0.48, 0, 0)), elbow + V((0.48, 0, 0)), 0.46, 0.46, 12)  # coude
        disc(cyan, elbow + V((s * 0.5, 0, 0)), (s, 0, 0), 0.26, 0.06, 10)
        rod(chrome, elbow, wrist, 0.22, 0.2, 8)
        sleeve(gun, elbow.lerp(wrist, 0.14), elbow.lerp(wrist, 0.9), [(0, 0.44, 0.42), (0.25, 0.66, 0.6), (0.7, 0.5, 0.46), (1, 0.36, 0.34)])
        side = V((s, 0, 0))
        for t in (0.3, 0.45, 0.6):  # plaques boulonnées de l'avant-bras
            box(carbon, elbow.lerp(wrist, t) + V((0, -0.56 + 0.12 * t, 0)), (0.62, 0.16, 0.3),
                turn=(wrist - elbow).to_track_quat("Z", "Y").to_matrix().to_4x4())
        rod(mag, elbow.lerp(wrist, 0.35) + side * 0.62, elbow.lerp(wrist, 0.78) + side * 0.5, 0.05, 0.05, 6)
        cable(carbon, sh + V((s * 0.3, 0.6, 0)), elbow + V((s * 0.6, 1.1, 0.2)), wrist.lerp(elbow, 0.4) + V((0, 0.4, 0)), r=0.1)
        # Main : paume, quatre doigts de deux phalanges, pouce.
        robot_hand(carbon, chrome, wrist, tips, s, 0.16 if s < 0 else 0.3)
    # --- Deux bras mécaniques fins sortis du dos, sur les platines comme des pattes d'araignée.
    for s in (-1, 1):
        a, b, c = V((s * 1.2, 3.1, 9.4)), V((s * 3.7, 3.9, 12.7)), V((s * 6.4, 0.6, 9.6))
        tip = V((s * 5.75, -2.1, 5.75))
        for q0, q1, r0, r1 in ((a, b, 0.24, 0.18), (b, c, 0.18, 0.15), (c, tip, 0.15, 0.09)):
            rod(chrome, q0, q1, r0, r1, 8)
            sleeve(carbon, q0.lerp(q1, 0.18), q0.lerp(q1, 0.7), [(0, 0.2, 0.2), (0.3, 0.34, 0.3), (1, 0.2, 0.2)])
        for q in (b, c):
            ball(gun, q, 0.36, segs=8)
            disc(mag, q + V((0, -0.36, 0)), (0, -1, 0), 0.16, 0.08, 8)
        for k in range(3):  # pince
            t = math.radians(120 * k + 30)
            o = V((math.cos(t), math.sin(t) * 0.7, 0))
            tine(chrome, tip, tip + o * 0.32 + V((0, -0.05, -0.12)), tip + o * 0.2 + V((0, -0.1, -0.5)), r0=0.07, r1=0.03, segs=5)


def oval(z: float, hx: float, y0: float, y1: float, n: int = 16, cx: float = 0.0):
    """Section ovale à la hauteur z : demi-largeur hx, de y0 (avant) à y1 (arrière)."""
    return [(cx + hx * math.cos(a), (y0 + y1) / 2 + (y1 - y0) / 2 * math.sin(a), z)
            for a in (2 * math.pi * k / n for k in range(n))]


def dj_diva(p):
    """Androïde DJ féminine : visage de porcelaine, queue de cheval en câbles, cuirasse claire, éventail de lames."""
    carbon, pearl, chrome, violet, amber = p("Carbon"), p("Pearl"), p("Chrome"), p("Violet"), p("Amber")
    dj_console(p, amber, violet)
    # --- Buste : corps noir ajusté, taille cerclée d'acier, cuirasse claire d'un seul tenant.
    loft(carbon, [oval(4.4, 1.35, 0.0, 2.1), oval(5.6, 1.5, -0.1, 2.2), oval(6.4, 1.2, 0.15, 2.0), oval(7.1, 0.84, 0.4, 1.75),
                  oval(7.9, 1.05, 0.2, 1.85), oval(8.8, 1.42, 0.0, 2.0), oval(9.6, 1.5, 0.2, 1.95), oval(10.1, 0.95, 0.5, 1.75),
                  oval(10.4, 0.5, 0.65, 1.55)])
    for z, w in ((6.75, 1.02), (7.1, 0.9), (7.45, 0.94)):
        loft(chrome, [oval(z - 0.07, w, 1.07 - w * 0.83, 1.07 + w * 0.83), oval(z + 0.07, w, 1.07 - w * 0.83, 1.07 + w * 0.83)])
    # Plastron d'armure : une seule plaque bombée à la poitrine, sans relief anatomique, fermée par un empiècement noir. skin(x, z) = point de sa face avant.
    shell = ((7.75, 1.08, 0.1, 1.9), (8.2, 1.32, -0.16, 2.02), (8.8, 1.58, -0.3, 2.12), (9.35, 1.62, -0.12, 2.1),
             (9.75, 1.42, 0.12, 2.0), (9.95, 1.15, 0.34, 1.85))

    def section(z):
        for lo, hi in zip(shell, shell[1:]):
            if z <= hi[0]:
                break
        return [u + (v - u) * (z - lo[0]) / (hi[0] - lo[0]) for u, v in zip(lo[1:], hi[1:])]

    def bust(x, z):
        d = math.hypot(max(0, abs(x) - 0.5) / 0.85, (z - 8.85) / (1.05 if z > 8.85 else 0.7))
        return 0.48 * max(0, 1 - d * d) ** 1.5 * (1 - 0.14 * math.exp(-(x / 0.3) ** 2))

    def skin(x, z, out=0.0):
        hx, y0, y1 = section(z)
        return V((x, (y0 + y1) / 2 - (y1 - y0) / 2 * math.sqrt(max(0, 1 - (x / hx) ** 2)) - bust(x, z) - out, z))
    rings = []
    for i in range(15):
        z = 7.75 + 2.2 * i / 14
        hx, y0, y1 = section(z)
        turns = [math.pi * k / 8 for k in range(8)] + [math.pi * (1 + k / 28) for k in range(28)]  # dos, puis face plus fine
        rings.append([(hx * math.cos(a), (y0 + y1) / 2 + (y1 - y0) / 2 * math.sin(a) - (bust(hx * math.cos(a), z) if a > math.pi else 0), z)
                      for a in turns])
    loft(pearl, rings)
    panel = []
    for i in range(3, 15):  # empiècement en V, du col au réacteur, aux mêmes hauteurs que la coque
        z, w = 7.75 + 2.2 * i / 14, 0.13 + 0.36 * ((i - 3) / 11) ** 1.3
        xs = [-w, -w / 2, 0, w / 2, w]
        panel.append([(x, skin(x, z).y - 0.06, z) for x in xs] + [(x, skin(x, z).y + 0.12, z) for x in reversed(xs)])
    loft(carbon, panel)
    heart = T(skin(0, 8.12)) @ rot("X", 100)
    lathe(chrome, [(-0.2, 0.36), (0.14, 0.34), (0.14, 0.25), (-0.05, 0.23)], heart, 6)
    lathe(amber, [(-0.05, 0), (-0.05, 0.23), (0.1, 0.17), (0.13, 0)], heart, 6)
    for s in (-1, 1):
        # Filets lumineux : du col, autour du buste, jusqu'au réacteur ; puis vers la taille.
        for pts in (((0.8, 9.92), (1.08, 9.6), (1.24, 9.25), (1.27, 8.9), (1.14, 8.6), (0.88, 8.4), (0.56, 8.3), (0.26, 8.2)),
                    ((0.24, 8.0), (0.48, 7.92), (0.72, 7.77))):
            tine(amber, *[skin(s * x, z, 0.02) for x, z in pts], r0=0.05, r1=0.05, segs=5)
        # Basques : deux lames qui s'ouvrent sur la hanche.
        for k, (turn, h) in enumerate(((62, 2.4), (24, 1.9))):
            m = T((s * (1.05 - 0.35 * k), 0.95 - 0.95 * k, 6.75)) @ rot("Z", s * turn) @ rot("X", -20)
            slab(pearl, mirrored([(-0.5, 0), (0.5, 0), (0.85, -h * 0.75), (0.2, -h), (-0.75, -h * 0.7)], s), 0.12, m)
            rod(violet, m @ V((s * 0.85, -0.02, -h * 0.75)), m @ V((s * 0.2, -0.02, -h)), 0.045, 0.045, 5)
        # Col ouvert : une lame fine de chaque côté du cou.
        col = T((s * 0.62, 1.35, 10.0)) @ rot("Z", s * 58) @ rot("X", 14)
        slab(carbon, mirrored([(-0.8, 0), (0.8, 0), (1.0, 1.25), (0.2, 1.5), (-0.75, 0.6)], s), 0.12, col)
        rod(amber, col @ V((s * 0.2, 0, 1.52)), col @ V((-s * 0.75, 0, 0.62)), 0.04, 0.04, 5)
    # --- Éventail de lames dans le dos : la silhouette se lit depuis le terrain.
    for s in (-1, 1):
        for k, (a, L) in enumerate(((22, 4.6), (44, 4.2), (66, 3.6), (88, 2.9))):
            m = T((s * 0.55, 2.35 + 0.1 * k, 9.2)) @ rot("Y", s * a)
            slab(carbon, mirrored([(-0.12, 0.5), (0.2, 0.5), (0.42, L * 0.7), (0.0, L), (-0.2, L * 0.62)], s), 0.1, m)
            rod(violet if k % 2 else amber, m @ V((-s * 0.2, -0.06, L * 0.62)), m @ V((0, -0.06, L)), 0.05, 0.03, 5)
            rod(chrome, m @ V((0, 0, 0)), m @ V((0, 0, 1.0)), 0.12, 0.08, 6)
    loft(chrome, [oval(8.6, 0.6, 1.9, 2.6, 8), oval(9.2, 0.8, 1.9, 2.75, 8), oval(9.8, 0.5, 1.8, 2.5, 8)])
    # --- Cou fin et tête, un peu penchée vers la main qui tient le casque.
    rod(chrome, (0, 1.05, 10.2), (0, 0.85, 11.3), 0.3, 0.27, 10)
    for s in (-1, 1):
        rod(carbon, (s * 0.42, 0.95, 10.2), (s * 0.24, 0.6, 11.25), 0.08, 0.08, 6)
    h = T((0, 0.75, 10.95)) @ rot("Y", -9) @ rot("X", 5)
    loft(pearl, [oval(0.0, 0.2, -0.74, -0.3), oval(0.12, 0.33, -0.8, -0.05), oval(0.42, 0.52, -0.82, 0.35), oval(0.85, 0.67, -0.82, 0.6),
                 oval(1.3, 0.73, -0.8, 0.75), oval(1.75, 0.7, -0.68, 0.75), oval(2.1, 0.5, -0.4, 0.6), oval(2.25, 0.2, -0.05, 0.3)], h)
    loft(pearl, [[(-0.05, -0.76, 1.3), (0.05, -0.76, 1.3), (0.0, -0.83, 1.3)],  # arête du nez
                 [(-0.12, -0.78, 0.86), (0.12, -0.78, 0.86), (0.0, -1.0, 0.88)], [(-0.05, -0.8, 0.78), (0.05, -0.8, 0.78), (0.0, -0.86, 0.78)]], h)
    for s in (-1, 1):
        f = h @ T((0, -0.8, 0)) @ rot("Z", s * 24)
        slab(carbon, mirrored([(0.1, 1.14), (0.42, 1.04), (0.86, 1.3), (0.8, 1.46), (0.4, 1.38)], s), 0.1, f)  # fard en pointe
        slab(violet, mirrored([(0.18, 1.17), (0.42, 1.12), (0.68, 1.28), (0.4, 1.29)], s), 0.16, f)  # oeil
        slab(carbon, mirrored([(0.0, 0.52), (0.09, 0.58), (0.24, 0.5), (0.0, 0.42)], s), 0.12, h @ T((0, -0.82, 0)) @ rot("Z", s * 14))  # lèvres
        rod(chrome, h @ V((s * 0.5, -0.62, 0.98)), h @ V((s * 0.36, -0.72, 0.28)), 0.02, 0.02, 4)  # joint de la joue
        ear = h @ T((s * 0.72, 0.05, 1.15)) @ rot("Y", s * 90)
        lathe(pearl, [(0, 0), (0, 0.56), (0.24, 0.5), (0.32, 0.36), (0.32, 0)], ear, 14)
        lathe(amber, [(0.27, 0.4), (0.36, 0.38), (0.36, 0.28), (0.27, 0.26)], ear, 14)
    # --- Coiffure : calotte noire, mèches sur le côté du visage, haute queue de cheval en câbles.
    loft(carbon, [oval(0.75, 0.6, 0.1, 0.95), oval(1.2, 0.8, 0.0, 1.05), oval(1.62, 0.84, -0.1, 1.08), oval(1.8, 0.82, -0.82, 1.06),
                  oval(2.15, 0.66, -0.66, 0.95), oval(2.42, 0.32, -0.25, 0.65)], h)
    band(chrome, 0.98, 1.36, 0.1, h @ T((0, 0.05, 1.15)) @ rot("X", 90), segs=14, sides=4, arc=0.5)  # arceau du casque
    for k in range(5):  # frange balayée d'un côté
        a, b, c = V((-0.35 + 0.05 * k, -0.6, 2.25)), V((0.4 + 0.1 * k, -1.15 + 0.08 * k, 2.1)), V((0.78 + 0.04 * k, -0.72 + 0.12 * k, 1.1 - 0.28 * k))
        cable(violet if k == 3 else carbon, h @ a, h @ b, h @ c, r=0.09)
    knot = h @ V((0, 0.95, 2.2))
    up = (h.to_3x3() @ V((0, 0.6, 1))).normalized()
    rod(chrome, knot - up * 0.2, knot + up * 0.35, 0.4, 0.34, 12)
    rod(amber, knot + up * 0.02, knot + up * 0.14, 0.42, 0.41, 12)
    rng = random.Random(7)
    for i in range(22):
        a, q = 2.4 * i, 0.27 * math.sqrt((i + 0.5) / 22)
        o = V((q * math.cos(a), q * math.sin(a), 0))
        spread = V((rng.uniform(-0.55, 0.55), rng.uniform(-0.4, 0.4), rng.uniform(-1.3, 0.8)))
        root, end = knot + up * 0.3 + o, V((3.5, 2.6, 8.0)) + spread
        pts = [root, root + up * 1.9 + o * 3, V((2.9, 2.6, 14.6)) + o * 5, V((4.3, 2.4, 11.0)) + o * 5 + spread * 0.5, end]
        path = [bezier(pts, t / 9) for t in range(10)]
        tine({0: violet, 3: amber}.get(i % 6, carbon), *path, r0=0.15, r1=0.05, segs=5)
    # --- Bras : une main sur le casque, l'autre sur la platine.
    for s, elbow, wrist, tips in ((-1, V((-3.65, -0.1, 10.15)), V((-1.95, 0.35, 11.75)), V((0.75, 0.25, 0.55))),
                                  (1, V((3.2, 0.7, 7.6)), V((4.2, -1.2, 6.0)), V((-0.05, -1, -0.3)))):
        sh = V((s * 1.78, 1.05, 9.55))
        ball(chrome, sh, 0.4, segs=12)
        pad = T(sh + V((s * 0.18, 0, 0.18))) @ rot("Y", s * 32)  # épaulière : coque lisse et pointe
        loft(pearl, [oval(-0.45, 0.56, -0.62, 0.62, 12), oval(0.05, 0.66, -0.72, 0.72, 12), oval(0.4, 0.5, -0.55, 0.55, 12), oval(0.58, 0.18, -0.2, 0.2, 12)], pad)
        slab(carbon, mirrored([(-0.2, 0.55), (0.5, 0.35), (1.5, 1.15), (0.55, 0.85)], s), 0.36, pad)
        rod(violet, pad @ V((s * 0.5, -0.2, 0.36)), pad @ V((s * 1.45, -0.2, 1.1)), 0.04, 0.03, 5)
        rod(chrome, sh, elbow, 0.17, 0.15, 8)
        fr, n = along(sh, elbow), (elbow - sh).length
        loft(carbon, [oval((t - 0.5) * n, w, -w, w, 10) for t, w in ((0.2, 0.3), (0.45, 0.34), (0.9, 0.24))], fr)
        ball(chrome, elbow, 0.27, segs=10)
        fr, n = along(elbow, wrist), (wrist - elbow).length
        loft(pearl, [oval((t - 0.5) * n, w, -w, w, 12) for t, w in ((0.1, 0.27), (0.35, 0.4), (0.7, 0.31), (0.9, 0.24))], fr)
        for t, w in ((0.24, 0.39), (0.8, 0.3)):
            loft(amber, [oval((t - 0.5) * n + e, w, -w, w, 12) for e in (-0.035, 0.035)], fr)
        rod(chrome, elbow.lerp(wrist, 0.85), wrist, 0.17, 0.14, 8)
        robot_hand(carbon, chrome, wrist, tips, s, 0.5 if s < 0 else 0.25, 0.82)


def dj_stage(p):
    """Scène industrielle : plateau, turbine à anneau lumineux derrière le DJ, tours de treillis, line arrays, câbles."""
    carbon, gun, chrome, cyan, mag = p("Carbon"), p("Gun"), p("Chrome"), p("Cyan"), p("Magenta")
    q = lambda c: {"Cabinet": carbon, "Cone": gun, "Glow": mag}.get(c) or p(c)  # enceintes : mêmes couleurs que la scène
    F = 1.5  # dessus du plateau
    # Plateau aux coins coupés, rive en acier, filet lumineux, poutres et vérins dessous.
    deck = [(-12, 5.5), (-12, -3.8), (-10, -5.5), (10, -5.5), (12, -3.8), (12, 5.5)]
    loft(carbon, [[(x, y, z) for x, y in deck] for z in (F - 0.9, F)])
    loft(gun, [[(x * 0.97, y * 0.97, z) for x, y in deck] for z in (0, F - 0.9)])
    for a, b in ((deck[1], deck[2]), (deck[2], deck[3]), (deck[3], deck[4])):
        a, b = V((*a, F - 0.12)), V((*b, F - 0.12))
        rod(cyan, a, b, 0.09, 0.09, 6)
        rod(chrome, a - V((0, 0, 0.5)), b - V((0, 0, 0.5)), 0.12, 0.12, 6)
    for x in (-10, -5, 0, 5, 10):  # échafaudage sous le plateau, derrière le haut de la tribune
        for y in (-4.6, 4.6):
            rod(chrome, (x, y, -5.5), (x, y, 0), 0.2, 0.2, 6)
        if x < 10:
            rod(chrome, (x, -4.6, -5.5), (x + 5, -4.6, 0), 0.1, 0.1, 5)
            rod(chrome, (x + 5, -4.6, -5.5), (x, -4.6, 0), 0.1, 0.1, 5)
    for i in range(9):  # grille de façade
        box(chrome, (-8.8 + 2.2 * i, -5.42, 0.32), (1.5, 0.12, 0.1))
    # Turbine : couronne en acier, anneau lumineux, moyeu, pales vrillées, grille en croix.
    hub, R = V((0, 4.6, 11.6)), 7.0
    face = T(hub) @ rot("X", 90)
    lathe(gun, [(-0.8, R), (0.5, R), (0.7, R + 0.25), (0.7, R + 0.9), (0.4, R + 1.2), (-0.8, R + 1.2), (-0.8, R)], face, 40)
    lathe(mag, [(0.66, R + 0.36), (0.82, R + 0.4), (0.82, R + 0.62), (0.66, R + 0.66)], face, 40)
    lathe(chrome, [(-0.6, 0), (-0.6, 1.4), (0.4, 1.3), (0.8, 0.8), (0.8, 0)], face, 16)
    lathe(cyan, [(0.78, 0.62), (0.9, 0.6), (0.9, 0.42), (0.78, 0.4)], face, 16)
    for k in range(7):
        m = face @ rot("Z", 360 / 7 * k)
        rings = [[(r * math.cos(t0), r * math.sin(t0), z0 - 0.06), (r * math.cos(t1), r * math.sin(t1), z1 - 0.06),
                  (r * math.cos(t1), r * math.sin(t1), z1 + 0.06), (r * math.cos(t0), r * math.sin(t0), z0 + 0.06)]
                 for r, t0, t1, z0, z1 in ((1.2, 0.0, 0.6, -0.4, 0.2), (4.0, 0.12, 0.62, -0.35, 0.05), (6.8, 0.3, 0.68, -0.3, -0.1))]
        loft(carbon, rings, m)
    for k in range(8):  # boulons de la couronne
        a = math.radians(45 * k + 22.5)
        box(chrome, (0, 0, 0.72), (0.5, 0.5, 0.2), face @ rot("Z", math.degrees(a)) @ T((R + 0.55, 0, 0)))
    for x in (-3.4, 3.4):  # pieds de la turbine
        rod(gun, (x * 1.5, 4.6, F), (x, 4.6, hub.z - 6.6), 0.4, 0.35, 8)
    # Tours de treillis et poutre du haut.
    H = 19.0

    def truss(a, b, w: float, n: int):
        a, b = V(a), V(b)
        fr = along(a, b)
        L = (b - a).length
        for u in (-w / 2, w / 2):
            for v in (-w / 2, w / 2):
                rod(chrome, fr @ V((u, v, -L / 2)), fr @ V((u, v, L / 2)), 0.11, 0.11, 5)
        for i in range(n):
            z0, z1, f = -L / 2 + L * i / n, -L / 2 + L * (i + 1) / n, 1 if i % 2 else -1
            for g in (-w / 2, w / 2):
                rod(chrome, fr @ V((-f * w / 2, g, z0)), fr @ V((f * w / 2, g, z1)), 0.06, 0.06, 4)
                rod(chrome, fr @ V((g, f * w / 2, z0)), fr @ V((g, -f * w / 2, z1)), 0.06, 0.06, 4)
    for s in (-1, 1):
        truss((s * 9.6, 3.6, F), (s * 9.6, 3.6, H), 1.1, 9)
        rod(cyan if s < 0 else mag, (s * 9.6, 3.6, F + 1), (s * 9.6, 3.6, H - 1), 0.16, 0.16, 6)  # tube dans la tour
        # Line array courbé, pendu devant la tour.
        z, tilt = 17.6, -4.0
        pos = V((s * 9.6, 1.6, z))
        for i in range(7):
            tilt += 1.2 + 1.4 * i * 0.6
            m = T(pos) @ rot("X", tilt)
            loft(carbon, [octo(-1.2, 1.8, -0.9, 0.7, 0.25), octo(-0.12, 1.8, -1.0, 0.8, 0.25)], m)
            box(gun, (0, -1.0, -0.66), (3.0, 0.14, 0.72), m)
            box(chrome, (0, -1.09, -0.66), (0.5, 0.08, 0.6), m)
            for u in (-1, 1):
                box(cyan, (u * 1.62, -0.98, -0.66), (0.1, 0.1, 0.7), m)
            pos = m @ V((0, 0, -1.2))
        rod(chrome, (s * 9.6, 1.6, 17.5), (s * 9.6, 1.6, H + 0.4), 0.09, 0.09, 5)
        # Caissons de basses posés de chaque côté de la console.
        for j in range(2):
            sub = {c: bmesh.new() for c in ("Cabinet", "Cone", "Chrome", "Glow")}
            cabinet(sub.get, 0, 0, 3.4, 2.9, 2.6, 1.2, sink=0.5, segs=16, glow=j == 0)
            for c, bm in sub.items():
                bmesh.ops.transform(bm, matrix=T((s * 8.6 - 1.7, -1.1, F + 2.95 * j)) @ rot("Z", s * 8), verts=bm.verts)
                relief.join(q(c), bm)
        # Câbles qui pendent du treillis et filent au sol.
        cable(carbon, (s * 9.2, 3.2, H - 0.4), (s * 6, 3.4, 12), (s * 7.4, 2.4, 20), (s * 4.2, 4.0, H - 0.2), r=0.13, steps=9)
        cable(carbon, (s * 9.0, 3.0, 15), (s * 5.5, 2.6, 8), (s * 7.8, 2.0, F + 0.1), r=0.16, steps=8)
        cable(gun, (s * 7.4, 0.8, F + 0.1), (s * 5.4, -1.0, F), (s * 7.4, -3.6, F + 0.1), (s * 4.6, -4.6, F + 0.1), r=0.14, steps=9)
        # Lampes d'arrière : trois tubes verticaux de hauteurs différentes entre la turbine et la tour.
        rod(gun, (s * 11.4, 4.6, F), (s * 11.4, 4.6, 13.5), 0.2, 0.2, 6)
        rod(mag if s < 0 else cyan, (s * 11.4, 4.35, F + 1.5), (s * 11.4, 4.35, 13), 0.12, 0.12, 6)
    truss((-9.6, 3.6, H + 0.4), (9.6, 3.6, H + 0.4), 1.1, 11)
    for i in range(5):  # projecteurs sous la poutre
        c = V((-6.4 + 3.2 * i, 3.0, H - 0.8))
        m = T(c) @ rot("X", -38)
        lathe(carbon, [(0.6, 0), (0.6, 0.35), (0.2, 0.5), (-0.7, 0.55), (-0.7, 0.45)], m, 10)
        disc(cyan if i % 2 else mag, m @ V((0, 0, -0.62)), m.to_3x3() @ V((0, 0, 1)), 0.45, 0.08, 10)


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


# --- Hub ---------------------------------------------------------------------------------------------------------------
def arcade(bm, r0: float, r1: float, depth: float, m=I, segs: int = 20, arc: float = 0.5):
    """Voûte : part d'anneau entre les rayons r0 et r1 dans le plan XZ (de +X vers -X par le haut), épaisse de depth."""
    rings = []
    for i in range(segs + 1):
        t = 2 * math.pi * arc * i / segs
        c, s = math.cos(t), math.sin(t)
        rings.append([(r0 * c, -depth / 2, r0 * s), (r1 * c, -depth / 2, r1 * s),
                      (r1 * c, depth / 2, r1 * s), (r0 * c, depth / 2, r0 * s)])
    loft(bm, rings, m)


def arc_xz(bm, r: float, sec: float, m=I, segs: int = 20, sides: int = 8):
    """Jonc en demi-cercle de rayon r dans le plan XZ, de +X vers -X par le haut : liseré d'arche."""
    band(bm, r, r, sec, m @ rot("X", 90), segs=segs, sides=sides, arc=0.5)


def crystal(bm, p0, p1, r: float, tip: float = 0.3):
    """Cristal : prisme à six pans de p0 vers p1, taillé en pointe sur la dernière part `tip` de sa longueur."""
    p0, p1 = V(p0), V(p1)
    q = p0 + (p1 - p0) * (1 - tip)
    rod(bm, p0, q, r * 0.85, r, 6)
    rod(bm, q, p1, r, 0.01, 6)


def star(bm, c, r: float, thick: float, m=I, points: int = 5, inner: float = 0.45):
    """Étoile plate dans le plan XZ, pointe en haut, épaisse de thick sur Y."""
    pts = [((r if k % 2 == 0 else r * inner) * math.cos(math.pi / 2 + math.pi * k / points),
            (r if k % 2 == 0 else r * inner) * math.sin(math.pi / 2 + math.pi * k / points)) for k in range(2 * points)]
    slab(bm, pts, thick, m @ T(c))


def facing(c, d) -> Matrix:
    """Repère posé en c dont +Y regarde dans la direction d (une plaque de slab() tournée vers d)."""
    return T(c) @ V(d).to_track_quat("Y", "Z").to_matrix().to_4x4()


def arch_pts(x0: float, x1: float, zs: float, rise: float, n: int = 14):
    """Points [(x, z)] d'un arc surbaissé (demi-ellipse) de (x0, zs) à (x1, zs), haut de rise : vitrine, porte."""
    cx, a = (x0 + x1) / 2, (x1 - x0) / 2
    return [(cx - a * math.cos(math.pi * i / n), zs + rise * math.sin(math.pi * i / n)) for i in range(n + 1)]


def sub(p, builder, m, salt: int = 0):
    """Ajoute un objet tout fait (planter, crates…) à l'objet en cours, déplacé par m : mêmes couleurs, mêmes maillages.
    salt : pour fondre à part la peau de chaque copie (sinon toutes les copies se partagent son budget de triangles)."""
    parts = {}
    builder(lambda color, fuse=None: parts.setdefault((color, fuse), bmesh.new()))
    for (color, fuse), bm in parts.items():
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        relief.join(p(color) if fuse is None else p(color, (fuse[0], fuse[1] - salt) + tuple(fuse[2:])), bm)


def lamp(p):
    pearl, gold, glow = p("Pearl"), p("Gold"), p("Lamp")
    box(pearl, (0, 0, 0.15), (1.6, 1.6, 0.3))  # plinthe : 1,6 stud de large, repère d'échelle de objets_hub.luau
    lathe(pearl, [(0.3, 0), (0.3, 0.74), (0.42, 0.74), (0.5, 0.64), (0.62, 0.6), (0.9, 0.48), (1.25, 0.4),
                  (1.5, 0.36), (1.6, 0.34), (1.6, 0)], segs=16)  # pied galbé
    rod(pearl, (0, 0, 1.6), (0, 0, 9.6), 0.3, 0.24, 12)  # fût
    for k in range(8):  # cannelures en relief
        a = 2 * math.pi * (k + 0.5) / 8
        rod(pearl, (0.28 * math.cos(a), 0.28 * math.sin(a), 2.0), (0.235 * math.cos(a), 0.235 * math.sin(a), 9.1),
            0.05, 0.045, 6)
    for zz, r in ((1.78, 0.37), (5.6, 0.33), (9.3, 0.3)):  # bagues
        band(gold, r, r, 0.12, T((0, 0, zz)), segs=12, sides=6)
    lathe(gold, [(9.45, 0), (9.45, 0.3), (9.6, 0.36), (9.75, 0.5), (9.9, 0.66), (10.08, 0.72), (10.08, 0)], segs=16)
    for k in range(4):  # consoles en volute sous la lanterne
        a = math.pi / 4 + math.pi * k / 2
        d = V((math.cos(a), math.sin(a), 0))
        tine(gold, d * 0.24 + V((0, 0, 8.3)), d * 0.5 + V((0, 0, 8.8)), d * 0.66 + V((0, 0, 9.4)),
             d * 0.62 + V((0, 0, 9.95)), r0=0.07, r1=0.045)
        ball(gold, d * 0.4 + V((0, 0, 8.45)), 0.09, segs=6)
    bmesh.ops.create_cone(glow, cap_ends=True, segments=6, radius1=0.62, radius2=0.72, depth=1.4,
                          matrix=T((0, 0, 10.8)))  # vitres
    rod(gold, (0, 0, 10.05), (0, 0, 10.2), 0.78, 0.78, 6)  # cadre bas
    rod(gold, (0, 0, 11.45), (0, 0, 11.6), 0.86, 0.86, 6)  # cadre haut
    for k in range(6):  # montants aux coins
        a = 2 * math.pi * k / 6
        rod(gold, (0.68 * math.cos(a), 0.68 * math.sin(a), 10.15), (0.78 * math.cos(a), 0.78 * math.sin(a), 11.5),
            0.05, 0.05, 6)
        ball(gold, (0.98 * math.cos(a), 0.98 * math.sin(a), 11.62), 0.08, segs=6)  # pointes du toit
    bmesh.ops.create_cone(gold, cap_ends=True, segments=6, radius1=0.98, radius2=0.18, depth=0.6,
                          matrix=T((0, 0, 11.9)))  # toit
    rod(gold, (0, 0, 12.2), (0, 0, 12.36), 0.2, 0.2, 10)
    ball(gold, (0, 0, 12.5), 0.15)
    rod(gold, (0, 0, 12.6), (0, 0, 13.0), 0.06, 0.01, 6)


def fountain(p):
    pearl, gold, water = p("Pearl"), p("Gold"), p("Water")
    # Grand bassin : marche, paroi, rebord arrondi, eau à 1,6 (comme l'ancien Water de hub.luau).
    lathe(pearl, [(0, 0), (0, 7.35), (0.3, 7.35), (0.3, 7.05), (0.4, 6.95), (1.45, 6.95), (1.55, 7.1), (1.75, 7.2),
                  (1.9, 7.1), (1.95, 6.9), (1.95, 6.45), (1.85, 6.35), (1.5, 6.35), (1.5, 0)], segs=24)
    disc(water, (0, 0, 1.62), (0, 0, 1), 6.36, 0.16, 24)
    band(gold, 6.68, 6.68, 0.16, T((0, 0, 1.97)), segs=24, sides=4)  # filet d'or sur le rebord
    band(gold, 7.2, 7.2, 0.1, T((0, 0, 0.33)), segs=24, sides=4)  # filet sur la marche
    for k in range(8):
        deg = 45 * k
        box(pearl, (7.0, 0, 0.925), (0.22, 0.6, 1.05), m=rot("Z", deg))  # pilastres
        a = math.radians(deg + 22.5)
        n = V((math.cos(a), math.sin(a), 0))
        disc(gold, n * 6.98 + V((0, 0, 0.92)), n, 0.24, 0.08, 12)  # médaillons
    # Vasque haute sur son pied, avec son eau.
    lathe(pearl, [(1.5, 0), (1.5, 1.05), (1.68, 1.05), (1.78, 0.85), (2.0, 0.62), (2.6, 0.5), (3.1, 0.52),
                  (3.35, 0.66), (3.45, 0)], segs=16)
    band(gold, 0.53, 0.53, 0.1, T((0, 0, 2.75)), segs=12, sides=6)
    lathe(pearl, [(3.35, 0), (3.35, 0.7), (3.5, 1.3), (3.75, 2.0), (4.0, 2.5), (4.22, 2.72), (4.32, 2.7),
                  (4.32, 2.5), (4.05, 2.42), (4.05, 0)], segs=24)
    for k in range(12):  # godrons sous la vasque
        a = 2 * math.pi * k / 12
        d = V((math.cos(a), math.sin(a), 0))
        rod(pearl, d * 1.32 + V((0, 0, 3.47)), d * 2.42 + V((0, 0, 3.97)), 0.1, 0.16, 6)
    disc(water, (0, 0, 4.1), (0, 0, 1), 2.44, 0.12, 24)
    band(gold, 2.66, 2.66, 0.1, T((0, 0, 4.34)), segs=24, sides=4)
    # Colonnette, coupe d'or et griffes qui tiennent l'orbe (Orb de hub.luau : boule de 3,4 à 7,6).
    rod(pearl, (0, 0, 4.0), (0, 0, 5.55), 0.36, 0.3, 12)
    band(gold, 0.36, 0.36, 0.1, T((0, 0, 4.4)), segs=12, sides=6)
    lathe(gold, [(5.45, 0), (5.45, 0.32), (5.62, 0.42), (5.9, 0.66), (6.12, 0.9), (6.28, 1.08), (6.28, 0)], segs=16)
    for k in range(6):
        a = 2 * math.pi * (k + 0.5) / 6
        d = V((math.cos(a), math.sin(a), 0))
        tine(gold, d * 1.0 + V((0, 0, 6.2)), d * 1.72 + V((0, 0, 6.95)), d * 1.8 + V((0, 0, 7.65)),
             d * 1.6 + V((0, 0, 8.3)), r0=0.16, r1=0.05)
        ball(gold, d * 1.6 + V((0, 0, 8.3)), 0.06, segs=6)


# --- Portails d'arène, un par carte ------------------------------------------------------------------------------------
# z = 0 : le sol. Chaque portail apporte son socle (0,6 de haut, 11 × 4) qui remplace le Base de hub.luau (caché).
# Ouverture laissée libre pour le voile Glow : x ±3 jusqu'à z = SPRING, puis demi-cercle de rayon 3 centré en (0, SPRING).
# La pierre de l'arène (Gem, carré de 1,1 tourné de 45°) est posée par le code en (0, -1,05, 10,35) : rien devant elle,
# un appui derrière à y ≈ -0,8. Fond et devant à la même distance de y = 0 : la pose centre l'objet sur son milieu.
SPRING = 6.6


def sport_arch(p):
    """Stade : pelouse tracée, pylônes et arc en treillis, projecteurs, tableau d'affichage surmonté d'un ballon."""
    turf, white, dark, lamp, steel = p("Turf"), p("White"), p("Dark"), p("Lamp"), p("Steel")
    box(turf, (0, 0, 0.3), (11, 4, 0.6))
    for c, s in (((0, 1.8, 0.62), (10.6, 0.12, 0.05)), ((0, -1.8, 0.62), (10.6, 0.12, 0.05)),
                 ((5.24, 0, 0.62), (0.12, 3.7, 0.05)), ((-5.24, 0, 0.62), (0.12, 3.7, 0.05)),
                 ((0, 0, 0.62), (0.12, 3.7, 0.05))):
        box(white, c, s)  # lignes du terrain
    band(white, 1.2, 1.2, 0.1, T((0, 0, 0.62)), segs=20, sides=4)  # rond central
    for s in (-1, 1):
        cx = s * 3.8
        corners = [(cx + dx, dy) for dx, dy in ((-0.65, -0.65), (0.65, -0.65), (0.65, 0.65), (-0.65, 0.65))]
        for x, y in corners:
            rod(white, (x, y, 0.6), (x, y, SPRING), 0.11, 0.11, 6)
        for k in range(6):  # pylône en treillis : ceintures et diagonales en zigzag
            z = 0.6 + 1.2 * k
            for i in range(4):
                a, b = corners[i], corners[(i + 1) % 4]
                rod(white, (*a, z), (*b, z), 0.06, 0.06, 4)
                if k < 5:
                    a, b = (a, b) if k % 2 else (b, a)
                    rod(white, (*a, z), (*b, z + 1.2), 0.05, 0.05, 4)
        box(white, (cx, 0, SPRING + 0.1), (1.6, 1.6, 0.2))
        # mât de projecteur, tenu au pylône, tête inclinée vers l'avant avec 2 × 3 lampes
        rod(steel, (s * 5.0, 0.4, 0.6), (s * 5.0, 0.4, 11.2), 0.13, 0.09, 6)
        for z in (2.4, 5.4):
            rod(steel, (s * 4.45, 0.4, z), (s * 5.0, 0.4, z + 0.6), 0.05, 0.05, 4)
        head = T((s * 5.0, 0.1, 11.7)) @ rot("X", -20)
        box(dark, (0, 0, 0), (2.1, 0.4, 1.4), head)
        box(steel, (0, 0.25, 0), (0.5, 0.2, 0.5), head)
        for i in range(3):
            for j in range(2):
                disc(lamp, head @ V(((i - 1) * 0.65, -0.21, (j - 0.5) * 0.6)), head.to_3x3() @ V((0, -1, 0)),
                     0.24, 0.06, 8)
        rod(steel, (s * 5.0, 0.1, 12.4), (s * 5.0, 0.1, 13.5), 0.03, 0.03, 4)
        slab(turf, [(0, 0), (s * 0.9, -0.22), (0, -0.44)], 0.04, T((s * 5.0, 0.1, 13.5)))  # fanion
    for y in (-0.55, 0.55):  # arc en treillis : deux cordes et des diagonales, sur chaque face
        arc_xz(white, 3.25, 0.16, T((0, y, SPRING)), segs=16, sides=6)
        arc_xz(white, 4.35, 0.16, T((0, y, SPRING)), segs=16, sides=6)
        for k in range(9):
            t0, t1 = math.pi * k / 9, math.pi * (k + 1) / 9
            a, b = (3.25, 4.35) if k % 2 == 0 else (4.35, 3.25)
            rod(white, (a * math.cos(t0), y, SPRING + a * math.sin(t0)),
                (b * math.cos(t1), y, SPRING + b * math.sin(t1)), 0.07, 0.07, 4)
    for k in range(10):
        r, t = (3.25 if k % 2 == 0 else 4.35), math.pi * k / 9
        rod(white, (r * math.cos(t), -0.55, SPRING + r * math.sin(t)),
            (r * math.cos(t), 0.55, SPRING + r * math.sin(t)), 0.05, 0.05, 4)
    # tableau d'affichage sur la clé de l'arc : la pierre se pose au milieu, entre deux scores lumineux
    box(dark, (0, 0, 10.35), (3.8, 1.5, 1.9))
    for c, s in (((0, -0.78, 11.27), (3.9, 0.1, 0.12)), ((0, -0.78, 9.43), (3.9, 0.1, 0.12)),
                 ((1.93, -0.78, 10.35), (0.12, 0.1, 1.9)), ((-1.93, -0.78, 10.35), (0.12, 0.1, 1.9))):
        box(white, c, s)
    for x in (-1.4, 1.4):
        box(lamp, (x, -0.78, 10.45), (0.75, 0.06, 1.0))
    box(lamp, (0, -0.78, 9.62), (3.3, 0.06, 0.1))
    ball(white, (0, 0, 11.78), 0.48, segs=12)  # ballon
    ico = [(0, 1, 1.618), (0, -1, 1.618), (1, 1.618, 0), (-1, 1.618, 0), (1.618, 0, 1), (-1.618, 0, 1)]
    for d in ico + [(-a, -b, -c) for a, b, c in ico]:
        d = V(d).normalized()
        disc(dark, V((0, 0, 11.78)) + d * 0.46, d, 0.16, 0.05, 5)
    for s in (-1, 1):  # chariot de ballons au pied de chaque pylône
        x0, y0 = s * 6.9, -0.3
        for dx in (-0.85, 0.85):
            for dy in (-0.4, 0.4):
                rod(steel, (x0 + dx, y0 + dy, 0), (x0 + dx, y0 + dy, 1.6), 0.05, 0.05, 4)
        for dy in (-0.4, 0.4):
            rod(steel, (x0 - 0.85, y0 + dy, 1.6), (x0 + 0.85, y0 + dy, 1.6), 0.04, 0.04, 4)
        for zz in (0.35, 1.0):
            box(dark, (x0, y0, zz), (1.8, 0.9, 0.06))
            for k in (-1, 0, 1):
                c = V((x0 + k * 0.56, y0, zz + 0.31))
                ball(white, c, 0.28, segs=8)
                for d in (V((0, 0, 1)), V((0.5, -0.8, 0.3)).normalized()):
                    disc(dark, c + d * 0.27, d, 0.1, 0.04, 5)


def forest_arch(p):
    """Forêt enchantée : deux troncs qui se rejoignent en voûte, racines, feuillage, runes, feux follets, champignons."""
    bark = p("Bark", (0.1, 1300, 0.1, 0.5))
    leaf = p("Leaf", (0.14, 800, 0.25, 0.7))
    moss = p("Moss", (0.12, 300, 0.12, 0.6))
    grass, rune, fungus, wisp, slate = p("Grass"), p("Rune"), p("Fungus"), p("Wisp"), p("Slate")
    box(grass, (0, 0, 0.3), (11, 4, 0.6))
    for x, y, r in ((-1.6, -1.2, 0.5), (0.3, -0.5, 0.55), (1.7, 0.6, 0.5), (-0.9, 1.3, 0.45)):
        disc(slate, (x, y, 0.63), (0, 0, 1), r, 0.08, 9)  # pas japonais
    for s in (-1, 1):
        limb(bark, (s * 4.3, 0, 0.5), (s * 4.1, 0.1, 2.5), (s * 4.05, -0.1, 4.8), (s * 4.0, 0, 6.8),
             (s * 3.4, 0, 8.8), (s * 2.0, 0, 10.0), (0, 0, 10.45), r0=0.95, r1=0.5, segs=10)
        limb(bark, (s * 5.0, 0.6, 0.5), (s * 4.7, 0.7, 3.0), (s * 4.8, 0.4, 6.0), (s * 4.3, 0.5, 8.7),
             (s * 3.0, 0.5, 10.3), (s * 1.0, 0.5, 11.0), r0=0.55, r1=0.3, segs=8)  # tronc jumeau, derrière
        limb(bark, (s * 3.6, 0, 8.7), (s * 5.2, -0.3, 9.7), (s * 6.0, -0.2, 10.9), r0=0.35, r1=0.12, segs=6)
        for end in ((s * 5.6, -1.5, 0.45), (s * 5.4, 1.6, 0.45), (s * 3.3, -1.6, 0.45)):  # racines
            limb(bark, (s * 4.3, 0, 1.0), (s * 4.3 + (end[0] - s * 4.3) * 0.6, end[1] * 0.6, 0.7), end,
                 r0=0.42, r1=0.14, segs=6)
        for c, r in (((s * 5.0, -0.2, 0.55), (1.2, 1.3, 0.35)), ((s * 3.6, 0.9, 0.5), (0.8, 0.8, 0.3))):
            ball(moss, c, r)
        for c, r in (((s * 5.6, 0.2, 10.5), 1.5), ((s * 3.6, 0.0, 11.4), 1.6), ((s * 1.6, 0.3, 12.2), 1.4),
                     ((s * 6.2, 0.4, 8.8), 1.1), ((s * 5.0, -0.6, 12.4), 1.1), ((s * 3.0, 1.0, 12.6), 1.2)):
            ball(leaf, c, r)
        for z0, dz in ((10.6, 3.0), (11.0, 2.2)):  # lianes qui pendent devant le tronc
            x = s * (3.35 if dz > 2.5 else 4.6)
            tine(grass, (x, -0.75, z0), (x + s * 0.05, -0.85, z0 - dz / 2), (x, -0.8, z0 - dz), r0=0.07, r1=0.03,
                 segs=4)
            for k in range(3):
                ball(grass, (x + s * 0.12 * (-1) ** k, -0.85, z0 - 0.5 - k * dz / 3.5), (0.17, 0.05, 0.11), segs=5)
        for z in (2.0, 3.6, 5.2):  # runes gravées qui luisent, enfoncées dans l'écorce
            x = s * 4.08
            box(rune, (x, -0.9, z), (0.07, 0.5, 0.75))
            box(rune, (x + s * 0.17, -0.9, z + 0.16), (0.3, 0.5, 0.07), turn=rot("Y", 35 * s))
            box(rune, (x - s * 0.17, -0.9, z - 0.18), (0.3, 0.5, 0.07), turn=rot("Y", -35 * s))
        for c, h, r in (((s * 5.1, -1.45, 0.6), 0.55, 0.42), ((s * 5.6, -1.0, 0.6), 0.35, 0.28),
                        ((s * 4.6, -1.7, 0.6), 0.25, 0.2)):  # champignons au pied
            rod(fungus, c, (c[0], c[1], c[2] + h), r * 0.32, r * 0.28, 5)
            lathe(fungus, [(c[2] + h - 0.05, r), (c[2] + h + 0.12, r * 0.85), (c[2] + h + 0.25, r * 0.4),
                           (c[2] + h + 0.28, 0)], T((c[0], c[1], 0)), segs=8)
        ball(fungus, (s * 4.75, -0.45, 3.9), (0.45, 0.4, 0.09), segs=10)  # amadouvier sur le tronc
        ball(fungus, (s * 4.65, -0.4, 4.3), (0.32, 0.3, 0.07), segs=8)
    ball(bark, (0, -0.3, 10.4), (0.95, 0.55, 0.95))  # nœud où se pose la pierre
    for c in ((5.7, -1.3, 6.4), (-5.9, -1.1, 5.6), (2.7, -1.4, 11.3), (-2.5, -1.5, 11.6), (6.4, -0.9, 3.8),
              (-6.3, -1.0, 3.2), (0.4, -1.2, 13.7), (-4.4, -1.6, 8.0)):
        ball(wisp, c, 0.13, segs=5)  # feux follets
    stump, moss2 = p("Bark", (0.1, 500, 0.1, 0.5)), p("Moss", (0.12, 160, 0.12, 0.6))
    for s in (-1, 1):  # souche coupée, mousse et champignons à côté de chaque tronc
        x0, y0 = s * 6.8, -0.2
        rod(stump, (x0, y0, 0), (x0, y0, 1.1), 0.75, 0.62, 12)
        for k in range(5):  # racines
            d = V((math.cos(2 * math.pi * (k + 0.3) / 5), math.sin(2 * math.pi * (k + 0.3) / 5), 0))
            limb(stump, V((x0, y0, 0.45)) + d * 0.55, V((x0, y0, 0.2)) + d * 1.0, V((x0, y0, 0.1)) + d * 1.3,
                 r0=0.22, r1=0.08, segs=6)
        disc(fungus, (x0, y0, 1.11), (0, 0, 1), 0.56, 0.04, 12)  # bois coupé
        ball(moss2, (x0 - s * 0.5, y0 - 0.4, 0.55), (0.38, 0.32, 0.42))
        for c, h, r in (((x0 + s * 0.15, y0 - 0.1, 1.12), 0.4, 0.3), ((x0 - s * 0.25, y0 + 0.2, 1.12), 0.25, 0.2),
                        ((x0 + s * 0.95, y0 - 0.85, 0), 0.45, 0.32), ((x0 + s * 1.2, y0 - 0.3, 0), 0.28, 0.22)):
            rod(fungus, c, (c[0], c[1], c[2] + h), r * 0.32, r * 0.28, 5)
            lathe(fungus, [(c[2] + h - 0.05, r), (c[2] + h + 0.12, r * 0.85), (c[2] + h + 0.25, r * 0.4),
                           (c[2] + h + 0.28, 0)], T((c[0], c[1], 0)), segs=8)


def neon_arch(p):
    """Neon City : arche anguleuse noire bordée de tubes cyan et magenta, enseigne, panneaux et antennes."""
    dark, cyan, magenta, steel = p("Dark"), p("Cyan"), p("Magenta"), p("Steel")
    box(dark, (0, 0, 0.3), (11, 4, 0.6))
    for x in (-4.5, -1.5, 1.5, 4.5):  # sol quadrillé
        box(cyan, (x, 0, 0.62), (0.06, 3.9, 0.05))
    for y in (-1.3, 0, 1.3):
        box(cyan, (0, y, 0.62), (10.9, 0.06, 0.05))
    box(magenta, (0, -1.98, 0.45), (11, 0.06, 0.12))
    outer = [(4.65 * math.cos(math.pi * k / 4), 4.65 * math.sin(math.pi * k / 4)) for k in range(5)]
    inner = [(3.4 * math.cos(math.pi * k / 4), 3.4 * math.sin(math.pi * k / 4)) for k in range(5)]
    slab(dark, [(x, z + SPRING) for x, z in outer + inner[::-1]], 1.5)  # arche à pans coupés
    for y in (-0.8, 0.8):
        for (x0, z0), (x1, z1) in zip(inner, inner[1:]):
            rod(cyan, (x0 * 1.03, y, z0 * 1.03 + SPRING), (x1 * 1.03, y, z1 * 1.03 + SPRING), 0.07, 0.07, 5)
        for (x0, z0), (x1, z1) in zip(outer, outer[1:]):
            rod(magenta, (x0 * 0.97, y, z0 * 0.97 + SPRING), (x1 * 0.97, y, z1 * 0.97 + SPRING), 0.07, 0.07, 5)
    for s in (-1, 1):
        x = s * 4.02
        box(dark, (x, 0, 3.6), (1.26, 1.5, 6.0))  # montant
        box(steel, (x, 0, 0.75), (1.5, 1.7, 0.3))
        for y in (-0.8, 0.8):
            rod(cyan, (s * 3.48, y, 0.9), (s * 3.48, y, SPRING), 0.07, 0.07, 5)
            rod(magenta, (s * 4.56, y, 0.9), (s * 4.56, y, SPRING), 0.07, 0.07, 5)
            for z in (2.0, 3.0, 4.0):
                box(magenta, (x, y * 1.02, z), (0.7, 0.05, 0.12))
        # panneau publicitaire accroché sur le côté, cadre cyan et bandes magenta
        box(dark, (s * 5.2, -0.2, 4.6), (0.9, 0.25, 3.4))
        for c, sz in (((s * 5.2, -0.35, 6.32), (0.95, 0.06, 0.08)), ((s * 5.2, -0.35, 2.88), (0.95, 0.06, 0.08)),
                      ((s * 4.75, -0.35, 4.6), (0.06, 0.06, 3.4)), ((s * 5.65, -0.35, 4.6), (0.06, 0.06, 3.4))):
            box(cyan, c, sz)
        for k in range(4):
            box(magenta, (s * 5.2, -0.35, 3.4 + k * 0.75), (0.6, 0.05, 0.3))
        rod(steel, (s * 4.65, -0.2, 5.8), (s * 5.0, -0.2, 5.8), 0.04, 0.04, 4)
        rod(steel, (s * 4.65, -0.2, 3.4), (s * 5.0, -0.2, 3.4), 0.04, 0.04, 4)
        # antennes sur l'épaule de l'arche, pointes magenta
        rod(steel, (s * 3.0, 0.2, 10.0), (s * 3.6, 0.2, 12.6), 0.06, 0.03, 4)
        ball(magenta, (s * 3.6, 0.2, 12.65), 0.13, segs=6)
        rod(steel, (s * 3.7, -0.2, 9.4), (s * 4.7, -0.2, 11.0), 0.05, 0.03, 4)
        ball(cyan, (s * 4.7, -0.2, 11.05), 0.1, segs=6)
    # enseigne holographique au sommet : la pierre se pose au milieu
    box(dark, (0, 0, 10.4), (2.8, 1.5, 2.2))
    for c, sz in (((0, -0.78, 11.47), (2.8, 0.06, 0.08)), ((0, -0.78, 9.33), (2.8, 0.06, 0.08)),
                  ((1.37, -0.78, 10.4), (0.08, 0.06, 2.2)), ((-1.37, -0.78, 10.4), (0.08, 0.06, 2.2))):
        box(cyan, c, sz)
    for s in (-1, 1):
        box(magenta, (s * 1.12, -0.78, 10.4), (0.12, 0.06, 1.6))
    box(dark, (0, 0.2, 11.7), (1.6, 0.6, 0.5))
    box(magenta, (0, -0.12, 11.7), (1.3, 0.05, 0.14))
    for s in (-1, 1):  # borne lumineuse, son panneau et sa flèche vers l'entrée
        x0, y0 = s * 6.9, -0.3
        box(steel, (x0, y0, 0.08), (0.9, 0.9, 0.16))
        box(dark, (x0, y0, 1.66), (0.45, 0.45, 3.0))
        box(steel, (x0, y0, 3.22), (0.6, 0.6, 0.12))
        for zz in (0.8, 1.6, 2.4):
            box(cyan, (x0, y0, zz), (0.5, 0.5, 0.07))
        box(magenta, (x0, y0 - 0.23, 1.6), (0.07, 0.03, 2.6))
        ball(magenta, (x0, y0, 3.55), 0.26, segs=10)
        box(dark, (x0 - s * 0.95, y0, 2.6), (1.3, 0.12, 0.55))
        box(cyan, (x0 - s * 0.8, y0 - 0.07, 2.6), (0.6, 0.03, 0.1))
        head = [(x0 - s * 1.1, 2.42), (x0 - s * 1.1, 2.78), (x0 - s * 1.45, 2.6)]
        slab(cyan, head if s > 0 else head[::-1], 0.03, T((0, y0 - 0.07, 0)))


def gladiator_arch(p):
    """Colisée : arche romaine en pierre de sable, colonnes, entablement, couronne de laurier, boucliers et bannières."""
    sand, bronze, steel, red, hilt, gold = p("Sand"), p("Bronze"), p("Steel"), p("Red"), p("Hilt"), p("Gold")
    box(sand, (0, 0, 0.15), (11.6, 4.4, 0.3))
    box(sand, (0, 0, 0.45), (11, 4, 0.3))  # deux marches
    for s in (-1, 1):
        x = s * 3.85
        box(sand, (x, 0, 3.5), (1.7, 1.7, 5.8))  # pile
        box(sand, (x, 0, 0.8), (1.9, 1.9, 0.4))
        box(sand, (x, 0, SPRING - 0.15), (1.95, 1.95, 0.3))  # imposte
        for z in (1.9, 3.2, 4.5):  # joints des pierres
            box(sand, (x, 0, z), (1.76, 1.76, 0.07))
        lathe(sand, [(0.6, 0.62), (0.9, 0.6), (1.0, 0.45), (9.4, 0.38), (9.55, 0.5), (9.9, 0.6), (10.1, 0.6),
                     (10.1, 0)], T((s * 5.45, 0, 0)), segs=12)  # colonne engagée
        for k in range(8):  # cannelures
            a = 2 * math.pi * k / 8
            rod(sand, (s * 5.45 + 0.4 * math.cos(a), 0.4 * math.sin(a), 1.1),
                (s * 5.45 + 0.36 * math.cos(a), 0.36 * math.sin(a), 9.3), 0.05, 0.05, 4)
        # bouclier rond de bronze sur la pile, deux lances croisées derrière
        for a, b in (((s * 3.15, -0.9, 2.3), (s * 4.55, -0.9, 6.0)), ((s * 4.55, -0.9, 2.3), (s * 3.15, -0.9, 6.0))):
            rod(hilt, a, b, 0.06, 0.06, 5)
            d = (V(b) - V(a)).normalized()
            rod(steel, b, V(b) + d * 0.45, 0.12, 0.01, 5)
        disc(bronze, (x, -1.02, 4.1), (0, -1, 0), 0.72, 0.1, 16)
        band(bronze, 0.72, 0.72, 0.1, T((x, -1.08, 4.1)) @ rot("X", 90), segs=16, sides=5)
        ball(bronze, (x, -1.08, 4.1), (0.22, 0.12, 0.22), segs=8)
        for k in range(6):
            a = 2 * math.pi * k / 6
            ball(gold, (x + 0.48 * math.cos(a), -1.1, 4.1 + 0.48 * math.sin(a)), 0.06, segs=6)
        # bannière rouge pendue à l'entablement, devant la colonne
        rod(gold, (s * 5.45 - 0.75, -0.95, 10.3), (s * 5.45 + 0.75, -0.95, 10.3), 0.06, 0.06, 6)
        cloth(red, 1.3, 4.2, 0.07, T((s * 5.45, -0.98, 10.25)), tail=0.5)
        star(gold, (0, 0, 0), 0.3, 0.05, T((s * 5.45, -1.04, 9.2)))
    arcade(sand, 3.0, 4.5, 1.6, T((0, 0, SPRING)), segs=16)
    for y in (-0.82, 0.82):
        for deg in (22.5, 45, 67.5, 112.5, 135, 157.5):  # claveaux
            box(sand, (3.75, y, 0), (1.5, 0.06, 0.07), m=T((0, 0, SPRING)) @ rot("Y", -deg))
        arc_xz(sand, 4.55, 0.14, T((0, y, SPRING)), segs=16, sides=5)
    slab(sand, [(-0.6, 9.4), (0.6, 9.4), (0.85, 10.5), (-0.85, 10.5)], 1.6)  # clé de voûte
    box(sand, (0, 0, 10.95), (12.4, 1.6, 1.1))  # entablement
    box(sand, (0, 0, 10.45), (12.2, 1.7, 0.12))
    box(sand, (0, 0, 11.6), (12.9, 1.95, 0.25))  # corniche
    for k in range(13):
        box(sand, (-6.0 + k, -0.95, 11.4), (0.3, 0.22, 0.18))  # denticules
    box(sand, (0, 0.1, 12.45), (5.2, 1.4, 1.45))  # attique
    box(sand, (0, 0.1, 13.25), (5.5, 1.6, 0.18))
    for k in range(14):  # couronne de laurier dorée
        a = 2 * math.pi * k / 14
        if abs(math.sin(a) + 1) < 0.15:
            continue  # ouverte en bas
        c = V((0.62 * math.cos(a), -0.68, 12.45 + 0.62 * math.sin(a)))
        ball(gold, c, (0.2, 0.05, 0.09), turn=rot("Y", -math.degrees(a) - 60), segs=6)
    rod(red, (-0.15, -0.68, 11.85), (-0.35, -0.68, 11.5), 0.04, 0.04, 4)  # ruban
    rod(red, (0.15, -0.68, 11.85), (0.35, -0.68, 11.5), 0.04, 0.04, 4)
    for s in (-1, 1):  # râtelier de lances, bouclier rond et glaives croisés
        x0, y0 = s * 7.0, -0.2
        for dx in (-0.75, 0.75):
            rod(hilt, (x0 + dx, y0, 0), (x0 + dx, y0, 2.2), 0.07, 0.06, 6)
            box(hilt, (x0 + dx, y0, 0.05), (0.14, 0.7, 0.1))
        box(hilt, (x0, y0, 2.0), (1.7, 0.12, 0.12))
        box(hilt, (x0, y0, 0.5), (1.7, 0.32, 0.08))
        for dx in (-0.45, 0, 0.45):
            a, b = V((x0 + dx, y0 - 0.12, 0.1)), V((x0 + dx, y0 - 0.02, 2.55))
            rod(hilt, a, b, 0.045, 0.045, 5)
            rod(steel, b, b + (b - a).normalized() * 0.4, 0.09, 0.01, 5)
        c, n = V((x0, y0 - 0.55, 0.76)), V((0, -1, 0.35)).normalized()
        m = facing(c, n)
        for a in (35, -35):  # glaives derrière le bouclier
            g = m @ T((0, -0.1, 0)) @ rot("Y", a)
            slab(steel, [(0, -0.9), (0.065, -0.75), (0.065, 0.5), (-0.065, 0.5), (-0.065, -0.75)], 0.03, g)
            box(bronze, (0, 0, 0.53), (0.4, 0.06, 0.07), g)
            rod(hilt, g @ V((0, 0, 0.56)), g @ V((0, 0, 0.84)), 0.035, 0.035, 5)
            ball(bronze, g @ V((0, 0, 0.88)), 0.06, segs=6)
        disc(bronze, c, n, 0.7, 0.08, 16)
        band(bronze, 0.7, 0.7, 0.08, m @ rot("X", 90), segs=16, sides=4)
        ball(bronze, m @ V((0, 0.06, 0)), 0.2, segs=8)
        for k in range(4):
            a = math.pi / 4 + math.pi * k / 2
            ball(gold, m @ V((0.48 * math.cos(a), 0.05, 0.48 * math.sin(a))), 0.06, segs=6)


def inferno_arch(p):
    """Inferno : arche de roche volcanique fendue de lave, cornes d'os, braseros de flammes."""
    rock = p("Soot", (0.13, 2000, 0.3, 0.6))
    iron, eye, bone, glow = p("Iron"), p("Eye"), p("Bone"), p("Glow")
    box(iron, (0, 0, 0.15), (11, 4, 0.3))  # dalle de fer sous la roche : un dessous plat
    for x, y, r in ((-4.2, -0.6, 1.3), (4.4, 0.5, 1.4), (-1.5, 1.2, 1.0), (1.8, -1.1, 1.1), (0, 0.2, 1.2),
                    (-4.6, 1.2, 1.0), (4.0, -1.3, 1.0)):
        ball(rock, (x, y, 0.42), (r * 1.2, r * 0.9, 0.22))  # éboulis du socle
    for s in (-1, 1):
        for i, z in enumerate((1.2, 2.6, 4.0, 5.4, 6.6)):  # piles de blocs
            ball(rock, (s * (4.4 + 0.15 * (i % 2)), 0.1 * (-1) ** i, z), (1.05, 1.0, 0.85))
    for k in range(9):  # arc de blocs, toujours à plus de 3,3 du centre
        t = math.pi * (k + 0.5) / 9
        ball(rock, (4.35 * math.cos(t), 0, SPRING + 4.35 * math.sin(t)), (0.95, 0.95, 0.95))
    ball(rock, (0, -0.15, 10.4), (1.2, 0.75, 1.0))  # bloc où se pose la pierre
    for s in (-1, 1):  # coulées de lave dans les fentes de la roche
        tine(eye, (s * 4.3, -1.05, 1.0), (s * 4.0, -1.1, 2.4), (s * 4.5, -1.12, 3.6), (s * 4.1, -1.1, 5.0),
             (s * 4.4, -1.08, 6.4), r0=0.13, r1=0.05, segs=5)
        tine(eye, (s * 4.5, -1.1, 3.6), (s * 5.1, -0.95, 4.2), r0=0.09, r1=0.03, segs=4)
        tine(eye, (s * 3.55, -0.9, 8.8), (s * 2.7, -0.95, 9.6), (s * 1.6, -0.9, 10.1), r0=0.1, r1=0.04, segs=5)
        ball(eye, (s * 3.0, -1.6, 0.58), (0.75, 0.45, 0.06), segs=10)  # flaque de lave
        # cornes d'os qui sortent du sommet et s'enroulent vers l'extérieur
        tine(bone, (s * 1.6, 0.1, 10.9), (s * 2.6, 0.1, 12.6), (s * 4.0, 0.0, 13.4), (s * 5.2, -0.2, 13.0),
             (s * 5.6, -0.4, 12.0), r0=0.48, r1=0.04, segs=8)
        for k in range(4):  # anneaux de la corne
            ball(bone, (s * (1.85 + 0.35 * k), 0.1, 11.3 + 0.45 * k), (0.48 - 0.05 * k, 0.5 - 0.05 * k, 0.09),
                 turn=rot("Y", s * 30), segs=8)
        tine(bone, (s * 4.4, 0.1, 8.9), (s * 5.5, 0.0, 9.6), (s * 5.9, -0.2, 10.7), r0=0.26, r1=0.03, segs=6)
        # brasero de fer au pied, flammes en éclats de lave
        x = s * 5.0
        lathe(iron, [(0.3, 0), (0.3, 0.32), (0.45, 0.3), (0.55, 0.12), (1.5, 0.12), (1.6, 0.5), (2.0, 0.55),
                     (2.0, 0.45), (1.75, 0.38)], T((x, -1.4, 0)), segs=8)
        for k, (dx, dy, h) in enumerate(((0, 0, 1.1), (0.22, 0.1, 0.75), (-0.2, -0.05, 0.8), (0.05, -0.2, 0.6))):
            crystal(eye if k else glow, (x + dx, -1.4 + dy, 1.8), (x + dx * 1.6, -1.4 + dy, 1.8 + h), 0.14, 0.6)
    band(iron, 1.08, 1.08, 0.16, T((0, -0.9, 10.35)) @ rot("X", 90), segs=12, sides=4)  # sertissure de la pierre
    for k in range(8):
        a = 2 * math.pi * k / 8
        rod(iron, (1.15 * math.cos(a), -0.9, 10.35 + 1.15 * math.sin(a)),
            (1.55 * math.cos(a), -0.9, 10.35 + 1.55 * math.sin(a)), 0.09, 0.01, 4)  # griffes


def links(bm, pts, a: float, b: float, sec: float, sag: float = 0.0):
    """Chaîne de maillons ovales (demi-largeur a, demi-longueur b) le long de la ligne brisée pts, alternés à plat et
    de chant ; chaque tronçon fléchit de sag en son milieu."""
    path = []
    for q0, q1 in zip(pts, pts[1:]):
        q0, q1 = V(q0), V(q1)
        path += [q0 + (q1 - q0) * (k / 8) - V((0, 0, sag * 4 * (k / 8) * (1 - k / 8))) for k in range(8)]
    path.append(V(pts[-1]))
    pitch, d, i = 2 * b - 2 * sec, 0.4, 0
    for q0, q1 in zip(path, path[1:]):
        seg = (q1 - q0).length
        while d <= seg:
            q = (q1 - q0).to_track_quat("Z", "Y").to_matrix().to_4x4()
            band(bm, a, b, sec, T(q0 + (q1 - q0) * (d / seg)) @ q @ rot("Z", 90 * (i % 2)) @ rot("X", 90),
                 segs=10, sides=6)
            d, i = d + pitch, i + 1
        d -= seg


def inferno_chains(p):
    """Chaînes en X devant le portail de l'Inferno, fermées par un gros cadenas (dans ArenaPortals.Inferno.Chains).
    Même repère que inferno_arch ; le bas (plaques d'ancrage du bas) est à z = 1,325, le fond à y = -1,1."""
    steel, iron, bronze, eye = p("Steel"), p("Iron"), p("Bronze"), p("Eye")
    cross, lock_y = V((0, 0, 4.85)), -1.72
    for (x0, z0), (x1, z1), y in (((-3.75, 9.0), (3.75, 1.75), -1.5), ((3.75, 9.0), (-3.75, 1.75), -1.95)):
        links(steel, [(x0, y, z0), cross + V((0, y, 0)), (x1, y, z1)], 0.28, 0.46, 0.15, sag=0.2)
        for x, z in ((x0, z0), (x1, z1)):  # ancrage : plaque rivetée, tige, anneau
            box(iron, (x, -1.22, z), (0.85, 0.24, 0.85))
            for dx in (-0.28, 0.28):
                for dz in (-0.28, 0.28):
                    ball(steel, (x + dx, -1.35, z + dz), (0.08, 0.05, 0.08), segs=6)
            rod(iron, (x, -1.34, z), (x, y, z), 0.08, 0.08, 6)
            band(steel, 0.22, 0.22, 0.09, T((x, y, z)) @ rot("X", 90), segs=10, sides=5)
    # cadenas : anse d'acier passée entre les deux chaînes, corps de bronze cerclé de fer, serrure qui rougeoie
    band(steel, 0.5, 0.62, 0.2, T((0, lock_y, 4.25)) @ rot("X", 90), segs=12, sides=6, arc=0.5)
    for s in (-1, 1):
        rod(steel, (s * 0.5, lock_y, 4.25), (s * 0.5, lock_y, 3.6), 0.1, 0.1, 6)
        disc(iron, (s * 0.5, lock_y, 3.72), (0, 0, 1), 0.17, 0.06, 8)
    def rounded(w, z0, z1, r_top, r_bot):
        pts = []
        for cx, cz, r, a0 in ((w / 2 - r_bot, z0 + r_bot, r_bot, -90), (w / 2 - r_top, z1 - r_top, r_top, 0),
                              (-w / 2 + r_top, z1 - r_top, r_top, 90), (-w / 2 + r_bot, z0 + r_bot, r_bot, 180)):
            pts += [(cx + r * math.cos(math.radians(a0 + 30 * k)), cz + r * math.sin(math.radians(a0 + 30 * k)))
                    for k in range(4)]
        return pts
    slab(bronze, rounded(1.7, 2.0, 3.7, 0.3, 0.55), 0.75, T((0, lock_y, 0)))
    slab(iron, rounded(1.82, 1.94, 3.76, 0.33, 0.6), 0.45, T((0, lock_y, 0)))  # cerclage sur la tranche
    front = lock_y - 0.375
    box(iron, (0, front - 0.03, 3.3), (1.72, 0.08, 0.3))  # bande de fer rivetée
    for x in (-0.6, -0.2, 0.2, 0.6):
        ball(steel, (x, front - 0.08, 3.3), (0.06, 0.04, 0.06), segs=6)
    disc(steel, (0, front - 0.03, 2.65), (0, -1, 0), 0.34, 0.06, 12)  # entrée de serrure
    disc(eye, (0, front - 0.07, 2.74), (0, -1, 0), 0.09, 0.04, 8)
    slab(eye, [(-0.05, 2.7), (0.05, 2.7), (0.1, 2.45), (-0.1, 2.45)], 0.04, T((0, front - 0.07, 0)))
    for x, z in ((-0.62, 2.3), (0.62, 2.3), (-0.62, 3.6), (0.62, 3.6)):
        ball(steel, (x, front - 0.02, z), (0.07, 0.04, 0.07), segs=6)


def play_arch(p):
    """Arche PLAY NOW : mêmes ouverture et place que archFrame(12, 10, 2.5, 3), sous l'enseigne (bas à 19)."""
    violet, pearl, gold = p("Violet"), p("Pearl"), p("Gold")
    for s in (-1, 1):
        x = s * 7.25
        box(pearl, (x, 0, 0.35), (3.1, 3.6, 0.7))  # socle
        box(gold, (x, 0, 0.78), (2.8, 3.3, 0.16))
        box(violet, (x, 0, 5.35), (2.5, 3.0, 9.3))  # montant
        box(gold, (x, 0, 10.02), (2.9, 3.4, 0.35))  # chapiteau
        box(gold, (x, 0, 9.7), (2.65, 3.15, 0.14))
        for y in (-1, 1):
            box(pearl, (x, y * 1.52, 5.2), (1.5, 0.08, 6.6))  # cadre nacré
            box(violet, (x, y * 1.56, 5.2), (1.2, 0.06, 6.3))
            for zz in (2.6, 5.2, 7.8):
                ball(gold, (x, y * 1.6, zz), (0.2, 0.08, 0.2), segs=6)  # clous d'or
    arcade(violet, 6.0, 8.5, 3.0, T((0, 0, 10.0)), segs=24)
    for y in (-1.52, 1.52):
        arc_xz(gold, 8.6, 0.2, T((0, y, 10.0)), segs=24, sides=6)
        arc_xz(gold, 5.92, 0.14, T((0, y, 10.0)), segs=24, sides=6)
        for k in (1, 2, 3, 5, 6, 7):
            t = math.pi * k / 8
            ball(gold, (7.25 * math.cos(t), y * 1.03, 10.0 + 7.25 * math.sin(t)), (0.24, 0.08, 0.24), segs=8)
    slab(gold, [(-1.0, 15.8), (1.0, 15.8), (1.4, 18.9), (-1.4, 18.9)], 3.4)  # clé de voûte
    for y in (-1, 1):
        box(violet, (0, y * 1.72, 17.35), (0.95, 0.1, 0.95), turn=rot("Y", 45))  # losange


def board_frame(p):
    """Grand panneau des classements : deux Screens de 16 × 18 côte à côte entre trois pilastres (milieux à x = ±9,1,
    écrans de x = 1,1 à 17,1, z de 5 à 23, milieu à y = 0, face avant à y = -0,2).
    Profondeur de -1,1 à 1,1 : le milieu de la boîte englobante est le plan des écrans."""
    pearl, gold, violet = p("Pearl"), p("Gold"), p("Violet")
    box(pearl, (0, 0, 0.7), (38.0, 2.0, 1.4))  # socle
    box(gold, (0, 0, 1.47), (37.7, 1.85, 0.14))
    box(pearl, (0, 0.6, 12.4), (36.4, 0.8, 22.0))  # dos
    for s in (-1, 1):
        c = s * 9.1  # milieu de l'écran
        box(violet, (c, 0.1, 3.2), (14.0, 0.2, 2.4))  # bandeau sous l'écran, et sa médaille
        disc(gold, (c, -0.05, 3.2), (0, -1, 0), 0.75, 0.1, 20)
        star(violet, (c, -0.13, 3.2), 0.48, 0.06)
        for xx in (0.95, 17.25):  # baguette de l'écran
            rod(gold, (s * xx, -0.15, 4.85), (s * xx, -0.15, 23.15), 0.15, 0.15, 8)
        for zz in (4.85, 23.15):
            rod(gold, (s * 0.95, -0.15, zz), (s * 17.25, -0.15, zz), 0.15, 0.15, 8)
        slab(pearl, [(c + 4.5 * math.cos(math.pi * i / 16), 24.1 + 4.5 * math.sin(math.pi * i / 16))
                     for i in range(17)], 0.8)  # fronton
        for y in (-0.42, 0.42):
            arc_xz(gold, 4.5, 0.14, T((c, y, 24.1)), segs=16, sides=6)
        star(gold, (c, 0, 26.0), 1.2, 0.95)
    for x in (-18.2, 0, 18.2):  # pilastres
        box(pearl, (x, 0, 12.4), (1.6, 2.0, 22.0))
        box(gold, (x, 0, 23.25), (1.9, 2.2, 0.35))  # chapiteau
        for y in (-1, 1):
            box(pearl, (x, y * 1.02, 12.2), (0.8, 0.08, 17.0))  # panneau en relief
        lathe(gold, [(24.1, 0), (24.1, 0.35), (24.3, 0.3), (24.55, 0.42), (24.8, 0.3), (25.0, 0.1), (25.25, 0)],
              m=T((x, 0, 0)), segs=12)  # pommeau
    box(pearl, (0, 0, 23.8), (38.6, 2.2, 0.6))  # corniche
    box(gold, (0, 0, 23.47), (38.3, 2.1, 0.1))


# Profil du dessous de l'île : rayon selon la hauteur, et l'inverse (hauteur de la paroi à un rayon donné).
ISLAND_R = [(-26, 0), (-25, 4), (-22, 14), (-18, 28), (-14, 42), (-10, 55), (-6, 63.5), (-3, 69.3), (1, 70)]
ISLAND_Z = [(r, z) for z, r in ISLAND_R]


def island(p):
    """Dessous rocheux de l'île du hub (remplace les trois cylindres Rock) : le haut, coupé à z = 0, va sous le sol."""
    rock, glow = p("Rock", (0.8, 3000, 1.6, 6.0)), p("Crystal")
    rng = random.Random(7)
    lathe(rock, [(1, 0)] + ISLAND_R[::-1], segs=48)
    for k in range(14):  # rochers en saillie
        a = 2 * math.pi * k / 14 + rng.uniform(-0.2, 0.2)
        z = rng.uniform(-20, -5)
        r = lerp(ISLAND_R, z)
        ball(rock, (r * math.cos(a), r * math.sin(a), z), (rng.uniform(5, 9), rng.uniform(5, 9), rng.uniform(3, 5)),
             turn=rot("Z", math.degrees(a)))
    for k in range(9):  # stalactites
        a, d = rng.uniform(0, 2 * math.pi), rng.uniform(8, 48)
        z = lerp(ISLAND_Z, d)
        rod(rock, (d * math.cos(a), d * math.sin(a), z + 1), (d * math.cos(a), d * math.sin(a), z - rng.uniform(5, 10)),
            rng.uniform(2, 3.5), 0.3, 8)
    for k in range(7):  # grappes de cristaux pendus
        a, d = 2 * math.pi * k / 7 + rng.uniform(-0.3, 0.3), rng.uniform(12, 50)
        c = V((d * math.cos(a), d * math.sin(a), lerp(ISLAND_Z, d) + 0.5))
        for j in range(3):
            tilt = V((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), -1)).normalized()
            crystal(glow, c + V((rng.uniform(-2, 2), rng.uniform(-2, 2), 0)), c + tilt * rng.uniform(6, 12),
                    rng.uniform(1.1, 1.9))


def banner(p):
    pearl, gold, cloth_ = p("Pearl"), p("Gold"), p("Cloth")
    box(pearl, (0, 0, 0.2), (1.5, 1.5, 0.4))  # socle
    lathe(pearl, [(0.4, 0), (0.4, 0.62), (0.55, 0.62), (0.62, 0.5), (0.8, 0.4), (1.0, 0.36), (1.1, 0.3), (1.1, 0)],
          segs=12)
    rod(gold, (0, 0, 1.1), (0, 0, 15.4), 0.16, 0.13, 10)  # hampe
    for zz in (1.2, 7.0):
        band(gold, 0.2, 0.2, 0.08, T((0, 0, zz)), segs=12)
    lathe(gold, [(15.4, 0), (15.4, 0.2), (15.55, 0.26), (15.7, 0.2), (15.75, 0)], segs=12)
    ball(gold, (0, 0, 15.95), 0.24)
    for turn in (0, 90):  # fer de lance
        slab(gold, [(-0.06, 16.1), (0.06, 16.1), (0.2, 16.45), (0, 17.0), (-0.2, 16.45)], 0.06, rot("Z", turn))
    rod(gold, (-1.95, 0, 14.8), (1.95, 0, 14.8), 0.09, 0.09, 8)  # traverse
    for s in (-1, 1):
        ball(gold, (s * 2.0, 0, 14.8), 0.16)
        rod(gold, (s * 1.7, -0.14, 7.3), (s * 1.7, -0.14, 6.8), 0.05, 0.11, 8)  # glands aux pointes
        ball(gold, (s * 1.7, -0.14, 7.3), 0.08)
    cloth(cloth_, 3.4, 7.5, 0.1, T((0, -0.14, 14.72)), amp=0.08, tail=1.2, cols=16)
    box(gold, (0, -0.14, 14.62), (3.5, 0.22, 0.24))  # fourreau doré en haut de l'étoffe
    for y in (-0.285, 0.005):  # emblème, devant et derrière
        star(gold, (0, y, 11.2), 0.85, 0.06)


def bench(p):
    pearl, gold, violet = p("Pearl"), p("Gold"), p("Violet")
    box(pearl, (0, 0, 1.475), (5.2, 1.5, 0.35))  # assise
    leg = [(-0.7, 0), (0.7, 0), (0.7, 0.18), (0.42, 0.3), (0.28, 0.7), (0.35, 1.05), (0.62, 1.3), (-0.62, 1.3),
           (-0.35, 1.05), (-0.28, 0.7), (-0.42, 0.3), (-0.7, 0.18)]
    for s in (-1, 1):
        slab(pearl, leg, 0.32, T((s * 2.0, 0, 0)) @ rot("Z", 90))  # pied découpé
        for y in (-1, 1):  # volutes d'or
            c = V((s * 2.0 + s * 0.17, y * 0.45, 1.0))
            band(gold, 0.16, 0.16, 0.07, T(c) @ rot("Y", 90), segs=10, sides=6, arc=0.8)
            ball(gold, c, 0.07, segs=6)
    m = T((0, 0.62, 1.65)) @ rot("X", -12)
    back = [(-2.5, 0), (2.5, 0), (2.5, 1.0), (2.0, 1.3), (1.0, 1.45), (0, 1.5), (-1.0, 1.45), (-2.0, 1.3), (-2.5, 1.0)]
    slab(pearl, back, 0.22, m)  # dossier
    tine(gold, *[m @ V((u, 0, v + 0.03)) for u, v in back[2:-1]], r0=0.08, r1=0.08, segs=6)  # main courante
    box(violet, (0, 0, 1.78), (4.8, 1.3, 0.26))  # coussin
    box(violet, (0, -0.18, 0.62), (4.4, 0.16, 0.9), m=m)  # coussin du dossier


def planter(p):
    pearl, leaf, violet = p("Pearl"), p("Leaf", (0.1, 1200, 0.25, 0.9)), p("Violet")
    box(pearl, (0, 0, 0.15), (1.9, 1.9, 0.3))
    lathe(pearl, [(0.3, 0), (0.3, 0.75), (0.42, 0.75), (0.5, 0.6), (0.65, 0.5), (0.95, 0.48), (1.05, 0.6),
                  (1.15, 0.62), (1.3, 0.85), (1.7, 1.25), (2.2, 1.5), (2.6, 1.6), (2.75, 1.72), (2.9, 1.7),
                  (2.9, 1.45), (2.6, 1.4), (2.6, 0)], segs=24)  # vasque
    for k in range(12):  # godrons : lobes couchés sur le galbe (pente à 45°)
        a = 360 * (k + 0.5) / 12
        ball(pearl, (0, 0, 0), (0.16, 0.22, 0.42), m=rot("Z", a) @ T((1.08, 0, 1.55)) @ rot("Y", 45), segs=8, rings=6)
    blobs = (((0, 0, 3.0), (1.6, 1.6, 1.0)), ((0.5, 0.3, 3.6), (1.1, 1.1, 0.9)), ((-0.6, -0.2, 3.5), (1.0, 1.0, 0.9)),
             ((0.1, -0.5, 4.1), (0.8, 0.8, 0.8)), ((0.85, -0.65, 3.05), (0.7, 0.7, 0.6)),
             ((-0.85, 0.75, 3.05), (0.7, 0.7, 0.6)))  # les deux derniers retombent sur le rebord
    for c, r in blobs:
        ball(leaf, c, r)
    rng, flowers = random.Random(5), []
    for _ in range(400):  # fleurs, seulement là où aucune autre boule du buisson ne les cache
        j = rng.randrange(4)
        c, r = blobs[j]
        d = V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0.15, 1))).normalized()
        q = V(c) + V((d.x * r[0], d.y * r[1], d.z * r[2]))
        if any(sum(((q[i] - c2[i]) / r2[i]) ** 2 for i in range(3)) < 1.05 for k, (c2, r2) in enumerate(blobs) if k != j):
            continue
        if any((q - f).length < 0.8 for f in flowers):
            continue
        star(violet, (0, 0, 0), 0.22, 0.07, facing(q, d), inner=0.55)
        flowers.append(q)
        if len(flowers) == 12:
            break


def crystal_cluster(p):
    rock, glow = p("Rock", (0.08, 900, 0.25, 0.7)), p("Crystal")
    rng = random.Random(3)
    ball(rock, (0, 0, 0.1), (1.3, 1.2, 0.6))
    for k in range(6):
        a = 2 * math.pi * k / 6 + rng.uniform(-0.3, 0.3)
        d = rng.uniform(0.6, 1.2)
        ball(rock, (d * math.cos(a), d * math.sin(a), 0.05),
             (rng.uniform(0.6, 1.0), rng.uniform(0.5, 0.8), rng.uniform(0.3, 0.55)), turn=rot("Z", math.degrees(a)))
    for p0, p1, r in (((0, 0, 0.3), (0, 0.1, 4.6), 0.55), ((0.5, 0.2, 0.3), (1.6, 0.5, 3.4), 0.4),
                      ((-0.4, 0.3, 0.3), (-1.7, 0.9, 3.0), 0.38), ((0.2, -0.5, 0.3), (0.9, -1.6, 2.6), 0.32),
                      ((-0.3, -0.4, 0.3), (-1.2, -1.5, 2.0), 0.28), ((0.9, 0.8, 0.2), (1.7, 1.8, 1.5), 0.22),
                      ((-1.0, -0.1, 0.2), (-2.1, -0.3, 1.3), 0.2)):
        crystal(glow, p0, p1, r)


def islet(p):
    """Îlot volant : roche pendue sous un dôme d'herbe (coupée à z = 0), cristaux dessus et dessous."""
    rock, leaf, glow = p("Rock", (0.2, 1800, 0.5, 2.0)), p("Leaf", (0.15, 700, 0.15, 1.2)), p("Crystal")
    rng = random.Random(11)
    lathe(rock, [(0.5, 0), (0.5, 6.0), (-1, 5.9), (-2.5, 5.0), (-4, 3.5), (-5.5, 2.0), (-6.5, 0.8), (-7.2, 0)], segs=24)
    wall = [(-7.2, 0), (-6.5, 0.8), (-5.5, 2.0), (-4, 3.5), (-2.5, 5.0), (-1, 5.9), (0.5, 6.0)]
    for k in range(7):  # saillies en lames, penchées comme la paroi
        a = 2 * math.pi * k / 7 + rng.uniform(-0.25, 0.25)
        z = rng.uniform(-4.2, -1.4)
        r = lerp(wall, z) - 0.5
        ball(rock, (r * math.cos(a), r * math.sin(a), z), (0.9, rng.uniform(1.3, 1.9), rng.uniform(1.6, 2.2)),
             turn=rot("Z", math.degrees(a)) @ rot("Y", 39))
    rod(rock, (0.6, 0.3, -6.5), (0.8, 0.4, -10.0), 1.0, 0.15, 8)  # pointe
    ball(leaf, (0, 0, 0), (6.25, 6.25, 0.9))  # dôme d'herbe qui déborde un peu
    for c, r in (((2.6, 1.5, 0.8), 1.1), ((-2.8, 0.8, 0.7), 0.9), ((-0.8, -3.0, 0.6), 0.8)):
        ball(leaf, c, (r, r, r * 0.8))  # buissons
    crystal(glow, (1.0, -1.0, 0.4), (1.4, -1.5, 3.4), 0.45)
    crystal(glow, (1.6, -0.6, 0.4), (2.6, -0.6, 2.2), 0.3)
    for a, d, length in ((0.4, 2.8, 3.0), (2.5, 3.2, 2.4), (4.4, 2.0, 2.8)):  # grappes pendues
        out, side = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        c = out * d + V((0, 0, lerp([(r, z) for z, r in wall], d) + 0.4))
        crystal(glow, c, c + out * 0.3 + V((0, 0, -length)), 0.42)
        crystal(glow, c + side * 0.5, c + side * 0.9 + out * 0.6 + V((0, 0, -length * 0.55)), 0.28)


def brazier(p):
    gold, flame = p("Gold"), p("Aura", (0.05, 1000))
    for k in range(3):  # trépied
        a = 2 * math.pi * k / 3
        d = V((math.cos(a), math.sin(a), 0))
        tine(gold, d * 0.88 + V((0, 0, 0.15)), d * 0.62 + V((0, 0, 1.0)), d * 0.52 + V((0, 0, 1.7)),
             d * 0.7 + V((0, 0, 2.2)), r0=0.09, r1=0.06)
        ball(gold, d * 0.92 + V((0, 0, 0.12)), (0.17, 0.17, 0.12), segs=8)  # patte
    band(gold, 0.57, 0.57, 0.07, T((0, 0, 1.1)), segs=12, sides=6)
    rod(gold, (0, 0, 0.5), (0, 0, 2.0), 0.08, 0.1, 8)
    ball(gold, (0, 0, 0.5), 0.13)
    lathe(gold, [(1.95, 0), (1.95, 0.25), (2.05, 0.5), (2.25, 0.8), (2.5, 1.0), (2.72, 1.08), (2.8, 1.12),
                 (2.8, 0.98), (2.62, 0.92), (2.62, 0)], segs=20)  # coupe
    band(gold, 1.1, 1.1, 0.1, T((0, 0, 2.82)), segs=20, sides=6)
    for k in range(8):
        a = 2 * math.pi * (k + 0.5) / 8
        ball(gold, (0.95 * math.cos(a), 0.95 * math.sin(a), 2.42), 0.09, segs=6)
    # Flamme d'aura immobile (Neon) : une seule pièce fondue.
    ball(flame, (0, 0, 2.75), (0.85, 0.85, 0.3))
    limb(flame, (0, 0, 2.8), (0.12, 0.05, 3.6), (-0.06, 0.02, 4.5), r0=0.48, r1=0.05)
    for k in range(7):  # langues séparées, hautes et basses en alternance, qui tournent un peu
        a = 2 * math.pi * k / 7
        d, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        h = (0.7, 1.15, 0.85, 1.3, 0.75, 1.05, 0.9)[k]
        limb(flame, d * 0.5 + V((0, 0, 2.8)), d * 0.62 + t * 0.12 + V((0, 0, 2.8 + 0.45 * h)),
             d * 0.6 + t * 0.3 + V((0, 0, 2.8 + 1.0 * h)), r0=0.26, r1=0.04)


def crates(p):
    wood, gold, violet = p("Wood"), p("Gold"), p("Violet")

    def crate(c, s: float, turn: float):
        m = T(c) @ rot("Z", turn)
        e = s * 0.12
        box(wood, (0, 0, s / 2), (s * 0.94, s * 0.94, s * 0.94), m)
        for x in (-1, 1):
            for y in (-1, 1):
                box(wood, (x * (s - e) / 2, y * (s - e) / 2, s / 2), (e, e, s), m)  # montants
        for z in (e / 2, s - e / 2):
            for x in (-1, 1):
                box(wood, (x * (s - e) / 2, 0, z), (e, s, e), m)
            for y in (-1, 1):
                box(wood, (0, y * (s - e) / 2, z), (s, e, e), m)
        for y in (-1, 1):  # écharpe en diagonale
            box(wood, (0, y * s * 0.485, s / 2), (s * 1.15, e * 0.7, e * 0.9), m, turn=rot("Y", 45))
        for x in (-1, 1):  # coins d'or
            for y in (-1, 1):
                for z in (0.0, s):
                    box(gold, (x * s / 2, y * s / 2, z + (0.06 if z == 0 else -0.06)), (e * 1.2, e * 1.2, e * 1.2), m)

    crate((-0.9, 0.2, 0), 2.0, 8)
    crate((-0.75, 0.3, 2.0), 1.4, -14)
    g = V((1.15, -0.3, 0))
    box(violet, g + V((0, 0, 0.55)), (1.1, 1.1, 1.1), turn=rot("Z", 20))  # paquet cadeau
    box(gold, g + V((0, 0, 0.55)), (1.14, 0.22, 1.14), turn=rot("Z", 20))
    box(gold, g + V((0, 0, 0.55)), (0.22, 1.14, 1.14), turn=rot("Z", 20))
    for s in (-1, 1):  # nœud
        band(gold, 0.24, 0.24, 0.08, T(g + V((0, 0, 1.25))) @ rot("Z", 20) @ rot("Y", s * 35) @ rot("X", 90), segs=10)
    ball(gold, g + V((0, 0, 1.16)), 0.1)
    rng = random.Random(2)
    for i in range(5):  # pile de pièces
        disc(gold, (1.5 + rng.uniform(-0.03, 0.03), 0.75, 0.05 + 0.09 * i), (0, 0, 1), 0.28, 0.08, 12)
    for c, n in (((1.0, 1.0, 0.1), (0.3, 0.2, 1)), ((2.0, 0.6, 0.06), (0, 0, 1)), ((1.85, 1.15, 0.28), (0.9, 0.1, 0.4))):
        disc(gold, c, n, 0.28, 0.08, 12)


def valance(p):
    """Lambrequin festonné au bord avant de l'auvent du SHOP : 5 festons de 2,56, violet si i est pair (comme hub.luau)."""
    violet, pearl, gold = p("Violet"), p("Pearl"), p("Gold")
    w = 2.56
    for i in range(5):
        x = (i - 2) * w
        pts = ([(x - w / 2, 0), (x + w / 2, 0), (x + w / 2, -0.55)]
               + [(x + w / 2 * math.cos(math.pi * k / 8), -0.55 - 0.7 * math.sin(math.pi * k / 8)) for k in range(1, 8)]
               + [(x - w / 2, -0.55)])
        slab(violet if i % 2 == 0 else pearl, pts, 0.14)
        tine(gold, *[V((x + w / 2 * math.cos(math.pi * k / 8), 0, -0.55 - 0.7 * math.sin(math.pi * k / 8)))
                     for k in range(9)], r0=0.06, r1=0.06)  # passepoil
        ball(gold, (x, 0, -1.33), 0.09)  # gland
        rod(gold, (x, 0, -1.38), (x, 0, -1.72), 0.04, 0.12, 8)
    box(gold, (0, 0, -0.1), (12.85, 0.2, 0.14))
    rod(gold, (-6.5, 0, 0.08), (6.5, 0, 0.08), 0.12, 0.12, 10)  # tringle
    for s in (-1, 1):
        ball(gold, (s * 6.62, 0, 0.08), 0.2)


def counter_panel(p):
    """Façade du comptoir : collée contre l'avant du Counter (dos à y = 0), sous le plateau doré."""
    lilac, gold = p("Lilac"), p("Gold")
    for x in (-4, 0, 4):
        box(lilac, (x, -0.1, 1.7), (3.4, 0.2, 2.2))  # panneau
        for zz in (0.6, 2.8):
            box(gold, (x, -0.16, zz), (3.5, 0.12, 0.12))
        for dx in (-1.7, 1.7):
            box(gold, (x + dx, -0.16, 1.7), (0.12, 0.12, 2.32))
        disc(gold, (x, -0.25, 1.7), (0, -1, 0), 0.55, 0.1, 20)  # pièce
        star(lilac, (x, -0.32, 1.7), 0.34, 0.06)
    for x in (-6, -2, 2, 6):  # colonnettes
        rod(gold, (x, -0.12, 0.45), (x, -0.12, 2.8), 0.1, 0.1, 8)
        ball(gold, (x, -0.12, 2.84), 0.13)
    box(gold, (0, -0.1, 0.2), (12.0, 0.2, 0.4))  # plinthe
    box(gold, (0, -0.13, 3.0), (12.3, 0.26, 0.1))  # filet sous la corniche
    box(lilac, (0, -0.05, 3.225), (12.3, 0.1, 0.35))  # fond de la corniche
    for i in range(24):  # denticules, sous le débord du plateau (CounterTop dépasse de 0,3)
        box(lilac, (-5.75 + i * 0.5, -0.16, 3.22), (0.28, 0.22, 0.34))


def text(bm, s: str, c, size: float, depth: float, bold: float = 0.0):
    """Lettres en relief (police de Blender) dans le plan XZ, centrées en c, face vers -Y, épaisses de depth.
    bold : de combien le trait s'élargit de chaque côté."""
    cu = bpy.data.curves.new("_texte", "FONT")
    cu.body, cu.size, cu.extrude, cu.resolution_u = s, size, depth / 2, 2
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    cu.offset = bold
    obj = bpy.data.objects.new("_texte", cu)
    bpy.context.scene.collection.objects.link(obj)
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    tmp = bmesh.new()
    tmp.from_mesh(mesh)
    bmesh.ops.transform(tmp, matrix=T(c) @ rot("X", 90), verts=tmp.verts)
    relief.join(bm, tmp)
    bpy.data.objects.remove(obj)
    bpy.data.curves.remove(cu)
    bpy.data.meshes.remove(mesh)


def wall_lantern(gold, glow, x: float, y: float, z: float):
    """Lanterne d'applique : platine sur le mur (face avant en y), bras en col de cygne, lanterne pendue devant."""
    box(gold, (x, y - 0.05, z - 0.3), (0.5, 0.1, 1.0))
    tine(gold, V((x, y - 0.1, z - 0.6)), V((x, y - 0.6, z - 0.2)), V((x, y - 1.0, z + 0.35)), V((x, y - 1.25, z + 0.3)),
         r0=0.09, r1=0.06)
    lc = V((x, y - 1.25, z - 0.75))
    rod(gold, lc + V((0, 0, 1.05)), lc + V((0, 0, 0.7)), 0.03, 0.03, 4)
    bmesh.ops.create_cone(glow, cap_ends=True, segments=6, radius1=0.3, radius2=0.38, depth=0.8, matrix=T(lc))
    rod(gold, lc + V((0, 0, -0.47)), lc + V((0, 0, -0.38)), 0.4, 0.4, 6)
    rod(gold, lc + V((0, 0, 0.38)), lc + V((0, 0, 0.46)), 0.46, 0.46, 6)
    bmesh.ops.create_cone(gold, cap_ends=True, segments=6, radius1=0.5, radius2=0.08, depth=0.35,
                          matrix=T(lc + V((0, 0, 0.63))))
    ball(gold, lc + V((0, 0, -0.58)), 0.1, segs=6)


def shop_house(p):
    """Maison-boutique du hub, en arc de cercle : le dos suit le muret de l'île, la façade suit le même arc.
    Repère : façade de la porte vers y = 0, avant vers -Y, centre du hub en (0, -HUB). Le reste se lit en angle f depuis
    l'axe de la porte (degrés, + = à droite vu de face) et en distance r au centre du hub.
    - Dos : r = 68,4, la même courbe qu'avant (le bord intérieur du muret est un polygone à 24 côtés, à 68,61 au plus près).
    - Façade des ailes : r = 52, de f = 9,4 à 37,5 de chaque côté ; porte (x ±6,5), comptoir et vendeur : pas bougé.
    - Vitrines de f = 10,9 à 35,2, scène de r = 52 à 63,4, trois places de 8,1° (8,2 studs) par aile :
      f = 14,95 / 23,05 / 31,15 à droite (un socle rond chacune) ; à gauche un socle en f = -14,95 et un podium de dash
      sur les deux autres places (milieu f = -27,1). Pieds des mannequins : r = 58, z = 2,5 (boutique_hub.luau)."""
    pearl, lilac, violet, gold = p("Pearl"), p("Lilac"), p("Violet"), p("Gold")
    glow, velvet, pane, crys = p("Lamp"), p("Velvet"), p("Pane"), p("Crystal")
    HUB = 51.18
    RF, RB, RW, RM = 52.0, 68.4, 63.6, 58.0  # façade, dos, mur du fond des vitrines, mannequins
    END, F0, F1 = 37.5, 10.9, 35.2  # bout des ailes, bords des vitrines
    TOP, ZE = 16.0, 16.8  # haut des murs, dessus de la corniche
    BAY = (F1 - F0) / 3
    BAYS = [F0 + BAY * (k + 0.5) for k in range(3)]
    deg = math.degrees

    def at(f, r=0.0, z=0.0):  # repère posé à l'angle f : +Y vers le muret, +X vers les f croissants
        return T((0, -HUB, 0)) @ rot("Z", -f) @ T((0, r, z))

    def pt(f, r, z):
        return at(f, r, z).translation

    def sweep(bm, section, f0, f1, step=2.5):
        """Section [(r, z)] promenée le long de l'arc, de l'angle f0 à f1."""
        n = max(1, round(abs(f1 - f0) / step))
        loft(bm, [[pt(f0 + (f1 - f0) * k / n, r, z) for r, z in section] for k in range(n + 1)])

    def bar(bm, r0, r1, z0, z1, f0, f1, step=2.5):
        sweep(bm, [(r0, z0), (r1, z0), (r1, z1), (r0, z1)], f0, f1, step)

    def arc_pts(f0, f1, zs, rise, r, n=20):
        return [pt(f, r, z) for f, z in arch_pts(f0, f1, zs, rise, n)]

    def curtain(bm, f0, f1, r, z0, z1, folds, amp):
        """Rideau plissé, fermé derrière (dos plat)."""
        n = folds * 6
        loft(bm, [[pt(f0 + (f1 - f0) * k / n, r - amp * (0.5 + 0.5 * math.sin(2 * math.pi * k / 6)), z0),
                   pt(f0 + (f1 - f0) * k / n, r - amp * (0.5 + 0.5 * math.sin(2 * math.pi * k / 6)), z1),
                   pt(f0 + (f1 - f0) * k / n, r + 0.15, z1), pt(f0 + (f1 - f0) * k / n, r + 0.15, z0)]
                  for k in range(n + 1)])

    # --- Gros œuvre ---
    bar(pearl, RW, RB, 0, TOP, -END, END)  # mur du fond, dos sur la courbe du muret
    box(pearl, (0, 9.6, TOP / 2), (17, 6.2, TOP))  # derrière le vendeur
    for s in (-1, 1):
        box(pearl, (s * 7.5, 2.75, TOP / 2), (2, 7.5, TOP))  # montants de l'avant-corps
        bar(pearl, RF, RW + 0.2, 0, TOP, s * 8.2, s * F0, 1.4)  # pilastre côté porte
        bar(pearl, RF, RW + 0.2, 0, TOP, s * F1, s * END)  # pilastre et mur du bout
        bar(pearl, RF, RW + 0.2, 0, 1.8, s * F0, s * F1)  # soubassement de la vitrine
        bar(pearl, RF + 1.0, RW + 0.2, 14.2, TOP, s * F0, s * F1)  # plafond
        loft(pearl, [[pt(s * f, RF, z), pt(s * f, RF + 1.1, z), pt(s * f, RF + 1.1, TOP), pt(s * f, RF, TOP)]
                     for f, z in arch_pts(F0, F1, 10.4, 2.6, 24)])  # tympan
    slab(pearl, [(-6.5, TOP), (6.5, TOP)] + list(reversed(arch_pts(-6.5, 6.5, 10, 3.4))), 1.1, T((0, -0.45, 0)))
    box(pearl, (0, 3.45, (10 + TOP) / 2), (13, 6.1, TOP - 10))  # plafond de la niche de la porte
    bar(pearl, RF - 0.8, RB + 0.3, TOP, ZE, -END - 0.6, END + 0.6)  # corniche
    box(pearl, (0, -0.4, (TOP + ZE) / 2), (18.2, 3.2, ZE - TOP))

    # --- Parvis : arc pavé devant la boutique, bordé d'or ---
    bar(gold, 42.2, RF + 0.5, 0, 0.06, -END - 0.5, END + 0.5)
    bar(lilac, 42.8, RF + 0.5, 0, 0.1, -END + 0.1, END - 0.1)

    # --- Habillage de la façade ---
    for s in (-1, 1):
        bar(pearl, RF - 0.3, RF + 0.1, 0, 1.2, s * 9.2, s * (END + 0.3))
        bar(gold, RF - 0.4, RF + 0.1, 1.2, 1.32, s * 9.2, s * (END + 0.4))
        bar(gold, RF - 0.24, RF + 0.1, 15.1, 15.35, s * 9.2, s * (END + 0.2))  # bandeau d'or
        box(pearl, (s * 7.5, -1.15, 0.6), (2.3, 0.3, 1.2))
        box(gold, (s * 7.5, -1.2, 1.26), (2.3, 0.4, 0.12))
        for m, w in ((at(s * 10.1, RF), 1.4), (at(s * 36.35, RF), 2.0), (T((s * 7.5, -1, 0)), 2.0)):  # chapiteaux, cannelures
            box(gold, (0, -0.12, 14.3), (w + 0.2, 0.24, 0.5), m)
            box(gold, (0, -0.08, 2.15), (w + 0.1, 0.16, 0.2), m)
            for k in (-1, 0, 1):
                box(pearl, (k * w * 0.28, -0.05, 8.1), (0.16, 0.1, 11.5), m)
        for k in range(28):  # denticules des ailes
            box(pearl, (0, -0.35, TOP - 0.17), (0.5, 0.5, 0.34), at(s * (9.9 + 1.01 * k), RF))
        for k in range(6):  # rosaces de la frise
            disc(gold, pt(s * (F0 + BAY * (k + 0.5) / 2), RF - 0.05, 15.65), pt(0, 0, 0) - pt(s * (F0 + BAY * (k + 0.5) / 2), 1, 0),
                 0.2, 0.1, 8)
    box(gold, (0, -1.12, 15.22), (17, 0.24, 0.25))
    for x in [-8.55 + 0.9 * i for i in range(20)]:
        box(pearl, (x, -1.35, TOP - 0.17), (0.45, 0.5, 0.34))

    # --- Vitrines : une scène ouverte par aile ---
    for s in (-1, 1):
        bar(lilac, RF, RW, 1.8, 2.0, s * F0, s * F1)  # sol
        bar(gold, RF - 0.1, RF + 0.2, 1.95, 2.25, s * F0, s * F1)  # appui
        curtain(velvet, s * F0, s * F1, RW - 0.05, 2.0, 14.2, 15, 0.5)
        frame = [pt(s * (F0 + 0.15), RF - 0.12, 2.1)] + arc_pts(s * (F0 + 0.15), s * (F1 - 0.15), 10.4, 2.6, RF - 0.12) \
            + [pt(s * (F1 - 0.15), RF - 0.12, 2.1)]
        tine(gold, *frame, r0=0.2, r1=0.2)  # cadre doré
        tine(pearl, *arc_pts(s * (F0 - 0.4), s * (F1 + 0.4), 10.4, 3.15, RF - 0.18), r0=0.3, r1=0.3)  # archivolte
        slab(gold, [(-0.7, 12.7), (0.7, 12.7), (1.0, 14.6), (-1.0, 14.6)], 0.6, at(s * BAYS[1], RF - 0.15))  # clé
        bulbs = [(f, z) for f, z in arch_pts(F0 + 0.15, F1 - 0.15, 10.4, 2.6, 14)[1:-1]]
        for f, z in bulbs + [(f, z) for f in (F0 + 0.15, F1 - 0.15) for z in (4.0, 6.2, 8.4, 10.4)]:
            ball(glow, pt(s * f, RF - 0.36, z), 0.16, segs=6, rings=4)  # ampoules
        loft(pane, [[pt(s * f, RF + 0.25, 2.2), pt(s * f, RF + 0.33, 2.2), pt(s * f, RF + 0.33, z), pt(s * f, RF + 0.25, z)]
                    for f, z in arch_pts(F0, F1, 10.4, 2.6, 16)])  # vitre
        bar(glow, RW - 0.8, RW - 0.62, 13.3, 13.5, s * (F0 + 0.3), s * (F1 - 0.3))  # rampe lumineuse
        for f, side in ((F0, 1), (F1, -1)):  # rideaux des murs de côté : rien devant les mannequins, même vus de biais
            m, n = at(s * f), 36
            folds = [(s * side * 0.45 * (0.5 + 0.5 * math.sin(2 * math.pi * k / 6)), RF + 1.3 + 10 * k / n) for k in range(n + 1)]
            loft(velvet, [[m @ V((x, y, 2.0)), m @ V((x, y, 14.2)), m @ V((-s * side * 0.15, y, 14.2)),
                           m @ V((-s * side * 0.15, y, 2.0))] for x, y in folds])
        # Fond : une grande arche dorée par place, colonnettes entre les places
        spans = [(BAYS[0], 0.5), (BAYS[1], 0.5), (BAYS[2], 0.5)] if s > 0 else [(BAYS[0], 0.5), ((BAYS[1] + BAYS[2]) / 2, 1.0)]
        for f, half in spans:
            a0, a1 = f - half * BAY + 0.75, f + half * BAY - 0.75
            pts = [pt(s * a0, RW - 0.75, 2.0)] + arc_pts(s * a0, s * a1, 9.0, 2.6, RW - 0.75, 12) + [pt(s * a1, RW - 0.75, 2.0)]
            tine(gold, *pts, r0=0.16, r1=0.16)
            crystal(crys, pt(s * f, RW - 0.85, 11.5), pt(s * f, RW - 0.85, 13.0), 0.34)
        for f in ([F0 + BAY, F0 + 2 * BAY] if s > 0 else [F0 + BAY]):
            sub(p, lambda q: (lathe(q("Pearl"), [(2, 0), (2, 0.55), (2.5, 0.55), (2.7, 0.36), (11.6, 0.3), (11.9, 0.55), (12.2, 0.55),
                                                 (12.2, 0)], segs=10),
                              lathe(q("Gold"), [(2.68, 0.3), (2.68, 0.45), (2.86, 0.45), (2.86, 0.3)], segs=10),
                              lathe(q("Gold"), [(11.4, 0.28), (11.4, 0.43), (11.6, 0.43), (11.6, 0.28)], segs=10),
                              ball(q("Gold"), (0, 0, 12.55), 0.4, segs=10)), at(s * f, RW - 1.0))

    def pedestal(q):
        """Socle rond d'un mannequin : dessus en z = 2,5, anneau lumineux sous le bord doré."""
        lathe(q("Pearl"), [(2.0, 0), (2.0, 3.5), (2.12, 3.5), (2.12, 3.15), (2.5, 3.15), (2.5, 0)], segs=28)
        lathe(q("Lamp"), [(2.12, 3.1), (2.12, 3.24), (2.3, 3.24), (2.3, 3.1)], segs=28)
        lathe(q("Gold"), [(2.34, 3.1), (2.34, 3.34), (2.53, 3.34), (2.53, 3.0), (2.45, 3.0)], segs=28)

    for f in (BAYS[0], BAYS[1], BAYS[2], -BAYS[0]):
        sub(p, pedestal, at(f, RM))
    # Podium de dash : bande de 14,8 studs, bords dorés et lumineux, chevrons qui partent du milieu vers les bouts
    mid, half, w = -(BAYS[1] + BAYS[2]) / 2, BAY - 0.8, 2.5
    bar(pearl, RM - w, RM + w, 2.0, 2.5, mid - half, mid + half)
    for side in (-1, 1):
        bar(gold, RM + side * w - 0.1, RM + side * w + 0.1, 2.34, 2.53, mid - half, mid + half)
        bar(glow, RM + side * w - 0.06, RM + side * w + 0.06, 2.1, 2.26, mid - half, mid + half)
        bar(gold, RM - w - 0.1, RM + w + 0.1, 2.34, 2.53, mid + side * (half - 0.1), mid + side * (half + 0.1), 1)
        for k in range(4):
            m = at(mid + side * (2.2 + 1.5 * k), RM, 2.505)
            for y in (-1.5, 1.5):
                slab(violet, [(0, 0), (side * 0.55, 0), (side * -0.15, y), (side * -0.7, y)], 0.03, m @ rot("X", -90))

    # --- Porte : comptoir, éventail lumineux, lambrequin, étagères ---
    box(pearl, (0, 0.9, 1.7), (12, 3, 3.4))  # comptoir (devant à y = -0,6)
    box(gold, (0, 0.9, 3.6), (12.6, 3.6, 0.4))
    sub(p, counter_panel, T((0, -0.6, 0)))
    sub(p, valance, T((0, -0.75, 10.0)))
    door = [(-6.6, 1.35)] + arch_pts(-6.6, 6.6, 10, 3.5, 16) + [(6.6, 1.35)]
    tine(gold, *[V((x, -1.12, z)) for x, z in door], r0=0.2, r1=0.2)
    tine(pearl, *[V((x, -1.18, z)) for x, z in arch_pts(-7.2, 7.2, 10, 4.15, 16)], r0=0.3, r1=0.3)
    slab(gold, [(-0.7, 13.1), (0.7, 13.1), (1.0, 14.9), (-1.0, 14.9)], 0.7, T((0, -1.2, 0)))  # clé
    slab(glow, arch_pts(-6.5, 6.5, 10, 3.4), 0.1, T((0, 0.35, 0)))  # fond lumineux de l'imposte
    slab(gold, arch_pts(-1.3, 1.3, 10, 1.0), 0.2, T((0, 0.15, 0)))
    for k in range(1, 9):  # rayons de l'imposte
        t = math.pi * k / 9
        rod(gold, (1.35 * math.cos(t), 0.15, 10 + 1.05 * math.sin(t)), (6.3 * math.cos(t), 0.15, 10 + 3.3 * math.sin(t)),
            0.09, 0.09, 6)
    tine(gold, *[V((x, 0.15, z)) for x, z in arch_pts(-3.9, 3.9, 10, 2.2, 10)], r0=0.08, r1=0.08)
    box(lilac, (0, 2.75, 0.06), (13, 7.5, 0.12))  # sol de la niche
    for i in range(8):
        for j in range(5):
            if (i + j) % 2 == 0:
                box(pearl, (-5.6875 + i * 1.625, -0.25 + j * 1.5, 0.08), (1.6, 1.48, 0.12))
    box(lilac, (0, 6.45, 5.5), (12.6, 0.1, 8.8))  # lambris du fond
    for z in (3.4, 5.6, 7.8):  # étagères
        box(gold, (0, 6.05, z), (11, 0.8, 0.14))
        for x in (-5, 0, 5):
            box(gold, (x, 6.35, z - 0.25), (0.14, 0.3, 0.4))
    for z, xs in ((3.47, (-4, 4)), (7.87, (-2.4, 2.4))):  # cristaux
        for x in xs:
            for dx, h, r in ((-0.35, 1.1, 0.2), (0.1, 1.5, 0.24), (0.45, 0.9, 0.17)):
                crystal(crys, (x + dx, 6.05, z), (x + dx * 1.6, 5.95, z + h), r)
    for x in (-3, 3):  # cadeaux
        box(violet, (x, 6.05, 6.17), (1.0, 0.8, 1.0))
        box(gold, (x, 6.05, 6.17), (1.04, 0.84, 0.14))
        box(gold, (x, 6.05, 6.17), (0.14, 0.84, 1.04))
        ball(gold, (x, 6.05, 6.75), (0.22, 0.12, 0.16), segs=8)
    for x in (-1.2, 1.2):  # piles de pièces
        for i in range(4):
            disc(gold, (x, 6.05, 5.71 + 0.09 * i), (0, 0, 1), 0.3, 0.08, 10)

    # --- Toit en croupe le long de l'arc : rangs de tuiles en gradins devant ; le dos descend sur la courbe du muret ---
    R0, RR, RISE, LIP, N = RF - 0.8, 58.6, 7.0, 0.18, 9  # avant-toit, faîte, hauteur, saillie, rangs
    RUN, RE, ZR = RR - R0, RB + 0.1, ZE + RISE

    def edge(d):  # bout du toit (angle) quand la pente a avancé de d
        return END + deg((0.6 - d) / RR)

    def ring(z, lip):
        t = max(0.0, (z - ZE) / RISE)
        e = edge(t * RUN) + deg(lip / RR)
        n = 28
        front = [pt(-e + 2 * e * k / n, R0 + t * RUN - lip, z) for k in range(n + 1)]
        back = [pt(e - 2 * e * k / n, RE + (RR + 0.05 - RE) * t, z) for k in range(n + 1)]
        return front + back
    h = RISE / N
    loft(violet, [ring(ZE - 0.2, LIP)] + [r for k in range(N) for r in (ring(ZE + k * h, LIP), ring(ZE + (k + 1) * h, 0))])
    slope, e1 = RISE / RUN, edge(RUN)
    for k in range(-25, 26):  # tuiles canal de la pente avant
        f = k * 1.55
        d = min(RUN, 0.6 - math.radians(abs(f) - END) * RR) - 0.3
        if d > 0.5 and abs(f) > 6:  # au milieu : cachées par le fronton
            rod(violet, pt(f, R0 - 0.12, ZE + 0.05), pt(f, R0 + d - 0.12, ZE + d * slope), 0.17, 0.17, 6)
    for s in (-1, 1):
        for k in range(12):  # tuiles des croupes
            r = R0 + 0.8 + 1.4 * k
            d = min(r - R0, (RE - r) * RUN / (RE - RR)) - 0.3
            if d > 0.5:
                rod(violet, pt(s * (edge(0) + 0.12), r, ZE + 0.05), pt(s * (edge(d) + 0.12), r, ZE + d * slope), 0.17, 0.17, 6)
        top = pt(s * e1, RR, ZR)
        for r in (R0 - LIP, RE):  # arêtiers dorés
            a = pt(s * (edge(0) + 0.15), r, ZE)
            rod(gold, a, top + V((0, 0, 0.1)), 0.22, 0.22, 8)
            ball(gold, a, 0.34)
        ball(gold, top + V((0, 0, 0.2)), 0.5)  # bouts du faîte, épis en cristal
        rod(gold, top + V((0, 0, 0.5)), top + V((0, 0, 1.1)), 0.2, 0.08, 6)
        crystal(crys, top + V((0, 0, 1.0)), top + V((0, 0, 3.0)), 0.4)
        bar(gold, R0 - LIP - 0.12, RE, ZE - 0.2, ZE, s * (edge(0) + 0.18), s * (edge(0) + 0.3), 1)
        for f in (BAYS[0] + BAY / 2, BAYS[1] + BAY / 2):  # touffes de cristaux sur le faîte, entre les lucarnes
            for dx, h2, lean in ((-0.4, 1.2, -0.3), (0.0, 1.8, 0.0), (0.4, 1.1, 0.3)):
                crystal(crys, at(s * f, RR, ZR) @ V((dx, 0, 0.1)), at(s * f, RR, ZR) @ V((dx + lean, 0, h2)), 0.24)
    tine(gold, *[pt(-e1 + 2 * e1 * k / 22, RR, ZR + 0.15) for k in range(23)], r0=0.3, r1=0.3, segs=8)  # faîte
    bar(gold, R0 - LIP - 0.12, R0 - LIP, ZE - 0.2, ZE, -edge(0) - 0.2, edge(0) + 0.2)  # bordure d'avant-toit

    # --- Lucarnes rondes, une au-dessus de chaque place ---
    def dormer(q):
        slab(q("Pearl"), [(-1.8, ZE - 0.2), (1.8, ZE - 0.2)] + list(reversed(arch_pts(-1.8, 1.8, ZE + 2.0, 1.8))), 4.6,
             T((0, 1.2, 0)))
        arcade(q("Violet"), 1.75, 2.2, 4.8, T((0, 1.1, ZE + 2.0)), segs=12)
        band(q("Gold"), 0.95, 0.95, 0.16, T((0, -1.15, ZE + 1.8)) @ rot("X", 90), segs=16, sides=6)
        disc(q("Lamp"), (0, -1.12, ZE + 1.8), (0, -1, 0), 0.9, 0.06, 16)
        box(q("Gold"), (0, -1.18, ZE + 1.8), (1.8, 0.08, 0.1))
        box(q("Gold"), (0, -1.18, ZE + 1.8), (0.1, 0.08, 1.8))
        ball(q("Gold"), (0, -1.2, ZE + 4.05), 0.22)
        rod(q("Gold"), (0, -1.2, ZE + 4.2), (0, -1.2, ZE + 4.7), 0.08, 0.01, 6)

    for f in BAYS:
        for s in (-1, 1):
            sub(p, dormer, at(s * f, RF))

    # --- Fronton de l'avant-corps : pignon couvert, plaque SHOP ---
    zp = ZE + 6.6  # pointe
    slab(pearl, [(-8.5, ZE), (8.5, ZE), (0, zp - 0.2)], 8.0, T((0, 2.2, 0)))
    slab(violet, [(-9.2, ZE - 0.25), (-8.6, ZE - 0.25), (0, zp - 0.35), (8.6, ZE - 0.25), (9.2, ZE - 0.25), (0, zp + 0.25)],
         8.5, T((0, 2.05, 0)))
    tine(gold, V((-8.7, -1.95, ZE - 0.1)), V((0, -1.95, zp - 0.15)), V((8.7, -1.95, ZE - 0.1)), r0=0.2, r1=0.2)
    for sx in (-1, 1):  # tuiles canal du toit du fronton, dans le sens de la pente
        for y in [-1.7 + 0.85 * i for i in range(8)]:
            rod(violet, (0, y, zp + 0.35), (sx * 9.0, y, ZE - 0.1), 0.16, 0.16, 6)
    rod(gold, (0, -2.25, zp + 0.4), (0, 6.2, zp + 0.4), 0.22, 0.22, 8)  # faîtage du fronton
    zs = ZE + 2.05
    box(violet, (0, -1.85, zs), (9.2, 0.12, 2.3))
    tine(gold, *[V((x, -1.92, zs + z)) for x, z in ((-4.6, -1.15), (4.6, -1.15), (4.6, 1.15), (-4.6, 1.15), (-4.6, -1.15))],
         r0=0.14, r1=0.14)
    text(gold, "SHOP", (0, -1.98, zs), 2.3, 0.24, 0.03)
    star(gold, (0, -1.95, ZE + 4.5), 0.75, 0.2)
    for s in (-1, 1):
        ball(gold, (s * 8.7, -1.9, ZE + 0.25), 0.3)
        crystal(crys, (s * 8.7, -1.9, ZE + 0.4), (s * 8.7, -1.9, ZE + 1.6), 0.22)
    ball(gold, (0, -1.9, zp + 0.6), 0.4)
    crystal(crys, (0, -1.9, zp + 0.8), (0, -1.9, zp + 2.6), 0.32)

    # --- Coupole au-dessus de la porte : tambour à huit fenêtres, dôme violet à nervures d'or, étoile ---
    m = T((0, RR - HUB + 0.4, 0))
    lathe(pearl, [(ZR - 2.4, 0), (ZR - 2.4, 4.5), (ZR + 0.3, 4.5), (ZR + 0.3, 4.1), (ZR + 3.6, 4.1), (ZR + 3.6, 4.6),
                  (ZR + 4.0, 4.6), (ZR + 4.0, 0)], m @ rot("Z", 22.5), 8)
    for z, r in ((ZR + 0.4, 4.35), (ZR + 3.55, 4.4)):
        lathe(gold, [(z - 0.12, r - 0.4), (z - 0.12, r), (z + 0.12, r), (z + 0.12, r - 0.4)], m @ rot("Z", 22.5), 8)
    profile = [(ZR + 4.0, 4.7), (ZR + 4.25, 4.7), (ZR + 5.6, 4.35), (ZR + 6.9, 3.5), (ZR + 7.9, 2.2), (ZR + 8.5, 0.7)]
    lathe(violet, [(ZR + 4.0, 0)] + profile + [(ZR + 8.5, 0)], m, 24)
    for k in range(8):
        turn = m @ rot("Z", 45 * k)
        a = 3.79  # plat du tambour
        slab(glow, [(-0.75, ZR + 0.8), (0.75, ZR + 0.8)] + list(reversed(arch_pts(-0.75, 0.75, ZR + 2.3, 0.75, 8))), 0.1,
             turn @ T((0, -a - 0.02, 0)))
        tine(gold, *[turn @ V((x, -a - 0.08, z)) for x, z in [(-0.8, ZR + 0.8)] + arch_pts(-0.8, 0.8, ZR + 2.3, 0.8, 6)
                     + [(0.8, ZR + 0.8)]], r0=0.1, r1=0.1, segs=4)
        tine(gold, *[turn @ V((0, -r - 0.02, z)) for z, r in profile[1:]], r0=0.14, r1=0.1)  # nervures
    lathe(gold, [(ZR + 8.4, 0), (ZR + 8.4, 0.95), (ZR + 8.7, 0.95), (ZR + 9.1, 0.4), (ZR + 9.6, 0.25), (ZR + 9.6, 0)], m, 12)
    star(gold, (0, RR - HUB + 0.4, ZR + 11.1), 1.7, 0.42)
    star(glow, (0, RR - HUB + 0.4, ZR + 11.1), 2.0, 0.16)

    # --- Bouts des ailes : panneau et œil-de-bœuf ; lanternes ; jardinières et caisses ---
    for s in (-1, 1):
        m, c = at(s * END), (RF + RB) / 2
        box(pearl, (s * 0.15, c, 0.6), (0.3, RB - RF, 1.2), m)
        box(gold, (s * 0.2, c, 1.26), (0.4, RB - RF, 0.12), m)
        box(gold, (s * 0.12, c, 15.22), (0.24, RB - RF, 0.25), m)
        for k in range(16):
            box(pearl, (s * 0.35, RF + 0.6 + 1.02 * k, TOP - 0.17), (0.5, 0.5, 0.34), m)
        box(lilac, (s * 0.05, c, 8.2), (0.1, 9, 9.4), m)
        tine(gold, *[m @ V((s * 0.12, c + y, z)) for y, z in ((-4.5, 3.5), (4.5, 3.5), (4.5, 12.9), (-4.5, 12.9), (-4.5, 3.5))],
             r0=0.14, r1=0.14)
        band(gold, 1.6, 1.6, 0.22, m @ T((s * 0.15, c, 8.6)) @ rot("Y", 90), segs=20, sides=6)
        disc(glow, m @ V((s * 0.1, c, 8.6)), m.to_3x3() @ V((1, 0, 0)), 1.5, 0.06, 20)
        for turn in (0, 90):
            box(gold, (s * 0.16, c, 8.6), (0.1, 0.14, 3.1), m, rot("X", turn))
        wall_lantern(gold, glow, s * 7.5, -1.0, 7.4)
        sub(p, lambda q: wall_lantern(q("Gold"), q("Lamp"), 0, 0, 7.4), at(s * 36.35, RF))
        sub(p, planter, at(s * 10.9, RF - 2.6), salt=(s + 1) // 2)
    sub(p, crates, at(36.4, RF - 2.3) @ rot("Z", 8))


def garland(p):
    """Guirlande de fanions : corde dorée en chaînette entre deux boules d'attache (le haut de l'objet), écartées de
    19 studs. objets_hub.luau l'étire sur X pour la tendre entre deux points."""
    gold, violet = p("Gold"), p("Violet")
    L, sag, n = 19.0, 2.0, 16

    def z(x):
        return sag * (2 * x / L) ** 2

    tine(gold, *[(x, 0, z(x)) for x in (L * (i / 16 - 0.5) for i in range(17))], r0=0.08, r1=0.08, segs=4)
    for s in (-1, 1):
        ball(gold, (s * L / 2, 0, sag), 0.16, segs=6)
    for i in range(n):
        x = L * ((i + 0.5) / n - 0.5)
        slab(violet if i % 2 else gold, [(x - 0.4, z(x - 0.4) - 0.04), (x, z(x) - 1.15), (x + 0.4, z(x + 0.4) - 0.04)],
             0.04)


def flower_box(p):
    """Jardinière en planches au bord de l'allée, buisson fleuri de lilas."""
    wood, leaf, lilac = p("Wood"), p("Leaf", (0.1, 500, 0.25, 0.9)), p("Lilac")
    w, d, h = 3.2, 1.3, 0.9
    box(wood, (0, 0, 0.06), (w, d, 0.12))  # fond
    for s in (-1, 1):
        for zz in (0.25, 0.69):  # deux planches par côté
            box(wood, (0, s * d / 2, zz), (w, 0.1, 0.4))
            box(wood, (s * w / 2, 0, zz), (0.1, d, 0.4))
        for t in (-1, 1):  # montants aux coins
            box(wood, (s * w / 2, t * d / 2, (h + 0.06) / 2), (0.18, 0.18, h + 0.06))
    blobs = (((-0.85, 0, 1.0), (0.75, 0.6, 0.45)), ((0, 0.05, 1.1), (0.8, 0.62, 0.55)), ((0.85, 0, 1.0), (0.75, 0.6, 0.45)),
             ((-0.4, -0.1, 1.45), (0.55, 0.45, 0.4)), ((0.45, 0.1, 1.45), (0.55, 0.45, 0.4)))
    for c, r in blobs:
        ball(leaf, c, r)
    rng, flowers = random.Random(8), []
    for _ in range(400):  # fleurs, seulement là où aucune autre boule du buisson ne les cache
        j = rng.randrange(len(blobs))
        c, r = blobs[j]
        dd = V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0.2, 1))).normalized()
        q = V(c) + V((dd.x * r[0], dd.y * r[1], dd.z * r[2]))
        if any(sum(((q[i] - c2[i]) / r2[i]) ** 2 for i in range(3)) < 1.05 for k, (c2, r2) in enumerate(blobs) if k != j):
            continue
        if any((q - f).length < 0.55 for f in flowers):
            continue
        star(lilac, (0, 0, 0), 0.17, 0.06, facing(q, dd), inner=0.55)
        flowers.append(q)
        if len(flowers) == 11:
            break


def info_panel(p):
    """Panneau d'infos près de l'arrivée, pareil devant et derrière. L'écran (Part « Screen », 6,2 × 4,2, centre à
    4 studs du sol, posée par objets_hub.luau) se loge dans le cadre doré du côté tourné vers le Spawn."""
    wood, gold = p("Wood"), p("Gold")
    box(wood, (0, 0, 4.0), (7.2, 0.24, 4.8))  # planche du fond
    for s in (-1, 1):
        box(wood, (s * 3.75, 0, 0.15), (0.7, 0.7, 0.3))  # pieds
        box(wood, (s * 3.75, 0, 3.4), (0.36, 0.36, 6.4))  # poteaux
        box(wood, (0, s * 0.42, 6.75), (8.0, 0.95, 0.12), turn=rot("X", -s * 28))  # toit à deux pans
    for y in (-0.19, 0.19):  # cadre doré
        for zz in (1.8, 6.2):
            box(gold, (0, y, zz), (6.6, 0.14, 0.2))
        for s in (-1, 1):
            box(gold, (s * 3.2, y, 4.0), (0.2, 0.14, 4.2))
    rod(gold, (-4.05, 0, 7.02), (4.05, 0, 7.02), 0.08, 0.08, 6)  # faîtage
    rod(gold, (0, 0, 7.0), (0, 0, 7.3), 0.05, 0.05, 6)
    star(gold, (0, 0, 7.6), 0.42, 0.08)


def mist_layer(p):
    """Nappe de brume sous le bord de l'île : anneau très plat (couleur Mist, translucide dans objets_hub.luau),
    bord ondulé. Harmoniques paires seulement : l'anneau reste centré sur l'île."""
    bm = p("Mist")
    n, r0 = 48, 30.0
    top, bot, out = [], [], []
    for k in range(n):
        a = 2 * math.pi * k / n
        r1 = 84 + 3 * math.cos(4 * a) + 2 * math.cos(6 * a + 1) + 1.5 * math.cos(10 * a + 2)
        c, s = math.cos(a), math.sin(a)
        top.append(bm.verts.new((r0 * c, r0 * s, 0.8)))
        bot.append(bm.verts.new((r0 * c, r0 * s, -0.8)))
        out.append(bm.verts.new((r1 * c, r1 * s, 0.25 * math.cos(8 * a))))
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((top[k], out[k], out[k2], top[k2]))
        bm.faces.new((bot[k], bot[k2], out[k2], out[k]))
        bm.faces.new((top[k2], bot[k2], bot[k], top[k]))  # paroi intérieure, cachée dans la roche


# --- Podium du hub (#261) ----------------------------------------------------------------------------------------------
# Une île, un socle et un cadre de carte par joueur du top 3 : mêmes maillages pour les trois, agrandis pour le n°1.
# « Trim » prend la couleur du rang à la pose (or, argent, bronze). Origines : dessus du dallage (île), bas (socle),
# milieu de la carte, de 10 × 14,29 (cadre et couronne) ; l'avant regarde -Y.
def podium_islet(p):
    """Île d'un joueur : roche en pointe, herbe qui déborde, dallage de marbre au ras de z = 0, buissons derrière."""
    rock, leaf = p("Rock", (0.22, 1300, 0.6, 2.4)), p("Leaf", (0.16, 1000, 0.2, 1.1))
    pearl, trim, glow = p("Pearl"), p("Trim"), p("Crystal")
    rng = random.Random(23)
    wall = [(-12.2, 0), (-10.6, 0.8), (-8.4, 1.9), (-6.2, 3.3), (-4.2, 4.8), (-2.6, 6.1), (-1.6, 6.9), (-1.0, 7.0)]
    lathe(rock, [(-1.0, 0)] + wall[::-1], segs=28)
    for k in range(9):  # lames de roche, penchées comme la paroi
        a = 2 * math.pi * k / 9 + rng.uniform(-0.2, 0.2)
        z = rng.uniform(-6.0, -2.0)
        r = lerp(wall, z) - 0.4
        ball(rock, (r * math.cos(a), r * math.sin(a), z), (1.0, rng.uniform(1.3, 2.1), rng.uniform(1.9, 2.9)),
             turn=rot("Z", math.degrees(a)) @ rot("Y", 36))
    for a, d, z, length in ((0.7, 3.4, -5.0, 5.0), (2.9, 3.0, -5.6, 5.4), (4.9, 3.6, -4.8, 4.4)):  # pointes autour
        c = V((d * math.cos(a), d * math.sin(a), z))
        rod(rock, c, c + V((0.25 * math.cos(a), 0.25 * math.sin(a), -length)), 1.25, 0.15, 8)
    rod(rock, (0.2, 0.1, -10.5), (0.5, 0.3, -14.5), 1.0, 0.12, 8)
    ball(leaf, (0, 0, -0.85), (7.7, 7.7, 0.7), segs=28)
    for k in range(20):  # touffes serrées au bord, qui retombent un peu sur la roche
        a = 2 * math.pi * k / 20 + rng.uniform(-0.1, 0.1)
        drop = rng.uniform(0.55, 1.15)
        ball(leaf, (7.05 * math.cos(a), 7.05 * math.sin(a), -0.75 - drop * 0.35), (0.8, rng.uniform(1.1, 1.6), drop),
             turn=rot("Z", math.degrees(a)))
    for c, r in (((5.5, 3.4, 0.3), 1.25), ((4.1, 5.0, 0.2), 1.0), ((6.4, 1.9, 0.0), 0.8),
                 ((-5.6, 3.2, 0.25), 1.15), ((-4.3, 4.9, 0.2), 1.05), ((-6.5, 1.6, 0.0), 0.75)):
        ball(leaf, c, (r, r, r * 0.85))
    lathe(pearl, [(-0.6, 0), (-0.6, 5.75), (-0.12, 5.75), (0, 5.6), (0, 0)], segs=32)  # dallage rond
    band(trim, 5.72, 5.72, 0.16, T((0, 0, -0.1)), segs=32, sides=6)
    for s in (-1, 1):  # cristaux de part et d'autre, un peu en avant
        for p0, p1, r in (((6.15, -1.6, -0.4), (6.5, -1.9, 2.9), 0.42), ((6.5, -0.8, -0.4), (7.2, -0.6, 1.9), 0.3),
                          ((5.75, -2.5, -0.4), (6.0, -3.2, 1.4), 0.26)):
            crystal(glow, (s * p0[0], *p0[1:]), (s * p1[0], *p1[1:]), r)
    for a, d, length in ((0.2, 5.0, 3.4), (1.8, 4.6, 2.8), (3.4, 5.1, 3.2), (4.3, 4.4, 3.8), (5.5, 5.0, 2.8)):  # grappes pendues
        out, side = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        c = out * d + V((0, 0, lerp([(r, z) for z, r in wall], d) + 0.6))
        crystal(glow, c, c + out * 0.7 + V((0, 0, -length)), 0.46)
        crystal(glow, c + side * 0.6, c + side * 1.1 + out * 0.9 + V((0, 0, -length * 0.6)), 0.3)


def podium_block(p):
    """Socle rond du podium, 3,4 de haut : marche, fût violet entre pilastres nacrés, corniche, écusson devant."""
    pearl, trim, violet = p("Pearl"), p("Trim"), p("Violet")
    lathe(pearl, [(0, 0), (0, 5.1), (0.34, 5.1), (0.44, 5.0), (0.44, 4.7), (0.66, 4.55), (0.78, 4.3), (0.78, 0)], segs=32)
    lathe(violet, [(0.7, 0), (0.7, 4.05), (2.7, 4.05), (2.7, 0)], segs=32)  # fût
    lathe(pearl, [(2.62, 0), (2.62, 4.3), (2.78, 4.5), (2.95, 4.85), (3.28, 4.95), (3.4, 4.82), (3.4, 0)], segs=32)  # corniche
    band(trim, 5.02, 5.02, 0.13, T((0, 0, 0.42)), segs=32, sides=4)
    band(trim, 4.88, 4.88, 0.2, T((0, 0, 3.08)), segs=32, sides=6)
    band(trim, 4.15, 4.15, 0.13, T((0, 0, 2.6)), segs=32, sides=4)
    for k in range(10):  # pilastres ; l'avant reste libre pour l'écusson
        deg = -90 + 36 * (k + 0.5)
        m = rot("Z", deg)
        box(pearl, (4.12, 0, 1.7), (0.34, 0.75, 1.95), m=m)
        box(trim, (4.12, 0, 2.52), (0.44, 0.9, 0.16), m=m)
        box(trim, (4.12, 0, 0.88), (0.44, 0.9, 0.16), m=m)
    shield = [(-1.35, 3.1), (0, 3.42), (1.35, 3.1), (1.35, 1.55), (0.95, 0.75), (0, 0.18), (-0.95, 0.75), (-1.35, 1.55)]
    slab(trim, shield, 0.5, T((0, -4.85, 0)))
    slab(violet, [(x * 0.82, 1.85 + (z - 1.85) * 0.82) for x, z in shield], 0.16, T((0, -5.14, 0)))


def podium_number(n: str):
    """Chiffre en relief de l'écusson, à part : c'est la seule pièce qui change d'un socle à l'autre."""
    return lambda p: text(p("Trim"), n, (0, 0, 0), 2.3, 0.24, 0.09)


def rounded(w: float, h: float, r: float, n: int = 5):
    """Contour [(x, z)] d'un rectangle w × h centré, aux coins arrondis de rayon r."""
    out = []
    for cx, cz, a0 in ((w / 2 - r, h / 2 - r, 0), (r - w / 2, h / 2 - r, 90), (r - w / 2, r - h / 2, 180), (w / 2 - r, r - h / 2, 270)):
        out += [(cx + r * math.cos(math.radians(a0 + 90 * i / n)), cz + r * math.sin(math.radians(a0 + 90 * i / n)))
                for i in range(n + 1)]
    return out


def tube(bm, outline, r: float, y: float, sides: int = 6):
    """Jonc fermé qui suit un contour [(x, z)] à la profondeur y."""
    n, rings = len(outline), []
    for i in range(n):
        a, b = V(outline[i - 1]), V(outline[(i + 1) % n])
        d = (b - a).normalized()
        out = V((d.y, 0, -d.x))
        c = V((outline[i][0], y, outline[i][1]))
        rings.append([c + out * r * math.cos(2 * math.pi * j / sides) + V((0, 1, 0)) * r * math.sin(2 * math.pi * j / sides)
                      for j in range(sides)])
    loft(bm, rings + [rings[0]], caps=False)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)


def podium_frame(p):
    """Cadre d'une carte de 10 × 14,29 (Screen, milieu à l'origine, face avant à y = -0,1) : dos nacré, double jonc,
    coins ornés, fronton à l'étoile, pendant de cristal."""
    pearl, trim, violet, glow = p("Pearl"), p("Trim"), p("Violet"), p("Crystal")
    slab(pearl, rounded(11.9, 16.2, 1.3), 0.55, T((0, 0.4, 0)))
    tube(trim, rounded(10.35, 14.65, 0.75), 0.24, -0.05)
    tube(trim, rounded(11.9, 16.2, 1.3), 0.17, 0.16)
    for sx in (-1, 1):
        for sz in (-1, 1):  # coins : losange violet serti
            c = (sx * 5.35, -0.02, sz * 7.5)
            box(trim, c, (1.35, 0.5, 1.35), turn=rot("Y", 45))
            box(violet, (c[0], -0.3, c[2]), (0.82, 0.16, 0.82), turn=rot("Y", 45))
        for z in (-2.4, 0, 2.4):
            ball(trim, (sx * 5.62, 0.1, z), (0.2, 0.16, 0.5), segs=8)  # perles du cadre
    slab(pearl, [(2.9 * math.cos(math.pi * i / 14), 7.9 + 2.2 * math.sin(math.pi * i / 14)) for i in range(15)], 0.6,
         T((0, 0.3, 0)))  # fronton
    tine(trim, *[V((2.9 * math.cos(math.pi * i / 14), 0.0, 7.95 + 2.2 * math.sin(math.pi * i / 14))) for i in range(15)],
         r0=0.17, r1=0.17)
    star(trim, (0, -0.1, 8.95), 0.85, 0.35)
    for s in (-1, 1):  # volutes de part et d'autre du fronton
        tine(trim, V((s * 3.0, 0, 8.0)), V((s * 3.7, 0, 8.55)), V((s * 4.35, 0, 8.6)), V((s * 4.6, 0, 8.25)), r0=0.2, r1=0.1)
        ball(trim, (s * 4.55, 0, 8.2), 0.22, segs=8)
    lathe(trim, [(-0.75, 0), (-0.75, 0.3), (-0.5, 0.42), (-0.2, 0.75), (0.1, 0.8), (0.1, 0)], m=T((0, 0.15, -8.2)), segs=10)
    crystal(glow, (0, 0.15, -8.8), (0, 0.15, -10.3), 0.32, 0.55)


def podium_crown(p):
    """Pour le n°1 seulement, autour du même cadre : couronne au-dessus du fronton et ailes de part et d'autre."""
    pearl, trim, violet = p("Pearl"), p("Trim"), p("Violet")
    z0 = 10.35
    lathe(trim, [(0, 1.3), (0, 1.65), (0.7, 1.7), (0.7, 1.35), (0, 1.3)], m=T((0, 0.3, z0)), segs=20)
    lathe(violet, [(0.05, 0), (0.05, 1.2), (0.7, 1.05), (1.15, 0.5), (1.3, 0)], m=T((0, 0.3, z0)), segs=12)  # coussin
    for k in range(8):  # fleurons
        a = 2 * math.pi * k / 8 - math.pi / 2
        d = V((math.cos(a), math.sin(a), 0))
        h = 1.7 if k % 2 == 0 else 1.1
        c = V((0, 0.3, z0 + 0.55))
        rod(trim, c + d * 1.5, c + d * 1.85 + V((0, 0, h)), 0.62, 0.1, 4)
        ball(trim, c + d * 1.87 + V((0, 0, h + 0.1)), 0.25, segs=8)
        ball(violet, V((0, 0.3, z0 + 0.35)) + d * 1.68, 0.22, segs=6)
    for s in (-1, 1):  # ailes : trois rangs de plumes en éventail
        root = V((s * 5.9, 0.45, 1.5))
        for i in range(7):
            a = math.radians(68 - 17 * i)
            length = 5.6 - 0.45 * i
            d = V((s * math.cos(a), 0, math.sin(a)))
            foot = root + V((0, 0.05 * i, -0.45 * i))
            tip = foot + d * length + V((0, 0.5, 0))
            side = V((-d.z, 0, d.x))
            feather(pearl, foot, foot + (tip - foot) * 0.8, 1.05, 0.16, side)
            slab(pearl, [(-0.525, 0), (0.525, 0), (0, 1.0)], 0.16,
                 Matrix.Translation(foot + (tip - foot) * 0.8) @ Matrix((side, V((0, 1, 0)), (tip - foot).normalized())).transposed().to_4x4())
            if i < 5:
                feather(trim, foot + V((0, -0.14, 0)), foot + (tip - foot) * 0.42 + V((0, -0.14, 0)), 0.6, 0.14, side)
        ball(trim, root + V((s * 0.1, -0.15, -0.9)), (0.6, 0.35, 1.5), segs=12)


THEMES = {
    "Sport": [("Trophy", trophy), ("Blimp", blimp), ("TVCamera", tv_camera)],
    "Forest": [("RuneStone", rune_stone), ("Lantern", lantern), ("SpiritStag", spirit_stag), ("Log", log),
               ("Pebbles", pebbles)],
    "Neon": [("DJRobot", dj_robot), ("DJDiva", dj_diva), ("DJStage", dj_stage), ("Drone", drone), ("SpeakersLowA", speakers_low_a),
             ("SpeakersLowB", speakers_low_b), ("SpeakersLowC", speakers_low_c), ("SpeakersHighA", speakers_high_a),
             ("SpeakersHighB", speakers_high_b), ("SpeakersHighC", speakers_high_c), ("SpeakerSide", speaker_side)],
    "Gladiator": [("Statue", statue), ("EagleStandard", eagle_standard), ("Sword", sword), ("Impact", impact)],
    "Inferno": [("Chain", chain), ("Cage", cage), ("Gargoyle", gargoyle)],
    "Hub": [("Lamp", lamp), ("Fountain", fountain), ("PlayArch", play_arch),
            ("BoardFrame", board_frame), ("Island", island), ("Banner", banner), ("Bench", bench),
            ("CrystalCluster", crystal_cluster), ("Islet", islet), ("Brazier", brazier),
            ("SportArch", sport_arch), ("ForestArch", forest_arch), ("NeonArch", neon_arch),
            ("GladiatorArch", gladiator_arch), ("InfernoArch", inferno_arch), ("InfernoChains", inferno_chains),
            ("Garland", garland), ("FlowerBox", flower_box), ("InfoPanel", info_panel), ("MistLayer", mist_layer)],
    "Boutique": [("ShopHouse", shop_house)],
    "Podium": [("Islet", podium_islet), ("Block", podium_block), ("Frame", podium_frame), ("Crown", podium_crown),
               ("One", podium_number("1")), ("Two", podium_number("2")), ("Three", podium_number("3"))],
}


# --- Export ------------------------------------------------------------------------------------------------------------
def bounds(bms):
    pts = [v.co for bm in bms for v in bm.verts]
    return [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]


def build(theme: str):
    """p(couleur) : pièces dures ; p(couleur, (voxel, triangles[, bosses, grain])) : pièces fondues ensemble."""
    objs, cursor, heavy = [], 0.0, []
    for name, builder in THEMES[theme]:
        hard, soft = {}, {}
        builder(lambda color, fuse=None: hard.setdefault(color, bmesh.new()) if fuse is None
                else soft.setdefault((color, fuse), bmesh.new()))
        for bm in hard.values():
            relief.mark(bm)
        for (color, fuse), bm in soft.items():
            relief.join(hard.setdefault(color, bmesh.new()), relief.fuse(bm, *fuse))
        for color, bm in hard.items():
            if name in BURIED:
                ground(bm)
            elif name + color in HUNG:  # coupé au ras de la surface, puis refermé
                ground(bm, -1)
                bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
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
            if theme in ("Neon", "Boutique") and not bevel:  # sans biseau : arêtes nettes
                obj.data.set_sharp_from_angle(angle=math.radians(40))
            objs.append(obj)
            count[color] = relief.tris(obj)
        size = [round(b - a, 1) for a, b in zip(lo, hi)]
        tris = sum(count.values())
        # origine : où tombe le (0, 0, 0) du dessin, depuis le milieu du bas de la boîte (pour les scripts de pose)
        origin = [round(-(lo[0] + hi[0]) / 2, 3), round(-(lo[1] + hi[1]) / 2, 3), round(-lo[2], 3)]
        print(f"{theme}_{name} taille {size} origine {origin} triangles {tris} {count}")
        if tris > {"ShopHouse": 48000, "InfernoChains": 6000, "SportArch": 5500, "ForestArch": 5500, "NeonArch": 5500,
                    "GladiatorArch": 5500, "DJRobot": 12000, "DJDiva": 12000, "DJStage": 9000}.get(name, 4000):  # maison-boutique d'un seul tenant, arches et leurs accessoires
            heavy.append(f"{theme}_{name} ({tris})")
    assert not heavy, f"trop de triangles : {', '.join(heavy)}"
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
            focus = argv[argv.index("--focus") + 1] if "--focus" in argv else ""  # --focus "ShopHouse|Bench" : ces objets seulement
            preview([o for o in objs if re.search(focus, o.name) and not o.name.endswith("Pane")],  # vitre ôtée : on voit dedans
                    argv[argv.index("--preview") + 1].replace(".png", f"_{theme}.png"))


if __name__ == "__main__":  # entrainement.py importe les formes de ce fichier
    main()
