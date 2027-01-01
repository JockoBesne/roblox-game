# Sons des emotes rares et plus (#160), fabriqués par calcul : rien n'est emprunté. Chaque son suit la ligne de temps de son
# emote (repères de art/emotes/gestes.py) : il démarre au temps écrit dans DEPART et n'a donc besoin que d'un seul lancement.
#   python art/sons/emotes.py [noms…]   (il faut numpy et ffmpeg) ; sortie : art/sons/emotes/*.ogg
import os, subprocess, sys
from multiprocessing import Pool
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "emotes")
rng = np.random.default_rng(160)


def note(s):  # demi-tons au-dessus du ré 4
    return 293.66 * 2 ** (s / 12)


def time(d):
    return np.arange(int(SR * d)) / SR


def band(x, lo, hi):
    n = x.shape[-1]
    f = np.fft.rfftfreq(2 * n, 1 / SR) + 1e-9
    return np.fft.irfft(np.fft.rfft(x, 2 * n) / np.sqrt(1 + (lo / f) ** 4) / np.sqrt(1 + (f / hi) ** 4), 2 * n)[..., :n]


def noise(d, lo, hi):
    return band(rng.standard_normal((2, int(SR * d))), lo, hi) * 2


def glide(d, f0, f1, decay, curve=0.08):  # ton qui glisse de f0 à f1
    t = time(d)
    return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / curve)) / SR) * np.exp(-t / decay) * (1 - np.exp(-t / 0.002))


def ring(d, freqs, decays, amps):  # objet frappé
    t = time(d)
    return sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / q) for f, q, a in zip(freqs, decays, amps)) * (1 - np.exp(-t / 0.0006))


def bell(f, d, decay, amp=1.0):
    return amp * ring(d, [f, 2 * f, 2.76 * f, 5.4 * f], [decay, decay * 0.6, decay * 0.4, decay * 0.2], [1, 0.35, 0.3, 0.12])


def saw(f, d, attack, decay, bright):  # cuivre : harmoniques qui s'ouvrent à l'attaque
    t = time(d)
    return sum(np.sin(2 * np.pi * f * k * t * (1 + 0.001 * np.sin(31 * t))) / k * np.exp(-k * t / bright) for k in range(1, 14)) * np.exp(-t / decay) * (1 - np.exp(-t / attack))


def swish(d, lo, hi, peak=0.35):  # l'air fendu
    t = np.linspace(0, 1, int(SR * d))
    return noise(d, lo, hi) * np.where(t < peak, (t / peak) ** 2, ((1 - t) / (1 - peak)) ** 2)


def mix(d, *parts):  # (moment, son, côté de -1 à 1)
    y = np.zeros((2, int(SR * d)))
    for at, x, *p in parts:
        a = ((p[0] if p else 0) + 1) * np.pi / 4
        x = np.stack([x * np.cos(a), x * np.sin(a)]) * 1.2 if x.ndim == 1 else x
        i = int(SR * at)
        m = min(x.shape[1], y.shape[1] - i)
        y[:, i:i + m] += x[:, :m]
    return y


# ------------------------------------------------------------------ au-dessus des outils communs avec art/sons/figures.py
def forme(x, *points):  # volume dessiné : (moment, volume)…
    t, v = zip(*points)
    return x * np.interp(np.arange(x.shape[-1]) / SR, t, v)


def boum(d=1.6, force=1.0):  # explosion : coup, souffle, grondement qui roule
    t = time(d)
    roule = noise(d, 30, 380) * np.exp(-t / (d * 0.24)) * (1 + 0.5 * np.sin(2 * np.pi * 7 * t + 3 * np.sin(5 * t)))
    return np.tanh((glide(d, 150, 32, d * 0.2) * 1.6 + roule * 1.5 + noise(d, 500, 6000) * np.exp(-t / 0.07) * 1.1) * 1.4 * force)


def nappe(d, notes, monte=0.6):  # choeur lointain : voix légèrement désaccordées
    t = time(d)
    y = sum(np.sin(2 * np.pi * note(s) * (1 + c) * t + rng.uniform(0, 6) + 0.6 * np.sin(2 * np.pi * (4.6 + c * 90) * t)) / k for s in notes for c in (-0.004, 0, 0.0035) for k in (1,)) + band(rng.standard_normal(len(t)), 500, 1400) * 0.5
    return forme(y / len(notes) / 3, (0, 0), (monte, 1), (d * 0.6, 0.8), (d, 0))


def corde(s, d=1.6, amp=1.0):  # corde pincée (koto)
    f, t = note(s), time(d)
    y = sum(np.sin(2 * np.pi * f * k * (1 + 0.0002 * k * k) * t * (1 + 0.004 * np.exp(-t / 0.03))) / k ** 1.1 * abs(np.sin(np.pi * k * 0.17)) * np.exp(-t * k ** 0.7 / (0.55 * d)) for k in range(1, 12))
    return amp * y * (1 - np.exp(-t / 0.001))


def cloche(s, d=0.3):  # cloche à vache des morceaux de phonk : deux notes carrées
    t = time(d)
    f = note(s)
    return band(np.sign(np.sin(2 * np.pi * f * t)) + np.sign(np.sin(2 * np.pi * f * 1.48 * t)), 400, 5200) * np.exp(-t / 0.085) * 0.5


def crepite(d, n, lo=1500, hi=9000):  # électricité, braises : petits claquements au hasard
    y = np.zeros((2, int(SR * d)))
    for _ in range(n):
        c = noise(0.03, lo, hi) * np.exp(-time(0.03) / rng.uniform(0.001, 0.006)) * rng.uniform(0.2, 1)
        i = int(rng.random() * (y.shape[1] - c.shape[1]))
        y[:, i:i + c.shape[1]] += c
    return y


def fermer(y):  # boucle sans clic : la fin se fond dans le début
    n = int(SR * 0.25)
    k = np.linspace(0, 1, n)
    y[:, :n] = y[:, :n] * k + y[:, -n:] * (1 - k)
    return y[:, :-n]


def aura_farmer():  # 4 s à 120 à la minute : grosse caisse saturée, basse, cloche ; mélodie à nous
    kick = lambda: np.tanh(glide(0.42, 190, 43, 0.15, 0.03) * 5) * 0.8
    parts = [(b / 2, kick()) for b in (0, 1.5, 2, 4, 5.5, 6, 7.5)]
    parts += [(b / 2, noise(0.16, 900, 7000) * np.exp(-time(0.16) / 0.035) * 0.55) for b in (1, 3, 5, 7)]
    parts += [(b / 4, noise(0.05, 7000, 14000) * np.exp(-time(0.05) / 0.01) * (0.3 if b % 2 else 0.16), 0.3) for b in range(16)]
    parts += [(b / 4, cloche(s) * (0.85 if b % 4 == 0 else 0.65), 0.15 - 0.3 * (b % 2)) for b, s in zip((0, 1, 3, 4, 6, 7, 8, 9, 11, 12, 13, 14, 15), (0, 0, 7, 5, 3, 0, 0, 0, 8, 7, 5, 3, -2))]
    parts += [(b / 2, np.tanh(3 * np.sin(2 * np.pi * note(s) * time(0.95))) * np.exp(-time(0.95) / 0.5) * 0.34) for b, s in ((0, -24), (2, -24), (4, -28), (6, -26))]
    y = mix(4.6, *parts)
    k = int(SR * 4)
    y[:, :y.shape[1] - k] += y[:, k:]  # les queues de la fin reviennent au début
    return y[:, :k]


def power_up():
    monte = np.cumsum(np.interp(time(3.1), (0, 3.1), (38, 120))) / SR
    grave = forme(np.tanh(3 * np.sin(2 * np.pi * monte)) * (0.75 + 0.25 * np.sin(2 * np.pi * 11 * time(3.1))), (0, 0), (0.5, 0.25), (2.9, 0.75), (3.05, 0))
    cri = sum(saw(note(s), 2.4, 0.02, 0.9, 5) for s in (-24, -17, -12, -5, 0)) * 0.42
    return mix(6.4, (0.46, boum(0.7, 0.7) * 0.6), (0.5, grave * 0.8), (0.6, forme(crepite(2.95, 90), (0, 0.1), (2.9, 0.9))), *[(t, boum(0.9, 0.8 + 0.2 * i) * (0.55 + 0.12 * i)) for i, t in enumerate((1.42, 2.25, 2.95))],
               *[(t, glide(0.5, 500 + 200 * i, 1500 + 300 * i, 0.16, 0.15) * 0.22) for i, t in enumerate((1.42, 2.25, 2.95))], (3.22, swish(0.36, 900, 6000, 0.95) * 0.7), (3.6, boum(2.6, 1.3) * 1.25), (3.6, cri), (3.62, forme(crepite(2.4, 110), (0, 1), (2.4, 0))), (3.6, nappe(2.7, (0, 7, 12), 0.1) * 0.5))


def power_loop():
    t = time(4.25)
    return fermer(np.tanh(2 * np.sin(2 * np.pi * 62 * t)) * 0.16 * (0.7 + 0.3 * np.sin(2 * np.pi * 0.5 * t)) + noise(4.25, 200, 1500) * 0.1 * (0.7 + 0.3 * np.sin(2 * np.pi * 1.0 * t)) + crepite(4.25, 26) * 0.45)


def dont_look():
    pas = lambda: noise(0.12, 60, 900) * np.exp(-time(0.12) / 0.022) * 0.45
    manche = lambda: swish(0.16, 1500, 6000, 0.3) * 0.22
    return mix(6.1, (0.6, ring(0.12, [2300, 3400, 5200], [0.012, 0.008, 0.005], [0.8, 0.5, 0.4])), (0.62, forme(noise(1.45, 3500, 12000), (0, 0.22), (0.1, 0.1), (1.35, 0.26), (1.43, 0))), (0.62, crepite(1.4, 40, 3000) * 0.4), *[(t, pas()) for t in (1.62, 2.05, 2.62, 3.4)],
               (1.9, swish(0.16, 300, 3000, 0.95) * 0.4), (2.05, boum(3.2, 1.4) * 1.3), (2.22, boum(1.6, 1) * 0.6, -0.5), (2.4, boum(1.5, 0.9) * 0.5, 0.5), (2.1, crepite(3.4, 70, 800, 5000) * 0.35), (4.3, boum(1.7, 1.1) * 0.75), (4.42, boum(1.5, 0.9) * 0.5), (4.32, manche()), (4.66, manche()),
               (5.1, saw(note(-24), 1.0, 0.02, 0.4, 2) * 0.35))


def feu():
    return fermer(noise(4.25, 60, 700) * 0.24 * (0.8 + 0.2 * np.sin(2 * np.pi * 1.5 * time(4.25))) + crepite(4.25, 75, 900, 6000) * 0.5)


def intouchable():  # départ à 0,65 s ; les balles se figent, puis repartent
    o = lambda t: t - 0.65
    fige = [(o(t) - 0.22 if t > 0.9 else 0, swish(0.24, 700, 5000, 0.93) * 0.7, x) for t, x in zip((0.95, 1.13, 1.28, 1.4, 1.5, 1.58), (0.2, -0.7, 0.7, -0.4, 0.5, 0))]
    verre = [(o(t), bell(note(s), 1.4, 0.4, 0.3), x) for t, s, x in zip((0.95, 1.13, 1.28, 1.4, 1.5, 1.58), (12, 14, 17, 19, 21, 24), (0.2, -0.7, 0.7, -0.4, 0.5, 0))]
    t = time(2.6)
    tension = forme(np.sin(2 * np.pi * 73 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 3 * t)) + 0.4 * np.sin(2 * np.pi * 147.5 * t), (0, 0), (0.6, 0.3), (2.4, 0.38), (2.55, 0))
    return mix(5.1, *fige, *verre, (o(1.6), tension), (o(4.18), glide(0.16, 700, 1900, 0.05, 0.05) * 0.6), (o(4.22), boum(1.3, 1.1) * 0.95), *[(o(4.22) + 0.02 * i, swish(0.5, 500, 5500 - 500 * i, 0.1) * 0.6) for i in range(3)], (o(4.24), bell(note(12), 1.2, 0.5, 0.35)), (o(4.24), bell(note(19), 1.2, 0.45, 0.25)))


def coupe():
    t = time(1.45)
    chute = np.sin(2 * np.pi * np.cumsum(np.interp(t, (0, 1.4), (1500, 420))) / SR) * np.interp(t, (0, 1.2, 1.4), (0, 0.22, 0))
    lame = ring(2.4, [3120, 4470, 6230, 8050], [0.7, 0.5, 0.3, 0.2], [0.4, 0.32, 0.22, 0.12])
    glisse = forme(noise(1.5, 2600, 9000) * (0.6 + 0.4 * np.sin(2 * np.pi * 23 * time(1.5))), (0, 0), (0.15, 0.16), (1.2, 0.13), (1.45, 0.02), (1.5, 0))
    clic = ring(0.25, [1850, 2950, 4900, 7600], [0.02, 0.016, 0.01, 0.006], [1, 0.8, 0.6, 0.4]) * 1.6 + ring(0.25, [310, 520], [0.03, 0.02], [0.8, 0.5])
    harpe = [(8.3 + 0.045 * i, corde(s, 1.5, 0.42), -0.8 + 0.13 * i) for i, s in enumerate((-12, -7, -5, 0, 2, 5, 7, 12, 14, 17, 19, 24))]
    return mix(11.8, (0.34, corde(-12, 1.8, 0.8)), (0.62, corde(-11, 1.8, 0.65)), (0.45, ring(0.2, [2400, 3900], [0.02, 0.015], [0.4, 0.3])), (0.9, chute), (0.9, forme(noise(1.45, 40, 260), (0, 0), (1.3, 0.9), (1.42, 0.2), (1.45, 0))), (2.08, glide(0.3, 90, 45, 0.08) * 0.6),
               (2.24, swish(0.26, 900, 11000, 0.25) * 0.62), (2.3, lame), (2.3, boum(0.9, 0.8) * 0.5), (2.6, forme(noise(2.6, 150, 600), (0, 0), (1.2, 0.09), (2.6, 0))), (3.92, swish(0.2, 1200, 8000, 0.4) * 0.35), (4.4, corde(0, 2, 0.4)), (4.95, glisse),
               (6.42, clic), (6.76, boum(1.2, 0.9) * 0.8), (6.74, swish(0.5, 300, 4000, 0.15) * 0.6), (7.4, boum(1.1, 1) * 0.8, -0.5), (7.46, boum(1.0, 0.9) * 0.7, 0.5), (8.29, swish(1.4, 1500, 9000, 0.12) * 0.35), *harpe, (9.1, corde(5, 2, 0.4)), (9.6, corde(3, 2, 0.4)), (10.2, corde(0, 1.5, 0.45)), (10.2, corde(-12, 1.5, 0.4)))


def echec():  # départ à 0,4 s : cloche de l'ordre, quatre pions d'un seul coup, le roi, un tintement, la chute, puis il s'assoit sur un accord sombre
    o = lambda t: t - 0.4
    pierre = lambda force, f=1.0: ring(0.7, [92 * f, 171 * f, 388 * f, 905 * f, 1720 * f], [0.12, 0.09, 0.05, 0.03, 0.02], [1.2, 0.9, 0.7, 0.5, 0.35]) * force
    cases = [(o(1.0) + 0.035 * i, bell(note(s), 0.5, 0.12, 0.16), -0.7 + 0.12 * i) for i, s in enumerate((-12, -7, -5, 0, 3, 7, 12, 15, 19, 24, 27, 31))]
    pions = [(o(t), pierre(0.5, f), x) for t, f, x in ((1.6, 1.25, -0.6), (1.6, 1.12, -0.8), (1.6, 1.0, 0.7), (1.6, 0.9, -0.2))]
    t = time(0.95)
    gemit = band(np.sin(2 * np.pi * np.cumsum(np.interp(t, (0, 0.95), (62, 120))) / SR) + 0.5 * rng.standard_normal(len(t)), 50, 700) * np.interp(t, (0, 0.8, 0.95), (0.03, 0.6, 0))
    morceaux = [(o(5.05) + d, pierre(v, f), x) for d, v, f, x in ((0.22, 0.6, 1.3, 0.5), (0.41, 0.5, 1.6, 0.2), (0.62, 0.45, 1.1, -0.4), (0.8, 0.35, 1.8, -0.2), (1.02, 0.5, 0.9, 0))]
    accord = sum(saw(note(s), 2.6, 0.02, 0.9, 3) for s in (-24, -17, -12, -9)) * 0.3
    return mix(8.4, (o(0.6), bell(note(12), 1.4, 0.5, 0.45)), (o(0.92), swish(0.2, 600, 6000, 0.6) * 0.5), (o(1.0), glide(0.6, 120, 44, 0.16) * 0.8), *cases, *pions, (o(2.0), swish(0.42, 200, 2400, 0.95) * 0.7), (o(2.42), boum(1.9, 1.2)), (o(2.42), pierre(1.3, 0.55)),
               (o(2.7), nappe(1.5, (-24, -17, -11), 0.7) * 0.7), (o(4.12), bell(note(31), 1.4, 0.45, 0.6)), (o(4.14), gemit), (o(4.98), boum(2.6, 1.4) * 1.25), (o(5.0), ring(1.0, [2600, 3900, 5400, 7300], [0.16, 0.12, 0.08, 0.05], [0.35, 0.3, 0.25, 0.2])), (o(5.02), crepite(1.4, 60, 900, 8000) * 0.6), *morceaux,
               (o(6.62), pierre(0.7, 0.8)), (o(6.62), accord), (o(6.62), bell(note(0), 1.8, 0.7, 0.3)), (o(6.74), bell(note(3), 1.8, 0.7, 0.25)))


SOUNDS = {
    # il se retourne, un « hmph » du nez, un éclat de verre
    "TooCool": lambda: mix(3.0, (0.7, swish(0.35, 500, 3000) * 0.4), (1.62, forme(band(saw(118, 0.32, 0.02, 0.2, 9), 180, 900) * 1.4 + noise(0.32, 700, 2600)[0] * 0.25, (0, 0), (0.05, 1), (0.16, 0.6), (0.32, 0))), (1.7, bell(note(36), 1.2, 0.35, 0.5)), (1.76, bell(note(43), 1.2, 0.3, 0.35), 0.3), (1.7, saw(note(-24), 0.8, 0.01, 0.25, 1) * 0.35)),
    # trois coups de trompe de supporter, le dernier tient
    "HypeHorn": lambda: mix(3.6, *[(t, forme(np.tanh(1.6 * sum(saw(note(s) * c, d, 0.018, 9, 40) for c in (0.994, 1, 1.007) for s in (n, n + 4)) * 0.4), (0, 0), (0.02, 1), (d - 0.06, 0.85), (d, 0)) * 0.8) for t, d, n in ((0.85, 0.24, -5), (1.2, 0.24, -5), (1.76, 1.2, 0))]),
    # départ à 0,8 s : ça gronde, l'oeil s'allume, tout éclate
    "VillainArc": lambda: mix(5.1, (0, nappe(3.2, (-24, -17, -11), 1.6) * 1.1), (1.08, ring(1.2, [2900, 4100, 5750], [0.3, 0.2, 0.12], [0.35, 0.3, 0.2])), (1.1, glide(0.9, 95, 38, 0.3) * 0.8), (1.7, swish(0.38, 400, 4500, 0.95) * 0.7), (2.06, boum(2.4, 1.2) * 1.1), (2.06, sum(saw(note(s), 2.2, 0.03, 0.7, 2.5) for s in (-24, -23, -12, -6)) * 0.34), (2.2, crepite(1.8, 40) * 0.5)),
    # il quitte le sol : un choeur, des notes de verre
    "AboveYou": lambda: mix(6.0, (0.3, swish(0.7, 200, 1800, 0.8) * 0.5), (0.82, glide(1.2, 60, 170, 0.5, 0.5) * 0.5), (0.8, nappe(5.1, (-12, -5, 0, 4, 11), 0.9) * 1.1), *[(1.0 + 0.16 * i, bell(note(s), 1.6, 0.5, 0.22), -0.6 + 0.3 * i) for i, s in enumerate((12, 16, 19, 23, 28))], (2.3, bell(note(31), 1.4, 0.4, 0.35))),
    "AuraFarmer": aura_farmer,
    "PowerUp": power_up,
    "PowerUpBoucle": power_loop,
    "DontLookBack": dont_look,
    "DontLookBackBoucle": feu,
    "Untouchable": intouchable,
    "CleanCut": coupe,
    "Checkmate": echec,
}


def save(name):
    global rng
    rng = np.random.default_rng(160 + sum(map(ord, name)))
    y = SOUNDS[name]()
    boucle = name.endswith("Boucle") or name == "AuraFarmer"
    y = np.tanh(y / np.abs(y).max() * 1.25)
    if not boucle:
        fade = int(SR * 0.09)
        y[:, -fade:] *= np.linspace(1, 0, fade) ** 2
    y *= (0.35 if name.endswith("Boucle") else 0.8) / np.abs(y).max()
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", path], input=(y.T * 32767).astype("<i2").tobytes(), check=True)
    p = np.abs(np.fft.rfft(y.mean(0))) ** 2
    return f"{name:19} {y.shape[1] / SR:5.2f} s {os.path.getsize(path) // 1024:4} Ko  moyenne {20 * np.log10(np.sqrt((y ** 2).mean())):.0f} dB  centre {(np.fft.rfftfreq(y.shape[1], 1 / SR) * p).sum() / p.sum():.0f} Hz"


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with Pool(5) as pool:
        print("\n".join(pool.imap(save, sys.argv[1:] or list(SOUNDS))))
