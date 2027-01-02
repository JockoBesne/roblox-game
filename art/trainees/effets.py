"""Écrit assets/Cosmetics/Trails/<Id>.model.json : les traînées de dash (#160), montées en couches comme les auras.
Usage : python art/trainees/effets.py   (depuis la racine du dépôt)
Une couche = (moment, points, image, réglages) avec les champs des fiches d'aura (blender/auras/poser_fiche.luau) :
suit = reste sur le joueur après le dash, taille = demi-largeur à l'écran, z = ZOffset (négatif = derrière le corps), ips = planche en boucle, file = couchée dans le sens du dash (la droite de l'image vers l'avant), plat = posée au sol, tunnel = debout, traversée par le joueur.
Le sol est à -3 sous le point du joueur ; ce qui est à plat est remonté un peu (z) pour les petits personnages.
Moments : Start et Arrival éclatent une fois (n particules) ; Along émet pendant le dash, sur le joueur, et laisse ses
particules derrière lui (rate par seconde ; le dash dure 0,25 s, donc rate 40 = 10 particules). Ses points sont reculés
(z > 0) de presque la longueur du dessin, sinon les traits dépassent devant le joueur à l'arrivée.
Règle : le joueur doit toujours voir les balles (2 à 4 studs). Une traînée fait donc moins de 2 studs d'épaisseur, s'efface
en moins de 0,4 s, et tout Along est repoussé de RECUL : une balle qui la traverse passe devant."""
import copy
import json
import os

ICI = os.path.dirname(os.path.abspath(__file__))
IMAGES = json.load(open(os.path.join(ICI, "images.json"), encoding="utf-8"))  # nom du dessin -> adresse Roblox


def suite(points):
    return {"NumberSequence": {"keypoints": [{"time": p[0], "value": p[1], "envelope": p[2] if len(p) > 2 else 0} for p in points]}}


def plage(q):
    return {"NumberRange": list(q)}


def emetteur(nom, img, n=0, rate=0, vie=(0.3, 0.5), taille=((0, 1), (1, 1)), transp=((0, 0), (1, 1)), c="ffffff", c2=None, br=1, le=0,
             z=0, rot=(0, 0), rs=(0, 0), vit=(0.001, 0.001), etal=0, acc=0, drag=0, squash=0, grille=1, ips=None, fixe=False, file=False, plat=False, tunnel=False, suit=False, vers="Front"):
    couleur = lambda h: [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    p = {
        "Enabled": False, "Rate": rate, "Texture": IMAGES[img], "Lifetime": plage(vie), "Size": suite(taille), "Transparency": suite(transp),
        "Color": {"ColorSequence": {"keypoints": [{"time": 0, "color": couleur(c)}, {"time": 1, "color": couleur(c2 or c)}]}},
        "Brightness": br, "LightEmission": le, "LightInfluence": 0, "ZOffset": z, "Rotation": plage(rot), "RotSpeed": plage(rs),
        "Speed": plage(vit), "SpreadAngle": list(etal) if isinstance(etal, tuple) else [etal, etal], "Drag": drag, "Squash": suite(((0, squash), (1, squash))), "Acceleration": [0, acc, 0], "LockedToPart": suit,
        "EmissionDirection": "Top" if plat else vers, "Orientation": "VelocityPerpendicular" if plat or tunnel else "VelocityParallel" if file else "FacingCamera",
    }
    if grille > 1:
        p["FlipbookLayout"] = f"Grid{grille}x{grille}"
        boucle = bool(ips) or fixe  # fixe : une case au hasard, qui ne bouge pas
        p["FlipbookMode"] = "Loop" if boucle else "OneShot"
        p["FlipbookStartRandom"], p["FlipbookBlendFrames"] = boucle, not boucle
        if boucle:
            p["FlipbookFramerate"] = plage((ips or 0, ips or 0))
    e = {"name": nom, "className": "ParticleEmitter", "properties": p}
    if n:
        e["attributes"] = {"EmitCount": n}
    return e


RECUL = 1.5  # studs
CLAQUE = ((0, 0), (0.82, 0), (1, 1))  # net jusqu'au bout : un éclair à moitié effacé fait sale

# --- Static : va avec l'aura Live Wire. Éclairs cassés qui claquent sur tout le trajet, contour noir, étincelles.
def static():
    grands = dict(img="EclairRare2Grands", grille=2, ips=16, rot=(-180, 180))
    petits = dict(img="EclairRare2Planche", grille=4, ips=20, rot=(-180, 180), c="28c2ff", br=2.5, le=0.8, z=-0.6, transp=CLAQUE)
    etinc = dict(img="Etincelle1", vie=(0.25, 0.55), taille=((0, 0.3, 0.08), (1, 0)), c="8ce4ff", c2="28a0ff", br=3, le=1, vit=(5, 13), etal=180, drag=4, acc=-14)
    fumee = dict(img="FumeeCommune4", c="1450ff", le=1, z=-0.8, rot=(-180, 180), rs=(-90, 90))
    return {
        "Start": [((0, 0, 0), [
            emetteur("Fumee", n=2, vie=(0.2, 0.3), taille=((0, 1.4), (1, 2.3)), **fumee),
            emetteur("EclairsNoirs", n=1, vie=(0.3, 0.4), taille=((0, 2.6), (1, 2.6)), c="02081e", z=-0.4, transp=CLAQUE, **grands),
            emetteur("GrandsEclairs", n=2, vie=(0.2, 0.4), taille=((0, 2.3), (1, 2.3)), c="28c2ff", br=3, le=0.8, z=0.8, transp=CLAQUE, **grands),
            emetteur("Etincelles", n=8, **etinc),
        ])],
        "Along": [
            ((0, 0, 0.8), [
                emetteur("Fumee", rate=24, vie=(0.2, 0.3), taille=((0, 1.1), (1, 1.5)), **fumee),
                emetteur("EclairsNoirs", rate=14, vie=(0.22, 0.32), taille=((0, 1.8), (1, 1.8)), c="02081e", z=-0.9, transp=CLAQUE, **grands),
                emetteur("GrandsEclairs", rate=22, vie=(0.18, 0.35), taille=((0, 1.6), (1, 1.6)), c="28c2ff", br=3, le=0.8, z=-0.4, transp=CLAQUE, **grands),
                emetteur("Etincelles", rate=28, **etinc),
            ]),
            ((0, 1.1, 0.6), [emetteur("PetitsEclairs", rate=14, vie=(0.12, 0.3), taille=((0, 0.9, 0.2), (1, 0.9, 0.2)), **petits)]),
            ((0, -1.6, 0.6), [emetteur("PetitsEclairs", rate=16, vie=(0.12, 0.32), taille=((0, 1, 0.25), (1, 1, 0.25)), **petits)]),
        ],
        "Arrival": [((0, 0, 0), [
            emetteur("PetitsEclairs", n=3, vie=(0.12, 0.35), taille=((0, 1.9, 0.3), (1, 1.9, 0.3)), **petits),
            emetteur("Etincelles", n=6, **etinc),
        ])],
    }


# --- Petal Storm : va avec l'aura Sakura Twister. Lames de vent couchées le long du dash, pétales qui restent en l'air.
def petales():
    file = dict(grille=4, file=True, vit=(1, 2.5))
    # la lame dessinée monte à 28° : à 152 (28 pour son miroir) elle est couchée, sa tête pleine vers l'avant
    clair = dict(c="ffd7e8", br=1.5, le=0.25, transp=((0, 0), (0.7, 0), (1, 0.6)), **file)
    fond = dict(c="e11478", br=1, le=0.6, z=-0.8, transp=((0, 0.25), (0.6, 0.35), (1, 1)), **file)
    petale = dict(img="PetaleRare1", grille=4, ips=26, c="ffbedc", c2="ffa5cd", br=1.2, z=-0.4, rot=(-180, 180), rs=(-220, 220),
                  taille=((0, 0.3), (0.12, 0.5, 0.15), (1, 0.4, 0.15)), transp=((0, 0), (0.75, 0), (1, 1)), drag=3.5, acc=-3.5)
    return {
        "Start": [((0, 0, 0), [
            emetteur("Fond", "VentCorps1", n=1, vie=(0.35, 0.35), taille=((0, 1.8), (1, 2.6)), grille=4, c="e11478", le=0.7, z=-0.8, transp=((0, 0.1), (0.6, 0.2), (1, 1))),
            emetteur("Petales", n=5, vie=(0.5, 0.8), vit=(4, 9), etal=180, **petale),
        ])],
        "Along": [
            ((0, -0.5, 1), [
                emetteur("Fond", "LameVentRare1", rate=16, vie=(0.3, 0.4), taille=((0, 1.5), (1, 1.6)), rot=(146, 158), **fond),
            ]),
            ((0, 0, 0.4), [emetteur("Petales", rate=28, vie=(0.45, 0.8), vit=(3, 7), etal=70, vers="Top", **petale)]),
            ((0, -0.1, 0.9), [emetteur("Lames", "LameVentRare1", rate=13, vie=(0.25, 0.33), taille=((0, 1.2, 0.2), (1, 1.35, 0.2)), rot=(136, 172), z=0.7, **clair)]),
            ((0, -1.1, 0.8), [emetteur("Lames", "LameVentRare1Miroir", rate=10, vie=(0.25, 0.35), taille=((0, 1.1, 0.2), (1, 1.3, 0.2)), rot=(14, 40), z=0.7, **clair)]),
        ],
        "Arrival": [((0, 0, 0), [emetteur("Petales", n=4, vie=(0.45, 0.7), vit=(8, 13), etal=180, **petale)])],
    }


# --- Ink Stroke : coups de pinceau qui se posent derrière le joueur puis sèchent et se déchirent ; encre noire, papier
# ivoire dessous (lisible dans une arène sombre), une pointe de vermillon comme sur les estampes.
def encre():
    NOIR, IVOIRE, VERMILLON = "0e0b14", "f2e8d2", "d8301c"
    coup = dict(img="EncreCoup1", grille=4, file=True, squash=0.4, vit=(0.6, 1.4), transp=((0, 0), (0.85, 0), (1, 0.6)))
    tache = dict(img="EncreTaches1", grille=4, fixe=True, rot=(-180, 180))
    goutte = dict(img="Etincelle1", file=True, squash=-1.2, vit=(5, 11), etal=180, drag=2, acc=-30, transp=((0, 0), (0.8, 0), (1, 1)))
    return {
        "Start": [((0, 0, 0), [
            emetteur("Papier", n=1, vie=(0.3, 0.3), taille=((0, 1.2), (0.15, 1.95), (1, 2.05)), transp=((0, 0.25), (0.6, 0.3), (1, 1)), c=IVOIRE, le=0.2, z=-0.9, **tache),
            emetteur("Tache", n=1, vie=(0.3, 0.35), taille=((0, 1.1), (0.15, 1.75), (1, 1.8)), transp=CLAQUE, c=NOIR, z=-0.4, **tache),
            emetteur("Gouttes", n=4, vie=(0.3, 0.5), taille=((0, 0.26, 0.1), (1, 0.12, 0.06)), c=NOIR, **goutte),
        ])],
        "Along": [
            ((0, -0.3, 1.3), [
                emetteur("Papier", rate=22, vie=(0.3, 0.4), taille=((0, 1.55), (1, 1.65)), c=IVOIRE, le=0.3, z=-1, rot=(-102, -78), **coup),
                emetteur("Coup", rate=22, vie=(0.28, 0.38), taille=((0, 1.25), (1, 1.35)), c=NOIR, z=-0.5, rot=(-97, -83), **coup),
                emetteur("GouttesClaires", rate=8, vie=(0.3, 0.5), taille=((0, 0.22, 0.08), (1, 0.1, 0.05)), c=IVOIRE, le=0.3, **goutte),
                emetteur("Gouttes", rate=12, vie=(0.3, 0.5), taille=((0, 0.24, 0.1), (1, 0.1, 0.05)), c=NOIR, **goutte),
                emetteur("Vermillon", rate=12, vie=(0.35, 0.5), taille=((0, 0.3, 0.1), (1, 0.12, 0.06)), c=VERMILLON, **goutte),
            ]),
            ((0, -1.1, 0.8), [emetteur("Meche", rate=14, vie=(0.25, 0.35), taille=((0, 0.8, 0.15), (1, 0.9, 0.15)), c=NOIR, rot=(-98, -78), z=-0.5, **coup)]),
        ],
        "Arrival": [((0, 0, 0), [
            emetteur("Tache", n=1, vie=(0.22, 0.28), taille=((0, 0.8), (0.2, 1.35), (1, 1.4)), transp=CLAQUE, c=NOIR, z=-0.4, **tache),
            emetteur("Gouttes", n=4, vie=(0.3, 0.45), taille=((0, 0.24, 0.1), (1, 0.1, 0.05)), c=NOIR, **goutte),
        ])],
    }


SOL = -2.85
DEBOUT = (-6, 6)
COUCHE = (-95, -85)  # un dessin dont le haut est l'avant du dash


def eclaboussures(**plus):
    """gouttes de lumière étirées dans le sens de leur vol"""
    return dict(dict(img="Etincelle1", file=True, squash=-1.2, vit=(5, 12), etal=180, drag=3, transp=((0, 0), (0.7, 0), (1, 1))), **plus)


# --- Flame Streak : des flammes d'anime qui partent en arrière puis se redressent, rouges dessous, jaunes au coeur ; braises.
def flammes():
    f = dict(img="FlammeRare1", grille=4, file=True, vers="Back", vit=(2, 5), acc=16, rot=(-102, -78), transp=((0, 0), (0.8, 0), (1, 1)))
    braise = eclaboussures(c="ffb03c", c2="ff3c0a", br=3, le=0.9, acc=5, taille=((0, 0.17, 0.06), (1, 0.03)), vie=(0.35, 0.65), vit=(2, 7))
    suie = dict(img="BrumeRare1", grille=4, ips=14, c="2a0d08", rot=(-180, 180), transp=((0, 0.35), (1, 1)))
    return {
        "Start": [((0, -0.9, 0.3), [
            emetteur("Fond", n=2, vie=(0.3, 0.36), taille=((0, 1.5), (1, 1.8)), c="d8240a", le=0.3, z=-0.6, **f),
            emetteur("Flammes", n=2, vie=(0.26, 0.34), taille=((0, 1.1), (1, 1.35)), c="ff8a1c", br=1.8, le=0.6, **f),
            emetteur("Braises", n=7, **braise),
        ])],
        "Along": [
            ((0, -0.7, 0.9), [
                emetteur("Suie", rate=12, vie=(0.3, 0.4), taille=((0, 0.8), (1, 1.2)), z=-1, **suie),
                emetteur("Fond", rate=30, vie=(0.28, 0.36), taille=((0, 1.35, 0.2), (1, 1.5, 0.2)), c="d8240a", le=0.3, z=-0.6, **f),
                emetteur("Flammes", rate=30, vie=(0.24, 0.34), taille=((0, 0.95, 0.2), (1, 1.15, 0.2)), c="ff8a1c", br=1.8, le=0.6, z=-0.3, **f),
                emetteur("Braises", rate=30, **braise),
            ]),
            ((0, -1.1, 0.8), [emetteur("Coeur", rate=24, vie=(0.18, 0.28), taille=((0, 0.6, 0.12), (1, 0.7, 0.12)), c="ffe68c", br=2.5, le=0.8, **f)]),
        ],
        "Arrival": [((0, -1.6, 0.4), [
            emetteur("Flammes", n=2, vie=(0.24, 0.32), taille=((0, 0.9), (1, 1.1)), c="ff8a1c", br=1.8, le=0.6, z=-0.4, **f),
            emetteur("Braises", n=6, **braise),
        ])],
    }


# --- Wind Rush : un tire-bouchon de vent blanc, ombré de bleu-gris pour rester lisible sur le sable, et des filets d'air.
def vent():
    spirale = dict(img="VentSpirale1", grille=4, file=True, vit=(0.5, 1), rot=COUCHE)
    filet = dict(img="Etincelle1", file=True, vit=(0.5, 1), squash=-2.6, vie=(0.2, 0.32), taille=((0, 0.1), (0.3, 0.26, 0.08), (1, 0.02)), c="f4fbff", br=1.5, le=0.3, transp=((0, 0.1), (1, 0.6)))
    souffle = dict(img="BrumeRare1", grille=4, ips=18, c="e6f0f5", rot=(-180, 180), transp=((0, 0.45), (1, 1)))
    rond = dict(img="VentCorps2", grille=4, ips=22, rot=(-180, 180), rs=(200, 320), transp=((0, 0), (0.55, 0.1), (1, 1)))
    return {
        "Start": [
            ((0, -0.2, 0), [
                emetteur("Ombre", n=1, vie=(0.3, 0.3), taille=((0, 0.9), (1, 2.1)), c="5b86a0", z=-0.9, **rond),
                emetteur("Rond", n=1, vie=(0.3, 0.3), taille=((0, 0.8), (1, 1.9)), c="f4fbff", br=1.5, le=0.3, z=-0.6, **rond),
            ]),
            ((0, -2.5, 0), [emetteur("Souffle", n=4, vie=(0.3, 0.45), vit=(4, 7), etal=(0, 180), drag=5, taille=((0, 0.4), (1, 1)), **souffle)]),
        ],
        "Along": [
            ((0, -0.2, 1.9), [
                emetteur("Ombre", rate=22, vie=(0.34, 0.4), taille=((0, 2.3), (1, 2.6)), c="4f7d99", z=-0.4, transp=((0, 0.15), (0.7, 0.3), (1, 1)), **spirale),
                emetteur("Spirale", rate=22, vie=(0.34, 0.4), taille=((0, 2.15), (1, 2.45)), c="f8fdff", br=1.8, le=0.25, **spirale),
            ]),
            ((0, 0.9, 0.9), [emetteur("Filets", rate=14, **filet)]),
            ((0, -1.5, 0.9), [emetteur("Filets", rate=16, **filet)]),
            ((0, -2.6, 0.6), [emetteur("Souffle", rate=12, vie=(0.25, 0.4), vit=(0.5, 2), etal=60, taille=((0, 0.35), (1, 0.8)), **souffle)]),
        ],
        "Arrival": [((0, -2.5, 0), [emetteur("Souffle", n=5, vie=(0.3, 0.45), vit=(5, 8), etal=(0, 180), drag=5, taille=((0, 0.4), (1, 1)), **souffle)])],
    }


# --- Phantom Step : trois copies du joueur (attribut Ghosts, Controllers/Ghosts) dans une brume d'outre-tombe, feux follets.
def fantome():
    brume = dict(img="BrumeRare1", grille=4, ips=14, rot=(-180, 180), rs=(-60, 60), c="19c983", le=0.4, transp=((0, 0.25), (0.6, 0.45), (1, 1)))
    nuit = dict(brume, c="04261c", le=0, z=-0.6)
    follet = dict(img="FlammeRare1", grille=4, rot=DEBOUT, vit=(0.5, 2), vers="Top", c="6affba", br=2, le=0.6, transp=((0, 0), (0.8, 0), (1, 1)))
    return {
        "Start": [((0, -2.1, 0), [
            emetteur("Nuit", n=4, vie=(0.3, 0.4), vit=(3, 6), etal=(0, 180), drag=5, taille=((0, 0.6), (1, 1.3)), **nuit),
            emetteur("Brume", n=5, vie=(0.3, 0.45), vit=(3, 7), etal=(0, 180), drag=5, taille=((0, 0.6), (1, 1.2)), **brume),
            emetteur("Follets", n=3, vie=(0.3, 0.4), taille=((0, 0.6, 0.15), (1, 0.75, 0.15)), **dict(follet, vit=(2, 5), etal=60)),
        ])],
        "Along": [
            ((0.3, -2.1, 0.6), [
                emetteur("Nuit", rate=26, vie=(0.3, 0.42), vit=(0.5, 2), etal=70, taille=((0, 0.9), (1, 1.4)), **nuit),
                emetteur("Brume", rate=42, vie=(0.3, 0.48), vit=(0.5, 2.5), etal=70, taille=((0, 0.75, 0.2), (1, 1.3, 0.2)), **brume),
            ]),
            ((0, -1.7, 0.7), [
                emetteur("FolletsSombres", rate=18, vie=(0.28, 0.42), taille=((0, 0.8, 0.2), (1, 0.95, 0.2)), **dict(follet, c="0a5c3e", br=1, le=0, z=-0.3)),
                emetteur("Follets", rate=24, vie=(0.26, 0.42), taille=((0, 0.55, 0.2), (1, 0.7, 0.2)), **follet),
            ]),
        ],
        "Arrival": [  # les âmes sont aspirées : l'anneau se referme sur le joueur
            ((0, SOL, 0), [emetteur("Aspiration", "OndeChoc1", n=2, vie=(0.24, 0.3), taille=((0, 3.4), (1, 0.6)), plat=True, grille=4, z=0.5, c="3dffa8", br=2, le=0.5, rot=(-180, 180))]),
            ((0, -1.9, 0.2), [emetteur("Follets", n=6, vie=(0.3, 0.45), taille=((0, 0.55, 0.15), (1, 0.7, 0.15)), z=-0.5, **dict(follet, vit=(3, 7), etal=60, drag=3))]),
        ],
    }


# --- Hero Landing : lignes de vitesse blanches et bleu nuit, puis le sol se fissure, l'onde part et la poussière roule.
def heros():
    ligne = dict(img="RayonRoyal1", file=True, squash=0.75, vit=(0.5, 1), rot=(89, 91), vie=(0.18, 0.3), transp=((0, 0), (0.6, 0.1), (1, 1)))  # pied vif devant
    blanc, or_, nuit = dict(ligne, c="ffffff", br=2.5, le=0.4), dict(ligne, c="ffc83c", br=2.5, le=0.5), dict(ligne, c="101c40")
    poussiere = dict(img="BrumeRare1", grille=4, ips=14, rot=(-180, 180), rs=(-80, 80), c="d9c9a8", c2="efe6d2", transp=((0, 0.15), (0.5, 0.35), (1, 1)))
    ligne_en = lambda x, y, z, rate, taille, teinte: ((x, y, z), [emetteur("Ligne", rate=rate, taille=((0, taille, 0.35 * taille), (1, 0.7 * taille, 0.2 * taille)), **teinte)])
    return {
        "Start": [((0, -2.5, 0), [emetteur("Poussiere", n=5, vie=(0.3, 0.45), vit=(4, 8), etal=(0, 180), drag=5, taille=((0, 0.4), (1, 1.1)), **poussiere)])],
        "Along": [  # x, y, z inégaux : des traits tracés à la main, pas une grille
            ligne_en(0.3, 1.7, 1.6, 7, 1.9, blanc), ligne_en(-0.8, 1.15, 2.2, 9, 1.3, nuit), ligne_en(0.7, 0.75, 1.3, 11, 3, blanc), ligne_en(-0.3, 0.1, 1.9, 8, 2.2, or_),
            ligne_en(0.9, -0.35, 1.5, 8, 1.6, nuit), ligne_en(-0.6, -0.8, 1.2, 11, 2.8, blanc), ligne_en(0.2, -1.45, 2.1, 9, 1.5, or_), ligne_en(-0.2, -1.95, 1.5, 9, 2.3, blanc),
        ],
        "Arrival": [
            ((0, SOL, 0), [
                emetteur("Fissures", "FissureSol1", n=1, vie=(0.85, 0.85), taille=((0, 0.8), (0.07, 2.7), (1, 2.75)), plat=True, z=0.4, rot=(-180, 180), transp=((0, 0), (0.6, 0), (1, 1))),
                emetteur("Onde", "OndeChoc1", n=1, vie=(0.34, 0.34), taille=((0, 0.6), (0.4, 3.6), (1, 4.8)), plat=True, grille=4, z=0.6, c="fff3d6", br=2, le=0.3, rot=(-180, 180)),
            ]),
            ((0, -2.4, 0), [
                emetteur("Poussiere", n=12, vie=(0.4, 0.65), vit=(10, 15), etal=(0, 180), drag=5, acc=2, taille=((0, 0.5), (0.4, 1), (1, 1.4)), **poussiere),
                emetteur("Cailloux", "GemmeRoyale1", n=8, vie=(0.4, 0.6), vit=(10, 18), etal=38, vers="Top", acc=-58, rot=(-180, 180), rs=(-500, 500), taille=((0, 0.24, 0.1), (1, 0.16, 0.06)), c="6f6252", transp=((0, 0), (0.85, 0), (1, 1))),
                emetteur("Choc", "EclatDiamant1", n=1, vie=(0.16, 0.16), taille=((0, 2.8), (1, 0.4)), c="fff0c0", br=3, le=0.8, z=0.4),
            ]),
        ],
    }


# --- Ice Breaker : le givre pousse au sol derrière le joueur, puis une couronne de cristaux jaillit et vole en éclats.
def glace():
    givre = dict(img="FiletsEpique1Glace", grille=4, plat=True, z=0.4, rot=(-180, 180), br=1.8, le=0.3)
    brume = dict(img="BrumeRare1", grille=4, ips=14, rot=(-180, 180), c="cdeeff", transp=((0, 0.4), (1, 1)))
    flocon = dict(img="Flocon2", grille=2, fixe=True, rot=(-180, 180), rs=(-160, 160), acc=-5, drag=2, transp=((0, 0), (0.7, 0), (1, 1)))
    eclat = dict(img="EclatDiamant1", c="d8f4ff", br=2.5, le=0.9, vie=(0.15, 0.3), taille=((0, 0), (0.4, 0.5, 0.2), (1, 0)), vit=(0.5, 3), etal=180)
    trait = dict(img="RayonRoyal1", file=True, squash=0.75, vit=(0.5, 1), rot=(89, 91), vie=(0.2, 0.32), transp=((0, 0), (0.6, 0.1), (1, 1)))
    return {
        "Start": [
            ((0, SOL, 0), [emetteur("Givre", n=1, vie=(0.6, 0.6), taille=((0, 1.6), (1, 1.9)), **givre)]),
            ((0, -1.4, 0), [emetteur("Flocons", n=4, vie=(0.4, 0.6), vit=(3, 7), etal=180, taille=((0, 0.3, 0.1), (1, 0.2, 0.08)), **flocon)]),
        ],
        "Along": [
            ((0, SOL, 0.4), [emetteur("Givre", rate=22, vie=(0.5, 0.65), taille=((0, 1.35, 0.2), (1, 1.6, 0.2)), **givre)]),
            ((0, -2.3, 0.6), [emetteur("Brume", rate=18, vie=(0.3, 0.45), taille=((0, 0.5), (1, 1)), **brume)]),
            ((0.4, -2.35, 0.5), [emetteur("Cristaux", "CristalBrise1", rate=15, vie=(0.45, 0.55), taille=((0, 0.95, 0.25), (1, 0.95, 0.25)), grille=4)]),
            ((-0.6, -2.5, 0.9), [emetteur("Cristaux", "CristalBrise1", rate=13, vie=(0.4, 0.5), taille=((0, 0.7, 0.2), (1, 0.7, 0.2)), grille=4)]),
            ((0, 0.4, 1.4), [emetteur("Traits", rate=10, taille=((0, 2.4, 0.8), (1, 1.6, 0.5)), c="1f6fd0", **trait)]),
            ((0, -0.7, 1), [
                emetteur("Traits", rate=11, taille=((0, 2.4, 0.8), (1, 1.7, 0.5)), c="8fdcff", br=1.8, le=0.4, **trait),
                emetteur("Flocons", rate=18, vie=(0.35, 0.6), vit=(1, 4), etal=180, taille=((0, 0.28, 0.1), (1, 0.18, 0.06)), **flocon),
                emetteur("Eclats", rate=18, **eclat),
            ]),
        ],
        "Arrival": [
            ((0, SOL, 0), [emetteur("Givre", n=2, vie=(0.8, 0.9), taille=((0, 1.8), (0.2, 2.4), (1, 2.6)), **givre)]),
            ((0, -1.05, 0.3), [
                emetteur("Cristaux", "CristalBrise1", n=1, vie=(0.62, 0.62), taille=((0, 3.1), (1, 3.1)), grille=4, z=-0.9),
                emetteur("Eclats", n=5, **dict(eclat, vit=(5, 10))),
            ]),
            ((0, -2.4, -1.1), [emetteur("PetitsCristaux", "CristalBrise1", n=1, vie=(0.5, 0.5), taille=((0, 0.95), (1, 0.95)), grille=4, z=0.6)]),
            ((0, -2.3, 0), [emetteur("Brume", n=6, vie=(0.35, 0.5), vit=(5, 9), etal=(0, 180), drag=5, taille=((0, 0.5), (1, 1.2)), **brume)]),
        ],
    }


# --- Thunder God : la foudre d'or tombe au départ, le joueur devient éclair dans un nuage d'orage, l'anneau frappe à l'arrivée.
def foudre():
    OR, VIOLET, NUIT = "ffd23c", "6a30ff", "130630"
    eclair = dict(img="FoudreDieu1", grille=4)
    long = dict(eclair, file=True, vit=(0.3, 0.6), transp=CLAQUE)
    nuage = dict(img="FumeeCommune1", rot=(-180, 180), rs=(-90, 90), transp=((0, 0.1), (0.5, 0.3), (1, 1)))
    etinc = eclaboussures(c="fff2b0", c2="ffb81e", br=3, le=1, acc=-24, vie=(0.25, 0.5), taille=((0, 0.24, 0.08), (1, 0.05)))
    return {
        "Start": [
            ((0, 1.1, 0), [  # vu de derrière, il tombe devant la caméra : mince et bref
                emetteur("ColonneNuit", n=1, vie=(0.21, 0.21), taille=((0, 4.6), (1, 4.6)), c=NUIT, z=-1.4, **eclair),
                emetteur("ColonneViolette", n=1, vie=(0.22, 0.22), taille=((0, 4.5), (1, 4.5)), c=VIOLET, br=2, le=0.6, z=-1, **eclair),
                emetteur("Colonne", n=1, vie=(0.2, 0.2), taille=((0, 4.4), (1, 4.4)), c=OR, br=2.5, le=0.7, z=-0.6, **eclair),
            ]),
            ((0, SOL, 0), [
                emetteur("Onde", "OndeChoc1", n=1, vie=(0.28, 0.28), taille=((0, 0.4), (1, 2.6)), plat=True, grille=4, z=0.5, c=OR, br=3, le=0.7),
            ]),
            ((0, -2, 0), [
                emetteur("Orage", n=2, vie=(0.3, 0.4), taille=((0, 0.9), (1, 1.9)), c="2c1370", z=-0.8, **nuage),
                emetteur("Etincelles", n=8, **etinc),
            ]),
        ],
        "Along": [
            ((0, -0.2, 1.7), [
                emetteur("Orage", rate=26, vie=(0.25, 0.36), taille=((0, 0.95), (1, 1.4)), c="2c1370", z=-1, **nuage),
                emetteur("TraitNuit", rate=14, vie=(0.24, 0.34), taille=((0, 2.5), (1, 2.5)), c=NUIT, z=-0.7, rot=(-100, -80), **long),
                emetteur("TraitViolet", rate=13, vie=(0.22, 0.34), taille=((0, 2.5), (1, 2.5)), c=VIOLET, br=2.5, le=0.7, z=-0.4, rot=(-104, -76), **long),
                emetteur("Trait", rate=17, vie=(0.18, 0.32), taille=((0, 2.3), (1, 2.3)), c=OR, br=3, le=0.8, rot=(-97, -83), **long),
                emetteur("Etincelles", rate=34, **etinc),
            ]),
        ],
        "Arrival": [
            ((0, SOL, 0), [
                emetteur("OndeViolette", "OndeChoc1", n=1, vie=(0.4, 0.4), taille=((0, 0.6), (0.4, 3.4), (1, 4.6)), plat=True, grille=4, z=0.5, c=VIOLET, br=2.5, le=0.6),
                emetteur("Anneau", "EclairRare2", n=2, vie=(0.3, 0.42), taille=((0, 1), (0.4, 3), (1, 3.6)), plat=True, grille=2, ips=16, z=0.7, c=OR, br=4, le=0.8, rot=(-180, 180), rs=(-200, 200), transp=CLAQUE),
            ]),
            ((0, -1.9, 0), [
                emetteur("Gerbe", "EclairRare2Planche", n=6, vie=(0.15, 0.36), taille=((0, 1.1, 0.4), (1, 1.1, 0.4)), vit=(6, 14), etal=(0, 180), drag=8, grille=4, ips=18, rot=(-180, 180), c=OR, br=4, le=0.8, z=-0.4, transp=CLAQUE),
                emetteur("Orage", n=2, vie=(0.3, 0.4), taille=((0, 1), (1, 2)), c="2c1370", z=-1, **nuage),
                emetteur("Etincelles", n=10, **dict(etinc, vit=(9, 18))),
            ]),
        ],
    }


# --- Eclipse : un soleil noir s'embrase au départ, des croissants rouge et noir croisent le trajet, l'onde frappe le sol.
def eclipse():
    SANG = "ff2622"
    trait = dict(img="RayonRoyal1", file=True, squash=0.75, vit=(0.5, 1), rot=(89, 91), vie=(0.18, 0.3), c=SANG, br=2, le=0.3, taille=((0, 2.3, 0.8), (1, 1.5, 0.5)), transp=((0, 0), (0.6, 0.1), (1, 1)))
    etinc = eclaboussures(c="ffb09a", c2=SANG, br=3, le=0.9, acc=6, vie=(0.3, 0.55), taille=((0, 0.2, 0.07), (1, 0.03)))
    # chaque anneau est en deux moitiés, à gauche et à droite du trajet : la plus proche de la caméra passe devant le ruban debout, l'autre
    # derrière. Leur centre est à une demi-taille, donc la taille ne change pas pendant la vie (l'anneau grandit dans le dessin).
    moitie = lambda nom, img, taille, **q: emetteur(nom, img, taille=((0, taille), (1, taille)), grille=4, tunnel=True, vit=(0.3, 0.3), br=1.5, transp=((0, 0), (1, 0)), **q)
    anneau = lambda nom, taille, loin, **q: [((cote * taille / 2, -0.4, loin), [moitie(nom, img, taille, **q)]) for cote, img in ((-1, "AnneauGauche1"), (1, "AnneauDroit1"))]
    # vu de dos, tout ce qui est plein au milieu du trajet fait des boules : les flammes sont sur les bords, les anneaux creux
    bord = [emetteur("Rouges", "FlammeRare1", grille=4, rate=22, vie=(0.3, 0.42), taille=((0, 0.6, 0.15), (1, 0.8, 0.15)), vit=(0.5, 1.5), vers="Top", rot=(-12, 12), transp=((0, 0), (0.8, 0), (1, 1)), c=SANG, br=2, le=0.4, z=-0.2)]
    return {
        # ruban debout : on ne le voit que de profil, il est sur la tranche quand on est derrière
        "Trail": {"Texture": "RubanSoleil1", "Lifetime": 0.4, "Brightness": 1.5},
        "Start": [
            *anneau("Porte", 2.8, 0, n=1, vie=(0.4, 0.4)),
            ((0, -0.4, 0), [emetteur("Etincelles", n=8, **etinc)]),
            ((0, SOL, 0), [emetteur("Onde", "OndeChoc1", n=1, vie=(0.36, 0.36), taille=((0, 0.6), (0.4, 2.4), (1, 3)), plat=True, grille=4, z=0.6, c=SANG, br=3, le=0.6, rot=(-180, 180))]),
        ],
        "Along": [
            *anneau("Anneaux", 2.5, 0.8, rate=20, vie=(0.36, 0.36), z=RECUL),  # sans recul : sinon les deux moitiés passent derrière le ruban
            ((0, -0.4, 0.8), [emetteur("Etincelles", rate=28, **etinc)]),
            ((-1.05, SOL + 0.45, 0.8), bord),
            ((1.05, SOL + 0.45, 0.8), copy.deepcopy(bord)),
            ((0, 1, 1), [emetteur("Traits", rate=10, **trait)]),
            ((0, -1.5, 1), [emetteur("Traits", rate=10, **trait)]),
        ],
        "Arrival": [
            ((0, SOL, 0), [
                emetteur("Sceau", "SceauEclipse1", n=1, vie=(0.6, 0.6), taille=((0, 1.4), (0.2, 3.3), (1, 3.6)), transp=((0, 0.3), (0.1, 0), (0.6, 0.05), (1, 1)), plat=True, suit=True, z=0.5, br=2, rot=(-180, 180), rs=(80, 80)),
                emetteur("OndeNoire", "OndeChoc1", n=1, vie=(0.44, 0.44), taille=((0, 0.7), (0.4, 4.6), (1, 6)), plat=True, grille=4, z=0.4, c="0a0206", rot=(-180, 180)),
                emetteur("Onde", "OndeChoc1", n=1, vie=(0.4, 0.4), taille=((0, 0.6), (0.4, 4.3), (1, 5.6)), plat=True, grille=4, z=0.6, c=SANG, br=3, le=0.6, rot=(-180, 180)),
            ]),
            ((0, -0.4, 0), [
                # le joueur est la lune : l'anneau passe derrière lui et reste vide au milieu
                emetteur("Anneau", "AnneauFeu1", n=1, vie=(0.48, 0.48), taille=((0, 5), (1, 5.5)), transp=((0, 0), (1, 0)), grille=4, z=-0.9, br=1.4, suit=True),
                emetteur("Etincelles", n=14, **dict(etinc, vit=(8, 16))),
            ]),
        ],
    }


# --- Great Wave : deux crêtes d'estampe s'ouvrent de chaque côté du trajet, le milieu reste vide ; nappe d'eau au sol.
def vague():
    ECUME, CIEL = "faf0d8", "86bed6"
    crete = dict(grille=4, rot=(-5, 5), z=-0.3, transp=((0, 0), (1, 0)))
    embrun = eclaboussures(c=ECUME, c2=CIEL, br=1.4, le=0.2, acc=-26, vie=(0.3, 0.5), taille=((0, 0.2, 0.08), (1, 0.06)))
    ronds = dict(img="OndeChoc1", grille=4, plat=True, rot=(-180, 180))
    nappe = dict(img="NappeEau1", grille=1, plat=True, rot=(-180, 180), rs=(-25, 25), transp=((0, 0.05), (0.7, 0.15), (1, 1)))
    cote = lambda x, y, loin, img, rate, t: ((x, y, loin), [emetteur("Crete", img, rate=rate, vie=(0.36, 0.44), taille=((0, t, 0.15), (1, t, 0.15)), **dict(crete, z=RECUL - 0.3))])  # posées au sol, sur les côtés : sans recul
    return {
        "Start": [
            ((0, -1.15, 0), [emetteur("Gerbe", "GerbeEau1", n=1, vie=(0.42, 0.42), taille=((0, 2.1), (1, 2.1)), transp=((0, 0), (1, 0)), grille=4, z=-0.8)]),
            ((0, SOL, 0), [
                emetteur("Nappe", n=1, vie=(0.45, 0.45), taille=((0, 0.8), (0.3, 2.4), (1, 2.8)), z=0.4, **nappe),
                emetteur("Rond", n=1, vie=(0.4, 0.4), taille=((0, 0.6), (1, 3.4)), z=0.5, c=ECUME, br=1.4, **ronds),
            ]),
            ((0, -1.8, 0), [emetteur("Embruns", n=8, **embrun)]),
        ],
        "Along": [
            cote(1.75, SOL + 1.2, 1, "VagueDroite1", 19, 1.5), cote(-1.75, SOL + 1.2, 1.3, "VagueGauche1", 18, 1.5),
            ((0, SOL, 0.5), [
                emetteur("Nappe", rate=20, vie=(0.4, 0.5), taille=((0, 0.9), (0.3, 1.7, 0.2), (1, 2, 0.2)), z=0.4, **nappe),
            ]),
            ((1.2, -2.1, 0.8), [emetteur("Embruns", rate=18, **embrun)]), ((-1.2, -2.1, 0.8), [emetteur("Embruns", rate=18, **embrun)]),
        ],
        "Arrival": [
            ((0, -0.65, 0), [emetteur("Gerbe", "GerbeEau1", n=1, vie=(0.52, 0.52), taille=((0, 2.8), (1, 2.8)), transp=((0, 0), (1, 0)), grille=4, z=-0.9)]),
            ((2.5, SOL + 1.8, 0.2), [emetteur("Crete", "VagueDroite1", n=1, vie=(0.55, 0.55), taille=((0, 2.25), (1, 2.25)), **crete)]),
            ((-2.5, SOL + 1.8, 0.2), [emetteur("Crete", "VagueGauche1", n=1, vie=(0.55, 0.55), taille=((0, 2.25), (1, 2.25)), **crete)]),
            ((0, SOL, 0), [
                emetteur("Nappe", n=1, vie=(0.6, 0.6), taille=((0, 0.8), (0.3, 3.6), (1, 4.2)), z=0.4, **nappe),
                emetteur("Rond", n=1, vie=(0.45, 0.45), taille=((0, 0.6), (0.4, 3.4), (1, 4.6)), z=0.6, c=ECUME, br=1.5, **ronds),
            ]),
            ((0, -1.8, 0), [emetteur("Embruns", n=14, **dict(embrun, vit=(9, 17)))]),
        ],
    }


# --- Thorns : des ronces s'arquent de chaque côté du trajet, leurs roses s'ouvrent puis fanent ; lianes au sol, pétales rouge sang.
def ronces():
    SANG, VIF = "b00e22", "e21e32"
    tige = dict(grille=4, rot=(-6, 6), transp=((0, 0), (1, 0)))
    petale = dict(img="PetaleRare1", grille=4, ips=24, c=VIF, c2=SANG, br=1.2, rot=(-180, 180), rs=(-220, 220), taille=((0, 0.24, 0.06), (0.7, 0.26, 0.06), (1, 0.08)), transp=((0, 0), (0.8, 0), (1, 1)), drag=3, acc=-6)
    sol = dict(img="RonceSol1", grille=1, plat=True, rot=(-180, 180), transp=((0, 0), (0.7, 0.05), (1, 1)))
    epines = dict(img="EpinesSol1", grille=4, rot=(-3, 3), transp=((0, 0), (1, 0)), z=-0.8)
    # posées au sol, sur les côtés : sans recul
    cote = lambda x, loin, img, rate, t: ((x, SOL + 0.82 * t, loin), [emetteur("Ronce", img, rate=rate, vie=(0.4, 0.48), taille=((0, t, 0.2), (1, t, 0.2)), **dict(tige, z=RECUL - 0.3))])
    grande = lambda x, img: ((x, SOL + 1.84, 0.2), [emetteur("Ronce", img, n=1, vie=(0.65, 0.65), taille=((0, 2.25), (1, 2.25)), **dict(tige, z=-0.3))])
    return {
        "Start": [
            ((0, SOL + 1.7, 0), [emetteur("Epines", n=1, vie=(0.42, 0.42), taille=((0, 2.05), (1, 2.05)), **epines)]),
            ((0, SOL, 0), [emetteur("Lianes", n=1, vie=(0.5, 0.5), taille=((0, 0.6), (0.25, 2.4), (1, 2.5)), z=0.4, **sol)]),
            ((0, -1.6, 0), [emetteur("Petales", n=7, vie=(0.4, 0.7), vit=(5, 10), etal=180, **petale)]),
        ],
        "Along": [
            cote(1.7, 1, "RonceDroite1", 18, 1.55), cote(-1.7, 1.3, "RonceGauche1", 17, 1.55),
            ((0, SOL, 0.5), [emetteur("Lianes", rate=17, vie=(0.42, 0.52), taille=((0, 0.4), (0.25, 1.45, 0.15), (1, 1.55, 0.15)), z=0.4, **sol)]),
            ((1.6, -1.2, 0.8), [emetteur("Petales", rate=14, vie=(0.35, 0.6), vit=(1, 4), etal=180, **petale)]),
            ((-1.6, -1.2, 0.8), [emetteur("Petales", rate=14, vie=(0.35, 0.6), vit=(1, 4), etal=180, **petale)]),
        ],
        "Arrival": [
            ((0, SOL + 2.3, 0), [emetteur("Epines", n=1, vie=(0.6, 0.6), taille=((0, 2.75), (1, 2.75)), **epines)]),
            grande(2.5, "RonceDroite1"), grande(-2.5, "RonceGauche1"),
            ((0, SOL, 0), [
                emetteur("Lianes", n=1, vie=(0.7, 0.7), taille=((0, 0.8), (0.2, 3.4), (1, 3.6)), z=0.4, **sol),
                emetteur("Onde", "OndeChoc1", n=1, vie=(0.4, 0.4), taille=((0, 0.6), (0.4, 3.6), (1, 4.8)), plat=True, grille=4, z=0.6, c=VIF, br=2, le=0.3, rot=(-180, 180)),
            ]),
            ((0, -1.4, 0), [emetteur("Petales", n=14, vie=(0.5, 0.85), vit=(8, 15), etal=180, **petale)]),
        ],
    }


# --- Rift : un coup de griffe fend l'espace, deux rangées de fentes étoilées s'ouvrent puis se referment comme une fermeture éclair.
def dechirure():
    MAGENTA, CLAIR = "ff26aa", "ffd8f2"
    bord = dict(grille=4, br=1.3, transp=((0, 0), (1, 0)))
    eclat = dict(img="EclatEspace1", grille=2, fixe=True, br=1.3, rot=(-180, 180), rs=(-260, 260), taille=((0, 0.34, 0.14), (0.7, 0.3, 0.12), (1, 0)), drag=3)
    etinc = eclaboussures(c=CLAIR, c2=MAGENTA, br=3, le=0.8, vie=(0.25, 0.45), taille=((0, 0.16, 0.06), (1, 0.03)))
    sol = dict(img="CassureSol1", grille=1, plat=True, rot=(-180, 180), br=1.4, transp=((0, 0), (0.5, 0.1), (1, 1)))
    # posées au sol, sur les côtés : sans recul
    cote = lambda x, loin, img, rate, t: ((x, SOL + 0.86 * t, loin), [emetteur("Faille", img, rate=rate, vie=(0.38, 0.46), taille=((0, t, 0.25), (1, t, 0.25)), rot=(-9, 9), z=RECUL - 0.3, **bord)])
    grande = lambda x, img: ((x, SOL + 2.1, 0.2), [emetteur("Faille", img, n=1, vie=(0.6, 0.6), taille=((0, 2.45), (1, 2.45)), z=-0.3, **bord)])
    return {
        "Start": [
            ((0, -1, 0), [  # vu de dos, elle passe devant la caméra : petite et brève
                emetteur("Griffe", "GriffeEspace1", n=1, vie=(0.26, 0.26), taille=((0, 1.8), (1, 1.8)), z=-0.8, **bord),
                emetteur("Eclats", n=5, vie=(0.3, 0.5), vit=(6, 11), etal=180, **eclat),
            ]),
            ((0, SOL, 0), [emetteur("Cassure", n=1, vie=(0.45, 0.45), taille=((0, 0.6), (0.15, 2.4), (1, 2.6)), z=0.4, **sol)]),
        ],
        "Along": [
            cote(1.55, 1, "FailleDroite1", 18, 1.6), cote(-1.55, 1.3, "FailleGauche1", 17, 1.6),
            ((0, SOL, 0.5), [emetteur("Cassure", rate=14, vie=(0.36, 0.44), taille=((0, 0.4), (0.2, 1.4, 0.2), (1, 1.6, 0.2)), z=0.4, **sol)]),
            ((1.4, -1, 0.8), [emetteur("Eclats", rate=12, vie=(0.3, 0.45), vit=(1, 4), etal=180, **eclat), emetteur("Etincelles", rate=14, **etinc)]),
            ((-1.4, -1, 0.8), [emetteur("Eclats", rate=12, vie=(0.3, 0.45), vit=(1, 4), etal=180, **eclat), emetteur("Etincelles", rate=14, **etinc)]),
        ],
        "Arrival": [
            grande(2.3, "FailleDroite1"), grande(-2.3, "FailleGauche1"),
            ((0, SOL, 0), [
                emetteur("Cassure", n=1, vie=(0.6, 0.6), taille=((0, 0.8), (0.15, 3.6), (1, 3.9)), z=0.4, **sol),
                emetteur("Onde", "OndeChoc1", n=1, vie=(0.36, 0.36), taille=((0, 0.6), (0.4, 3.8), (1, 5)), plat=True, grille=4, z=0.6, c=MAGENTA, br=3, le=0.5, rot=(-180, 180)),
            ]),
            ((0, -0.6, 0), [
                emetteur("Eclats", n=8, vie=(0.4, 0.65), vit=(9, 16), etal=180, **eclat),
                emetteur("Etincelles", n=10, **dict(etinc, vit=(9, 17))),
            ]),
        ],
    }


# --- Boneyard (légendaire) : le squelette d'un Léviathan surgit du sol derrière le joueur. Sa colonne jaillit bout par bout, ses côtes se
# referment toujours trop tard, sa cage claque dans le vide à l'arrivée. En l'air, le monstre entier bondit sous les pieds (Controllers/TrailLeap).
def leviathan():
    SPECTRE, OS = "2dff8c", "d9ceb4"
    os_ = dict(grille=4, transp=((0, 0), (1, 0)))  # les planches portent déjà leurs couleurs et leur fin
    eclat = dict(img="EclatOs1", grille=2, fixe=True, rot=(-180, 180), rs=(-320, 320), taille=((0, 0.26, 0.12), (0.7, 0.22, 0.1), (1, 0)), transp=((0, 0), (1, 0)), drag=2, acc=-30)
    etinc = eclaboussures(c="d8ffe6", c2=SPECTRE, br=3, le=0.9, vie=(0.3, 0.55), taille=((0, 0.18, 0.07), (1, 0.03)), acc=5)
    poudre = dict(img="FumeeCommune1", grille=1, rot=(-180, 180), rs=(-60, 60), c=OS, transp=((0, 0.45), (0.4, 0.6), (1, 1)))
    fissure = dict(img="FissureSol1", grille=1, plat=True, rot=(-180, 180), c=SPECTRE, br=1.5, transp=((0, 0), (0.6, 0.1), (1, 1)))
    # posées au sol, sur les côtés : sans recul
    cote = lambda x, loin, img, rate, t: ((x, SOL + 0.82 * t, loin), [emetteur("Cote", img, rate=rate, vie=(0.42, 0.5), taille=((0, t, 0.2), (1, t, 0.2)), rot=(-4, 4), z=RECUL - 0.3, **os_)])
    return {
        "Start": [
            ((0, SOL, 0), [
                emetteur("Fissure", n=1, vie=(0.55, 0.55), taille=((0, 0.7), (0.12, 2.4), (1, 2.6)), z=0.4, **fissure),
                emetteur("Onde", "OndeChoc1", n=1, vie=(0.34, 0.34), taille=((0, 0.6), (0.4, 2.6), (1, 3.4)), plat=True, grille=4, z=0.6, c=SPECTRE, br=2.5, le=0.6, rot=(-180, 180)),
            ]),
            ((0, SOL + 0.4, 0), [
                emetteur("Eclats", n=7, vie=(0.4, 0.65), vit=(9, 15), etal=55, vers="Top", **eclat),
                emetteur("Poudre", n=3, vie=(0.3, 0.45), taille=((0, 0.6), (1, 1.6)), vit=(2, 5), etal=80, vers="Top", drag=4, z=-0.6, **poudre),
            ]),
        ],
        "Along": [
            cote(1.75, 1, "CoteOsDroite1", 16, 1.75), cote(-1.75, 1.4, "CoteOsGauche1", 15, 1.75),
            ((0, SOL + 0.35, 1.6), [emetteur("Colonne", "ColonneOs1", rate=13, vie=(0.42, 0.48), taille=((0, 1.35), (1, 1.35)), file=True, vit=(0.05, 0.05), z=0.3, **os_)]),
            ((1.5, SOL + 0.3, 1), [emetteur("Eclats", rate=14, vie=(0.35, 0.55), vit=(5, 10), etal=40, vers="Top", **eclat), emetteur("Etincelles", rate=16, **dict(etinc, vit=(2, 6)))]),
            ((-1.5, SOL + 0.3, 1), [emetteur("Eclats", rate=14, vie=(0.35, 0.55), vit=(5, 10), etal=40, vers="Top", **eclat), emetteur("Etincelles", rate=16, **dict(etinc, vit=(2, 6)))]),
        ],
        "Arrival": [
            ((0, SOL + 0.82 * 3.5, 0.6), [emetteur("Cage", "CageOs1", n=1, vie=(0.8, 0.8), taille=((0, 3.5), (1, 3.5)), z=-1.2, **os_)]),
            ((0, SOL, 0), [
                emetteur("Fissure", n=1, vie=(0.8, 0.8), taille=((0, 0.8), (0.12, 3.6), (1, 3.8)), z=0.4, **fissure),
                emetteur("Onde", "OndeChoc1", n=1, vie=(0.42, 0.42), taille=((0, 0.6), (0.4, 3.8), (1, 5)), plat=True, grille=4, z=0.6, c=SPECTRE, br=3, le=0.6, rot=(-180, 180)),
            ]),
            ((0, SOL + 0.4, 0.6), [
                emetteur("Poudre", n=4, vie=(0.4, 0.6), taille=((0, 0.8), (1, 2.2)), vit=(4, 8), etal=80, vers="Top", drag=5, z=-1, **poudre),
                emetteur("Etincelles", n=9, **dict(etinc, vit=(8, 15))),
            ]),
        ],
    }


# Roblox recentre un objet à l'import : son centre d'origine, remis par l'attribut Offset.
CENTRES = {"LevCrane": (0.0067, 0.2564, -0.5452), "LevMachoire": (0.0006, -0.0604, -0.8975), "LevBuste": (-0.0220, -0.3024, 0.0712),
           "LevQueue": (0.0249, 0.1019, -0.0060), "LevNageoires": (-0.0378, -0.2974, 0.8835)}


def bond_leviathan():
    """Le squelette entier (objets de leviathan_corps.py). Back = distance derrière le bout du museau, le long du bond."""
    E, OS, SPECTRE = 1.0, [1, 1, 1], [0.12, 1, 0.45]
    piece = lambda nom, maille, back, ech, **a: {
        "name": nom, "className": "Part", "attributes": {"Back": round(back, 3), "Offset": {"Vector3": [round(c * ech, 4) for c in CENTRES[maille]]}, **a},
        "properties": {"Size": [0.4, 0.4, 0.4], "Anchored": True, "CanCollide": False, "CanTouch": False, "CanQuery": False, "CastShadow": False, "Material": "SmoothPlastic", "Color": OS},
        "children": [{"name": "Forme", "className": "SpecialMesh", "properties": {"MeshType": "FileMesh", "MeshId": IMAGES[maille], "TextureId": IMAGES["OsRampe1"], "Scale": [round(ech, 3)] * 3}}]}
    lueur = lambda nom, back, r, place: {
        "name": nom, "className": "Part", "attributes": {"Back": round(back, 3), "Offset": {"Vector3": [round(v, 3) for v in place]}},
        "properties": {"Shape": "Ball", "Size": [r, r, r], "Anchored": True, "CanCollide": False, "CanTouch": False, "CanQuery": False, "CastShadow": False, "Material": "Neon", "Color": SPECTRE}}
    crane = 2.4 * E
    pieces = [piece("Crane", "LevCrane", crane, E), piece("Machoire", "LevMachoire", crane, E, Jaw=True)]
    pieces += [lueur(f"Oeil{k}", crane, 0.32 * E, (s * 0.52 * E, 0.24 * E, -0.18 * E)) for k, s in enumerate((-1, 1))]
    back = crane + 0.95 * E
    for k, q in enumerate((0.72, 0.86, 1, 1, 0.94, 0.84, 0.70, 0.78, 0.66, 0.54, 0.43, 0.33)):
        demi = 0.44 * E * q
        back += demi
        pieces.append(piece(f"Corps{k:02}", "LevBuste" if 0 < k < 7 else "LevQueue", back, E * q))
        if k == 2:
            pieces.append(piece("Nageoires", "LevNageoires", back, 0.8 * E))
        back += demi
        pieces.append(lueur(f"Lueur{k:02}", back, round(0.42 * E * q, 3), (0, 0, 0)))
    eclat = dict(img="EclatOs1", grille=2, fixe=True, rot=(-180, 180), rs=(-320, 320), taille=((0, 0.34, 0.14), (0.7, 0.28, 0.12), (1, 0)), transp=((0, 0), (1, 0)), drag=1.5, acc=-34)
    poudre = dict(img="FumeeCommune1", rot=(-180, 180), rs=(-60, 60), c="d9ceb4", transp=((0, 0.4), (0.4, 0.55), (1, 1)))
    trou = [  # là où il sort du sol et où il replonge
        emetteur("Fissure", "FissureSol1", n=1, vie=(0.8, 0.8), taille=((0, 0.8), (0.12, 3.2), (1, 3.4)), plat=True, rot=(-180, 180), c="2dff8c", br=1.5, z=0.3, transp=((0, 0), (0.6, 0.1), (1, 1))),
        emetteur("Onde", "OndeChoc1", n=1, vie=(0.4, 0.4), taille=((0, 0.6), (0.4, 3.4), (1, 4.4)), plat=True, grille=4, z=0.5, c="2dff8c", br=2.5, le=0.6, rot=(-180, 180)),
        emetteur("Eclats", n=9, vie=(0.45, 0.75), vit=(12, 20), etal=40, vers="Top", **eclat),
        emetteur("Poudre", n=4, vie=(0.4, 0.6), taille=((0, 0.8), (1, 2)), vit=(4, 9), etal=70, vers="Top", drag=5, **poudre),
    ]
    return {"name": "Leap", "className": "Model", "attributes": {"Length": round(back + 0.4, 3)}, "children": pieces + [{"name": "Splash", "className": "Folder", "children": trou}]}


TRAINEES = {"InkStroke": encre, "Static": static, "PetalStorm": petales, "FlameStreak": flammes, "WindRush": vent, "PhantomStep": fantome,
            "HeroLanding": heros, "IceBreaker": glace, "ThunderGod": foudre, "Eclipse": eclipse, "GreatWave": vague, "Thorns": ronces, "Rift": dechirure, "Boneyard": leviathan}
ATTRIBUTS = {"PhantomStep": {"Ghosts": 3, "GhostColor": {"Color3": [0.36, 1, 0.69]}}}  # lus par Controllers/Cosmetics
AU_SOL = {"Boneyard"}  # traînées dont les effets sortent du sol : rien en l'air (attribut Grounded), leur monstre bondit à la place
BONDS = {"Boneyard": bond_leviathan}

if __name__ == "__main__":
    for nom, f in TRAINEES.items():
        moments = f()
        ruban = moments.pop("Trail", None)
        for (_, haut, _), couches in moments["Along"]:
            for e in couches if haut > -2 else ():  # au ras du sol, le recul les enterrerait
                e["properties"]["ZOffset"] -= RECUL
        enfants = [
            {"name": m, "className": "Attachment", **({"attributes": a} if (a := {**({"Follow": True} if any(x["properties"]["LockedToPart"] for x in e) else {}), **({"Grounded": True} if nom in AU_SOL else {})}) else {}), "properties": {"CFrame": {"CFrame": {"position": list(p), "orientation": [[1, 0, 0], [0, 1, 0], [0, 0, 1]]}}}, "children": e}
            for m in ("Start", "Along", "Arrival") for p, e in moments[m]
        ]
        if ruban:  # debout, 2 studs de haut, étiré du départ au joueur
            enfants.insert(0, {"name": "Trail", "className": "Trail", "properties": {
                "Texture": IMAGES[ruban["Texture"]], "TextureMode": "Stretch", "Lifetime": ruban["Lifetime"], "Brightness": ruban["Brightness"], "LightInfluence": 0, "LightEmission": 0,
                "FaceCamera": False, "MinLength": 0.05, "Transparency": suite(((0, 0), (1, 0))), "Enabled": False}})
        if nom in BONDS:
            enfants.append(BONDS[nom]())
        chemin = f"assets/Cosmetics/Trails/{nom}.model.json"
        json.dump({"className": "Folder", **({"attributes": ATTRIBUTS[nom]} if nom in ATTRIBUTS else {}), "children": enfants}, open(chemin, "w", encoding="utf-8", newline="\n"), indent="\t")
        d = 0.25  # durée du dash
        total = sum(e.get("attributes", {}).get("EmitCount", 0) + e["properties"]["Rate"] * d for m in moments.values() for _, es in m for e in es)
        print(f"{nom} : {sum(len(e) for m in moments.values() for _, e in m)} couches, {total:.0f} particules par dash")
