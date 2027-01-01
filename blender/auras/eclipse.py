"""Lames d'onyx de l'aura mythique « Éclipse » : douze lames courbes, deux ailes qui sortent de l'éclipse.
Repère Studio : centre du corps, l'arrière vers +Z. Une lame mesure 1 stud, base à l'origine, pointe vers +Y, courbée vers +X.
Usage (python de Blender, pour numpy) : python.exe eclipse.py   écrit objets/Eclipse*.mesh (leur peau : eclipse_images.py … Lame)
        blender -b --factory-startup -P eclipse.py                    écrit objets/Eclipse.fbx, pour la publication
pose() et nuage() : pour l'aperçu de simuler_aura.py ; mêmes formules que anim_eclipse.luau."""
import json
import math
import os
import struct
import sys

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
LAMES, COURBE, LARGE, EPAIS = 12, .62, .128, .062
DOS, SURSAUT = np.array([0, 1.2, .75]), 9  # entre les omoplates ; secondes entre deux sursauts
# de haut en bas : cap (degrés depuis le haut), place de la base, longueur, finesse
AILE = ((14, 1.10, 1.05, 3.2, 1.05), (31, 1.20, .80, 3.9, 1.0), (49, 1.12, .48, 3.7, 1.0), (67, .98, .16, 3.1, 1.05), (86, .82, -.14, 2.4, 1.15), (107, .66, -.42, 1.7, 1.3))

def largeur(t):
    """Demi-largeur le long de la lame : éclat effilé aux deux bouts, ventre au tiers."""
    t = np.asarray(t, float)
    return LARGE * np.where(t < .32, np.clip(t / .32, 0, 1) ** .9 * (1.35 - .35 * np.clip(t / .32, 0, 1)), np.clip((1 - t) / .68, 0, 1) ** .88)

def brin(pas, forme, large, epais, uv):
    """Lame à section en losange, tranchants biseautés : bandes à arêtes vives, lisses dans la longueur."""
    T = 1 - (1 - np.linspace(0, 1, pas + 1)) ** 1.15
    P = np.array([forme(t) for t in T])
    tg = np.gradient(P, axis=0)
    tg /= np.linalg.norm(tg, axis=1, keepdims=True)
    no = np.stack([tg[:, 1], -tg[:, 0]], 1)
    coupe = ((-1, 0), (-.82, .5), (0, 1), (.82, .5), (1, 0))
    V, F = [], []
    for face in (1, -1):
        for (v0, h0), (v1, h1) in zip(coupe, coupe[1:]):
            q = []
            for v, h in ((v0, h0), (v1, h1)):
                w = np.array([large(t) for t in T])
                e = np.array([epais * min(1, large(t) / LARGE * 1.5) for t in T])
                q.append(np.column_stack([P + no * (v * w)[:, None], face * h * e]))
            a, b = q
            d = np.gradient(a + b, axis=0)
            n = np.cross(b - a + 1e-7 * np.column_stack([no, np.zeros(len(T))]), d) * face
            n[[0, -1]] = n[[1, -2]]
            n /= np.linalg.norm(n, axis=1, keepdims=True)
            if (n[:, 2] * face).mean() < 0:
                n = -n
            k = len(V)
            for p, v in ((a, v0), (b, v1)):
                for i, t in enumerate(T):
                    V.append((*p[i], *n[i], *uv(t, v)))
            m = len(T)
            for i in range(m - 1):
                for tri in ((k + i, k + m + i, k + m + i + 1), (k + i, k + m + i + 1, k + i + 1)):
                    A, B, C = (np.array(V[j][:3]) for j in tri)
                    c = np.cross(B - A, C - A)
                    if np.linalg.norm(c) < 1e-9:
                        continue
                    F.append(tri if c @ n[i] > 0 else tri[::-1])
    return V, F

# Plume-sabre des ailes : dos presque droit, tranchant à trois crans tournés vers la garde. (hauteur, écart) de la garde à la pointe.
DOSSIER = ((0, -.012), (.03, -.040), (.07, -.052), (.16, -.058), (.30, -.058), (.36, -.055), (.47, -.050), (.60, -.042), (.66, -.037), (.76, -.027), (1, 0))
FIL = ((0, .012), (.055, .040), (.005, .150), (.17, .078), (.335, .070), (.285, .150), (.48, .062), (.625, .050), (.585, .112), (.75, .036), (1, 0))

def plume():
    """Facettes vives comme un éclat d'onyx ; la peau n'en montre que la moitié au tranchant (pas de nervure, qui ferait une feuille)."""
    plie = lambda q: np.array([q[1] + .24 * (q[0] ** 2 - .25 * q[0]), q[0], 0])
    V, F = [], []
    for face in (1, -1):
        bandes = []
        for (d, f) in zip(DOSSIER, FIL):
            a, b = plie(d), plie(f)
            m = a * .55 + b * .45 if f[1] < .1 else plie(((d[0] + f[0]) / 2 + .02, .008))
            m[2] = face * .030 * (1 - d[0]) ** .6 * min(1, d[0] / .05 + .25)
            bandes.append(((a, .66), (m, .72), (b, 1.0)))
        for h, k in zip(bandes, bandes[1:]):
            for c in (0, 1):
                for tri in ((h[c], h[c + 1], k[c + 1]), (h[c], k[c + 1], k[c])):
                    A, B, C = (q[0] for q in tri)
                    n = np.cross(B - A, C - A)
                    if np.linalg.norm(n) < 1e-9:
                        continue
                    if n[2] * face < 0:
                        tri, n = tri[::-1], -n
                    n = n / np.linalg.norm(n)
                    F.append((len(V), len(V) + 1, len(V) + 2))
                    V += [(*q, *n, float(np.clip(q[1], .01, .99)), v) for q, v in tri]
    return V, F

def fabriquer():
    os.makedirs(f"{ICI}/objets", exist_ok=True)
    lame = brin(13, lambda t: (COURBE * (t ** 2 - .45 * t), t), lambda t: float(largeur(t)), EPAIS, lambda t, v: (t, (v + 1) / 2))
    json.dump({nom: ecrire(nom, *q) for nom, q in (("Lame", lame), ("Plume", plume()))}, open(f"{ICI}/objets/Eclipse.json", "w"))

def ecrire(nom, V, F):
    """Écrit objets/Eclipse<nom>.mesh, centré, et rend son centre."""
    V = np.array(V, np.float32)
    lo, hi = V[:, :3].min(0), V[:, :3].max(0)
    c = (lo + hi) / 2
    V[:, :3] -= c
    with open(f"{ICI}/objets/Eclipse{nom}.mesh", "wb") as s:
        s.write(b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(V), len(F)))
        s.write(b"".join(struct.pack("<8f4b4B", *v, 0, 0, 0, 127, 255, 255, 255, 255) for v in V) + np.array(F, "<u4").tobytes())
    print(nom, len(F), "triangles, x", LAMES, "=", len(F) * LAMES, "; taille", (hi - lo).round(3), "centre", c.round(4))
    assert len(F) * LAMES < 3700, "trop lourd pour un téléphone"
    return [round(float(q), 4) for q in c]

def doux(x):
    x = min(1, max(0, x))
    return x * x * (3 - 2 * x)

def pose(t):
    """Chaque lame : place de la base, axes (lignes : X, Y, Z de la lame), taille. Les six premières font l'aile droite."""
    o, e = [], t % SURSAUT
    sursaut = doux(e / .16) * (1 - doux((e - .3) / 1.3))  # de temps en temps les ailes s'ouvrent d'un coup
    for i in range(LAMES):
        j, cote = (i, 1) if i < 6 else (LAMES - 1 - i, -1)
        cap, dehors, haut, long, fin = AILE[j]
        bat = math.sin(2 * math.pi * (t / 5 - .07 * j - (.09 if cote < 0 else 0)))  # l'onde part du haut
        a = cote * math.radians(cap + (2 + .8 * j) * bat + (4 + 2 * j) * sursaut)
        y = np.array([math.sin(a), math.cos(a), 0])
        x = cote * np.array([math.cos(a), -math.sin(a), 0])
        z = np.array([0, 0, -1.])
        k = math.radians(20 + 4 * bat - 8 * sursaut)  # couchées vers l'arrière
        y2, z2 = y * math.cos(k) - z * math.sin(k), y * math.sin(k) + z * math.cos(k)
        o.append((DOS + [cote * dehors, haut, .07 * j], np.array([x, y2, z2]), long * (1 if cote > 0 else .92) * np.array([fin, 1, 1])))
    return o, {}

def nuage(t, peau, lueur, serre=70):
    """Points colorés pour l'aperçu : positions, couleurs."""
    from dragon import lire
    V, F = lire(f"{ICI}/objets/EclipsePlume.mesh")
    c = np.array(json.load(open(f"{ICI}/objets/Eclipse.json"))["Plume"])
    R, X, K = np.random.default_rng(1), [], []
    jour = np.array([-.35, .8, -.48]) / np.linalg.norm([-.35, .8, -.48])
    H, L = peau.shape[:2]
    for p, M, e in pose(t)[0]:
        q = V[:, :3] + c
        A, B, C = (q[F[:, i]] * e for i in range(3))
        n = np.maximum(1, np.linalg.norm(np.cross(B - A, C - A), axis=1) / 2 * serre ** 2 * 1.6).astype(int)
        i = np.repeat(np.arange(len(F)), n)
        a, b = R.random(i.size), R.random(i.size)
        g = a + b > 1
        a[g], b[g] = 1 - a[g], 1 - b[g]
        w = np.stack([1 - a - b, a, b], 1)
        mix = lambda col: sum(w[:, [j]] * col[F[i, j]] for j in range(3))
        no, uv = mix(V[:, 3:6]) @ M, mix(V[:, 6:8])
        y, x = (np.clip(uv[:, 1], 0, .999) * H).astype(int), (np.clip(uv[:, 0], 0, .999) * L).astype(int)
        X.append(mix(q) * e @ M + p)
        K.append(np.clip(peau[y, x] * (.42 + .62 * np.clip(no @ jour, 0, 1) + 1.15 * lueur[y, x])[:, None], 0, 1))
    return np.concatenate(X), np.concatenate(K)

def en_fbx():
    """Les deux lames dans objets/Eclipse.fbx, pour les publier (Studio X, Y, Z = Blender -X, Z, Y)."""
    import bpy
    sys.path[:0] = [ICI, os.path.dirname(ICI)]
    import relief
    from dragon import lire
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objets = []
    for nom in ("Lame", "Plume"):
        V, F = lire(f"{ICI}/objets/Eclipse{nom}.mesh")
        me = bpy.data.meshes.new(f"Eclipse{nom}")
        tourne = lambda q: (-float(q[0]), float(q[2]), float(q[1]))
        me.from_pydata([tourne(v) for v in V], [], [tuple(int(i) for i in t) for t in F])
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices([tourne(v[3:6]) for v in V])
        uv = me.uv_layers.new()
        for l in me.loops:  # Blender compte l'image depuis le bas
            uv.data[l.index].uv = (float(V[l.vertex_index][6]), 1 - float(V[l.vertex_index][7]))
        objets.append(bpy.data.objects.new(f"Eclipse{nom}", me))
        bpy.context.scene.collection.objects.link(objets[-1])
    relief.export(objets, f"{ICI}/objets/Eclipse.fbx")

if __name__ == "__main__":
    en_fbx() if "bpy" in sys.modules else fabriquer()
