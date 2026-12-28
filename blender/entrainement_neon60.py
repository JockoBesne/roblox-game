# Matériel d'exercice de l'arène libre Néon (#224, #310) : la barre tenue devant soi au curl, un poids de chaque côté. 60 paliers
#   (T0 à T59), 60 objets tous différents (GEARS), de l'haltère à la planète, dessinés dans entrainement_neon_objets.py.
#   Reprend la barre, les mains et les limites de neon_squat.py (validées en décembre).
# Aperçu : blender -b -P blender/entrainement_neon60.py -- <dossier> <vue>
# Pour Studio : blender -b -P blender/entrainement_neon60.py -- studio   (entrainement_Neon60_1 et _2.fbx, entrainement_series.luau)
#   vue : p<a>-<b> (objets seuls, de près ; d<a>-<b> : de dos), jeu<palier>, serie (tout à la même échelle)
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import entrainement_neon_objets as x  # noqa: E402
import entrainement_series as s  # noqa: E402
import neon_squat as q  # noqa: E402
import objets as o  # noqa: E402
import relief  # noqa: E402
from entrainement_series import Gear  # noqa: E402

LIMIT = 1850  # par poids : deux à l'écran, plus la barre, 4 000 en tout
C, M, A, V, B, G, R, W = "00E5FF*", "FF3FD1*", "FF8A1F*", "9D4DFF*", "2F7BFF*", "6BFF3A*", "FF2E63*", "EAF6FF*"
BASE = dict(Shell="2A2D3C", Steel="A9B4C6!", Trim="59627A", Dark="101118", Glow=C, Flash=M, White=W)


BARRE = "8791A3!"


def valide(name: str, shape: int, look: str) -> Gear:
    """Forme de décembre, avec les couleurs du palier `look`."""
    row = next(r for r in q.n.LOOKS if r[0] == look)
    colors = {c: h.rstrip("-") + ("*" if q.n.FINISH[c][2] else "!" if c == "Metal" else "") for c, h in zip(q.n.PARTS, row[1:])}
    draw = q.monde if shape == 11 else x.validee(q.ville if shape == 10 else q.n.GEARS[shape][1])
    return Gear(name, draw, 0, colors, (0, 0, q.SEAT[shape]))


GEARS = {
    0: Gear("KETTLEBELL", x.kettlebell, 0, BASE, (0, 0, 0.6)),
    1: Gear("ROUE DE COURSE", x.jante, 24, dict(BASE, Flash=R), (0, 0, 0.98)),
    2: Gear("BARIL TOXIQUE", x.baril, 0, dict(BASE, Shell="3A4152", Glow=G, Flash="FFC42E"), (0, 0, 0.86)),
    3: Gear("POING MÉCANIQUE", x.poing, 12, dict(BASE, Shell="D9A81E", Glow=M, Flash=C), (0, 0, 0.66)),
    4: Gear("MARTEAU À IMPULSION", x.marteau, 14, dict(BASE, Shell="3B3470", Glow=C, Flash=V), (0, 0, 1.19)),
    5: Gear("RÉACTEUR DORSAL", x.jetpack, 0, dict(BASE, Shell="D7DCE6", Glow=C, Flash=A), (0, 0, 0.7)),
    6: Gear("SCARABÉE", x.scarabee, 0, dict(BASE, Shell="1F5A4E", Glow=G, Flash=A), (0, 0, 0.46)),
    7: Gear("COBRA", x.cobra, 14, dict(BASE, Shell="3A2A5E", Glow=M, Flash=G), (0, 0, 0.2)),
    8: Gear("SCORPION", x.scorpion, 24, dict(BASE, Shell="8E1F33", Glow=A, Flash=R), (0, 0, 0.44)),
    9: Gear("MOTEUR V8", x.moteur, 28, dict(BASE, Shell="B3202F", Glow=C, Flash=A), (0, 0, 0.42)),
    # réserve : Gear("TRONÇONNEUSE PLASMA", x.tronconneuse, 0, dict(BASE, Shell="3B3470", Glow=R, Flash=C), (0, 0, 0.0)),
    # réserve : Gear("CELLULE D'ÉNERGIE", x.cellule, 0, dict(BASE, Shell="2B4C8C", Glow=C, Flash=M), (0, 0, 0.92)),
    10: Gear("GHETTO-BLASTER", x.ghetto, 0, dict(Shell="2A2D3C", Trim="A9B4C6!", Dark="101118", Glow=M, Flash=C), (0, 0, 0.62)),
    11: valide("VINYLES", 1, "DISQUE D'OR"),
    12: Gear("CASQUE DE MOTO", x.casque, 26, dict(BASE, Shell="8E1F33", Trim="2A2D3C", Glass="1A2A5E!", Glow=C, Flash=A), (0, 0, 0.6)),
    13: Gear("KATANAS", x.katanas, 0, dict(BASE, Gold="D9A81E!"), (0, 0, 0.5)),
    14: Gear("CHIEN-ROBOT", x.chien, 24, dict(BASE, Shell="D9A81E", Trim="2A2D3C", Flash=A), (0, 0, 0.7)),
    15: Gear("SYNTHÉTISEURS", x.synthe, 14, dict(BASE, Shell="4A2A7A", Trim="2A2D3C", White="EAF0FA"), (0, 0, 0.34)),
    16: Gear("TÉLÉ RÉTRO", x.tele, 14, dict(BASE, Shell="7A3B2E", Trim="D8C8A8", Amber="FFC42E*", Green=G, Blue=B), (0, 0, 0.6)),
    17: Gear("BATTERIE", x.batterie, 0, dict(BASE, Shell="3A1E6E", White="E8ECF6", Gold="D9A81E!"), (0, 0, 0.6)),
    18: valide("RUCHE", 2, "RUCHE DORÉE"),
    19: Gear("DISTRIBUTEUR", x.distributeur, 20, dict(BASE, Shell="1E4A7A", Amber=A, Green=G, Blue="173A8C"), (0, 0, 0.5)),
    20: valide("JUKE-BOX", 3, "JUKE-BOX"),
    21: Gear("FLIPPER", x.flipper, 32, dict(BASE, Shell="3A1E6E", Amber="FFC42E*"), (0, 0, 0.5)),
    22: valide("BORNE D'ARCADE", 4, "PIXEL"),
    23: Gear("FEU TRICOLORE", x.feu, 16, dict(BASE, Shell="2E3A34", Red=R, Amber="FFB52E*", Green=G), (0, 0, 0.3)),
    24: Gear("MACHINE À PINCE", x.pince, 14, dict(BASE, Shell="D0489E", Trim="5A2A7A", Amber="FFC42E*", Green=G, Red=R, Flash=A), (0, 0, 0.4)),
    25: Gear("CABINE TÉLÉPHONIQUE", x.cabine, 16, dict(BASE, Shell="0F6E78"), (0, 0, 0.1)),
    26: Gear("DRONE", x.drone, 0, dict(BASE, Shell="E2E6EE", Trim="3A4152", Amber="B9824A"), (0, 0, 0.36)),
    27: Gear("PALMIER", x.palmier, 0, dict(BASE, Shell="2E2350", Sand="F0C987", Bark="6A3E6E", Leaf="1FA08A", Green="3FE0A0", Flash="FF4F9A*", Amber="FFA62E*"), (0, 0, 0.3)),
    28: Gear("MOTO", x.moto, 12, dict(Shell="C2203A", Trim="2A2D3C", Steel="A9B4C6!", Dark="15161E", Seat="3A2A2E", Glass="5A6A8E!", Glow=C, Flash=A), (0, 0, 0.29)),
    29: Gear("PIANO À QUEUE", x.piano, -24, dict(BASE, Shell="23253A", Gold="D9A81E!", White="F2F4FA"), (0, 0, 0.5)),
    30: valide("ÉCHOPPE", 5, "NOUILLES"),
    31: Gear("FOOD TRUCK", x.foodtruck, 20, dict(BASE, Shell="1F8A8A", Glass="101118", White="F2F4FA", Amber="FFC42E*", Bun="D98F42", Meat="5A3020", Green="4FB040", Flash="FF2E63*"), (0, 0, 0.45)),
    32: Gear("MILKSHAKE", x.milkshake, 0, dict(BASE, Shell="F08CC0", White="FFF6FA", Cream="FFF1DC", Red="E0263E", Green="3E9A4A", Bun="D98F42", Amber="FFC42E*"), (-0.12, 0, 0.5)),
    33: valide("TAXI VOLANT", 6, "TAXI"),
    34: Gear("HÉLICOPTÈRE", x.helico, 26, dict(BASE, Shell="24408C", Glass="7FB8E8!", Flash=R), (0, 0, 0.6)),
    35: Gear("REQUIN HOLOGRAMME", x.requin, 10, dict(Shell="2B4C8C", Cream="CFE6FF", Dark="1B1D26", Glow=C, Flash=M), (0, 0, 0.0)),
    36: Gear("MÉTRO AÉRIEN", x.metro, 28, dict(BASE, Shell="E2E6EE", Trim="6A7088", Glass="1A2A5E!", Amber="FFC42E*"), (0, 0, 0.4)),
    37: Gear("STATION DE RECHARGE", x.station, 20, dict(BASE, Shell="2C3E7A", White="E8ECF6", Amber="FFC42E*"), (0, 0, 0.3)),
    38: valide("DIRIGEABLE", 7, "CROISIÈRE"),
    39: Gear("CHAT PORTE-BONHEUR", x.chat, 0, dict(BASE, Shell="F2F4FA", Trim="6A2A9A", Gold="E0AE2E!", Amber="FFC42E*"), (0, 0, 0.4)),
    40: Gear("DINER", x.diner, 16, dict(BASE, Shell="1E6E78", Steel="C4CCDA!", Flash=R, Amber="FFC42E*"), (0, 0, 0.35)),
    41: Gear("CINÉMA", x.cinema, 14, dict(BASE, Shell="5A2360", Trim="2E3350", White="FFF3D8*", Gold="D9A81E!", Red="C2203A", Amber="FFC42E*"), (0, 0, 0.3)),
    42: valide("MAISON", 8, "VILLA"),
    43: Gear("BOWLING", x.bowling, 0, dict(BASE, Shell="3A2AA0", White="F2F4FA", Wood="C98A4A", Amber="FFC42E*", Red="E0263E"), (0, 0, 0.35)),
    44: Gear("MÉCHA", x.mecha, 14, dict(Shell="D7DCE6", Trim="4A3F8E", Steel="A9B4C6!", Dark="22242F", Glow=C, Flash=A), (0, 0, 0.0)),
    45: Gear("GRANDE ROUE", x.granderoue, 16, dict(BASE, Shell="3A2A7A", White="F2F4FA", Amber="FFC42E*"), (0, 0, 0.3)),
    46: Gear("TOUR RADIO", x.radio, 14, dict(BASE, Shell="C2453A", Trim="3A4152", White="E8ECF6"), (0, 0, 0.3)),
    47: valide("PAGODE", 9, "PAGODE"),
    48: Gear("MONTAGNES RUSSES", x.montagnes, 14, dict(BASE, Shell="E2E6EE", Amber="FFC42E*"), (0, 0, 0.3)),
    49: Gear("SCÈNE DE CONCERT", x.scene, 14, dict(BASE, Shell="4A2A8A", Trim="3A4152"), (0, 0, 0.3)),
    50: Gear("DRAGON NÉON", x.dragon, 0, dict(BASE, Shell="15806A", Dark="23263A", Gold="E0AE2E!", White="F2F4FA", Amber="FFC42E*"), (0, 0, 0.3)),
    51: Gear("CHASSEUR SPATIAL", x.vaisseau, 24, dict(BASE, Shell="D7DCE6", Trim="4A2FA0", Glass="1A2A5E!", Flash=M, Amber="FFC42E*"), (0, 0, 0.3)),
    52: Gear("GRATTE-CIEL", x.gratteciel, 20, dict(BASE, Shell="24305E", Gold="D9A81E!", Amber="FFC42E*"), (0, 0, 0.3)),
    53: Gear("FUSÉE", x.fusee, 10, dict(BASE, Shell="E8ECF6", Flash=R, Amber="FFA62E*", Cloud="C9B8E0"), (0, 0, 0.3)),
    54: Gear("VILLE SOUS DÔME", x.dome, 0, dict(BASE, Shell="3A4A8A", White="B9C4E0", Leaf="1F8A5A", Green="3FC070", Amber="FFC42E*"), (0, 0, 0.3)),
    55: Gear("MÉGAPYRAMIDE", x.pyramide, 16, dict(BASE, Shell="2E2350", Gold="D9A81E!", Amber="FFC42E*"), (0, 0, 0.3)),
    56: Gear("VILLE-VAISSEAU", x.arche, 22, dict(BASE, Shell="8A93AC", Tower="2E3E7A", White="D7DCE6", Flash=A, Amber="FFC42E*"), (0, 0, 0.3)),
    57: Gear("STATION ORBITALE", x.orbitale, 12, dict(BASE, Shell="D7DCE6", Blue="1E3FA8", White="F2F4FA", Amber="FFC42E*"), (0, 0, 0.3)),
    58: valide("VILLE HAUTE", 10, "VILLE HAUTE"),
    59: valide("PLANÈTE NÉON", 11, "PLANÈTE NÉON"),
}


def wide(tier: int) -> float:
    """Taille perçue d'un poids, en studs : même croissance que Gladiator, ramenée à deux poids sous les lasers."""
    return 1.9 + 0.13 * tier**1.3


def construire(tiers=None) -> dict:
    """Construit les poids, puis monte ceux qui descendraient trop bas sous la barre."""
    tiers = sorted(GEARS) if tiers is None else tiers
    built = s.build(GEARS, "Neon_Gear", LIMIT, [t for t in tiers if t < 59])
    if 59 in tiers:  # la planète est seule à l'écran
        built |= s.build(GEARS, "Neon_Gear", 2 * LIMIT, [59])
    for t, made in built.items():
        up = -made.low.z - q.low(t) / scale(made, t)
        if up > 0 and t != 59:
            for obj in made.objs:
                obj.data.transform(o.T((0, 0, up)))
            built[t] = made._replace(low=made.low + Vector((0, 0, up)), high=made.high + Vector((0, 0, up)))
            print(f"PALIER {t + 1:2d} remonté de {up:.2f} : barre à {GEARS[t].seat[2] - up:.2f}")
    return built


def scale(made, tier: int) -> float:
    return wide(tier) / s.size(made)


def mesures(made, tier: int):
    """Taille du joueur, échelle du poids, distance de son milieu à celui de la barre, rayon des manchons."""
    k, b = scale(made, tier), q.n.body(tier)
    if tier == 59:  # une seule planète, au-dessus de la tête, sur les deux bras de la barre
        return b, q.WORLD, 3.4 * b, 0.15 * b
    return b, k, q.FREE * b + max(-made.low.x, made.high.x) * k, max(0.15 * b, 0.05 * wide(tier))


def berceau() -> list:
    arms = {}
    q.berceau(lambda c: arms.setdefault(c, bmesh.new()))
    objs = []
    for color, bm in arms.items():
        relief.mark(bm)
        objs.append(relief.finish("Neon_Berceau" + color, bm, 0))
        objs[-1].data.set_sharp_from_angle(angle=math.radians(35))
        objs[-1].data.materials.append(s.material(GEARS[59].colors[color]))
        objs[-1].hide_render = True
    return objs


def pose(built, tier: int, m, down: bool = False):
    """La barre du palier dans les mains du joueur, vu de dos. Renvoie (largeur, hauteur)."""
    made, alone = built[tier], tier == 59
    b, k, out, thick = mesures(made, tier)
    y, z = q.CUISSES if down else q.EPAULES
    at = m @ o.T((0, -y * b, z * b))
    if alone:
        s.copy(made, at @ o.T((0, 0, q.lift(tier))) @ Matrix.Scale(k, 4))
        s.copy(s.Made(berceau(), None, None, 0), at)
    else:
        s.copy(made, at @ o.T((-out, 0, 0)) @ Matrix.Scale(k, 4))
        s.copy(made, at @ o.T((out, 0, 0)) @ Matrix.Diagonal((-k, k, k, 1)))
    metal, glow, bm = bmesh.new(), bmesh.new(), bmesh.new()
    o.rod(metal, (-2.1 * b, 0, 0), (2.1 * b, 0, 0), 0.12 * b, 0.12 * b, 10)
    for e in (-1, 1):
        o.rod(metal, (e * 2 * b, 0, 0), (e * out, 0, 0), thick, thick, 10)
        o.rod(glow, (e * 2.02 * b, 0, 0), (e * 2.12 * b, 0, 0), thick * 1.5, thick * 1.5, 10)
        elbow = (e * 1.45, 0.05, 2.85)
        o.box(bm, (e * 0.56, 0, 1), (0.92, 0.96, 2))
        o.feather(bm, (e * 1.4, 0, 3.85), elbow, 0.72, 0.72, (0, 1, 0))
        o.feather(bm, elbow, (e * 1.5, -y, z), 0.66, 0.66, (1, 0, 0))
    o.box(bm, (0, 0, 3), (2, 1, 2))
    o.box(bm, (0, 0.05, 4.62), (1.2, 1.2, 1.2))
    s.solid(metal, BARRE, at)
    s.solid(glow, C, at)
    s.solid(bm, "C2C6D0", m @ Matrix.Scale(b, 4))
    if alone:
        return 2 * made.high.x * k, z * b + q.lift(tier) + made.high.z * k
    under = -made.low.z * k
    if under > q.low(tier) + 0.1:
        print(f"ATTENTION palier {tier + 1} : descend à {under:.2f} sous la barre, permis {q.low(tier):.2f}")
    return 2 * (out + max(-made.low.x, made.high.x) * k), max(5.3 * b, z * b + made.high.z * k)


SUNS = (((55, 0, -30), 3.0, (1, 1, 1)), ((60, 0, 50), 1.8, (0.8, 0.85, 1)), ((40, 0, 190), 1.2, (1, 1, 1)))
SKY = (0.03, 0.032, 0.06)


def view_jeu(built, path: str, tier: int):
    w, h = pose(built, tier, o.I, down=True)
    ground, wall, line = bmesh.new(), bmesh.new(), bmesh.new()
    o.lathe(ground, [(-0.6, 0), (-0.6, 61), (-0.02, 61), (-0.02, 0)], segs=64)
    q.n.ring(wall, 0, 12, 61, 63, 48)
    q.n.ring(line, 11.6, 12.1, 60.9, 61.1, 48)
    s.solid(ground, "2A2D3A")
    s.solid(wall, "343849")
    s.solid(line, M)
    far = max(12, max(w, h) / 2 + 10 + 1.4 * max(0, h / 2 - 3))
    s.studio(1400, 788, SKY, SUNS)
    s.shot(path, (0, -far, h * 0.4 + far * 0.2), (0, 0, h * 0.42), 21)


def view_serie(built, path: str):
    at, high = 0.0, 0.0
    for tier in built:
        w, h = pose(built, tier, o.T((0, 5000, 0)))
        at += w / 2 + 1.5
        high = max(high, pose(built, tier, o.T((at, 0, 0)))[1])
        at += w / 2 + 1.5
    s.studio(2200, round(2200 * (high + 5) / at), SKY, SUNS)
    s.shot(path, (at / 2, -800, high / 2 + 60), (at / 2, 0, high / 2 - 0.5), ortho=at)


def studio():
    built, tiers, files = construire(), {}, ([], [])
    for t, made in built.items():
        b, k, out, thick = mesures(made, t)
        files[t // 30].extend(made.objs)
        if t == 59:
            files[1].extend(berceau())
            groups = [("Neon_Gear59", k, 0, q.lift(t), 0), ("Neon_Berceau", 1, 0, 0, 0)]
        else:
            files[t // 30].extend(s.miroir(made, "_Gear", "_Miro"))
            groups = [(f"Neon_Gear{t:02d}", k, -out, 0, 0), (f"Neon_Miro{t:02d}", k, out, 0, 0)]
        rods = [("Barre", BARRE, -2.1 * b, 2.1 * b, 0.12 * b)]
        for e in (-1, 1):
            rods += [("Manchon", BARRE, e * 2 * b, e * out, thick), ("Bague", C, e * 2.02 * b, e * 2.12 * b, thick * 1.5)]
        tiers[t] = (GEARS[t].name, b, groups, GEARS[t].colors, rods)
    s.montage("Neon", files[0] + files[1], tiers)
    for i, objs in enumerate(files, 1):
        s.exporter(objs, os.path.join(HERE, f"entrainement_Neon60_{i}.fbx"))


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if sys.argv[-1] == "studio":
        sys.exit(studio())
    folder, view = sys.argv[sys.argv.index("--") + 1:][:2]
    path = os.path.join(folder, f"neon_{view}.png")
    if view.startswith("jeu"):
        view_jeu(construire([int(view[3:]) - 1]), path, int(view[3:]) - 1)
    elif view == "serie":
        view_serie(construire(), path)
    else:
        a, _, b = view[1:].partition("-")
        s.planche(GEARS, construire([t for t in sorted(GEARS) if int(a) <= t + 1 <= int(b or a)]), path, SKY, SUNS, "DDE4F2", back=view[0] == "d")
