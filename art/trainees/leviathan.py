"""Os sculptés de la traînée légendaire du Léviathan, rendus en planches 4 x 4 (une fois, en couleurs).
  CoteOsDroite1 / CoteOsGauche1   une côte jaillit du sol, se referme vers le trajet, se fissure de vert et tombe en morceaux
  ColonneOs1                      trois vertèbres vues de dessus jaillissent l'une après l'autre, puis se brisent
  CageOs1                         trois paires de côtes se dressent ouvertes, claquent dans le vide, éclatent
  EclatOs1                        quatre éclats d'os (2 x 2, une case au hasard)
Usage : blender -b --factory-startup -P art/trainees/leviathan.py -- [nom ...] [--test]   (--test : 4 cases seulement)"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from volumes import Champ

SOL = -.82  # hauteur du sol dans la case (-1 en bas, 1 en haut)
COTE = 512  # rendu, réduit à 256 par case
VERT = (.12, 1, .42)
H = np.random.default_rng(7)


def lisse(a, b, x):
    x = min(1, max(0, (x - a) / (b - a)))
    return x * x * (3 - 2 * x)


def courbe(pts, n):
    """Catmull-Rom passant par les points."""
    P = np.array([2 * np.array(pts[0]) - pts[1], *pts, 2 * np.array(pts[-1]) - pts[-2]], float)
    r = []
    for q in np.linspace(0, len(pts) - 1 - 1e-6, n):
        i, u = int(q), q % 1
        a, b, c, d = P[i:i + 4]
        r.append(.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3))
    return np.array(r)


# ---------------------------------------------------------------- sculpture
def cote_champ():
    c = Champ((-.95, -.3, -.55), (.95, .3, 1.95), .0125)
    axe = courbe([(.30, 0, -.35), (.38, 0, 0), (.62, 0, .5), (.66, 0, 1.0), (.36, 0, 1.45), (-.12, 0, 1.68), (-.46, 0, 1.66)], 34)
    u = np.linspace(0, 1, 34)
    r = np.interp(u, [0, .1, .3, .6, .85, 1], [.17, .125, .155, .135, .08, .008])
    c.chaine(axe, r, .02, plat=((0, 1, 0), 1.6))
    n = np.gradient(axe, axis=0)
    n = np.stack([n[:, 2], 0 * n[:, 0], -n[:, 0]], 1) / np.linalg.norm(n, axis=1)[:, None]  # vers l'extérieur
    # ergots du dos, inégaux, couchés vers la pointe
    for i, l in ((12, .22), (17, .17), (22, .11)):
        d = axe[min(33, i + 3)] - axe[i]
        c.os(axe[i] + n[i] * r[i] * .4, axe[i] + n[i] * (r[i] + l) + d * .55, .065, .004, .05, plat=((0, 1, 0), 1.5))
    # rainure le long de la face, vue de devant (y négatif)
    for i in range(5, 28):
        c.os(axe[i] - n[i] * r[i] * .25 - [0, r[i] * .66, 0], axe[i + 1] - n[i + 1] * r[i + 1] * .25 - [0, r[i + 1] * .66, 0], .034, .034, .012, creuse=True)
    for i, s, t in ((10, -1, .07), (15, 1, .05), (20, -1, .06), (25, 1, .045), (29, -1, .03)):  # ébréchures
        c.boule(axe[i] + n[i] * r[i] * 1.12 * s - [0, .02, 0], t, .01, creuse=True)
    for i in (7, 12, 17, 22):  # fentes en travers
        p = axe[i] + n[i] * r[i] - [0, r[i] * .4, 0]
        for _ in range(4):
            q = p - n[i] * .055 + [H.uniform(-.03, .03), -.01, H.uniform(-.04, .04)]
            c.os(p, q, .010, .007, .004, creuse=True)
            p = q
    c.grain(.011, .16, 3)
    return c, axe[::4] + H.uniform(-.05, .05, (9, 3))


def vertebre_champ():
    """Vue de face, comme dans un squelette : disque creux, anneau (la lueur passe dedans), grande épine et deux ailes à bout rond."""
    c = Champ((-1, -.45, -.5), (1, .45, 1.9), .0125)
    c.os((0, -.20, .16), (0, .20, .16), .30, .30, .03)
    for y in (-.22, .22):  # rebords du disque
        a = [(.31 * math.cos(q), y, .16 + .29 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 22)]
        c.chaine(a, [.055] * 22, .03)
    c.boule((0, -.44, .16), (.25, .26, .23), .03, creuse=True)
    c.chaine(courbe([(-.20, 0, .36), (-.23, 0, .60), (0, .0, .82), (.23, 0, .60), (.20, 0, .36)], 14), [.085] * 14, .05)  # anneau
    lame = courbe([(0, 0, .74), (.05, .03, 1.05), (.03, .05, 1.35), (-.10, .06, 1.66)], 14)  # épine en lame, cassée en pointe
    c.chaine(lame, np.interp(np.linspace(0, 1, 14), [0, .35, .8, 1], [.24, .19, .12, .008]), .05, plat=((0, 1, 0), 2.4))
    c.chaine(lame[1:11], [.035] * 10, .02, plat=((0, 1, 0), .35))  # arête au milieu
    for s, z, l in ((1, .50, .92), (-1, .36, .86)):  # ailes : deux crochets tombants
        a = courbe([(s * .16, 0, .56), (s * .46, .0, .72), (s * .74, .02, .66), (s * l, .04, z - .10)], 12)
        c.chaine(a, np.interp(np.linspace(0, 1, 12), [0, .5, .85, 1], [.17, .12, .06, .006]), .05, plat=((0, 1, 0), 1.6))
    for p, t in (((.21, -.02, 1.12), .06), ((-.14, -.02, 1.02), .05), ((.13, 0, 1.40), .05), ((-.17, 0, 1.36), .045), ((.50, 0, .88), .06), ((-.58, 0, .56), .05), ((-.30, -.24, .02), .08)):
        c.boule(p, t, .01, creuse=True)
    for x, z in ((.04, 1.36), (-.06, 1.02), (.42, .74), (-.44, .74), (.18, .42)):
        p = np.array([x, -.09 if z > .5 else -.27, z])
        for _ in range(5):
            q = p + [H.uniform(-.05, .05), 0, -.05]
            c.os(p, q, .014, .009, .004, creuse=True)
            p = q
    c.grain(.010, .16, 5)
    S = np.array([(-.12, 0, .05), (.16, 0, .22), (-.2, 0, .55), (.2, 0, .58), (-.08, 0, .92), (.10, 0, 1.05), (.0, .05, 1.38), (.50, 0, .72), (.78, 0, .55), (-.50, 0, .72), (-.78, 0, .52)])
    return c, S + H.uniform(-.04, .04, S.shape)


def morceaux(champ, graines, nom):
    """Coupe l'os en éclats (cellules de Voronoï). Renvoie [(maille centrée, centre)] et le cœur, un peu plus mince."""
    g = np.meshgrid(*[champ.bas[i] + np.arange(champ.n[i]) * champ.pas for i in range(3)], indexing="ij", sparse=True)
    F = champ.F.copy()
    D = np.stack([np.sqrt(sum((g[i] - s[i]) ** 2 for i in range(3))) + .02 * np.sin(23 * g[0] + 5 * k) * np.sin(19 * g[2] + k) for k, s in enumerate(graines)])
    O = np.argsort(D, 0)[:2]
    m1, m2 = np.take_along_axis(D, O, 0)
    sortie = []
    for k in range(len(graines)):
        champ.F = np.maximum(F, np.where(O[0] == k, m1 - m2, D[k] - m1) / 2).astype(np.float32)
        P, T = champ.maille()
        if len(T):
            centre = (P.min(0) + P.max(0)) / 2
            sortie.append((maille(P - centre, T, f"{nom}{k}", OS), Vector(centre)))
    champ.F = F
    return sortie, maille(*champ.maille(-.055), nom + "Coeur", LUEUR)


def maille(P, T, nom, matiere):
    me = bpy.data.meshes.new(nom)
    me.from_pydata(P.tolist(), [], T.tolist())
    me.shade_smooth()
    me.materials.append(matiere)
    return me


# ---------------------------------------------------------------- matières, lumière
def matiere_os():
    m = bpy.data.materials.new("Os")
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    b = N["Principled BSDF"]
    b.inputs["Roughness"].default_value = .55
    geo, coord = N.new("ShaderNodeNewGeometry"), N.new("ShaderNodeTexCoord")
    creux = N.new("ShaderNodeValToRGB")  # arêtes claires, creux presque noirs
    for e, (p, c) in zip(creux.color_ramp.elements, ((.36, (.03, .018, .02, 1)), (.53, (1, .95, .80, 1)))):
        e.position, e.color = p, c
    e = creux.color_ramp.elements.new(.468)
    e.color = (.80, .66, .44, 1)
    L.new(geo.outputs["Pointiness"], creux.inputs[0])
    bruit = N.new("ShaderNodeTexNoise")
    bruit.inputs["Scale"].default_value, bruit.inputs["Detail"].default_value = 5, 6
    tache = N.new("ShaderNodeValToRGB")
    for e, (p, c) in zip(tache.color_ramp.elements, ((.30, (.45, .31, .22, 1)), (.52, (1, 1, 1, 1)))):
        e.position, e.color = p, c
    L.new(coord.outputs["Object"], bruit.inputs["Vector"]), L.new(bruit.outputs[0], tache.inputs[0])
    x = N.new("ShaderNodeMix")
    x.data_type, x.blend_type = "RGBA", "MULTIPLY"
    x.inputs[0].default_value = .7
    L.new(creux.outputs[0], x.inputs[6]), L.new(tache.outputs[0], x.inputs[7]), L.new(x.outputs[2], b.inputs["Base Color"])
    return m


def matiere_lueur():
    m = bpy.data.materials.new("Lueur")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0, 0, 0, 1)
    b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (.03, .75, .22, 1), 1.25
    return m


def matiere_terre():
    m = bpy.data.materials.new("Terre")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value = (.075, .062, .07, 1), .9
    return m


def scene():
    global OS, LUEUR, TERRE, SC, VERTES
    bpy.ops.wm.read_factory_settings(use_empty=True)
    SC = bpy.context.scene
    OS, LUEUR, TERRE = matiere_os(), matiere_lueur(), matiere_terre()
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.location, cam.rotation_euler, cam.data.type, cam.data.ortho_scale = (0, -8, 0), (math.pi / 2, 0, 0), "ORTHO", 2
    SC.collection.objects.link(cam)
    SC.camera = cam
    VERTES = []
    for lieu, e, c, t in (((-3, -4, 5), 620, (1, .95, .86), 1.6), ((4, 2.5, 3), 330, (.55, .75, 1), 2), ((.4, -1.4, -1.6), 9, VERT, .8), ((-.6, 1.2, -1.3), 30, VERT, .8)):
        o = bpy.data.objects.new("L", bpy.data.lights.new("L", "AREA"))
        o.data.energy, o.data.color, o.data.size, o.location = e, c, t, lieu
        o.rotation_euler = (Vector((0, 0, 0)) - Vector(lieu)).to_track_quat("-Z", "Y").to_euler()
        SC.collection.objects.link(o)
    SC.render.engine, SC.cycles.samples, SC.cycles.use_denoising, SC.cycles.max_bounces = "CYCLES", 20, True, 3
    q = bpy.context.preferences.addons["cycles"].preferences
    q.compute_device_type = "OPTIX"
    q.get_devices()
    for d in q.devices:
        d.use = d.type == "OPTIX"
    SC.cycles.device = "GPU"
    SC.render.resolution_x = SC.render.resolution_y = COTE
    SC.render.film_transparent, SC.view_settings.view_transform = True, "Standard"
    SC.render.image_settings.file_format, SC.render.image_settings.color_mode = "PNG", "RGBA"


# ---------------------------------------------------------------- animation
def pose(me, M):
    o = bpy.data.objects.new(me.name, me)
    o.matrix_world = M
    SC.collection.objects.link(o)
    return o


def os_brise(modele, M, brise, graine, force=1.):
    """Pose un os entier (brise < 0) ou en train d'éclater ; brise en « cases depuis la cassure », M = place de l'os."""
    pieces, coeur = modele
    R = np.random.default_rng(graine)
    if -1.2 < brise < 1.1:
        pose(coeur, M)
    for me, centre in pieces:
        v, tour = R.normal(size=3), R.normal(size=3)
        t = max(0, brise)
        haut = centre.z
        ecart = .055 * min(1, max(0, brise + 1.2) / 1.2) if brise > -1.2 else 0  # les fentes s'ouvrent juste avant
        base = M @ Matrix.Translation(centre)
        sens = (M.to_3x3() @ Vector((centre.x, 0, haut - .6))).normalized()
        dep = sens * ecart + (Vector((v[0] * .055, v[1] * .02, v[2] * .035 + .02)) + sens * .05) * t * force + Vector((0, 0, -.021)) * t * t
        ech = (1 - .10 * ecart / .055) * max(.0, 1 - t / 7.2) ** .75
        if ech < .05:
            continue
        pose(me, Matrix.Translation(dep + base.translation) @ Matrix.Rotation(t * .42 * (1 + abs(tour[0])), 4, Vector(tour)) @ base.to_quaternion().to_matrix().to_4x4() @ Matrix.Diagonal((*[ech * q for q in base.to_scale()], 1)))


def cailloux(x, larg, t, graine, n=9):
    """Terre soulevée au pied de l'os : elle cache la coupe avec le sol."""
    R = np.random.default_rng(graine)
    for k in range(n):
        dx, r = R.uniform(-1, 1) * larg, R.uniform(.035, .085) * (1 - .5 * abs(k / n - .5))
        vz, vx = R.uniform(.03, .10), dx * .10
        z = SOL + r * .4 + (vz * t - .013 * t * t if k % 2 else 0)
        z = max(z, SOL + r * .35)
        e = r * lisse(-1, .6, t) * (1 - lisse(11, 15, t))
        if e > .008:
            o = pose(CAILLOU[k % 3], Matrix.Translation((x + dx + vx * min(t, 6), -.25 - .1 * (k % 2), z)) @ Matrix.Rotation(k * 1.7 + t * .3 * (k % 2), 4, "Y") @ Matrix.Scale(e, 4))


def caillou(k):
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1)
    R = np.random.default_rng(k)
    for v in bm.verts:
        v.co *= R.uniform(.7, 1.25)
    me = bpy.data.meshes.new(f"Caillou{k}")
    bm.to_mesh(me)
    me.materials.append(TERRE)
    return me


JAILLIT = [.30, .62, .92, 1.07, 1.02]  # part sortie du sol, avec un petit dépassement


def cote(t):
    p = JAILLIT[t] if t < 5 else 1
    ferme = lisse(3, 7, t)  # la côte se referme vers le trajet (à gauche)
    M = Matrix.Translation((-.10, 0, SOL - 1.75 * (1 - p))) @ Matrix.Translation((.38, 0, 0)) @ Matrix.Rotation(math.radians(5 - 17 * ferme), 4, "Y") @ Matrix.Scale(.93, 4) @ Matrix.Translation((-.38, 0, 0))
    os_brise(MODELES["cote"], M, t - 9, 11)
    cailloux(.28, .30, t, 1)


def colonne(t):
    """Trois vertèbres couchées, vues de dessus : la droite de l'image va vers l'avant du dash."""
    axes = Matrix(((0, 1, 0), (.30, 0, -.95), (.95, 0, .30))).to_4x4()  # disque le long de x, ailes en hauteur, épine vers l'œil
    for k in range(3):
        p = [.45, .8, 1.12, 1.04, 1][max(0, t - k)] if t - k < 5 else 1  # elles jaillissent l'une après l'autre
        if t < k:
            continue
        os_brise(MODELES["vertebre"], Matrix.Translation((-.60 + .60 * k, k * .02, .04 * (-1) ** k)) @ Matrix.Rotation(.09 * (-1) ** k, 4, "Y") @ axes @ Matrix.Scale(.80 * p, 4) @ Matrix.Translation((0, 0, -.35)), t - 8 - k, 23 + k)


def cage(t):
    p = [.35, .75, 1.05, 1.02, 1][t] if t < 5 else 1
    ferme = lisse(3.4, 6.2, t) + .12 * math.sin(max(0, min(1, (t - 6) / 2)) * math.pi)  # claque, puis rebondit un peu
    for k, (ech, y, x) in enumerate(((1.0, 0, .46), (.80, .5, .36), (.62, 1.0, .27))):  # du plus grand (devant) au plus petit
        for s in (1, -1):
            L = Matrix.Translation((s * x, y, SOL - 1.7 * ech * (1 - p))) @ Matrix.Diagonal((s, 1, 1, 1)) @ Matrix.Rotation(math.radians(14 - 24 * ferme + 2 * s), 4, "Y") @ Matrix.Scale(ech * .74, 4) @ Matrix.Translation((-.38, 0, 0))
            os_brise(MODELES["cote"], L, t - 8 - .3 * k, 31 + k * 2 + (s > 0), 1.5)
    cailloux(.46, .20, t, 3), cailloux(-.46, .20, t, 4)


def eclat(t):
    me, _ = MODELES["cote" if t % 2 else "vertebre"][0][(2, 1, 5, 3)[t]]
    d = max(me.vertices, key=lambda v: v.co.length).co.length
    pose(me, Matrix.Rotation(.5 + t, 4, "X") @ Matrix.Rotation(t * 1.3, 4, "Z") @ Matrix.Scale(.82 / d, 4))


PLANCHES = {"CoteOsDroite1": cote, "ColonneOs1": colonne, "CageOs1": cage, "EclatOs1": eclat}


def contour(a, bas):
    """Liseré sombre autour de l'os (lisible sur sol clair) et coupe nette au ras du sol."""
    from numpy.lib.stride_tricks import sliding_window_view as F
    al = a[..., 3]
    r = 5
    v = F(np.pad(al, r), (2 * r + 1, 2 * r + 1))
    y, x = np.mgrid[-r:r + 1, -r:r + 1]
    gros = (v * np.clip(r + .5 - np.hypot(x, y), 0, 1)).max((2, 3))
    s = np.zeros_like(a)
    s[..., 3] = np.maximum(al, gros * .92)
    s[..., :3] = (a[..., :3] * al[..., None] + np.array([.055, .04, .06]) * (s[..., 3] - al)[..., None]) / np.maximum(s[..., 3], 1e-4)[..., None]
    if bas:
        k = round((SOL + 1) / 2 * len(a))
        s[len(a) - k + 10:, :, 3] = 0
    s[:4, :, 3] = s[-4:, :, 3] = s[:, :4, 3] = s[:, -4:, 3] = 0
    return s


def planche(nom, cases):
    f = PLANCHES[nom]
    g = 2 if f is eclat else 4
    T = np.zeros((g * 256, g * 256, 4))
    for t in cases if g == 4 else range(4):
        for o in [o for o in SC.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        f(t)
        SC.render.filepath = os.path.join(bpy.app.tempdir, "case.png")
        bpy.ops.render.render(write_still=True)
        i = bpy.data.images.load(SC.render.filepath, check_existing=False)
        a = np.array(i.pixels[:]).reshape(COTE, COTE, 4)[::-1]
        bpy.data.images.remove(i)
        a = contour(a, f in (cote, cage))
        p = a.copy()
        p[..., :3] *= a[..., 3:]  # réduction de moitié en tenant compte de la transparence
        p = p.reshape(256, 2, 256, 2, 4).mean((1, 3))
        p[..., :3] /= np.maximum(p[..., 3:], 1e-4)
        y, x = t // g * 256, t % g * 256
        T[y:y + 256, x:x + 256] = p
    noms = [(nom, T)]
    if "Droite" in nom:
        noms.append((nom.replace("Droite", "Gauche"), T.reshape(4, 256, 4, 256, 4)[:, :, :, ::-1].reshape(T.shape)))
    for n, a in noms:
        i = bpy.data.images.new(n, g * 256, g * 256, alpha=True)
        i.pixels = a[::-1].ravel().tolist()
        i.filepath_raw, i.file_format = f"{ICI}/{n}.png", "PNG"
        i.save()
        print("fait", n)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    scene()
    CAILLOU = [caillou(k) for k in range(3)]
    MODELES = {"cote": morceaux(*cote_champ(), "Cote"), "vertebre": morceaux(*vertebre_champ(), "Vertebre")}
    for n in [a for a in args if a in PLANCHES] or PLANCHES:
        planche(n, (1, 6, 9, 12) if "--test" in args else range(16))
