# Décor des arènes Forêt, Néon et Gladiateur (issue #26). Génère blender/decor.fbx (Forêt, Néon) et
# blender/gladiator.fbx (Gladiateur) : maillages nommés <Theme>_<Objet>.
# Relancer : blender -b -P blender/decor.py            (aperçu en plus : ... -- --preview chemin.png)
# Ensuite dans Studio : File › Import 3D de blender/decor.fbx, puis blender/decor.luau dans la barre de commande.
# Règles : facettes plates (style low-poly, léger sur mobile), une couleur par maillage (la Color de la MeshPart),
# le bas de chaque objet à z = 0 pour le poser au sol. Les tailles finales sont réglées dans decor.luau.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))


def finish(name: str, bm: bmesh.types.BMesh, color: str, recenter: bool = True, uv: float = 0) -> bpy.types.Object:
    if recenter:
        lo_z = min(v.co.z for v in bm.verts)
        cx = sum(v.co.x for v in bm.verts) / len(bm.verts)
        cy = sum(v.co.y for v in bm.verts) / len(bm.verts)
        for v in bm.verts:
            v.co -= Vector((cx, cy, lo_z))
    else:
        # Studio place la MeshPart au centre de sa boîte : decor.luau a besoin de ce centre (axes Blender).
        lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
        hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
        print(name, "centre:", [round((a + b) / 2, 2) for a, b in zip(lo, hi)],
              "taille:", [round(b - a, 2) for a, b in zip(lo, hi)])
    for f in bm.faces:
        f.smooth = False
    if uv:
        # Coordonnées de texture par projection sur la face dominante : la matière Roblox (pierre, sable, tissu)
        # se répète tous les `uv` studs au lieu d'être étirée.
        layer = bm.loops.layers.uv.new()
        for f in bm.faces:
            f.normal_update()
            ax = max(range(3), key=lambda i: abs(f.normal[i]))
            i, j = [k for k in range(3) if k != ax]
            for loop in f.loops:
                loop[layer].uv = (loop.vert.co[i] / uv, loop.vert.co[j] / uv)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = srgb(color)
    mesh.materials.append(mat)
    print(name, "triangles:", sum(len(p.vertices) - 2 for p in mesh.polygons))
    return obj


def blob(name: str, sub: int, amp: float, freq: float, squash: Vector, seed: float, color: str):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    for v in bm.verts:
        d = v.co.normalized()
        r = 1 + amp * noise.noise(d * freq + Vector((seed, 0, 0)))
        v.co = Vector((d.x * squash.x, d.y * squash.y, d.z * squash.z)) * r
    return finish(name, bm, color)


def tube(name: str, path, radii, sides: int, color: str):
    """Tronc ou racine : anneaux de `sides` sommets le long de `path`, rayon `radii[i]`."""
    bm = bmesh.new()
    tube_into(bm, path, radii, sides)
    return finish(name, bm, color)


def tube_into(bm, path, radii, sides: int, wobble: float = 0.12):
    rings = []
    for i, (p, r) in enumerate(zip(path, radii)):
        p = Vector(p)
        t = (Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
        side = t.cross(Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))).normalized()
        up = side.cross(t)
        ring = []
        for k in range(sides):
            a = math.tau * k / sides
            wob = 1 + wobble * noise.noise(p * 0.8 + Vector((k, 0, 0)))
            ring.append(bm.verts.new(p + (side * math.cos(a) + up * math.sin(a)) * r * wob))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def tree_trunk():
    # Tronc tordu qui s'évase en racines à la base (8 côtés).
    n = 8
    path = [(0.35 * math.sin(i * 0.7), 0.25 * math.sin(i * 0.5), i * 1.6) for i in range(n)]
    radii = [1.9, 1.15, 0.95, 0.85, 0.75, 0.65, 0.55, 0.45]
    return tube("Forest_TreeTrunk", path, radii, 8, "5A3D2B")


def mushroom_stem():
    path = [(0, 0, 0), (0.1, 0, 1.2), (0.25, 0, 2.4), (0.3, 0, 3.2)]
    return tube("Forest_MushroomStem", path, [0.75, 0.55, 0.5, 0.55], 8, "E8DCC4")


def mushroom_cap():
    # Chapeau bombé : demi-sphère aplatie, bord retourné vers le bas.
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=6, radius=1)
    for v in bm.verts:
        d = v.co.normalized()
        z = max(d.z, -0.25)
        v.co = Vector((d.x * 2, d.y * 2, z * 1.1))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    return finish("Forest_MushroomCap", bm, "2FD6C8")


def root_arch():
    # Grosse racine qui enjambe le haut du muret : arc de 10 studs de large, 4 de haut.
    path = [(-5 + i, 0, 4 * math.sin(math.pi * i / 10) - 0.3) for i in range(11)]
    radii = [0.9, 0.8, 0.7, 0.6, 0.55, 0.5, 0.55, 0.6, 0.7, 0.8, 0.9]
    return tube("Forest_Root", path, radii, 6, "4A3324")


def crystal():
    # Grappe de 5 cristaux hexagonaux à pointe, le grand au centre, les autres penchés vers l'extérieur.
    bm = bmesh.new()
    for lean, turn, h, r in [(0, 0, 6, 1.1), (25, 0, 4, 0.8), (30, 130, 3.5, 0.7), (20, 230, 4.5, 0.75),
                             (35, 300, 2.8, 0.6)]:
        la, ta = math.radians(lean), math.radians(turn)
        d = Vector((math.sin(la) * math.cos(ta), math.sin(la) * math.sin(ta), math.cos(la)))
        base = Vector((d.x, d.y, 0)) * 0.8 - d * 0.5
        tube_into(bm, [base, base + d * h, base + d * (h + r * 1.6)], [r, r, 0.02], 6, wobble=0)
    return finish("Forest_Crystal", bm, "B98CFF")


def flower():
    # Fleur à 5 pétales relevés en coupe, avec son cœur.
    bm = bmesh.new()
    for i in range(5):
        m = (Matrix.Rotation(math.tau * i / 5, 4, "Z") @ Matrix.Translation((0.9, 0, 0.35))
             @ Matrix.Rotation(math.radians(-35), 4, "Y") @ Matrix.Diagonal((1, 0.5, 0.12, 1)))
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1, matrix=m)
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.4, matrix=Matrix.Translation((0, 0, 0.3)))
    return finish("Forest_Flower", bm, "FF7AD9")


def island():
    # Île flottante : dessus presque plat (l'herbe est posée dans Studio), dessous en pointe de roche.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)
    for v in bm.verts:
        d = v.co.normalized()
        r = 1 + 0.35 * noise.noise(d * 2.2 + Vector((7, 0, 0)))
        if d.z > 0:
            v.co = Vector((d.x * 10 * r, d.y * 10 * r, d.z * 0.6))
        else:
            w = 10 * r * (1 + d.z * 0.5)
            v.co = Vector((d.x * w, d.y * w, d.z * 12 * r))
    return finish("Forest_Island", bm, "6B5A48")


def neon_ring():
    # Anneau holographique qui flotte au-dessus de l'arène (Neon). 32 x 4 : léger.
    bm = bmesh.new()
    seg, sides, big, small = 32, 4, 10.0, 0.35
    rings = []
    for i in range(seg):
        a = math.tau * i / seg
        c = Vector((math.cos(a), math.sin(a), 0))
        rings.append([bm.verts.new(c * (big + small * math.cos(math.tau * k / sides + math.pi / 4))
                                   + Vector((0, 0, small * math.sin(math.tau * k / sides + math.pi / 4))))
                      for k in range(sides)])
    for i in range(seg):
        a, b = rings[i], rings[(i + 1) % seg]
        for k in range(sides):
            bm.faces.new((a[k], b[k], b[(k + 1) % sides], a[(k + 1) % sides]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finish("Neon_Ring", bm, "00E5FF")


CITY_BOTTOM = -400.0  # bas des tours, noyé dans le brouillard
# Salle d'attente (Roblox x -45..45, z -195..-125, sol à y 0) en axes Blender (y = -z), avec 30 studs de marge.
LOBBY = (-75, 75, 95, 225)


def box(bm, lo: Vector, hi: Vector):
    """Pavé sans face du dessous (jamais vue) : 10 triangles."""
    v = [bm.verts.new((x, y, z)) for z in (lo.z, hi.z) for y in (lo.y, hi.y) for x in (lo.x, hi.x)]
    for f in ((4, 5, 7, 6), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)):
        bm.faces.new([v[i] for i in f])


def skyline():
    """Ville futuriste autour du gratte-ciel de l'arène : 3 maillages dans le même repère (toit = z 0).
    Neon_City (tours sombres), Neon_CityCyan et Neon_CityViolet (bandes de fenêtres, matière Neon).
    Les tours vont par paires opposées (p et -p), sauf celles qui traverseraient la salle d'attente.
    Moitié des toits sous l'arène (vus d'en haut depuis la tribune), moitié au-dessus (vus du terrain, par-dessus le muret)."""
    import random
    rnd = random.Random(7)
    towers, lights = bmesh.new(), [bmesh.new(), bmesh.new()]
    for i in range(24):
        a = math.tau * i / 24 + rnd.uniform(-0.1, 0.1)
        dist = rnd.uniform(170, 480)
        w, d = rnd.uniform(24, 60), rnd.uniform(24, 60)
        top = rnd.uniform(-120, -20) if rnd.random() < 0.45 else rnd.uniform(40, 160)
        bands = rnd.randint(3, 7)
        color = rnd.randint(0, 1)
        for sign in (1, -1):
            c = Vector((math.cos(a), math.sin(a), 0)) * dist * sign
            lo, hi = Vector((c.x - w / 2, c.y - d / 2, CITY_BOTTOM)), Vector((c.x + w / 2, c.y + d / 2, top))
            if top > -15 and hi.x > LOBBY[0] and lo.x < LOBBY[1] and hi.y > LOBBY[2] and lo.y < LOBBY[3]:
                continue
            box(towers, lo, hi)
            if rnd.random() < 0.5:  # étage en retrait avec une flèche
                box(towers, Vector((c.x - w / 4, c.y - d / 4, top)), Vector((c.x + w / 4, c.y + d / 4, top + 25)))
            for b in range(bands):
                z = top - 6 - b * 14
                g = Vector((0.6, 0.6, 0))
                box(lights[color], Vector((lo.x, lo.y, z - 0.8)) - g, Vector((hi.x, hi.y, z + 0.8)) + g)
    return [
        finish("Neon_City", towers, "141826", recenter=False),
        finish("Neon_CityCyan", lights[0], "00E5FF", recenter=False),
        finish("Neon_CityViolet", lights[1], "9D4DFF", recenter=False),
    ]


# --- Gladiateur : un Colisée autour de l'arène ------------------------------------------------------------------
# Repère : centre de l'arène en (0, 0), z 0 = sol. Rayons en studs, comme dans Studio : terrain 60, muret 60-61,
# tribune jouable 61-73.5 (dessus à 20). Tout ce qui fait le tour est un SECTEUR de 60° (10 travées de 6°) :
# Studio en pose 6 copies tournées, le téléphone ne charge qu'un maillage. Secteur centré sur l'axe x.
DEG = math.pi / 180
RF, RB = 117.0, 114.0  # façade : devant des piliers, fond des arcades


def ang(b: int, u: float) -> float:
    """Angle du point à `u` studs (0-12) dans la travée `b` (0-9) du secteur."""
    return (-30 + b * 6 + u / 12 * 6) * DEG


def V(a: float, r: float, z: float) -> Vector:
    return Vector((r * math.cos(a), r * math.sin(a), z))


def out(a: float) -> Vector:
    return Vector((math.cos(a), math.sin(a), 0))


def tan(a: float) -> Vector:
    return Vector((-math.sin(a), math.cos(a), 0))


def face(bm, pts, toward: Vector):
    f = bm.faces.new([bm.verts.new(p) for p in pts])
    f.normal_update()
    if f.normal.dot(toward) < 0:
        f.normal_flip()


def front(bm, b, u0, u1, r, z0, z1, sign=1):
    """Face à `r` du centre, tournée vers l'extérieur (sign 1) ou vers l'arène (-1)."""
    a0, a1 = ang(b, u0), ang(b, u1)
    face(bm, [V(a0, r, z0), V(a1, r, z0), V(a1, r, z1), V(a0, r, z1)], out((a0 + a1) / 2) * sign)


def side(bm, b, u, r0, r1, z0, z1, sign):
    a = ang(b, u)
    face(bm, [V(a, r0, z0), V(a, r1, z0), V(a, r1, z1), V(a, r0, z1)], tan(a) * sign)


def flat(bm, b, u0, u1, r0, r1, z, sign):
    a0, a1 = ang(b, u0), ang(b, u1)
    face(bm, [V(a0, r0, z), V(a1, r0, z), V(a1, r1, z), V(a0, r1, z)], Vector((0, 0, sign)))


RUIN = (3, 6)  # travées sans gradins hauts : la structure en arches reste apparente (symétrique : voir decor.luau)


def arcade(bm, dark, b, r, depth, z0, z1, ops):
    """Mur à `r` tourné vers l'arène, percé d'arches (ouvertures `ops` en unités de travée), fond sombre à r + depth."""
    k = r * 0.5 * DEG  # studs par unité de travée
    edges = [0] + [u for o in ops for u in o] + [12]
    for ua, ub in zip(edges[0::2], edges[1::2]):
        front(bm, b, ua, ub, r, z0, z1, -1)
    for u0, u1 in ops:
        hw, uc = (u1 - u0) / 2, (u0 + u1) / 2
        spring = z1 - hw * k - 1.2
        side(bm, b, u0, r, r + depth, z0, spring, 1)
        side(bm, b, u1, r, r + depth, z0, spring, -1)
        arc = [(uc - hw * math.cos(t * math.pi / 6), spring + hw * k * math.sin(t * math.pi / 6)) for t in range(7)]
        for (ua, za), (ub, zb) in zip(arc, arc[1:]):
            a, c = ang(b, ua), ang(b, ub)
            face(bm, [V(a, r, za), V(c, r, zb), V(c, r, z1), V(a, r, z1)], -out(a))
            um, zm = (ua + ub) / 2, (za + zb) / 2
            face(bm, [V(a, r, za), V(c, r, zb), V(c, r + depth, zb), V(a, r + depth, za)],
                 tan(ang(b, um)) * (uc - um) + Vector((0, 0, spring - zm)))
        front(dark, b, u0, u1, r + depth - 0.05, z0, z1 - 1.2, -1)
    flat(bm, b, 0, 12, r, r + depth, z1, 1)


def colosseum():
    """Façade (3 étages d'arcades + attique et mâts), fond sombre des arcades, gradins hauts, velarium."""
    wall, dark, cavea = bmesh.new(), bmesh.new(), bmesh.new()
    sails = [bmesh.new(), bmesh.new()]
    for b in range(10):
        for t in range(3):
            z0 = t * 18
            # Pilier (à cheval sur deux travées) et sa colonne engagée.
            front(wall, b, -1.5, 1.5, RF, z0, z0 + 15)
            side(wall, b, -1.5, RF, RB, z0, z0 + 15, -1)
            side(wall, b, 1.5, RF, RB, z0, z0 + 15, 1)
            front(wall, b, -0.8, 0.8, RF + 0.7, z0, z0 + 14.2)
            side(wall, b, -0.8, RF, RF + 0.7, z0, z0 + 14.2, -1)
            side(wall, b, 0.8, RF, RF + 0.7, z0, z0 + 14.2, 1)
            front(wall, b, -1.1, 1.1, RF + 1, z0 + 14.2, z0 + 15)
            side(wall, b, -1.1, RF, RF + 1, z0 + 14.2, z0 + 15, -1)
            side(wall, b, 1.1, RF, RF + 1, z0 + 14.2, z0 + 15, 1)
            flat(wall, b, -1.1, 1.1, RF, RF + 1, z0 + 14.2, -1)
            # Arc en plein cintre (6 segments) : écoinçon devant, intrados dessous.
            arc = [(6 - 4.5 * math.cos(k * math.pi / 6), z0 + 9.5 + 4.5 * math.sin(k * math.pi / 6)) for k in range(7)]
            for (ua, za), (ub, zb) in zip(arc, arc[1:]):
                a, c = ang(b, ua), ang(b, ub)
                face(wall, [V(a, RF, za), V(c, RF, zb), V(c, RF, z0 + 15), V(a, RF, z0 + 15)], out(a))
                um, zm = (ua + ub) / 2, (za + zb) / 2
                inward = tan(ang(b, um)) * (6 - um) + Vector((0, 0, z0 + 9.5 - zm))
                face(wall, [V(a, RF, za), V(c, RF, zb), V(c, RB, zb), V(a, RB, za)], inward)
            # Entablement et corniche.
            front(wall, b, 0, 12, RF, z0 + 15, z0 + 17.3)
            front(wall, b, 0, 12, RF + 0.9, z0 + 17.3, z0 + 18)
            flat(wall, b, 0, 12, RF, RF + 0.9, z0 + 17.3, -1)
            front(dark, b, 1.5, 10.5, RB, z0, z0 + 15)  # fond de l'arcade, dans l'ombre
            flat(dark, b, 1.5, 10.5, RB, RF, z0 + 0.05, 1)  # sol de l'arcade
        # Attique : pilastre, corniche, petite fenêtre une travée sur deux, face intérieure vue de l'arène, mât.
        front(wall, b, 0, 12, RF, 54, 65)
        front(wall, b, -0.7, 0.7, RF + 0.4, 54, 65)
        side(wall, b, -0.7, RF, RF + 0.4, 54, 65, -1)
        side(wall, b, 0.7, RF, RF + 0.4, 54, 65, 1)
        front(wall, b, 0, 12, RF + 1, 65, 66.2)
        flat(wall, b, 0, 12, RF, RF + 1, 65, -1)
        front(wall, b, 0, 12, RB, 50, 66.2, -1)
        flat(wall, b, 0, 12, RB, RF + 1, 66.2, 1)
        if b % 2 == 0:
            front(dark, b, 4.5, 7.5, RF + 0.03, 58, 61)
        front(wall, b, 5.7, 6.3, 115.8, 66.2, 73)
        front(wall, b, 5.7, 6.3, 115.2, 66.2, 73, -1)
        side(wall, b, 5.7, 115.2, 115.8, 66.2, 73, -1)
        side(wall, b, 6.3, 115.2, 115.8, 66.2, 73, 1)
        flat(wall, b, 5.7, 6.3, 115.2, 115.8, 73, 1)
        # Gradins décor derrière la tribune jouable : 10 rangs bas (marbre, vides : places des sénateurs),
        # couloir et mur de podium, 10 rangs hauts (le public).
        for i in range(10):
            r, z = 74 + 1.8 * i, 20 + 1.2 * (i + 1)
            front(cavea, b, 0, 12, r, z - 1.2, z, -1)
            flat(cavea, b, 0, 12, r, r + 1.8, z, 1)
        flat(cavea, b, 0, 12, 92, 94, 32, 1)
        front(cavea, b, 0, 12, 94, 32, 36, -1)
        if b % 2 == 1:
            front(dark, b, 4.5, 7.5, 93.95, 32, 35, -1)  # vomitoire (sortie du public)
        if b in RUIN:
            # Gradins effondrés : sol du couloir, mur à grande arche, mur du fond à deux arches, coupe des voisins.
            flat(cavea, b, 0, 12, 94, RB, 36, 1)
            arcade(cavea, dark, b, 104, 1, 36, 45, [(2, 10)])
            arcade(cavea, dark, b, 112, RB - 112, 36, 50, [(1.5, 5.5), (6.5, 10.5)])
            for i in range(1, 10):
                r, z = 94 + 2 * i, 36 + 1.8 * i
                side(cavea, b, 0, r, r + 2, 36, z, 1)
                side(cavea, b, 12, r, r + 2, 36, z, -1)
        else:
            for i in range(10):
                r, z = 94 + 2 * i, 36 + 1.8 * i
                if i:
                    front(cavea, b, 0, 12, r, z - 1.8, z, -1)
                flat(cavea, b, 0, 12, r, r + 2, z, 1)
        # Velarium : une voile par travée, tendue du mât vers l'intérieur, crème et rouge en alternance.
        bm = sails[b % 2]
        pts = [(115.5 - s / 4 * 23.5, 72 - s / 4 * 10 - 1.5 * math.sin(math.pi * s / 4)) for s in range(5)]
        for (ra, za), (rb, zb) in zip(pts, pts[1:]):
            a0, a1 = ang(b, 0), ang(b, 12)
            for dz, sign in ((0.25, 1), (0, -1)):  # deux faces écartées : Studio fusionne les faces confondues
                face(bm, [V(a0, ra, za + dz), V(a1, ra, za + dz), V(a1, rb, zb + dz), V(a0, rb, zb + dz)],
                     Vector((0, 0, sign)))
    return [
        finish("Gladiator_Facade", wall, "D9C7A0", recenter=False, uv=8),
        finish("Gladiator_Shadow", dark, "3E3226", recenter=False),
        finish("Gladiator_Cavea", cavea, "CDBB98", recenter=False, uv=8),
        finish("Gladiator_VelariumCream", sails[0], "EDE3CC", recenter=False, uv=6),
        finish("Gladiator_VelariumRed", sails[1], "9C2B22", recenter=False, uv=6),
    ]


def crowd():
    """Le public des 10 rangs hauts : corps (3 couleurs de toges) et têtes, 4 maillages. Graine fixe."""
    import random
    rnd = random.Random(11)
    bodies, heads = [bmesh.new(), bmesh.new(), bmesh.new()], bmesh.new()

    def block(bm, a, hw, r0, r1, z0, z1):
        # Devant (vers l'arène), côtés et dessus : le dos ne se voit jamais.
        da = hw / r0
        p = lambda aa, r, z: V(aa, r, z)  # noqa: E731
        face(bm, [p(a - da, r0, z0), p(a + da, r0, z0), p(a + da, r0, z1), p(a - da, r0, z1)], -out(a))
        face(bm, [p(a - da, r0, z0), p(a - da, r1, z0), p(a - da, r1, z1), p(a - da, r0, z1)], -tan(a))
        face(bm, [p(a + da, r0, z0), p(a + da, r1, z0), p(a + da, r1, z1), p(a + da, r0, z1)], tan(a))
        face(bm, [p(a - da, r0, z1), p(a + da, r0, z1), p(a + da, r1, z1), p(a - da, r1, z1)], Vector((0, 0, 1)))

    count = 0
    # Rangs hauts (le peuple, serré) puis rangs bas (sénateurs en blanc, plus clairsemés). Les rangs bas laissent
    # libres les bords du secteur : la loge de l'empereur tombe sur la jonction de deux secteurs.
    rows = [(94 + 2 * i + 0.5, 36 + 1.8 * i, 0.6, 30, None) for i in range(10)]
    rows += [(74 + 1.8 * i + 0.4, 20 + 1.2 * (i + 1), 0.35, 22, 0) for i in range(10)]
    for r, z, density, half, colour in rows:
        slots = int(r * 2 * half * DEG / 1.9)
        for s in range(slots):
            if rnd.random() > density:
                continue
            deg = -half + (s + 0.5) * 2 * half / slots
            edge = math.degrees(1 / r)  # demi-largeur du corps + décalage : personne ne déborde au-dessus des arches
            if colour is None and {int((deg - edge + 30) // 6), int((deg + edge + 30) // 6)} & set(RUIN):
                continue
            a = deg * DEG + rnd.uniform(-0.15, 0.15) / r
            h = rnd.uniform(2.4, 3)
            pick = colour if colour is not None else rnd.randrange(3)
            block(bodies[pick], a, 0.75, r, r + 1, z, z + h)
            block(heads, a, 0.5, r + 0.1, r + 0.95, z + h, z + h + 1)
            count += 1
    print("Public par secteur :", count)
    return [
        finish("Gladiator_CrowdWhite", bodies[0], "E3D7BF", recenter=False),
        finish("Gladiator_CrowdRed", bodies[1], "9C2B22", recenter=False),
        finish("Gladiator_CrowdBlue", bodies[2], "4E5F80", recenter=False),
        finish("Gladiator_CrowdHeads", heads, "B9855A", recenter=False),
    ]


def brazier():
    """Brasero de bronze sur trépied, 3.4 studs de haut."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.5, radius2=1.5, depth=0.9,
                          matrix=Matrix.Translation((0, 0, 2.85)))
    for k in range(3):
        a = math.tau * k / 3
        d = Vector((math.cos(a), math.sin(a), 0))
        path = [d * 0.45 + Vector((0, 0, 2.5)), d * 0.8 + Vector((0, 0, 1.4)), d * 1.2 + Vector((0, 0, 0))]
        tube_into(bm, [tuple(p) for p in path], [0.12, 0.12, 0.16], 4, wobble=0)
    return finish("Gladiator_Brazier", bm, "8C5A2B")


def scutum():
    """Bouclier romain bombé, 4 × 5.4 studs, face avant vers -y (vers +Z dans Studio)."""
    bm = bmesh.new()
    xs = [-2 + 4 * k / 6 for k in range(7)]
    bulge = lambda x: -0.6 * (1 - (x / 2) ** 2)  # noqa: E731
    for xa, xb in zip(xs, xs[1:]):
        for dy, sign in ((0, -1), (0.2, 1)):
            q = [(xa, bulge(xa) + dy, 0), (xb, bulge(xb) + dy, 0), (xb, bulge(xb) + dy, 5.4), (xa, bulge(xa) + dy, 5.4)]
            face(bm, q, Vector((0, sign, 0)))
        for z, sign in ((0, -1), (5.4, 1)):
            face(bm, [(xa, bulge(xa), z), (xb, bulge(xb), z), (xb, bulge(xb) + 0.2, z), (xa, bulge(xa) + 0.2, z)],
                 Vector((0, 0, sign)))
    for x, sign in ((-2, -1), (2, 1)):
        face(bm, [(x, 0, 0), (x, 0.2, 0), (x, 0.2, 5.4), (x, 0, 5.4)], Vector((sign, 0, 0)))
    return finish("Gladiator_Scutum", bm, "8E1F1A")


def column():
    """Colonne de marbre (loge de l'empereur) : 12 studs, base et chapiteau carrés."""
    bm = bmesh.new()
    box(bm, Vector((-0.8, -0.8, 0)), Vector((0.8, 0.8, 0.6)))
    tube_into(bm, [(0, 0, 0.6), (0, 0, 6), (0, 0, 11.2)], [0.55, 0.52, 0.46], 12, wobble=0)
    box(bm, Vector((-0.85, -0.85, 11.2)), Vector((0.85, 0.85, 12)))
    return finish("Gladiator_Column", bm, "E8E0CC", uv=4)


def gladiator():
    return colosseum() + crowd() + [brazier(), scutum(), column()]


def srgb(hexa: str):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(hexa[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = [
        tree_trunk(),
        blob("Forest_TreeCrown", 2, 0.25, 1.3, Vector((5, 5, 4)), 0.0, "3E7A3A"),
        mushroom_stem(),
        mushroom_cap(),
        blob("Forest_Rock", 2, 0.3, 1.1, Vector((2.2, 1.8, 1.3)), 3.0, "7C7F74"),
        root_arch(),
        crystal(),
        flower(),
        island(),
        neon_ring(),
    ]
    city = skyline()
    glad = gladiator()
    # Deux fichiers : on n'importe dans une copie d'arène que les maillages de son thème.
    for file, keep in (("decor.fbx", objs + city), ("gladiator.fbx", glad)):
        for o in bpy.data.objects:
            o.select_set(o in keep)
        bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, file), object_types={"MESH"}, use_selection=True,
                                 use_mesh_modifiers=False, bake_space_transform=True, path_mode="STRIP")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview-gladiator" in argv:
        preview_gladiator(glad, argv[argv.index("--preview-gladiator") + 1])
        return
    if "--preview" in argv:
        path = argv[argv.index("--preview") + 1]
        preview_city(city, path.replace(".png", "_ville.png"))
        preview(objs, path)


def preview_city(city, path):
    # Vue depuis la tribune (rayon 85, hauteur 25), vers l'horizon.
    scene = bpy.context.scene
    for o in bpy.data.objects:
        o.hide_render = o not in city
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=75, depth=400, location=(0, 0, -200))
    roof = bpy.context.object
    cam = bpy.data.objects.new("camCity", bpy.data.cameras.new("camCity"))
    cam.location = (0, -85, 25)
    cam.rotation_euler = (math.radians(80), 0, 0)
    cam.data.lens = 18
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 700
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in bpy.data.objects:
        o.hide_render = o in city or o is roof


def preview_gladiator(glad, path):
    """Les 6 secteurs tournés + tribune grise, vus depuis le terrain (pour vérifier sans Studio)."""
    scene = bpy.context.scene
    sectors = [o for o in glad if o.location.length == 0 and o.name.split("_")[1] not in ("Brazier", "Scutum", "Column")]
    for o in sectors:
        for k in range(1, 6):
            c = o.copy()
            c.rotation_euler = (0, 0, k * math.pi / 3)
            scene.collection.objects.link(c)
    for o in bpy.data.objects:
        if o not in sectors and o.name.startswith(("Forest", "Neon", "Gladiator")) and o.data.users == 1:
            o.hide_render = True
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=74, depth=0.2, location=(0, 0, -0.1))
    cam = bpy.data.objects.new("camG", bpy.data.cameras.new("camG"))
    cam.location = (0, -35, 5)
    cam.rotation_euler = (math.radians(98), 0, 0)
    cam.data.lens = 14
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    scene.collection.objects.link(sun)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_backface_culling = True  # comme Roblox
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    cam.location = (0, -200, 60)
    cam.rotation_euler = (math.radians(78), 0, 0)
    cam.data.lens = 22
    scene.render.filepath = path.replace(".png", "_dehors.png")
    bpy.ops.render.render(write_still=True)


def preview(objs, path):
    scene = bpy.context.scene
    x = 0.0
    for o in objs:
        w = o.dimensions.x
        o.location = (x + w / 2, 0, 0)
        x += w + 2
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = x + 4
    cam.location = (x / 2, -60, 12)
    cam.rotation_euler = (math.radians(82), 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_shadows = True
    scene.render.resolution_x, scene.render.resolution_y = 1400, 500
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


main()
