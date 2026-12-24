# Sons de l'arène libre, style dessin animé : python art/haltere/sons.py
# Faits ici de zéro, tous en do majeur pour s'accorder entre eux. Ecouter : art/haltere/ecouter.html
import base64, os, wave
import numpy as np
SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(5)


def t(d): return np.arange(int(SR * d)) / SR
def hz(midi): return 440 * 2 ** ((midi - 69) / 12)
def sweep(f): return np.sin(2 * np.pi * np.cumsum(f) / SR)


def band(s, lo, hi):
    f = np.fft.rfftfreq(len(s), 1 / SR)
    return np.fft.irfft(np.fft.rfft(s) / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4), len(s))


def add(out, at, s, loop=False):
    i = int(at * SR)
    if loop:  # ce qui dépasse revient au début : boucle sans couture
        np.add.at(out, (i + np.arange(len(s))) % len(out), s)
    else:
        n = min(len(s), len(out) - i); out[i:i + n] += s[:n]


def room(s, size, wet):
    x = t(size)
    ir = band(rng.standard_normal(len(x)) * np.exp(-x / (size / 5)), 300, 5000); ir /= np.sqrt((ir ** 2).sum())
    n = len(s) + len(ir)
    return np.pad(s, (0, n - len(s))) + wet * np.fft.irfft(np.fft.rfft(s, n) * np.fft.rfft(ir, n), n)


def blop(midi, d=.16):  # goutte : la note glisse vers le haut
    x = t(d); f = hz(midi) * (.62 + .5 * np.minimum(1, x / .07))
    p = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(p) + .18 * np.sin(2 * p)) * np.minimum(1, x / .004) * np.exp(-x / .045)


def bell(midi, d=1.0):
    x = t(d); f = hz(midi)
    return (np.sin(2 * np.pi * f * x) * np.exp(-x / (d * .28)) + .3 * np.sin(4 * np.pi * f * x) * np.exp(-x / (d * .12))) * np.minimum(1, x / .004)


def boom(d, f0, f1):
    x = t(d); return sweep(f1 + (f0 - f1) * np.exp(-x / .06)) * np.minimum(1, x / .003) * np.exp(-x / (d * .3))


def whoosh(d, dark, peak):
    x = t(d); n = rng.standard_normal(len(x))
    lo, hi = band(n, 60, dark), band(n, 300, dark * 6)
    u = x / d
    return (lo * 1.6 * np.exp(-u * 3) + hi * .5 * np.exp(-u * 9)) * np.minimum(1, u / peak)


def bonus():
    o = np.zeros(int(SR * 1.1))
    add(o, 0, whoosh(.9, 500, .015) * .55); add(o, 0, boom(.7, 170, 46) * 1.1)
    for i, m in enumerate((72, 76, 79, 84)): add(o, .03 + i * .045, bell(m, .7) * .22)
    return room(o, .5, .2)


def pop():
    o = np.zeros(int(SR * .3)); add(o, 0, blop(84, .12)); add(o, .07, blop(91, .14) * .8)
    return o


def level():
    o = np.zeros(int(SR * 2.4)); add(o, 0, whoosh(.5, 900, .8) * .3)
    for i, m in enumerate((60, 64, 67, 72, 76, 79)): add(o, .08 * i, bell(m, .8) * .4); add(o, .08 * i, blop(m) * .3)
    add(o, .5, boom(1.1, 180, 44) * 1.1); add(o, .5, whoosh(1.0, 700, .02) * .4)
    for m in (72, 76, 79, 84, 88): add(o, .52, bell(m, 1.8) * .3)
    return room(o, .8, .28)


def music():  # 8 mesures à 84 à la minute : accords ronds, basse douce, petite mélodie en gouttes
    beat = 60 / 84; out = np.zeros(int(round(SR * beat * 32)))
    chords = [(53, 57, 60, 64), (52, 55, 59, 62), (50, 53, 57, 60), (48, 52, 55, 59),
              (53, 57, 60, 64), (55, 59, 62, 65), (52, 55, 59, 62), (57, 60, 64, 67)]
    tune = [(0, 76), (1.5, 79), (2.5, 77), None, (0, 74), (1.5, 72), None, (0, 77), (1, 76), (2.5, 72), None, (.5, 74), (2, 67), None,
            (0, 76), (1.5, 79), (2.5, 84), None, (0, 83), (2, 79), None, (0, 79), (1.5, 76), (2.5, 74), None, (0, 72), (2, 76)]
    for b, c in enumerate(chords):
        at = b * 4 * beat; x = t(4.6 * beat)
        for m in c:
            f = hz(m); w = sum(np.sin(2 * np.pi * f * h * k * x + h) / h ** 2.2 for h in (1, 2, 3) for k in (.998, 1.002))
            add(out, at, w * np.minimum(1, x / .35) * np.minimum(1, np.maximum(0, x[-1] - x) / .7) * .085, True)
        for k, v in ((0, 1), (2.5, .6)):
            y = t(1.6 * beat); f = hz(c[0] - 12)
            add(out, at + k * beat, np.sin(2 * np.pi * f * y) * np.minimum(1, y / .015) * np.exp(-y / .5) * .3 * v, True)
        for k in range(8):  # balancement très léger
            add(out, at + k * beat / 2, band(rng.standard_normal(int(SR * .05)), 4000, 9000) * np.exp(-t(.05) / .012) * (.03 if k % 2 else .015), True)
    b = 0
    for n in tune:
        if n is None: b += 1; continue
        add(out, (b * 4 + n[0]) * beat, bell(n[1], 1.4) * .15, True); add(out, (b * 4 + n[0] + .75) * beat, bell(n[1], 1.2) * .05, True)
    return band(out, 40, 7000)


WAVES = {"Levee": (blop(72), .7), "Bouton": (pop(), .7), "Bonus": (bonus(), .85), "Niveau": (level(), .85), "Musique": (music(), .6)}
data = {}
for name, (s, peak) in WAVES.items():
    s = s / np.abs(s).max() * peak
    if name != "Musique":
        s = s[:len(s) - np.argmax(np.abs(s[::-1]) > .003)]; k = min(len(s), int(.02 * SR)); s[-k:] *= np.linspace(1, 0, k)
    with wave.open(f"{HERE}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((s * 32767).astype("<i2").tobytes())
    data[name] = base64.b64encode(open(f"{HERE}/{name}.wav", "rb").read()).decode()
    print(f"{name:8} {len(s) / SR:.2f} s")
open(f"{HERE}/ecouter.html", "w", encoding="utf8").write("""<!DOCTYPE html><html lang=fr><meta charset=utf-8><title>Sons de l'haltère</title>
<style>body{font:18px system-ui;background:#17131f;color:#f4effa;max-width:560px;margin:40px auto;padding:0 20px}button{display:block;width:100%;margin:10px 0;padding:16px;border:0;border-radius:12px;background:#4a2f86;color:#fff;font:inherit;text-align:left;cursor:pointer}button:hover,button:focus-visible{background:#6a45bd}.k{background:#8a5a12}.k:hover,.k:focus-visible{background:#b3761a}p{color:#b9aecb}</style>
<h1>Sons de l'haltère</h1><p>Le bouton orange joue tout ensemble, comme dans le jeu.</p><button class=k id=all>Écouter 20 secondes de jeu</button><button class=k id=stop>Tout arrêter</button>
<button data-s=Levee>Une levée</button><button data-s=Bouton>Le bouton apparaît</button><button data-s=Bonus>Clic : l'explosion</button><button data-s=Niveau>Nouvel haltère</button><button data-s=Musique>Musique de fond</button>
<script>const D=""" + repr(data) + """,V={Levee:.45,Bouton:.5,Bonus:.7,Niveau:.7,Musique:.35},N=[0,4,7,9,7,4,2,-3];let on=[],tm=[];
const play=(k,r=1)=>{const a=new Audio('data:audio/wav;base64,'+D[k]);a.volume=V[k];a.preservesPitch=false;a.playbackRate=r;a.play();on.push(a)};
const stop=()=>{on.forEach(a=>a.pause());tm.forEach(clearTimeout);on=[];tm=[]};document.getElementById('stop').onclick=stop;
document.querySelectorAll('[data-s]').forEach(b=>b.onclick=()=>play(b.dataset.s));
document.getElementById('all').onclick=()=>{stop();play('Musique');let i=0,s=700;while(s<20000){const fast=(s>6000&&s<8500)||s>16000&&s<18500;const n=N[i++%8];tm.push(setTimeout(()=>play('Levee',2**(n/12)),s));s+=fast?500:1000}
for(const x of [4000,14000])tm.push(setTimeout(()=>play('Bouton'),x));for(const x of [6000,16000])tm.push(setTimeout(()=>play('Bonus'),x));tm.push(setTimeout(()=>play('Niveau'),18600))};</script></html>""")
