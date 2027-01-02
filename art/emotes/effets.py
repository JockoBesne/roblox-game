"""Écrit assets/Cosmetics/Emotes/<Id>.model.json : les effets des emotes rares et plus (les communes ne sont qu'un geste).
Usage : python art/emotes/effets.py
Contrat lu par Controllers/EmoteFx : un Folder (attribut Boucle : moment où la boucle commence) qui contient
  des Attachments, chacun posé sur la partie de son attribut Part (HumanoidRootPart par défaut : sol à -3, avant = -Z, donc vers la caméra) ;
  dans chaque Attachment, des émetteurs, lumières et sons avec un attribut Quand (JSON, en secondes de l'emote) :
    {"salves": [[t, n], ...]} éclate n particules (ou lance le son) à t ; {"marches": [[a, b], ...]} allumé de a à b ;
  des Parts (balle géante, sabre), posées et animées par Controllers/EmoteScenes.
Règle : le spectacle est derrière lui (+Z) ou autour ; le visage et le geste restent toujours lisibles."""
import json
import os

from gestes import EMOTES

ICI = os.path.dirname(os.path.abspath(__file__))
IMAGES = json.load(open(os.path.join(ICI, "images.json"), encoding="utf-8"))  # nom du dessin, de l'objet ou du son -> adresse Roblox
SOL = -2.88
DUR = ((0, 0), (0.8, 0), (1, 1))  # net jusqu'au bout


def suite(points):
    return {"NumberSequence": {"keypoints": [{"time": p[0], "value": p[1], "envelope": p[2] if len(p) > 2 else 0} for p in points]}}


def plage(q):
    return {"NumberRange": list(q)}


def rgb(h):
    return [round(int(h[i:i + 2], 16) / 255, 3) for i in (0, 2, 4)]


def degrade(c, c2=None):
    return {"ColorSequence": {"keypoints": [{"time": 0, "color": rgb(c)}, {"time": 1, "color": rgb(c2 or c)}]}}


def quand(salves=(), marches=()):
    return {"Quand": json.dumps({"salves": [list(s) for s in salves], "marches": [list(m) for m in marches]}, separators=(",", ":"))}


def E(nom, img, salves=(), marches=(), rate=0, vie=(0.3, 0.4), taille=((0, 1), (1, 1)), transp=((0, 0), (1, 1)), c="ffffff", c2=None, br=1, le=0, z=0, rot=(0, 0), rs=(0, 0),
      vit=(0.001, 0.001), etal=0, acc=0, drag=0, squash=0, grille=1, ips=None, fixe=False, file=False, plat=False, tunnel=False, suit=False, vers="Front"):
    """Une couche (mêmes réglages que art/trainees/effets.py). taille = demi-largeur ; z négatif = derrière le corps ; plat = posé au sol ;
    file = couché dans le sens du vol ; tunnel = face à sa course ; ips = planche en boucle ; fixe = une case au hasard ; suit = reste sur lui."""
    p = {
        "Enabled": False, "Rate": rate, "Texture": IMAGES[img], "Lifetime": plage(vie), "Size": suite(taille), "Transparency": suite(transp), "Color": degrade(c, c2),
        "Brightness": br, "LightEmission": le, "LightInfluence": 0, "ZOffset": z, "Rotation": plage(rot), "RotSpeed": plage(rs), "Speed": plage(vit),
        "SpreadAngle": list(etal) if isinstance(etal, tuple) else [etal, etal], "Drag": drag, "Squash": suite(((0, squash), (1, squash))), "Acceleration": [0, acc, 0], "LockedToPart": suit,
        "EmissionDirection": "Top" if plat else vers, "Orientation": "VelocityPerpendicular" if plat or tunnel else "VelocityParallel" if file else "FacingCamera",
    }
    if grille > 1:
        boucle = bool(ips) or fixe
        p.update(FlipbookLayout=f"Grid{grille}x{grille}", FlipbookMode="Loop" if boucle else "OneShot", FlipbookStartRandom=boucle, FlipbookBlendFrames=False)
        if boucle:
            p["FlipbookFramerate"] = plage((ips or 0, ips or 0))
    return {"name": nom, "className": "ParticleEmitter", "properties": p, "attributes": quand(salves, marches)}


def point(nom, xyz, couches=(), part=None):
    a = {"name": nom, "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": list(xyz), "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}, "children": list(couches)}
    if part:
        a["attributes"] = {"Part": part}
    return a


def son(nom, volume, salves=((0, 1),), portee=70):
    """Entendu dans le décor : fort à côté de lui, plus rien au-delà de `portee` studs."""
    return point("Son", (0, 0, 0), [{"name": nom, "className": "Sound", "attributes": quand(salves), "properties": {"SoundId": IMAGES["Son" + nom], "Volume": volume, "RollOffMode": "InverseTapered", "RollOffMinDistance": 14, "RollOffMaxDistance": portee}}])


def lumiere(c, marches, force=2.5, portee=16):
    return {"name": "Lumiere", "className": "PointLight", "attributes": quand(marches=marches), "properties": {"Color": rgb(c), "Brightness": force, "Range": portee, "Enabled": False, "Shadows": False}}


# Roblox recentre un objet publié : `Offset` lui rend sa place (le centre de art/emotes/objets/<Nom>.obj).
CENTRES = {"TemariHaut": (0, 2.75, 0), "TemariBas": (0, -2.75, 0), "Katana": (-0.0184, 0.825, 0), "Fourreau": (-0.1004, 1.42, 0),
           "RoiSocle": (0.0, 1.1202, 0.0), "RoiFut": (-0.0118, 3.024, 0.0475), "RoiCol": (0.0, 4.8948, 0.0), "RoiTete": (0.0404, 6.8126, 0.0), "Pion": (0.0, 1.525, 0.0)}


def objet(nom, taille, maille, image="TemariPeau1"):
    return {"name": nom, "className": "Part", "properties": {"Size": list(taille), "Anchored": True, "CanCollide": False, "CanTouch": False, "CanQuery": False, "Transparency": 1, "Material": "SmoothPlastic"},
            "children": [{"name": "Forme", "className": "SpecialMesh", "properties": {"MeshType": "FileMesh", "MeshId": IMAGES[maille], "TextureId": IMAGES[image], "Offset": list(CENTRES[maille])}}]}


def gouttes(**plus):
    return dict(dict(img="Etincelle1", file=True, squash=-1.2, vit=(5, 12), etal=180, drag=3, transp=((0, 0), (0.7, 0), (1, 1)), vie=(0.25, 0.5), taille=((0, 0.2, 0.07), (1, 0.04)), br=2.5, le=0.8), **plus)


def onde(nom, c, taille, salves, vie=0.4, **q):
    return E(nom, "OndeChoc1", salves, vie=(vie, vie), taille=((0, 0.6), (0.4, taille * 0.76), (1, taille)), plat=True, grille=4, c=c, rot=(-180, 180), **{"z": 0.4, "br": 2.5, "le": 0.5, **q})


def nuage(c, **q):
    return dict(dict(img="BrumeRare1", grille=4, ips=14, rot=(-180, 180), rs=(-60, 60), c=c, vie=(0.4, 0.7), vit=(5, 10), etal=(0, 180), drag=5, taille=((0, 0.5), (1, 1.5)), transp=((0, 0.2), (0.5, 0.4), (1, 1))), **q)


def flamme(taille, c, c2, **q):
    return dict(dict(img="FlammeRare1", grille=4, vers="Top", vit=(0.5, 2), rot=(-12, 12), vie=(0.4, 0.6), taille=((0, taille, taille * 0.12), (1, taille * 1.2, taille * 0.12)), transp=((0, 0.05), (0.75, 0.1), (1, 1)), c=c, c2=c2, br=2, le=0.5), **q)


def fumee(taille, **q):
    return dict(dict(img="FumeeCendre1", grille=4, rot=(-180, 180), rs=(-30, 30), vie=(1.4, 2), vit=(0.6, 1.6), vers="Top", etal=20, taille=((0, taille * 0.4), (0.3, taille), (1, taille * 1.3)), transp=((0, 1), (0.12, 0.15), (0.65, 0.2), (1, 1))), **q)


def glint(nom, taille, salves, c="ffffff", vie=0.34, **q):
    return E(nom, "EclatDiamant1", salves, vie=(vie, vie), taille=((0, 0), (0.3, taille), (1, 0)), transp=((0, 0), (1, 0)), c=c, br=3, le=0.8, suit=True, rs=(90, 90), **{"z": 1, **q})


OEIL = (0.24, 0.12, -0.62)  # l'oeil droit, dans le repère de la tête


# ------------------------------------------------------------------ RARES : + un son, + un seul accent
def too_cool(r):  # l'éclat au coin de l'oeil et le souffle du « hmph »
    h = r["Hmph"]
    return [son("TooCool", 0.42),
            point("Oeil", OEIL, [glint("Eclat", 2.8, [(h + 0.06, 1), (h + 2.6, 1)], "dff6ff", 0.5), E("Etincelles", salves=[(h + 0.1, 8), (h + 2.65, 5)], **gouttes(c="ffffff", c2="7fd8ff", vit=(5, 10), z=1))], "Head"),
            point("Bouche", (0, -0.28, -0.6), [E("Souffle", salves=[(h, 3)], **nuage("ffffff", etal=12, vit=(5, 7), vie=(0.35, 0.5), taille=((0, 0.3), (1, 1.1)), z=0.5))], "Head")]


def hype_horn(r):  # les ondes de la trompe, de plus en plus grandes
    a, b, c, fin = r["Coup1"], r["Coup2"], r["Coup3"], r["Fin"]
    ondes = lambda t: dict(img="OndeBasse1", grille=2, ips=16, tunnel=True, vit=(8, 8), drag=1.5, vie=(0.5, 0.5), taille=((0, 0.3), (1, t)), transp=((0, 0), (0.5, 0.1), (1, 1)), rot=(-180, 180), br=2, le=0.4)
    return [son("HypeHorn", 0.45),
            point("Trompe", (0, -0.25, -1.0), [
                E("Ondes", salves=[(a, 1), (b, 1)], c="ffc22e", **ondes(1.9)), E("GrandesOndes", marches=[(c, fin)], rate=7, c="ffd75e", c2="ff7a2a", **ondes(2.8)),
                E("Eclats", salves=[(a, 5), (b, 5), (c, 8), (c + 0.4, 6), (c + 0.8, 6)], **gouttes(c="fff3c0", c2="ffb020", etal=42, vit=(9, 17)))], "Head"),
            point("Sol", (0, SOL, 0), [onde("Onde", "ffc22e", 4.2, [(c, 1)])])]


def villain(r):  # deux yeux rouges s'ouvrent derrière lui, puis tout éclate
    o, e = r["Oeil"], r["Eclate"]
    SANG = "ff2a3c"
    return [son("VillainArc", 0.42, [(0.8, 1)]),
            point("Oeil", (0.26, 0.12, -0.75), [glint("Lueur", 1.3, [(o, 1)], SANG, 0.5), E("Braise", salves=[(o, 5)], **gouttes(c="ffb0b0", c2=SANG, vit=(2, 5), z=1))], "Head"),
            point("Ombre", (0, 3.1, 1.6), [
                E("Yeux", "YeuxCorbeau1", [(o + 0.1, 1)], vie=(3.4, 3.4), taille=((0, 3.4), (0.3, 3.8), (1, 4.2)), transp=((0, 0), (1, 0)), grille=4, c=SANG, br=3, le=0.2, z=-2.4, suit=True)]),
            point("Corps", (0, -0.4, 0.5), [
                E("Fumee", salves=[(e, 4)], marches=[(o, e + 1.6)], rate=3, **fumee(2.7, z=-1.6)),
                E("Foudre", "EclairRare2Grands", [(e, 3), (e + 0.35, 2), (e + 0.8, 2)], vie=(0.12, 0.22), taille=((0, 2.8), (1, 2.9)), transp=((0, 0), (1, 0)), grille=2, fixe=True, rot=(-180, 180), c=SANG, br=3, le=0.4, z=-1),
                E("Etincelles", salves=[(e, 12)], **gouttes(c="ffc0b0", c2=SANG, vit=(8, 17), acc=5))]),
            point("Sol", (0, SOL, 0), [onde("OndeNoire", "0c0208", 6, [(e, 1)], 0.5, z=0.3, br=1, le=0), onde("Onde", SANG, 5.2, [(e, 1)])])]


def above(r):  # l'air se pose en cercles sous lui, des cailloux montent
    d, g = r["Decolle"], r["Regard"]
    a, b = EMOTES["AboveYou"].boucle
    return [son("AboveYou", 0.53),
            point("Sol", (0, SOL, 0), [
                onde("Onde", "c9b8ff", 4.4, [(d, 1)]),
                E("Cercles", "OndeJade1", marches=[(d + 0.4, b + 1)], rate=0.9, vie=(1.9, 1.9), taille=((0, 0.7), (1, 3.5)), transp=((0, 1), (0.15, 0.15), (0.6, 0.45), (1, 1)), plat=True, z=0.3, c="ffffff", c2="9f86ff", br=2, le=0.4)]),
            point("Pieds", (0, -2.5, 0), [E("Brume", salves=[(d, 7)], **nuage("e6deff")),
                E("Cailloux", "Caillou1", [(d, 5)], [(d, b + 1)], 2.6, vie=(1.6, 2.4), vit=(1.4, 2.6), etal=(58, 180), vers="Top", drag=0.4, taille=((0, 0.02), (0.15, 0.24, 0.09), (0.85, 0.2, 0.07), (1, 0)), transp=((0, 0), (1, 0)), grille=2, fixe=True, rot=(-180, 180), rs=(-90, 90), c="b8aee0", c2="efeaff")]),
            point("Oeil", OEIL, [glint("Eclat", 1.2, [(g, 1), (a + 4, 1)], "e2d8ff")], "Head")]


def farmer(r):  # l'aura tombe en chiffres, au rythme de la danse
    a, b, c = r["Aura1"], r["Aura2"], r["Aura3"]
    texte = lambda t, **q: dict(dict(img="AuraTextes1", grille=2, fixe=True, vie=(0.9, 0.9), vit=(2.4, 2.4), drag=1.6, vers="Top", taille=((0, 0.2), (0.12, t * 1.2), (0.22, t), (0.8, t), (1, t * 0.9)), transp=((0, 0), (0.75, 0), (1, 1)), z=1.5), **q)
    pluie = lambda s: E("Eclats", salves=s, **gouttes(c="fffbe0", c2="ffc93c", vit=(6, 12), etal=60, vers="Top", acc=-14))
    return [son("AuraFarmer", 0.55),
            point("Droite", (2.5, 0.9, 0), [E("Texte", salves=[(a, 1)], **texte(1.5)), pluie([(a, 6)])]), point("Gauche", (-2.5, 1.2, 0), [E("Texte", salves=[(b, 1)], **texte(1.5)), pluie([(b, 6)])]),
            point("Haut", (0, 2.9, 0), [E("Texte", salves=[(c, 1)], **texte(2)), pluie([(c, 9)])]),
            point("Sol", (0, SOL, 0), [onde("Onde", "ffd85a", 3.6, [(a, 1), (b, 1)], z=0.3), onde("GrandeOnde", "ffb21e", 5, [(c, 1)], z=0.35)])]


# ------------------------------------------------------------------ ÉPIQUES : + toute une scène autour de lui
def power_up(r):
    a, p, cri, calme = r["Appui"], (r["Palier1"], r["Palier2"], r["Palier3"]), r["Cri"], r["Calme"]
    fin = EMOTES["PowerUp"].boucle[1] + 1
    BLEU, CLAIR = "2f7dff", "a8ecff"
    foudre = lambda g, t, **q: dict(dict(img="EclairRare2Planche" if g == 4 else "EclairRare2Grands", grille=g, fixe=True, vie=(0.1, 0.2), taille=((0, t, t * 0.25), (1, t, t * 0.25)), transp=((0, 0), (1, 0)), rot=(-180, 180), c="e8fbff", c2="4fb4ff", br=3.5, le=0.5), **q)
    fissure = lambda nom, t, s, v: E(nom, "FissureSol1", s, vie=(v, v), taille=((0, t * 0.3), (0.05, t), (1, t)), transp=((0, 0), (0.7, 0), (1, 1)), plat=True, z=0.2, rot=(-180, 180), br=1.2)
    brasier = lambda t, *couches: point("Base", (0, SOL + 0.88 * t, 0.2), couches)
    return [son("PowerUp", 0.8), son("PowerUpBoucle", 0.22, [(6.5, 1)], 45),
            point("Sol", (0, SOL, 0), [
                fissure("Fissures", 2.4, [(a, 1), (p[0], 1)], 2.2), fissure("GrandesFissures", 5.6, [(cri, 1)], 3.2), fissure("FissuresMoyennes", 3.7, [(p[1], 1), (p[2], 1)], 1.6),
                onde("Onde", CLAIR, 4.6, [(a, 1), (p[0], 1), (p[1], 1), (p[2], 1)]), onde("OndeNoire", "030a24", 12, [(cri, 1)], 0.6, z=0.25, br=1, le=0), onde("GrandeOnde", CLAIR, 10.5, [(cri, 1), (cri + 0.22, 1)], 0.55, br=3),
                E("Tourbillon", "VentCorps1", marches=[(p[0], cri), (cri, calme)], rate=5, vie=(0.4, 0.5), taille=((0, 3.4), (1, 1.4)), transp=((0, 1), (0.3, 0.2), (1, 1)), plat=True, grille=4, z=0.35, c=CLAIR, br=2, le=0.4, rot=(-180, 180), rs=(200, 260))]),
            point("Pieds", (0, -2.5, 0), [
                E("Poussiere", salves=[(a, 7), (p[0], 4), (p[1], 5), (p[2], 5), (cri, 14)], marches=[(cri, calme)], rate=12, **nuage("c6d6f0", vit=(8, 15), taille=((0, 0.6), (1, 1.9)))),
                E("Cailloux", "Caillou1", [(p[0], 4), (p[1], 5), (p[2], 6)], [(p[0], calme)], 9, vie=(0.8, 1.3), vit=(2, 5), etal=(68, 180), vers="Top", drag=0.6, acc=6, taille=((0, 0.02), (0.12, 0.3, 0.12), (1, 0.18, 0.08)), transp=DUR, grille=2, fixe=True, rot=(-180, 180), rs=(-160, 160), c="7c88a8", c2="9fb4dc")]),
            brasier(2.9, E("Flammes", marches=[(0.85, p[1])], rate=9, **flamme(2.9, "8fd8ff", BLEU, z=-1.4, br=1.5, le=0.3))), brasier(4.2, E("FlammesHautes", marches=[(p[1], cri)], rate=11, **flamme(4.4, "8fd8ff", BLEU, z=-1.5, vit=(1, 3), br=1.5, le=0.3))),
            brasier(7, E("Brasier", salves=[(cri, 4)], marches=[(cri, calme)], rate=13, **flamme(7.4, "5fb8ff", "1f5cff", z=-1.8, vit=(2, 5), br=1.4, le=0.25)), E("Coeur", marches=[(cri, calme)], rate=6, **flamme(4.6, "e8fbff", "6fd0ff", z=-1.4, vit=(1, 3), br=1.8, le=0.4))),
            brasier(4, E("Aura", marches=[(calme, fin)], rate=9, **flamme(4, "8fd8ff", BLEU, z=-1.4, vit=(0.6, 1.8), br=1.5, le=0.3))),
            point("Dos", (0, 0.2, 0.6), [
                E("Ombre", marches=[(p[0], cri)], rate=3.4, **fumee(3.6, z=-2.4)), E("OmbreHaute", salves=[(cri, 3)], marches=[(cri, calme)], rate=4, **fumee(7, z=-3, vit=(4, 7), vie=(0.9, 1.3))), E("Flash", "MangaEclipse1", [(cri, 1)], vie=(0.26, 0.26), taille=((0, 3), (0.3, 8.5), (1, 9.5)), transp=((0, 0), (0.55, 0), (1, 1)), z=-2, c="dff8ff", br=1.6, le=0.3, rot=(-40, 40))]),
            point("Corps", (0, -0.2, 0), [
                E("Foudre", marches=[(p[0], cri)], rate=8, **foudre(4, 2.3, z=0.6)), E("GrandeFoudre", salves=[(p[0], 1), (p[1], 2), (p[2], 3), (cri, 6)], marches=[(cri, calme)], rate=13, **foudre(2, 4.6, z=0.5, c="ffffff", c2="d8f4ff")), E("Reste", marches=[(calme, fin)], rate=3.2, **foudre(4, 1.7)),
                E("Etincelles", salves=[(p[0], 6), (p[1], 8), (p[2], 10), (cri, 26)], **gouttes(c="ffffff", c2="58b8ff", vit=(12, 28), acc=8)), E("Lucioles", marches=[(calme - 0.6, fin)], rate=7, **gouttes(c="ffffff", c2="6fc6ff", vers="Top", vit=(2, 5), etal=60, drag=0.4, vie=(0.6, 1.1))),
                lumiere("8fd4ff", [(cri, calme)], 0.5, 15), dict(lumiere("5fa8ff", [(p[0], cri), (calme, fin)], 0.35, 11), name="LumiereDouce")])]


def dont_look(r):
    t0, b1, b2 = r["Pichenette"], r["Boum"], r["Boum2"]
    d, f = EMOTES["DontLookBack"].boucle
    FEU, JAUNE = "ff6a14", "ffe08a"
    boule = lambda nom, t, s, v=1.05, **q: E(nom, "Explosion1", s, vie=(v, v * 1.12), taille=((0, t * 0.55), (0.12, t), (1, t * 1.18)), transp=((0, 0), (1, 0)), grille=4, br=1.15, vers="Top", vit=(1.5, 2.5), rot=(-25, 25), **q)
    pierre = dict(img="Caillou1", grille=2, fixe=True, vers="Top", etal=(58, 180), acc=-52, rot=(-180, 180), rs=(-500, 500), c="4a3c40", c2="7a6258", transp=DUR)
    foyer = lambda x, z, t, n: point("Foyer", (x, SOL + 0.88 * t, z), [E("Feu", salves=[(b1 + 0.5, 2)], marches=[(b1 + 0.5, f + 1)], rate=n, **flamme(t, "ffb347", "ff4408", vie=(0.5, 0.75), vit=(0.5, 1.8), br=1.5, le=0.25))])
    colonne = lambda x, z: point("Colonne", (x, 0.5, z), [E("Fumee", salves=[(b1 + 0.7, 2)], marches=[(b1 + 1, f + 1)], rate=1.3, **fumee(6.5, vit=(3, 6), vie=(2, 2.8), z=-1))])
    return [son("DontLookBack", 1, portee=110), son("DontLookBackBoucle", 0.7, [(d, 1)], 50),
            point("Mecheron", (1.5, 1.3, 0), [E("Meche", marches=[(t0, b1)], rate=60, **gouttes(c="fff0b0", c2=FEU, vit=(1, 4), vie=(0.2, 0.4))), E("Point", "EclatDiamant1", marches=[(t0, b1)], rate=20, vie=(0.08, 0.1), taille=((0, 0.8, 0.25), (1, 0.6)), transp=((0, 0), (1, 0)), c="ffd890", br=3, le=0.8), lumiere(FEU, [(t0, b1)], 0.6, 6)]),
            point("Centre", (0, 3.2, 11.5), [
                E("Flash", "MangaEclipse1", [(b1, 1)], vie=(0.2, 0.2), taille=((0, 8), (0.4, 17), (1, 18)), transp=((0, 0), (0.6, 0), (1, 1)), c="fff3cc", br=1.8, le=0.4, z=1, rot=(-40, 40)),
                boule("Boule", 13, [(b1, 1)], 1.35), E("Etincelles", salves=[(b1, 26), (b2, 14)], **gouttes(c="fff3c0", c2=FEU, vit=(24, 48), drag=2, acc=-14, vie=(0.6, 1.2), taille=((0, 0.42, 0.14), (1, 0.08)))),
                E("Pierres", salves=[(b1, 13), (b2, 6)], vie=(1, 1.6), vit=(26, 44), taille=((0, 1.1, 0.5), (1, 0.9, 0.4)), **pierre),
                E("Braises", marches=[(b1 + 0.4, f + 1)], rate=11, **gouttes(c="ffd27a", c2=FEU, vers="Top", vit=(3, 8), etal=75, drag=0.3, acc=1.5, vie=(1.3, 2.2), taille=((0, 0.16, 0.07), (1, 0.03))))]),
            point("Gauche", (-9, 1.5, 12), [boule("Boule", 8.4, [(b1 + 0.16, 1), (b2 + 0.13, 1)])]), point("Droite", (9, 2, 13), [boule("Boule", 9, [(b1 + 0.3, 1), (b2, 1)])]), point("Haut", (1.5, 11, 14), [boule("Boule", 8, [(b1 + 0.42, 1)])]),
            foyer(-7, 9, 3, 5), foyer(1.5, 12.5, 4.4, 5), foyer(7.5, 10, 3.4, 5), colonne(-4.5, 12), colonne(5.5, 13.5),
            point("SolLoin", (0, SOL, 10.5), [onde("Onde", JAUNE, 17, [(b1, 1)], 0.6, br=3), onde("OndeNoire", "140804", 14, [(b1 + 0.05, 1)], 0.7, z=0.2, br=1, le=0),
                E("Fissures", "FissureSol1", [(b1, 1)], vie=(7.6, 7.6), taille=((0, 3), (0.01, 7), (1, 7)), transp=((0, 0), (0.85, 0), (1, 1)), plat=True, z=0.15, c="ff9a4a", br=1.6)]),
            point("Souffle", (0, -1.2, 4), [  # le vent le dépasse, lui ne bouge pas
                E("Vent", marches=[(b1 + 0.08, b1 + 0.5), (b2 + 0.1, b2 + 0.3)], rate=34, **gouttes(c="fff0d8", c2="ffb070", vit=(38, 55), etal=16, drag=0.6, vie=(0.25, 0.4), taille=((0, 0.24, 0.08), (1, 0.1)), le=0.4)),
                E("Poussiere", salves=[(b1 + 0.1, 12)], **nuage("d8b898", vit=(16, 26), etal=(22, 60), drag=2.5, taille=((0, 0.8), (1, 2.4)), vie=(0.5, 0.8), z=-0.5))]),
            point("Lueur", (0, 2, 9), [lumiere("ff9a48", [(b1, f + 1)], 0.5, 24)])]


# où chaque balle s'arrête (repère du joueur) ; la première est au bout de son doigt
BALLES = [(2.96, 1.03, -1.85), (-2.7, 2.2, -0.6), (2.7, -1.6, -0.4), (-2.2, -1.1, -2.0), (2.2, 3.2, 0.4), (-0.3, 3.9, 1.6)]


def untouchable(r):
    t = r["Touche"]
    GLACE, CYAN = "ffffff", "7fe6ff"
    ride = dict(img="OndeJade1", vie=(0.7, 0.7), transp=((0, 0), (0.4, 0.1), (1, 1)), c=GLACE, c2=CYAN, br=2.6, le=0.5, z=-0.4)
    points = [point(f"Balle{i}", p, [E("Ride", salves=[(r[f"Balle{i}"], 1)], taille=((0, 0.6), (1, 2.5)), **ride), glint("Eclat", 1.6, [(r[f"Balle{i}"], 1)], "d8f8ff", 0.26, z=1.2),
                                     E("Fremit", marches=[(r[f"Balle{i}"] + 0.2, t)], rate=1.1, taille=((0, 0.85), (1, 1.4)), **dict(ride, vie=(0.9, 0.9), transp=((0, 1), (0.2, 0.35), (1, 1))))]) for i, p in enumerate(BALLES, 1)]
    return points + [
        son("Untouchable", 0.8, [(0.65, 1)]),
        point("Doigt", BALLES[0], [
            E("Choc", "OndeChoc1", [(t, 1), (t + 0.07, 1)], vie=(0.36, 0.42), taille=((0, 0.5), (1, 5)), grille=4, c=CYAN, br=3, le=0.6, rot=(-180, 180), z=0.5), glint("Flash", 4.5, [(t, 1)], "ffffff", 0.24, z=1.4),
            E("Etincelles", salves=[(t, 18)], **gouttes(c="ffffff", c2=CYAN, vit=(14, 30)))]),
        point("Sol", (0, SOL, 0), [
            E("Calme", "OndeJade1", marches=[(1.6, t)], rate=1.1, vie=(1.6, 1.6), taille=((0, 1), (1, 5)), transp=((0, 1), (0.15, 0.25), (0.6, 0.5), (1, 1)), plat=True, z=0.2, c=GLACE, c2=CYAN, br=2, le=0.4),
            onde("Onde", CYAN, 9.5, [(t, 1)], 0.5, br=3), onde("OndeNoire", "04142c", 10.5, [(t, 1)], 0.56, z=0.2, br=1, le=0),
            E("Souffle", "VentCorps1", [(t, 1)], vie=(0.45, 0.45), taille=((0, 1.5), (1, 6)), transp=((0, 0), (1, 1)), plat=True, grille=4, z=0.3, c=GLACE, br=2, le=0.4, rs=(180, 180))]),
        point("Pieds", (0, -2.4, 0), [E("Poussiere", salves=[(t, 12)], **nuage("e4f4ff", vit=(12, 20)))]),
        point("Corps", (0, 0, 0), [E("Poudre", marches=[(1.2, t)], rate=9, img="Etincelle1", vie=(1, 1.6), vit=(0.1, 0.5), etal=180, taille=((0, 0), (0.3, 0.09, 0.04), (1, 0)), transp=((0, 0), (1, 0)), c=GLACE, c2=CYAN, br=2.5, le=0.7), lumiere(CYAN, [(t, t + 0.25)], 0.45, 14)])]


# où tombent les pions, et où le roi se dresse (repère du joueur, mêmes places dans Controllers/EmoteScenes)
PIONS = [(-3.5, -1.9), (-4.4, 1.9), (4.6, -1.7), (-1.5, 4.4)]
ROI = (2.9, 2.0)
CHUTE = (0.823, 0.568)  # il s'abat dans cette direction


def checkmate(r):
    o, roi, t, b, trone, assis = r["Ordre"], r["Roi"], r["Touche"], r["Brise"], r["Trone"], r["Assis"]
    OR, IVOIRE, NUIT = "ffd488", "fff6e2", "07070c"
    a, f = EMOTES["Checkmate"].boucle
    choc = lambda s: nuage("d8cfc0", vit=(9 * s, 17 * s), etal=(82, 180), vers="Top", taille=((0, 0.5 * s), (1, 1.7 * s)), vie=(0.45, 0.75))
    onyx = dict(img="EclatEchecs1", grille=2, fixe=True, rot=(-180, 180), rs=(-420, 420), br=1.3, transp=DUR, acc=-46, vers="Top", etal=(66, 180))
    fissure = lambda nom, taille, s, v: E(nom, "FissureSol1", s, vie=(v, v), taille=((0, taille * 0.3), (0.04, taille), (1, taille)), transp=((0, 0), (0.75, 0), (1, 1)), plat=True, z=0.35, rot=(-180, 180), br=1.4)
    plateau = dict(taille=((0, 7.6), (1, 7.6)), plat=True, z=0.1, br=1.05, le=0.1)
    sol = [E("Echiquier", "Echiquier1", [(o, 1)], vie=(0.75, 0.75), transp=((0, 0), (0.98, 0), (1, 1)), grille=4, **plateau),
           # deux copies se relaient toutes les 4 s, la durée de la boucle
           E("EchiquierTenu", "EchiquierPlein1", [(o + 0.6, 1), (a - 2, 1), (a + 2, 1)], vie=(4.4, 4.4), transp=((0, 0), (0.92, 0), (1, 1)), **plateau),
           onde("OndeOr", OR, 9.5, [(o, 1)], 0.6, br=2, le=0.1), onde("OndeNoire", NUIT, 13, [(roi, 1), (b, 1)], 0.6, z=0.25, br=1, le=0), onde("GrandeOnde", IVOIRE, 12, [(roi, 1), (b, 1)], 0.5, br=3), onde("OndeTrone", OR, 6, [(assis, 1)], 0.45, br=2, le=0.1)]
    chocs = [point(f"Pion{i}", (x, SOL, z), [
        onde("Onde", OR, 3.6, [(r[f"Pion{i}"], 1)], 0.36), E("Poussiere", salves=[(r[f"Pion{i}"], 5)], **choc(0.8)), fissure("Fissures", 1.7, [(r[f"Pion{i}"], 1)], b - r[f"Pion{i}"] + 0.6)]) for i, (x, z) in enumerate(PIONS, 1)]
    bris = [point(f"Bris{i}", (x, -1.4, z), [E("Eclats", salves=[(b, 7)], vie=(0.6, 1), vit=(13, 26), taille=((0, 0.5, 0.2), (1, 0.36, 0.14)), **onyx), E("Or", salves=[(b, 5)], **gouttes(c=IVOIRE, c2="ffab3a", vit=(10, 22), acc=-22))]) for i, (x, z) in enumerate(PIONS, 1)]
    corps = [point(f"Impact{i}", (ROI[0] + CHUTE[0] * d, -2.2, ROI[1] + CHUTE[1] * d), [
        E("Eclats", salves=[(b, 14)], vie=(0.8, 1.4), vit=(18, 36), taille=((0, 0.9, 0.4), (1, 0.7, 0.3)), **onyx), E("Or", salves=[(b, 14)], **gouttes(c=IVOIRE, c2="ff9a2a", vit=(16, 38), acc=-26, vie=(0.5, 0.95), taille=((0, 0.34, 0.12), (1, 0.06)))),
        E("Poussiere", salves=[(b, 9)], **choc(1.5)), glint("Eclat", 7 if i == 2 else 4.5, [(b, 1)], IVOIRE, 0.26, z=1.4)]) for i, d in enumerate((3, 6, 9), 1)]
    return [son("Checkmate", 0.9, [(o - 0.6, 1)], 100), point("Sol", (0, SOL, 0), sol), *chocs, *bris, *corps,
            point("Doigt", (0, 0.1, -0.2), [glint("Ordre", 3, [(0.62, 1)], OR, 0.5)], "RightHand"),
            point("Pieds", (0, -2.3, 0), [E("Lumiere", marches=[(o, o + 0.5)], rate=60, **gouttes(c=IVOIRE, c2=OR, vers="Top", vit=(6, 16), etal=(70, 180), acc=4, vie=(0.4, 0.8)))]),
            point("Roi", (ROI[0], SOL, ROI[1]), [
                fissure("Fissures", 5.4, [(roi, 1)], 3.4), E("Eclats", salves=[(roi, 10)], vie=(0.6, 1), vit=(14, 28), taille=((0, 0.5, 0.2), (1, 0.36, 0.14)), **onyx), E("Poussiere", salves=[(roi, 16)], **choc(1.5)),
                E("Flash", "MangaEclipse1", [(roi, 1)], vie=(0.16, 0.16), taille=((0, 6), (0.5, 13), (1, 14)), transp=((0, 0), (0.6, 0), (1, 1)), c=IVOIRE, br=1.6, le=0.2, z=-3, rot=(-40, 40))]),
            point("RoiHaut", (ROI[0], 1.5, ROI[1]), [
                E("Vent", marches=[(roi - 0.42, roi)], rate=50, **gouttes(c="ffffff", c2=OR, vers="Top", vit=(30, 50), etal=(35, 35), drag=0.4, vie=(0.25, 0.4), taille=((0, 0.34, 0.1), (1, 0.1))))]),
            point("Touche", (2.05, 0.95, 1.4), [
                glint("Flash", 4, [(t, 1)], "ffffff", 0.24, z=1.4), E("Choc", "OndeChoc1", [(t, 1)], vie=(0.34, 0.34), taille=((0, 0.4), (1, 3.4)), grille=4, c=OR, br=3, le=0.6, rot=(-180, 180), z=0.6), E("Etincelles", salves=[(t, 12)], **gouttes(c="ffffff", c2=OR, vit=(10, 22)))]),
            point("Trone", (0.1, -2, 0.8), [E("Poussiere", salves=[(trone, 6), (assis, 6)], **choc(0.9))]),
            point("Regne", (0, 0, 0.4), [  # assis : cendres d'or et fumée noire, sans fin
                E("Cendres", marches=[(b + 0.3, f + 1)], rate=8, **gouttes(c=OR, c2="ff9a3a", vers="Top", vit=(1.5, 4), etal=80, drag=0.4, acc=1, vie=(1.3, 2.1), taille=((0, 0.15, 0.06), (1, 0.03)))),
                E("Fumee", marches=[(assis, f + 1)], rate=1.2, **fumee(4, z=-2.8))]),
            *[objet(n, (0.2, 0.2, 0.2), n, "OnyxEchecs1") for n in ("RoiSocle", "RoiFut", "RoiCol", "RoiTete", "Pion")]]


# ------------------------------------------------------------------ LÉGENDAIRE : + le décor, vu par tous
CENTRE = (0, 6.5, 9)  # la balle géante, suspendue derrière lui


def clean_cut(r):
    ch, tr, clic, ouvre, pet, regard = r["Chute"], r["Tranche"], r["Clic"], r["Ouvre"], r["Petales"], r["Regard"]
    fin = EMOTES["CleanCut"].boucle[1] + 1
    SANG, ROSE, NUIT = "ff2f55", "ffc4d8", "140c30"
    petale = lambda c="ffd3e2", c2="ff8fb8", **q: dict(dict(img="PetaleRare1", grille=4, ips=20, rot=(-180, 180), rs=(-160, 160), c=c, c2=c2, br=1.15, transp=((0, 0), (0.82, 0), (1, 1)), taille=((0, 0.3), (0.12, 0.72, 0.24), (1, 0.6, 0.2))), **q)
    gerbe = lambda x: point("Gerbe", (x, -0.3, 8), [
        E("Petales", salves=[(pet, 30)], vie=(1.4, 2.6), vit=(9, 26), etal=75, vers="Top", drag=2.2, acc=-5, **petale()), E("PetalesSang", salves=[(pet, 12)], vie=(1.4, 2.4), vit=(14, 30), etal=75, vers="Top", drag=2.4, acc=-5, **petale("ff4a6e", "c4102e")),
        E("Souffle", salves=[(pet, 7)], **nuage("ffe3ee", vit=(8, 16), etal=180, taille=((0, 1.6), (1, 4.2)), vie=(0.5, 0.8))), glint("Eclat", 9, [(pet, 1)], "ffe6f0", 0.3, z=0)])
    return [son("CleanCut", 0.37, portee=120),
            point("Fourreau", (-0.25, -0.4, -0.85), [glint("Apparait", 1.5, [(0.42, 1)], ROSE), glint("Clic", 3.4, [(clic, 1)], "ffffff", 0.3, z=1.4), E("Etincelles", salves=[(clic, 9)], **gouttes(c="ffffff", c2="ff9fc0", vit=(5, 11), z=0.6)),
                E("Frotte", marches=[(r["Rengaine"], clic - 0.06)], rate=9, **gouttes(c="ffffff", c2="ffb8d0", vit=(1, 3), vie=(0.2, 0.35), taille=((0, 0.11, 0.04), (1, 0.03))))], "UpperTorso"),
            point("Balle", CENTRE, [
                E("Vent", marches=[(ch, tr)], rate=26, **gouttes(c="ffffff", c2="8f8ad8", vers="Top", vit=(20, 40), etal=(50, 50), drag=0.4, vie=(0.3, 0.5), taille=((0, 0.3, 0.1), (1, 0.1)), le=0.3)),
                E("Eclair", "MangaEclipse1", [(tr + 0.03, 1)], vie=(0.16, 0.16), taille=((0, 11), (1, 17)), transp=((0, 0), (0.7, 0), (1, 1)), z=-6, br=1.6, le=0.2, rot=(10, 10)),
                E("EclairClic", "MangaEclipse1", [(ouvre - 0.02, 1)], vie=(0.14, 0.14), taille=((0, 7), (1, 10)), transp=((0, 0), (0.7, 0), (1, 1)), z=-6, c="ffd0dc", br=1.6, le=0.2, rot=(50, 50)),
                E("Fente", "TraitCoupe1", [(r["Rengaine"], 1)], vie=(1.5, 1.5), taille=((0, 0.5), (0.9, 3.4), (1, 4.4)), transp=((0, 1), (0.2, 0.35), (0.9, 0), (1, 0)), squash=-2.6, rot=(-30, -30), br=2, le=0.4, z=5.8, c="ffffff", c2="ffd0dc"),
                E("Fils", salves=[(tr + 0.05, 14), (ouvre, 24)], **gouttes(c="ffffff", c2=SANG, vit=(12, 30), drag=2, z=5, vie=(0.4, 0.8), taille=((0, 0.34, 0.1), (1, 0.06))))]),
            point("Trait", (0, 3.6, 1.5), [  # une ligne plus large que l'arène, dans l'axe de la coupe
                E("Trait", "TraitCoupe1", [(tr, 1)], vie=(0.5, 0.5), taille=((0, 3), (0.12, 10.5), (1, 12)), transp=((0, 0), (0.5, 0), (1, 1)), squash=-3, rot=(-30, -30), br=2, le=0.4, z=1, c="ffffff", c2=SANG)]),
            point("Coupe", (0, 0.6, -1), [
                E("Arc", "CoupeArc1", [(tr, 1)], vie=(0.3, 0.3), taille=((0, 5), (1, 5.6)), transp=((0, 0), (1, 0)), grille=2, rot=(-25, -25), br=1.8, le=0.2, z=1.5),
                E("Vent", "LameVentRare1", [(tr, 1), (tr + 1.62, 1)], vie=(0.42, 0.42), taille=((0, 3.4), (1, 4)), transp=((0, 0), (1, 0)), grille=4, rot=(-10, -10), br=1.6, z=1.2)]),
            point("Sol", (0, SOL, 0), [
                onde("OndeNoire", NUIT, 9, [(tr, 1)], 0.5, z=0.2, br=1, le=0), onde("Onde", "ffffff", 8, [(tr, 1)], 0.45, br=2.5),
                E("Tatami", "VentCorps1", marches=[(ch + 0.3, tr)], rate=6, vie=(0.4, 0.5), taille=((0, 1.6), (1, 5)), transp=((0, 1), (0.3, 0.3), (1, 1)), plat=True, grille=4, z=0.25, c="d8d4ff", br=1.6, rot=(-180, 180), rs=(120, 160)),
                onde("OndeRose", ROSE, 14, [(pet, 1)], 0.7, z=0.3, br=2.5)]),
            point("ChocGauche", (-6.4, SOL, 8), [onde("Onde", "ffe3ee", 8, [(7.4, 1)], 0.5), E("Poussiere", salves=[(7.4, 8)], **nuage("e8dcf0", vit=(10, 18), taille=((0, 0.9), (1, 2.6)), vers="Top", etal=(80, 180)))]),
            point("ChocDroite", (6.4, SOL, 8), [onde("Onde", "ffe3ee", 8, [(7.46, 1)], 0.5), E("Poussiere", salves=[(7.46, 8)], **nuage("e8dcf0", vit=(10, 18), taille=((0, 0.9), (1, 2.6)), vers="Top", etal=(80, 180)))]),
            gerbe(-6.2), gerbe(6.2),
            *[point("Pluie", (x, 8.5, z), [E("Petales", marches=[(pet + 0.3, fin)], rate=3.2, vie=(3.2, 4.4), vit=(1, 3), etal=(180, 180), drag=0.6, acc=-2.6, **petale())]) for x, z in ((-7, 5), (-1, 8), (6, 4))],
            point("Paume", (0, -0.35, -0.3), [E("Petale", salves=[(9.3, 1)], vie=(1.5, 1.5), suit=True, **dict(petale(), rs=(20, 40), taille=((0, 0), (0.15, 0.55), (0.85, 0.5), (1, 0)), z=0.6))], "RightHand"),
            point("Pieds", (0, SOL + 0.1, 0), [E("Tapis", marches=[(pet + 0.6, fin)], rate=2.2, img="VentCorps1", vie=(1.2, 1.6), taille=((0, 2), (1, 4.6)), transp=((0, 1), (0.3, 0.45), (1, 1)), plat=True, grille=4, ips=10, z=0.2, c="ffd3e2", br=1.4, rot=(-180, 180), rs=(50, 80))]),
            objet("TemariHaut", (11, 5.5, 11), "TemariHaut"), objet("TemariBas", (11, 5.5, 11), "TemariBas"), objet("Katana", (0.7, 3.6, 0.7), "Katana"), objet("Fourreau", (0.7, 2.9, 0.3), "Fourreau")]


EFFETS = {"TooCool": too_cool, "HypeHorn": hype_horn, "VillainArc": villain, "AboveYou": above, "AuraFarmer": farmer, "PowerUp": power_up, "DontLookBack": dont_look, "Untouchable": untouchable, "Checkmate": checkmate, "CleanCut": clean_cut}


def vivantes(enfants, t, boucle):
    """Particules visibles à t (en boucle, on ajoute celles du tour d'avant)."""
    n = 0
    for a in enfants:
        for e in a.get("children", ()):
            if e["className"] == "ParticleEmitter":
                q, vie = json.loads(e["attributes"]["Quand"]), sum(e["properties"]["Lifetime"]["NumberRange"]) / 2
                n += sum(k for s, k in q["salves"] if s <= t < s + vie) + sum(max(0, min(t, b) - max(t - vie, d)) for d, b in q["marches"]) * e["properties"]["Rate"]
    return n


if __name__ == "__main__":
    dossier = os.path.join(ICI, "..", "..", "assets", "Cosmetics", "Emotes")
    os.makedirs(dossier, exist_ok=True)
    for nom, f in EFFETS.items():
        e = EMOTES[nom]
        enfants = f(e.reperes)
        boucle = e.boucle or (0, e.duree)
        modele = {"className": "Folder", "attributes": {"Boucle": boucle[0]}, "children": enfants}
        json.dump(modele, open(os.path.join(dossier, nom + ".model.json"), "w", encoding="utf-8", newline="\n"), indent="\t")
        suivi = [(vivantes(enfants, i / 20, boucle), i / 20) for i in range(int(e.duree * 20))]
        haut, quand_ = max(suivi)
        en_boucle = [n for n, t in suivi if t >= boucle[0]]
        print(f"{nom:13} {sum(len(a.get('children', ())) for a in enfants):3} couches, au plus {haut:3.0f} particules (à {quand_:.2f} s), en boucle {sum(en_boucle) / len(en_boucle):3.0f}")
