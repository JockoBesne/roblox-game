"""Écrit art/figures/Figures.rbxm : les 24 animations (KeyframeSequence `<Style>_<Figure>`, 30 images/s), à publier avec le groupe.
Usage : python art/figures/exporter.py   (il faut numpy et rojo)
Contrôle aussi chaque figure : à-coups des articulations, corps sous le sol, écart avec le corps que les balles touchent."""
import os
import subprocess
import sys
from multiprocessing import Pool

import numpy as np

import moteur as m
from styles import STYLES

REPERES = {"JumpOverCourt": (0.2, 1.0, 46 / 30), "RoueSautee": (22 / 30, 47 / 30, 2.1)}  # Saut, Impact, Releve
FILS = {}
for nom, parent, partie, _, _ in m.RIG:
    FILS.setdefault(parent, []).append((nom, partie))


def images(figure, pistes):
    fin = round(m.TEMPS[figure][2] * m.IPS)
    return [(i / m.IPS, m.pose(pistes, m.vers_u(figure, i / m.IPS))) for i in range(fin + 1)]


def controle(figure, pistes, suite):
    """Plus grand angle entre deux images (degrés, en l'air / au sol), point le plus bas, écart (90 %)."""
    saut, impact, _ = m.TEMPS[figure]
    air, sol, bas = [0, ""], [0, ""], 9
    for (_, a), (t, b) in zip(suite, suite[1:]):
        if t < saut - 0.05:
            continue  # l'élan ne se voit pas en jeu
        ici = air if t <= impact else sol
        for nom in a:
            angle = np.degrees(np.arccos(np.clip((np.trace(a[nom][0].T @ b[nom][0]) - 1) / 2, -1, 1)))
            if angle > ici[0]:
                ici[:] = angle, f"{nom} {t:.2f}s"
        parties = m.enchainer(b)
        bas = min(bas, min(m.coins(n, parties[n])[:, 1].min() for n in m.MEMBRES) - m.SOL + (9 if t < impact else 0))
    return air, sol, bas, np.percentile(m.ecart(figure, pistes), 90)


def xml_pose(partie, transforms, place):
    R, p = place
    v = " ".join(f"<{n}>{x:.5g}</{n}>" for n, x in zip(("X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"), [*p, *R.flatten()]))
    fils = "".join(xml_pose(f, transforms, transforms.get(n, (np.eye(3), np.zeros(3)))) for n, f in FILS.get(partie, []))
    return (f'<Item class="Pose"><Properties><string name="Name">{partie}</string><CoordinateFrame name="CFrame">{v}</CoordinateFrame>'
            f'<token name="EasingStyle">0</token><token name="EasingDirection">0</token><float name="Weight">1</float></Properties>{fils}</Item>')


def xml_animation(nom, figure, suite):
    reperes = dict(zip((round(t * m.IPS) for t in REPERES[figure]), ("Saut", "Impact", "Releve")))
    cles = ""
    for i, (t, transforms) in enumerate(suite):
        repere = f'<Item class="KeyframeMarker"><Properties><string name="Name">{reperes[i]}</string></Properties></Item>' if i in reperes else ""
        cles += (f'<Item class="Keyframe"><Properties><string name="Name">Keyframe</string><float name="Time">{t:.5f}</float></Properties>'
                 f'{repere}{xml_pose("HumanoidRootPart", transforms, (np.eye(3), np.zeros(3)))}</Item>')
    return (f'<Item class="KeyframeSequence"><Properties><string name="Name">{nom}</string><bool name="Loop">false</bool>'
            f'<token name="Priority">2</token></Properties>{cles}</Item>')


def une(quoi):
    style, figure = quoi
    pistes = m.recaler(figure, m.ranger(STYLES[style][figure]))
    suite = images(figure, pistes)
    air, sol, bas, ecart = controle(figure, pistes, suite)
    faute = air[0] > 75 or sol[0] > 75 or bas < -0.12 or ecart > 1.5
    ligne = f"{'!!' if faute else 'ok'} {style + '_' + figure:29} air {air[0]:3.0f}° {air[1]:22} sol {sol[0]:3.0f}° {sol[1]:22} bas {bas:+.2f}  écart {ecart:.2f}"
    return ligne, xml_animation(f"{style}_{figure}", figure, suite)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    with Pool(6) as pool:
        lignes, corps = zip(*pool.map(une, [(s, f) for s in STYLES for f in m.TEMPS], 1))
    print("\n".join(lignes))
    fichier = os.path.join(m.ICI, "Figures")
    open(fichier + ".rbxmx", "w", encoding="utf-8").write(
        '<roblox version="4"><Item class="Folder"><Properties><string name="Name">AnimationsAPublier</string></Properties>' + "".join(corps) + "</Item></roblox>")
    projet = os.path.join(m.ICI, "export.project.json")
    open(projet, "w").write('{"name":"AnimationsAPublier","tree":{"$path":"Figures.rbxmx"}}')
    subprocess.run(["rojo", "build", projet, "-o", fichier + ".rbxm"], check=True, capture_output=True)
    os.remove(projet), os.remove(fichier + ".rbxmx")
    print(f"{fichier}.rbxm : {os.path.getsize(fichier + '.rbxm') // 1024} Ko, {sum(l[0] == '!' for l in lignes)} à revoir")
