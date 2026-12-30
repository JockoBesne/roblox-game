# Arène Inferno : le seigneur vampire de lave (pose « 6-7 ») et le décor (têtes de mort, chauves-souris, zombies,
# pics de basalte, volcan, fissures du sol, et le grand volcan dont l'arène occupe le cratère). Génère blender/inferno.fbx : maillages nommés Inferno_<Objet>.
# Relancer : blender -b -P blender/inferno.py            (aperçu en plus : ... -- --preview chemin.png)
# Ensuite dans Studio : File › Import 3D de blender/inferno.fbx, puis blender/inferno.luau dans la barre de commande.
# Règles (comme decor.py) : facettes plates, une couleur par maillage (la Color de la MeshPart).
# Le vampire : toutes ses pièces dans le même repère (origine = surface de la lave sous son nombril, il regarde
# vers -Y). Le script affiche le centre et la taille de chaque pièce : inferno.luau les recopie pour le remonter.
# Les avant-bras (ArmL, ArmR) sont des pièces à part, articulées au coude : pour animer le « 6-7 » plus tard.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import relief  # noqa: E402  (décor : formes fondues en une seule peau, voir relief.py)

ELBOW_L = Vector((-22, -5, 26))
ELBOW_R = Vector((22, -5, 26))
WRIST_L = Vector((-30, -17, 37))  # main haute
WRIST_R = Vector((30, -17, 20))  # main basse


def srgb(hexa: str):
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return tuple(lin(int(hexa[i : i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)


def finish(name: str, bm, color: str, recenter: bool = True, smooth: bool = False, fuse=None):
    """fuse = (voxel, triangles[, bosses, grain]) : pièces fondues en une peau lisse (relief.fuse)."""
    if fuse:
        bm, smooth = relief.fuse(bm, *fuse), True
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    if recenter:
        lo_z = min(v.co.z for v in bm.verts)
        cx = sum(v.co.x for v in bm.verts) / len(bm.verts)
        cy = sum(v.co.y for v in bm.verts) / len(bm.verts)
        for v in bm.verts:
            v.co -= Vector((cx, cy, lo_z))
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
    hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    print("PIECE", name, "centre", [round((a + b) / 2, 2) for a, b in zip(lo, hi)],
          "taille", [round(b - a, 2) for a, b in zip(lo, hi)])
    for f in bm.faces:
        f.smooth = smooth  # lisse = normales adoucies dans Roblox
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = srgb(color)
    mesh.materials.append(mat)
    print("     triangles:", sum(len(p.vertices) - 2 for p in mesh.polygons))
    return obj


def ico(bm, center, radii, sub=2, amp=0.0, freq=1.6, seed=0.0, rot=(0, 0, 0), shape=None):
    """Sphère déformée ajoutée à bm. shape(d) -> Vector (d = direction unitaire) remplace l'ellipsoïde."""
    m = Euler(rot).to_matrix()
    verts = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)["verts"]
    for v in verts:
        d = v.co.normalized()
        p = shape(d) if shape else Vector((d.x * radii[0], d.y * radii[1], d.z * radii[2]))
        p *= 1 + amp * noise.noise(d * freq + Vector((seed, seed * 0.7, 0)))
        v.co = m @ p + Vector(center)
    return verts


def tube(bm, path, radii, sides=6, wobble=0.0, seed=0.0):
    """Membre, corne, doigt : anneaux le long de path. Rayon 0 au bout = pointe. Rayon (largeur, épaisseur) = section
    ovale : largeur à l'horizontale, en travers du chemin (poignet aplati comme la paume)."""
    path = [Vector(p) for p in path]
    rings, side = [], None
    for i, (p, r) in enumerate(zip(path, radii)):
        if r == 0:
            rings.append([bm.verts.new(p)])
            continue
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        if side is None:
            side = t.cross(Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))).normalized()
        else:  # l'anneau suit le précédent : le tube ne se vrille pas
            side = (side - t * side.dot(t)).normalized()
        up = t.cross(side)  # anneau dans ce sens = faces tournées vers l'extérieur
        rw, rt = r if isinstance(r, tuple) else (r, r)
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            w = 1 + wobble * noise.noise(p * 0.3 + Vector((k, seed, 0)))
            ring.append(bm.verts.new(p + (side * math.cos(a) * rw + up * math.sin(a) * rt) * w))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        if len(b) == 1:
            for k in range(sides):
                bm.faces.new((a[k], a[(k + 1) % sides], b[0]))
        elif len(a) == 1:
            for k in range(sides):
                bm.faces.new((a[0], b[(k + 1) % sides], b[k]))
        else:
            for k in range(sides):
                bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if len(rings[0]) > 1:
        bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1:
        bm.faces.new(rings[-1])


def loft(bm, rings_def, sides=12, amp=0.0, seed=0.0, keep=None):
    """Tronc vertical : rings_def = [(z, rx, ry, cy)], fermé en haut et en bas. keep(a, z) : coque partielle (ouverte)
    qui ne garde que les faces voulues (a = angle autour du tronc, -pi/2 = devant)."""
    rings = []
    for z, rx, ry, cy in rings_def:
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides
            p = Vector((math.cos(a) * rx, cy + math.sin(a) * ry, z))
            p += Vector((math.cos(a), math.sin(a), 0)) * amp * noise.noise(p * 0.15 + Vector((seed, 0, 0)))
            ring.append(bm.verts.new(p))
        rings.append(ring)
    for j, (a, b) in enumerate(zip(rings, rings[1:])):
        zc = (rings_def[j][0] + rings_def[j + 1][0]) / 2
        for k in range(sides):
            if keep is None or keep(2 * math.pi * (k + 0.5) / sides, zc):
                bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if keep is None:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


def poly(bm, pts, toward):
    """Face plate orientée vers toward (une seule face visible, comme dans Roblox)."""
    vs = [bm.verts.new(Vector(p)) for p in pts]
    n = (vs[1].co - vs[0].co).cross(vs[2].co - vs[0].co)
    if n.dot(Vector(toward)) < 0:
        vs.reverse()
    bm.faces.new(vs)


def spike(bm, base_center, base_r, tip, sides=4):
    tube(bm, [base_center, tip], [base_r, 0], sides)


def face(bm, vs, toward):
    f = bm.faces.new(vs)
    f.normal_update()
    if f.normal.dot(Vector(toward)) < 0:
        f.normal_flip()


def fan(bm, pts, toward):
    """Face plate en éventail autour du centre (contour creux possible), tournée vers toward."""
    vs = [bm.verts.new(Vector(p)) for p in pts]
    c = bm.verts.new(sum((v.co for v in vs), Vector()) / len(vs))
    for i in range(len(vs)):
        face(bm, (c, vs[i], vs[(i + 1) % len(vs)]), toward)


def slab(bm, pts, back):
    """Plaque épaisse : contour pts (devant), épaisse de back (vecteur vers l'arrière)."""
    back = Vector(back)
    F = [bm.verts.new(Vector(p)) for p in pts]
    B = [bm.verts.new(Vector(p) + back) for p in pts]
    cf = bm.verts.new(sum((v.co for v in F), Vector()) / len(F))
    cb = bm.verts.new(cf.co + back)
    for i in range(len(F)):
        j = (i + 1) % len(F)
        face(bm, (cf, F[i], F[j]), -back)
        face(bm, (cb, B[i], B[j]), back)
        face(bm, (F[i], F[j], B[j], B[i]), (F[i].co + F[j].co) / 2 - cf.co)


# --- Le vampire ----------------------------------------------------------------------------------------------------
# Visage de « gigachad » : mâchoire carrée énorme, menton large et en avant, pommettes hautes, arcade lourde et droite,
# yeux plissés enfoncés, nez droit, cou épais. Formes lisses (ombrage doux) et trois tons sur la peau, comme un dessin :
# peau claire (Body, Head, Arm*), ombre moyenne (Shadow : toutes les faces qui ne regardent pas la lumière d'en haut, plus
# le cou et les sillons des muscles) et ombre profonde (Shade : orbites, narines, pli des lèvres, fossette du menton).
# Les ombres sont des coques collées juste devant la peau, découpées dans la même forme.
HEAD_C = Vector((0, -1.5, 51))
LIGHT = Vector((0, -0.62, 0.78)).normalized()  # lumière de dessin : de face, d'en haut
# Profil de la tête, tranche par tranche (z par rapport à HEAD_C) : demi-largeur, avant (visage), arrière, et forme de
# la tranche (2 = ovale, 3 = presque carrée). Mâchoire aussi large que les pommettes, menton large et en avant.
HEAD_ROWS = [(9.6, 0, 0, 0, 2), (9.0, 2.6, 2.6, 3.4, 2), (8.0, 4.0, 4.0, 5.6, 2), (6.5, 5.0, 5.2, 7.2, 2),
             (4.5, 5.6, 6.0, 8.0, 2), (2.4, 5.9, 6.3, 8.2, 2.1), (0.0, 6.3, 6.4, 7.6, 2.3), (-2.5, 6.0, 6.6, 6.4, 2.6),
             (-5.6, 6.0, 6.8, 4.4, 3.0), (-8.0, 5.0, 7.2, 2.0, 3.2), (-9.6, 3.8, 6.4, 0.6, 3.2), (-10.2, 0, 0, 0, 3)]


def bump(a: float, b: float, w: float) -> float:
    return math.exp(-(((a - b) / w) ** 2))


def head_shape(d: Vector, grow: float = 1.0) -> Vector:
    z = d.z * (HEAD_ROWS[0][0] if d.z > 0 else -HEAD_ROWS[-1][0])
    for r0, r1 in zip(HEAD_ROWS, HEAD_ROWS[1:]):
        if r1[0] <= z <= r0[0]:
            t = (z - r0[0]) / (r1[0] - r0[0])
            w, front, back, q = (u + (v - u) * t for u, v in zip(r0[1:], r1[1:]))
            break
    h = math.hypot(d.x, d.y)
    if w < 1e-3 or h < 1e-6:
        return Vector((0, 0, z)) * grow
    ux, uy = d.x / h, d.y / h
    k = (abs(ux / w) ** q + abs(uy / (front if uy < 0 else back)) ** q) ** (-1 / q)
    x, y = ux * k, uy * k
    f, ax, sx = max(0.0, -uy), abs(ux), abs(x)  # f = 1 en plein visage
    y -= 0.85 * bump(z, 2.4, 0.75) * bump(sx, 0, 3.8) * f  # arcade lourde et droite
    y += 1.1 * bump(z, 0.9, 0.85) * bump(sx, 2.6, 1.25) * f  # yeux enfoncés
    c = 1 + 0.06 * bump(z, -0.2, 1.2) * bump(ax, 0.72, 0.16) * f  # pommettes hautes
    c -= 0.07 * bump(z, -3.4, 1.2) * bump(ax, 0.6, 0.18) * f  # creux sous les pommettes
    c -= 0.06 * bump(z, 4.0, 1.5) * bump(ax, 0.9, 0.15)  # tempes
    y += 0.45 * bump(z, -7.0, 0.55) * bump(sx, 0, 1.8) * f  # creux entre la lèvre et le menton
    return Vector((x * c, y * c, z)) * grow


def hair(d: Vector, n: Vector = None) -> bool:
    line = 0.32 + 0.4 * min(1, abs(d.x) / 0.45)  # cheveux plaqués en arrière, pointe au milieu du front
    return d.z > line or (d.y > 0.05 and d.z > -0.3)


def head_shadow(d: Vector, n: Vector) -> bool:
    if d.y > 0.25 or hair(d):
        return False
    p = head_shape(d)
    cheek = p.y < 0 and -4.8 < p.z < -1.5 and abs(abs(p.x) - 4.6 - 0.45 * (p.z + 2)) < 0.55  # creux sous la pommette
    return cheek or n.dot(LIGHT) < 0.2  # et faces qui ne regardent pas la lumière


def socket(d: Vector, n: Vector) -> bool:
    p = head_shape(d)
    return p.y < -2 and ((abs(p.x) - 2.7) / 1.7) ** 2 + ((p.z - 1.2) / 0.8) ** 2 < 1  # orbites


def head_shell(bm, grow: float, keep=None):
    """Tête (grow = 1) ou coque collée dessus (grow > 1, plus fine pour des bords d'ombre nets) qui ne garde que les
    faces où keep(d, n) (d = direction de départ, n = normale de la face une fois la tête modelée)."""
    verts = bmesh.ops.create_icosphere(bm, subdivisions=5 if keep else 4, radius=1)["verts"]
    dirs = {v: v.co.normalized() for v in verts}
    for v in verts:
        v.co = HEAD_C + head_shape(dirs[v], grow)
    if keep:
        drop = []
        for f in {f for v in verts for f in v.link_faces}:
            f.normal_update()
            if not keep(sum((dirs[v] for v in f.verts), Vector()).normalized(), f.normal):
                drop.append(f)
        bmesh.ops.delete(bm, geom=drop, context="FACES")
        for _ in range(4):  # bords lissés : escalier de triangles -> courbe douce
            new = {}
            for v in verts:
                if v.is_valid and v.is_boundary:
                    nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
                    if len(nb) == 2:
                        new[v] = (dirs[v] + dirs[nb[0]] + dirs[nb[1]]).normalized()
            dirs.update(new)
        for v in verts:
            if v.is_valid:
                v.co = HEAD_C + head_shape(dirs[v], grow)


_FACE = []


def face_pt(x: float, z: float, out: float = 0.0) -> Vector:
    """Point de la surface du visage (devant, -Y) en (x, z) par rapport au centre de la tête, avancé de out."""
    if not _FACE:
        n = 140
        for i in range(n):
            for j in range(n):
                th, ph = math.pi * (i + 0.5) / n, math.pi * (j + 0.5) / n
                d = Vector((math.cos(ph) * math.sin(th), -math.sin(ph) * math.sin(th), math.cos(th)))
                _FACE.append(head_shape(d))
    best = min(_FACE, key=lambda p: (p.x - x) ** 2 + (p.z - z) ** 2)
    return HEAD_C + Vector((x, best.y - out, z))


# Tronc : tranches (z, demi-largeur, demi-profondeur, centre en y) reliées par une courbe douce (pas de marches), et
# muscles sculptés dans la peau même (pectoraux, abdos, clavicules, tendons du cou) au lieu de boules posées dessus.
TORSO = [(-3, 11, 7, 0.5), (8, 11.5, 7, 0), (18, 13.5, 8, -0.5), (27, 16, 8.5, -0.5), (33, 16.5, 8, 0),
         (37, 12, 6.5, 0.5), (40, 8.4, 6.4, 0), (44, 7.6, 5.9, -0.6), (48, 6.8, 5.3, -1.0)]


def smooth01(a: float, b: float, x: float) -> float:
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def steps(a: float, b: float, step: float) -> list:
    k = max(1, round((b - a) / step))
    return [a + (b - a) * i / k for i in range(k + 1)]


def ring(z: float) -> list:
    """(rx, ry, cy) du tronc à la hauteur z : courbe d'Hermite qui passe par les tranches de TORSO."""
    n = len(TORSO)
    i = next((j for j in range(n - 2) if z < TORSO[j + 1][0]), n - 2)

    def slope(j):
        a, b = TORSO[max(j - 1, 0)], TORSO[min(j + 1, n - 1)]
        return [(q - p) / (b[0] - a[0]) for p, q in zip(a[1:], b[1:])]

    (z0, *p0), (z1, *p1) = TORSO[i], TORSO[i + 1]
    h, t = z1 - z0, (z - z0) / (z1 - z0)
    return [(2 * t**3 - 3 * t**2 + 1) * a + (t**3 - 2 * t**2 + t) * h * ma + (3 * t**2 - 2 * t**3) * b
            + (t**3 - t**2) * h * mb for a, b, ma, mb in zip(p0, p1, slope(i), slope(i + 1))]


def muscles(x: float, z: float) -> float:
    """Relief du devant du torse (vers l'avant) : pectoraux, abdos, clavicules, tendons du cou, pomme d'Adam."""
    ax, xz = abs(x), Vector((abs(x), z))
    low = 25.5 + 0.05 * (ax - 6) ** 2  # bas du pectoral : arrondi, net, qui remonte vers l'aisselle
    top = min(1.0, max(0.0, (37 - z) / (37 - low))) ** 0.7  # s'amincit vers la clavicule
    h = 2.2 * smooth01(0.3, 2.4, ax) * smooth01(15.5, 11, ax) * smooth01(low - 0.7, low + 0.6, z) * top
    for zc in (21.6, 17.0, 12.4):  # abdos : 3 rangées de 2 pavés aux bords arrondis, sillons nets entre eux
        h += 0.9 * math.exp(-(((ax - 2.5) / 1.8) ** 6 + ((z - zc) / 2.0) ** 6))
    h += 0.6 * math.exp(-(((z - 36.4 - 0.04 * ax) / 0.6) ** 2)) * smooth01(1.2, 2.6, ax) * smooth01(11, 8, ax)
    h -= 0.5 * bump(x, 0, 1.2) * bump(z, 37.3, 0.9)  # creux entre les clavicules
    p, q = Vector((1.4, 38.2)), Vector((4.8, 46.5))  # tendons du cou
    t = max(0.0, min(1.0, (xz - p).dot(q - p) / (q - p).length_squared))
    h += 0.75 * math.exp(-(((xz - p.lerp(q, t)).length / 0.9) ** 2))
    return h + 0.7 * math.exp(-((x / 0.8) ** 2 + ((z - 43) / 1.3) ** 2))  # pomme d'Adam


def surf(a: float, z: float, out: float = 0.0) -> Vector:
    """Point du tronc à l'angle a (-pi/2 = devant) et à la hauteur z, muscles compris, avancé de out selon la normale."""

    def at(a, z):
        rx, ry, cy = ring(z)
        c, s = math.cos(a), math.sin(a)
        return Vector((c * rx, cy + s * ry - muscles(c * rx, z) * smooth01(0.15, 0.55, -s), z))

    p = at(a, z)
    if out:
        e = 1e-3
        p += (at(a + e, z) - at(a - e, z)).cross(at(a, z + e) - at(a, z - e)).normalized() * out
    return p


def fp(x: float, z: float, out: float = 0.0) -> Vector:
    """Point du devant du torse en (x, z), avancé de out."""
    return surf(-math.acos(max(-1.0, min(1.0, x / ring(z)[0]))), z, out)


def vee(z: float) -> float:
    """Demi-largeur de l'ouverture du gilet : on voit les abdos en entier et le milieu des pectoraux."""
    return 4.8 + max(0.0, z - 20) * 0.33


def along(pts, step: float = 1.0) -> list:
    """Chemin (x, z) redécoupé tous les step : collé à la peau même par-dessus les muscles."""
    out = []
    for p, q in zip(pts, pts[1:]):
        n = max(1, round(math.dist(p, q) / step))
        out += [(p[0] + (q[0] - p[0]) * i / n, p[1] + (q[1] - p[1]) * i / n) for i in range(n)]
    return out + [pts[-1]]


def sheet(bm, zs, cols: int, span, out: float = 0.0, closed: bool = False) -> dict:
    """Peau du tronc en grille : rangées zs, cols colonnes entre les angles span(z) = (a0, a1) ; closed = tour complet
    fermé en haut et en bas. Renvoie {vert: (a, z)}."""
    params, rows = {}, []
    for z in zs:
        a0, a1 = span(z)
        row = []
        for i in range(cols if closed else cols + 1):
            a = a0 + (a1 - a0) * i / cols
            v = bm.verts.new(surf(a, z, out))
            params[v] = (a, z)
            row.append(v)
        rows.append(row)
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(cols):
            j = (i + 1) % len(r0)
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    if closed:
        bm.faces.new(list(reversed(rows[0])))
        bm.faces.new(rows[-1])
    return params


def torso_shadow(bm, out: float):
    """Ombre du torse, comme celle de la tête : faces qui ne regardent pas la lumière dans l'ouverture du gilet et sur
    le cou, plus le dessous de la mâchoire. Bords lissés (pas d'escalier). bm doit être vide."""
    params = sheet(bm, steps(0, 48, 0.6), 48, lambda z: (-math.pi / 2 - 1.3, -math.pi / 2 + 1.3), out)

    def keep(a, z, n):
        if z < 10.8 or z < 36.5 and abs(math.cos(a) * ring(z)[0]) > vee(z) + 0.4:
            return False  # sous le gilet, et pas de croissant sous les derniers abdos
        return z > 44.5 or n.dot(LIGHT) < 0.3

    drop = []
    for f in bm.faces:
        f.normal_update()
        if not keep(*(sum(params[v][i] for v in f.verts) / 4 for i in (0, 1)), f.normal):
            drop.append(f)
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    for _ in range(4):
        new = {}
        for v in params:
            if v.is_valid and v.is_boundary:
                nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
                if len(nb) == 2:
                    new[v] = tuple(sum(c) / 3 for c in zip(params[v], params[nb[0]], params[nb[1]]))
        params.update(new)
    for v, (a, z) in params.items():
        if v.is_valid:
            v.co = surf(a, z, out)
MOUTH = [(-2.5, -5.3), (-1.2, -5.45), (0, -5.45), (1.2, -5.4), (2.5, -5.05)]  # bouche fermée, léger sourire en coin


def ear(s: int, scale: float = 1.0, out: float = 0.0):
    """Contour de l'oreille de chauve-souris (côté s), réduit de scale vers son centre, avancé de out."""
    pts = [(5.4, 0.0, 3.0), (8.6, 1.0, 7.2), (12.8, 3.2, 9.4), (10.6, 2.6, 5.0), (8.4, 2.0, 2.6), (7.4, 1.6, -0.6),
           (5.8, 0.4, -2.0)]
    pts = [HEAD_C + Vector((s * x, y, z)) for x, y, z in pts]
    c = sum(pts, Vector()) / len(pts)
    return [c + (p - c) * scale - Vector((0, out, 0)) for p in pts]


def vampire():
    out = []
    skin, dark, bone = "BDB5C2", "120A0E", "E8DFC8"

    # Buste, cou épais, trapèzes, épaules, bras (jusqu'au coude), fondus en une seule peau lisse. Peau blafarde.
    bm = bmesh.new()
    sheet(bm, steps(-3, 48, 0.5), 72, lambda z: (-math.pi, math.pi), closed=True)
    for s in (-1, 1):
        ico(bm, (s * 16, 0.5, 34.5), (5.6, 5.6, 5), sub=3)  # deltoïde
        ico(bm, (s * 8.5, 1.5, 38.5), (5.5, 4.2, 2.6), sub=3, rot=(0, s * 0.35, 0))  # trapèzes
        tube(bm, [(s * 17, 0, 33), (s * 18.6, -1.3, 31.4), (s * 20.2, -2.8, 29.4), (s * 21.3, -4.1, 27.5),
                  (s * 22, -5, 26)], [4.4, 4.5, 4.3, 3.6, 3.4], sides=16)  # bras, biceps gonflé
        ico(bm, ELBOW_R * Vector((s, 1, 1)), (3.4, 3.4, 3.4), sub=3)  # coude, caché dans l'avant-bras
    out.append(finish("Inferno_VampireBody", bm, skin, recenter=False, fuse=(0.25, 4500)))

    # Tête : mâchoire carrée, nez droit et fort, oreilles de chauve-souris.
    bm = bmesh.new()
    head_shell(bm, 1.0)
    tube(bm, [face_pt(0, 1.6, -0.3), face_pt(0, 0.2, 0.35), face_pt(0, -1.4, 0.9), face_pt(0, -2.4, 1.1),
              face_pt(0, -3.0, 0.3)], [0.5, 0.6, 0.75, 0.85, 0.4], sides=8)  # nez droit, fin en haut
    for s in (-1, 1):
        ico(bm, face_pt(s * 0.8, -2.55, 0.3), (0.55, 0.45, 0.45), sub=2)  # ailes du nez
        slab(bm, ear(s), (s * 0.3, 1.1, 0))
    out.append(finish("Inferno_VampireHead", bm, skin, recenter=False, smooth=True))

    # Noir : cheveux plaqués en pointe sur le front, sourcils épais, bas et droits, pupilles fendues, trait de bouche.
    bm = bmesh.new()
    head_shell(bm, 1.06, hair)
    for s in (-1, 1):
        tube(bm, [face_pt(s * 0.8, 1.95, 0.35), face_pt(s * 2.7, 2.25, 0.45), face_pt(s * 4.8, 2.3, 0.2)],
             [0.75, 0.8, 0.4], sides=8)
        ico(bm, face_pt(s * 2.6, 0.9, 0.9), (0.2, 0.2, 0.42), sub=2)
    tube(bm, [face_pt(x, z, 0.1) for x, z in MOUTH], [0.15, 0.25, 0.28, 0.25, 0.15], sides=6)
    # gilet sombre ouvert en V sur le torse : deux pans collés aux muscles, bord du V net (le dos est sous la cape)
    rows = steps(-3, 23, 1.5)[:-1] + steps(23, 36.5, 0.75)
    for s in (-1, 1):
        def span(z, s=s):
            a = -math.acos(min(1.0, vee(z) / ring(z)[0]))
            return (a, 0.4) if s > 0 else (-math.pi - 0.4, -math.pi - a)

        sheet(bm, rows, 12, span, 0.6)
    out.append(finish("Inferno_VampireDark", bm, dark, recenter=False, smooth=True))

    # Ombre moyenne (gris violacé) : plans du visage qui ne regardent pas la lumière (dessous de la mâchoire, flancs,
    # creux des joues, dessous de l'arcade), flancs du cou, sillons du torse, creux des oreilles.
    bm = bmesh.new()
    torso_shadow(bm, 0.25)  # dessous des pectoraux et des abdos, flancs du cou : la lumière les dessine
    head_shell(bm, 1.025, head_shadow)
    for s in (-1, 1):
        fan(bm, ear(s, 0.6, 0.12), (0, -1, 0))
    out.append(finish("Inferno_VampireShadow", bm, "7D7390", recenter=False, smooth=True))

    # Ombre profonde (violet sombre) : orbites, narines, pli sous la lèvre, fossette du menton.
    bm = bmesh.new()
    head_shell(bm, 1.04, socket)
    for s in (-1, 1):
        ico(bm, face_pt(s * 0.6, -2.85, 0.55), (0.28, 0.25, 0.18), sub=2)  # narines
    tube(bm, [face_pt(x * 0.8, z - 0.8, 0.12) for x, z in MOUTH[1:-1]], [0.2, 0.3, 0.2], sides=6)
    tube(bm, [face_pt(0, -8.5, 0.1), face_pt(0, -9.3, 0.08)], [0.1, 0.16], sides=6)  # fossette du menton
    out.append(finish("Inferno_VampireShade", bm, "4A2238", recenter=False, smooth=True))

    # Yeux (Neon dans Studio) : plissés, en amande, sous l'arcade.
    bm = bmesh.new()
    for s in (-1, 1):
        ico(bm, face_pt(s * 2.6, 0.9, 0.45), (1.7, 0.45, 0.5), sub=2, rot=(0, -s * 0.15, s * 0.25))
    out.append(finish("Inferno_VampireEyes", bm, "FF2020", recenter=False, smooth=True))

    # Crocs : bouche fermée, deux longs crocs qui descendent sur la lèvre du bas.
    bm = bmesh.new()
    for s in (-1, 1):
        spike(bm, face_pt(s * 1.35, -5.35, 0.55), 0.5, face_pt(s * 1.25, -7.6, 0.95), sides=6)
    out.append(finish("Inferno_VampireFangs", bm, bone, recenter=False, smooth=True))

    # Veines de lave (Neon) qui partent du médaillon sur la poitrine, dans l'ouverture du gilet.
    bm = bmesh.new()
    for path in ([(0, 31), (-2.4, 26), (-3.2, 20), (-2.6, 14)], [(0, 31), (2.6, 25), (3.0, 19), (2.4, 13)],
                 [(-2.4, 26), (-5.4, 23.5)], [(2.6, 25), (5.6, 27.5)], [(0, 30), (0.6, 22), (-0.3, 11)],
                 [(-3.2, 20), (-1.2, 17)], [(3.0, 19), (4.2, 16.5)]):
        path = along(path)
        tube(bm, [fp(x, z, 0.4) for x, z in path], [0.45] * len(path), sides=6)
    out.append(finish("Inferno_VampireVeins", bm, "FF5A14", recenter=False, smooth=True))

    # Cornes annelées et épaulières de basalte à pointes.
    bm = bmesh.new()
    for s in (-1, 1):
        path = [HEAD_C + Vector((s * x, y, z)) for x, y, z in ((4.1, -1.5, 6.7), (7.8, 1, 9.9), (10.6, 4.8, 12),
                                                               (12, 8.6, 15.6), (11.5, 10.2, 21.3))]
        radii = [2.2, 1.8, 1.4, 0.8, 0]
        rings_p, rings_r = [], []
        for (a, ra), (b, rb) in zip(zip(path, radii), zip(path[1:], radii[1:])):
            rings_p += [a, a.lerp(b, 0.25), a.lerp(b, 0.5), a.lerp(b, 0.75)]
            rings_r += [ra, (ra * 3 + rb) / 4 * 1.14, (ra + rb) / 2 * 0.95, (ra + rb * 3) / 4 * 1.14]
        tube(bm, rings_p + [path[-1]], rings_r + [0], sides=7)
        ico(bm, (s * 16.5, 0.3, 36), (7.2, 7.0, 4.4), sub=2, amp=0.05, seed=s * 3)
        for base, tip in (((s * 13.5, -1.5, 39.5), (s * 14.5, -2.5, 46)), ((s * 17.5, 0.5, 39.8), (s * 20, 0.5, 47.5)),
                          ((s * 21, 2.0, 37.5), (s * 25.5, 2.5, 43))):
            spike(bm, base, 1.4, tip, sides=5)
    out.append(finish("Inferno_VampireHorns", bm, "2B2322", recenter=False, smooth=True))

    # Cape et grand col pointu : dehors noir (vu de dos), doublure rouge (vue de face, autour du corps et de la tête).
    # Plis profonds qui s'ouvrent vers le bas : faces tour à tour éclairées et dans l'ombre.
    def cape_grid(inset: float):
        cols, rows = 30, 9
        grid = []
        for j in range(rows + 1):
            t = j / rows  # 0 = bas (dans la lave), 1 = haut du col
            z = -1 + t * 63
            if z < 40:  # cape : s'évase vers le bas
                rx, ry, cy, umax = 20 + (40 - z) * 0.16, 10 + (40 - z) * 0.1, 0.5, 1.65
                fold = 0.03 + 0.07 * (40 - z) / 41
            else:  # col : resserré à la nuque, s'ouvre en éventail derrière la tête
                k = (z - 40) / 22
                rx, ry, cy, umax = 15 + 2 * k, 7 + 3 * k, 1 + k, 1.45
                fold = 0.03
            row = []
            for i in range(cols + 1):
                u = -umax + 2 * umax * i / cols
                zz = z
                if j == 0:  # ourlet déchiqueté
                    zz += 4.5 if i % 2 else 0
                if j == rows:  # deux grandes pointes de chaque côté de la tête
                    zz = 58 + 12 * abs(math.sin(u)) ** 2.2
                rr = (1 - inset / max(rx, ry)) * (1 + fold * math.sin(u * 9))
                row.append(Vector((rx * rr * math.sin(u), cy + ry * rr * math.cos(u), zz)))
            grid.append(row)
        return grid

    for name, color, inset, inward in (("Inferno_VampireCape", "1A1216", 0, False),
                                       ("Inferno_VampireLining", "8E0E1E", 0.35, True)):
        bm = bmesh.new()
        g = [[bm.verts.new(p) for p in row] for row in cape_grid(inset)]
        for j in range(len(g) - 1):
            for i in range(len(g[0]) - 1):
                f = bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
                f.normal_update()
                c = (sum((v.co for v in f.verts), Vector()) / 4)
                away = Vector((c.x, c.y - 0.5, 0))
                if (f.normal.dot(away) > 0) == inward:
                    f.normal_flip()
        if inward:  # revers rouges du gilet, le long du V
            for s in (-1, 1):
                edge = along([(s * (vee(z) + 0.5), z) for z in (1, 20, 36)], 1.5)
                pts = [fp(x, z, 0.9) for x, z in edge]
                for _ in range(3):  # le revers passe en douceur par-dessus le bas du pectoral (pas de zigzag)
                    pts = pts[:1] + [(a + 2 * b + c) / 4 for a, b, c in zip(pts, pts[1:], pts[2:])] + pts[-1:]
                tube(bm, pts, [0.55 + 0.25 * (z - 1) / 35 for x, z in edge], sides=6)
        out.append(finish(name, bm, color, recenter=False, smooth=True))

    # Ailes de chauve-souris, à moitié ouvertes derrière la cape (membrane tournée vers l'avant, qui se creuse entre
    # les doigts).
    bm = bmesh.new()
    for s in (-1, 1):
        S, W = Vector((s * 9, 13, 30)), Vector((s * 34, 17, 62))
        tips = [Vector((s * 52, 19, 76)), Vector((s * 62, 20, 56)), Vector((s * 57, 19, 34)),
                Vector((s * 42, 17, 18))]
        B = Vector((s * 14, 14, 12))
        tube(bm, [S, (S + W) / 2 + Vector((0, 0, 3)), W], [1.8, 1.5, 1.2], sides=5)
        spike(bm, W + Vector((0, 0, 1)), 1.6, W + Vector((s * -3, 0, 7)), sides=5)  # griffe du pouce
        for tp in tips:
            tube(bm, [W, W.lerp(tp, 0.5) + Vector((0, -0.6, 0)), tp], [1.1, 0.7, 0], sides=5)
        for a, b in zip(tips, tips[1:]):
            mid = W + ((a + b) / 2 - W) * 0.72  # bord festonné
            sag = (W + a + b + mid) / 4 + Vector((0, 3.5, 0))
            for tri in ((W, a, sag), (a, mid, sag), (mid, b, sag), (b, W, sag)):
                poly(bm, tri, (0, -1, 0))
        sag = (S + W + tips[-1] + B) / 4 + Vector((0, 3, 0))
        for tri in ((S, W, sag), (W, tips[-1], sag), (tips[-1], B, sag), (B, S, sag)):
            poly(bm, tri, (0, -1, 0))
    out.append(finish("Inferno_VampireWings", bm, "2A1219", recenter=False, smooth=True))

    # Avant-bras + mains, paumes vers le ciel. Gauche haute, droite basse : le « 6-7 ». Coude, avant-bras, poignet, paume
    # et doigts fondus en une seule peau lisse (plus de cylindre coupé net collé à une boule). Le coude est une boule un
    # peu plus grosse que le bout du bras (Body) : elle le recouvre et tourne sans laisser de jour quand le bras s'anime.
    # Le poignet est ovale, aplati comme la paume : il entre dans la main sans bourrelet.
    def palm_shape(d):  # paume presque carrée vue de dessus (les doigts du bord y prennent racine), plate en épaisseur
        k = (abs(d.x / 2.9) ** 3.5 + abs(d.y / 3.0) ** 3.5) ** (2 / 3.5) + (d.z / 1.15) ** 2
        return d / math.sqrt(k)

    for name, elbow, wrist in (("Inferno_VampireArmL", ELBOW_L, WRIST_L), ("Inferno_VampireArmR", ELBOW_R, WRIST_R)):
        s = 1 if wrist.x > 0 else -1
        up = Vector((0, 0, 1))
        fwd = Vector((s * 0.2, -1, 0)).normalized()  # doigts vers l'avant, un peu écartés du corps
        out_ = fwd.cross(up) * -s  # côté du pouce (paume en l'air : le pouce est à l'extérieur)
        frame = Matrix((fwd.cross(up), fwd, up)).transposed().to_euler()  # repère de la main (ellipsoïdes)
        bm = bmesh.new()
        ico(bm, elbow, (3.7, 3.7, 3.7), sub=3)
        palm = wrist + fwd * 2.8 + up * 0.2
        tube(bm, [elbow, elbow.lerp(wrist, 0.25), elbow.lerp(wrist, 0.6), wrist, palm],
             [3.7, (3.8, 3.5), (3.1, 2.6), (2.3, 1.5), (2.5, 0.9)], sides=16)  # avant-bras musclé, poignet ovale
        ico(bm, palm, (1, 1, 1), sub=4, rot=frame, shape=palm_shape)  # paume
        ico(bm, palm + out_ * 1.7 - fwd * 0.9 + up * 0.2, (1.5, 1.8, 1.0), sub=2, rot=frame)  # muscle du pouce
        for off in (-1.85, -0.62, 0.62, 1.85):
            ln = 1.0 - 0.08 * abs(off)  # doigts du milieu plus longs
            d = (fwd + out_ * off * 0.05).normalized()  # léger éventail
            p0 = palm + d * 2.4 + out_ * off + up * 0.15
            p1 = p0 + d * 2.1 * ln + up * 0.35
            p2 = p1 + d * 1.7 * ln + up * 0.8  # doigts qui se relèvent un peu : main ouverte qui soupèse
            p3 = p2 + d * 1.1 * ln + up * 0.9
            tube(bm, [p0, p1, p2, p3, p3 + d * 0.5 + up * 0.9], [0.68, 0.6, 0.5, 0.36, 0], sides=8)  # griffe au bout
        t0 = palm + out_ * 2.4 - fwd * 0.6
        t1 = t0 + out_ * 1.2 + fwd * 1.5 + up * 0.5
        t2 = t1 + out_ * 0.3 + fwd * 1.4 + up * 0.8
        tube(bm, [t0, t1, t2, t2 + fwd * 0.4 + up * 0.9], [0.9, 0.72, 0.5, 0], sides=8)  # pouce vers l'avant, dehors
        out.append(finish(name, bm, skin, recenter=False, fuse=(0.1, 2400, 0, 1, 6)))
        print("PALM", name, [round(c, 2) for c in palm + up * 1.5],
              "ELBOW", [round(c, 2) for c in elbow])
    return out


# --- Décor ---------------------------------------------------------------------------------------------------------
def skulls():
    """Tas de 5 têtes de mort (os) et leurs orbites (noir), même repère."""
    spots = [((0, 0, 0), 0.3), ((2.1, 0.4, 0), -0.4), ((-2.0, 0.5, 0), 0.6), ((1.0, 1.2, 1.9), -0.2),
             ((-0.9, 1.0, 1.9), 0.25)]
    bone, holes = bmesh.new(), bmesh.new()
    for (x, y, z), rz in spots:
        rot = (0.15 * rz, 0, rz)
        m = Euler(rot).to_matrix()
        c = Vector((x, y, z))
        ico(bone, c + m @ Vector((0, 0.1, 1.15)), (1, 1.15, 0.95), sub=3, rot=rot)  # crâne
        ico(bone, c + m @ Vector((0, -0.5, 0.45)), (0.72, 0.62, 0.5), sub=2, rot=rot)  # mâchoire
        ico(bone, c + m @ Vector((0, -0.95, 1.38)), (0.78, 0.16, 0.14), sub=2, rot=rot)  # arcade
        for s in (-1, 1):
            ico(bone, c + m @ Vector((s * 0.62, -0.78, 0.78)), (0.24, 0.3, 0.2), sub=2, rot=rot)  # pommettes
            ico(bone, c + m @ Vector((s * 0.58, -0.35, 0.3)), (0.12, 0.42, 0.22), sub=2, rot=rot)  # angle de la mâchoire
            ico(holes, c + m @ Vector((s * 0.4, -0.97, 1.05)), (0.32, 0.09, 0.34), sub=2, rot=rot)  # orbites presque à fleur
        for k in range(6):  # dents
            ico(bone, c + m @ Vector((-0.38 + k * 0.152, -1.02, 0.42)), (0.065, 0.07, 0.11), sub=1, rot=rot)
        spike(holes, c + m @ Vector((0, -1.0, 0.62)), 0.16, c + m @ Vector((0, -1.05, 0.88)), sides=5)
    bone = relief.fuse(bone, 0.045, 2600)
    lo = min(v.co.z for v in bone.verts)
    for bm in (bone, holes):
        for v in bm.verts:
            v.co.z -= lo
    return [finish("Inferno_Skulls", bone, "DCD2BC", recenter=False, smooth=True),
            finish("Inferno_SkullHoles", holes, "1A0E0E", recenter=False, smooth=True)]


def bat():
    """Chauve-souris en vol, ailes en V. 4 studs d'envergure."""
    bm = bmesh.new()
    ico(bm, (0, 0, 0), (0.45, 0.42, 0.7), sub=2)
    ico(bm, (0, -0.2, 0.75), (0.34, 0.32, 0.32), sub=2)
    ico(bm, (0, -0.48, 0.68), (0.16, 0.14, 0.12), sub=2)  # museau
    for s in (-1, 1):
        spike(bm, (s * 0.18, -0.2, 0.95), 0.12, (s * 0.3, -0.15, 1.35), sides=6)
        tube(bm, [(s * 0.12, 0, -0.55), (s * 0.18, -0.05, -0.95)], [0.07, 0.04], sides=5)  # pattes
    bm = relief.fuse(bm, 0.03, 700)
    for s in (-1, 1):
        W = Vector((s * 1.1, 0, 0.5))
        tube(bm, [Vector((s * 0.3, 0, 0.4)), W], [0.07, 0.05], sides=5)  # bras
        for tp in (Vector((s * 2.1, 0.1, 1.1)), Vector((s * 2.0, 0.1, 0.1)), Vector((s * 1.3, 0.05, -0.5))):
            tube(bm, [W, tp], [0.045, 0], sides=4)  # doigts qui tendent la membrane
        tips = [Vector((s * 2.1, 0.1, 1.1)), Vector((s * 2.0, 0.1, 0.1)), Vector((s * 1.3, 0.05, -0.5))]
        root_top, root_bot = Vector((s * 0.3, 0, 0.4)), Vector((s * 0.3, 0, -0.4))
        pts = [root_top, W, tips[0]]
        for a, b in zip(tips, tips[1:]):
            pts += [W + ((a + b) / 2 - W) * 0.65, b]
        pts.append(root_bot)
        for k in range(1, len(pts) - 1):
            for toward in ((0, -1, 0), (0, 1, 0)):  # visible des deux côtés
                poly(bm, [pts[0], pts[k], pts[k + 1]], toward)
    return finish("Inferno_Bat", bm, "1E1418", smooth=True)


def zombie():
    """Zombie qui sort du sol à mi-corps, un bras tendu vers le ciel. Peau verdâtre + chemise en lambeaux."""
    skin, cloth = bmesh.new(), bmesh.new()
    loft(cloth, [(-0.5, 1.15, 0.75, 0), (1.5, 1.1, 0.7, -0.25), (2.8, 1.35, 0.75, -0.5), (3.4, 0.85, 0.6, -0.65)],
         sides=8, amp=0.15, seed=3)
    ico(skin, (0.15, -1.0, 4.3), (0.8, 0.82, 0.95), sub=1, amp=0.12, seed=2, rot=(0.35, 0.25, 0))
    tube(skin, [(0, -0.6, 3.2), (0.08, -0.85, 3.7)], [0.34, 0.32], sides=8)
    hm = Euler((0.35, 0.25, 0)).to_matrix()
    head = Vector((0.15, -1.0, 4.3))
    ico(skin, head + hm @ Vector((0, -0.62, 0.32)), (0.62, 0.22, 0.14), sub=2, rot=(0.35, 0.25, 0))  # arcade
    ico(skin, head + hm @ Vector((0, -0.45, -0.55)), (0.5, 0.42, 0.3), sub=2, rot=(0.35, 0.25, 0))  # mâchoire
    tube(skin, [head + hm @ Vector((0, -0.78, 0.15)), head + hm @ Vector((0, -0.98, -0.12))], [0.12, 0.1], sides=6)
    for s in (-1, 1):
        ico(skin, head + hm @ Vector((s * 0.82, 0, 0)), (0.12, 0.2, 0.28), sub=1, rot=(0.35, 0.25, 0))  # oreilles
    # bras levé (manche courte puis bras nu)
    tube(cloth, [(-1.25, -0.2, 3.0), (-1.6, -0.6, 3.9)], [0.48, 0.44], sides=8)
    tube(skin, [(-1.6, -0.6, 3.9), (-1.85, -1.3, 5.0), (-1.9, -2.0, 6.0)], [0.36, 0.32, 0.28], sides=8)
    ico(skin, (-1.9, -2.05, 6.05), (0.32, 0.2, 0.3), sub=2)  # paume
    for k in (-0.2, 0, 0.2):  # doigts crochus
        tube(skin, [(-1.9 + k, -2.05, 6.0), (-1.9 + k * 1.4, -2.3, 6.55), (-1.9 + k * 1.6, -2.55, 6.8)],
             [0.11, 0.09, 0.03], sides=5)
    tube(skin, [(-1.65, -2.0, 5.9), (-1.45, -2.3, 6.25)], [0.1, 0.03], sides=5)  # pouce
    # bras appuyé au sol
    tube(cloth, [(1.25, -0.2, 2.8), (1.6, -0.5, 2.2)], [0.48, 0.44], sides=8)
    tube(skin, [(1.6, -0.5, 2.2), (1.9, -1.2, 1.0), (2.0, -1.6, 0.1)], [0.36, 0.32, 0.3], sides=8)
    ico(skin, (2.05, -1.8, 0.1), (0.4, 0.5, 0.18), sub=2)
    for k in (-0.22, 0, 0.22):  # doigts agrippés au sol
        tube(skin, [(2.05 + k, -2.15, 0.12), (2.05 + k * 1.3, -2.5, 0.0)], [0.1, 0.05], sides=5)
    for s in (-1, 1):  # col déchiré
        tube(cloth, [(s * 0.15, -0.95, 3.45), (s * 0.55, -0.85, 3.1), (s * 0.95, -0.6, 3.3)], [0.14, 0.12, 0.1],
             sides=6)
    return [finish("Inferno_ZombieSkin", skin, "6E8B5A", recenter=False, fuse=(0.04, 1800, 0.05, 0.25)),
            finish("Inferno_ZombieCloth", cloth, "4B3F35", recenter=False, fuse=(0.05, 1000, 0.08, 0.35))]


def spire():
    bm = bmesh.new()
    verts = ico(bm, (0, 0, 1), (1, 1, 1), sub=2, amp=0.25, freq=2.2, seed=5)
    for v in verts:
        t = max(0.0, v.co.z)  # 0..2 → pointe effilée
        k = 1 - 0.42 * t
        v.co.x *= k
        v.co.y *= k
        v.co.z = v.co.z * 3.2 if v.co.z > 0 else v.co.z * 0.6
    return finish("Inferno_Spire", bm, "2A2220", fuse=(0.05, 1000, 0.14, 0.35))


def volcano():
    """Volcan : cône à cratère (100 studs de base) + coulées de lave (Neon dans Studio)."""
    bm, lava = bmesh.new(), bmesh.new()
    sides, rows = 18, 6

    def surf(a, h):  # h 0..1 (bas..bord du cratère)
        r = 50 * (1 - 0.72 * h) * (1 + 0.08 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, h * 4))))
        return Vector((math.cos(a) * r, math.sin(a) * r, h * 38))

    rings = [[bm.verts.new(surf(2 * math.pi * k / sides, j / rows)) for k in range(sides)] for j in range(rows + 1)]
    crater = [bm.verts.new(Vector((v.co.x * 0.55, v.co.y * 0.55, 32))) for v in rings[-1]]
    rings.append(crater)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(crater)
    for k, a0 in enumerate((0.3, 1.5, 2.6, 4.1, 5.3)):
        path, rad = [], []
        for j in range(7):
            h = 1 - j / 6 * (0.75 + 0.2 * (k % 2))
            a = a0 + 0.12 * math.sin(j * 1.7 + k)
            path.append(surf(a, h) * 1.015)
            rad.append(1.8 * (1 - j / 9))
        tube(lava, path, rad, sides=4)
    loft(lava, [(31, 13, 13, 0), (32.5, 13.5, 13.5, 0)], sides=12)
    return [finish("Inferno_Volcano", bm, "2E2420", recenter=False),
            finish("Inferno_VolcanoLava", lava, "FF5A14", recenter=False)]


RIM, DROP, FOOT, EDGE = 150, 400, 800, 1000  # bord du cratère, hauteur du volcan, pied des pentes, bout de la plaine
OFF = Vector((0, -25, 0))  # centre du cratère, décalé vers le vampire (Studio +Z) ; le pied reste centré sur l'arène
RIVERS = [28, 162, 197, 232, 270, 310, 90]  # angles des coulées dans Studio (at()) ; la dernière part du vampire



def rim_dist(a0):  # distance, depuis le centre de l'arène, jusqu'au bord du cratère dans la direction a0
    d = Vector((math.cos(a0), math.sin(a0), 0))
    b = d.dot(OFF)
    return b + math.sqrt(b * b - OFF.length_squared + RIM * RIM)


def river_axes(deg):
    a = math.radians(-deg)
    return Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))


def river_lat(i, d):  # écart de la coulée i à son axe, à d studs au-delà du bord
    return 10 * (math.sin(d * 0.025 + i * 1.7) - math.sin(i * 1.7))


GROUND = None  # hauteur du sol du volcan en (x, y), donnée par mountain()


def veins(lava, ground):
    """Fissures de lave qui zigzaguent sur les flancs, entre les coulées."""
    import random

    rnd = random.Random(21)
    for deg in range(0, 360, 12):
        if min(abs((deg - d + 180) % 360 - 180) for d in RIVERS) < 9 or rnd.random() < 0.2:
            continue
        a = math.radians(-deg + rnd.uniform(-3, 3))
        r, w0, last = rim_dist(a) + rnd.uniform(16, 120), rnd.uniform(2, 4.5), None
        n = rnd.randint(9, 17)
        for k in range(n):
            out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            w = w0 * math.sin(math.pi * (k + 0.4) / n) + 0.3
            now = [Vector((q.x, q.y, ground(q.x, q.y) + 1.2)) for q in (out * r - side * w, out * r + side * w)]
            if last:
                f = lava.faces.new([lava.verts.new(v) for v in (last[0], last[1], now[1], now[0])])
                f.normal_update()
                if f.normal.z < 0:
                    f.normal_flip()
            last = now
            r += rnd.uniform(7, 14)
            a += rnd.choice((-1, 1)) * rnd.uniform(3, 9) / r


def mountain():
    """Le volcan sous l'arène. Repère : centre de l'arène, z = 0 à la surface de la lave. Le cratère (rayon ~150, décalé de OFF)
    est plein de lave : l'arène et le vampire sont dedans. Son bord est bas, pour que les gradins voient les
    pentes plonger de 450 studs jusqu'à la plaine. Les coulées (Neon) partent de l'île de l'arène et du vampire,
    traversent la lave, débordent par des encoches du bord et dévalent jusqu'en bas."""
    from mathutils.bvhtree import BVHTree

    def rim_pt(a0):
        d = Vector((math.cos(a0), math.sin(a0), 0)) * rim_dist(a0) - OFF
        return math.atan2(d.y, d.x)

    notches = [rim_pt(math.radians(-d)) for d in RIVERS]  # Studio (x, z) = Blender (x, -y) : l'angle change de signe

    def angdist(a, b):
        return abs((a - b + math.pi) % (2 * math.pi) - math.pi)

    def rim_r(a):
        return RIM + 5 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, 7)))

    def lip(a):  # hauteur de la crête : rochers déchiquetés, brèches où la lave déborde, bas derrière le vampire
        c, si = math.cos(a), math.sin(a)
        z = 1.5 + 20 * max(0.0, noise.noise(Vector((c * 3, si * 3, 3))) - 0.1)  # larges brèches basses : on voit les pentes
        z += 12 * max(0.0, noise.noise(Vector((c * 11, si * 11, 5))) - 0.15)
        moon = angdist(a, math.radians(-90))  # la lune doit continuer à sortir de derrière le bord
        if moon < math.radians(40):
            z = min(z, 2.5 + 30 * max(0.0, moon - math.radians(28)))
        lobby = angdist(a, math.radians(90))  # la salle d'attente (Studio 270°) déborde sur la crête : bord bas
        if lobby < math.radians(30):
            z = min(z, 1.5 + 30 * max(0.0, lobby - math.radians(20)))
        near = min(angdist(a, n) for n in notches)
        return 0.8 + (z - 0.8) * min(1.0, near / math.radians(6))

    def canyon(p):  # les coulées creusent leur lit : fond bas, rives relevées
        z = 0.0
        for i, deg in enumerate(RIVERS):
            out, side = river_axes(deg)
            r = p.dot(out)
            if r > 0:
                d = abs(p.dot(side) - river_lat(i, r - rim_dist(math.radians(-deg))))
                z += 11 * math.exp(-(((d - 34) / 13) ** 2)) - 13 * math.exp(-((d / 20) ** 2))
        return z

    def flank(a, t, p):  # t : 0 au bord, 1 au pied ; arêtes vives qui descendent la pente, coupées de falaises
        c, si = math.cos(a), math.sin(a)
        ridge = 1 - 2 * abs(noise.noise(Vector((c * 7, si * 7, t * 1.6))))  # vif en haut, creux larges
        small = 1 - 2 * abs(noise.noise(Vector((c * 19, si * 19, t * 5 + 4))))
        cliff = noise.noise(Vector((c * 4, si * 4, 9))) * 0.05 + t
        step = 14 * (math.floor(cliff * 9) - cliff * 9 + 0.5)  # marches de falaise
        k = min(1.0, t / 0.06) * min(1.0, (1 - t) / 0.2)
        return -DROP * (1 - (1 - t) ** 2) + k * (38 * (ridge - 0.45) + 15 * (small - 0.5) + step + canyon(p))

    rock = bmesh.new()
    n = 200
    slope = [0.02, 0.045, 0.075, 0.105, 0.14, 0.175, 0.21, 0.25, 0.29, 0.33, 0.38, 0.43, 0.49, 0.55, 0.62, 0.7, 0.79, 0.89, 1.0]
    rows = [[] for _ in range(6 + len(slope))]
    for k in range(n):
        a = 2 * math.pi * k / n
        c, si = math.cos(a), math.sin(a)
        r0, z0 = rim_r(a), lip(a)
        prof = [(r0 - 16, -12), (r0 - 6, 0.55 * z0), (r0, z0), (r0 + 12, max(0.5, 0.4 * z0))]
        for t in slope:
            r = r0 + 12 + t * (FOOT - r0 - 12)
            prof.append((r, flank(a, t, Vector((c * r, si * r, 0)) + OFF * (1 - t))))
        prof += [(900, -DROP + 4 * noise.noise(Vector((c * 5, si * 5, 1)))), (EDGE, -DROP)]
        for j, (r, z) in enumerate(prof):  # le décalage du cratère s'efface en descendant : le pied reste centré
            shift = OFF * min(1.0, max(0.0, (FOOT - r) / (FOOT - r0 - 12)))
            rows[j].append(rock.verts.new(Vector((c * r, si * r, z)) + shift))
    for ra, rb in zip(rows, rows[1:]):
        for k in range(n):
            rock.faces.new((ra[k], ra[(k + 1) % n], rb[(k + 1) % n], rb[k]))
    rock.normal_update()
    for f in rock.faces:
        if f.normal.z < 0:
            f.normal_flip()
    rock.normal_update()
    tree = BVHTree.FromBMesh(rock)

    def ground(x, y):
        a = math.atan2(y - OFF.y, x - OFF.x)
        hit = tree.ray_cast(Vector((x, y, 100)), Vector((0, 0, -1)))[0]
        z = hit.z if hit else 0.0
        return max(z, 0.0) if math.hypot(x - OFF.x, y - OFF.y) < rim_r(a) else z

    lava = bmesh.new()

    def quad(p):
        f = lava.faces.new([lava.verts.new(v) for v in p])
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()

    for i, deg in enumerate(RIVERS):
        a0 = math.radians(-deg)
        out, side = Vector((math.cos(a0), math.sin(a0), 0)), Vector((-math.sin(a0), math.cos(a0), 0))
        start = 155 if deg == 90 else 86.5
        rim = rim_dist(a0)
        rs, r = [], start
        while r < FOOT + 60:
            rs.append(r)
            r += 3 if abs(r - rim) < 30 else 7
        rs.append(FOOT + 60)
        edges = []
        for r in rs:
            lat = 10 * (math.sin((r - rim) * 0.025 + i * 1.7) - math.sin(i * 1.7))
            w = 6 + 4 * min(1.0, max(0.0, (r - rim + 75) / 75)) + 16 * min(1.0, max(0.0, (r - rim) / (FOOT - rim)))
            if deg == 90:
                w += 3
            c = out * r + side * lat
            lift = 0.35 if r < rim - 2 else 2.5
            qs = (c - side * w / 2, c, c + side * w / 2)
            zs = [ground(q.x, q.y) for q in qs]
            if r > rim + 14:  # hors du cratère : posée au-dessus du point le plus haut, la roche ne la perce pas
                zs = [max(zs)] * 3
            edges.append([Vector((q.x, q.y, z + lift)) for q, z in zip(qs[::2], zs[::2])])
        if deg != 90:  # cascade : la lave sort de la base de l'île de l'arène (rayon 84, 5 studs au-dessus)
            c = out * 84.3 + side * 10 * (math.sin((84.3 - rim) * 0.025 + i * 1.7) - math.sin(i * 1.7))
            edges.insert(0, [Vector((q.x, q.y, 4.6)) for q in (c - side * 3, c + side * 3)])
        for (l0, r0_), (l1, r1) in zip(edges, edges[1:]):
            quad([l0, r0_, r1, l1])
        end = (edges[-1][0] + edges[-1][1]) / 2
        ring = [end + Vector((math.cos(2 * math.pi * k / 10) * 45, math.sin(2 * math.pi * k / 10) * 45, 0))
                for k in range(10)]
        f = lava.faces.new([lava.verts.new(Vector((q.x, q.y, ground(q.x, q.y) + 1.5))) for q in ring])
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    veins(lava, ground)
    global GROUND
    GROUND = ground  # sert à inferno_volcan.py pour poser crâne, griffes et pics
    return [finish("Inferno_Mountain", rock, "2A2020", recenter=False),
            finish("Inferno_MountainLava", lava, "FF6A1A", recenter=False)]


def lava_crust():
    """Croûte de la mer de lave : plaques de roche refroidie séparées par des fissures où la lave (le disque Neon dessous
    dans Studio) brille. Pour casser l'effet géométrique :
    - les plaques sont des cellules de Voronoï aux coins arrondis, puis tordues par un même champ de bruit (warp) : les
      deux bords d'une fissure serpentent ensemble ;
    - les fissures vont de 0,7 à 4 studs, les plaques de grandes dalles à petits éclats (plus petits près des coulées) ;
    - chaque plaque est un dôme bosselé (LavaCrust, sombre) bordé d'une pente encore chaude (LavaCrustHot, rouge).
    Repère du volcan (z = 0 à la surface de la lave). Lave à nu sur les coulées, autour du vampire et au pied de l'île."""
    import random

    rnd = random.Random(7)

    def nz(p, f, k):  # bruit doux, décalé par k pour avoir des champs indépendants
        return noise.noise(Vector((p.x * f + k, p.y * f - k * 0.7, k * 0.3)))

    def disp(p):  # déformation du plan, douce (pente < 1 : rien ne se replie)
        return (Vector((nz(p, 0.045, 3.1), nz(p, 0.045, 7.7), 0)) * 7
                + Vector((nz(p, 0.12, 1.3), nz(p, 0.12, 9.2), 0)) * 1.0
                + Vector((nz(p, 0.45, 4.4), nz(p, 0.45, 2.6), 0)) * 0.35)

    def warp(p):
        return p + disp(p)

    def unwarp(q):  # point du plan d'origine qui arrive en q
        x = q.copy()
        for _ in range(10):
            x = q - disp(x)
        return x

    channels = []  # (point, demi-largeur) le long des coulées dans le cratère : même tracé que mountain()
    for i, deg in enumerate(RIVERS):
        a0 = math.radians(-deg)
        out, side = Vector((math.cos(a0), math.sin(a0), 0)), Vector((-math.sin(a0), math.cos(a0), 0))
        rim, r = rim_dist(a0), (155 if deg == 90 else 84)
        while r < rim + 10:
            lat = 10 * (math.sin((r - rim) * 0.025 + i * 1.7) - math.sin(i * 1.7))
            channels.append((out * r + side * lat, 3 + 2 * min(1.0, max(0.0, (r - rim + 75) / 75)) + (1.5 if deg == 90 else 0)))
            r += 3
    channels.append((Vector((0, -138, 0)), 26))  # bain de lave autour du vampire (Studio at(90°, 138))
    channels = [(unwarp(c), w) for c, w in channels]  # tout le découpage se fait dans le plan d'origine

    def spacing(p):  # grandes dalles au large, petits éclats près des coulées et de l'île
        flow = min([p.length - 84] + [(p - c).length - w for c, w in channels])
        return (10 + 12 * smooth01(-0.35, 0.35, nz(p, 0.018, 5.5))) * (0.5 + 0.5 * smooth01(2, 30, flow)), flow

    seeds = []  # semis de Poisson à espacement variable
    for _ in range(22000):
        p = Vector((rnd.uniform(-195, 195), rnd.uniform(-220, 170), 0))
        if p.length < 70 or (p - OFF).length > RIM + 25:
            continue
        sp, flow = spacing(p)
        if flow < 0 or any((p - q).length < (sp + sq) / 2 for q, sq in seeds):
            continue
        seeds.append((p, sp))

    def clip(cell, o, u, lim):  # garde la part de la plaque où (p - o)·u <= lim (Sutherland-Hodgman)
        kept = []
        for k, p in enumerate(cell):
            q = cell[k - 1]
            fp, fq = (p - o).dot(u) - lim, (q - o).dot(u) - lim
            if (fp <= 0) != (fq <= 0):
                kept.append(q + (p - q) * (fq / (fq - fp)))
            if fp <= 0:
                kept.append(p)
        return kept

    def area(pts):
        return sum(pts[k - 1].cross(pts[k]).z for k in range(len(pts))) / 2

    crust, hot = bmesh.new(), bmesh.new()
    folded = 0
    for i, (s, _) in enumerate(seeds):
        if rnd.random() < 0.05:
            continue  # quelques mares de lave à nu
        cell = [s + Vector(d) for d in ((-35, -35, 0), (35, -35, 0), (35, 35, 0), (-35, 35, 0))]  # sens direct
        for j, (t, _) in enumerate(seeds):
            d = t - s
            if j != i and d.length < 55:
                gap = 0.7 + 3.3 * smooth01(-0.3, 0.4, nz((s + t) / 2, 0.03, 8.8))  # même largeur vue des deux plaques
                cell = clip(cell, s, d.normalized(), d.length / 2 - gap / 2)
        w = warp(s)  # bords réels (île, cratère) ramenés dans le plan d'origine
        b = unwarp(w.normalized() * 87)
        cell = clip(cell, Vector(), -b.normalized(), -b.length)  # lave à nu au pied de l'île (rayon 84)
        b = unwarp(OFF + (w - OFF).normalized() * (RIM - 4)) - OFF
        cell = clip(cell, OFF, b.normalized(), b.length)  # s'arrête dans la roche du bord
        for c, wd in channels:  # coulées : chenal de lave à nu, les plaques s'arrêtent sur ses rives
            d = s - c
            if d.length < wd + 1.5:
                cell = []
            elif d.length < wd + 30:
                cell = clip(cell, c, -d.normalized(), -(wd + 0.8))
            if len(cell) < 3:
                break
        if len(cell) < 3 or area(cell) < 6:
            continue  # rien ou un éclat de moins de 6 studs²
        rounded = []  # coins arrondis : de petites mares s'ouvrent aux carrefours des fissures
        for k, p in enumerate(cell):
            q, r = cell[k - 1], cell[(k + 1) % len(cell)]
            rounded += [p + (q - p) * min(0.25, 2.5 / max((q - p).length, 1e-6)),
                        p + (r - p) * min(0.25, 2.5 / max((r - p).length, 1e-6))]
        outline = []  # côtés recoupés tous les 3 studs, pour que la déformation les fasse onduler
        for k, p in enumerate(rounded):
            q = rounded[(k + 1) % len(rounded)]
            n = max(1, math.ceil((q - p).length / 3.0))
            outline += [p.lerp(q, t / n) for t in range(n)]
        c = sum(outline, Vector()) / len(outline)
        inner = [p + (c - p).normalized() * min(1.2 + 0.5 * nz(p, 0.25, 6.6), 0.35 * (c - p).length) for p in outline]
        h = rnd.uniform(0.3, 0.5)
        lo = [warp(p) + Vector((0, 0, 0.06)) for p in outline]
        up = [warp(p) + Vector((0, 0, h + 0.12 * nz(p, 0.2, 2.2))) for p in inner]
        top = warp(c) + Vector((0, 0, h + 0.1 + 0.02 * math.sqrt(area(cell))))
        if area(lo) <= 0 or any((up[k] - up[k - 1]).cross(top - up[k - 1]).z <= 0 for k in range(len(up))):
            folded += 1
            continue  # plaque repliée par la déformation : on la saute plutôt que de la montrer à l'envers
        vl, vu = [hot.verts.new(p) for p in lo], [hot.verts.new(p) for p in up]
        for k in range(len(vl)):
            hot.faces.new((vl[k - 1], vl[k], vu[k], vu[k - 1]))
        vu, vt = [crust.verts.new(p) for p in up], crust.verts.new(top)
        for k in range(len(vu)):
            crust.faces.new((vu[k - 1], vu[k], vt))
    print("croûte :", len(seeds), "graines,", folded, "plaques repliées sautées")
    for bm in (crust, hot):
        bm.normal_update()
        assert all(f.normal.z > -0.01 for f in bm.faces), "plaque à l'envers"
    return [finish("Inferno_LavaCrust", crust, "1E1614", recenter=False, smooth=True),
            finish("Inferno_LavaCrustHot", hot, "8C2A0A", recenter=False, smooth=True)]


def preview_mountain(path):
    """Vues du volcan pour vérifier : de loin, et depuis un gradin (l'arène est figurée par des cylindres)."""
    scene = bpy.context.scene
    for o in list(scene.objects):
        o.hide_render = not (o.name.startswith("Inferno_Mountain") or o.name.startswith("Inferno_LavaCrust"))

    def stand(name, r, z0, z1, color):
        bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=r, depth=z1 - z0, location=(0, 0, (z0 + z1) / 2))
        o = bpy.context.object
        o.name = name
        m = bpy.data.materials.new(name)
        m.diffuse_color = srgb(color)
        o.data.materials.append(m)

    stand("lake", RIM + 5, -1, 0, "FF5A14")
    bpy.context.object.location.y = OFF.y
    stand("island", 84, -35, 4.95, "2A2424")
    cam = bpy.data.objects.new("camm", bpy.data.cameras.new("camm"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_backface_culling = True
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    for suffix, loc, target, lens in (("_loin", (1100, -1100, 500), (0, 0, -150), 35),
                                      ("_gradin", (70, 0, 27), (-300, -60, -10), 20)):
        cam.location = loc
        cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        cam.data.clip_end = 5000
        scene.render.filepath = path.replace(".png", suffix + ".png")
        bpy.ops.render.render(write_still=True)


def floor_stone():
    """Sol de l'arène (rayon 60, z = 0 au niveau du sol jouable). Le Floor de Studio garde la collision mais devient
    invisible : ces dalles le remplacent à l'écran, leur dessus reste à ±0,07 du sol jouable.
    - dalles de basalte serrées, à peine bombées et penchées, aux bords arrondis (FloorStone ; FloorScorch, plus sombres,
      au bord des fissures, où elles s'affaissent) ; entre elles des joints fins où l'on voit le socle de l'île ;
    - fissures chaudes : certains joints s'ouvrent en vraies fentes (0,15 à 1,3), ceux que croisent des tracés sinueux
      (3 grandes qui viennent du muret et se rejoignent en Y près du centre, 3 courtes au muret, des branches) : la
      fissure suit le bord des dalles, aucune n'est coupée. Parois rouges (FloorHot), lave orange au fond (FloorCracks) ;
    - un même champ de bruit tord tout le dessin (warp) : aucun bord n'est droit."""
    import random

    from mathutils.geometry import intersect_line_line_2d

    rnd = random.Random(23)
    R = 60.8  # rayon couvert : le muret (épaisseur 1) va de 60 à 61
    WALL, BED = -0.5, -0.42  # bas des parois chaudes, fond de lave

    def nz(p, f, k):  # bruit doux, décalé par k pour avoir des champs indépendants
        return noise.noise(Vector((p.x * f + k, p.y * f - k * 0.7, k * 0.3)))

    def disp(p):  # déformation douce du plan (pente < 1 : rien ne se replie) ; la petite échelle dentelle les bords
        return (Vector((nz(p, 0.09, 3.1), nz(p, 0.09, 7.7), 0)) * 1.2
                + Vector((nz(p, 0.5, 4.4), nz(p, 0.5, 2.6), 0)) * 0.25)

    def warp(p):
        return p + disp(p)

    def unwarp(q):  # point du plan d'origine qui arrive en q
        x = q.copy()
        for _ in range(10):
            x = q - disp(x)
        return x

    guides = []  # tracés des fissures chaudes : [(point, largeur)] tous les ~1 stud

    def trace(a, b, bend, k, width):  # de a à b, ondulé de part et d'autre ; width(t), t de 0 (a) à 1 (b)
        d = b - a
        n = Vector((-d.y, d.x, 0)).normalized()
        steps_ = max(2, int(d.length))
        pts = []
        for i in range(steps_ + 1):
            t = i / steps_
            env = smooth01(0, 0.12, t) * smooth01(0, 0.12, 1 - t)  # extrémités pile en a et b
            off = (bend * math.sin(math.pi * t) * noise.noise(Vector((t * 2.2 + k, k, 0)))
                   + 1.2 * env * noise.noise(Vector((t * d.length * 0.12 + k, -k, 1))))
            p = a.lerp(b, t) + n * off
            if p.length <= R + 0.3:
                pts.append((p, width(t)))
        guides.append(pts)
        return pts

    def rim(a):
        return Vector((math.cos(a), math.sin(a), 0)) * (R + 0.3)

    # Dessin : 3 grandes fissures viennent du muret (la lave vient de dehors, elles y sont plus larges) et se rejoignent
    # en Y un peu à côté du centre ; des branches s'en détachent ; 3 courtes fissures partent du muret entre elles.
    a0 = rnd.uniform(0, 2 * math.pi)
    hub = Vector((math.cos(a0 + 1), math.sin(a0 + 1), 0)) * rnd.uniform(4, 8)
    mains = [trace(rim(a0 + i * 2.094 + rnd.uniform(-0.2, 0.2)), hub, 6, 1.0 + 4 * i,
                   lambda t: 0.55 + 0.75 * (1 - t) ** 1.5) for i in range(3)]
    for i in range(3):
        a = a0 + i * 2.094 + 1.047 + rnd.uniform(-0.3, 0.3)
        dev = a + math.pi + rnd.uniform(-0.4, 0.4)
        trace(rim(a), rim(a) + Vector((math.cos(dev), math.sin(dev), 0)) * rnd.uniform(18, 26), 3, 10 + i,
              lambda t: 0.15 + 1.0 * (1 - t) ** 0.8)
    for i in range(5):  # branches des grandes fissures
        pts = mains[i % 3]
        j = int(len(pts) * rnd.uniform(0.25, 0.7))
        p, w0 = pts[j]
        tg = (pts[j + 1][0] - pts[j - 1][0]).normalized()
        ang = math.atan2(tg.y, tg.x) + rnd.choice((-1, 1)) * rnd.uniform(0.7, 1.2)
        trace(p, p + Vector((math.cos(ang), math.sin(ang), 0)) * rnd.uniform(16, 24), 3, 20 + i,
              lambda t, w0=w0: 0.15 + 0.8 * w0 * (1 - t))

    samples = [q for pts in guides for q, _ in pts]
    segs = [(pts[k][0].xy, pts[k + 1][0].xy, pts[k][1]) for pts in guides for k in range(len(pts) - 1)]

    def near(p):  # distance au tracé le plus proche
        return math.sqrt(min((p - q).length_squared for q in samples))

    seeds = []  # (point, espacement) : semis de Poisson, dalles de 6 à 10 studs
    for _ in range(9000):
        p = Vector((rnd.uniform(-R, R), rnd.uniform(-R, R), 0))
        if p.length > R - 1:
            continue
        sp = 6 + 4 * smooth01(-0.35, 0.35, nz(p, 0.04, 5.5))
        if any((p - q).length < (sp + sq) / 2 for q, sq in seeds):
            continue
        seeds.append((p, sp))

    gaps = {}

    def gap(i, j):  # (largeur, chaude ?) de la frontière entre les dalles i et j : la même vue des deux côtés.
        key = (min(i, j), max(i, j))  # chaude si un tracé passe entre leurs centres : la fissure suit les joints
        if key not in gaps:
            a, b = seeds[i][0], seeds[j][0]
            hit = None
            if near((a + b) / 2) < (a - b).length / 2 + 1.5:
                hit = next((w for p, q, w in segs if intersect_line_line_2d(a.xy, b.xy, p, q)), None)
            gaps[key] = (hit, True) if hit else (0.17 + 0.12 * smooth01(-0.3, 0.3, nz((a + b) / 2, 0.11, 8.8)), False)
        return gaps[key]

    def dseg(p, a, b):  # distance de p au segment ab
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
        return (a + ab * t - p).length

    def clip(cell, o, u, lim, lab):  # garde (p - o)·u <= lim ; chaque point porte l'étiquette du côté qui le suit
        out = []
        for k, (p, lp) in enumerate(cell):
            q = cell[(k + 1) % len(cell)][0]
            fp, fq = (p - o).dot(u) - lim, (q - o).dot(u) - lim
            if fp <= 0:
                out.append((p, lp))
            if (fp <= 0) != (fq <= 0):
                out.append((p + (q - p) * (fp / (fp - fq)), lab if fp <= 0 else lp))
        return out

    def area(pts):
        return sum(pts[k - 1].cross(pts[k]).z for k in range(len(pts))) / 2

    stone, scorch, hot, cracks = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    folded = 0
    for i, (s, _) in enumerate(seeds):
        cell = [(s + Vector(d), -1) for d in ((-14, -14, 0), (14, -14, 0), (14, 14, 0), (-14, 14, 0))]  # sens direct
        for j, (t, _) in enumerate(seeds):
            d = t - s
            if j != i and d.length < 28:
                cell = clip(cell, s, d.normalized(), d.length / 2 - gap(i, j)[0] / 2, j)
        b = unwarp(warp(s).normalized() * R)  # bord : sous le muret, ramené dans le plan d'origine
        cell = clip(cell, Vector(), b.normalized(), b.length, -2)
        if len(cell) < 3 or area([p for p, _ in cell]) < 3:
            continue

        def is_hot(lab):
            return lab >= 0 and gap(i, lab)[1]

        rounded = []  # coins aigus arrondis (les autres le sont déjà assez par le biseau)
        for k, (p, lab) in enumerate(cell):
            q, lq = cell[k - 1]
            r = cell[(k + 1) % len(cell)][0]
            uq, ur = (q - p).normalized(), (r - p).normalized()
            if uq.dot(ur) < -0.3:
                rounded.append((p, lab))
                continue
            rounded += [(p + (q - p) * min(0.3, 0.45 / max((q - p).length, 1e-6)), lq if is_hot(lq) and is_hot(lab) else -3),
                        (p + (r - p) * min(0.3, 0.45 / max((r - p).length, 1e-6)), lab)]
        outline = []  # côtés recoupés tous les 2,2 studs, pour que la déformation les dentelle
        for k, (p, lab) in enumerate(rounded):
            q = rounded[(k + 1) % len(rounded)][0]
            n = max(1, math.ceil((q - p).length / 2.2))
            outline += [(p.lerp(q, t / n), lab) for t in range(n)]
        pts = [p for p, _ in outline]
        c = sum(pts, Vector()) / len(pts)
        b0 = 0.04 * nz(s, 0.2, 1.7) - 0.04
        tilt = Vector((nz(s, 0.3, 9.1), nz(s, 0.3, 3.3), 0)) * 0.014  # pente de la dalle (par stud)
        edges = [k for k, (_, lab) in enumerate(outline) if is_hot(lab)]  # côtés au bord d'une fissure

        def h(p, z):  # hauteur finale d'un point de la dalle : elle s'affaisse vers sa fissure
            d = min((dseg(p, pts[k], pts[(k + 1) % len(pts)]) for k in edges), default=9)
            return Vector((0, 0, z + tilt.dot(p - c) - 0.12 * smooth01(2.5, 0, d)))

        r0 = [warp(p) + h(p, b0 - 0.17) for p in pts]  # arête arrondie : bas du biseau
        r1 = [warp(q) + h(q, b0 + 0.02 * nz(p, 0.7, 2.2))
              for p in pts for q in (p + (c - p).normalized() * min(0.45, 0.4 * (c - p).length),)]
        top = warp(c) + h(c, b0 + 0.03 + 0.005 * math.sqrt(area(pts)))  # dalle à peine bombée
        if area(r0) <= 0 or any((r1[k] - r1[k - 1]).cross(top - r1[k - 1]).z <= 0 for k in range(len(r1))):
            folded += 1
            continue
        bm = scorch if edges else stone  # dalles du bord des fissures : roussies, plus sombres
        v0, v1, vt = [bm.verts.new(p) for p in r0], [bm.verts.new(p) for p in r1], bm.verts.new(top)
        for k in range(len(pts)):
            bm.faces.new((v0[k - 1], v0[k], v1[k], v1[k - 1]))
            bm.faces.new((v1[k - 1], v1[k], vt))
        wall = {}  # paroi chaude sous chaque côté de fissure : (haut, bas) par point du contour

        def wv(k):
            if k not in wall:
                wall[k] = (hot.verts.new(r0[k]), hot.verts.new(Vector((r0[k].x, r0[k].y, WALL))))
            return wall[k]

        for k in edges:
            (pt, pb), (qt, qb) = wv(k), wv((k + 1) % len(outline))
            hot.faces.new((pt, pb, qb, qt))  # tournée vers la fissure
            lab = outline[k][1]
            if i < lab:  # fond de lave sous la fente (posé par une seule des deux dalles), qui déborde sous elles
                p, q = pts[k], pts[(k + 1) % len(pts)]
                u = (q - p).normalized()
                n = Vector((u.y, -u.x, 0))  # vers la fissure (contour dans le sens direct)
                w = gap(i, lab)[0]
                p0, q0 = p - u * (0.3 + 0.7 * w), q + u * (0.3 + 0.7 * w)
                quad = (p0 + n * (w + 0.5), q0 + n * (w + 0.5), q0 - n * 0.5, p0 - n * 0.5)
                cracks.faces.new([cracks.verts.new(warp(v) + Vector((0, 0, BED + 0.03 * nz(v, 0.3, 1.9)))) for v in quad])
    print("sol :", len(seeds), "dalles,", sum(1 for g in gaps.values() if g[1]), "joints chauds,", folded, "repliées sautées")
    for bm in (stone, scorch, cracks):
        bm.normal_update()
        assert all(f.normal.z > -0.01 for f in bm.faces), "face à l'envers"
    # sol à z = 0 : on garde l'origine au centre de l'arène (pas de recentrage)
    return [finish("Inferno_FloorStone", stone, "3A3232", recenter=False, smooth=True),
            finish("Inferno_FloorScorch", scorch, "241C1C", recenter=False, smooth=True),
            finish("Inferno_FloorHot", hot, "C8400F", recenter=False, smooth=True),
            finish("Inferno_FloorCracks", cracks, "FF5A14", recenter=False)]


def preview(objs, path):
    scene = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.location = (35, -150, 45)
    cam.rotation_euler = (math.radians(88), 0, math.radians(13))
    cam.data.lens = 40
    scene.collection.objects.link(cam)
    scene.camera = cam
    for o in objs:
        if not o.name.startswith("Inferno_Vampire"):
            o.hide_render = True
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.rotation_euler = (math.radians(40), 0, math.radians(-30))
    scene.collection.objects.link(sun)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_backface_culling = True  # comme Roblox
    scene.render.resolution_x, scene.render.resolution_y = 1000, 1000
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    # face + profil
    cam.location = (0, -60, 52)
    cam.rotation_euler = (math.radians(90), 0, 0)
    cam.data.lens = 50
    scene.render.filepath = path.replace(".png", "_tete.png")
    bpy.ops.render.render(write_still=True)
    cam.location = (-30, -52, 60)  # trois-quarts, un peu d'en haut
    cam.rotation_euler = (HEAD_C - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path.replace(".png", "_tete34.png")
    bpy.ops.render.render(write_still=True)
    for name, loc in (("_torse.png", (0, -75, 24)), ("_torse34.png", (-45, -60, 30))):
        cam.location = loc
        cam.rotation_euler = (Vector((0, 0, 24)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = path.replace(".png", name)
        bpy.ops.render.render(write_still=True)
    cam.location = (-150, -30, 40)
    cam.rotation_euler = (math.radians(88), 0, math.radians(-78))
    cam.data.lens = 35
    scene.render.filepath = path.replace(".png", "_profil.png")
    bpy.ops.render.render(write_still=True)
    # décor, alignés
    for o in objs:
        o.hide_render = o.name.startswith("Inferno_Vampire") or o.name in ("Inferno_Volcano", "Inferno_VolcanoLava",
                                                                             "Inferno_FloorCracks",
                                                                             "Inferno_Mountain",
                                                                             "Inferno_MountainLava")
    x = 0.0
    for o in objs:
        if not o.hide_render and o.name not in ("Inferno_SkullHoles", "Inferno_ZombieCloth"):
            o.location = (x, 0, 0)
            twin = {"Inferno_Skulls": "Inferno_SkullHoles", "Inferno_ZombieSkin": "Inferno_ZombieCloth"}.get(o.name)
            if twin:
                bpy.data.objects[twin].location = (x, 0, 0)
            x += o.dimensions.x + 2
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = x + 4
    cam.location = (x / 2 - 2, -60, 6)
    cam.rotation_euler = (math.radians(88), 0, 0)
    scene.render.resolution_x, scene.render.resolution_y = 1400, 500
    scene.render.filepath = path.replace(".png", "_decor.png")
    bpy.ops.render.render(write_still=True)


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    objs = vampire() + skulls() + [bat()] + zombie() + [spire()] + volcano() + floor_stone() + mountain() + lava_crust()
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, "inferno.fbx"), object_types={"MESH"}, use_selection=True,
                             use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    if "--preview" in sys.argv:
        preview(objs, sys.argv[sys.argv.index("--preview") + 1])
    if "--mountain" in sys.argv:
        preview_mountain(sys.argv[sys.argv.index("--mountain") + 1])


if __name__ == "__main__":
    main()
