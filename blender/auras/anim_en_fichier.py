"""Range des animations écrites par animate.mjs (--out x.luau) et des modules .luau ordinaires dans un seul fichier .rbxmx,
que Studio lit en local (game:GetObjects) sans rien publier.   Usage : python anim_en_fichier.py sortie.rbxmx a.luau b.luau"""
import re
import sys
from xml.sax.saxutils import escape

n = 0

def objet(classe, nom, props, enfants=""):
    global n
    n += 1
    return f'<Item class="{classe}" referent="R{n}"><Properties><string name="Name">{escape(nom)}</string>{props}</Properties>{enfants}</Item>'

STYLES = {"Linear": 0, "Constant": 1, "Elastic": 2, "Cubic": 3, "Bounce": 4, "CubicV2": 5}

def P(nom, poids, c, style, sens, enfants=()):
    noms = ("X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22")
    cf = "".join(f"<{k}>{v}</{k}>" for k, v in zip(noms, c))
    return objet("Pose", nom, f'<CoordinateFrame name="CFrame">{cf}</CoordinateFrame><token name="EasingStyle">{STYLES[style]}</token>'
                 f'<token name="EasingDirection">{("In", "Out", "InOut").index(sens)}</token><float name="Weight">{poids}</float>', "".join(enfants))

corps = ""
for f in sys.argv[2:]:
    s = open(f, encoding="utf-8").read()
    if "seq.Name" not in s:
        corps += objet("ModuleScript", re.split(r"[\\/]", f)[-1][:-5], f'<ProtectedString name="Source"><![CDATA[{s}]]></ProtectedString>')
        continue
    nom = re.search(r'seq\.Name = "(\w+)"', s).group(1)
    cles = ""
    for bloc in s.split('Instance.new("Keyframe")')[1:]:
        poses = [eval(q.replace("{", "[").replace("}", "]"), {"P": P}) for q in re.findall(r"^\s*(P\(.*\))\.Parent = k$", bloc, re.M)]
        marques = "".join(objet("KeyframeMarker", m, f'<string name="Value">{v}</string>') for m, v in re.findall(r'\.Name = "(\w+)"; \w+\.Value = "(\w*)"', bloc))
        cles += objet("Keyframe", "Keyframe", f'<float name="Time">{re.search(r"k.Time = ([0-9.e-]+)", bloc).group(1)}</float>', "".join(poses) + marques)
        assert poses, "image clé sans pose"
    corps += objet("KeyframeSequence", nom, f'<bool name="Loop">{re.search(r"seq.Loop = (true|false)", s).group(1)}</bool><token name="Priority">2</token>', cles)
open(sys.argv[1], "w", encoding="utf-8").write(f'<roblox version="4">{corps}</roblox>')
print(sys.argv[1], n, "objets")
