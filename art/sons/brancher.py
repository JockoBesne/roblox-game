# Met les sons validés (art/sons/ambiance) dans le jeu : numéro, volume et vitesse, dans Config.luau et les emotes.
#   python art/sons/brancher.py             après publication : lit art/sons/ambiance/numeros.json, { "Dash": 123456, ... } ;
#                                           un son sans numéro garde ce que le jeu a déjà.
#   python art/sons/brancher.py --essai     écoute sur ce PC : adresses rbxasset://sounds/aura/<nom>.wav (y copier les .wav).
#                                           Ne jamais commiter le résultat : git checkout src/shared/Config.luau assets
import json, os, re, sys

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.join(ICI, "..", "..")
volumes = json.load(open(os.path.join(ICI, "ambiance", "volumes.json"), encoding="utf-8"))
essai = "--essai" in sys.argv
chemin = os.path.join(ICI, "ambiance", "numeros.json")
numeros = {} if essai or not os.path.exists(chemin) else json.load(open(chemin, encoding="utf-8"))
AUTRE_NOM = {"Entrainement": "Music", "EntrainementBonus": "MusicHot"}  # nom dans Config, s'il diffère du fichier
EMOTES = {"AboveYou": "AboveYou", "CleanCut": "CleanCut", "HypeHorn": "HypeHorn", "TooCool": "TooCool", "VillainArc": "VillainArc", "PowerUpLoop": "PowerUp"}
config = os.path.join(RACINE, "src", "shared", "Config.luau")
texte = open(config, encoding="utf-8", newline="").read()
faits, sans_place = 0, []
for nom, volume in volumes.items():
    if nom.startswith("Ui"):
        continue  # menus : les sons de Gwendal (#407) sont en jeu
    if not essai and nom not in numeros:
        continue
    adresse = f"rbxasset://sounds/aura/{nom}.wav" if essai else f"rbxassetid://{int(numeros[nom])}"
    if nom in EMOTES:
        f = os.path.join(RACINE, "assets", "Cosmetics", "Emotes", EMOTES[nom] + ".model.json")
        s = open(f, encoding="utf-8", newline="").read()
        cible = "PowerUpBoucle" if nom == "PowerUpLoop" else nom
        s, n = re.subn(r'("name": ?"%s".*?"SoundId": ?")[^"]*(".*?"Volume": ?)[0-9.]+' % cible, lambda m: m[1] + adresse + m[2] + str(volume), s, count=1, flags=re.S)
        open(f, "w", encoding="utf-8", newline="").write(s)
    else:
        cible = AUTRE_NOM.get(nom, nom)
        texte, n = re.subn(r'(\b%s = \{ Id = ")[^"]*(", Volume = )[0-9.]+(, Speed = )[0-9.]+' % cible, lambda m: f"{m[1]}{adresse}{m[2]}{volume}{m[3]}1", texte)
    if n == 1:
        faits += 1
    else:
        sans_place.append((nom, n))
if "Spring" in numeros or essai:
    texte = texte.replace("Start = 0.1 }", "Start = 0 }")  # le nouveau « boïng » n'a pas de blanc au début
if "Entrainement" in numeros or essai:  # la musique est passée de do à ré : les sons d'arène libre encore anciens (en do) montent d'un ton
    for nom in "Lift Orb1 Orb2 Orb3 Perfect1 Perfect2 Perfect3 Fury1 Fury2 Fury3 Pop Blast Level".split():
        if nom not in numeros and not (essai and nom in volumes):
            texte = re.sub(r'(\b%s = \{ Id = "[^"]*", Volume = [0-9.]+, Speed = )1 ' % nom, r"\g<1>1.122 ", texte)
open(config, "w", encoding="utf-8", newline="").write(texte)
print(faits, "sons branchés sur", sum(not n.startswith("Ui") for n in volumes), "; sans place dans le jeu :", sans_place)
