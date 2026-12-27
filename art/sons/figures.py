# Sons des styles de figures rares et plus (#160), joués à chaque esquive en figure (Sounds.figure), fabriqués par calcul :
# rien n'est emprunté. Moins de 0,5 s, et moins forts que les balles (volume dans Config.Sounds.FigureStyles).
#   python art/sons/figures.py [noms…]   (il faut numpy et ffmpeg) ; sortie : art/sons/figures/*.ogg
import os, subprocess, sys
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "figures")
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


SOUNDS = {
    # paume qui claque, peau de tambour, note claire
    "MartialSpirit": lambda: mix(0.45, (0, glide(0.3, 240, 70, 0.07)), (0, noise(0.05, 900, 5000) * np.exp(-time(0.05) / 0.008) * 0.8), (0, swish(0.14, 700, 3000) * 0.5), (0.02, bell(note(19), 0.4, 0.13, 0.35))),
    # trois notes de harpe et un frisson
    "PrimaDonna": lambda: mix(0.49, *[(0.045 * i, bell(note(s), 0.36, 0.14, 0.6), -0.5 + 0.5 * i) for i, s in enumerate((12, 19, 28))], (0.09, noise(0.3, 6000, 12000) * np.exp(-time(0.3) / 0.07) * 0.12)),
    # l'espace qui se plie : ça remonte puis ça tombe
    "ZeroGravity": lambda: mix(0.48, (0, (glide(0.4, 900, 150, 0.14, 0.1) + 0.6 * glide(0.4, 912, 152, 0.14, 0.1)) * 0.7, -0.3), (0, glide(0.3, 200, 1300, 0.08, 0.12) * 0.35, 0.4), (0.06, bell(note(26), 0.4, 0.15, 0.25))),
    # cuivres « ta ! », cymbale, trois mains qui applaudissent
    "Showstopper": lambda: mix(0.49, *[(0, saw(note(s), 0.36, 0.008, 0.13, 0.9) * 0.5) for s in (-12, 0, 4, 7)], (0, noise(0.45, 5000, 14000) * np.exp(-time(0.45) / 0.11) * 0.35), *[(a, noise(0.06, 900, 3200) * np.exp(-time(0.06) / 0.01) * 0.5) for a in (0.02, 0.13, 0.2)]),
    # une gerbe d'eau, une glissade vers le haut
    "SkySurfer": lambda: mix(0.49, (0, swish(0.4, 500, 7000, 0.12) * 0.9), (0, glide(0.3, 380, 1150, 0.1, 0.09) * 0.5), *[(0.05 + 0.4 * rng.random() ** 1.5, glide(0.04, 1400 + 1800 * rng.random(), 2600 + 1500 * rng.random(), 0.012, 0.02) * 0.25, rng.uniform(-0.8, 0.8)) for _ in range(14)], (0.03, bell(note(24), 0.35, 0.12, 0.3))),
    # trois griffes qui fendent l'air, un grondement bref
    "TigerInstinct": lambda: mix(0.49, *[(0.045 * i, swish(0.12, 1600 - 250 * i, 8500 - 1200 * i, 0.25) * 1.1) for i in range(3)], *[(0.045 * i + 0.03, ring(0.15, [2900 - 300 * i, 4700 - 300 * i], [0.03, 0.02], [0.4, 0.3]), -0.4 + 0.4 * i) for i in range(3)],
                                (0.08, band(np.tanh(5 * saw(74, 0.4, 0.03, 0.2, 3) * (0.65 + 0.35 * np.sin(2 * np.pi * 27 * time(0.4)))), 60, 1100) * 0.75)),
    # une cloche noire, une lame, un souffle grave
    "TotalEclipse": lambda: mix(0.49, (0, glide(0.45, 130, 34, 0.16) * 1.2), (0, bell(note(-11), 0.45, 0.2, 0.5)), (0, bell(note(-5), 0.45, 0.17, 0.4)), (0, ring(0.4, [3150, 4420, 6010], [0.12, 0.08, 0.05], [0.3, 0.25, 0.15])), (0, swish(0.16, 1200, 7000, 0.15) * 0.7), (0.02, noise(0.4, 70, 500) * np.exp(-time(0.4) / 0.12) * 0.6)),
}


def save(name, y):
    y = np.tanh(y / np.abs(y).max() * 1.25)
    fade = int(SR * 0.09)
    y[:, -fade:] *= np.linspace(1, 0, fade) ** 2
    y *= 0.8 / np.abs(y).max()
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "6", path], input=(y.T * 32767).astype("<i2").tobytes(), check=True)
    f = np.fft.rfftfreq(y.shape[1], 1 / SR)
    p = (np.abs(np.fft.rfft(y.mean(0))) ** 2)
    print(f"{name:14} {y.shape[1] / SR:4.2f} s  {os.path.getsize(path) // 1024} Ko  moyenne {20 * np.log10(np.sqrt((y ** 2).mean())):.0f} dB  centre {(f * p).sum() / p.sum():.0f} Hz")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or SOUNDS:
        rng = np.random.default_rng(160 + sum(map(ord, name)))
        save(name, SOUNDS[name]())
