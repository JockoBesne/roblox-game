# Boîte à outils des sons du jeu, fabriqués par calcul : rien n'est enregistré ni emprunté. Il faut numpy ; ffmpeg pour sortir en .ogg.
# Un son = une fonction qui renvoie un tableau numpy (mono, ou stéréo 2 × n). Modèle à copier : references/exemple.py.
#   python mes_sons.py [noms…] [--vers dossier] [--sans-page]   fabrique, contrôle, dessine, écrit ecouter.html
#   python sons.py fichier.ogg [autre.wav…]                     mesure des sons déjà faits, pour comparer
# Mêmes noms que dans art/sons/emotes.py, figures.py et trou_noir.py : leurs recettes se copient telles quelles.
import base64, json, os, shutil, struct, subprocess, sys, wave, zlib
import numpy as np

SR = 44100
rng = np.random.default_rng(0)  # tout le hasard passe par lui : un son se refabrique toujours pareil


# --- Matière première ---------------------------------------------------------------------------------------------------
def note(s):  # demi-tons au-dessus du ré 4 (0 = ré, 4 = fa dièse, 7 = la, 12 = ré plus haut) → Hz
    return 293.66 * 2 ** (s / 12)


def time(d):
    return np.arange(int(SR * d)) / SR


def band(x, lo, hi):  # ne garde que ce qui est entre lo et hi (Hz)
    n = x.shape[-1]
    f = np.fft.rfftfreq(2 * n, 1 / SR) + 1e-9
    return np.fft.irfft(np.fft.rfft(x, 2 * n) / np.sqrt(1 + (lo / f) ** 4) / np.sqrt(1 + (f / hi) ** 4), 2 * n)[..., :n]


def noise(d, lo, hi):  # souffle brut, stéréo
    return band(rng.standard_normal((2, int(SR * d))), lo, hi) * 2


def meurt(t):  # une note ne s'arrête jamais d'un coup : ce serait un clic
    return np.clip((len(t) / SR - t) / (0.35 * len(t) / SR), 0, 1)


def glide(d, f0, f1, decay, curve=0.08):  # ton qui glisse de f0 à f1 : coup de grosse caisse, chute, « piou »
    t = time(d)
    return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / curve)) / SR) * np.exp(-t / decay) * (1 - np.exp(-t / 0.002)) * meurt(t)


def ring(d, freqs, decays, amps):  # objet frappé : quelques résonances qui s'éteignent
    t = time(d)
    return sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / q) for f, q, a in zip(freqs, decays, amps)) * (1 - np.exp(-t / 0.0006)) * meurt(t)


def swish(d, lo, hi, peak=0.35):  # l'air fendu ; peak : moment le plus fort, en part de la durée
    t = np.linspace(0, 1, int(SR * d))
    return noise(d, lo, hi) * np.where(t < peak, (t / peak) ** 2, ((1 - t) / (1 - peak)) ** 2)


def vent(d, hauteur, largeur=0.7):  # souffle dont la hauteur bouge : hauteur(t) en Hz ; largeur en octaves
    c = np.log2(hauteur(time(d)))
    return sum(noise(d, 2**k / 1.25, 2**k * 1.25) * 2 ** ((9 - k) / 2) * np.exp(-(((c - k) / largeur) ** 2)) for k in np.arange(5.5, 13.6, 0.5))


# --- Objets et instruments ----------------------------------------------------------------------------------------------
def bell(f, d, decay, amp=1.0):  # clochette, verre
    return amp * ring(d, [f, 2 * f, 2.76 * f, 5.4 * f], [decay, decay * 0.6, decay * 0.4, decay * 0.2], [1, 0.35, 0.3, 0.12])


def wood(pitch=1.0, d=0.35):  # bois : porte, caisse, coffre
    corps = ring(d, [f * pitch for f in (150, 265, 430, 760, 1280)], [0.07, 0.05, 0.035, 0.02, 0.012], [1, 0.8, 0.6, 0.4, 0.25])
    return np.stack([corps, corps]) * 0.6 + noise(d, 900, 5200) * np.exp(-time(d) / 0.006) * 0.25


def latch(pitch=1.0, d=0.4):  # métal qui claque : serrure, ferrure
    corps = ring(d, [f * pitch for f in (1730, 2610, 3940, 5270, 7310)], [0.05, 0.04, 0.03, 0.022, 0.015], [0.8, 1, 0.7, 0.5, 0.3])
    return np.stack([corps, corps]) * 0.35 + noise(d, 2500, 9000) * np.exp(-time(d) / 0.004) * 0.2


def boum(d=1.6, force=1.0):  # explosion : coup, souffle, grondement qui roule
    t = time(d)
    roule = noise(d, 30, 380) * np.exp(-t / (d * 0.24)) * (1 + 0.5 * np.sin(2 * np.pi * 7 * t + 3 * np.sin(5 * t)))
    return np.tanh((glide(d, 150, 32, d * 0.2) * 1.6 + roule * 1.5 + noise(d, 500, 6000) * np.exp(-t / 0.07) * 1.1) * 1.4 * force)


def saw(f, d, attack, decay, bright):  # cuivre ; bright : plus grand = plus éclatant
    t = time(d)
    return sum(np.sin(2 * np.pi * f * k * t * (1 + 0.001 * np.sin(31 * t))) / k * np.exp(-k * t / bright) for k in range(1, 14)) * np.exp(-t / decay) * (1 - np.exp(-t / attack)) * meurt(t)


def corde(s, d=1.6, amp=1.0):  # corde pincée ; s : comme note()
    f, t = note(s), time(d)
    y = sum(np.sin(2 * np.pi * f * k * (1 + 0.0002 * k * k) * t * (1 + 0.004 * np.exp(-t / 0.03))) / k**1.1 * abs(np.sin(np.pi * k * 0.17)) * np.exp(-t * k**0.7 / (0.55 * d)) for k in range(1, 12))
    return amp * y * (1 - np.exp(-t / 0.001)) * meurt(t)


def cloche(s, d=0.3):  # cloche à vache, sèche et moderne
    t, f = time(d), note(s)
    return band(np.sign(np.sin(2 * np.pi * f * t)) + np.sign(np.sin(2 * np.pi * f * 1.48 * t)), 400, 5200) * np.exp(-t / 0.085) * 0.5


def nappe(d, notes, monte=0.6):  # accord doux et lointain
    t = time(d)
    y = sum(np.sin(2 * np.pi * note(s) * (1 + c) * t + rng.uniform(0, 6) + 0.6 * np.sin(2 * np.pi * (4.6 + c * 90) * t)) for s in notes for c in (-0.004, 0, 0.0035)) + band(rng.standard_normal(len(t)), 500, 1400) * 0.5
    return forme(y / len(notes) / 3, (0, 0), (monte, 1), (d * 0.6, 0.8), (d, 0))


AH, OH = ((730, 130, 1), (1150, 160, 0.6), (2700, 260, 0.25), (3600, 400, 0.12)), ((430, 110, 1), (820, 140, 0.5), (2500, 260, 0.1))


def choir(notes, d, attack=0.05, release=0.5, vowel=AH):  # choeur : des voix qui chantent « ah » ou « oh »
    t, y = time(d), np.zeros((2, int(SR * d)))
    for f in map(note, notes):
        for cote in (-0.7, 0, 0.7):
            tremble = 1 + 0.0035 * np.sin(2 * np.pi * rng.uniform(4.6, 5.8) * t + rng.uniform(0, 6)) * np.clip(t / 0.4, 0, 1) + rng.uniform(-0.004, 0.004)
            phase, x = 2 * np.pi * np.cumsum(f * tremble) / SR + rng.uniform(0, 6), 0
            for h in range(1, int(min(28, 6500 / f)) + 1):
                x = x + (sum(a * np.exp(-(((h * f - c) / b) ** 2) / 3) for c, b, a in vowel) + 0.12 / h) / h**0.35 * np.sin(h * phase)
            y += pan(x, cote)
    return y / (len(notes) * 2.2) * np.clip(t / attack, 0, 1) ** 1.5 * np.clip((d - t) / release, 0, 1) ** 2


def crepite(d, n, lo=1500, hi=9000):  # électricité, braises : n petits claquements au hasard
    y = np.zeros((2, int(SR * d)))
    for _ in range(n):
        c = noise(0.03, lo, hi) * np.exp(-time(0.03) / rng.uniform(0.001, 0.006)) * rng.uniform(0.2, 1)
        i = int(rng.random() * (y.shape[1] - c.shape[1]))
        y[:, i : i + c.shape[1]] += c
    return y


# --- Assembler ----------------------------------------------------------------------------------------------------------
def forme(x, *points):  # volume dessiné à la main : (moment, volume)…
    t, v = zip(*points)
    return x * np.interp(np.arange(x.shape[-1]) / SR, t, v)


def pan(x, cote):  # de -1 (gauche) à 1 (droite)
    a = (cote + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)]) * 1.2


def mix(d, *parts):  # empile des couches : (moment, son) ou (moment, son, côté de -1 à 1)
    y = np.zeros((2, int(SR * d)))
    for at, x, *cote in parts:
        x = pan(x, cote[0] if cote else 0) if x.ndim == 1 else x
        i = int(SR * at)
        m = min(x.shape[1], y.shape[1] - i)
        if m > 0:
            y[:, i : i + m] += x[:, :m]
    return y


def salle(x, longueur, part):  # écho d'une salle ; longueur en s (0,3 pièce, 1 grande salle, 2 cathédrale) ; part : 0,15 à 0,4
    x = pan(x, 0) if x.ndim == 1 else x
    n = x.shape[1] + int(SR * longueur)
    queue = noise(longueur, 60, 2200) * np.exp(-6 * time(longueur) / longueur)
    queue /= np.sqrt((queue**2).sum(1, keepdims=True))
    return x + part * np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(queue, n), n)[:, : x.shape[1]]


def tourne(x, tours):  # passe d'une oreille à l'autre ; tours(t) : tours faits depuis le début
    a = (0.6 * np.sin(2 * np.pi * tours(np.arange(x.shape[-1]) / SR)) + 1) * np.pi / 4
    return x * np.stack([np.cos(a), np.sin(a)]) * 1.2


def fermer(y):  # boucle sans clic : la fin se fond dans le début (enlève 0,25 s)
    n = int(SR * 0.25)
    k = np.linspace(0, 1, n)
    y = pan(y, 0) if y.ndim == 1 else y.copy()
    y[:, :n] = y[:, :n] * np.sqrt(k) + y[:, -n:] * np.sqrt(1 - k)
    return y[:, :-n]


# --- Finir, contrôler, faire écouter --------------------------------------------------------------------------------------
def finir(y, boucle=False):  # même traitement pour tous : ni trop grave ni trop aigu, pointes arrondies, fin douce, même niveau
    y = np.stack([y, y]) if y.ndim == 1 else y
    y = y if boucle else band(y, 28, 16000)  # sur une boucle, ce filtre décalerait le raccord
    y = np.tanh(y / np.abs(y).max() * 1.3)
    if not boucle:
        fin = min(int(SR * 0.08), y.shape[1] // 4)
        y[:, -fin:] *= np.linspace(1, 0, fin) ** 2
        y[:, :44] *= np.linspace(0, 1, 44)
    return y * 0.8 / np.abs(y).max()


def db(x):
    return 20 * np.log10(max(float(x), 1e-6))


def mesure(y):
    def fort(x):  # force des 0,1 s les plus fortes
        somme = np.cumsum(np.pad((x**2).mean(0), (4410, 4410)))
        return np.sqrt((somme[4410:] - somme[:-4410]).max() / 4410)

    env = np.abs(y).max(0)
    p = np.abs(np.fft.rfft(y.mean(0))) ** 2 + 1e-12
    return {
        "duree": y.shape[1] / SR,
        "force": db(fort(y)),
        "telephone": db(fort(band(y, 350, 16000))) - db(fort(y)),  # ce qu'on perd sur un petit haut-parleur
        "mono": db(fort(y.mean(0, keepdims=True))) - db(fort(y)),
        "debut": float(np.argmax(env > 0.03 * env.max())) / SR,
        "pic": float(np.argmax(env)) / SR,
        "centre": float((np.fft.rfftfreq(y.shape[1], 1 / SR) * p).sum() / p.sum()),
    }


def alertes(y, m, pic=None, boucle=False):
    dit = []
    if m["telephone"] < -12:
        dit.append(f"presque muet sur téléphone ({m['telephone']:.0f} dB) : ajouter de la matière entre 400 et 2000 Hz")
    if m["mono"] < -5:
        dit.append(f"s'efface en mono ({m['mono']:.0f} dB) : rapprocher les couches du centre")
    if not boucle and pic is None and m["debut"] > 0.03:
        dit.append(f"{m['debut'] * 1000:.0f} ms de blanc au début : il paraîtra en retard")
    if pic is not None and abs(m["pic"] - pic) > 0.04:
        dit.append(f"le plus fort tombe à {m['pic']:.2f} s au lieu de {pic:.2f} s")
    if m["centre"] > 5000:
        dit.append("très aigu : fatigant s'il revient souvent")
    if boucle:
        pas = np.abs(np.diff(y)).max()
        if np.abs(y[:, 0] - y[:, -1]).max() > pas:
            dit.append("clic au raccord de la boucle : passer par fermer()")
    return dit


def image(y, chemin, large=1000):  # en haut le volume, en bas les hauteurs (40 Hz en bas, 16 000 en haut) ; traits verticaux : temps
    haut, bas = 120, 260
    img = np.full((haut + bas, large, 3), 18, np.uint8)
    env = np.abs(y).max(0)
    for x, bout in enumerate(np.array_split(env, large)):
        h = int((bout.max() if len(bout) else 0) * haut / 2 * 1.2)
        img[haut // 2 - h : haut // 2 + h + 1, x] = (120, 200, 255)
    mono, n = np.pad(y.mean(0), 1024), 2048
    debuts = np.linspace(0, len(mono) - n, large).astype(int)
    spec = np.abs(np.fft.rfft(mono[debuts[:, None] + np.arange(n)] * np.hanning(n), axis=1)).T
    lignes = np.clip((np.geomspace(16000, 40, bas) * n / SR).round().astype(int), 1, n // 2)
    v = np.clip(1 + 20 * np.log10(spec[lignes] / spec.max() + 1e-9) / 70, 0, 1)  # 70 dB du noir au blanc
    img[haut:] = np.stack([np.clip(3 * v - s, 0, 1) for s in (0.6, 1.3, 2)], -1) * 235 + 12
    duree = y.shape[1] / SR
    pas = 0.1 if duree < 1.2 else 0.5
    for k in range(1, int(duree / pas) + 1):
        x = min(int(k * pas / duree * large), large - 1)
        img[:, x] = np.maximum(img[:, x], 90)
    for f in (100, 1000, 10000):
        img[haut + int(bas * np.log(16000 / f) / np.log(400)), ::6] = 150
    brut = b"".join(b"\0" + ligne.tobytes() for ligne in img)
    bloc = lambda nom, d: struct.pack(">I", len(d)) + nom + d + struct.pack(">I", zlib.crc32(nom + d))
    with open(chemin, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", large, haut + bas, 8, 2, 0, 0, 0)) + bloc(b"IDAT", zlib.compress(brut)) + bloc(b"IEND", b""))
    return pas


def ecrire(y, chemin):  # .ogg si ffmpeg est là, sinon .wav (Roblox accepte les deux) ; renvoie le fichier écrit
    brut = (y.T * 32767).astype("<i2").tobytes()
    if shutil.which("ffmpeg"):
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "6", "-fflags", "+bitexact", chemin + ".ogg"], input=brut, check=True)
        return chemin + ".ogg"
    with wave.open(chemin + ".wav", "wb") as w:
        w.setnchannels(2), w.setsampwidth(2), w.setframerate(SR), w.writeframes(brut)
    return chemin + ".wav"


def lire(chemin):
    if chemin.lower().endswith(".wav"):
        with wave.open(chemin) as w:
            if w.getsampwidth() == 2 and w.getframerate() == SR:
                y = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).T / 32768
                return y if len(y) == 2 else np.stack([y[0], y[0]])
    if not shutil.which("ffmpeg"):
        sys.exit(f"{chemin} : il faut ffmpeg pour lire ce format")
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", chemin, "-f", "f32le", "-ar", str(SR), "-ac", "2", "-"], stdout=subprocess.PIPE, check=True)
    return np.frombuffer(r.stdout, "<f4").reshape(-1, 2).T


def ligne(nom, m):
    return f"{nom:16} {m['duree']:5.2f} s  force {m['force']:4.0f} dB  téléphone {m['telephone']:+4.0f} dB  plus fort à {m['pic']:.2f} s  centre {m['centre']:5.0f} Hz"


PAGE = """<!DOCTYPE html><html lang="fr"><meta charset="utf-8"><title>Écouter les sons</title><meta name="viewport" content="width=device-width">
<style>body{font:16px system-ui;background:#15171c;color:#eee;max-width:760px;margin:24px auto;padding:0 16px}
.s{background:#1f232b;border-radius:10px;padding:12px 14px;margin:10px 0}.s p{margin:4px 0 10px;color:#b9c0cc}
button{font:inherit;background:#3b82f6;color:#fff;border:0;border-radius:8px;padding:8px 14px;margin-right:8px;cursor:pointer}button.b{background:#3a4150}
label{margin-right:18px}</style><h1>Écouter les sons</h1>
<p><label><input type="checkbox" id="tel"> comme sur un téléphone</label><label>volume <input type="range" id="vol" min="0" max="1" step=".01" value=".7"></label><button class="b" id="stop">Stop</button></p>
<div id="l"></div><script>
const SONS=__SONS__,A=new AudioContext(),$=i=>document.getElementById(i),buf={};let on=[];
const stop=()=>{on.forEach(s=>{try{s.stop()}catch(e){}});on=[]};
async function joue(s,quand=0,vite=1,boucle=false){await A.resume();
 buf[s.nom]??=await A.decodeAudioData(Uint8Array.from(atob(s.data),c=>c.charCodeAt(0)).buffer);
 const n=A.createBufferSource(),g=A.createGain();n.buffer=buf[s.nom];n.playbackRate.value=vite;n.loop=boucle;g.gain.value=$('vol').value;let x=n;
 if($('tel').checked)for(let i=0;i<2;i++){const f=A.createBiquadFilter();f.type='highpass';f.frequency.value=350;x.connect(f);x=f}
 if($('tel').checked){g.channelCount=1;g.channelCountMode='explicit'}
 x.connect(g).connect(A.destination);n.start(A.currentTime+quand);on.push(n)}
for(const s of SONS){const d=document.createElement('div');d.className='s';const h=document.createElement('b'),p=document.createElement('p');
 h.textContent=s.nom;p.textContent=`${s.dit} (${s.duree} s)`;d.append(h,p);
 const b=(t,c,f)=>{const e=document.createElement('button');e.textContent=t;e.className=c;e.onclick=()=>{stop();f()};d.append(e)};
 b(s.boucle?'Écouter en boucle':'Écouter','',()=>joue(s,0,1,s.boucle));
 if(!s.boucle)b('8 fois de suite','b',()=>{for(let i=0;i<8;i++)joue(s,i*Math.max(.35,s.duree*.4),.94+Math.random()*.12)});
 $('l').append(d)}
$('stop').onclick=stop;</script></html>"""


def main(sons, script):  # sons : { "Nom": dict(f=fonction, dit="ce qu'on entend", pic=moment du choc, boucle=True) } ; seul f est obligatoire
    args = sys.argv[1:]
    vers = args.pop(args.index("--vers") + 1) if "--vers" in args else os.path.join(os.path.dirname(os.path.abspath(script)), "essais")
    noms = [a for a in args if not a.startswith("--")] or list(sons)
    inconnus = [n for n in noms if n not in sons]
    if inconnus:
        sys.exit(f"inconnu : {', '.join(inconnus)} ; au choix : {', '.join(sons)}")
    os.makedirs(vers, exist_ok=True)
    page = []
    for nom in noms:
        s = sons[nom]
        rng.bit_generator.state = np.random.default_rng(sum(ord(c) * (i + 1) for i, c in enumerate(nom))).bit_generator.state
        boucle = s.get("boucle", False)
        y = finir(s["f"](), boucle)
        m, fichier = mesure(y), ecrire(y, os.path.join(vers, nom))
        print(ligne(nom, m), f" {os.path.getsize(fichier) // 1024} Ko")
        for a in alertes(y, m, s.get("pic"), boucle):
            print("    ATTENTION", a)
        if "--sans-page" not in args:
            image(y, os.path.join(vers, nom + ".png"))
            page.append(dict(nom=nom, dit=s.get("dit", ""), duree=round(m["duree"], 2), boucle=boucle, data=base64.b64encode(open(fichier, "rb").read()).decode()))
    if page:
        with open(os.path.join(vers, "ecouter.html"), "w", encoding="utf-8") as f:
            f.write(PAGE.replace("__SONS__", json.dumps(page).replace("</", "<\\/")))
        print("à écouter :", os.path.join(vers, "ecouter.html"))


if __name__ == "__main__":
    for chemin in sys.argv[1:]:
        print(ligne(os.path.splitext(os.path.basename(chemin))[0], mesure(lire(chemin))))
