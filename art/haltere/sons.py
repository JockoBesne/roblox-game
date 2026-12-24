# Sons de l'arène libre, style dessin animé : python art/haltere/sons.py
# Les deux musiques, trop lourdes, ne sont pas dans git : relancer ce script.
# Faits ici de zéro, tous en do majeur pour s'accorder entre eux. Ecouter : art/haltere/ecouter.html
import os, wave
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


BEAT = .6  # 100 à la minute ; un squat = 2 temps, 1 en bonus (Config.Training.Free.Beat)
CHORDS = [(53, 57, 60, 64), (52, 55, 59, 62), (50, 53, 57, 60), (48, 52, 55, 59),
          (53, 57, 60, 64), (55, 59, 62, 65), (57, 60, 64, 67), (55, 59, 62, 65)]
BARS = 16


def kick(d=.34): x = t(d); return sweep(47 + 110 * np.exp(-x / .022)) * np.exp(-x / .12) + band(rng.standard_normal(len(x)), 1500, 6000) * np.exp(-x / .003) * .25
def hat(d, k): return band(rng.standard_normal(int(SR * d)), 6500, 13000) * np.exp(-t(d) / k)


def clap():
    x = t(.28); n = band(rng.standard_normal(len(x)), 900, 5200)
    e = sum(np.where(x >= o, np.exp(-(x - o) / .009), 0) for o in (0, .011, .023)) * .55 + np.where(x >= .03, np.exp(-(x - .03) / .07), 0)
    return n * e + sweep(190 + 0 * x) * np.exp(-x / .035) * .35


def bass(midi, d):  # grave rond, plus des harmoniques : on l'entend aussi sur un téléphone
    x = t(d + .05); f = hz(midi) * (1 + .5 * np.exp(-x / .012)); p = 2 * np.pi * np.cumsum(f) / SR
    pluck = np.exp(-x / .11)
    s = np.sin(p) + (.42 * np.sin(2 * p) + .30 * np.sin(3 * p) + .16 * np.sin(4 * p) + .1 * np.sin(5 * p)) * (.35 + .65 * pluck)
    return np.tanh(s * 1.3) * np.minimum(1, x / .004) * np.minimum(1, np.maximum(0, d + .05 - x) / .05) * np.exp(-x / 1.1)


def marimba(midi, d=.5):
    x = t(d); f = hz(midi)
    return (np.sin(2 * np.pi * f * x) * np.exp(-x / .13) + .35 * np.sin(8 * np.pi * f * x) * np.exp(-x / .025)) * np.minimum(1, x / .002)


# Basse : (temps, écart en demi-tons, durée en temps), deux mesures qui se répondent.
RIFF = [[(0, 0, .7), (.75, 0, .2), (1.5, 12, .35), (2, 0, .45), (2.75, 7, .2), (3.25, 12, .2), (3.5, 10, .4)],
        [(0, 0, .7), (.75, 0, .2), (1.5, 7, .35), (2, 0, .45), (2.5, 12, .2), (3, 7, .4), (3.5, 5, .2), (3.75, 7, .2)]]
TUNE = [[(0, 76), (.75, 79), (1.5, 76), (2.5, 72)], [(.5, 74), (1.25, 76), (2, 71)], [(0, 74), (.75, 77), (1.5, 74), (2.5, 69)], [(.5, 72), (1.25, 74), (2, 67), (3.5, 72)],
        [(0, 76), (.75, 79), (1.5, 81), (2.5, 84)], [(.5, 83), (1.25, 79), (2, 74)], [(0, 76), (.75, 79), (1.5, 76), (2.25, 74), (3, 72)], [(.5, 74), (1.5, 71), (2.5, 67)]]


def music(hot):  # stéréo ; `hot` : la couche en plus des bonus et de la furie, jouée en même temps que l'autre
    out = np.zeros((2, int(round(SR * BEAT * 4 * BARS)))); duck = np.ones(out.shape[1])

    def put(bus, at, s, pan=0, v=1.0):  # doubles-croches faibles un peu en retard : ça balance
        at += .16 * BEAT / 4 if abs((at * 4) % 2 - 1) < .01 else 0
        for c in (0, 1): add(bus[c], at * BEAT, s * v * np.sqrt((1 + (pan if c else -pan)) / 2), True)
    soft = np.zeros_like(out)
    for b in range(BARS):
        c = CHORDS[b % 8]; at = b * 4; root = c[0] - 12 if c[0] < 55 else c[0] - 24
        for k in (0, 1, 2, 3) if hot else (0, 2, 2.75) if b % 2 else (0, 1.75, 2):
            put(out, at + k, kick(), 0, .5 if hot else .95 if k in (0, 2) else .6)
            i = int((at + k) * BEAT * SR); n = int(.22 * SR); ix = (i + np.arange(n)) % len(duck)
            duck[ix] = np.minimum(duck[ix], .35 + .65 * np.linspace(0, 1, n) ** 1.5)
        for k in (1, 3): put(out, at + k, clap(), .05, .34)
        if hot:
            for k in range(4): put(out, at + k + .5, hat(.22, .07), .2, .34)
            for k, st, d in RIFF[b % 2]: put(out, at + k, np.tanh(band(bass(root + st + 12, d * BEAT), 150, 2600) * 2), 0, .15)
            ar = [m + 24 for m in c] + [c[2] + 24]
            for k in range(16): put(soft, at + k / 4, bell(ar[(k * 3 + b) % 5], .5), .6 * (-1) ** k, .13 if k % 4 else .19)
            for m in c[1:]: put(soft, at + .5, marimba(m + 12, .4), -.3, .16); put(soft, at + 2.5, marimba(m + 12, .4), .3, .16)
            if b % 8 == 7:
                for k in range(8): put(out, at + 2 + k / 4, clap(), 0, .10 + .035 * k)
            continue
        for k in range(16): put(out, at + k / 4, hat(.06, .010 if k % 2 else .018), .35 if k % 2 else -.2, (.09, .05, .17, .06)[k % 4])
        for k, st, d in RIFF[b % 2]: put(out, at + k, bass(root + st, d * BEAT), 0, .50)
        x = t(4.4 * BEAT)
        for q, m in enumerate(c):
            f = hz(m); w = sum(np.sin(2 * np.pi * f * h * z * x + h) / h ** 2.1 for h in (1, 2, 3) for z in (.997, 1.003))
            put(soft, at, w * np.minimum(1, x / .12) * np.minimum(1, np.maximum(0, x[-1] - x) / .4), (-.5, .5, -.25, .25)[q], .06)
        for k in (.75, 1.5, 2.75, 3.5):  # accords piqués, à contretemps
            for m in c[1:]: put(soft, at + k, marimba(m + 12, .3), .35, .075)
        for k, m in TUNE[b % 8]:
            if b < 8 or b % 2 == 0: put(soft, at + k, marimba(m), -.15, .26); put(soft, at + k + .75, marimba(m), .5, .07)
            else: put(soft, at + k, bell(m, .9), .15, .2)
    out += soft * duck  # tout respire avec la grosse caisse
    return np.stack([np.tanh(band(o, 32, 14000) * 1.1) for o in out])


def levee():  # la goutte, et un coup rond dessous
    o = np.zeros(int(SR * .3)); add(o, 0, blop(72)); add(o, 0, boom(.28, 150, 62) * .9)
    return o


WAVES = {"Levee": (levee(), .75), "Bouton": (pop(), .7), "Bonus": (bonus(), .85), "Niveau": (level(), .85),
         "Musique": (music(False), .8), "MusiqueBonus": (music(True), .6)}
for name, (s, peak) in WAVES.items():
    s = np.atleast_2d(s / np.abs(s).max() * peak)
    if not name.startswith("Musique"):
        s = s[:, :s.shape[1] - np.argmax(np.abs(s[0, ::-1]) > .003)]; k = min(s.shape[1], int(.02 * SR)); s[:, -k:] *= np.linspace(1, 0, k)
    with wave.open(f"{HERE}/{name}.wav", "wb") as w:
        w.setnchannels(len(s)); w.setsampwidth(2); w.setframerate(SR); w.writeframes((s.T * 32767).astype("<i2").tobytes())
    low = (band(s[0], 1, 150) ** 2).sum() / (s[0] ** 2).sum()
    print(f"{name:13} {s.shape[1] / SR:.2f} s, graves {100 * low:.0f} %, niveau {np.sqrt((s ** 2).mean()):.3f}")
