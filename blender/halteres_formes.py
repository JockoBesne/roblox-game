# Formes communes des haltères du Stade (blender/halteres_dessins.py). Côté droit seulement : x vers l'extérieur.
import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import objets as o  # noqa: E402
import relief  # noqa: E402

V, T, rot = Vector, o.T, o.rot
ALONG = rot("Y", 90)  # lathe tourné : z du profil = x de la barre
FACE = rot("X", 90)  # un anneau posé à plat se retrouve face à la caméra


def size(t: int) -> float:  # le personnage grandit avec ses haltères (ExerciseGear.size)
    return 1 + 0.3 * t / 59


def taille(t: int) -> float:
    """Taille visible d'un poids, en studs : de 1,6 à 24,8, chacun 4,8 % plus grand que le précédent (il double tous les 15),
    puis le dernier 1,8 fois plus grand que l'avant-dernier (demandes de BBCypher, 24/12/2026 ; tribune à 61 studs du centre)."""
    return 44.6 if t == 59 else 1.6 * (26 / 1.6) ** (t / 59)


def reach(t: int) -> float:
    return 2.75 * size(t)


def radius(t: int) -> float:
    return (2.2 + 3.8 * t / 59) / 2


def ring8(hx: float, hz: float, cut: float, y: float, c):
    """Octogone (rectangle aux coins coupés) face à la caméra, à la profondeur y."""
    pts = [(-hx + cut, -hz), (hx - cut, -hz), (hx, -hz + cut), (hx, hz - cut), (hx - cut, hz), (-hx + cut, hz), (-hx, hz - cut), (-hx, -hz + cut)]
    return [(c[0] + u, c[1] + y, c[2] + v) for u, v in pts]


def shell(bm, r0: float, z0: float, r1: float, z1: float, thick: float, a0: float, a1: float, c, segs: int = 18):
    """Plaque courbe (part de cône) : du rayon r0 en haut (z0) à r1 en bas (z1), entre les angles a0 et a1 (degrés)."""
    rows = []
    for i in range(segs + 1):
        a = math.radians(a0 + (a1 - a0) * i / segs)
        d = V((math.cos(a), math.sin(a), 0))
        rows.append([bm.verts.new(V(c) + d * r + V((0, 0, z))) for r, z in ((r0, z0), (r1, z1), (r1 - thick, z1), (r0 - thick, z0))])
    for u, v in zip(rows, rows[1:]):
        for k in range(4):
            bm.faces.new((u[k], u[(k + 1) % 4], v[(k + 1) % 4], v[k]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))


ATTACHE: dict = {}  # couleur de la barre et de la bague du dessin en cours : halteres.py les ajoute une fois le poids à sa taille


def bar(p, color: str, x: float = 0, r: float = 0.13, segs: int = 8):
    ATTACHE.setdefault("barre", color)


def tour(bm, profile, segs: int = 14):
    """Pièce tournée autour de la barre : [(x, rayon)]."""
    o.lathe(bm, profile, ALONG, segs)


def debout(bm, profile, c, segs: int = 14):
    """Pièce tournée autour de la verticale passant par c : [(z, rayon)]."""
    o.lathe(bm, profile, T(c), segs)


def collier(p, color: str, x: float = 0, r: float = 0.45, long: float = 0.4):
    """La barre, et la bague qui la relie au poids."""
    bar(p, color)
    ATTACHE["bague"] = (color, r)


def rays(n: int, r, inner, start: float = 90.0):
    """Contour en étoile à n branches ; r et inner : nombre, ou fonction de l'angle en degrés."""
    out = []
    for k in range(2 * n):
        a = start + 180 * k / n
        q = r if k % 2 == 0 else inner
        q = q(a % 360) if callable(q) else q
        out.append((q * math.cos(math.radians(a)), q * math.sin(math.radians(a))))
    return out


def plaque(bm, outline, thick: float, c, k: float = 1.0, m=None):
    """Plaque découpée face à la caméra, centrée sur c, contour agrandi k fois."""
    o.slab(bm, [(u * k, v * k) for u, v in outline], thick, T(c) @ m if m else T(c))


def grossir(outline, d: float):
    """Contour repoussé de d vers l'extérieur (d négatif : vers l'intérieur)."""
    n = len(outline)
    area = sum(outline[i][0] * outline[(i + 1) % n][1] - outline[(i + 1) % n][0] * outline[i][1] for i in range(n))
    out = []
    for i in range(n):
        q, e0, e1 = V(outline[i]), V(outline[i]) - V(outline[i - 1]), V(outline[(i + 1) % n]) - V(outline[i])
        n0, n1 = (V((e.y, -e.x)).normalized() * (1 if area > 0 else -1) for e in (e0, e1))
        mid = n0 + n1
        mid = mid.normalized() if mid.length > 0.05 else n0
        out.append(tuple(q + mid * d / max(0.45, mid.dot(n0))))
    return out


def bombe(bm, outline, thick: float, c, k: float = 1.0, edge: float = 0.06, m=None):
    """Comme plaque(), aux bords biseautés de edge (part de k)."""
    m = T(c) @ m if m else T(c)
    thin = grossir(outline, -edge)
    o.loft(bm, [[(u * k, y * thick, v * k) for u, v in line] for y, line in ((-0.5, thin), (-0.28, outline), (0.28, outline), (0.5, thin))], m)


def borne(r: float, dedans: float = 1.0, bas: float = 0.96):
    """Longueur d'un rayon selon son angle : r, mais ni sous le sol (bas) ni dans les mains du joueur (dedans)."""
    def longueur(a: float) -> float:
        s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
        return min(r, bas / -s if s < -0.01 else r, dedans / -c if c < -0.01 else r)
    return longueur


def plume(h: float, w: float, lean: float = 0.0):
    """Contour d'une plume : pied en (0, 0), bout arrondi en haut, courbée vers lean."""
    side = [(0.35, 0.08), (0.8, 0.35), (1.0, 0.66), (0.8, 0.88), (0.36, 0.98)]
    pts = [(0, 0)] + [(-u, v) for u, v in side] + list(reversed(side))
    return [(u * w / 2 + lean * v * v, v * h) for u, v in pts]


def jet(bm, foot, d, long: float, r: float, bend=(0, 0, 0), segs: int = 7):
    """Queue de comète ou jet : part de foot dans la direction d, s'effile en se courbant."""
    foot, d, bend = V(foot), V(d).normalized(), V(bend)
    tube(bm, [foot + d * long * f + bend * f * f for f in (0, 0.25, 0.5, 0.75, 1)], lambda t: r * (1 - t) ** 0.8 + 0.03, segs=segs)


def anneau(bm, m, r0: float, r1: float, thick: float, teeth: int = 0, deep: float = 0.24, shift: float = 0.0, segs: int = 24):
    """Disque percé dans le plan XY de m ; teeth : bord dentelé en spirale, comme de la matière aspirée."""
    rows = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        q = r1 * (1 - deep * ((i * teeth / segs + shift) % 1)) if teeth else r1
        d = V((math.cos(a), math.sin(a), 0))
        rows.append([bm.verts.new(m @ (d * r + V((0, 0, z)))) for r, z in ((r0, thick / 2), (q, thick * 0.25), (q, -thick * 0.25), (r0, -thick / 2))])
    for u, v in zip(rows, rows[1:] + rows[:1]):
        for k in range(4):
            bm.faces.new((u[k], u[(k + 1) % 4], v[(k + 1) % 4], v[k]))


def gemme(p, outline, c, k: float, depth: float, main: str = "Gem", shine: str = "Shine"):
    """Pierre taillée face à la caméra, à degrés, la table plus claire des deux côtés."""
    steps = [(0.98, 0.5), (0.72, 0.72), (0.42, 0.9), (0.14, 1.0)]  # (profondeur, part de la taille) d'une face
    levels = [(-y, q) for y, q in steps] + [(y, q) for y, q in reversed(steps)]
    o.loft(p(main), [[(u * k * q, y * depth, v * k * q) for u, v in outline] for y, q in levels], T(c))
    for s in (-1, 1):
        o.loft(p(shine), [[(u * k * q, s * depth * y, v * k * q) for u, v in outline] for y, q in ((0.9, 0.46), (1.05, 0.44))], T(c))


def monture(bm, outline, c, k: float, grow: float = 0.13, depth: float = 0.34):
    """Cadre de métal autour d'un contour."""
    loops = [[bm.verts.new(V(c) + V((u * q, y, v * q))) for u, v in outline]
             for q, y in ((k * (1 + grow), -depth / 2), (k * (1 + grow), depth / 2), (k * 0.92, depth / 2), (k * 0.92, -depth / 2))]
    n = len(outline)
    for a, b in zip(loops, loops[1:] + loops[:1]):
        for i in range(n):
            bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))


def griffes(bm, outline, c, k: float, depth: float, corners, r: float = 0.2):
    """Griffes de sertissage, devant et derrière, aux sommets donnés du contour."""
    for i in corners:
        u, v = outline[i]
        for s in (-1, 1):
            a, b = V(c) + V((u * k * 1.02, s * 0.02, v * k * 1.02)), V(c) + V((u * k * 0.72, s * depth * 0.8, v * k * 0.72))
            o.tine(bm, a, a.lerp(b, 0.45) + V((u * 0.12, s * 0.16, v * 0.12)), b, r0=r * 1.3, r1=r * 0.75, segs=5)


def langue(bm, foot, h: float, lean: float, r: float, segs: int = 6):
    """Langue de feu ou de lave, qui s'incline vers lean en montant."""
    foot = V(foot)
    o.tine(bm, foot, foot + V((lean * 0.15, 0, h * 0.45)), foot + V((lean * 0.65, 0, h * 0.8)), foot + V((lean * 0.75, 0, h)), r0=r, r1=0.04, segs=segs)


def goutte(bm, c, r: float, segs: int = 6):
    o.lathe(bm, [(-r, 0), (-r * 0.6, r * 0.8), (0, r), (r * 1.8, 0)], T(c), segs)


def flamme(h: float, w: float, lean: float = 0.0):
    """Contour d'une flamme (ou plume de feu) : pied en (0, 0), pointe en haut, courbée vers lean."""
    left = [(-0.62, 0.22), (-1, 0.42), (-0.8, 0.66), (-0.3, 0.86)]
    pts = [(0, 0)] + [(-u, v) for u, v in left] + [(0, 1)] + list(reversed(left))
    return [(u * w / 2 + lean * v * v, v * h) for u, v in pts]


def eclair(k: float = 1.0):
    """Contour d'un éclair, de -1 à 1.5 de haut."""
    return [(u * k, v * k) for u, v in ((0.62, 1.5), (0.02, 1.5), (-0.68, 0.02), (-0.1, 0.02), (-0.42, -1.0), (0.72, 0.42), (0.12, 0.42))]


def roche(bm, c, r, seed: int, n: int = 16, rough: float = 0.16):
    """Bloc de roche anguleux : enveloppe de points au hasard sur un ovale de demi-axes r."""
    rng, hull, spots = random.Random(seed), bmesh.new(), []
    r = V((r, r, r)) if isinstance(r, (int, float)) else V(r)
    gap = 2.6 / math.sqrt(n)
    while len(spots) < n:
        q = V((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        gap *= 0.995
        if all((q - other).length > gap for other in spots):
            spots.append(q)
    for q in spots:
        q = q * rng.uniform(1 - rough, 1)
        hull.verts.new(V(c) + V((q.x * r.x, q.y * r.y, q.z * r.z)))
    bmesh.ops.convex_hull(hull, input=hull.verts[:])
    relief.join(bm, hull)


def croute(bm, c, R: float, seed: int, n: int = 25, keep=lambda q: True, out=lambda q: 0.0, thick: float = 0.2):
    """Boule de plaques fendues ; keep(direction) : plaque gardée ; out(direction) : écartée du centre (part de R)."""
    rng, hull, spots = random.Random(seed), bmesh.new(), []
    gap = 2.8 / math.sqrt(n)
    while len(spots) < n:
        q = V((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        gap *= 0.997
        if all((q - other).length > gap for other in spots):
            spots.append(q)
    for q in spots:
        hull.verts.new(q)
    bmesh.ops.convex_hull(hull, input=hull.verts[:])
    for v in hull.verts:
        n_ = v.co.normalized()
        if not keep(n_):
            continue
        u = n_.orthogonal().normalized()
        w = n_.cross(u)
        mids = [f.normal.copy() if f.normal.dot(n_) > 0 else -f.normal for f in v.link_faces]
        mids.sort(key=lambda q: math.atan2(q.dot(w), q.dot(u)))
        top, away = R * rng.uniform(0.93, 1.0), n_ * out(n_) * R
        o.loft(bm, [[V(c) + away + (n_ + (q - n_) * k).normalized() * r for q in mids] for k, r in ((0.88, R * (1 - thick)), (0.88, top - 0.13), (0.66, top))])
    hull.free()


def bandes(bm, c, r: float, m, n: int, twist: float, share: float = 0.5, rings: int = 6, lift: float = 0.05):
    """Bandes en relief qui tournent sur une boule, d'un pôle à l'autre (axe Z de m)."""
    for k in range(n):
        rows = []
        for i in range(rings + 1):
            t = math.radians(8 + 164 * i / rings)
            row = []
            for a, q in ((0, r + lift), (share, r + lift), (share, r - 0.1), (0, r - 0.1)):
                f = 2 * math.pi * (k + a) / n + twist * i / rings
                row.append(bm.verts.new(T(c) @ m @ V((q * math.sin(t) * math.cos(f), q * math.sin(t) * math.sin(f), q * math.cos(t)))))
            rows.append(row)
        for u, v in zip(rows, rows[1:]):
            for j in range(4):
                bm.faces.new((u[j], u[(j + 1) % 4], v[(j + 1) % 4], v[j]))
        bm.faces.new(rows[0])
        bm.faces.new(list(reversed(rows[-1])))


def tube(bm, pts, r, closed: bool = False, segs: int = 6):
    """Tube lisse passant par pts ; r : rayon, ou fonction de la part du trajet (0 à 1)."""
    pts, n = [V(q) for q in pts], len(pts)
    rows, up = [], None
    for i, q in enumerate(pts):
        a, b = (pts[i - 1], pts[(i + 1) % n]) if closed else (pts[max(i - 1, 0)], pts[min(i + 1, n - 1)])
        d = (b - a).normalized()
        up = (up - d * up.dot(d)).normalized() if up else d.orthogonal().normalized()
        side, q_r = d.cross(up), r(i / max(n - 1, 1)) if callable(r) else r
        rows.append([bm.verts.new(q + (up * math.cos(2 * math.pi * k / segs) + side * math.sin(2 * math.pi * k / segs)) * q_r) for k in range(segs)])
    pairs = list(zip(rows, rows[1:]))
    if closed:  # l'anneau revient tourné : on raccorde au plus près
        k0 = min(range(segs), key=lambda k: (rows[0][k].co - rows[-1][0].co).length)
        pairs.append((rows[-1], rows[0][k0:] + rows[0][:k0]))
    for u, v in pairs:
        for k in range(segs):
            bm.faces.new((u[k], u[(k + 1) % segs], v[(k + 1) % segs], v[k]))
    if not closed:
        bm.faces.new(rows[0])
        bm.faces.new(list(reversed(rows[-1])))


def chaine(bm, pts, size: float, closed: bool = True):
    """Chaîne : un maillon par point, couché puis debout."""
    n = len(pts)
    for i in range(n if closed else n - 1):
        a, b = V(pts[i]), V(pts[(i + 1) % n])
        m = o.along(a, b) @ rot("Z", 90 * (i % 2)) @ rot("Y", 90)
        o.band(bm, (b - a).length * 0.66, size * 0.55, size * 0.3, m, 8, 4)


def fourche(p, color: str, x: float, c, r: float, deg: float = 48, tip: str = ""):
    """Fourche en arc qui tient un astre : part de la barre, pointes tournées vers le centre."""
    collier(p, color, x, 0.5)
    for s in (-1, 1):
        pts = [V(c) + V((-r * math.cos(a), 0, s * r * math.sin(a))) for a in (math.radians(deg * k / 4) for k in range(5))]
        o.tine(p(color), *pts, r0=0.34, r1=0.24, segs=5)
        o.tine(p(color), pts[-1], V(c) + (pts[-1] - V(c)) * 0.78, r0=0.28, r1=0.04, segs=5)
        if tip:
            o.ball(p(tip), pts[-1], 0.26, segs=6)


def lisse(pts, tours: int = 2):
    """Ligne brisée aux angles arrondis (Chaikin) ; les deux bouts ne bougent pas."""
    pts = [V(q) for q in pts]
    for _ in range(tours):
        pts = [pts[0]] + [a.lerp(b, k) for a, b in zip(pts, pts[1:]) for k in (0.25, 0.75)] + [pts[-1]]
    return pts


def croissant(bm, c, R: float, r: float, far: float, deg: float, thick: float, n: int = 18):
    """Croissant de lune : disque de rayon R entamé par un disque de rayon r centré à far dans la direction deg.
    Construit par tranches : un contour en croissant se croise aux pointes et Blender le remplirait."""
    phi, h = math.radians(deg), (R * R - r * r + far * far) / (2 * far)
    alpha, beta = math.acos(h / R), math.acos((h - far) / r)
    rows = []
    for i in range(n + 1):
        f = i / n
        a, b = phi + alpha + (2 * math.pi - 2 * alpha) * f, phi + beta + (2 * math.pi - 2 * beta) * f
        out = V((R * math.cos(a), 0, R * math.sin(a)))
        inn = V((far * math.cos(phi) + r * math.cos(b), 0, far * math.sin(phi) + r * math.sin(b)))
        if i in (0, n):
            rows.append([V(c) + out])
            continue
        w = thick / 2 * math.sin(math.pi * f) ** 0.4
        rows.append([V(c) + out.lerp(inn, k) + V((0, y * w, 0)) for k, y in ((0, 0.5), (0.18, 1), (0.8, 1), (1, 0.6), (1, -0.6), (0.8, -1), (0.18, -1), (0, -0.5))])
    o.loft(bm, rows, caps=False)


def etoile4(bm, c, r: float, thick: float = 0.16):
    """Éclat à quatre branches."""
    plaque(bm, rays(4, 1, 0.22), thick, c, r)
