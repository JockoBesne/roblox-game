"""Écrit art/emotes/Emotes.rbxm : les animations des emotes (30 images/s), à publier avec le groupe.
Usage : python art/emotes/exporter.py   (il faut numpy et rojo)
Une emote = `<Id>_Loop` (en boucle, tant que le joueur ne bouge pas) et, s'il y a une entrée, `<Id>_Intro`, jouée une fois avant.
L'entrée déborde de MARGE secondes sur la boucle : Controllers/Emotes enchaîne les deux pendant ce temps, sans à-coup.
Contrôle aussi chaque emote : à-coups, pieds sous le sol, boucle qui se referme."""
import os
import subprocess
import sys
from multiprocessing import Pool

import numpy as np

import moteur as m
from gestes import EMOTES

ICI = os.path.dirname(os.path.abspath(__file__))
MARGE = 0.3
FILS = {}
for nom, parent, partie, _, _ in m.RIG:
    FILS.setdefault(parent, []).append((nom, partie))


def xml_pose(partie, transforms, place):
    R, p = place
    v = " ".join(f"<{n}>{x:.5g}</{n}>" for n, x in zip(("X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"), [*p, *R.flatten()]))
    fils = "".join(xml_pose(f, transforms, transforms.get(n, (np.eye(3), np.zeros(3)))) for n, f in FILS.get(partie, []))
    return (f'<Item class="Pose"><Properties><string name="Name">{partie}</string><CoordinateFrame name="CFrame">{v}</CoordinateFrame>'
            f'<token name="EasingStyle">0</token><token name="EasingDirection">0</token><float name="Weight">1</float></Properties>{fils}</Item>')


def xml_animation(nom, images, boucle):
    cles = "".join(f'<Item class="Keyframe"><Properties><string name="Name">Keyframe</string><float name="Time">{t:.5f}</float></Properties>'
                   f'{xml_pose("HumanoidRootPart", o, (np.eye(3), np.zeros(3)))}</Item>' for t, o in images)
    return (f'<Item class="KeyframeSequence"><Properties><string name="Name">{nom}</string><bool name="Loop">{str(boucle).lower()}</bool>'
            f'<token name="Priority">2</token></Properties>{cles}</Item>')


def angle(a, b):
    return np.degrees(np.arccos(np.clip((np.trace(a.T @ b) - 1) / 2, -1, 1)))


def une(nom):
    e = EMOTES[nom]
    a, b = e.boucle or (0, e.duree)
    prend = lambda t0, t1: [(t - t0, e.pose(t)) for t in np.linspace(t0, t1, round((t1 - t0) * m.IPS) + 1)]
    boucle = prend(a, b)
    intro = prend(0, a + MARGE) if a > 0 else []
    pire, bas = (0, ""), 9
    for suite, debut in ((intro, 0), (boucle, a)):
        for (_, p), (t, q) in zip(suite, suite[1:]):
            pire = max(pire, max((angle(p[n][0], q[n][0]), f"{n} {t + debut:.2f}s") for n in p))
            parties = m.enchainer(q)
            bas = min(bas, min(m.coins(n, parties[n])[:, 1].min() for n in m.MEMBRES if "LowerLeg" not in n) - m.SOL)  # l'arrière du mollet, carré, rentre un peu dans le sol genou plié
    ferme = max(angle(boucle[0][1][n][0], boucle[-1][1][n][0]) for n in boucle[0][1])
    faute = pire[0] > 70 or bas < -0.12 or ferme > 1
    xml = xml_animation(nom + "_Loop", boucle, True) + (xml_animation(nom + "_Intro", intro, False) if intro else "")
    return f"{'!!' if faute else 'ok'} {nom:13} entrée {a:4.2f} s  boucle {b - a:4.2f} s  plus vif {pire[0]:3.0f}° ({pire[1]})  bas {bas:+.2f}  fermeture {ferme:.2f}°", xml


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    with Pool(6) as pool:
        lignes, corps = zip(*pool.map(une, EMOTES, 1))
    print("\n".join(lignes))
    fichier = os.path.join(ICI, "Emotes")
    open(fichier + ".rbxmx", "w", encoding="utf-8").write('<roblox version="4"><Item class="Folder"><Properties><string name="Name">AnimationsAPublier</string></Properties>' + "".join(corps) + "</Item></roblox>")
    projet = os.path.join(ICI, "export.project.json")
    open(projet, "w").write('{"name":"AnimationsAPublier","tree":{"$path":"Emotes.rbxmx"}}')
    subprocess.run(["rojo", "build", projet, "-o", fichier + ".rbxm"], check=True, capture_output=True)
    os.remove(projet), os.remove(fichier + ".rbxmx")
    print(f"Emotes.rbxm : {os.path.getsize(fichier + '.rbxm') // 1024} Ko, {''.join(corps).count('KeyframeSequence')} animations, {sum(l[0] == '!' for l in lignes)} à revoir")
