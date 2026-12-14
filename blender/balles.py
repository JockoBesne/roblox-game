# Balles par arène (issues #25, #26, refaites en #177). Génère blender/balles.fbx : maillages <Theme>_Ball<Type>,
# plus <Theme>_Ball<Type>_Trim pour une balle à deux couleurs (pièce soudée dans la balle, 2e couleur).
# Relancer : blender -b -P blender/balles.py            (aperçu en plus : ... -- --preview chemin.png)
# Règles : boîte englobante exactement 3 x 3 x 3 (= taille de la balle pour le serveur), couleur principale vive
# (elle allume aussi le canon avant le tir), 1 500 triangles au plus par balle, garniture comprise (mobile).
# Chaque arène a ses deux balles, reconnaissables à la forme et pas seulement à la couleur (daltoniens) :
# - la normale ne tourne jamais en vol : pas d'avant ni d'arrière (le haut reste en haut) ;
# - la roulante tourne en roulant, dans tous les sens : son relief le montre.
# Couleurs, matières, traînées et particules : posées dans Studio par blender/studio.luau.
import itertools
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

SIZE = 3.0
MAX_TRIS = 1500
Z = Vector((0, 0, 1))


# --- Outils -------------------------------------------------------------------------------------------------------
def sstep(x: float) -> float:
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def fib(n: int, jitter: float = 0.0, seed: int = 0):
    """n directions bien réparties sur la sphère (un peu décalées au hasard si jitter > 0)."""
    rng = random.Random(seed)
    out = []
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        a = i * math.pi * (3 - math.sqrt(5))
        r = math.sqrt(1 - z * z)
        d = Vector((r * math.cos(a), r * math.sin(a), z))
        out.append((d + Vector([rng.uniform(-jitter, jitter) for _ in range(3)])).normalized())
    return out


def evaluate(bm, setup):
    """Passe bm dans les modificateurs posés par setup(objet) et renvoie le résultat (bm est libéré)."""
    mesh = bpy.data.meshes.new("_tmp")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("_tmp", mesh)
    bpy.context.scene.collection.objects.link(obj)
    trash = setup(obj) or []
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    out = bmesh.new()
    out.from_mesh(ev.to_mesh())
    ev.to_mesh_clear()
    for o in [obj, *trash]:
        m = o.data
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(m)
    return out


def decimate(bm, tris: int):
    def setup(obj):
        obj.modifiers.new("d", "DECIMATE").ratio = min(1.0, tris / len(obj.data.polygons))
    return evaluate(bm, setup)


def carve(bm, *cutters):
    """Creuse bm avec chaque cutter (booléen exact)."""
    def setup(obj):
        tools = []
        for c in cutters:
            mesh = bpy.data.meshes.new("_cut")
            c.to_mesh(mesh)
            c.free()
            tool = bpy.data.objects.new("_cut", mesh)
            bpy.context.scene.collection.objects.link(tool)
            mod = obj.modifiers.new("cut", "BOOLEAN")
            mod.operation, mod.solver, mod.object = "DIFFERENCE", "EXACT", tool
            tools.append(tool)
        return tools
    return evaluate(bm, setup)


def split(bm, trim):
    """Sépare les faces où trim(face) est vrai : elles forment la garniture (2e couleur).
    trim est appelé sur le maillage d'origine, avant la copie : il peut tester les sommets eux-mêmes."""
    tag = bm.faces.layers.int.new("trim")
    for f in bm.faces:
        f[tag] = trim(f)
    other = bm.copy()
    tag2 = other.faces.layers.int["trim"]
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[tag]], context="FACES")
    bmesh.ops.delete(other, geom=[f for f in other.faces if not f[tag2]], context="FACES")
    return bm, other


def sculpt(radius, tris: int = 1400):
    """Sphère très fine dont chaque point est poussé à radius(direction), puis allégée à ~tris triangles."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1)
    for v in bm.verts:
        d = v.co.normalized()
        v.co = d * radius(d)
    return decimate(bm, tris)


def grid(lats, lons, point):
    """Sphère en latitudes / longitudes (pôles en plus) : point(lat, lon) donne chaque sommet. Les rainures suivent
    exactement les lignes de la grille : bien plus net qu'une sphère sculptée puis allégée."""
    bm = bmesh.new()
    top, bottom = bm.verts.new(point(0.0, 0.0)), bm.verts.new(point(math.pi, 0.0))
    rows = [[bm.verts.new(point(la, lo)) for lo in lons] for la in lats]
    n = len(lons)
    for j in range(n):
        k = (j + 1) % n
        bm.faces.new((top, rows[0][j], rows[0][k]))
        bm.faces.new((bottom, rows[-1][k], rows[-1][j]))
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[j], b[j], b[k], a[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def with_grooves(values, centres, w: float, period: float = 0.0):
    """Valeurs régulières + pour chaque rainure trois lignes (bord, fond, bord) ; renvoie aussi le test « au fond »."""
    def dist(a, b):
        return abs(math.remainder(a - b, period)) if period else abs(a - b)
    out = [v for v in values if all(dist(v, c) > 1.5 * w for c in centres)]
    out += [c + k * w for c in centres for k in (-1, 0, 1)]
    out = sorted(v % period if period else v for v in out)
    return out, lambda x: any(dist(x, c) < 1e-6 for c in centres)


def polyhedron(planes):
    """Solide convexe {x : n·x <= h} pour planes = [(n, h)], en faces planes (taille de pierre, ballon de foot)."""
    pts = []
    for (a, ha), (b, hb), (c, hc) in itertools.combinations(planes, 3):
        m = Matrix((a, b, c))
        if abs(m.determinant()) < 1e-6:
            continue
        p = m.inverted() @ Vector((ha, hb, hc))
        if all(n.dot(p) <= h + 1e-6 for n, h in planes) and all((p - q).length > 1e-4 for q in pts):
            pts.append(p)
    bm = bmesh.new()
    verts = [bm.verts.new(p) for p in pts]
    for n, h in planes:  # une face par plan, sommets rangés autour de sa normale (fusionner après coup en oublie)
        on = [v for v in verts if abs(n.dot(v.co) - h) < 1e-5]
        if len(on) < 3:
            continue
        c = sum((v.co for v in on), Vector()) / len(on)
        u = n.orthogonal().normalized()
        w = n.cross(u)
        bm.faces.new(sorted(on, key=lambda v: math.atan2((v.co - c).dot(w), (v.co - c).dot(u))))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def cone(bm, p0, p1, r0: float, r1: float, segs: int, cap: bool = False):
    p0, p1 = Vector(p0), Vector(p1)
    m = Matrix.Translation((p0 + p1) / 2) @ (p1 - p0).to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=cap, segments=segs, radius1=r0, radius2=r1, depth=(p1 - p0).length,
                          matrix=m)


def ring(bm, profile, m=Matrix(), segs: int = 24):
    """Anneau : le contour profile [(rayon, z)…], tourné autour de Z puis placé par m. Contour dans le sens direct
    (rayon vers la droite, z vers le haut) : faces tournées vers l'extérieur."""
    rings = []
    for i in range(segs):
        a = math.tau * i / segs
        c = Vector((math.cos(a), math.sin(a), 0))
        rings.append([bm.verts.new(m @ (c * r + Z * z)) for r, z in profile])
    n = len(profile)
    for i in range(segs):
        a, b = rings[i], rings[(i + 1) % segs]
        for j in range(n):
            bm.faces.new((a[j], b[j], b[(j + 1) % n], a[(j + 1) % n]))


def torus(bm, big: float, small: float, m=Matrix(), segs: int = 24, sides: int = 6):
    ring(bm, [(big + small * math.cos(b), small * math.sin(b)) for b in (math.tau * j / sides for j in range(sides))],
         m, segs)


def blob(bm, p, r: float):
    bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=r, matrix=Matrix.Translation(p))


# --- Sport : ballon de foot (normale), ballon de basket (roulante) -------------------------------------------------
PHI = (1 + 5 ** 0.5) / 2
ICO = [Vector(v).normalized() for v in [
    (0, 1, PHI), (0, -1, PHI), (0, 1, -PHI), (0, -1, -PHI), (1, PHI, 0), (-1, PHI, 0), (1, -PHI, 0), (-1, -PHI, 0),
    (PHI, 0, 1), (-PHI, 0, 1), (PHI, 0, -1), (-PHI, 0, -1)]]
DODECA = [Vector(v).normalized() for v in
          [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
          + [p for s in (-1, 1) for t in (-1, 1) for p in
             [(0, s * PHI, t / PHI), (s / PHI, 0, t * PHI), (s * PHI, t / PHI, 0)]]]  # centres des faces d'ICO
PENT_H = 1.0265  # face pentagone un peu plus loin du centre que l'hexagone (2,3274 contre 2,2673, arête de 1)


def soccer():
    # Icosaèdre tronqué régulier (tous les côtés égaux) : 20 hexagones blancs ; 12 pentagones noirs et les coutures,
    # sillons très fins et sombres comme sur un vrai ballon, dans la garniture. Peu profondes : contour bien rond.
    bm = polyhedron([(n, PENT_H) for n in ICO] + [(n, 1.0) for n in DODECA])
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1)  # couture arrondie : un point au milieu de chaque côté
    seam = set(bm.verts)
    bmesh.ops.inset_individual(bm, faces=bm.faces[:], thickness=0.012, use_even_offset=True)
    bmesh.ops.poke(bm, faces=[f for f in bm.faces if not seam & set(f.verts)])
    for v in bm.verts:
        v.co = v.co.normalized() * (0.988 if v in seam else 1.0)

    def pentagon(f):  # ou couture (elle touche un sommet de couture)
        d = f.calc_center_median().normalized()
        return bool(seam & set(f.verts)) or max(d.dot(n) for n in ICO) / PENT_H > max(d.dot(n) for n in DODECA)
    return split(bm, pentagon)


def basket():
    # Grille dont les pôles sont sur X : un grand cercle (équateur), un second par les pôles (longitudes 0 et 180°),
    # et deux petits cercles autour des pôles. Ces 4 lignes sont creusées, et noires (garniture).
    w = 0.045
    lats, lat_deep = with_grooves([math.pi * i / 12 for i in range(1, 12)], [0.85, math.pi / 2, math.pi - 0.85], w)
    lons, lon_deep = with_grooves([math.tau * i / 24 for i in range(24)], [0.0, math.pi], w, math.tau)

    def point(la, lo):
        pole = la in (0.0, math.pi)
        r = 0.95 if not pole and (lat_deep(la) or lon_deep(lo)) else 1.0
        return Vector((math.cos(la), math.sin(la) * math.cos(lo), math.sin(la) * math.sin(lo))) * r
    return split(grid(lats, lons, point), lambda f: any(v.co.length < 0.97 for v in f.verts))


# --- Forest : bouton de fleur (normale), bogue de châtaigne (roulante) ---------------------------------------------
def bud():
    # 5 pétales enroulés en spirale vers une pointe : chaque pétale monte depuis son pli puis recouvre le suivant.
    # Garniture : le pli de chaque pétale (la marche et le creux sous le pétale voisin), en rose sombre.
    petals, per = 5, 6
    lats, lons = [math.pi * i / 16 for i in range(1, 16)], [math.tau * j / (petals * per) for j in range(petals * per)]

    def point(la, lo):
        u = (lo * petals / math.tau) % 1
        a = lo + 1.5 * (1 - la / math.pi) ** 1.5
        z = math.cos(la) * (0.85 if la > math.pi / 2 else 1.0) + 0.38 * max(0.0, 1 - la / 0.9)
        rho = math.sin(la) * (1 - 0.22 * max(0.0, math.cos(la)) ** 2)
        rho *= 1 - 0.13 * (1 - u) ** 2 * sstep((math.pi - la) / 0.9)
        return Vector((rho * math.cos(a), rho * math.sin(a), z))
    bm = grid(lats, lons, point)
    bm.verts.index_update()
    n = len(lons)

    def fold(f):  # sommets : les 2 pôles, puis la grille rangée par rangée ; colonne j = côté gauche de la face
        cells = [divmod(v.index - 2, n) for v in f.verts if v.index >= 2]
        cols = {c for _, c in cells}
        j = next(c for c in cols if (c + 1) % n in cols)
        return j % per in (per - 1, 0) and max(r for r, _ in cells) <= 10  # plus bas, le pli s'efface
    return split(bm, fold)


def burr():
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.72)
    rng = random.Random(7)
    for d in fib(120, jitter=0.05, seed=7):
        cone(bm, d * 0.62, d * rng.uniform(0.9, 1.0), 0.085, 0.004, 4)
    return bm


# --- Neon : noyau d'énergie à 3 anneaux (normale), boule disco (roulante) -----------------------------------------
def atom():
    # Cœur (couleur principale, éclairé : on voit qu'il est rond) et 3 anneaux d'énergie lumineux (garniture).
    core, rings = bmesh.new(), bmesh.new()
    bmesh.ops.create_uvsphere(core, u_segments=20, v_segments=10, radius=0.56)
    for m in (Matrix(), Matrix.Rotation(math.pi / 2, 4, "X"), Matrix.Rotation(math.pi / 2, 4, "Y")):
        torus(rings, 0.88, 0.085, m)
    return core, rings


def disco():
    bm, grout = bmesh.new(), bmesh.new()
    bmesh.ops.create_uvsphere(grout, u_segments=16, v_segments=8, radius=0.955)  # fond sombre entre les carreaux

    def at(lat, lon):
        return Vector((math.cos(lat) * math.cos(lon), math.cos(lat) * math.sin(lon), math.sin(lat)))

    rows = 14
    for i in range(rows):
        la0, la1 = -math.pi / 2 + math.pi * i / rows, -math.pi / 2 + math.pi * (i + 1) / rows
        k = max(6, round(2 * rows * math.cos((la0 + la1) / 2)))  # carreaux à peu près carrés
        for j in range(k):
            lo0, lo1 = math.tau * (j + i % 2 / 2) / k, math.tau * (j + 1 + i % 2 / 2) / k
            pts = [at(la0, lo0), at(la0, lo1), at(la1, lo1), at(la1, lo0)]  # sens direct vu de dehors
            if i == 0:
                pts = pts[1:]  # pôle : carreau triangulaire
            elif i == rows - 1:
                pts = pts[:3]
            c = sum(pts, Vector()) / len(pts)
            bm.faces.new([bm.verts.new(c + (p - c) * 0.86) for p in pts])
    return bm, grout


# --- Gladiator : boule de fléau en acier (normale), boulet de marbre taillé (roulante) ---------------------------
def flail():
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.64)
    for d in ICO:
        cone(bm, d * 0.5, d * 1.0, 0.2, 0.01, 6)
    torus(bm, 0.645, 0.05, segs=32)  # cerclage
    return bm


def boulder():
    # Pierre taillée à grands coups de ciseau, puis deux bandes gravées qui se croisent.
    rng = random.Random(4)
    bm = polyhedron([(n, rng.uniform(0.965, 1.0)) for n in fib(40, jitter=0.12, seed=4)])
    cutters = []
    for m in (Matrix(), Matrix.Rotation(math.pi / 2, 4, "Y")):
        c = bmesh.new()
        ring(c, [(0.93, -0.06), (1.5, -0.06), (1.5, 0.06), (0.93, 0.06)], m, segs=40)
        cutters.append(c)
    return carve(bm, *cutters)


# --- Inferno : boule de feu (normale), pierre de soufre craquelée (roulante) --------------------------------------
def fireball():
    # Cœur rond et langues de flamme qui montent en tournant : la normale garde toujours le haut en haut.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.74)
    rng = random.Random(3)
    for d in fib(9, jitter=0.15, seed=3):
        if d.z < -0.6:
            continue
        reach = rng.uniform(0.85, 1.15)
        for k in range(9):
            t = k / 8
            p = Matrix.Rotation(1.0 * t, 3, "Z") @ (d + 2.2 * t * Z).normalized() * (0.62 + 0.5 * t * reach)
            blob(bm, p, 0.22 * (1 - t) + 0.03)
    return relief.fuse(bm, 0.03, 1400, soft=2)


CRUST = fib(26, jitter=0.15, seed=9)


def sulfur(d: Vector) -> float:
    # Plaques de croûte séparées par des fissures profondes (bord des cellules de Voronoï), surface bosselée.
    a, b = sorted(CRUST, key=lambda c: -d.dot(c))[:2]
    m = a - b
    t = math.asin(min(1.0, d.dot(m) / m.length))
    return 0.97 - 0.13 * (1 - sstep(t / 0.05)) + 0.03 * sstep(t / 0.25) + 0.025 * noise.noise(d * 5)


# --- Balles -------------------------------------------------------------------------------------------------------
# (forme, angle des arêtes vives en degrés, couleur de l'aperçu, couleur de la garniture si ce n'est pas TRIM) ;
# les vraies couleurs et matières sont dans studio.luau.
BALLS = {
    "Sport": {"Normal": (soccer, 35, "F4F4F0"), "Rolling": (basket, 35, "FF7A1A")},
    "Forest": {"Normal": (bud, 30, "FF3FB0", "B0166C"), "Rolling": (burr, 40, "FFA51F")},
    "Neon": {"Normal": (atom, 60, "FFD21F", "4DF2FF"), "Rolling": (disco, 60, "FF3B7A", "240814")},
    "Gladiator": {"Normal": (flail, 40, "9AA4AE"), "Rolling": (boulder, 18, "F2EEE6")},
    "Inferno": {"Normal": (fireball, 60, "19E6FF"), "Rolling": (lambda: sculpt(sulfur), 40, "B6FF2E")},
}
TRIM = "1E1E1E"
ROUND = {"Sport_BallNormal", "Sport_BallRolling"}  # panneaux éclairés comme une sphère parfaite, coutures nettes


def finish(name: str, parts, sharp: float):
    # Boîte englobante de la balle (garniture comprise) exactement SIZE sur chaque axe, centrée.
    verts = [v for bm in parts for v in bm.verts]
    lo = Vector([min(v.co[i] for v in verts) for i in range(3)])
    hi = Vector([max(v.co[i] for v in verts) for i in range(3)])
    for v in verts:
        v.co = Vector([(v.co[i] - (lo[i] + hi[i]) / 2) * SIZE / (hi[i] - lo[i]) for i in range(3)])
    objs = []
    for suffix, bm in zip(("", "_Trim"), parts):
        for f in bm.faces:
            f.smooth = True  # un carreau seul (disco) reste plat : ses sommets n'appartiennent qu'à lui
        if name in ROUND:
            bmesh.ops.triangulate(bm, faces=bm.faces[:])  # déjà en triangles : l'export garde nos normales
        mesh = bpy.data.meshes.new(name + suffix)
        bm.to_mesh(mesh)
        bm.free()
        mesh.set_sharp_from_angle(angle=math.radians(sharp))
        if name in ROUND:
            # Face du dessus (tous ses sommets en surface) : normale = direction depuis le centre ; creux : la sienne.
            top = 0.985 * max(v.co.length for v in mesh.vertices)
            normals = [None] * len(mesh.loops)
            for poly in mesh.polygons:
                up = all(mesh.vertices[i].co.length > top for i in poly.vertices)
                for li in poly.loop_indices:
                    normals[li] = mesh.vertices[mesh.loops[li].vertex_index].co.normalized() if up else poly.normal
            mesh.normals_split_custom_set(normals)
        obj = bpy.data.objects.new(name + suffix, mesh)
        bpy.context.scene.collection.objects.link(obj)
        objs.append(obj)
    return objs


def srgb(hexa: str):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(hexa[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    meshes = []
    for theme, kinds in BALLS.items():
        for kind, (make, sharp, color, *trim) in kinds.items():
            made = make()
            objs = finish(f"{theme}_Ball{kind}", made if isinstance(made, tuple) else (made,), sharp)
            for obj, hexa in zip(objs, (color, *trim, TRIM)):
                mat = bpy.data.materials.new(obj.name)
                mat.diffuse_color = srgb(hexa)
                obj.data.materials.append(mat)
            n = sum(relief.tris(o) for o in objs)
            print(objs[0].name, "triangles:", n, "(avec garniture)" if len(objs) > 1 else "")
            assert n <= MAX_TRIS, f"{objs[0].name} : {n} triangles, {MAX_TRIS} au plus"
            meshes += objs
    relief.export(meshes, os.path.join(HERE, "balles.fbx"))
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in argv:
        preview(argv[argv.index("--preview") + 1])


# Aperçu : une colonne par arène (sur la couleur de son sol), la normale en haut, la roulante en bas.
FLOORS = {"Sport": "3F8F3F", "Forest": "5C7A3A", "Neon": "0E1633", "Gladiator": "D9C08A", "Inferno": "1C1A1A"}


def preview(path):
    scene = bpy.context.scene
    for col, theme in enumerate(BALLS):
        bpy.ops.mesh.primitive_plane_add(size=1, location=(col * 5, -2.5, 0))
        bpy.context.object.scale = (5, 10, 1)
        m = bpy.data.materials.new(f"floor{col}")
        m.diffuse_color = srgb(FLOORS[theme])
        bpy.context.object.data.materials.append(m)
        for row, kind in enumerate(("Normal", "Rolling")):
            for suffix in ("", "_Trim"):
                obj = bpy.data.objects.get(f"{theme}_Ball{kind}{suffix}")
                if obj:
                    obj.location = (col * 5, -row * 5, 1.5)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 25
    tilt = math.radians(35)
    cam.location = (10, -2.5 - 40 * math.sin(tilt), 40 * math.cos(tilt) + 1.5)
    cam.rotation_euler = (tilt, 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_backface_culling = True  # comme Roblox : une face à l'envers serait un trou
    scene.display.shading.show_shadows = True
    scene.render.resolution_x, scene.render.resolution_y = 1500, 700
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


main()
