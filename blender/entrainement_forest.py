# Matériel d'exercice de l'arène libre Forest (#224, #310) : ce que le joueur porte sur son dos pendant les pompes. 60 paliers
#   (T0 à T59), 60 objets tous différents (GEARS), du gland au cœur de la forêt, dessinés dans entrainement_forest_objets.py.
# Aperçu : blender -b -P blender/entrainement_forest.py -- <dossier> <vue>
# Pour Studio : blender -b -P blender/entrainement_forest.py -- studio   (entrainement_Forest60.fbx et entrainement_series.luau)
#   vue : p<a>-<b> (objets seuls, de près ; d<a>-<b> : de dos), jeu<palier>, serie (tout à la même échelle)
import os
import sys

import bmesh
import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import entrainement_forest_objets as x  # noqa: E402
import entrainement_series as s  # noqa: E402
import objets as o  # noqa: E402
from entrainement_series import Gear  # noqa: E402

LIMIT = 4000
BASE = dict(Bark="5B4030", Leaf="3E8A4A", Moss="5B9A3E", Stone="8E8F88", Dark="2A1D15", Wood="8A5A34", Lamp="FFC75A*", Glow="8CFFF0*", Rune="6BFFE0*", Cream="F0E2C6", Gold="E2AE3C!",
            Red="C8382E", White="FFF6E8", Steel="C9D3DE!", Straw="D9B45E", Twig="8A5A34", Autumn="D9772B")


def gear(name: str, draw, turn: float = 0, seat=(0, 0, 0), **colors):
    return Gear(name, draw, turn, {**BASE, **colors}, seat)


# Deux couleurs de même code ne font qu'une pièce dans Roblox : dix pièces par objet au plus.
GEARS = {n - 1: g for n, g in {
    1: gear("GLAND", x.gland, Nut="B9742F", Vein="8E5520", Cap="5E4027", Scale="7E5836", Bark="4B3626", Leaf="6F9A3C"),
    2: gear("POMME DE PIN", x.pomme_de_pin, Scale="7A4E2E", Tip="C99A62", Leaf="2F7A4A"),
    3: gear("CHAMPIGNONS LUMINEUX", x.clochettes, Cap="5A48B0", Stone="6E7078"),
    4: gear("ESCARGOT", x.escargot, 14, Skin="D9C08E", Shell="C9803A", Stripe="7A4424"),
    5: gear("NID", x.nid, Egg="7FD0CC", Speck="4A7A80", Dark="4A3324"),
    6: gear("LANTERNE DES FÉES", x.lanterne_fees, Wood="6E4A2C"),
    7: gear("CITROUILLE", x.citrouille, Skin="E27A1E", Vein="A84E12", Stem="6E8A3A"),
    8: gear("BÛCHE ET HACHE", x.buche, Heart="E0B87E", Ring="B0814A", Edge="F2F6FA!", Cap="D98A3A", Steel="7E8894!"),
    9: gear("RUCHE", x.ruche, Honey="F2A51E", Twig="B98A3E", Wood="7A4E2C"),
    10: gear("PIERRE GRAVÉE", x.pierre_gravee, Rock="5F7A78"),
    11: gear("GRAND-DUC", x.hibou, 14, Feather="8A5F3C", Wing="553823", Cream="E9D3A8", Eye="FFB52E*", Dark="1C1510", Claw="E0A83C", Bark="4E4038", Leaf="6F9A3C"),
    12: gear("PANIER DE CHAMPIGNONS", x.panier, Cap="9A6236", Gold="E8A23A"),
    13: gear("CARQUOIS DE L'ARCHER", x.carquois, 8, Leather="7A3E22", Wood="B07A44"),
    14: gear("ÉPÉE DANS LE ROCHER", x.epee, Stone="7C7F74", Grip="5A2F22"),
    15: gear("HARPE SYLVESTRE", x.harpe, 0, (0.4, 0, -0.29), Wood="A8713A", String="FFE9A0*"),
    16: gear("HÉRISSON", x.herisson, 16, (0, 0, -0.31), Skin="D9B98A", Spike="5A3E2A", Tip="C9A878"),
    17: gear("TAMBOUR DU CHAMAN", x.tambour, Skin="F0DDB4", Wood="8A4E2A", Bone="EFE6D0", Leather="6E3A20"),
    18: gear("RENARD", x.renard, 24, (0.08, 0, -0.55), Heart="E0B87E", Ring="B0814A", Fur="D9661E", Dark="241812", Eye="FFB52E*"),
    19: gear("CHARRETTE DE RONDINS", x.charrette, 28, (0.1, 0, -0.42), Heart="E0B87E", Wood="A06C3E", Cream="FFF6E8"),
    20: gear("PUITS AUX SOUHAITS", x.puits, 14, Pale="ABAA9E", Red="A8432E", Tile="C2583A", Glow="7FE8FF*", Cream="ABAA9E", Moss="3E8A4A"),
    21: gear("CANOË D'ÉCORCE", x.canoe, 14, Birch="E6DCC4", Water="4FB6DC", Wood="9A6236"),
    22: gear("ROCHER AUX CHAMPIGNONS", x.vieille(2), Rock="7C7F74", Moss="2F7A46", Cap="F0785A", Fungus="DCCB9E"),
    23: gear("SOUCHE HABITÉE", x.souche, Heart="D9AE74", Cap="D98A3A", Red="A8432E", Bark="6A4A34"),
    24: gear("SANGLIER", x.sanglier, 26, (0.12, 0, -0.41), Earth="5E4632", Fur="6B4A36", Dark="2E2019", Skin="C98A78", Tusk="F4EBD2", Eye="FFB52E*"),
    25: gear("DOLMEN", x.dolmen, 10, Slab="9A9C94", Stone="6E6456"),
    26: gear("ROULOTTE", x.roulotte, 26, (0, 0, -0.49), Paint="2F7A5E", Trim="1F5A46", Roof="C8382E", Dark="2E2A2A", Honey="E2AE3C!"),
    27: gear("ROSE AUX ÉPINES", x.rose, 0, (0, -0.03, -0.55), Red="C4122E", Petal="E02846", Stem="3F6B34", Thorn="8A5A34", Glow="DFFBFF*"),
    28: gear("OURS", x.ours, 12, (0.02, 0, -0.59), Eye="FFB52E*", Fur="6E4528", Cream="B98A5E", Claw="2A211C", Mouth="8E2F30"),
    29: gear("TRÔNE DE RACINES", x.trone, 10, Bark="6A4A34", Root="4E3728"),
    30: gear("MAISON CHAMPIGNON", x.maison_champignon, Gill="D9B98E", Wood="7A4E2C", Dark="3A2415"),
    31: gear("CARROSSE CITROUILLE", x.carrosse, 20, (0, 0, -0.55), Pale="B4B2A4", Skin="E8801F", Stem="4F7A34"),
    32: gear("ROCHER RUNIQUE", x.vieille(3), Rock="3C4641", Moss="4E8B3A", Rune="4DFFD2*"),
    33: gear("PONT MOUSSU", x.pont, 14, Pale="B4B2A4", Water="6FD4F0*", Stone="85867E"),
    34: gear("GRAND CERF", x.cerf, 20, (0, 0, 0.025), Fur="8A5A36", Antler="E8D8B4", Stone="6E7078"),
    35: gear("MOULIN À EAU", x.moulin, 14, Pale="ABAA9E", Water="5FC4E8", Wood="6E4A2C", Stone="7C7F74", Plaster="F0E2C6", White="F0E2C6", Moss="3E8A4A", Twig="6E4A2C", Dark="5B4030"),
    36: gear("SERRE DES ELFES", x.serre, Pale="DAD4C2", Red="E85A8A"),
    37: gear("MONTGOLFIÈRE", x.montgolfiere, 8, Leaf="4F9A45", Lime="A8C84A", Autumn="E08A2E"),
    38: gear("SAULE PLEUREUR", x.saule, Lime="8CC24A", Water="5FC4E8", Petal="F29AC0", Leaf="5AA04A", Cream="FFF6E8"),
    39: gear("CABANE DANS L'ARBRE", x.cabane, 14, Lime="7FB548", Plank="B58452", Roof="8A4A32", Leaf="3E8A4A"),
    40: gear("PORTAIL DES FÉES", x.portail, 10, Root="4B3626", Veil="7A4FD8*", Glow="E6B8FF*", Petal="F29AC0", Bark="6E4E36"),
    41: gear("TERRIER DANS LA COLLINE", x.terrier, 8, Pale="C2B9A2", Door="2F7A4A", Stone="6E5A48", Leaf="3E7A3A", Bark="8A5A34"),
    42: gear("ROCHER AUX CRISTAUX", x.vieille(4), Rock="4A4458", Moss="4E8B3A", Gem="A45BFF*", Leaf="3E7A3A", Bark="4B3626"),
    43: gear("CERCLE DE PIERRES", x.cromlech, 0, Slab="9A9C94", Earth="6E5A48", Pale="B4B2A4"),
    44: gear("LOUP HURLANT", x.loup, 6, Moon="F2EBC8*", Crater="D8CBA0*", Fur="5E6878", Cream="C9D0D8", Stone="565E6A", Rune="8CC8FF*"),
    45: gear("TOUR DE GUET", x.tour_guet, 18, Plank="B58452", Thatch="B88F42", Moss="3E8A4A", Dark="5B4030", Cream="D9B45E"),
    46: gear("OBSERVATOIRE", x.observatoire, 14, Pale="C9C6B8", Stone="8E8F88", Dome="35527E"),
    47: gear("TEMPLE OUBLIÉ", x.temple, 12, Slab="9A967E", Pale="B8B396", Stone="7A7662", Earth="5E4C3C"),
    48: gear("CERISIER GÉANT", x.cerisier, 0, Petal="E07FAE", Bloom="F9BCD6", Bark="4E342C", Stone="6E7078", Pale="B4B2A4"),
    49: gear("GRANDE CASCADE", x.cascade, 6, Stone="6E7470", Cliff="858B84", Water="5FC4E8", Veil="7A6FE0"),
    50: gear("DRAGON DE MOUSSE", x.dragon, 56, Skin="4A6B4A", Belly="C9BE8A", Claw="EDE3C4", Leaf="6FA83C", Stone="6E7078", Bark="5B4030", Dark="1C2418"),
    51: gear("VILLAGE PERCHÉ", x.village, 6, Plank="B58452", Thatch="A8743A", Lime="7FB548", Red="A8432E", Bark="6A4A34", Dark="6A4A34"),
    52: gear("MONT VERT", x.vieille(5), Rock="667A5C", Moss="5B9A3E", Bark="4B3626", Leaf="2F7040", Water="9EF5E6*"),
    53: gear("PALAIS DES ELFES", x.palais, 0, Pale="EFE9DA", Roof="2F8F86", Leaf="4F9A45"),
    54: gear("GALION DES BOIS", x.galion, 24, Plank="A06C3E", Leaf="6FB03C", Lime="A8D05A", Foliage="2F7040", Dark="5B4030"),
    55: gear("TORTUE-MONDE", x.tortue, 16, (0, 0, 0.035), Skin="6E8A5E", Plate="8A7048", Water="5FC4E8", Shell="5B4030", Plank="8A7048", Dark="5B4030"),
    56: gear("CHÂTEAU DES RACINES", x.chateau, 12, Slab="8E8F94", Pale="AEB0B2", Roof="3E5A8E", Bark="5B4030", Stone="8E8F94", Wood="5B4030", Moss="3E8A4A"),
    57: gear("BALEINE CÉLESTE", x.baleine, 0, (-0.3, 0, 0), Skin="3F6F9A", Belly="D8E6EE", Dark="14202C", Leaf="2F7A4A", Cloud="F2F7FF"),
    58: gear("CITÉ DES ELFES", x.cite, 0, Pale="EFE9DA", Roof="2F8F86", Water="6FD4F0", Stone="7C8088", White="EFE9DA"),
    59: gear("ARBRE-MONDE", x.vieille(6), Rock="7A6242", Bark="4A2E18", Leaf="F0C040", Moss="C89A3A", Water="FFF4C8*"),
    60: gear("CŒUR DE LA FORÊT", x.vieille(7), Rock="4A5658", Bark="6E5238", Leaf="35C99A", Moss="3FA05A", Gem="B78CFF*", Cap="FF8A5A*", Water="C8FBFF*", Fungus="DCCB9E"),
}.items()}


def peindre(made):
    """Peinture validée du 60e palier : une couleur par facette (entrainement.paint), aucun triangle en plus."""
    import entrainement as e
    home, names = o.T((0, e.GAP * 7, 0)), [obj.name for obj in made.objs]
    for obj in made.objs:
        obj.data.transform(home)
        obj.name = "Peint_T7" + obj.name.split("59")[1]
    e.paint(made.objs, 1.0)
    for obj, name in zip(made.objs, names):
        obj.data.transform(home.inverted())
        obj.data.materials[0] = e.material(obj.name.split("_T7")[1], "peint")
        obj.name = name


def construire(tiers=None):
    built = s.build(GEARS, "Forest_Gear", LIMIT, tiers)
    if 59 in built:
        peindre(built[59])
    return built


def wide(tier: int) -> float:
    """Taille perçue, en studs : celle des pierres validées en décembre (+ 1,2 stud par palier)."""
    return 104 if tier == 59 else 1.3 + 1.25 * tier


def scale(made, tier: int) -> float:
    return wide(tier) / s.size(made)


def body(tier: int) -> float:
    return 1 + 0.3 * tier / 59


def pose(built, tier: int, m):
    """L'objet sur le dos du joueur en pompe, tête loin de la caméra. Renvoie (largeur, hauteur)."""
    k, made = scale(built[tier], tier), built[tier]
    s.copy(made, m @ Matrix.Scale(k, 4))
    bm = bmesh.new()
    for c, size in (((0, -0.1, -0.5), (2, 2, 1)), ((0, 1.5, -0.35), (1.2, 1.2, 1.2)), ((-0.52, -2.1, -0.65), (0.96, 2, 0.95)), ((0.52, -2.1, -0.65), (0.96, 2, 0.95)),
                    ((-1.45, 0.5, -1.2), (0.85, 0.85, 1.9)), ((1.45, 0.5, -1.2), (0.85, 0.85, 1.9))):
        o.box(bm, c, size)
    s.solid(bm, "F0762E", m @ Matrix.Scale(body(tier), 4))
    return k * (made.high.x - made.low.x), k * made.high.z


SUNS = (((52, 0, -35), 3.2, (1, 0.95, 0.85)), ((60, 0, 55), 1.1, (0.8, 0.9, 1)))
SKY = (0.42, 0.5, 0.46)


def view_jeu(built, path: str, tier: int):
    """Comme en jeu : recul de ExerciseView (moitié de la taille + 10, plus 1,4 fois la hauteur du centre)."""
    w, h = pose(built, tier, o.I)
    ground, trees = bmesh.new(), bmesh.new()
    floor = -2.2 * body(tier)
    o.lathe(ground, [(floor - 1, 0), (floor - 1, 300), (floor, 300), (floor, 0)], segs=48)
    for i in range(40):  # premiers arbres, à 95 studs du centre
        a = o.rot("Z", 9 * i + 4) @ o.T((95 + 14 * (i % 3), 0, floor))
        o.lathe(trees, [(0, 0), (0, 2.4), (14, 2), (14, 8), (30, 5.5), (30, 7), (52, 0)], a, 7)
    s.solid(ground, "6E8F4E")
    s.solid(trees, "3B5F44")
    far = max(12, max(w, h) / 2 + 10 + 1.4 * h / 2)
    s.studio(1400, 788, SKY, SUNS)
    s.shot(path, (0, -far * 0.97, h * 0.3 + far * 0.22), (0, 0, h * 0.3), 21)


def view_serie(built, path: str):
    at, high = 0.0, 0.0
    for tier in built:
        k, made = scale(built[tier], tier), built[tier]
        at += max(2, -made.low.x * k) + 2
        high = max(high, pose(built, tier, o.T((at, 0, 0)))[1])
        at += max(2, made.high.x * k) + 2
    s.studio(2200, round(2200 * (high + 8) / at), SKY, SUNS)
    s.shot(path, (at / 2, -800, high / 2 + 60), (at / 2, 0, high / 2 - 1), ortho=at)


def studio():
    built = construire()
    objs = [x for made in built.values() for x in made.objs]
    from entrainement import COLORS
    peint = {c: "FFFFFF" + "*" * (COLORS[c][3] > 0) for c in COLORS}  # ses couleurs sont dans le maillage
    s.montage("Forest", objs, {t: (GEARS[t].name, body(t), [(f"Forest_Gear{t:02d}", scale(made, t), 0, 0, 0)], peint if t == 59 else GEARS[t].colors, [])
                               for t, made in built.items()})
    s.exporter(objs, os.path.join(HERE, "entrainement_Forest60.fbx"))


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if sys.argv[-1] == "studio":
        sys.exit(studio())
    folder, view = sys.argv[sys.argv.index("--") + 1:][:2]
    path = os.path.join(folder, f"forest_{view}.png")
    if view.startswith("jeu"):
        view_jeu(construire([int(view[3:]) - 1]), path, int(view[3:]) - 1)
    elif view == "serie":
        view_serie(construire(), path)
    else:
        a, _, b = view[1:].partition("-")
        s.planche(GEARS, construire([t for t in sorted(GEARS) if int(a) <= t + 1 <= int(b or a)]), path, SKY, SUNS, "1E2A20", back=view[0] == "d")
