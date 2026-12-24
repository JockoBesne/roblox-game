# Matériel d'exercice de l'arène libre Inferno (#224) : le soulevé de terre. Le personnage, de dos, attrape à pleines mains
#   l'objet posé devant lui et l'arrache du sol, sans barre ni chaînes (BBCypher, 24/12/2026) ; la lave apparaît dessous.
#   Soixante objets, un par palier (GEARS), dessinés dans entrainement_inferno_objets.py. Sans --preview : écrit
#   entrainement_Inferno.fbx (et l'île du palier 60 seule, _T60), à importer dans Studio, et les
#   données de entrainement_inferno.luau, qui monte les 60 paliers.
# Relancer : blender -b -P blender/entrainement_inferno.py -- --preview dossier vue      (vues : voir preview())
# Repère : z vers le haut, face visible vers -Y (la caméra du jeu, derrière le joueur) ; charge posée sur z = 0, environ 2 de large.
# L'arène est sombre (basalte, ciel rouge) : chaque charge garde une teinte moyenne, des arêtes claires et une lumière.
import math
import os
import random
import re
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import entrainement_gladiator as g  # noqa: E402
import entrainement_inferno_objets as x  # noqa: E402
import entrainement_neon as n  # noqa: E402
import objets as o  # noqa: E402
import relief  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from entrainement_inferno_objets import ILE, size  # noqa: E402

MAX_TRIS = 4000  # une seule charge à l'écran
ISLAND_TRIS = 14000  # l'Enfer entier : une île de 150 studs avec trois vrais objets dessus ; 10 000 au plus après lighten()
body = n.body
V = Vector


# --- Paliers ---------------------------------------------------------------------------------------------------------
# Un objet par palier : nom, dessin, tour vers la caméra, prise des mains à l'échelle du dessin (hauteur du dessous à empoigner,
# puis (écart, profondeur) quand ce n'est pas simplement le bord de devant), et couleurs dans l'ordre de PARTS :
# matière principale, métal ou dorures, ombre, étoffe ou toits, lave ou lumière, bois.
PARTS = ("Main", "Trim", "Dark", "Cloth", "Lit", "Wood")
GEARS = [
    ("CHAUDRON DE SORCIÈRE", x.chaudron, 0, 0.1, (0.5, -0.54), "6A4A86 C9A8E6 33214A - 8CFF3A"),  # par les deux pieds de devant
    ("BOULE DE CRISTAL", x.boule, 0, 0, None, "7A3B2A E6B450 7A2AE0 8E1F6A D79AFF"),
    ("GRIMOIRE INTERDIT", x.grimoire, 0, 0, None, "8E1F2A E6B450 4A3440 E8DCC0 FF5A1E"),
    ("ENCLUME DU DIABLE", x.enclume, 0, 0, None, "6E7488 C3CAD4 3E3A46 8E1F2A FFB03A 8A5A3A"),
    ("ŒUF DE DRAGON", x.oeuf, 0, 0, None, "8E1F2A FFB04A 4A3A40 C4302A FFD23A"),
    ("GRAMOPHONE HANTÉ", x.gramophone, 0, 0, None, "7A3B2A E8B43C 2E2430 B0702A 7CFFB2"),
    ("SABLIER DU DESTIN", x.sablier, 0, 0, None, "4A3A8E E8C873 2E2658 - FF7A1E"),
    ("BARBECUE DU DIABLE", x.barbecue, 0, 0, None, "C4201F C9CED8 3A3440 B5532E FF8A1E 9A6A40"),
    ("ÉPÉE MAUDITE", x.epee, 0, 0, None, "6A3AA0 D3DAE8 5A4E62 2E2040 D05AFF"),
    ("CERCUEIL DU COMTE", x.cercueil, 0, 0.12, None, "7A3B2A E6B450 - B3182A FFB23A"),
    ("CANON À LAVE", x.canon, 0, 0, None, "5A6070 D9A24A 3A3640 - FF6A1E 9A5234"),
    ("BALANCE DES ÂMES", x.balance, 0, 0, None, "9A7A3E F0C860 4A3440 8E1F2A 5AE0FF"),
    ("MIROIR MAUDIT", x.miroir, 0, 0, None, "3E2A6E E6B450 2A1E40 8E1F2A 7CE0FF"),
    ("CAGE AUX ÂMES", x.cage, 0, 0, None, "4E5A66 A9B4C2 2E343E B98A45 7CFFB2"),
    ("PLANTE CARNIVORE", x.plante, 0, 0, None, "4E9A3A B02A6A 5A3A2A D8407A D0FF4A"),
    ("TRÔNE DES ENFERS", x.trone, 0, 0, None, "5A4658 E8B43C 3A2E3A B3182A FF7A1E"),
    ("CRÂNE DE DRAGON", x.crane, 0, 0, None, "E8DCC0 8A6A4A 4A3A40 - FF5A1E"),
    ("MOTO D'ENFER", x.moto, 0, 0.02, None, "C4201F D3D8E0 33303A 6A3A2A FF8A1E"),
    ("CLOCHE MAUDITE", x.cloche, 0, -0.005, None, "E8B43C FFE9A0 7A3A32 A3203A FF5A1E"),
    ("LIT DU VAMPIRE", x.lit, 0, 0, None, "5E3040 E6B450 3A1E2A B3182A FFC45A"),
    ("FORGE INFERNALE", x.forge, 0, 0, None, "8A7A84 B9A25A 3E343C 8E4A2A FF7A1E 8A5A3A"),
    ("SCORPION DE FEU", x.scorpion, 0, 0, None, "8E2A20 E0A04A 3E2A2A - FF9A1E"),
    ("FONTAINE DE LAVE", x.fontaine, 0, 0, None, "A89AA6 E6B450 5E4E5C - FF6A1E"),
    ("NICHE DE CERBÈRE", x.niche, 0, 0, None, "8A3A2E C9CED8 3E3238 5A4A8A FF7A1E B0784A"),
    ("BARQUE DU PASSEUR", x.barque, 0, 0, None, "4E6A78 B8C8D0 2E3A44 7A5A8A 5AE8D0 8A7A5E"),
    ("ARAIGNÉE GÉANTE", x.araignee, 0, 0, None, "5A3A7A B48AE0 2E2040 - FF3A2E"),
    ("CORBILLARD", x.corbillard, 0, 0, None, "5A4658 C3CAD4 2E2430 8A7AA0 FFC45A"),
    ("GRAND ORGUE", x.orgue, 0, -0.06, None, "7A4030 E6B450 2E1814 B01E32 FF9A2E"),
    ("LABO DU SAVANT FOU", x.labo, 0, 0, None, "6E8088 D9A24A 3A444C 5E8A5A 5AF0FF"),
    ("MAIN DU DIABLE", x.main, 0, 0, None, "B02A24 2E2028 5A2A2A E6B450 FF9A1E"),
    ("CHAMPIGNONS VÉNÉNEUX", x.champignons, 0, 0, None, "8A3AB0 F0C8FF 4A3A5A E0D0E8 8CFF5A"),
    ("MONSTER TRUCK", x.truck, 0, 0, None, "D0301E D3D8E0 33303A E8B43C FFB03A"),
    ("MAUSOLÉE", x.mausolee, 0, 0, None, "A8A4B0 C9A24A 5A5462 4E7A6A 7CFFB2"),
    ("ARBRE MAUDIT", x.arbre, 0, 0, None, "6E5A66 A88A9A 3E3040 7A3AA0 FFB23A"),
    ("CARROUSEL HANTÉ", x.carrousel, 0, 0, None, "E8DCC8 E6B450 5A3A6A 7A2A9A FFD25A"),
    ("TRAIN INFERNAL", x.locomotive, -9, -0.1, None, "8E1F24 E0AC45 3B343C C7432E FF8A1E"),  # par la voie arrachée avec lui
    ("KRAKEN DES LAVES", x.kraken, 0, 0, None, "7A2A5A F0A0B0 3E1E34 D8C8B0 FF7A1E 8A5A3A"),
    ("MOULIN HANTÉ", x.moulin, 0, 0, None, "8A6A66 D9A24A 4A2E2A B3302A FF7A1E 9A5234"),
    ("CIMETIÈRE", x.cimetiere, 0, 0, None, "9AA0AE 6A7080 4A4438 5A4A6A 8CFF8A"),
    ("FOREUSE DES ABYSSES", x.foreuse, 0, 0, None, "E0922A B4BCC8 3A3840 8A3A2A FF6A1E"),
    ("CERCLE DES SORCIÈRES", x.cercle, 0, 0, None, "8E94A2 5E8A6A 4A4A56 6A3AA0 C45AFF"),
    ("PHARE DES NAUFRAGÉS", x.phare, 0, 0, None, "E8DCD0 B3202A 4A424E C4302A FFA02E 8A6A4A"),
    ("CHAPITEAU MAUDIT", x.chapiteau, 0, 0, None, "B3182A E6B450 3A2430 F0E0C8 FFC45A"),
    ("BATEAU FANTÔME", x.bateau, 0, 0, None, "5A7A78 C9B070 2E4044 B8D8CC 7CFFD0 7A6A5A"),
    ("VER DES LAVES", x.ver, 0, 0, None, "B5673A F0B07A 5A2E2A 7A2A2A FF7A1E"),
    ("MANOIR HANTÉ", x.manoir, 0, 0, None, "8A86A0 D8D4E4 4A4458 5A3A8E FFD25A 6A5A5E"),
    ("PONT DU DIABLE", x.pont, 0, 0, None, "9A8A8E E6B450 5A4A50 8E1F2A FF7A1E"),
    ("PAGODE DES ONIS", x.pagode, 0, 0, None, "C4302A E8B43C 4A2A2E 3E5A6E FFB23A F0E0C8"),
    ("TOUR DE L'HORLOGE", x.horloge, 0, 0, None, "A08068 E8B43C 4A3A40 3E6A6A FFE08A"),
    ("PORTE DES ENFERS", x.porte, 0, -0.2, None, "8A6A78 E6B450 4A3A42 A81E2A FF7418"),  # par la dernière marche
    ("DIRIGEABLE FANTÔME", x.dirigeable, 0, 0, None, "6A3A8E E6B450 33283E A3203A FFB23A"),
    ("GRANDE ROUE INFERNALE", x.roue, 0, 0, None, "D04A2A E8C060 4A3440 7A3AA0 FFC83A"),
    ("USINE À LAVE", x.usine, 0, 0, None, "8E5A48 B9BCC8 3E3A44 6A7A84 FF6A1E"),
    ("TOUR DU NÉCROMANCIEN", x.necromancien, 0, 0, None, "6E6A92 C9B8E8 383250 5A2E9E B45AFF"),
    ("DRAGON D'OS", x.dragon, 0, 0, None, "EADFC6 F0B83C 5A4650 8E2A2A FF5A1E"),
    ("CATHÉDRALE MAUDITE", x.cathedrale, 22, -0.32, None, "9A8894 E6B450 54424C 5E4A78 FF9A2E"),
    ("MINE DES DAMNÉS", x.mine, 0, 0, None, "82686A B9BCC8 4E4248 7A4AB0 FFA02E 9A6A40"),
    ("CHÂTEAU DU VAMPIRE", x.chateau, 0, 0, None, "8E7F9C E6B450 54424C A3203A FFB23A"),
    ("VOLCAN", x.volcan, 0, 0, None, "7A5E5E E0523A 4A3C44 2E2226 FF7418"),
    ("L'ENFER ENTIER", x.enfer, 0, 0, None, "7A5A5E E6B450 4A3840 A3203A FF7A1E"),
]
EXTRA = {"Bone": "F3E6CC", "Rock": "5E4850", "Wall": "A08C9A", "Wood": "8A6A4A", "Roof": "5E4A78"}  # os et ivoire partout pareils ; roche et murs de l'Enfer entier
n.FINISH.update({**{c: (0, 0.85, False) for c in ("Bone", "Wood", "Rock", "Wall", "Roof")}, "Hot": (0, 0.5, True)})
EDGE = (0.3, 2.05)  # hauteur du bord empoigné, accroupi puis debout (personnage de taille 1)


def tint(tier: int, color: str) -> str:
    looks = GEARS[tier][5].split()
    return looks[PARTS.index(color)] if color in PARTS[:len(looks)] else EXTRA.get(color, "-")


def build(only=None):
    """{palier : (objets, coin bas, coin haut)}, tournés vers la caméra. En aperçu, seulement les paliers demandés."""
    built, heavy = {}, []
    for i, (name, draw, turn, *_) in enumerate(GEARS):
        if only is not None and i not in only:
            continue
        parts = {}
        draw(lambda color, flat=False: parts.setdefault((color, flat), bmesh.new()))
        objs = [g.finish(f"Inferno_Gear{i:02d}", c, parts.get((c, False)) or bmesh.new(), parts.get((c, True))) for c in sorted({c for c, _ in parts})]
        for x in objs:
            x.data.transform(o.rot("Z", turn))
        co = [v.co for x in objs for v in x.data.vertices]
        low, high = (V([f(v[k] for v in co) for k in range(3)]) for f in (min, max))
        load = sum(map(relief.tris, objs))
        built[i] = (objs, low, high)
        for c, _ in parts:
            assert tint(i, c) != "-", f"{name} : il manque la couleur {c}"
        s, at, _ = place(built, i)
        assert at.z + low.z * s > -0.05, f"palier {i + 1} : soulevé, {name} reste enfoncé de {-(at.z + low.z * s):.1f} studs"
        assert clear(built, i), f"palier {i + 1} : {name} touche le muret ou les gradins"
        detail = ", ".join(f"{x.name[14:]} {relief.tris(x)}" for x in objs)
        print(f"{i + 1:2d} {name:22s} {load} triangles ({detail}), {high.x - low.x:.2f} x {high.y - low.y:.2f} x {high.z - low.z:.2f}")
        heavy += [f"{name} : {load} triangles"] * (load > (MAX_TRIS if i < 59 else ISLAND_TRIS))
    assert not heavy or "--preview" in sys.argv, f"{MAX_TRIS} au plus ({ISLAND_TRIS} pour le dernier) : {heavy}"
    if heavy:
        print("TROP LOURD :", heavy)
    return built


def clear(built, tier: int) -> bool:
    """Rien ne touche le muret (à 61 studs, haut de 12) ni les gradins (jusqu'à 36 de haut, 91 du centre) une fois soulevé."""
    s, at, _ = place(built, tier, 0.0 if tier == 59 else 1.0)  # le dernier dépasse des gradins : il les évite aussi posé
    for x in built[tier][0]:
        for v in x.data.vertices:
            q = at + v.co * s
            r = math.hypot(q.x, q.y)
            if r > 60 and q.z < min(36, 13 + 0.8 * (r - 61)):
                print(f"palier {tier + 1} : {x.name} à {r:.0f} studs du centre et {q.z:.1f} de haut")
                return False
    return True


# --- Aperçu ----------------------------------------------------------------------------------------------------------
def show(built, tier: int, m):
    for x in built[tier][0]:
        color = x.name[len("Inferno_Gear00"):]
        g.copy(x, m, color, tint(tier, color))


def nearest(objs, cx: float, half: float, top: float) -> float:
    """Le plus près du joueur (y le plus bas) devant lui : bande large de 2 half, sous la hauteur top (au-dessus de sa tête, ça peut dépasser)."""
    best = math.inf
    for obj in objs:
        co = [v.co for v in obj.data.vertices]
        for a, b in ([co[i] for i in edge.vertices] for edge in obj.data.edges):
            if min(a.y, b.y) < best and min(a.z, b.z) < top:
                best = min([best] + [q.y for q in (a.lerp(b, t / 8) for t in range(9)) if abs(q.x - cx) <= half and q.z <= top])
    return best


def place(built, tier: int, up: float = 1.0):
    """(échelle, décalage) de l'objet et place de la main droite ; up : 0 accroupi, 1 debout."""
    k = body(tier)
    objs, low, high = built[tier]
    # le dernier garde les tailles du dessin : son volcan est celui du palier 59 (BBCypher, 24/12/2026)
    s = ILE if tier == 59 else size(tier) / max(high - low)
    under, hold = GEARS[tier][3:5]
    cx = 0 if tier == 59 else (low.x + high.x) / 2  # la proue de l'île est au milieu du dessin
    near = nearest(objs, cx, 1.7 * k / s, under + 4.5 * k / s)
    edge = (EDGE[0] + (EDGE[1] - EDGE[0]) * up) * k
    at = V((-cx * s, 0.68 * k - near * s, edge - under * s))
    hand = V((hold[0] * s, hold[1] * s + at.y, edge)) if hold else V((1.25 * k, 0.95 * k, edge - 0.12 * k))
    return s, at, hand


def pose(built, tier: int, m=o.I, up: float = 1.0):
    """Le palier monté : l'objet et le personnage vu de dos, mains dessous. Renvoie (largeur, haut)."""
    k = body(tier)
    _, low, high = built[tier]
    s, at, hand = place(built, tier, up)
    show(built, tier, m @ o.T(at) @ Matrix.Scale(s, 4))
    bm = bmesh.new()
    hip = V((0, -0.75 * (1 - up), 1.25 + 0.75 * up)) * k
    neck = V((0, -0.75 + 0.95 * 1, 1.25 + 1.75)) * k if up < 1 else V((0, 0, 4)) * k
    o.feather(bm, hip, neck, 2 * k, 1 * k, (1, 0, 0))
    lean = (neck - hip).normalized()
    head = neck + (lean + V((0, 0, 1))).normalized() * 0.64 * k
    o.box(bm, head, (1.2 * k, 1.2 * k, 1.2 * k))
    for e in (-1, 1):
        foot = V((e * 0.55, 0, 0)) * k
        top = hip + V((e * 0.52 * k, 0, 0))
        knee = V((e * 0.8, 0.35, 1.45)) * k if up < 1 else (foot + top) / 2
        o.feather(bm, top, knee, 0.92 * k, 0.95 * k, (1, 0, 0))
        o.feather(bm, knee, foot, 0.88 * k, 0.9 * k, (1, 0, 0))
        shoulder = neck + V((e * 1.42 * k, 0, 0)) - lean * 0.35 * k
        o.feather(bm, shoulder, V((e * hand.x, hand.y, hand.z)), 0.76 * k, 0.76 * k, (1, 0, 0))
    n.solid("joueur", bm, "C2C6D0", m)
    return (high.x - low.x) * s, at.z + high.z * s


def studio(width: int, height: int):
    """Lumière de l'Inferno : ciel rouge sombre, lune froide derrière la caméra, lueur de lave par-dessous."""
    scene = n.studio(width, height)
    bg = scene.world.node_tree.nodes["Background"].inputs
    bg[0].default_value, bg[1].default_value = (0.2, 0.065, 0.045, 1), 1.0
    for x in [x for x in scene.objects if x.type == "LIGHT"]:
        bpy.data.objects.remove(x)
    for angle, energy, color in (((48, 0, -34), 3.4, (1, 0.88, 0.8)), ((62, 0, 55), 1.3, (1, 0.62, 0.42)), ((160, 0, 0), 0.9, (1, 0.35, 0.12))):
        sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
        sun.data.energy, sun.data.color, sun.rotation_euler = energy, color, [math.radians(a) for a in angle]
        scene.collection.objects.link(sun)


def label(s: str, at, size_: float):
    bm = bmesh.new()
    o.text(bm, s, at, size_, 0.01)
    n.solid("nom", bm, "FFE3C0")


def view_60(built, path: str, first: int = 0, last: int = 60, cols: int = 10):
    """Les paliers first à last, chacun cadré comme si la caméra reculait, avec son nom."""
    cell, tall = 10.0, 11.4
    rows = math.ceil((last - first) / cols)
    back = V((-0.3, -1, 0.34)).normalized()
    right = V((0, 0, 1)).cross(back).normalized()
    up = back.cross(right)
    face = Matrix((right, -back, up)).transposed().to_4x4()
    for tier in range(first, last):
        j = tier - first
        cell_at = o.T(right * (j % cols) * cell - up * (j // cols) * tall - back * 90 * (j // cols))
        s, at, _ = place(built, tier)
        span = [at + v.co * s for x in built[tier][0] for v in x.data.vertices] + [V((0, 0, 0)), V((0, 0, 5.4 * body(tier)))]
        us, vs = [q.dot(right) for q in span], [q.dot(up) for q in span]
        fit = min(9.4 / (max(us) - min(us)), 9.4 / (max(vs) - min(vs)))
        pose(built, tier, cell_at @ o.T(-right * (max(us) + min(us)) / 2 * fit - up * min(vs) * fit) @ Matrix.Scale(fit, 4))
        name = bmesh.new()
        o.text(name, f"{tier + 1}. {GEARS[tier][0]}", (0, 0, -0.85), 0.66, 0.01)
        n.solid("nom", name, "FFE3C0", cell_at @ o.T(back * 25) @ face)
    studio(2400, round(2400 * (rows * tall) / (cols * cell)))
    mid = right * cell * (cols - 1) / 2 + up * (4.4 - tall * (rows - 1) / 2)
    n.shot(path, mid + back * 400, mid, ortho=cell * cols)


def view_echelle(built, path: str):
    """Un palier sur cinq et les trois derniers, à la même échelle."""
    at = 0.0
    for i in [*range(0, 57, 7), 57, 58, 59]:
        _, low, high = built[i]
        half = max((high.x - low.x) * place(built, i)[0] / 2, 3.2)
        at += half + 1.2
        pose(built, i, o.T((at, 0, 0)))
        at += half + 1.2
    studio(2400, 900)
    n.shot(path, (at / 2, -500, 156), (at / 2, 0, 60), ortho=at + 3)


def view_formes(built, path: str):
    """Les objets demandés, de près et sans personnage, vus sous l'angle du jeu."""
    cols = min(4, len(built))
    for j, (i, (_, low, high)) in enumerate(built.items()):
        s = 2.6 / max(high - low)
        at = V(((j % cols) * 3, 0, -(j // cols) * 3.1))
        show(built, i, o.T(at) @ Matrix.Scale(s, 4) @ o.rot("Z", -14) @ o.T(-(low + high) / 2))
    rows = math.ceil(len(built) / cols)
    studio(600 * cols, 620 * rows)
    mid = V((1.5 * (cols - 1), 0, -1.55 * (rows - 1)))
    n.shot(path, mid + V((0, -50, 15)), mid, ortho=3 * max(cols, rows * 620 / 600 if rows > cols else 0))


def pose_high(built, tier: int) -> float:
    s, at, _ = place(built, tier)
    return at.z + built[tier][2].z * s


def view_jeu(built, path: str, tier: int, up: float = 1.0, close: bool = False):
    """Comme en jeu : caméra dans le dos du joueur, dalles de basalte, lave sous l'objet, muret à 61 studs, ciel rouge."""
    wide, high = pose(built, tier, up=up)
    rng = random.Random(4)
    _, low, top = built[tier]
    s, at, _ = place(built, tier)
    front, deep = at.y + low.y * s, (top.y - low.y) * s
    ground, mur, ember, rows, cracks = (bmesh.new() for _ in range(5))
    o.lathe(ground, [(-0.02, 0), (-0.02, 61), (-0.6, 61), (-0.6, 0)], segs=64)
    for a, r in [(rng.uniform(0, 360), rng.uniform(12, 50)) for _ in range(16)]:  # fissures du sol
        d = V((math.cos(math.radians(a)), math.sin(math.radians(a))))
        t = V((-d.y, d.x))
        o.crack(cracks, [d * (r + 3 * j) + t * rng.uniform(-1.6, 1.6) for j in range(5)], 0.7, 0.1, 0.01)
    hole = [(rng.uniform(0.9, 1.12) * wide * 0.52 * math.cos(2 * math.pi * j / 22), front + deep / 2 + rng.uniform(0.9, 1.12) * (deep * 0.53) * math.sin(2 * math.pi * j / 22))
            for j in range(22)]
    hole = [V(q) * min(1, 57 / V(q).length) for q in hole]  # la lave reste dans l'arène
    cracks.faces.new([cracks.verts.new((x, y, 0.02)) for x, y in hole])
    n.ring(mur, 0, 12, 61, 63, 48)
    n.ring(ember, 12, 12.5, 60.9, 63.1, 48)
    for j in range(6):
        n.ring(rows, 12 + 4 * j, 14.6 + 4 * j, 64 + 4.4 * j, 69 + 4.4 * j, 48)
    for bm, hexa in ((ground, "4A3E3E"), (mur, "2A2230"), (rows, "3A2A2C")):
        n.solid("decor", bm, hexa)
    for bm in (cracks, ember):
        obj = relief.finish("lave", bm, 0)
        obj.data.materials.append(n.material("Hot", "FF5A14"))
    glow = bpy.data.objects.new("lueur", bpy.data.lights.new("lueur", "AREA"))
    glow.data.energy, glow.data.color, glow.data.size = 60 * wide * wide, (1, 0.35, 0.08), wide * 0.7
    glow.location, glow.rotation_euler = (0, front + deep / 2, 0.1), (math.pi, 0, 0)
    bpy.context.scene.collection.objects.link(glow)
    high = pose_high(built, tier)  # même cadrage, accroupi ou debout
    far = max(13, 1.3 * max(wide * 0.75, high))
    studio(1400, 788)
    if tier == 59:  # champ de vision normal de Roblox (70 degrés), caméra reculée jusqu'au muret
        n.shot(path, (-11, -58, 42), (0, 60, 33), 14.6)
    else:
        n.shot(path, (-far * 0.3, -far, high * 0.5 + far * 0.3), (0, front * 0.6, high * 0.46), 27)
    if close:
        n.shot(path, V((-10.5, -5.5, 4.2)) * body(tier), V((0, 0.9, 2.5)) * body(tier), 32)


def preview(built, folder: str, view: str):
    """view : 60, f1 à f6 (dix paliers en grand), echelle, formes_<palier>_<palier>... (les objets seuls), jeu<palier> (debout), bas<palier> (accroupi), prise<palier> (les mains, de près)."""
    path = os.path.join(folder, f"inferno_{view}.png")
    if view[0] == "f" and view[1:].isdigit():
        view_60(built, path, 10 * int(view[1:]) - 10, 10 * int(view[1:]), 5)
    elif view.startswith("jeu"):
        view_jeu(built, path, int(view[3:]) - 1)
    elif view.startswith("bas"):
        view_jeu(built, path, int(view[3:]) - 1, 0.0)
    elif view.startswith("prise"):
        view_jeu(built, path, int(view[5:]) - 1, close=True)
    elif view.startswith("formes"):
        view_formes(built, path)
    else:
        {"60": view_60, "echelle": view_echelle}[view](built, path)


def lighten(built):
    """Enlève de l'Enfer entier les faces qu'aucune caméra tournant autour du joueur ne peut voir (BBCypher, 24/12/2026).
    À faire en dernier, sur l'export seulement : vue de derrière ou de très loin, l'île est donc creuse."""
    objs = built[59][0]
    s, at, hand = place(built, 59)
    head = V((0, 0, 5.4 * body(59)))
    cams = []
    for turn in range(0, 360, 10):
        d = V((math.sin(math.radians(turn)), -math.cos(math.radians(turn)), 0))
        for tilt in (2, 10, 20, 35, 50, 70):
            cams += [head + (d * math.cos(math.radians(tilt)) + V((0, 0, math.sin(math.radians(tilt))))) * far for far in (45, 60, 78)]
        cams += [V((0, 0, 0.4)) + d * far for far in (3, 8, 14, 24, 40)]  # caméra au ras du sol, qui regarde vers le haut
    views = []
    for up in (0.0, 1.0):  # l'objet posé, puis soulevé
        place_ = place(built, 59, up)[1]
        for c in cams:
            look = (head - c).normalized()
            right = look.cross(V((0, 0, 1))).normalized()
            views.append(((c - place_) / s, look, right, right.cross(look)))
    tall = 1.25 * math.tan(math.radians(35))  # champ de 70°, téléphone allongé, avec un quart de marge
    wide = tall * 19.5 / 9
    verts, tris, owner = [], [], []
    for k, x in enumerate(objs):
        x.data.calc_loop_triangles()
        base = len(verts)
        verts += [v.co.copy() for v in x.data.vertices]
        for t in x.data.loop_triangles:
            tris.append([base + i for i in t.vertices])
            owner.append((k, t.polygon_index))
    tree = BVHTree.FromPolygons(verts, tris)
    seen = set()
    for i, t in enumerate(tris):
        if owner[i] in seen:
            continue
        a, b, c = (verts[j] for j in t)
        up_ = (b - a).cross(c - a)
        if up_.length < 1e-12:
            continue
        cuts = min(6, max(1, round(max((b - a).length, (c - b).length, (a - c).length) * s / 2.5)))  # un point de contrôle tous les 2,5 studs
        points = [a + (b - a) * u + (c - a) * w for u, w in ((1 / 3, 1 / 3), (0.04, 0.04), (0.92, 0.04), (0.04, 0.92), (0.48, 0.48), (0.04, 0.48), (0.48, 0.04))]
        points += [a + (b - a) * (p + 1 / 3) / cuts + (c - a) * (q + 1 / 3) / cuts for p in range(cuts) for q in range(cuts - p)] if cuts > 1 else []
        for cam, look, right, high in views:
            if (cam - a).dot(up_) <= 0:
                continue
            if up_.length * s * s > 24:  # grande face du terrain : gardée même si un seul bout dépasse, elle ne pèse rien
                seen.add(owner[i])
                break
            for q in points:
                ray = q - cam
                deep = ray.dot(look)
                if deep <= 0 or abs(ray.dot(right)) > deep * wide or abs(ray.dot(high)) > deep * tall:
                    continue
                hit = tree.ray_cast(cam, ray.normalized(), ray.length * 1.01)
                if hit[2] == i or hit[3] is not None and ray.length - hit[3] < 0.05 / s:
                    seen.add(owner[i])
                    break
            if owner[i] in seen:
                break
    before = sum(map(relief.tris, objs))
    for k, x in enumerate(objs):
        faces = x.data.polygons
        kept = [(k, f.index) in seen for f in faces]
        normals = [tuple(q.vector) for f, keep in zip(faces, kept) if keep for q in x.data.corner_normals[f.loop_start:f.loop_start + f.loop_total]]
        bm = bmesh.new()
        bm.from_mesh(x.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f, keep in zip(bm.faces, kept) if not keep], context="FACES")
        bm.to_mesh(x.data)
        bm.free()
        x.data.normals_split_custom_set(normals)  # le lissage d'avant : la coupe ne se voit pas dans l'ombrage
    co = [v.co for x in objs for v in x.data.vertices]
    built[59] = (objs, *(V([f(v[k] for v in co) for k in range(3)]) for f in (min, max)))
    now = place(built, 59)
    assert all((q - r).length < 1e-4 for q, r in zip((at, hand), now[1:])), "l'île a bougé sous les mains"
    after = sum(map(relief.tris, objs))
    assert after <= 10000, f"{GEARS[59][0]} : {after} triangles"
    print(f"{GEARS[59][0]} : {before} triangles, {after} sans les faces jamais vues")


def montage(built):
    """Écrit les données du script de montage (repère Roblox du contrat : x = X, y = Z, z = -Y d'ici)."""
    lines = ["-- stylua: ignore start", "local PARTS: { [string]: { number } } = {"]
    tiers = ["local TIERS: { [number]: { any } } = {"]
    for i, (objs, *_) in built.items():
        for x in objs:
            co = [v.co for v in x.data.vertices]
            a, b = (V([f(v[k] for v in co) for k in range(3)]) for f in (min, max))
            size_, mid = b - a, (a + b) / 2
            nums = ", ".join(f"{v:.4f}" for v in (size_.x, size_.z, size_.y, mid.x, mid.z, -mid.y))
            lines.append(f"\t{x.name} = {{ {nums} }},")
        s, at, hand = place(built, i)
        paint = ", ".join(f'{c} = "{tint(i, c)}{"*" if n.FINISH[c][2] else ""}"' for c in (x.name[len("Inferno_Gear00"):] for x in objs))
        nums = ", ".join(f"{v:.4f}" for v in (s, at.x, at.z - hand.z, hand.y - at.y, body(i), hand.z, hand.y, hand.x))
        tiers.append(f'\t[{i}] = {{ {nums}, {{ {paint} }}, "{GEARS[i][0]}" }},')
    lines += ["}", *tiers, "}", "-- stylua: ignore end"]
    path = os.path.join(HERE, "entrainement_inferno.luau")
    text = open(path, encoding="utf-8").read()
    head, tail = text.index("-- <données>\n") + len("-- <données>\n"), text.index("-- </données>")
    open(path, "w", encoding="utf-8", newline="\n").write(text[:head] + "\n".join(lines) + "\n" + text[tail:])


def export(built):
    """Un objet tous les 4 studs sur X dans le fichier : le script de pose en déduit si l'import a tout retourné."""
    objs = []
    for i, (group, *_) in built.items():
        for x in group:
            x.hide_render = False
            x.location = (4 * i, 0, 0)
            objs.append(x)
    relief.export(objs, os.path.join(HERE, "entrainement_Inferno.fbx"))
    relief.export(built[59][0], os.path.join(HERE, "entrainement_Inferno_T60.fbx"))  # l'île seule, pour la réimporter sans le reste


if __name__ == "__main__":
    assert len(GEARS) == 60 and len({row[1] for row in GEARS}) == 60, "il faut 60 objets différents"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if "--preview" in sys.argv:
        folder, view = sys.argv[sys.argv.index("--preview") + 1:][:2]
        asked = [int(k) for k in re.findall(r"\d+", view)]
        needed = None if view in ("60", "echelle") else range(10 * asked[0] - 10, 10 * asked[0]) if re.fullmatch(r"f\d", view) else [k - 1 for k in asked]
        preview(build(needed), folder, view)
    else:
        built = build()
        lighten(built)
        montage(built)
        export(built)
