# Page d'écoute du troisième tour : seulement les sons refaits, avec l'actuel et ma première version à côté.
#   python art/sons/ecoute.py art/sons/essais-ambiance     (lit tour4/ et v2/, écrit tour4.html et js4/)
# Chaque son est rangé dans un petit fichier .js chargé à la demande : la page s'ouvre d'un double-clic, sans serveur.
import base64, json, os, sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
sys.dont_write_bytecode = True
from musiques import MUSIQUES

vers = sys.argv[1]
os.makedirs(os.path.join(vers, "js4"), exist_ok=True)


def range_(cle, chemin):
    with open(os.path.join(vers, "js4", cle + ".js"), "w") as f:
        f.write(f"recu({json.dumps(cle)},'{base64.b64encode(open(chemin, 'rb').read()).decode()}')")


LIEU = {"MusiqueHub": "AmbianceHub", "MusiqueStade": "AmbianceStade", "MusiqueForet": "AmbianceForet", "MusiqueNeon": "AmbianceNeon", "MusiqueColisee": "AmbianceColisee", "MusiqueInferno": "AmbianceInferno"}
TITRES = {"MusiqueHub": "Hub", "MusiqueStade": "The Stadium", "MusiqueForet": "Enchanted Forest", "MusiqueNeon": "Neon City", "MusiqueColisee": "The Colosseum", "MusiqueInferno": "Inferno", "Entrainement": "Arène libre", "EntrainementBonus": "Arène libre, couche bonus"}
musiques = []
v1 = lambda nom: next((n for n in (nom, nom[:-1], "TribuneThrow") if os.path.exists(os.path.join(vers, "v2", n + ".wav")) and nom.startswith(n)), None)
for nom, (_, dit) in MUSIQUES.items():
    if not os.path.exists(os.path.join(vers, "tour4", nom + ".wav")):
        continue
    range_(nom, os.path.join(vers, "tour4", nom + ".wav"))
    range_("v1_" + nom, os.path.join(vers, "v2", nom + ".wav"))
    musiques.append(dict(nom=nom, titre=TITRES[nom], dit=dit.split(" : ", 1)[-1], lieu=LIEU.get(nom), volume=0.4))
effets = json.load(open(os.path.join(vers, "tour4", "liste.json"), encoding="utf-8"))
VOL1 = json.load(open(os.path.join(vers, "v2", "volumes.json")))
for e in effets:
    range_(e["nom"], os.path.join(vers, "tour4", e["nom"] + ".wav"))
    e["v1"] = v1(e["nom"])
    e["v1vol"] = VOL1.get(e["v1"], 1)
    if e["v1"]:
        range_("v1_" + e["nom"], os.path.join(vers, "v2", e["v1"] + ".wav"))
    if e["avant"]:
        range_("avant_" + e["nom"], os.path.join(ICI, e["avant"]))

PAGE = r"""<!DOCTYPE html><html lang="fr"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Aura Dodge, ambiance sonore</title>
<style>
:root{--fond:#14121c;--carte:#201d2c;--ligne:#322d45;--texte:#f3f0fa;--doux:#aaa3bf;--or:#ffc53d;--oui:#4cc38a;--non:#e5604d}
*{box-sizing:border-box}body{margin:0;background:var(--fond);color:var(--texte);font:16px/1.45 "Segoe UI",system-ui,sans-serif}
main{max-width:980px;margin:auto;padding:24px 16px 120px}h1{font-size:28px;margin:0 0 6px}h2{font-size:20px;margin:36px 0 10px}p{margin:0 0 10px;color:var(--doux);max-width:70ch}
button{font:inherit;font-weight:600;color:var(--texte);background:var(--ligne);border:0;border-radius:8px;padding:8px 14px;cursor:pointer}button:hover{filter:brightness(1.2)}
button:focus-visible,input:focus-visible{outline:2px solid var(--or);outline-offset:2px}.p{background:var(--or);color:#241a00}
.barre{position:sticky;top:0;z-index:2;background:var(--fond);border-bottom:1px solid var(--ligne);display:flex;flex-wrap:wrap;gap:8px 18px;align-items:center;padding:10px 0;color:var(--doux)}
.barre label{display:flex;gap:7px;align-items:center}.l{display:grid;grid-template-columns:auto 1fr auto;gap:4px 14px;align-items:center;background:var(--carte);border-radius:10px;padding:10px 12px;margin:6px 0}
.l.on{box-shadow:inset 3px 0 var(--or)}.l b{display:block}.l small{color:var(--doux);font-size:14px}.l .b{display:flex;gap:6px;flex-wrap:wrap;justify-content:flex-end}
.v[aria-pressed=true].o{background:var(--oui);color:#04210f}.v[aria-pressed=true].n{background:var(--non);color:#2b0500}
.l input{grid-column:2/4;font:inherit;font-size:14px;color:var(--texte);background:var(--fond);border:1px solid var(--ligne);border-radius:6px;padding:6px 9px;display:none}.l.non input{display:block}
.sim{display:flex;gap:8px;flex-wrap:wrap;margin:10px 0}@media(max-width:640px){.l{grid-template-columns:auto 1fr}.l .b,.l input{grid-column:1/3;justify-content:flex-start}}
</style><main>
<h1>Aura Dodge : le dernier son</h1>
<p>Tout ce que tu as validé est rangé et n’apparaît plus ici. « Avant » : la version que tu viens de refuser. Les volumes sont déjà ceux proposés pour le jeu.</p>
<div class="barre"><button id="stop">Tout arrêter</button><label>Volume <input type="range" id="vol" min="0" max="1.6" step=".01" value="1"></label><label><input type="checkbox" id="tel"> Comme sur un téléphone</label><label><input type="checkbox" id="lieu" checked> Bruits du lieu sous la musique</label><button class="p" id="copie">Copier mon avis</button><span id="etat" aria-live="polite"></span></div>
<div id="mus"></div><div id="eff"></div></main>
<script>
const MUS=__MUS__,EFF=__EFF__,$=i=>document.getElementById(i),C=new AudioContext(),brut={},buf={},attente={};
const sortie=C.createGain(),f1=C.createBiquadFilter(),f2=C.createBiquadFilter(),mono=C.createGain();f1.type=f2.type='highpass';f1.frequency.value=f2.frequency.value=350;mono.channelCount=1;mono.channelCountMode='explicit';
function route(){[sortie,f1,f2,mono].forEach(n=>n.disconnect());if($('tel').checked){sortie.connect(f1);f1.connect(f2);f2.connect(mono);mono.connect(C.destination)}else sortie.connect(C.destination)}route();
window.recu=(k,d)=>{brut[k]=d;attente[k]&&attente[k]()};
const charge=k=>buf[k]??=(async()=>{await new Promise((ok,non)=>{attente[k]=ok;const s=document.createElement('script');s.src='js4/'+k+'.js';s.onerror=non;document.head.append(s)});
 const b=await C.decodeAudioData(Uint8Array.from(atob(brut[k]),c=>c.charCodeAt(0)).buffer);delete brut[k];return b})();
let fond=[],bruits=[],quel=null,tour=0;
const couper=l=>{l.forEach(n=>{try{n.g.gain.setTargetAtTime(0,C.currentTime,.05);n.stop(C.currentTime+.3)}catch(e){}});l.length=0};
function lance(b,vol,boucle,liste,quand=0,vite=1){const n=C.createBufferSource(),g=C.createGain();n.buffer=b;n.loop=boucle;n.playbackRate.value=vite;g.gain.value=vol;n.connect(g);g.connect(sortie);n.g=g;n.start(C.currentTime+quand);liste.push(n);return n}
const E=Object.fromEntries(EFF.map(e=>[e.nom,e]));
async function musique(m,v=''){await C.resume();couper(fond);const moi=++tour;document.querySelectorAll('.l.on').forEach(x=>x.classList.remove('on'));if(quel===v+m.nom){quel=null;return}
 quel=v+m.nom;$('m_'+m.nom).classList.add('on');const l=[charge(v+m.nom)];const bonus=m.nom==='EntrainementBonus';if(bonus)l.push(charge('Entrainement'));else if(m.lieu)l.push(charge(m.lieu));
 const b=await Promise.all(l);if(moi!==tour)return;lance(b[0],m.volume,true,fond);if(bonus)lance(b[1],m.volume,true,fond);else if(m.lieu){const n=lance(b[1],$('lieu').checked?E[m.lieu].volume:0,true,fond);n.lieu=E[m.lieu].volume}}
async function effet(e,quoi=''){await C.resume();const b=await charge(quoi+e.nom);couper(bruits);lance(b,quoi==='avant_'?avantVol(e):quoi?e.v1vol:e.volume,e.boucle,bruits)}
const force=b=>{let m=0;const d=b.getChannelData(0),p=4410;for(let i=0;i<d.length;i+=p/2){let s=0;for(let j=i;j<i+p&&j<d.length;j++)s+=d[j]*d[j];m=Math.max(m,s)}return Math.sqrt(m)};
const memo={};const avantVol=e=>memo[e.nom]??1;async function pretAvant(e){const[a,n]=await Promise.all([charge('avant_'+e.nom),charge(e.nom)]);memo[e.nom]=e.volume*force(n)/force(a)}
let avis={};try{avis=JSON.parse(localStorage.avisSons4||'{}')}catch(e){}const garde=()=>{try{localStorage.avisSons4=JSON.stringify(avis)}catch(e){}compte()};
function compte(){const v=Object.values(avis);$('etat').textContent=`${v.filter(x=>x.v==='oui').length} validés, ${v.filter(x=>x.v==='non').length} à refaire, sur ${MUS.length+EFF.length}`}
function rang(id,nom,titre,dit,jouer,avant,v1){const l=document.createElement('div');l.className='l';l.id=id;const p=document.createElement('button');p.className='p';p.textContent='Écouter';p.onclick=jouer;
 const t=document.createElement('div'),h=document.createElement('b'),s=document.createElement('small');h.textContent=titre;s.textContent=dit;t.append(h,s);const b=document.createElement('div');b.className='b';
 if(avant){const a=document.createElement('button');a.textContent='Actuel';a.onclick=avant;b.append(a)}
 if(v1){const a=document.createElement('button');a.textContent='Avant';a.onclick=v1;b.append(a)}
 const note=document.createElement('input');note.placeholder='Ce qui gêne, en quelques mots (trop aigu, trop long, trop mou…)';note.setAttribute('aria-label','Ce qui gêne : '+titre);note.value=avis[nom]?.n||'';note.oninput=()=>{(avis[nom]??={}).n=note.value;garde()};
 const vs=[['oui','Je valide','o'],['non','À refaire','n']].map(([v,x,c])=>{const k=document.createElement('button');k.className='v '+c;k.textContent=x;k.onclick=()=>{const a=avis[nom]??={};a.v=a.v===v?undefined:v;maj();garde()};b.append(k);return[v,k]});
 const maj=()=>{vs.forEach(([v,k])=>k.setAttribute('aria-pressed',avis[nom]?.v===v));l.classList.toggle('non',avis[nom]?.v==='non')};maj();l.append(p,t,b,note);return l}
for(const m of MUS)$('mus').append(rang('m_'+m.nom,m.nom,m.titre,m.dit,()=>musique(m),null,()=>musique(m,'v1_')));
let cat=null;for(const e of EFF){if(e.cat!==cat){cat=e.cat;const h=document.createElement('h2');h.textContent=cat;$('eff').append(h)}
 const [a,...r]=e.dit.split(' : ');$('eff').append(rang('e_'+e.nom,e.nom,a,(r.join(' : ')||'')+(r.length?' ':'')+`(${e.nom}, ${String(e.duree).replace('.',',')} s)`,()=>effet(e),e.avant?async()=>{await pretAvant(e);effet(e,'avant_')}:null,e.v1?()=>effet(e,'v1_'):null))}
$('stop').onclick=()=>{tour++;quel=null;couper(fond);couper(bruits);document.querySelectorAll('.l.on').forEach(x=>x.classList.remove('on'))};
addEventListener('unhandledrejection',()=>$('etat').textContent='Son introuvable : ouvre tour4.html dans ton navigateur (Chrome, Edge), à côté de son dossier js4.');
$('vol').oninput=()=>sortie.gain.value=$('vol').value;$('tel').onchange=route;$('lieu').onchange=()=>fond.forEach(n=>{if(n.lieu)n.g.gain.value=$('lieu').checked?n.lieu:0});
$('copie').onclick=async()=>{const x=v=>Object.entries(avis).filter(([,a])=>a.v===v).map(([k,a])=>'- '+k+(v==='non'&&a.n?' : '+a.n:'')).join('\n')||'- aucun';const t=`Avis sur les sons\nValidés :\n${x('oui')}\nÀ refaire :\n${x('non')}`;
 try{await navigator.clipboard.writeText(t);$('etat').textContent='Avis copié : colle-le dans la conversation.'}catch(e){prompt('Copie ce texte :',t)}};
compte();
</script></html>"""
with open(os.path.join(vers, "tour4.html"), "w", encoding="utf-8") as f:
    f.write(PAGE.replace("__MUS__", json.dumps(musiques, ensure_ascii=False)).replace("__EFF__", json.dumps([{k: e[k] for k in ("nom", "cat", "dit", "volume", "duree", "boucle", "avant", "v1", "v1vol")} for e in effets], ensure_ascii=False)))
print(os.path.join(vers, "tour4.html"), len(musiques) + len(effets), "sons")
