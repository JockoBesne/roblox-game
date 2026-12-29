"""Donne à Studio les objets, les peaux et les animations d'une aura à objets 3D (aperçu, sur ce PC seulement).
Usage (racine du projet) : python blender/auras/poser_animees.py dragon|eclipse|marionnettiste|gardien|spectre [X Z]
Avant : les scripts de l'aura (dragon.py ; eclipse.py et eclipse_images.py ; marionnettiste.py et marionnettiste_images.py), puis emote_*_poses.py.
Sans `poses` dans SCENES, l'aura n'a pas encore d'emote : seul son module d'objets est rangé.
Se sert de apercus.py, du skill fabrique-aura (sur le PC de BBCypher pour l'instant).
Affiche les lignes à envoyer à execute_luau (Edit). MODULES : range tout dans ServerStorage.AnimationsEmote.
AURA : anime les objets de l'aura. EMOTE (avec X Z) : pose ou refait le mannequin de l'emote et la lance."""
import json
import os
import subprocess
import sys
import tempfile
from xml.sax.saxutils import escape

sys.path.insert(0, os.path.expanduser("~/.claude/skills/fabrique-aura/scripts"))
import apercus

sys.stdout.reconfigure(encoding="utf-8")
SCENES = {
    "dragon": dict(numero="L2", aura='Legendary["L2 Dragon de jade"]', fiche="L2_dragon_jade", poses=("appelle", "tete", "descend")),
    "eclipse": dict(numero="M1", aura='Mythic["M1 Éclipse"]', fiche="M1_eclipse", poses=("leve", "flotte", "ecrase")),
    "marionnettiste": dict(numero="L3", aura='Legendary["L3 Le Marionnettiste"]', fiche="L3_marionnettiste", poses=("danse", "regne", "ferme")),
    "gardien": dict(numero="L4", aura='Legendary["L4 Le Gardien recollé"]', fiche="L4_gardien", poses=("brise", "garde", "tranche")),
    "spectre": dict(numero="L5", aura='Legendary["L5 Samouraï des âmes"]', fiche="L5_samourai", poses=("ouvre", "garde", "coupe")),
}
ICI, nom, S = "blender/auras", sys.argv[1], SCENES[sys.argv[1]]
Nom, anim, emote_ = nom.capitalize(), f"anim_{nom}", f"anim_emote_{nom}"
centres = json.load(open(f"{ICI}/objets/{Nom}.json"))
chemins = [f"{ICI}/objets/{Nom}{n}.mesh" for n in centres] + [c for n in ("Peau", "Lueur", "Fil") if os.path.exists(c := f"{ICI}/images/{Nom}{n}1.png")]
table = lambda d: "{ " + ", ".join(f'["{k}"] = {v}' for k, v in d.items()) + " }"
fichiers = table({os.path.basename(c): json.dumps(apercus.deposer(c).removeprefix(apercus.URI)) for c in chemins})
lire = lambda n: open(f"{ICI}/{n}", encoding="utf-8").read()
objets = lire(f"{anim}.luau")
for debut, valeur in (("local FICHIERS: { [string]: string } = ", fichiers), ("local CENTRES: { [string]: { number } } = ", table({k: "{ " + ", ".join(map(str, v)) + " }" for k, v in centres.items()}))):
    assert objets.count(debut + "{}") == 1, debut
    objets = objets.replace(debut + "{}", debut + valeur)
module = lambda n, s: f'<Item class="ModuleScript" referent="M{n}"><Properties><string name="Name">{n}</string><string name="Source">{escape(s)}</string></Properties></Item>'
ranger = 'local d = game.ServerStorage.AnimationsEmote ; for _, m in game:GetObjects("%s") do local v = d:FindFirstChild(m.Name) ; if v then v:Destroy() end ; m.Parent = d end'
with tempfile.TemporaryDirectory() as d:
    poses = [f"{d}/{n}.luau" for n in S["poses"]]
    for n, p in zip(S["poses"], poses):
        subprocess.run(["node", ".claude/skills/roblox-vfx-animation/scripts/animate.mjs", f"{ICI}/fiches/emote_{nom}_{n}.json", "--out", p], check=True, stdout=subprocess.DEVNULL)
    x = '<roblox version="4"></roblox>'
    if poses:
        subprocess.run([sys.executable, f"{ICI}/anim_en_fichier.py", f"{d}/a.rbxmx", *poses], check=True, stdout=subprocess.DEVNULL)
        x = open(f"{d}/a.rbxmx", encoding="utf-8").read()
    x = x.replace("</roblox>", module(anim, objets) + (module(emote_, lire(f"{emote_}.luau")) if poses else "") + "</roblox>")
    open(f"{d}/m.rbxmx", "w", encoding="utf-8", newline="\n").write(x)
    print("MODULES :", ranger % apercus.deposer(f"{d}/m.rbxmx", f"modules_{nom}.rbxmx"))
    print(f"AURA    : require(game.ServerStorage.AnimationsEmote.{anim}).apercu(workspace.NosAuras.{S['aura']})")
    if sys.argv[2:]:
        fiche, emote = lire(f"fiches/{S['fiche']}.json"), lire(f"fiches/{S['numero']}_emote.json")
        images = {n: apercus.deposer(f"{ICI}/images/{n}.png") for n in sorted({c["img"] for f in (fiche, emote) for c in json.loads(f)["couches"]})}
        texte = lambda s: "return [==[" + s + "]==]"
        # torse : hauteur du milieu du torse au repos (mannequin R15 de la map)
        params = json.dumps(dict(x=float(sys.argv[2]), z=float(sys.argv[3]), torse=3.44, numero=S["numero"], dossier=f"Emote{Nom}", module=emote_, images=images))
        o = "".join(module(n, s) for n, s in (("params", texte(params)), ("fiche", texte(fiche)), ("fiche_emote", texte(emote)), ("poser", lire("poser_fiche.luau")), ("poser_emote", lire("poser_emote.luau")), (anim, objets), (emote_, lire(f"{emote_}.luau")), ("relever_emote", lire("relever_emote.luau"))))
        open(f"{d}/p.rbxmx", "w", encoding="utf-8", newline="\n").write(f'<roblox version="4"><Item class="Folder" referent="R"><Properties><string name="Name">Pose</string></Properties>{o}</Item></roblox>')
        print(f'EMOTE   : local p = game:GetObjects("{apercus.deposer(d + "/p.rbxmx", "pose_" + S["numero"] + "_emote.rbxmx")}")[1] ; local rig = require(p.poser_emote)()')
        print("RELEVE  : (à la suite, facultatif) print(require(p.relever_emote)(rig, { 0.4, 1.7 }))   puis voir_emote.py")
        print(f"APERCU  : (à la suite) require(game.ServerStorage.AnimationsEmote.{emote_}).apercu(rig)")
print(apercus.entretien())
