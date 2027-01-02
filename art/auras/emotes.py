"""Écrit art/auras/AnimationsAuras.rbxm : les emotes des cinq grandes auras, une animation chacune, à publier avec le groupe.
Usage : python art/auras/emotes.py   (il faut numpy et rojo)
Chaque emote a été dessinée en deux ou trois morceaux (sources/Emotes/<Id>.rbxm) : entrée, boucle, sortie. Ici ils sont mis bout à
bout avec les mêmes fondus que l'aperçu validé, à 30 images/s (plus dans les gestes secs), puis l'ensemble tourne en boucle : `<Id>_Loop`.
Contrôle aussi l'écart avec les morceaux d'origine et la fermeture de la boucle."""
import bisect
import json
import os
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as E

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "..", "emotes"))
from exporter import FILS, angle, xml_animation  # noqa: E402  (même squelette, même format)

IPS = 30
# entrée, boucle, sortie, puis : début de la boucle, début de la sortie, fondu vers la sortie, durée totale.
# Les mêmes secondes que dans src/client/Controllers/Auras/<Id>.luau. Sans sortie (le roi) : il se relève pendant le fondu.
EMOTES = {
    "KingsAura": ("RoiInstalle", "RoiTrone", None, 3.6, 11.5, 0.45, 13.5),
    "JadeDragon": ("DragonAppelle", "DragonTete", "DragonDescend", 5.9, 11.0, 0.1, 14.0),
    "Puppeteer": ("PantinDanse", "PantinRegne", "PantinFerme", 8.0, 13.0, 0.1, 15.9),
    "EclipseAura": ("EclipseLeve", "EclipseFlotte", "EclipseEcrase", 6.05, 11.05, 0.1, 14.2),
    "Unbreakable": ("GardienBrise", "GardienGarde", "GardienTranche", 7.0, 12.0, 0.1, 15.3),
}
FONDU = 0.05  # de l'entrée à la boucle
JOINTS = {partie: nom for enfants in FILS.values() for nom, partie in enfants}  # pièce -> nom de l'articulation


def quat(R):
    w, x, y, z = R[0, 0] + R[1, 1] + R[2, 2], R[0, 0] - R[1, 1] - R[2, 2], R[1, 1] - R[0, 0] - R[2, 2], R[2, 2] - R[0, 0] - R[1, 1]
    i = int(np.argmax((w, x, y, z)))
    s = np.sqrt(max((w, x, y, z)[i] + 1, 1e-12)) * 2
    q = [(s / 4, (R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s),
         ((R[2, 1] - R[1, 2]) / s, s / 4, (R[0, 1] + R[1, 0]) / s, (R[0, 2] + R[2, 0]) / s),
         ((R[0, 2] - R[2, 0]) / s, (R[0, 1] + R[1, 0]) / s, s / 4, (R[1, 2] + R[2, 1]) / s),
         ((R[1, 0] - R[0, 1]) / s, (R[0, 2] + R[2, 0]) / s, (R[1, 2] + R[2, 1]) / s, s / 4)][i]
    return np.array(q) / np.linalg.norm(q)


def matrice(q):
    w, x, y, z = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)],
                     [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)],
                     [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]])


def entre(a, b, u):
    """Entre deux places (quaternion, position)."""
    (qa, pa), (qb, pb) = a, b
    c = float(qa @ qb)
    if c < 0:
        qb, c = -qb, -c
    if c > 0.9999:
        q = qa + (qb - qa) * u
    else:
        t = np.arccos(c)
        q = (np.sin((1 - u) * t) * qa + np.sin(u * t) * qb) / np.sin(t)
    return q / np.linalg.norm(q), pa + (pb - pa) * u


def doux(style, sens, x):
    """Courbes de Roblox : 0 tout droit, 5 cubique ; 0 départ doux, 1 arrivée douce, 2 les deux."""
    if style == 0:
        return x
    assert style == 5, style
    return x ** 3 if sens == 0 else 1 - (1 - x) ** 3 if sens == 1 else 4 * x ** 3 if x < 0.5 else 1 - (2 - 2 * x) ** 3 / 2


NEUTRE = (np.array([1.0, 0, 0, 0]), np.zeros(3))


class Piste:
    """Une animation d'origine : place de chaque articulation à la seconde t."""

    def __init__(self, item):
        val = lambda e, n: e.find(f"Properties/*[@name='{n}']")
        self.cles, self.duree = {}, 0
        for image in sorted(item.findall("Item"), key=lambda k: float(val(k, "Time").text)):
            t = float(val(image, "Time").text)
            self.duree = max(self.duree, t)
            for p in image.iter("Item"):
                if p.get("class") == "Pose" and float(val(p, "Weight").text) > 0:  # poids 0 : pièce pas animée par cette image
                    c = [float(val(p, "CFrame").find(k).text) for k in ("X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22")]
                    place = quat(np.array(c[3:]).reshape(3, 3)), np.array(c[:3])
                    self.cles.setdefault(val(p, "Name").text, []).append((t, place, int(val(p, "EasingStyle").text), int(val(p, "EasingDirection").text)))

    def __call__(self, t):
        o = {}
        for partie, cles in self.cles.items():
            i = bisect.bisect_right(cles, t, key=lambda k: k[0]) - 1
            if i < 0 or i == len(cles) - 1:
                o[partie] = cles[max(i, 0)][1]
            else:
                (a, pa, style, sens), (b, pb, _, _) = cles[i], cles[i + 1]
                o[partie] = entre(pa, pb, doux(style, sens, (t - a) / (b - a)))
        return o


def melange(a, b, u):
    return a if u <= 0 else b if u >= 1 else {n: entre(a.get(n, NEUTRE), b.get(n, NEUTRE), u) for n in a | b}


def lire(ident):
    """Rojo passe le modèle en texte ; rend ses animations par nom."""
    with tempfile.TemporaryDirectory() as d:
        json.dump({"name": ident, "tree": {"$path": f"{ICI}/sources/Emotes/{ident}.rbxm"}}, open(f"{d}/p.project.json", "w"))
        subprocess.run(["rojo", "build", f"{d}/p.project.json", "-o", f"{d}/o.rbxmx"], check=True, capture_output=True)
        racine = E.parse(f"{d}/o.rbxmx").getroot()
    return {k.find("Properties/string[@name='Name']").text: Piste(k) for k in racine.iter("Item") if k.get("class") == "KeyframeSequence"}


def monter(ident):
    entree, boucle, sortie, debut, depart, fondu, duree = EMOTES[ident]
    pistes = lire(ident)
    A, B = pistes[entree], pistes[boucle]
    repos = A(0)
    fin = pistes[sortie] if sortie else (lambda t: repos)
    long = pistes[sortie].duree if sortie else fondu

    def pose(t):
        o = A(t)
        if t > debut - FONDU:
            o = melange(o, B((t - debut + FONDU) % B.duree), (t - debut + FONDU) / FONDU)
        if t > depart:
            o = melange(o, fin(t - depart), (t - depart) / fondu)
        return melange(o, repos, (t - depart - long) / 0.3)  # debout, prêt à recommencer
    return pose, duree


def une(ident):
    pose, duree = monter(ident)
    images = [(k / IPS, pose(k / IPS)) for k in range(round(duree * IPS) + 1)]

    def ecarts():  # entre deux images, Roblox va tout droit : de combien s'éloigne-t-il de la vraie courbe ?
        for (t, a), (u, b) in zip(images, images[1:]):
            vraie, droite = pose((t + u) / 2), melange(a, b, 0.5)
            yield max(angle(matrice(vraie[k][0]), matrice(droite[k][0])) for k in vraie), (t + u) / 2, vraie
    for _ in range(3):  # gestes secs : une image de plus au milieu, là où il en faut
        images = sorted(images + [(t, o) for e, t, o in ecarts() if e > 2], key=lambda i: i[0])
    ecart = max(ecarts(), key=lambda e: e[0])[0]
    ferme = max(angle(matrice(images[0][1][k][0]), matrice(images[-1][1][k][0])) for k in images[0][1])
    inconnues = {p for _, o in images for p in o} - set(JOINTS)
    assert not inconnues and ferme < 1, (ident, inconnues, ferme)
    # exporter.py range les places par nom d'articulation
    texte = xml_animation(ident + "_Loop", [(t, {JOINTS[p]: (matrice(q), v) for p, (q, v) in o.items()}) for t, o in images], True)
    return f"{ident:12} {duree:5.2f} s  {len(images)} images  écart {ecart:.1f}°  fermeture {ferme:.2f}°", texte


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    lignes, xml = zip(*map(une, EMOTES))
    print("\n".join(lignes))
    with tempfile.TemporaryDirectory() as d:
        dossier = '<Item class="Folder"><Properties><string name="Name">AnimationsAPublier</string></Properties>' + "".join(xml) + "</Item>"
        open(f"{d}/a.rbxmx", "w", encoding="utf-8").write(f'<roblox version="4">{dossier}</roblox>')
        json.dump({"name": "AnimationsAPublier", "tree": {"$path": f"{d}/a.rbxmx"}}, open(f"{d}/p.project.json", "w"))
        subprocess.run(["rojo", "build", f"{d}/p.project.json", "-o", f"{ICI}/AnimationsAuras.rbxm"], check=True, capture_output=True)
    print("AnimationsAuras.rbxm", os.path.getsize(f"{ICI}/AnimationsAuras.rbxm") // 1000, "Ko")
