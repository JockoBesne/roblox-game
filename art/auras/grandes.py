"""Monte les cinq grandes auras et leurs emotes : sources/ + numéros de images.json -> assets/Cosmetics/{Auras,Emotes}/<Id>.rbxm.
Usage, depuis la racine du dépôt : python art/auras/grandes.py   (il faut rojo). À relancer dès que des numéros sont remplis.
À publier avec le groupe : les images de ce dossier, objets/*.obj, objets/Gardien.glb, et les animations de AnimationsAuras.rbxm (emotes.py). Tous les
numéros vont dans images.json (nom -> rbxassetid://…). Ce qui n'a pas encore de numéro garde son adresse d'aperçu (vfx-preview),
visible sur le PC du graphiste seulement, et le script le dit.
images.json contient aussi les 50 images des 20 autres auras (issue #160) : ce script ne s'en sert pas.
Il ajoute aussi ce que Studio n'enregistre pas dans les sources : les peaux qui luisent, et les moments des effets du roi.
Les numéros des animations sont recopiés dans Config.Emotes."""
import base64
import glob
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as E

AURAS = ("KingsAura", "JadeDragon", "Puppeteer", "EclipseAura", "Unbreakable")
APERCU = re.compile(r"rbxasset://textures/vfx-preview/(?:[0-9a-f]{8}-)?(\w+?)(?:_v7)?\.(?:png|mesh)")
PEAUX = {"DragonPeau1": ("DragonLueur1", 1.4), "EclipsePeau1": ("EclipseLueur1", 1.6), "MarionnettistePeau1": ("MarionnettisteLueur1", 1.4), "GardienPeau1": ("GardienLueur1", 1.4)}
# Emote du roi : salves [seconde, nombre] et marches [allumé, éteint] ; les autres emotes les ont déjà (attribut Quand).
ROI = {
    "Naissance": ([[0.35, 26], [11.5, 14]], []),
    "Scintille": ([], [[0.35, 11.5]]),
    "Onde": ([[1.0, 1]], []),
    "Poussiere": ([[1.0, 34], [11.5, 40]], []),
    "Voile": ([[1.0, 8], [11.5, 8]], []),
    "Gerbe": ([], [[1.0, 1.85]]),
    "Rayons": ([], [[1.0, 1.85]]),
    "PluieOr": ([], [[1.85, 11.5]]),
}


def rojo(entree, sortie, nom, d):
    json.dump({"name": nom, "tree": {"$path": os.path.abspath(entree)}}, open(f"{d}/p.project.json", "w"))
    subprocess.run(["rojo", "build", f"{d}/p.project.json", "-o", os.path.abspath(sortie)], check=True, capture_output=True)


def prop(item, nom):
    return item.find(f"Properties/*[@name='{nom}']")


def attribut(item, nom, valeur):
    """Ajoute un attribut (texte ou nombre) à ceux de l'objet."""
    e = prop(item, "AttributesSerialize")
    if e is None:
        e = E.SubElement(item.find("Properties"), "BinaryString", name="AttributesSerialize")
    avant = base64.b64decode(e.text or "") or struct.pack("<I", 0)
    texte = lambda s: struct.pack("<I", len(s.encode())) + s.encode()
    fin = b"\x02" + texte(valeur) if isinstance(valeur, str) else b"\x06" + struct.pack("<d", valeur)
    e.text = base64.b64encode(struct.pack("<I", struct.unpack_from("<I", avant)[0] + 1) + avant[4:] + texte(nom) + fin).decode()


def monter(sorte, ident, ids, d):
    final = f"assets/Cosmetics/{sorte}/{ident}.rbxm"
    rojo(f"art/auras/sources/{sorte}/{ident}.rbxm", f"{d}/a.rbxmx", ident, d)
    arbre = E.parse(f"{d}/a.rbxmx")
    racine = arbre.getroot().find("Item")
    for item in list(racine):
        if item.get("class") == "KeyframeSequence":  # dans AnimationsAuras.rbxm
            racine.remove(item)
    if sorte == "Emotes":
        attribut(racine, "Boucle", 0.0)  # une seule animation : la boucle commence à la seconde 0 (Controllers/EmoteFx)
    if (sorte, ident) == ("Emotes", "KingsAura"):
        effets = [i for i in racine.iter("Item") if i.get("class") == "ParticleEmitter"]
        assert sorted(prop(i, "Name").text for i in effets) == sorted(ROI)
        for i in effets:
            salves, marches = ROI[prop(i, "Name").text]
            attribut(i, "Quand", json.dumps({"salves": salves, "marches": marches}, separators=(",", ":")))
    for i in [i for i in racine.iter("Item") if i.get("class") == "MeshPart"]:
        peau = APERCU.search("".join(prop(i, "TextureContent").itertext()))
        lueur, force = PEAUX.get(peau[1] if peau else "", (None, 0))
        if lueur in ids and peau[1] in ids:  # une image d'aperçu ne marche pas ici : en attendant, la peau sans lueur
            q = E.SubElement(E.SubElement(i, "Item", {"class": "SurfaceAppearance", "referent": f"peau{id(i)}"}), "Properties")
            E.SubElement(q, "string", name="Name").text = "Peau"
            for nom, image in (("ColorMapContent", peau[1]), ("EmissiveMaskContent", lueur)):
                E.SubElement(E.SubElement(q, "Content", name=nom), "uri").text = ids[image]
            E.SubElement(q, "float", name="EmissiveStrength").text = str(force)
            blanc = E.SubElement(q, "Color3", name="EmissiveTint")
            for k in "RGB":
                E.SubElement(blanc, k).text = "1"
    texte = APERCU.sub(lambda m: ids.get(m[1], m[0]), E.tostring(arbre.getroot(), encoding="unicode"))
    open(f"{d}/b.rbxmx", "w", encoding="utf-8").write(texte)
    os.makedirs(os.path.dirname(final), exist_ok=True)
    rojo(f"{d}/b.rbxmx", final, ident, d)
    return final, texte.count('class="ParticleEmitter"'), texte.count('class="MeshPart"'), {m[1] for m in APERCU.finditer(texte)}


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    ici = json.load(open("art/auras/images.json", encoding="utf-8"))
    ids = {}
    for f in glob.glob("art/*/images.json"):
        ids.update({k: v for k, v in json.load(open(f, encoding="utf-8")).items() if re.fullmatch(r"rbxassetid://\d+", str(v))})
    faux = [k for k, v in ici.items() if v and k not in ids]
    assert not faux, f"un numéro s'écrit rbxassetid://123 : {faux}"
    manque = set()
    with tempfile.TemporaryDirectory() as d:
        for sorte in ("Auras", "Emotes"):
            for ident in AURAS:
                final, effets, objets, reste = monter(sorte, ident, ids, d)
                manque |= reste
                print(f"{final:45} {effets:3} effets {objets:3} objets, {len(reste)} fichiers à publier")
    manque |= {lueur for lueur, _ in PEAUX.values() if lueur not in ids}
    assert manque <= set(ici), f"absents de images.json : {sorted(manque - set(ici))}"
    config = open("src/shared/Config.luau", encoding="utf-8").read()
    for ident in AURAS:
        config, n = re.subn(rf'(\t{ident} = {{ Loop = ")[^"]*"', lambda m: m[1] + ids.get(ident + "_Loop", "") + '"', config)
        assert n == 1, ident
    open("src/shared/Config.luau", "w", encoding="utf-8", newline="\n").write(config)
    manque |= {f"{i}_Loop" for i in AURAS if f"{i}_Loop" not in ids}
    print("Tout est publié." if not manque else f"À publier ({len(manque)}) : {', '.join(sorted(manque))}")
