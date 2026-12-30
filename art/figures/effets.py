"""Écrit assets/Cosmetics/Figures/<Id>.model.json : les effets des 12 styles de figures, en couches comme les auras et les traînées.
Usage : python art/figures/effets.py
Contrat lu par Controllers/FigureFx (repères de l'animation : Saut = le pied quitte le sol, Impact = réception) :
  Folder, attributs Color (rubans de base et lignes de vitesse) et GhostColor (images rémanentes) ;
  Attachments, chacun posé sur la partie de son attribut Part (HumanoidRootPart par défaut, sol à -3, avant = -Z) :
    Start éclate au Saut, Along émet en l'air, Arrival éclate à l'Impact, Dodge éclate à chaque esquive en figure,
    Hero éclate en plus à l'Impact quand le combo vient de passer une dizaine ; Point = bout d'un ruban.
    Start, Arrival et Hero sont posés au sol, là où est le joueur ; avec l'attribut Follow, ils restent accrochés à lui ;
    attribut Figure = seulement pour cette figure (JumpOverCourt ou RoueSautee) ;
  ParticleEmitter, attributs EmitCount et EmitDelay (secondes après l'éclat) ;
  Folder, attribut SnapDelay : à la fin de la roue, Arrival attend ce temps (il claque des doigts) ;
  attribut NoGhosts : pas de copies du corps en vol ;
  Highlight : silhouette du corps, allumée au Saut, qui s'efface à l'Impact ;
  Trail et Beam : allumés du Saut à l'Impact ;
  Part (arme), attribut Part = la main qui la tient, CFrame = sa place dans cette main : visible du Saut au Releve.
Échelle : commun = ses rubans ; rare = + pendant le saut, réception et esquive ; épique = + départ et final ; légendaire et mythique = + le sol.
Règle : le joueur doit toujours voir les balles. En l'air, rien de plein au milieu, moins de 0,4 s ; le grand final est derrière le corps,
et FigureFx rend ses grandes images (immobiles, face à la caméra) transparentes sur l'écran de celui qui fait la figure."""
import json
import math
import os

ICI = os.path.dirname(os.path.abspath(__file__))
IMAGES = json.load(open(os.path.join(ICI, "images.json"), encoding="utf-8"))  # nom du dessin -> adresse Roblox
SOL = -2.85
# Studio recentre un objet publié : on lui rend sa place (milieu de armes.py). Nos fichiers d'essai gardent la leur.
CENTRES = {n: c if "assetid" in IMAGES.get(n, "") else (0, 0, 0) for n, c in {"Lance": (0, 0, -0.675), "Estoc": (0, 0, -1.365)}.items()}
CLAQUE = ((0, 0), (0.82, 0), (1, 1))  # net jusqu'au bout


def suite(points):
    return {"NumberSequence": {"keypoints": [{"time": p[0], "value": p[1], "envelope": p[2] if len(p) > 2 else 0} for p in points]}}


def plage(q):
    return {"NumberRange": list(q)}


def rgb(h):
    return [round(int(h[i:i + 2], 16) / 255, 3) for i in (0, 2, 4)]


def degrade(c, c2=None):
    return {"ColorSequence": {"keypoints": [{"time": 0, "color": rgb(c)}, {"time": 1, "color": rgb(c2 or c)}]}}


def E(nom, img, n=0, rate=0, vie=(0.3, 0.4), taille=((0, 1), (1, 1)), transp=((0, 0), (1, 1)), c="ffffff", c2=None, br=1, le=0, z=0, rot=(0, 0), rs=(0, 0),
      vit=(0.001, 0.001), etal=0, acc=0, drag=0, squash=0, grille=1, ips=None, fixe=False, file=False, plat=False, tunnel=False, suit=False, vers="Front", retard=0, debout=False):
    """Une couche (mêmes réglages que art/trainees/effets.py). n = éclate une fois ; rate = par seconde ; taille = demi-largeur ;
    z négatif = derrière le corps ; plat = posé au sol ; file = couché dans le sens du vol ; ips = planche en boucle ; suit = reste sur le joueur ;
    retard = secondes après l'éclat ; debout = face à la caméra mais toujours droit."""
    p = {
        "Enabled": False, "Rate": rate, "Texture": IMAGES[img], "Lifetime": plage(vie), "Size": suite(taille), "Transparency": suite(transp), "Color": degrade(c, c2),
        "Brightness": br, "LightEmission": le, "LightInfluence": 0, "ZOffset": z, "Rotation": plage(rot), "RotSpeed": plage(rs), "Speed": plage(vit),
        "SpreadAngle": list(etal) if isinstance(etal, tuple) else [etal, etal], "Drag": drag, "Squash": suite(((0, squash), (1, squash))), "Acceleration": [0, acc, 0], "LockedToPart": suit,
        "EmissionDirection": "Top" if plat else vers, "Orientation": "VelocityPerpendicular" if plat or tunnel else "VelocityParallel" if file else "FacingCameraWorldUp" if debout else "FacingCamera",
    }
    if grille > 1:
        boucle = bool(ips) or fixe
        p.update(FlipbookLayout=f"Grid{grille}x{grille}", FlipbookMode="Loop" if boucle else "OneShot", FlipbookStartRandom=boucle, FlipbookBlendFrames=not boucle)
        if boucle:
            p["FlipbookFramerate"] = plage((ips or 0, ips or 0))
    return {"name": nom, "className": "ParticleEmitter", "properties": p, **({"attributes": {"EmitCount": n, **({"EmitDelay": retard} if retard else {})}} if n else {})}


numero = 0


DROIT, COUCHE = [[1, 0, 0], [0, 1, 0], [0, 0, 1]], [[1, 0, 0], [0, 0, -1], [0, 1, 0]]  # COUCHE : la largeur du Beam suit la profondeur du pied, pas sa hauteur


def point(moment, xyz, couches=(), part=None, ident=None, sens=DROIT, figure=None):
    a = {"name": moment, "className": "Attachment", "properties": {"CFrame": {"CFrame": {"position": list(xyz), "orientation": sens}}}}
    marques = {}
    if part:
        marques["Part"] = part
    if ident:
        marques["Rojo_Id"] = ident  # Rojo y relie le ruban (Rojo_Target_Attachment0 et 1)
    if figure:
        marques["Figure"] = figure
    if moment == "Dodge" or any(e["properties"]["LockedToPart"] for e in couches):
        marques["Follow"] = True
    if marques:
        a["attributes"] = marques
    if couches:
        a["children"] = list(couches)
    return a


def lien(classe, part, a, b, props, part2=None):
    global numero
    numero += 1
    i, j = f"point{numero}a", f"point{numero}b"
    sens = COUCHE if classe == "Beam" else DROIT
    return [point("Point", a, part=part, ident=i, sens=sens), point("Point", b, part=part2 or part, ident=j, sens=sens),
            {"name": classe, "className": classe, "attributes": {"Rojo_Target_Attachment0": i, "Rojo_Target_Attachment1": j}, "properties": dict(props, Enabled=False, LightInfluence=0)}]


def ruban(part, a, b, c, c2=None, vie=0.3, img="RubanSoie1", br=1.4, le=0.25, fin=0.35, part2=None, **plus):
    """Ruban qui suit une main ou un pied, entre deux points de cette partie."""
    return lien("Trail", part, a, b, {
        "Texture": IMAGES[img], "TextureMode": "Stretch", "Lifetime": vie, "Color": degrade(c, c2), "Brightness": br, "LightEmission": le, "FaceCamera": False, "MinLength": 0.05,
        "Transparency": suite(((0, 0), (0.6, 0.1), (1, 1))), "WidthScale": suite(((0, 1), (1, fin))), **plus}, part2)


def arme(nom, vers, figure, glisse=0, part="RightHand"):
    """Objet de armes.py tenu dans une main ; vers = où va la pointe, dans le repère de la main ; glisse = plus loin vers la pointe."""
    z = [-x / math.hypot(*vers) for x in vers]
    croix = lambda a, b: [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
    x = croix((0, 1, 0) if abs(z[1]) < 0.9 else (1, 0, 0), z)
    x = [v / math.hypot(*x) for v in x]
    y = croix(z, x)
    place = [-0.1 * (i == 1) - z[i] * glisse for i in range(3)]
    return [{"name": nom, "className": "Part", "attributes": {"Part": part, "Figure": figure},
             "properties": {"Size": [0.2, 0.2, 0.2], "CFrame": {"CFrame": {"position": [round(v, 4) for v in place], "orientation": [[round(x[i], 5), round(y[i], 5), round(z[i], 5)] for i in range(3)]}},
                            "CanCollide": False, "CanTouch": False, "CanQuery": False, "Massless": True, "Transparency": 1, "Material": "SmoothPlastic"},
             "children": [{"name": "Forme", "className": "SpecialMesh", "properties": {"MeshType": "FileMesh", "MeshId": IMAGES[nom], "TextureId": IMAGES["Armes1"], "Offset": list(CENTRES[nom])}}]}]


def mains(c, c2=None, gauche=None, gauche2=None, large=0.34, **q):
    return ruban("RightHand", (-large, -0.1, 0), (large, -0.1, 0), c, c2, **q) + ruban("LeftHand", (-large, -0.1, 0), (large, -0.1, 0), gauche or c, gauche2 or c2, **q)


def pieds(c, c2=None, large=0.4, **q):
    return ruban("RightFoot", (-large, 0, 0), (large, 0, 0), c, c2, **q) + ruban("LeftFoot", (-large, 0, 0), (large, 0, 0), c, c2, **q)


def gouttes(**plus):
    return dict(dict(img="Etincelle1", file=True, squash=-1.2, vit=(5, 12), etal=180, drag=3, transp=((0, 0), (0.7, 0), (1, 1)), vie=(0.25, 0.5), taille=((0, 0.2, 0.07), (1, 0.04)), br=2.5, le=0.8), **plus)


def onde(nom, c, taille, vie=0.36, n=1, **q):
    return E(nom, "OndeChoc1", n=n, vie=(vie, vie), taille=((0, 0.6), (0.4, taille * 0.76), (1, taille)), plat=True, grille=4, c=c, rot=(-180, 180), **{"z": 0.6, "br": 2.5, "le": 0.5, **q})


def nuage(c, c2=None, **q):
    return dict(dict(c2=c2, img="BrumeRare1", grille=4, ips=14, rot=(-180, 180), rs=(-80, 80), c=c, vie=(0.3, 0.5), vit=(5, 10), etal=(0, 180), drag=5, taille=((0, 0.45), (1, 1.2)), transp=((0, 0.2), (0.5, 0.4), (1, 1))), **q)


# ------------------------------------------------------------------ COMMUNS : rien que des rubans et leur couleur
def shinobi():  # l'écharpe rouge du ninja, deux pans noués dans la nuque ; ses images rémanentes sont des ombres
    return ("ff5560", "4a3f7a", ruban("UpperTorso", (-0.42, 0.62, 0.55), (0.02, 0.78, 0.55), "f0283a", "8c0f20", vie=0.42, fin=0.6) + ruban("UpperTorso", (0.02, 0.5, 0.55), (0.42, 0.72, 0.55), "c4142a", "5c0a18", vie=0.32, fin=0.5))


def free_runner():  # orange de chantier, au bout des baskets
    return ("ffa03c", "ffb878", pieds("ff8a1e", "ffd24a", vie=0.32))


def bboy():  # deux bombes de peinture : cyan à gauche, magenta à droite
    return ("c98cff", "9a6cf0", mains("ff2fa8", "8a3cff", "19dcff", "3c6cff", vie=0.36, large=0.42))


def perfect_ten():  # le ruban de gymnastique, long et fin, doré à droite, blanc à gauche
    return ("ffe296", "fff0cd", mains("ffc93c", "fff1b8", "ffffff", "ffe9b0", vie=0.55, large=0.24, fin=0.9))


def crash_dummy():  # il déroule du ruban de chantier
    return ("ffd22e", "ffdc5a", pieds("ffffff", vie=0.26, img="RubanDanger1", TextureMode="Wrap", TextureLength=1.6, br=1.1, le=0.1, fin=0.7, large=0.24, Transparency=suite(((0, 0), (0.85, 0), (1, 1)))))


# ------------------------------------------------------------------ RARES
def martial():  # ses figures sont des coups de pied : l'énergie bleue brûle autour des pieds
    ki = lambda t: [E("Ki", "FlammeRare1", rate=22, vie=(0.18, 0.3), taille=((0, t, 0.1), (1, t * 1.25, 0.1)), grille=4, vers="Top", vit=(0.5, 2), rot=(-14, 14), transp=((0, 0.05), (0.75, 0.1), (1, 1)), c="2f8dff", c2="9fe6ff", br=2.2, le=0.6)]
    return ("6fcaff", "8fdcff", pieds("4ab4ff", "1450d8", vie=0.26) + [
        point("Along", (0, 0, 0), ki(0.8), "RightFoot"), point("Along", (0, 0, 0), ki(0.8), "LeftFoot"),
        point("Arrival", (0, SOL, 0), [onde("OndeSombre", "0b2a8c", 4.4, 0.4, z=0.4, br=1, le=0), onde("Onde", "7fd6ff", 3.9)]),
        point("Arrival", (0, -2.4, 0), [E("Souffle", n=7, **nuage("bfe4ff")), E("Eclats", n=8, **gouttes(c="c8f0ff", c2="3f9cff", vit=(8, 15)))]),
        point("Dodge", (0, -0.4, 0), [
            E("Paume", "OndeChoc1", suit=True, n=1, vie=(0.28, 0.28), taille=((0, 0.7), (1, 2.9)), grille=4, c="8fe0ff", br=3, le=0.6, z=-0.6, rot=(-180, 180)),
            E("Eclats", n=7, **gouttes(c="e8faff", c2="4aa8ff", vit=(9, 16)))]),
    ])


def prima():  # deux foulards de soie et des pétales
    petale = dict(img="PetaleRare1", grille=4, ips=24, c="ffd3e2", c2="ff9fc4", br=1.2, rot=(-180, 180), rs=(-200, 200), transp=((0, 0), (0.75, 0), (1, 1)), drag=3.5, acc=-3.5, taille=((0, 0.18), (0.15, 0.34, 0.1), (1, 0.28, 0.1)))
    return ("ffc2dc", "ffe1ec", mains("ff8fbe", "ffd9e8", "fff4f8", "ffb6d2", vie=0.5, large=0.36, fin=0.8) + [
        point("Along", (0, 0, 0), [E("Petales", rate=18, vie=(0.35, 0.6), vit=(1, 4), etal=180, **petale)]),
        point("Arrival", (0, SOL, 0), [
            E("Ronds", "OndeJade1", n=1, vie=(0.5, 0.5), taille=((0, 0.6), (1, 4)), plat=True, z=0.5, c="ff8fbe", br=2, le=0.4),
            E("Rosace", "VentCorps1", n=1, vie=(0.4, 0.4), taille=((0, 1.2), (1, 2.8)), plat=True, grille=4, z=0.6, c="ffe3ee", br=1.6, le=0.4, rot=(-180, 180), rs=(160, 220))]),
        point("Arrival", (0, -2.2, 0), [E("Petales", n=9, vie=(0.5, 0.8), vit=(7, 13), etal=(35, 180), vers="Top", **petale)]),
        point("Dodge", (0, -0.3, 0), [
            E("Reflet", "EclatDiamant1", suit=True, n=1, vie=(0.26, 0.26), taille=((0, 0.6), (0.3, 2.4), (1, 0.2)), c="ffe9f2", br=3, le=0.8, z=0.8, rot=(0, 0), rs=(120, 120)),
            E("Petales", n=6, vie=(0.4, 0.6), vit=(6, 11), etal=180, **petale)]),
    ])


def gravite():  # des cailloux qui montent au lieu de tomber, des ondes violettes
    caillou = dict(img="GemmeRoyale1", rot=(-180, 180), rs=(-160, 160), c="8f86c8", c2="c9c2ff", transp=((0, 0), (0.75, 0), (1, 1)))
    etoile = dict(img="EclatDiamant1", c="efeaff", br=2.5, le=0.8, vie=(0.25, 0.45), taille=((0, 0), (0.4, 0.42, 0.16), (1, 0)), etal=180, vit=(0.5, 2))
    return ("a596ff", "8478f0", pieds("8a6cff", "2a1c86", vie=0.36) + [
        point("Along", (0, -0.4, 0), [
            E("Ondes", "OndeJade1", rate=9, vie=(0.32, 0.36), taille=((0, 0.8), (1, 2.3)), tunnel=True, c="8d74ff", br=1.8, le=0.4, z=-1, transp=((0, 0.1), (1, 1))),
            E("Etoiles", rate=22, **etoile)]),
        point("Arrival", (0, SOL, 0), [
            E("Aspiration", "OndeChoc1", n=2, vie=(0.3, 0.42), taille=((0, 3.8), (1, 0.5)), plat=True, grille=4, z=0.5, c="8d74ff", br=2.4, le=0.5, rot=(-180, 180)),
            E("Trace", "CercleAnneau1", n=1, vie=(0.55, 0.55), taille=((0, 2.5), (1, 2.7)), plat=True, z=0.4, c="b9aaff", br=1.8, le=0.4, transp=((0, 1), (0.25, 0.1), (0.6, 0.2), (1, 1)), rs=(60, 60))]),
        point("Arrival", (0, -2.7, 0), [
            E("Cailloux", n=11, vie=(0.6, 0.95), vit=(1.5, 4.5), etal=(75, 180), vers="Top", drag=1, acc=6, taille=((0, 0.24, 0.1), (1, 0.14, 0.06)), **caillou), E("Etoiles", n=6, **dict(etoile, vit=(3, 7)))]),
        point("Dodge", (0, -0.3, 0), [
            E("Pli", "OndeJade1", suit=True, n=1, vie=(0.32, 0.32), taille=((0, 0.6), (1, 3.1)), c="a18cff", br=2.4, le=0.5, z=-0.7), E("Etoiles", n=7, **dict(etoile, vit=(6, 11), drag=4))]),
    ])


# ------------------------------------------------------------------ ÉPIQUES : + le départ et un final aux dizaines de combo
def showstopper():  # projecteurs, étoiles et confettis
    OR, ROUGE = "ffc832", "ff3b52"
    papier = lambda c, c2: dict(img="Confetti1", grille=4, ips=22, c=c, c2=c2, rot=(-180, 180), rs=(-260, 260), taille=((0, 0.26, 0.08), (1, 0.2, 0.06)), transp=((0, 0), (0.8, 0), (1, 1)), drag=2.6, acc=-9, vie=(0.6, 1))
    etoile = dict(img="Etoile1", c="ffe27a", br=1.4, le=0.2, rot=(-40, 40), rs=(-200, 200), transp=((0, 0), (0.75, 0), (1, 1)))
    jet = lambda n, v, e: [E("ConfettisOr", n=n, vit=v, etal=e, vers="Top", **papier("ffd34a", "fff1b0")), E("ConfettisRouges", n=n, vit=v, etal=e, vers="Top", **papier(ROUGE, "ff8fa0")), E("ConfettisBleus", n=n, vit=v, etal=e, vers="Top", **papier("3fb8ff", "c4ecff"))]
    return ("ffd668", "ffe7a6", mains(OR, "fff0b0", ROUGE, "ffb0a0", vie=0.42, large=0.4) + [
        point("Start", (0, SOL, 0), [onde("Onde", OR, 3)]),
        point("Start", (0, -1.8, 0), [E("Etoiles", n=5, vie=(0.35, 0.5), vit=(7, 12), etal=(60, 180), vers="Top", drag=3, taille=((0, 0.2), (0.2, 0.42, 0.1), (1, 0.2)), **etoile), E("Paillettes", n=8, **gouttes(c="fff0b4", c2=OR))]),
        point("Along", (0, -0.2, 0), [
            E("Paillettes", rate=32, **gouttes(c="fff6d2", c2=OR, vit=(1, 5))),
            E("Etoiles", rate=11, vie=(0.3, 0.42), vit=(1, 4), etal=180, taille=((0, 0.12), (0.3, 0.34, 0.08), (1, 0.1)), **etoile)]),
        point("Arrival", (0, SOL, 0), [
            E("Fissures", "FissureSol1", n=1, vie=(0.8, 0.8), taille=((0, 0.8), (0.08, 2.2), (1, 2.25)), plat=True, z=0.4, rot=(-180, 180), transp=((0, 0), (0.6, 0), (1, 1))),
            onde("OndeRouge", ROUGE, 5, 0.42, z=0.5), onde("Onde", OR, 4.4)]),
        point("Arrival", (0, -2.4, 0), jet(5, (9, 17), (38, 180))),
        point("Dodge", (0, -0.2, 0), [
            E("Flash", "EclatDiamant1", suit=True, n=1, vie=(0.2, 0.2), taille=((0, 0.8), (0.3, 3), (1, 0.3)), c="fff2c0", br=3, le=0.8, z=0.8),
            E("Etoiles", n=6, vie=(0.35, 0.5), vit=(9, 14), etal=180, drag=4, taille=((0, 0.2), (0.2, 0.42, 0.1), (1, 0.15)), **etoile)]),
        point("Hero", (0, -0.6, 0), [
            E("Rayons", "SoleilRoyal1", n=1, vie=(0.75, 0.75), taille=((0, 1.5), (0.14, 6.2), (1, 6.8)), c=OR, br=2, le=0.4, z=-3.2, rs=(50, 50), transp=((0, 0.1), (0.55, 0.25), (1, 1))),
            E("Eclat", "MangaEclipse1", n=1, vie=(0.42, 0.42), taille=((0, 1), (0.2, 4.4), (1, 4.8)), c="ffe08a", br=1.6, le=0.3, z=-2.6, transp=((0, 0), (0.35, 0.1), (1, 1)))]),
        point("Hero", (0, -2.2, 0), jet(11, (15, 26), (45, 180))),
    ])


def surfeur():  # une planche de lumière sous les pieds, des embruns et de petits nuages
    CYAN, ROSE = "4fe0ff", "ff62bc"
    embrun = lambda t: dict(img="EmbrunCommun1", grille=4, c="ffffff", br=1.3, le=0.2, transp=((0, 0), (0.7, 0.1), (1, 1)), taille=((0, t), (1, t * 1.25)))
    goutte = gouttes(c="dffaff", c2=CYAN, acc=-26, vie=(0.3, 0.55))
    # la planche va d'un pied à l'autre et dépasse des deux côtés
    planche = lien("Beam", "LeftFoot", (-1.35, -0.28, 0), (1.35, -0.28, 0), {"Texture": IMAGES["PlancheLumiere1"], "TextureMode": "Stretch", "TextureLength": 1, "Width0": 1.9, "Width1": 1.9, "Segments": 1, "FaceCamera": False, "Brightness": 1.5, "LightEmission": 0.15, "Transparency": suite(((0, 0), (1, 0))), "ZOffset": 0.2}, "RightFoot")
    return ("7fe4ff", "b4e8ff", planche + ruban("LeftFoot", (0, -0.3, -0.5), (0, -0.3, 0.5), CYAN, ROSE, vie=0.4, fin=0.7) + ruban("RightFoot", (0, -0.3, -0.35), (0, -0.3, 0.35), ROSE, "7a5cff", vie=0.32, fin=0.6) + [
        point("Start", (0, SOL, 0), [onde("Onde", CYAN, 3.2)]),
        point("Start", (0, -2.3, 0), [E("Nuages", n=6, **nuage("ffffff", taille=((0, 0.5), (1, 1.1)))), E("Gouttes", n=8, **dict(goutte, vit=(8, 14), etal=(50, 180), vers="Top"))]),
        point("Along", (0, -0.2, 0), [E("Gouttes", rate=30, **dict(goutte, vit=(2, 6)))], "LeftFoot"),
        point("Along", (0, -0.4, 0), [E("Nuages", rate=16, **nuage("ffffff", vie=(0.25, 0.38), vit=(0.5, 2), taille=((0, 0.3), (1, 0.75)), z=-0.5))], "LeftFoot"),
        point("Arrival", (0, SOL, 0), [onde("OndeRose", ROSE, 5, 0.44, z=0.5), onde("Onde", CYAN, 4.3)]),
        point("Arrival", (0, -2.3, 0), [E("Nuages", n=8, **nuage("ffffff", vit=(8, 13))), E("Gouttes", n=12, **dict(goutte, vit=(10, 19), etal=(45, 180), vers="Top"))]),
        point("Arrival", (-1.5, -1.9, 0.2), [E("Vague", n=1, vie=(0.42, 0.42), z=-0.3, **embrun(1.3))]),
        point("Dodge", (0, -0.4, 0), [
            E("Vague", suit=True, n=1, vie=(0.32, 0.32), z=-0.8, rot=(-180, 180), **embrun(1.9)), E("Gouttes", n=9, **dict(goutte, vit=(9, 16)))]),
        point("Hero", (0, -0.6, 0.6), [
            E("Couchant", "SoleilRoyal1", n=1, vie=(0.8, 0.8), taille=((0, 1.5), (0.14, 6), (1, 6.6)), c="ff9a5c", br=2, le=0.35, z=-3.4, rs=(40, 40), transp=((0, 0.15), (0.55, 0.3), (1, 1)))]),
        point("Hero", (-2.3, -0.7, 0.4), [E("GrandeVague", n=1, vie=(0.62, 0.62), z=-2, **embrun(2.9))]),
        point("Hero", (0, -2.2, 0), [E("Gouttes", n=22, **dict(goutte, vit=(14, 26), etal=(40, 180), vers="Top", vie=(0.5, 0.8))), E("Nuages", n=9, **nuage("ffe3f1", vit=(12, 18), vie=(0.4, 0.65), taille=((0, 0.6), (1, 1.6))))]),
    ])


def pour(figure, enfants):
    """Réserve ces enfants à une des deux figures."""
    for x in enfants:
        x.setdefault("attributes", {})["Figure"] = figure
    return enfants


SANS_FANTOMES = {"NoGhosts": True}  # le geste seul : pas de copies du corps derrière lui


def valkyrie():  # une image par figure : elle plane lance en avant, ou tourne ailes ouvertes ; la lance finit toujours plantée
    ACIER, FROID, OR = "eaf4ff", "7fc4ff", "ffe0a0"
    plume = dict(img="PlumeAcier1", grille=2, fixe=True, br=1.25, le=0.1, rot=(-180, 180), rs=(-140, 140), transp=((0, 0), (0.7, 0), (1, 1)), drag=2.2, acc=-5, vie=(0.55, 0.95), taille=((0, 0.5, 0.15), (1, 0.4, 0.12)))
    aile = lambda t, **q: dict(dict(img="AilesAcier1", grille=4, n=1, rot=(0, 0), br=1.2, le=0.05, transp=CLAQUE, taille=((0, t), (1, t))), **q)
    plante = lambda x, z, fig: [  # la lance entre dans le sol
        point("Arrival", (x, SOL, z), [
            E("Fissures", "FissureSol1", n=1, vie=(0.95, 0.95), taille=((0, 0.8), (0.07, 3.1), (1, 3.2)), plat=True, z=0.4, rot=(-180, 180), transp=((0, 0), (0.6, 0), (1, 1))),
            onde("Onde", FROID, 5.2, 0.4)], figure=fig),
        point("Arrival", (x, -2.4, z), [
            E("Etoile", "EclatDiamant1", n=1, vie=(0.24, 0.24), taille=((0, 3), (0.25, 2.4), (1, 0.05)), c="ffffff", c2=FROID, br=3, le=0.8, z=1.2),
            E("Plumes", n=5, **dict(plume, vit=(8, 15), etal=(50, 180), vers="Top"))], figure=fig)]
    lance = arme("Lance", (0, -1, 0), "JumpOverCourt") + arme("Lance", (1, 0, 0), "RoueSautee", glisse=-1.6)
    return ("d6ecff", "eaf4ff", lance + pieds(ACIER, "4f8fd8", large=0.26, vie=0.2) + [
        point("Start", (0, 1.3, 0.3), [E("Ailes", suit=True, **aile(4.3, vie=(0.72, 0.72), z=-1.1))]),
        point("Start", (0, SOL, 0), [onde("Onde", FROID, 3.6)]),
        point("Along", (0, 0, 0.3), [E("Plumes", rate=6, **dict(plume, vit=(1, 3), etal=180, vie=(0.4, 0.65)))]),
        *plante(1.8, -3.0, "JumpOverCourt"), *plante(2.8, 0, "RoueSautee"),
        point("Dodge", (0, -0.1, 0), [  # une aile de lames se referme devant la balle
            E("Bouclier", "OndeChoc1", suit=True, n=1, vie=(0.3, 0.3), taille=((0, 0.8), (1, 3.4)), grille=4, c="d8efff", br=3, le=0.5, z=-0.6, rot=(-180, 180)),
            E("Plumes", n=5, **dict(plume, vit=(9, 15), etal=180, drag=4))]),
        point("Hero", (0, 2.7, 0.5), [  # les grandes ailes, et la lumière derrière elles
            E("Gloire", "SoleilRoyal1", n=1, vie=(0.95, 0.95), taille=((0, 1.5), (0.14, 5.6), (1, 6.2)), c=OR, br=1.6, le=0.35, z=-3.4, rs=(30, 30), transp=((0, 0.2), (0.6, 0.35), (1, 1))),
            E("GrandesAiles", suit=True, **aile(8.2, vie=(1.25, 1.25), z=-2.4, br=1.3))]),
        point("Hero", (0, SOL, 0), [onde("GrandeOnde", "cfe9ff", 9.5, 0.6)]),
    ], SANS_FANTOMES)


def matador():  # la cape est un vrai drap tenu à deux mains, ou l'épée un trait ; aux dizaines de combo, le taureau charge
    SANG, NUIT, OR = "e0141f", "3a0208", "ffd070"
    passe = lambda t, **q: dict(dict(img="CapeSang1", grille=4, n=1, vie=(0.5, 0.5), taille=((0, t), (1, t)), transp=CLAQUE, br=1.25, le=0.05), **q)
    petale = dict(img="PetaleRare1", grille=4, ips=22, c="d3101c", c2="6a040c", br=1.2, rot=(-180, 180), rs=(-200, 200), transp=((0, 0), (0.75, 0), (1, 1)), drag=3, acc=-7, taille=((0, 0.2), (0.15, 0.4, 0.12), (1, 0.32, 0.1)))
    drap = dict(img="DrapSang1", br=1.15, le=0, fin=0.85, Transparency=suite(((0, 0), (0.75, 0), (1, 1))))
    cape = pour("JumpOverCourt", ruban("LeftHand", (-0.3, -0.1, 0), (0.3, -0.1, 0), "ffffff", "9a9a9a", vie=0.1, part2="RightHand", **drap))  # d'une main à l'autre
    flot = pour("RoueSautee", ruban("LeftHand", (-0.1, 0, 0), (-0.4, -1.35, 0.3), "ffffff", "9a9a9a", vie=0.15, **drap))
    return ("ff4a4a", "7a0c14", arme("Estoc", (0, -1, 0), "RoueSautee") + cape + flot + [
        point("Start", (0, SOL, 0), [onde("Onde", SANG, 3.3)]),
        point("Along", (0, 0, 0.2), [E("Petales", rate=8, vie=(0.4, 0.65), vit=(1, 4), etal=180, **petale)]),
        point("Arrival", (0, SOL, 0), [onde("OndeSombre", NUIT, 5.8, 0.46, z=0.45, br=1, le=0), onde("Onde", SANG, 5)]),
        point("Arrival", (0, -2.3, 0), [E("Petales", n=8, vie=(0.6, 1), vit=(9, 16), etal=(45, 180), vers="Top", **petale)]),
        point("Arrival", (0, 0.2, 0.2), [E("Cape", suit=True, **passe(3.6, vie=(0.62, 0.62), z=-1, rot=(200, 200)))], "UpperTorso", figure="JumpOverCourt"),
        point("Arrival", (3.6, 0, -4.2), [E("Pointe", "EclatDiamant1", n=1, vie=(0.26, 0.26), taille=((0, 2.6), (0.25, 2), (1, 0.05)), c="fff1d0", br=3.5, le=0.8, z=1)], figure="RoueSautee"),
        point("Dodge", (0, 0.1, 0), [  # olé
            E("Bouclier", "OndeChoc1", suit=True, n=1, vie=(0.3, 0.3), taille=((0, 0.8), (1, 3.4)), grille=4, c="ff5a4a", br=3, le=0.5, z=-0.6, rot=(-180, 180)), E("Petales", n=5, vie=(0.4, 0.7), vit=(8, 13), etal=180, **petale)]),
        point("Hero", (0, 2.4, 0.6), [
            E("Fumee", "FumeeCendre1", n=3, vie=(0.9, 1.25), taille=((0, 1.5), (0.2, 4.6), (1, 6.4)), grille=4, c="5a1416", c2="140506", br=1, z=-3.6, rot=(-180, 180), vit=(1, 3), etal=180, transp=((0, 0.5), (0.12, 0.1), (0.6, 0.25), (1, 1))),
            E("Taureau", "Taureau1", suit=True, n=1, vie=(1.15, 1.15), taille=((0, 4.4), (0.2, 5.6), (0.75, 6), (1, 7.4)), transp=((0, 0.4), (0.08, 0), (0.72, 0), (1, 1)), grille=4, br=1.35, le=0.05, z=-2.8),
            E("Braises", n=12, **gouttes(c="ffd9a0", c2="ff3a14", br=3, le=0.9, acc=5, vit=(8, 18), z=-2.4, vie=(0.5, 0.95)))]),
        point("Hero", (0, SOL, 0), [onde("GrandeOnde", "ff3a2a", 9.5, 0.58, br=3)]),
    ], SANS_FANTOMES)


# ------------------------------------------------------------------ LÉGENDAIRE : + les griffes creusent le sol
def tigre():
    GLACE, BLEU = "e6f6ff", "3a9dff"
    coup = dict(img="Griffe1", grille=4, c="ffffff", br=1.6, le=0.15, transp=((0, 0), (1, 0)))
    eclat = gouttes(c="f0faff", c2=BLEU, vit=(6, 13))
    pattes = [r for part, l in (("RightHand", 0.46), ("LeftHand", 0.46), ("RightFoot", 0.4), ("LeftFoot", 0.4)) for r in ruban(part, (-l, -0.1, 0), (l, -0.1, 0), GLACE, "2f7dff", vie=0.34, br=1.8, fin=0.8)]
    sillon = dict(img="GriffesSol1", n=1, vie=(1.25, 1.25), plat=True, z=0.4, br=1.5, transp=((0, 0), (0.7, 0), (1, 1)))
    return ("a8dcff", "e2f1ff", pattes + [
        point("Start", (0, SOL, 0.4), [E("Sillon", taille=((0, 1.5), (1, 1.5)), **sillon), onde("Onde", BLEU, 3.2)]),
        point("Start", (0, -2.4, 0), [E("Poussiere", n=6, **nuage("c4d2e8")), E("Eclats", n=6, **eclat)]),
        point("Along", (0, -0.2, 0), [E("Eclats", rate=30, **dict(eclat, vit=(1, 5)))]),
        point("Along", (0, -0.3, 0), [E("CoupDroit", rate=5, vie=(0.26, 0.3), taille=((0, 1.15), (1, 1.25)), rot=(-20, 20), z=0.5, **coup)], "RightHand"),
        point("Along", (0, -0.3, 0), [E("CoupGauche", rate=5, vie=(0.26, 0.3), taille=((0, 1.15), (1, 1.25)), rot=(40, 80), z=0.5, **coup)], "LeftHand"),
        point("Arrival", (-1.0, SOL, -1.2), [E("Sillon", taille=((0, 0.4), (0.06, 1.9), (1, 1.9)), **sillon)]),
        point("Arrival", (1.2, SOL, -0.7), [E("Sillon", taille=((0, 0.4), (0.06, 1.7), (1, 1.7)), **sillon)]),
        point("Arrival", (0, SOL, -0.6), [onde("OndeSombre", "0a1e5c", 5.6, 0.46, z=0.45, br=1, le=0), onde("Onde", "8fd0ff", 5)]),
        point("Arrival", (0, -2.4, -0.6), [
            E("Poussiere", n=10, **nuage("c4d2e8", vit=(10, 16), taille=((0, 0.5), (1, 1.5)))),
            E("Cailloux", "GemmeRoyale1", n=8, vie=(0.4, 0.6), vit=(10, 18), etal=38, vers="Top", acc=-58, rot=(-180, 180), rs=(-500, 500), taille=((0, 0.24, 0.1), (1, 0.16, 0.06)), c="8892ad", transp=CLAQUE)]),
        point("Dodge", (0, -0.2, 0), [
            E("Croix", suit=True, n=1, vie=(0.26, 0.26), taille=((0, 2.5), (1, 2.6)), rot=(-8, 8), z=1, **coup), E("Croix2", suit=True, n=1, vie=(0.34, 0.34), taille=((0, 2.3), (1, 2.4)), rot=(62, 76), z=0.9, **coup), E("Eclats", n=8, **dict(eclat, vit=(10, 17)))]),
        point("Hero", (0, 1.1, 0.4), [  # l'esprit du tigre rugit derrière lui
            E("Tigre", "TigreTete1", n=1, vie=(1, 1), taille=((0, 2.2), (0.12, 4), (0.2, 3.8), (0.7, 4), (1, 4.6)), transp=((0, 0.6), (0.1, 0), (0.65, 0.05), (1, 1)), br=1.25, z=-2.6, suit=True),
            E("Souffle", "OndeChoc1", n=2, vie=(0.4, 0.55), taille=((0, 1), (1, 6)), grille=4, c="8fd0ff", br=2, le=0.4, z=-3, rot=(-180, 180))]),
        point("Hero", (0, SOL, 0), [onde("GrandeOnde", "bfe6ff", 8, 0.55)]),
    ])


# ------------------------------------------------------------------ MYTHIQUE : va avec l'aura et la traînée Eclipse (onyx, rouge vif, jamais d'or)
def eclipse():
    """Le vol est une éclipse entière : l'anneau de feu s'ouvre en croissant, le corps devient l'ombre au milieu, puis l'éclat de diamant.
    À l'impact, le sol se fend et des lames d'onyx jaillissent autour du poing (ou au claquement de doigts, après la roue)."""
    SANG, BLANC = "ff2622", "ffe6dc"
    braise = gouttes(c="ffb09a", c2=SANG, br=3, le=0.9, acc=6)
    foudre = dict(img="FoudreEclipse1", grille=4, ips=18, rot=(-180, 180), br=2, le=0.3, transp=CLAQUE)
    onyx = dict(img="EclatOnyx1", grille=2, fixe=True, rot=(-180, 180), rs=(-260, 260), br=1.3, transp=((0, 0), (0.75, 0), (1, 1)))
    eclair = lambda t, **q: dict(dict(img="EclatDiamant1", n=1, vie=(0.24, 0.24), taille=((0, t), (0.25, t * 0.8), (1, 0.05)), c=BLANC, br=4, le=0.8, z=1.2), **q)
    lames = [r for part, l in (("RightHand", 0.5), ("LeftHand", 0.5)) for r in ruban(part, (-l, -0.1, 0), (l, -0.1, 0), "12030a", "2a0610", vie=0.4, br=1, le=0, fin=0.6) + ruban(part, (-0.14, -0.2, 0), (0.14, -0.2, 0), "ff4a3c", "a00812", vie=0.46, br=3, le=0.6, fin=0.5)]
    couronne = E("Couronne", "AnneauFeu1", suit=True, n=1, vie=(0.66, 0.66), taille=((0, 5.2), (0.2, 6.1), (1, 6.4)), transp=((0, 0), (1, 0)), grille=4, z=-1.4, br=1.5)
    ombre = {"name": "Ombre", "className": "Highlight", "properties": {"Enabled": False, "FillColor": rgb("0a0206"), "FillTransparency": 0.06, "OutlineColor": rgb("ff4030"), "OutlineTransparency": 0, "DepthMode": "Occluded"}}
    return ("ff4438", "8a0d18", lames + pieds(SANG, "3a0410", large=0.3, vie=0.3, br=2) + [
        ombre,
        point("Start", (0, 0, 0), [couronne], part="LowerTorso", figure="JumpOverCourt"),
        point("Start", (0, -0.2, 0), [couronne], figure="RoueSautee"),
        point("Start", (0, SOL, 0), [onde("OndeNoire", "0a0206", 4.4, 0.42, z=0.45, br=1, le=0), onde("Onde", SANG, 3.8, br=3), onde("OndeFine", BLANC, 2.6, 0.24, z=0.7, br=2)]),
        point("Along", (0, -0.2, 0), [
            E("Braises", rate=16, **dict(braise, vit=(2, 6))),
            E("Foudre", rate=6, vie=(0.12, 0.24), taille=((0, 1.5, 0.3), (1, 1.5, 0.3)), z=-0.4, **foudre)]),
        # le poing touche : un éclat, net et court ; après la roue, l'étincelle au bout des doigts
        point("Arrival", (0.4, -2.5, -1.4), [E("Choc", "MangaEclipse1", n=1, vie=(0.12, 0.12), taille=((0, 5), (1, 3.4)), c="ffffff", br=1.4, z=-1, rot=(-180, 180), transp=((0, 0), (1, 0))), E("Etoile", **eclair(3.4, retard=0.05))], figure="JumpOverCourt"),
        point("Arrival", (0, -0.2, 0), [E("Etoile", suit=True, **eclair(3, vie=(0.3, 0.3)))], part="RightHand", figure="RoueSautee"),
        point("Arrival", (0, SOL, -0.6), [
            E("Fissures", "FissureEclipse1", n=1, retard=0.03, vie=(1.2, 1.2), taille=((0, 1.4), (0.06, 6.4), (1, 6.6)), plat=True, z=0.4, rot=(-180, 180), br=1.6, transp=((0, 0), (0.6, 0), (1, 1))),
            E("Sceau", "SceauEclipse1", n=1, retard=0.03, vie=(0.95, 0.95), taille=((0, 0.8), (0.12, 3.3), (1, 3.6)), plat=True, z=0.55, br=2, rs=(110, 110), transp=((0, 0.2), (0.1, 0), (0.6, 0.1), (1, 1))),
            onde("OndeNoire", "0a0206", 8, 0.5, z=0.45, br=1, le=0, retard=0.05), onde("Onde", SANG, 7, 0.44, br=3, le=0.6, retard=0.05), onde("OndeFine", BLANC, 5, 0.22, z=0.7, br=3)]),
        point("Arrival", (0, SOL + 3.6, -0.6), [  # pied des lames : 0,86 de la case, soit 0,72 demi-taille sous le milieu
            E("Lames", "CouronneOnyx1", n=1, retard=0.05, vie=(0.62, 0.62), taille=((0, 5.2), (1, 5.2)), transp=((0, 0), (1, 0)), grille=4, debout=True, z=-1.6, br=1.15)]),
        point("Arrival", (0, -2.3, -0.6), [
            E("Onyx", n=12, retard=0.05, vie=(0.45, 0.75), vit=(13, 24), etal=(48, 180), vers="Top", acc=-58, taille=((0, 0.46, 0.16), (1, 0.26, 0.08)), **onyx), E("Braises", n=16, retard=0.03, **dict(braise, vit=(10, 22), vie=(0.3, 0.6))),
            E("Foudre", n=3, retard=0.1, vie=(0.15, 0.34), taille=((0, 1.9, 0.4), (1, 1.9, 0.4)), vit=(4, 9), etal=(0, 180), drag=6, **foudre)]),
        point("Dodge", (0, -0.2, 0), [
            E("Diamant", suit=True, **eclair(3.2, vie=(0.3, 0.3), rot=(-20, 20))), E("Foudre", suit=True, n=4, vie=(0.12, 0.28), taille=((0, 1.8, 0.4), (1, 1.8, 0.4)), z=0.4, **foudre),
            E("Braises", n=12, **dict(braise, vit=(10, 19)))]),
        point("Hero", (0, 1.4, 0.4), [  # l'éclipse totale se lève derrière lui
            E("Impact", "MangaEclipse1", n=1, vie=(0.12, 0.12), taille=((0, 7), (1, 8.5)), c="ffffff", br=1.2, z=-3.6, transp=((0, 0), (1, 0)), rot=(-180, 180)),
            E("Couronne", "CouronneEclipse1", n=1, vie=(1.2, 1.2), taille=((0, 2), (0.12, 8), (1, 9)), br=2.2, le=0.3, z=-3.4, rs=(25, 25), transp=((0, 0.4), (0.12, 0), (0.6, 0.05), (1, 1)), suit=True),
            E("Lune", "LuneNoire1", n=1, vie=(1.2, 1.2), taille=((0, 1.4), (0.12, 4.7), (1, 5)), br=1.4, z=-3, transp=((0, 0.4), (0.1, 0), (0.7, 0), (1, 1)), suit=True),
            E("Diamant", suit=True, **eclair(6, retard=0.12, vie=(0.4, 0.4)))]),
        point("Hero", (0, SOL, 0), [
            E("GrandSceau", "SceauEclipse1", n=1, vie=(1.25, 1.25), taille=((0, 2), (0.15, 6.4), (1, 7)), plat=True, z=0.5, br=2, rs=(-70, -70), transp=((0, 0.3), (0.1, 0), (0.7, 0.05), (1, 1))), onde("GrandeOnde", SANG, 12, 0.6, br=3)]),
    ], {"SnapDelay": 0.08})


STYLES = {"Shinobi": shinobi, "FreeRunner": free_runner, "BBoy": bboy, "PerfectTen": perfect_ten, "CrashDummy": crash_dummy,
          "MartialSpirit": martial, "PrimaDonna": prima, "ZeroGravity": gravite, "Showstopper": showstopper, "SkySurfer": surfeur, "TigerInstinct": tigre, "TotalEclipse": eclipse, "Valkyrie": valkyrie, "Matador": matador}

if __name__ == "__main__":
    dossier = os.path.join(ICI, "..", "..", "assets", "Cosmetics", "Figures")
    os.makedirs(dossier, exist_ok=True)
    for nom, f in STYLES.items():
        c, ombre, enfants, *plus = f()
        modele = {"className": "Folder", "attributes": {"Color": {"Color3": rgb(c)}, "GhostColor": {"Color3": rgb(ombre)}, **(plus[0] if plus else {})}, "children": enfants}
        json.dump(modele, open(os.path.join(dossier, nom + ".model.json"), "w", encoding="utf-8", newline="\n"), indent="\t")
        compte = {}
        for a in (a for a in enfants if a["className"] == "Attachment"):
            for e in a.get("children", ()):
                compte[a["name"]] = compte.get(a["name"], 0) + e.get("attributes", {}).get("EmitCount", 0) + e["properties"]["Rate"] * 0.6
        rubans = sum(a["className"] in ("Trail", "Beam") for a in enfants)
        print(f"{nom:14} {rubans} rubans, " + (", ".join(f"{k} {v:.0f}" for k, v in compte.items()) or "aucune particule"))
