"""Donne à Studio les objets, la peau et les animations du dragon de jade (aperçu, sur ce PC seulement).
Usage (racine du projet, après dragon.py et emote_dragon_poses.py) : python blender/auras/poser_dragon.py [X Z]
Se sert de apercus.py, du skill fabrique-aura (sur le PC de BBCypher pour l'instant).
Affiche les lignes à envoyer à execute_luau (Edit). MODULES : range tout dans ServerStorage.AnimationsEmote.
AURA : fait nager le dragon de l'aura L2. EMOTE (avec X Z) : pose ou refait le mannequin de l'emote et la lance."""
import json
import os
import re
import subprocess
import sys
import tempfile
from xml.sax.saxutils import escape

sys.path.insert(0, os.path.expanduser("~/.claude/skills/fabrique-aura/scripts"))
import apercus

sys.stdout.reconfigure(encoding="utf-8")
ICI, AURA = "blender/auras", '"L2 Dragon de jade"'
centres = json.load(open(f"{ICI}/objets/Dragon.json"))
chemins = [f"{ICI}/objets/Dragon{n}.mesh" for n in centres] + [f"{ICI}/images/Dragon{n}1.png" for n in ("Peau", "Lueur")]
table = lambda d: "{ " + ", ".join(f'["{k}"] = {v}' for k, v in d.items()) + " }"
fichiers = table({os.path.basename(c): json.dumps(apercus.deposer(c).removeprefix(apercus.URI)) for c in chemins})
lire = lambda n: open(f"{ICI}/{n}", encoding="utf-8").read()
dragon = lire("anim_dragon.luau")
for debut, valeur in (("local FICHIERS: { [string]: string } = ", fichiers), ("local CENTRES: { [string]: { number } } = ", table({k: "{ " + ", ".join(map(str, v)) + " }" for k, v in centres.items()}))):
    assert dragon.count(debut + "{}") == 1, debut
    dragon = dragon.replace(debut + "{}", debut + valeur)
module = lambda n, s: f'<Item class="ModuleScript" referent="M{n}"><Properties><string name="Name">{n}</string><string name="Source">{escape(s)}</string></Properties></Item>'
ranger = 'local d = game.ServerStorage.AnimationsEmote ; for _, m in game:GetObjects("%s") do local v = d:FindFirstChild(m.Name) ; if v then v:Destroy() end ; m.Parent = d end'
with tempfile.TemporaryDirectory() as d:
    poses = []
    for n in ("appelle", "tete", "descend"):
        poses.append(f"{d}/{n}.luau")
        subprocess.run(["node", ".claude/skills/roblox-vfx-animation/scripts/animate.mjs", f"{ICI}/fiches/emote_dragon_{n}.json", "--out", poses[-1]], check=True, stdout=subprocess.DEVNULL)
    subprocess.run([sys.executable, f"{ICI}/anim_en_fichier.py", f"{d}/a.rbxmx", *poses], check=True, stdout=subprocess.DEVNULL)
    x = open(f"{d}/a.rbxmx", encoding="utf-8").read()
    x = x.replace("</roblox>", module("anim_dragon", dragon) + module("anim_emote_dragon", lire("anim_emote_dragon.luau")) + "</roblox>")
    open(f"{d}/m.rbxmx", "w", encoding="utf-8", newline="\n").write(x)
    print("MODULES :", ranger % apercus.deposer(f"{d}/m.rbxmx", "modules_dragon.rbxmx"))
    print(f"AURA    : require(game.ServerStorage.AnimationsEmote.anim_dragon).apercu(workspace.NosAuras.Legendary[{AURA}])")
    if sys.argv[2:]:
        fiche, emote = lire("fiches/L2_dragon_jade.json"), lire("fiches/L2_emote.json")
        images = {n: apercus.deposer(f"{ICI}/images/{n}.png") for n in sorted({c["img"] for f in (fiche, emote) for c in json.loads(f)["couches"]})}
        texte = lambda s: "return [==[" + s + "]==]"
        # torse : hauteur du milieu du torse au repos (mannequin R15 de la map)
        params = json.dumps(dict(x=float(sys.argv[1]), z=float(sys.argv[2]), torse=3.44, images=images))
        o = "".join(module(n, s) for n, s in (("params", texte(params)), ("fiche", texte(fiche)), ("fiche_emote", texte(emote)), ("poser", lire("poser_fiche.luau")), ("poser_emote", lire("poser_emote.luau")), ("anim_dragon", dragon), ("anim_emote_dragon", lire("anim_emote_dragon.luau")), ("relever_emote", lire("relever_emote.luau"))))
        open(f"{d}/p.rbxmx", "w", encoding="utf-8", newline="\n").write(f'<roblox version="4"><Item class="Folder" referent="R"><Properties><string name="Name">Pose</string></Properties>{o}</Item></roblox>')
        print(f'EMOTE   : local p = game:GetObjects("{apercus.deposer(f"{d}/p.rbxmx", "pose_L2_emote.rbxmx")}")[1] ; local rig = require(p.poser_emote)()')
        print("RELEVE  : (à la suite, facultatif) print(require(p.relever_emote)(rig, { 0.4, 1.7 }))   puis voir_emote.py")
        print("APERCU  : (à la suite) require(game.ServerStorage.AnimationsEmote.anim_emote_dragon).apercu(rig)")
print(apercus.entretien())
