# Formes en plus de celles de blender/objets.py, réunies pour les 60 charges du Gladiateur (validées le 25/12/2026).
# Un dessin commence par `from formes import *` : il a alors aussi ball, box, rod, limb, disc, lathe, band, slab, cloth,
# loft, crystal, star, pebble, heap, crack, tuft, T, rot, along… et relief.
# p(couleur) : pièces à biseau et arêtes vives ; p(couleur, True) : calque à plat (panel), sans calcul des normales.
# Dessin gardé dans le dépôt : copier ce fichier dans blender/ avec lui, sinon Paul ne peut pas le relancer.
import math
import random
from contextlib import contextmanager

import bmesh
import relief
from objets import *  # noqa: F403
from objets import I, T, V, ball, band, box, feather, limb, lathe, loft, rod, rot, slab, tine  # noqa: F401


def polar(a: float, r: float, z: float = 0.0) -> V:
    return V((r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z))


def smooth(pts, k: int = 3):
    """Courbe douce passant par pts (Catmull-Rom), k morceaux entre deux points."""
    q = [V(v) for v in pts]
    q = [q[0] * 2 - q[1], *q, q[-1] * 2 - q[-2]]
    out = []
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        for i in range(k):
            u = i / k
            out.append((b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u**3) / 2)
    return out + [q[-2]]


def tube(bm, pts, r0: float, r1: float, segs: int = 6, rads=()):
    """Tube d'un seul tenant le long de pts, du rayon r0 au rayon r1, ou un rayon par point (corne, serpent, corde)."""
    pts = [V(v) for v in pts]
    rings, side = [], None
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.orthogonal() if side is None else side - d * side.dot(d)
        side.normalize()
        up, rad = d.cross(side), rads[i] if rads else r0 + (r1 - r0) * i / (len(pts) - 1)
        rings.append([q + (side * math.cos(2 * math.pi * k / segs) + up * math.sin(2 * math.pi * k / segs)) * rad for k in range(segs)])
    loft(bm, rings)


def spiral(r0: float, r1: float, z0: float, z1: float, a0: float, a1: float, k: int):
    """Points d'une hélice autour de Z."""
    return [polar(a0 + (a1 - a0) * i / k, r0 + (r1 - r0) * i / k, z0 + (z1 - z0) * i / k) for i in range(k + 1)]


def revolve(bm, section, m=I, segs: int = 24):
    """Anneau plein : section fermée [(z, r)] tournée autour de Z."""
    loops = [[bm.verts.new(m @ V((r * math.cos(a), r * math.sin(a), z))) for a in (2 * math.pi * k / segs for k in range(segs))]
             for z, r in section]
    for a, b in zip(loops, loops[1:] + loops[:1]):
        for k in range(segs):
            bm.faces.new((a[k], b[k], b[(k + 1) % segs], a[(k + 1) % segs]))


def wall(bm, plan, low, high, thick: float, m=I):
    """Paroi courbe : suit plan [(x, y)] de z = low[i] à high[i], épaissie vers l'intérieur (la gauche du tracé)."""
    pts = [V(q) for q in plan]
    rings = []
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        q2 = q + V((-d.y, d.x)) * thick
        rings.append([(q.x, q.y, low[i]), (q.x, q.y, high[i]), (q2.x, q2.y, high[i]), (q2.x, q2.y, low[i])])
    loft(bm, rings, m)


def panel(bm, outline, m=I):
    """Face seule, tournée vers -Y (contour (u, v) dans le sens inverse des aiguilles) : à dessiner dans un calque à plat."""
    bm.faces.new([bm.verts.new(m @ V((u, 0, v))) for u, v in outline])


def arch(w: float, h: float, steps: int = 4):
    """Contour d'une baie en plein cintre, posée sur v = 0."""
    r = w / 2
    return [(-r, 0), (r, 0)] + [(r * math.cos(math.pi * i / steps), h - r + r * math.sin(math.pi * i / steps)) for i in range(steps + 1)]


def patch(bm, prof, a0: float, a1: float, m=I, lift: float = 0.015, k: int = 3):
    """Part de surface tournée : prof [(z, r)] entre les angles a0 et a1, posée juste au-dessus."""
    rings = []
    for i in range(k + 1):
        a = a0 + (a1 - a0) * i / k
        rings.append([polar(a, r, z + lift) for z, r in prof] + [polar(a, r, z - 0.01) for z, r in reversed(prof)])
    loft(bm, rings, m)


@contextmanager
def peau(p, color: str, tris: int, voxel: float = 0.025, soft: int = 2):
    """Formes fondues en une seule peau (animal, statue)."""
    bm = bmesh.new()
    yield bm
    relief.join(p(color), relief.fuse(bm, voxel, tris, soft=soft))


def beam(bm, p0, p1, w: float, m=I):
    """Poutre carrée de p0 à p1."""
    p0, p1 = m @ V(p0), m @ V(p1)
    d = (p1 - p0).normalized()
    feather(bm, p0, p1, w, w, (1, 0, 0) if abs(d.x) < 0.8 else (0, 0, 1))


def chain(bm, p0, p1, pitch: float, m=I):
    """Chaîne tendue, maillons légers (36 triangles)."""
    p0, p1 = V(p0), V(p1)
    count = max(2, round((p1 - p0).length / pitch))
    step = (p1 - p0) / count
    turn = step.to_track_quat("Z", "Y").to_matrix().to_4x4()
    for i in range(count):
        band(bm, 0.22 * pitch, 0.64 * pitch, 0.14 * pitch,
               m @ T(p0 + step * (i + 0.5)) @ turn @ rot("Z", 90 * (i % 2)) @ rot("X", 90), 6, 3)


def wheel(p, m, r: float, w: float, spokes: int, rim: str = "Dark", spoke: str = "Main", hub: str = "Trim"):
    """Roue à rayons, axe Z de m."""
    band(p(rim), r - w * 0.5, r - w * 0.5, w, m, 16, 4)
    for i in range(spokes):
        a = 360 * i / spokes
        rod(p(spoke), m @ polar(a, w * 0.5), m @ polar(a, r - w), w * 0.32, w * 0.26, 4)
    lathe(p(hub), [(-w * 1.1, 0), (-w * 1.1, w * 0.7), (w * 1.1, w * 0.7), (w * 1.1, 0)], m, 7)


def column(p, at, h: float, r: float, segs: int = 6, m=I, caps: bool = True):
    x, y, z = at
    rod(p("Main"), m @ V((x, y, z)), m @ V((x, y, z + h)), r, r * 0.85, segs)
    if not caps:
        return
    box(p("Main"), (x, y, z + h - r * 0.4), (r * 2.8, r * 2.8, r * 0.8), m)
    box(p("Main"), (x, y, z + r * 0.4), (r * 2.8, r * 2.8, r * 0.8), m)


def gable(p, at, w: float, d: float, h: float, color: str = "Cloth", tiles: int = 6, turn: float = 0, front: str = "Main", over: float = 0.06):
    """Toit à deux pans, faîte le long de Y : fronton plein, tuiles en côtes."""
    m = T(at) @ rot("Z", turn)
    slab(p(front), [(-w / 2, 0), (w / 2, 0), (0, h)], d * 0.96, m)
    slope = math.hypot(w / 2, h)
    for s in (-1, 1):
        side = m @ T((0, 0, h)) @ (rot("Y", math.degrees(math.atan2(h, w / 2))) if s > 0 else rot("Z", 180) @ rot("Y", math.degrees(math.atan2(h, w / 2))))
        run = slope * (1 + over * 2)
        box(p(color), (run / 2, 0, 0.012), (run, d + over, 0.035), side)
        for j in range(tiles):
            box(p(color), (run / 2, -d / 2 + d * j / (tiles - 1), 0.036), (run, d * 0.028, 0.025), side)


def flame(p, at, h: float, r: float):
    """Flamme : trois langues qui se tordent."""
    x, y, z = at
    for a, k in ((20, 1.0), (140, 0.72), (260, 0.8)):
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) * r
        q = V((x, y, z))
        tine(p("Lit"), q + d * 0.4, q + d * 0.75 + V((0, 0, h * 0.45 * k)), q + d * 0.1 + V((0, 0, h * k)), r0=r * 0.62, r1=0.004, segs=5)


def motte(p, rx: float, ry: float, deep: float, top: str = "Leaf", rock: str = "Dark", seed: int = 1, segs: int = 20, thick: float = 0.07):
    """Morceau de terrain arraché : dessus plat à z = 0, roche dessous."""
    rng = random.Random(seed)
    edge = [1 + rng.uniform(-0.05, 0.05) for _ in range(segs)]

    def ring(k, z, wob=0.0):
        return [(rx * k * e * math.cos(2 * math.pi * i / segs), ry * k * e * math.sin(2 * math.pi * i / segs), z + rng.uniform(-wob, wob)) for i, e in enumerate(edge)]

    loft(p(top), [[(0, 0, 0)], ring(1, 0), ring(1, -thick), [(0, 0, -thick)]], caps=False)
    loft(p(rock), [ring(0.97, -thick * 0.9)] + [ring(k, -deep * u, deep * 0.05) for k, u in ((0.88, 0.32), (0.62, 0.62), (0.32, 0.86))] + [[(0, 0, -deep)]])


def cypress(p, at, h: float):
    x, y, z = at
    lathe(p("Tree"), [(0, 0), (h * 0.1, h * 0.13), (h * 0.4, h * 0.15), (h, 0)], T((x, y, z)), 6)


def pin(p, at, h: float):
    """Pin parasol."""
    x, y, z = at
    rod(p("Wood"), (x, y, z), (x + h * 0.06, y, z + h * 0.75), h * 0.05, h * 0.035, 5)
    ball(p("Tree"), (x + h * 0.06, y, z + h * 0.82), (h * 0.4, h * 0.4, h * 0.17), segs=8, rings=4)


def leaves(bm, c, r: float, a0: float, a1: float, count: int, size: float, m=I):
    """Couronne de laurier dans le plan XZ de m, de a0 à a1 (degrés) : feuilles couchées par deux."""
    for i in range(count):
        a = math.radians(a0 + (a1 - a0) * i / (count - 1))
        d, t = V((math.cos(a), 0, math.sin(a))), V((-math.sin(a), 0, math.cos(a))) * (1 if a1 > a0 else -1)
        for side in (-1, 1):
            q = V(c) + d * r
            rod(bm, m @ q, m @ (q + (d * side * 0.6 + t) * size), size * 0.28, size * 0.04, 4)


def person(bm, m, right, left, knee: float = 0.1, stride: float = 0.16):
    """Corps d'athlète haut d'environ 1,8, face à -Y, à fondre ; right et left : coude puis main de chaque bras."""
    def at(*q):
        return m @ V(q)
    loft(bm, [[(hx * math.cos(a), hy * math.sin(a), z) for a in (2 * math.pi * k / 14 for k in range(14))]
                for z, hx, hy in ((0.8, 0.15, 0.11), (0.9, 0.18, 0.13), (1.02, 0.17, 0.12), (1.16, 0.215, 0.14), (1.3, 0.25, 0.155), (1.41, 0.23, 0.13), (1.48, 0.1, 0.09), (1.6, 0.075, 0.075))], m)
    for s, y in ((-1, -knee), (1, knee)):
        hip, kn, an = at(s * 0.1, 0, 0.9), at(s * stride * 0.85, y - 0.05, 0.49), at(s * stride, y, 0.07)
        limb(bm, hip, kn, r0=0.115, r1=0.085, segs=9)
        limb(bm, kn, an, r0=0.08, r1=0.05, segs=9)
        ball(bm, kn.lerp(an, 0.32) + m.to_3x3() @ V((0, 0.035, 0)), 0.08, segs=8, rings=6)
        limb(bm, at(s * stride, y + 0.03, 0.045), at(s * stride * 1.1, y - 0.16, 0.04), r0=0.055, r1=0.045, segs=6)
    for s, arm in ((-1, right), (1, left)):
        ball(bm, at(s * 0.23, 0, 1.38), 0.105, segs=9, rings=6)
        limb(bm, at(s * 0.24, 0, 1.38), at(*arm[0]), r0=0.085, r1=0.07, segs=8)
        limb(bm, at(*arm[0]), at(*arm[1]), r0=0.07, r1=0.05, segs=8)
        ball(bm, at(*arm[1]), 0.07, segs=8, rings=6)
    ball(bm, at(0, -0.02, 1.68), (0.105, 0.12, 0.135))


# --- Ajouts pour Forest et Néon (#310) -----------------------------------------------------------------------------------
def fin(bm, spine, half, side, thick: float, m=I):
    """Feuille, plume, nageoire ou aile : suit spine, demi-largeur half[i] dans la direction side, bombée de thick au milieu."""
    pts, side, rings = [V(q) for q in spine], V(side).normalized(), []
    for i, (q, w) in enumerate(zip(pts, half)):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        s = (side - d * side.dot(d)).normalized()
        n, w = d.cross(s), max(w, 0.004)
        k = thick * min(1, w / max(half) * 1.6)
        rings.append([q - s * w, q + n * k, q + s * w, q - n * k])
    loft(bm, rings, m)


def hull(bm, outline, y0: float, y1: float, c: float = 0.04, k: float = 0.92, m=I):
    """Plaque épaisse aux bords cassés (carrosserie, blindage) : contour (x, z), de y0 à y1, biseau de profondeur c."""
    cx, cz = (sum(q[i] for q in outline) / len(outline) for i in (0, 1))
    small = [(cx + (x - cx) * k, cz + (z - cz) * k) for x, z in outline]
    loft(bm, [[(x, y, z) for x, z in pts] for y, pts in ((y0, small), (y0 + c, outline), (y1 - c, outline), (y1, small))], m)


def bloc(bm, c, size, ch: float, m=I):
    """Boîte aux huit arêtes de façade cassées (armure, enceinte)."""
    x, z = size[0] / 2, size[2] / 2
    hull(bm, [(-x + ch, -z), (x - ch, -z), (x, -z + ch), (x, z - ch), (x - ch, z), (-x + ch, z), (-x, z - ch), (-x, -z + ch)],
         -size[1] / 2, size[1] / 2, min(ch, size[1] * 0.3), 1 - ch / max(x, z) * 0.8, m @ T(c))


def path(bm, pts, r: float, segs: int = 4):
    """Tube de lumière ou tige d'épaisseur égale, sans boule aux coudes."""
    tube(bm, pts, r, r, segs)


def ovals(spec, segs: int = 14, axis: str = "X"):
    """Anneaux pour loft le long de X : [(x, y, z, demi-largeur y, demi-hauteur z)]."""
    return [[(x, y + ry * math.cos(a), z + rz * math.sin(a)) for a in (2 * math.pi * k / segs for k in range(segs))] for x, y, z, ry, rz in spec]
