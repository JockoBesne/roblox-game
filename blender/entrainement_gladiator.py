# Matériel d'exercice de l'arène libre Gladiateur (#224) : les tractions lestées, 60 paliers (T0 à T59). Le personnage, de
#   dos, se hisse à une barre et soulève une charge pendue à sa ceinture par des chaînes. Soixante objets tous différents,
#   de l'amphore à Rome entière (GEARS), dessinés dans entrainement_gladiator_objets.py ; la taille monte à chaque palier (rise()).
# Génère blender/entrainement_Gladiator.fbx : chaque charge par couleur, Gladiator_Gear<nn><Couleur> (à l'échelle du dessin,
# environ 2 de large), ses chaînes, Gladiator_Gear<nn>Chain, et ce qui tient au joueur, en studs, pieds à z = 0 :
# Gladiator_BeltChain (ceinture), _BarChain (barre), _SkyChain (dix studs de chaîne vers le haut), _PostsMain (portique) ; et les
# données de blender/entrainement_gladiator.luau, qui monte les 60 paliers dans Studio.
# Relancer : blender -b -P blender/entrainement_gladiator.py       (aperçu : -- --preview dossier vue, voir preview())
# Repère : z vers le haut, face visible vers -Y : la caméra du jeu, donc le dos du joueur. place() donne l'échelle et la
# hauteur des pieds : bras tendus, la charge touche tout juste le sol.
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import entrainement_gladiator_objets as x  # noqa: E402
import entrainement_neon as n  # noqa: E402
import objets as o  # noqa: E402
import relief  # noqa: E402
from entrainement_gladiator_objets import arch, beam, chain, column, corners, flame, panel, revolve, round_hooks  # noqa: E402, F401 (servent aussi à l'Inferno)

MAX_TRIS = 4000  # une seule charge à l'écran, comme les pierres de Forest
n.FINISH.update({"Main": (0, 0.7, False), "Trim": (1, 0.35, False), "Dark": (0, 0.8, False), "Cloth": (0, 0.7, False), "Lit": (0, 0.5, True),
                 "Leaf": (0, 0.8, False), "Tree": (0, 0.8, False), "Water": (0, 0.3, False), "Wood": (0, 0.8, False), "Stone": (0, 0.8, False),
                 "Steel": (1, 0.35, False), "Cream": (0, 0.8, False)})


def pair(a: float, z: float, y: float = 0.0):
    return [(-a, y, z), (a, y, z)]


# Nom, dessin, tour vers la caméra, points d'accroche des chaînes, hauteur de l'anneau où elles se rejoignent, puis les couleurs : Main,
# Trim, Dark, Cloth, Lit (« - » : inutile). En principe : matière principale, ferrures ou dorures, bois ou ombre, étoffe ou décor peint, lumière.
PARTS = ("Main", "Trim", "Dark", "Cloth", "Lit")
GEARS = [
    ("AMPHORE", x.amphore, 0, pair(0.33, 1.0), 1.62, "C2623A 8C3F24 2A1C18 E8B883 -"),
    ("LYRE DE NÉRON", x.lyre, 14, pair(0.6, 1.72), 2.4, "D9962E F2C75A 5B3A22 F2E4C4 -"),
    ("BOUCLIER ET GLAIVES", x.bouclier, 0, pair(0.6, 1.62, -0.06), 2.45, "B3231F E2AE3C 3A2415 F2E4C4 -"),
    ("CASQUE DE GLADIATEUR", x.casque, 52, pair(0.7, -0.07), 1.75, "B98A45 F0CB6A 1D1714 B3231F -"),
    ("TONNEAU D'HUILE D'OLIVE", x.tonneau, 24, corners(0.5, 0.42, 1.45), 2.6, "A0673A 6E747E 5B3A22 F2B705 -"),
    ("CUIRASSE DE CENTURION", x.cuirasse, 16, pair(0.52, 1.62), 2.5, "D3A24A F2D37A 6E3A22 B3231F -"),
    ("MOULIN À GRAIN", x.meule, 20, pair(0.82, 1.82), 2.6, "8E8A92 E2B24A 3A3640 F6EEDC -"),
    ("COR DE GUERRE", x.cornu, 14, pair(0.52, 1.6), 2.6, "C98A3A F2CB6A 5B3A22 8E1F1A -"),
    ("COFFRE AU BUTIN", x.coffre, 20, pair(0.88, 0.54), 2.1, "7A4E2C C98B4A 3A2415 A3201C E5533A"),
    ("ANCRE DE GALÈRE", x.ancre, 16, pair(0.5, 1.68), 2.75, "5E6672 A5ABB5 6E4A2C D9B77E FF8A4A"),
    ("TRÉPIED DE L'ORACLE", x.trepied, 0, round_hooks((30, 150, 270), 0.86, 0.86, 1.72), 3.1, "4E8A72 E2AE3C 3A2A28 C4201F FF9A2E"),
    ("MANNEQUIN D'ENTRAÎNEMENT", x.mannequin, 12, pair(0.62, 1.58), 2.95, "E0B85A 8E959F 5B3A22 B3231F -"),
    ("TRÔNE DE CÉSAR", x.trone, 24, corners(0.58, 0.4, 1.3), 2.75, "F0E6D2 E2AE3C 8E1F3A 6A2A9E -"),
    ("ENSEIGNE DE LA LÉGION", x.enseigne, 14, pair(0.55, 1.95), 3.1, "A3201C E8B43C 5B3A22 B3231F -"),
    ("TABLE DU BANQUET", x.banquet, 22, corners(0.98, 0.42, 0.72), 2.1, "F0E6D2 E2AE3C A8562A 7A1F6A -"),
    ("TAMBOUR DES RAMEURS", x.tambour, 26, corners(0.62, 0.3, 1.68), 2.75, "A3301F E2AE3C 3A2415 8E1F1A -"),
    ("BALISTE", x.baliste, -34, [(0.6, -0.5, 1.6), (0.6, 0.5, 1.6), (-0.9, 0, 1.2)], 2.5, "9A6A3E B98A45 4A3A30 E8D8B0 -"),
    ("CAGE AU LION", x.cage, 18, corners(0.95, 0.58, 1.72), 2.75, "D9963E E2AE3C 3A3640 8A4A1E -"),
    ("STATUE DU CHAMPION", x.statue, 10, pair(0.4, 0.56, 0.3), 3.1, "F2ECDC E2AE3C 5B4A44 B3231F -"),
    ("CHARIOT DE BLÉ", x.ble, 28, corners(0.8, 0.52, 1.05), 2.7, "E0A93A F2CF6A 5B3A22 A3201C -"),
    ("CATAPULTE", x.catapulte, 26, [(-0.94, -0.34, 0.38), (-0.94, 0.34, 0.38), (0.3, -0.42, 1.24), (0.3, 0.42, 1.24)], 2.15, "8A5C34 7E838C 4B4642 C9A878 FF9A2E"),
    ("TAUREAU DE BRONZE", x.taureau, -30, corners(0.9, 0.4, 0.12), 2.5, "B5793A F2CB5A 3A2A24 B3231F FFB347"),
    ("CHAR DE COURSE", x.char, 24, [(0.5, 0, 1.3), (-0.33, -0.4, 0.95), (-0.33, 0.4, 0.95)], 2.35, "A3201C E2AE3C 5B3A22 3B1D5E -"),
    ("TENTE DU GÉNÉRAL", x.tente, 24, pair(0.44, 1.44), 2.6, "F0E4C8 E2AE3C 5B3A22 B3231F FFC45A"),
    ("TRIDENT DE NEPTUNE", x.trident, 14, pair(0.36, 1.5), 3.2, "2F9A9A F2CB5A 1F5A66 F08A7A FF7A6A"),
    ("CADRAN SOLAIRE", x.cadran, 16, pair(0.99, 0.95), 2.8, "F2ECDC E2AE3C 4A3A34 2C5FB8 -"),
    ("FOUR À PAIN", x.four, 24, corners(0.94, 0.7, 0.5), 2.9, "B5532E E2A24A 4A2A20 8E3A22 FF8A2E"),
    ("ÉLÉPHANT DE GUERRE", x.elephant, -28, corners(0.28, 0.27, 2.0), 3.0, "8A8E9A E2AE3C 5B3A22 A3201C -"),
    ("ROUE À EAU", x.roue, 26, corners(0.98, 0.62, 0.32), 3.1, "9A6A3E 8E959F 5B3A22 A3201C -"),
    ("GRUE DES BÂTISSEURS", x.grue, 28, corners(0.9, 0.48, 0.16), 3.3, "B07A44 7E838C 5B3A22 B3231F -"),
    ("PORTE DE L'ARÈNE", x.herse, 20, pair(0.8, 1.5), 2.7, "B59A78 E2AE3C 5E4E44 B3231F FFA03A"),
    ("BÉLIER DE SIÈGE", x.belier, -30, pair(0.9, 1.64), 2.6, "8A5C34 D9A24A 3E2C22 A3201C -"),
    ("OBÉLISQUE", x.obelisque, 24, pair(0.54, 0.2), 4.0, "D98A72 F2CB5A 7A3A34 2C5FB8 FFB347"),
    ("FONTAINE AUX DAUPHINS", x.fontaine, 10, round_hooks((40, 140, 220, 320), 1.0, 1.0, 0.36), 2.7, "F0E6D2 E2AE3C 3A2A24 2F7FA8 -"),
    ("TOUR DE SIÈGE", x.tour, -34, corners(0.47, 0.44, 1.72), 2.75, "A87443 8A8F98 5E3E24 B3231F FFB347"),
    ("RHINOCÉROS DE L'ARÈNE", x.rhinoceros, -30, corners(0.5, 0.3, 1.0), 2.3, "7E7A82 E2AE3C 4A3A30 A3201C -"),
    ("PYRAMIDE DE CESTIUS", x.pyramide, 18, corners(0.8, 0.8, 0.12), 2.7, "F2ECDC E2AE3C 5B4A44 E0B878 FFB347"),
    ("MARCHÉ ROMAIN", x.marche, 24, pair(0.98, 1.04, 0.74) + pair(0.98, 1.04, -0.08), 2.8, "E8C89A F0A62E 6E4A3A C4452A FFC45A"),
    ("GALÈRE DE COMBAT", x.galere, 26, [(-0.9, 0, 0.45), (0.92, 0, 0.45)], 2.25, "8A5A33 E2AE3C 4A2F1D B3231F -"),
    ("COLLINE AUX RAISINS", x.vignes, 8, round_hooks((30, 150, 210, 330), 1.02, 0.78, 0.04), 2.2, "F0E0C0 C4552F 7A5A44 7A1F6A FFC45A"),
    ("CHEVAL DE TROIE", x.cheval, -24, [(-0.42, -0.34, 1.16), (-0.42, 0.34, 1.16), (0.3, -0.34, 1.16), (0.3, 0.34, 1.16)], 2.6, "A9753F C9A24A 553720 A3201C FFB347"),
    ("IMMEUBLE ROMAIN", x.insula, 24, corners(0.9, 0.5, 1.5), 2.9, "E2A877 D98A2E 5B4038 B5472F FFC45A"),
    ("AQUEDUC", x.aqueduc, 22, pair(1.05, 1.62), 2.4, "DCC29A E2AE3C 7A5A44 B3231F -"),
    ("COLONNE TRAJANE", x.trajane, 14, pair(0.31, 2.46), 4.2, "F0E6D2 E2AE3C 9A7A5E B3231F -"),
    ("TEMPLE DE MARS", x.temple, 28, corners(0.76, 1.0, 0.98), 2.35, "E6D3B4 E2AE3C 8A6A4C A3201C FF8A2E"),
    ("PHARE D'ALEXANDRIE", x.phare, 24, pair(0.54, 0.3), 3.9, "F0E2C4 E2AE3C 5E5660 B3231F FFA02E"),
    ("THÉÂTRE ANTIQUE", x.theatre, 14, round_hooks((20, 160, 215, 325), 1.12, 1.12, 0.9), 2.2, "E8D4B0 E2AE3C 8A6A54 B3231F FFB347"),
    ("ARC DE TRIOMPHE", x.triomphe, 22, corners(0.95, 0.27, 1.44), 2.6, "F0EADC E2AE3C 9A8568 A3201C FFB347"),
    ("CAMP DE LA LÉGION", x.camp, 24, corners(1.0, 0.84, 0.3), 1.9, "A87443 E2AE3C 5E4434 B3231F FFB347"),
    ("THERMES", x.thermes, 22, corners(1.1, 0.8, 0.05), 2.0, "F2E8D4 E2AE3C 9A5A3E 2F7FC4 FF8A2E"),
    ("COLOSSE DE NÉRON", x.colosse, 8, pair(0.56, 0.25), 3.6, "E2A233 F7D673 5E5660 A3201C FFC23A"),
    ("CIRCUS MAXIMUS", x.circus, 16, corners(1.0, 0.72, 0.5), 1.8, "E8D0A4 E2AE3C 7A5A44 B3231F FFB347"),
    ("PANTHÉON", x.pantheon, 24, round_hooks((40, 140, 220, 320), 0.98, 1.0, 0.1), 2.5, "F0E2CA D9A23A 7A5E50 A3201C FFC45A"),
    ("PORT D'OSTIE", x.port, 10, round_hooks((30, 150, 210, 330), 1.16, 1.16, 0.08), 1.9, "E8CFA4 E2AE3C 5E4E48 C4452A FFC45A"),
    ("PALAIS DE CÉSAR", x.palais, 18, round_hooks((35, 145, 215, 325), 1.1, 0.9, 0.0), 2.2, "F6EEDC E8B43C 7A5A48 6A2A9E FFC45A"),
    ("FORUM ROMAIN", x.forum, 20, corners(1.1, 0.9, 0.0), 1.8, "EFDCBC E2AE3C 8A6A54 C4452A FFC45A"),
    ("JARDINS SUSPENDUS", x.jardins, 24, corners(1.12, 0.92, 0.42), 2.9, "E8C08A E2AE3C 7A4E38 D9468A FFC45A"),
    ("COLISÉE", x.colisee, 0, round_hooks((45, 135, 225, 315), 0.84, 0.71, 0.34), 1.9, "DCC6A0 E2AE3C 5E4532 B3231F FFB347"),
    ("MONT OLYMPE", x.olympe, 0, round_hooks((35, 145, 215, 325), 0.62, 0.62, 0.78), 2.7, "8E93A8 F2C44A 5A5E74 F8F4FF FFE27A"),
    ("ROME ÉTERNELLE", x.rome, 0, round_hooks((35, 145, 215, 325), 0.9, 0.8, 0.03), 1.25, "E9E0CC E2AE3C 8C6B4C B5472F FFB347"),
]
EXTRA = {"Leaf": "7FA04A", "Tree": "3F6B3A", "Water": "4FB4D8", "Wood": "8A5C34", "Stone": "D3C6AE", "Steel": "B4BCC8", "Cream": "F2E8D2"}  # les mêmes partout
# Barre, ceinture et chaînes : fer brut, bronze, acier, or, or blanc.
METAL = [(0, "8C8478"), (10, "B98A45"), (20, "A9B2C0"), (36, "E2AE3C"), (59, "FFE08A")]
LINKS = 10  # maillons du plus long brin
n.FINISH["Chain"] = (1, 0.35, False)
body = n.body


def rise(tier: int) -> float:
    """Studs entre l'anneau des chaînes et le sol : la taille de la charge, en gros."""
    return 2.2 + 0.2635 * tier**1.3


def tint(tier: int, color: str) -> str:
    if color == "Chain":
        return [hexa for first, hexa in METAL if first <= tier][-1]
    return EXTRA.get(color) or GEARS[tier][5].split()[PARTS.index(color)]


HANG = 0.35  # studs sous les pieds : l'anneau où se rejoignent les chaînes
# Personnage R15 pendu bras tendus, mesuré sur art/animations/PullUp.json : hauteurs au-dessus des semelles, à la taille 1.
BELT = 2.39  # milieu du bassin
BAR, AHEAD = 5.67, 0.22  # milieu des deux mains, un peu devant le corps
POSTS, DEEP = 6, 5.0  # les premiers paliers ont un portique de bois, dont les poteaux descendent de DEEP sous les pieds


def finish(name: str, color: str, bm, flat=None):
    relief.mark(bm)
    if flat:
        relief.join(bm, flat)
    obj = relief.finish(name + color, bm, 0)
    obj.data.set_sharp_from_angle(angle=math.radians(35))
    obj.data.materials.append(n.material(color, "808080"))
    obj.hide_render = True
    return obj


def build(tiers=range(60)):
    """Charges à l'échelle du dessin, chaînes comprises : {palier: (objets, bas, plus grande dimension)}, et ce qui tient au joueur."""
    built, heavy = {}, []
    for t in tiers:
        _, draw, turn, hooks, apex, _ = GEARS[t]
        parts = {}
        draw(lambda color, flat=False: parts.setdefault((color, flat), bmesh.new()))
        for c, _ in parts:
            assert len(tint(t, c)) == 6, f"palier {t + 1} : il manque la couleur {c}"
        objs = []
        for color in sorted({c for c, _ in parts}):
            objs.append(finish(f"Gladiator_Gear{t:02d}", color, parts.get((color, False)) or bmesh.new(), parts.get((color, True))))
        co = [v.co for obj in objs for v in obj.data.vertices]
        low, high = (Vector([f(v[k] for v in co) for k in range(3)]) for f in (min, max))
        load = sum(map(relief.tris, objs))
        links = bmesh.new()
        knot = Vector((0, 0, apex))
        far = max((Vector(q) - knot).length for q in hooks)
        pitch = max(far / LINKS, 0.34 * (apex - low.z) / rise(t))
        for q in hooks:
            chain(links, knot, q, pitch)
        objs.append(finish(f"Gladiator_Gear{t:02d}", "Chain", links))
        for obj in objs:
            obj.data.transform(o.rot("Z", turn))
        built[t] = (objs, low.z, max(high - low))
        s = rise(t) / (apex - low.z)
        print(f"{t + 1:2d} {draw.__name__:12s} {load:4d} triangles (+ {relief.tris(objs[-1])} de chaînes), {s * (high.x - low.x):.1f} x {s * (high.y - low.y):.1f} x"
              f" {s * (high.z - low.z):.1f} studs, z de {low.z:.2f} à {high.z:.2f}")
        heavy += [f"{draw.__name__} : {load}"] if load > MAX_TRIS else []
    if heavy:
        print(f"TROP LOURD ({MAX_TRIS} triangles au plus) :", ", ".join(heavy))
    assert not heavy or len(built) < 60
    return built, rig()


def rig():
    """Ce qui est à la taille du joueur (1 stud = 1, pieds à z = 0) : ceinture et sa chaîne, barre, portique, chaînes du ciel."""
    parts = {name: bmesh.new() for name in ("Belt", "Bar", "Posts", "Sky")}
    o.box(parts["Belt"], (0, 0, BELT), (2.14, 1.14, 0.34))
    o.disc(parts["Belt"], (0, -0.6, BELT), (0, 1, 0), 0.26, 0.1, 10)
    chain(parts["Belt"], (0, -0.62, BELT - 0.13), (0, -0.1, -HANG), 0.34)
    o.rod(parts["Bar"], (-2.9, AHEAD, BAR), (2.9, AHEAD, BAR), 0.17, 0.17, 8)
    for e in (-1, 1):
        o.ball(parts["Bar"], (e * 2.95, AHEAD, BAR), 0.3, segs=8, rings=5)
        chain(parts["Sky"], (e * 2.6, AHEAD, BAR + 0.05), (e * 2.6, AHEAD, BAR + 10.05), 0.8)
        o.rod(parts["Posts"], (e * 2.9, AHEAD, -DEEP), (e * 2.9, AHEAD, BAR + 0.65), 0.26, 0.22, 7)  # sans renforts : ils entraient dans les bras
    o.rod(parts["Posts"], (-3.3, AHEAD, BAR), (3.3, AHEAD, BAR), 0.17, 0.17, 8)
    return {name: finish(f"Gladiator_{name}", "Chain" if name != "Posts" else "Main", bm) for name, bm in parts.items()}


def place(built, tier: int):
    """(échelle du dessin, hauteur des pieds) : la charge touche tout juste le sol, bras tendus."""
    return rise(tier) / (GEARS[tier][4] - built[0][tier][1]), rise(tier) + HANG * body(tier)


def montage(built):
    """Écrit les données du script de montage (repère Roblox du contrat : x = X, y = Z, z = -Y d'ici)."""
    gears, held = built
    lines = ["-- stylua: ignore start", "local PARTS: { [string]: { number } } = {"]
    for obj in [obj for objs, *_ in gears.values() for obj in objs] + list(held.values()):
        co = [v.co for v in obj.data.vertices]
        a, b = (Vector([f(v[k] for v in co) for k in range(3)]) for f in (min, max))
        d, mid = b - a, (a + b) / 2
        lines.append(f"\t{obj.name} = {{ {', '.join(f'{v:.4f}' for v in (d.x, d.z, d.y, mid.x, mid.z, -mid.y))} }},")
    lines += ["}", "local TIERS: { [number]: { any } } = {"]
    for tier in range(60):
        objs, low, _ = gears[tier]
        s, feet = place(built, tier)
        if tier < POSTS:
            assert feet < DEEP * body(tier), "le portique ne touche plus le sable"
            assert max(abs(v.co.x) for obj in objs for v in obj.data.vertices) * s < 2.6 * body(tier), f"palier {tier + 1} : la charge touche le portique"
        paint = ", ".join(f'{c} = "{tint(tier, c)}{"*" if n.FINISH[c][2] else ""}"' for c in (obj.name[len("Gladiator_Gear00"):] for obj in objs))
        nums = ", ".join(f"{v:.4f}" for v in (s, low, feet, body(tier)))
        lines.append(f'\t[{tier}] = {{ {nums}, {{ {paint} }}, "{GEARS[tier][0]}" }},')
    lines += ["}", f"local BELT, BAR, AHEAD, POSTS = {BELT}, {BAR}, {AHEAD}, {POSTS}", "-- stylua: ignore end"]
    path = os.path.join(HERE, "entrainement_gladiator.luau")
    text = open(path, encoding="utf-8").read()
    head, tail = text.index("-- <données>\n") + len("-- <données>\n"), text.index("-- </données>")
    open(path, "w", encoding="utf-8", newline="\n").write(text[:head] + "\n".join(lines) + "\n" + text[tail:])


def export(built):
    """Une charge tous les 4 studs sur X dans le fichier : le script de montage en déduit si l'import a tout retourné."""
    for tier, (objs, *_) in built[0].items():
        for obj in objs:
            obj.location = (4 * tier, 0, 0)
    relief.export([obj for objs, *_ in built[0].values() for obj in objs] + list(built[1].values()), os.path.join(HERE, "entrainement_Gladiator.fbx"))


# --- Aperçu ----------------------------------------------------------------------------------------------------------
def copy(obj, m, color: str, hexa: str):
    c = obj.copy()
    bpy.context.scene.collection.objects.link(c)
    c.hide_render = False
    c.matrix_world = m
    c.material_slots[0].link = "OBJECT"
    c.material_slots[0].material = n.material(color, hexa)


def pose(built, tier: int, m, sky: bool = False):
    """Monte le palier : charge, chaînes, personnage (sky : sans les chaînes du ciel). Renvoie (demi-largeur, hauteur)."""
    gears, held = built
    objs, low, _ = gears[tier]
    s, feet = place(built, tier)
    for obj in objs:
        color = obj.name[len("Gladiator_Gear00"):]
        copy(obj, m @ o.T((0, 0, -low * s)) @ Matrix.Scale(s, 4), color, tint(tier, color))
    k = body(tier)
    high = feet + 6.4 * k
    bm = bmesh.new()  # personnage R15 en blocs, vu de dos
    for c, box in (((0, 0, 3), (2, 1, 2)), ((0, 0, 4.62), (1.2, 1.2, 1.2)), ((-0.52, 0, 1), (0.94, 1, 2)), ((0.52, 0, 1), (0.94, 1, 2))):
        o.box(bm, c, box)
    for e in (-1, 1):
        o.feather(bm, (e * 1.4, 0, 3.6), (e * 1.75, AHEAD, BAR), 0.8, 0.8, (0, 1, 0))
    me = m @ o.T((0, 0, feet)) @ Matrix.Scale(k, 4)
    n.solid("joueur", bm, "C2C6D0", me)
    metal = tint(tier, "Chain")
    copy(held["Belt"], me, "Chain", metal)
    if tier < POSTS:  # portique de bois, coupé au niveau du sable
        posts = bmesh.new()
        posts.from_mesh(held["Posts"].data)
        bmesh.ops.bisect_plane(posts, geom=posts.verts[:] + posts.edges[:] + posts.faces[:], plane_co=(0, 0, -feet / k), plane_no=(0, 0, 1), clear_inner=True)
        n.solid("portique", posts, "7A4E2C", me)
    else:
        copy(held["Bar"], me, "Chain", metal)
        up = 0 if sky else max(1, round(high * 0.05))
        for j in range(up):
            copy(held["Sky"], me @ o.T((0, 0, 10 * j)), "Chain", metal)
    return max(gears[tier][2] * s / 2 * 1.04, 3.4 * k), high


def studio(width: int, height: int):
    scene = n.studio(width, height)
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.38, 0.25, 1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    for lamp in [q for q in scene.objects if q.type == "LIGHT"]:  # soleil de fin d'après-midi, derrière la caméra à gauche
        bpy.data.objects.remove(lamp)
    for angle, energy, color in (((52, 0, -38), 3.6, (1, 0.9, 0.75)), ((60, 0, 60), 0.9, (0.75, 0.85, 1))):
        sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
        sun.data.energy, sun.data.color, sun.rotation_euler = energy, color, [math.radians(a) for a in angle]
        scene.collection.objects.link(sun)


def label(s: str, at, size_: float):
    bm = bmesh.new()
    o.text(bm, s, at, size_, 0.01)
    n.solid("nom", bm, "2A1C12")


def view_60(built, path: str, cols: int = 10):
    """Les paliers construits, chacun cadré comme si la caméra reculait, avec son nom."""
    cell, tall = 10.0, 11.6
    for i, (tier, (_, _, wide)) in enumerate(built[0].items()):
        s, feet = place(built, tier)
        k = body(tier)
        fit = cell * 0.9 / max(wide * s * 1.06, 6.9 * k, feet + 6.4 * k)
        x0, z = (i % cols) * cell, -(i // cols) * tall
        pose(built, tier, o.T((x0, 0, z)) @ Matrix.Scale(fit, 4), sky=True)
        label(f"{tier + 1}. {GEARS[tier][0]}", (x0, -40, z - 0.95 + 40 * 0.22), min(0.72, 12 / len(GEARS[tier][0])))
    rows = math.ceil(len(built[0]) / cols)
    studio(2400, round(2400 * (rows * tall) / (cols * cell)))
    mid = (cell * (cols - 1) / 2, 0, -tall * (rows - 1) / 2 + 3.9)
    n.shot(path, (mid[0], -500, mid[2] + 110), mid, ortho=cell * cols)


def view_formes(built, path: str):
    """Les charges construites, de près et sans personnage."""
    count = len(built[0])
    cols = 4 if count > 6 else 3 if count > 1 else 1
    for i, (tier, (objs, low, wide)) in enumerate(built[0].items()):
        at = o.T(((i % cols) * 3.0, 0, -(i // cols) * 2.75)) @ Matrix.Scale(2.35 / wide, 4) @ o.T((0, 0, -low))
        for obj in objs:
            color = obj.name[len("Gladiator_Gear00"):]
            if color != "Chain":
                copy(obj, at, color, tint(tier, color))
    rows = math.ceil(count / cols)
    studio(500 * cols if cols > 1 else 1000, 460 * rows if cols > 1 else 1000)
    mid = (1.5 * (cols - 1), 0, 1.1 - 2.75 * (rows - 1) / 2)
    n.shot(path, (mid[0], -50, mid[2] + 11), mid, ortho=3.0 * cols)


def view_echelle(built, path: str):
    """Un palier sur cinq, à la même échelle."""
    at = 0.0
    for tier in built[0]:
        half = max(built[0][tier][2] * place(built, tier)[0] / 2, 3.6)
        at += half + 1.5
        pose(built, tier, o.T((at, 0, 0)))
        at += half + 1.5
    studio(2600, 800)
    n.shot(path, (at / 2, -500, 70), (at / 2, 0, 33), ortho=at + 4)


def view_jeu(built, path: str, tier: int):
    """Comme en jeu : caméra dans le dos du joueur, sable, muret de marbre à 61 studs et gradins derrière."""
    half, high = pose(built, tier, o.I)
    ground, mur, red, rows, sky = (bmesh.new() for _ in range(5))
    o.lathe(ground, [(-0.02, 0), (-0.02, 61), (-0.6, 61), (-0.6, 0)], segs=64)
    n.ring(mur, 0, 12, 61, 63, 48)
    n.ring(red, 9, 10.4, 60.9, 61.2, 48)
    for j in range(9):
        n.ring(rows, 12 + 4 * j, 14.6 + 4 * j, 64 + 4.4 * j, 69 + 4.4 * j, 48)
    n.ring(sky, 48, 62, 104, 108, 48)
    for bm, hexa in ((ground, "D9B77E"), (mur, "E6DDC8"), (red, "8E1F1A"), (rows, "C9B48E"), (sky, "BFA880")):
        n.solid("decor", bm, hexa)
    far = max(13, 1.6 * max(half, high * 0.72))
    studio(1400, 788)
    n.shot(path, (-far * 0.12, -far - half * 0.7, high * 0.55 + far * 0.16), (0, 0, high * 0.5), 26)


def preview(folder: str, view: str):
    """view : 60, f1 à f6 (dix paliers en grand), d1 à d5 (douze charges de près), p<palier>[-<palier>] (charges seules, de près), echelle, jeu<palier>."""
    path = os.path.join(folder, f"gladiator_{view}.png")
    if view == "60":
        view_60(build(), path)
    elif view == "echelle":
        view_echelle(build([0, 4, *range(9, 60, 5)]), path)
    elif view[:3] == "jeu":
        view_jeu(build([int(view[3:]) - 1]), path, int(view[3:]) - 1)
    elif view[0] == "f":
        view_60(build(range(10 * int(view[1:]) - 10, 10 * int(view[1:]))), path, 5)
    elif view[0] == "d":
        view_formes(build(range(12 * int(view[1:]) - 12, 12 * int(view[1:]))), path)
    else:
        a, _, b = view[1:].partition("-")
        view_formes(build(range(int(a) - 1, int(b or a))), path)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in argv:
        preview(*argv[argv.index("--preview") + 1:][:2])
    else:
        assert len(GEARS) == 60 and len({g[1] for g in GEARS}) == 60, "il faut 60 objets différents"
        made = build()
        montage(made)
        export(made)
