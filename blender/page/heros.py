"""Le personnage des cartes bonus (casquette bleu nuit, maillot bleu à éclair doré) en 3D, aux proportions d'un avatar Roblox R15.
Avant du personnage : -Y ; haut : +Z ; sa droite : -X. Les directions des membres sont données dans son repère."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

from arene import hexa

PEAU, BLEU, CLAIR, NUIT, BLANC, OR, CHEVEUX = "f0b98a", "2f74f0", "57a0ff", "1d2750", "f7f8ff", "ffc52e", "4a2a1a"


def mat(nom, c, rug=0.45, lueur=0.0, img=None):
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value = hexa(c), rug
    b.inputs["Coat Weight"].default_value, b.inputs["Coat Roughness"].default_value = (0.25 if rug < 0.55 else 0), 0.25
    if lueur:
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = hexa(c), lueur
    if img:
        t, mx = n.new("ShaderNodeTexImage"), n.new("ShaderNodeMix")
        t.image, t.extension, mx.data_type = bpy.data.images.load(img), "CLIP", "RGBA"
        mx.inputs[6].default_value = hexa(c)
        l.new(t.outputs["Color"], mx.inputs[7])
        l.new(t.outputs["Alpha"], mx.inputs[0])
        l.new(mx.outputs[2], b.inputs["Base Color"])
    return m


def _pose(bm, nom, m, parent, lisse=True, bis=0.0):
    me = bpy.data.meshes.new(nom)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    if lisse:
        me.shade_smooth()
    o = bpy.data.objects.new(nom, me)
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent
    if bis:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = bis, 5, "ANGLE"
        me.shade_smooth()
    return o


def carre(u, v, w, e, k=32, n=5.0):
    """Section carrée aux coins ronds (superellipse)."""
    r = []
    for i in range(k):
        a = 2 * math.pi * i / k
        c, s = math.cos(a), math.sin(a)
        r.append(u * (w / 2 * math.copysign(abs(c) ** (2 / n), c)) + v * (e / 2 * math.copysign(abs(s) ** (2 / n), s)))
    return r


def tube(points, larg, parent, m, axe, arrondi=0.22, t0=0.0, t1=1.0, nom="Membre", ep=None):
    """Membre : suit points[0] → coude → bout, coude adouci ; t0..t1 : la partie gardée (manche, chaussure…)."""
    a, b, c = (Vector(p) for p in points)
    l1, l2 = (b - a).length, (c - b).length
    d1, d2, r = (b - a).normalized(), (c - b).normalized(), 0.34
    P = [a.lerp(b - d1 * r, i / 12) for i in range(12)]
    p0, p2 = b - d1 * r, b + d2 * r
    P += [p0.lerp(b, t).lerp(b.lerp(p2, t), t) for t in (i / 12 for i in range(12))]
    P += [p2.lerp(c, i / 12) for i in range(13)]
    s = [0.0]
    for i in range(1, len(P)):
        s.append(s[-1] + (P[i] - P[i - 1]).length)
    tot = s[-1]

    def en(x):
        x = max(0, min(tot, x))
        for i in range(1, len(P)):
            if s[i] >= x - 1e-9:
                f = (x - s[i - 1]) / max(1e-9, s[i] - s[i - 1])
                return P[i - 1].lerp(P[i], f), (P[min(i + 1, len(P) - 1)] - P[max(i - 2, 0)]).normalized()

    n = d1.cross(d2)
    n = n.normalized() if n.length > 0.05 else (Vector(axe) - d1 * Vector(axe).dot(d1)).normalized()
    bm, anneaux = bmesh.new(), []
    x0, x1 = t0 * tot, t1 * tot
    pas = [(x0 + arrondi * (1 - math.cos(q)), 1 - arrondi / larg * 2 * (1 - math.sin(q))) for q in (i * math.pi / 12 for i in range(7))]
    pas += [(x0 + arrondi + (x1 - x0 - 2 * arrondi) * i / 24, 1) for i in range(1, 24)]
    pas += [(x1 - arrondi * (1 - math.cos(q)), 1 - arrondi / larg * 2 * (1 - math.sin(q))) for q in (i * math.pi / 12 for i in range(6, -1, -1))]
    for x, k in pas:
        p, t = en(x)
        v = t.cross(n).normalized()
        anneaux.append([bm.verts.new(p + q) for q in carre(n, v, larg * k, (ep or larg) * k)])
    for A, B in zip(anneaux, anneaux[1:]):
        for i in range(len(A)):
            j = (i + 1) % len(A)
            bm.faces.new((A[i], A[j], B[j], B[i]))
    bm.faces.new(anneaux[0])
    bm.faces.new(anneaux[-1])
    return _pose(bm, nom, m, parent)


def bloc(centre, taille, parent, m, bis=0.14, M=Matrix(), nom="Bloc", haut=1.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        k = haut if v.co.z > 0 else 1
        v.co = M @ (Vector((v.co.x * taille[0] * k, v.co.y * taille[1], v.co.z * taille[2])) + Vector(centre))
    return _pose(bm, nom, m, parent, True, bis)


ECLAIR = [(0.12, 0.62), (-0.36, -0.08), (-0.05, -0.08), (-0.16, -0.62), (0.36, 0.14), (0.05, 0.14)]


def eclair(M, h, ep, m, parent):
    bm = bmesh.new()
    k = h / 1.24
    A = [bm.verts.new(M @ Vector((x * k, -ep, z * k))) for x, z in ECLAIR]
    B = [bm.verts.new(M @ Vector((x * k, ep, z * k))) for x, z in ECLAIR]
    bm.faces.new(A)
    bm.faces.new(B[::-1])
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((A[i], B[i], B[j], A[j]))
    return _pose(bm, "Eclair", m, parent, False, 0.02)


def tete(M, parent, visage, casquette=True, peau=PEAU, coul=NUIT, cheveux=CHEVEUX, roi=False):
    """Tête ronde classique (visage dessiné sur le devant), casquette à l'envers et mèches."""
    R, H, r = 0.64, 1.24, 0.27
    prof = [(0, -H / 2)] + [(R - r + r * math.sin(a), -H / 2 + r - r * math.cos(a)) for a in (i * math.pi / 16 for i in range(9))]
    prof += [(R, -H / 2 + r + (H - 2 * r) * i / 8) for i in range(1, 8)]
    prof += [(R - r + r * math.cos(a), H / 2 - r + r * math.sin(a)) for a in (i * math.pi / 16 for i in range(9))] + [(0, H / 2)]
    bm, K = bmesh.new(), 64
    uv = bm.loops.layers.uv.new()
    G = [[bm.verts.new(M @ Vector((q * math.sin(2 * math.pi * i / K), -q * math.cos(2 * math.pi * i / K), z))) for i in range(K)] for q, z in prof[1:-1]]
    bas, haut = bm.verts.new(M @ Vector((0, 0, -H / 2))), bm.verts.new(M @ Vector((0, 0, H / 2)))
    for j in range(len(G) - 1):
        for i in range(K):
            f = bm.faces.new((G[j][i], G[j][(i + 1) % K], G[j + 1][(i + 1) % K], G[j + 1][i]))
            for lp, (jj, ii) in zip(f.loops, ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i))):
                a = (ii + K / 2) % K - K / 2 if ii != K / 2 else (K / 2 if i < K / 2 else -K / 2)
                a = a * 2 * math.pi / K
                lp[uv].uv = (0.5 + a * R / H, (prof[1 + jj][1] + H / 2) / H)
    for i in range(K):
        for f in (bm.faces.new((bas, G[0][(i + 1) % K], G[0][i])), bm.faces.new((haut, G[-1][i], G[-1][(i + 1) % K]))):
            for lp in f.loops:
                lp[uv].uv = (-1, -1)
    _pose(bm, "Tete", mat("Peau", peau, 0.5, img=visage), parent)
    if not casquette:
        return
    mc, mb = mat("Casquette", coul, 0.8), mat("Bouton", OR, 0.4)
    # calotte : demi-sphère un peu plus large que la tête, penchée vers l'arrière
    T = M @ Matrix.Translation((0, 0.03, 0.20)) @ Matrix.Rotation(math.radians(-9), 4, "X")
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=24, radius=1)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.02], context="VERTS")
    for v in bm.verts:
        v.co = T @ Vector((v.co.x * 0.72, v.co.y * 0.73, v.co.z * 0.66))
    o = _pose(bm, "Calotte", mc, parent)
    s = o.modifiers.new("s", "SOLIDIFY")
    s.thickness, s.offset = 0.05, 0
    if not roi:
        eclair(T @ Matrix.Translation((0, -0.655, 0.27)) @ Matrix.Rotation(math.radians(-24), 4, "X"), 0.42, 0.04, mat("OrCasquette", OR, 0.3, 0.5), parent)
    bm = bmesh.new()  # visière, derrière
    A = []
    for z in (0.0, 0.07):
        A.append([bm.verts.new(T @ Vector((0.70 * math.sin(a) * (1.0 if abs(a) > 1.2 else 1.0), 0.45 + 0.86 * math.cos(a) - 0.10 * math.cos(a) * 0, z - 0.16 * math.cos(a)))) for a in (-math.pi / 2 + math.pi * i / 24 for i in range(25))])
    bm.faces.new(A[0])
    bm.faces.new(A[1][::-1])
    for i in range(25):
        j = (i + 1) % 25
        bm.faces.new((A[0][i], A[1][i], A[1][j], A[0][j]))
    _pose(bm, "Visiere", mc, parent, False, 0.02)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=0.09, matrix=T @ Matrix.Translation((0, 0, 0.67)))
    _pose(bm, "Bouton", mb, parent)
    ch = mat("Cheveux", cheveux, 0.55)
    for a, l, w, rr in ((-52, 0.44, 0.17, 26), (-28, 0.40, 0.19, 18), (-4, 0.50, 0.20, 12), (20, 0.38, 0.19, -14), (44, 0.44, 0.17, -24), (78, 0.42, 0.15, 0), (-80, 0.44, 0.15, 0)):
        bm = bmesh.new()  # mèches sous la casquette
        bmesh.ops.create_cone(bm, segments=10, radius1=w, radius2=0.01, depth=l, cap_ends=True)
        Q = M @ Matrix.Rotation(math.radians(a), 4, "Z") @ Matrix.Translation((0, -0.63, 0.24)) @ Matrix.Rotation(math.radians(rr), 4, "Y") @ Matrix.Diagonal((1, 0.42, 1, 1)) @ Matrix.Rotation(math.pi, 4, "X") @ Matrix.Translation((0, 0, l / 2 - 0.12))
        bm.transform(Q)
        _pose(bm, "Meche", ch, parent, True, 0.01)


def main(p, d, parent, m, axe):
    """Poing : bloc arrondi au bout du bras, avec un pouce."""
    d = Vector(d).normalized()
    M = Matrix.Translation(Vector(p) + d * 0.12) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bloc((0, 0, 0), (0.80, 0.80, 0.52), parent, m, 0.2, M, "Main")


def couronne(M, parent):
    """Couronne du dernier survivant : même dessin que Controllers/Crown (bandeau, pointes, rubis)."""
    o, r = mat("OrCouronne", "ffc428", 0.18, 0.35), mat("Rubis", "ff3c5a", 0.1, 1.2)
    o.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.7
    bm, K, R = bmesh.new(), 80, 0.62
    G = []
    for q, z0 in ((R, 0.0), (R - 0.09, 0.0)):
        bas, haut = [], []
        for i in range(K):
            a = 2 * math.pi * i / K
            t = abs(((i / K * 8) % 1) - 0.5) * 2  # 8 pointes
            h, e = 0.24 + 0.42 * t**1.5, 1 + 0.10 * t
            bas.append(bm.verts.new(M @ Vector((q * math.sin(a), -q * math.cos(a), z0))))
            haut.append(bm.verts.new(M @ Vector((q * e * math.sin(a), -q * e * math.cos(a), h))))
        G.append((bas, haut))
    (b0, h0), (b1, h1) = G
    for i in range(K):
        j = (i + 1) % K
        for f in ((b0[i], b0[j], h0[j], h0[i]), (b1[j], b1[i], h1[i], h1[j]), (h0[i], h0[j], h1[j], h1[i]), (b0[j], b0[i], b1[i], b1[j])):
            bm.faces.new(f)
    _pose(bm, "Couronne", o, parent, False, 0.012)
    for i in range(8):
        a = 2 * math.pi * i / 8
        for q, z, t, m in ((R * 1.10, 0.70, 0.085, o), (R + 0.01, 0.15, 0.085, r)):
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=t, matrix=M @ Matrix.Translation((q * math.sin(a), -q * math.cos(a), z)))
            _pose(bm, "Perle", m, parent)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, segments=48, radius1=R + 0.05, radius2=R + 0.05, depth=0.08, cap_ends=False, matrix=M @ Matrix.Translation((0, 0, 0.04)))
    x = _pose(bm, "Bandeau", o, parent)
    x.modifiers.new("s", "SOLIDIFY").thickness = 0.06


def heros(visage, bras_g, bras_d, jambe_g, jambe_d, buste=(0, 0, 0), regard=(0, 0, 0), coul=BLEU, manche=CLAIR, pantalon=NUIT, casquette=True, peau=PEAU, dessin=True, cap=NUIT, cheveux=CHEVEUX, roi=False):
    """bras_* et jambe_* = (direction haut, direction bas). buste, regard : angles (penché avant, tourné, incliné) en degrés."""
    racine = bpy.data.objects.new("Heros", None)
    bpy.context.scene.collection.objects.link(racine)
    rot = lambda a: Matrix.Rotation(math.radians(a[1]), 4, "Z") @ Matrix.Rotation(math.radians(a[0]), 4, "X") @ Matrix.Rotation(math.radians(a[2]), 4, "Y")
    mp, mt, mm, mn, mb, mo = mat("P", peau, 0.5), mat("Maillot", coul, 0.5), mat("Manche", manche, 0.5), mat("Pantalon", pantalon, 0.6), mat("Chaussure", BLANC, 0.35), mat("Or", OR, 0.3, 0.5)
    B = Matrix.Translation((0, 0, -0.75)) @ rot(buste)  # pivot : la taille
    haut = B @ Matrix.Translation((0, 0, 0.82))
    bloc((0, 0, 0), (1.92, 1.0, 1.66), racine, mt, 0.2, haut, "Torse", 1.03)
    bloc((0, 0, -0.98), (1.88, 0.98, 0.42), racine, mn, 0.14, Matrix.Translation((0, 0, 0)), "Bassin")
    bloc((0, 0, -0.03), (1.96, 1.04, 0.14), racine, mat("Ceinture", BLANC, 0.5), 0.05, B, "Ceinture")
    if dessin:
        eclair(haut @ Matrix.Translation((0, -0.5, 0.02)), 1.2, 0.045, mo, racine)
        eclair(haut @ Matrix.Translation((0, 0.5, 0.02)), 1.2, 0.045, mo, racine)
    cou = haut @ Matrix.Translation((0, 0, 0.86))
    bloc((0, 0, 0), (0.6, 0.6, 0.3), racine, mp, 0.1, cou, "Cou")
    tete(cou @ rot(regard) @ Matrix.Translation((0, 0, 0.68)), racine, visage, casquette, peau, cap, cheveux, roi)
    if roi:
        couronne(cou @ rot(regard) @ Matrix.Translation((0, 0.06, 0.68)) @ Matrix.Rotation(math.radians(-9), 4, "X") @ Matrix.Translation((0, 0, 0.60)) @ Matrix.Diagonal((1.16, 1.16, 1.16, 1)), racine)
    for cote, (d1, d2) in ((1, bras_g), (-1, bras_d)):
        d1, d2 = Vector(d1).normalized(), Vector(d2).normalized()
        a = haut @ Vector((cote * 1.24, 0, 0.40)) - d1 * 0.30
        b = a + d1 * 1.18
        c = b + d2 * 0.98
        P, axe = (a, b, c), (1, 0, 0)
        tube(P, 0.84, racine, mp, axe, 0.2, nom="Bras")
        tube(P, 0.96, racine, mm, axe, 0.2, 0, 0.42, "Manche")
        main(c, d2, racine, mp, axe)
        tube(P, 0.93, racine, mat("Bandeau", OR if cote < 0 else BLANC, 0.4), axe, 0.05, 0.80, 0.90, "Poignet")
    for cote, (d1, d2) in ((1, jambe_g), (-1, jambe_d)):
        d1, d2 = Vector(d1).normalized(), Vector(d2).normalized()
        a = Vector((cote * 0.48, 0, -1.02)) - d1 * 0.12
        b = a + d1 * 1.22
        c = b + d2 * 1.12
        tube((a, b, c), 0.94, racine, mn, (1, 0, 0), 0.2, nom="Jambe")
        av = Vector((0, -1, 0)) - d2 * Vector((0, -1, 0)).dot(d2)
        if av.length < 0.35 or (d2.y < -0.6):
            av = Vector((0, 0, 1)) - d2 * d2.z if d2.y < 0 else Vector((0, 0, -1)) - d2 * -d2.z
        av.normalize()
        z = -d2
        x = (-av).cross(z).normalized()
        M = Matrix.Translation(c) @ Matrix((x, -av, z)).transposed().to_4x4()
        bloc((0, -0.12, -0.02), (0.98, 1.24, 0.46), racine, mb, 0.17, M, "Chaussure")
        bloc((0, -0.12, -0.24), (1.02, 1.30, 0.14), racine, mat("Semelle", OR, 0.5), 0.05, M, "Semelle")
        tube((a, b, c), 0.99, racine, mb, (1, 0, 0), 0.05, 0.86, 0.97, "Cheville")
    return racine
