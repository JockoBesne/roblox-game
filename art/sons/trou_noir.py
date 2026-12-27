# Sons du trou noir entre deux arènes (Controllers/Transition), fabriqués par calcul : rien n'est emprunté.
#   "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" art/sons/trou_noir.py   (numpy et ffmpeg) ; sortie : art/sons/trou-noir/*.ogg
# Calés sur Config.Round.TransitionDuration (3 s) et sur les moments de Controllers/BlackHole : changer les deux ensemble.
# Les graves seuls ne sortent pas d'un téléphone : chaque son garde de la matière entre 150 et 800 Hz.
import os, subprocess
import numpy as np
import emotes
from emotes import SR, band, forme, glide, mix, noise, ring, time

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "trou-noir")
AVALE = 2.0  # le joueur entre dans la boule (PULL_AT + PULL_FOR)
NOIR = 1.38  # l'écran devient noir, compté depuis le départ de la plongée (DIVE_AT)
IRIS = 0.9  # l'écran se rouvre (IRIS_FOR)


def vent(d, hauteur, largeur=0.7):  # souffle dont la hauteur bouge : hauteur(t) en Hz
    c = np.log2(hauteur(time(d)))
    return sum(noise(d, 2**k / 1.25, 2**k * 1.25) * 2 ** ((9 - k) / 2) * np.exp(-(((c - k) / largeur) ** 2)) for k in np.arange(5.5, 13.6, 0.5))


def tourne(x, tours):  # le son passe d'une oreille à l'autre ; tours(t) : tours faits depuis le début
    a = (0.6 * np.sin(2 * np.pi * tours(np.arange(x.shape[-1]) / SR)) + 1) * np.pi / 4
    return x * np.stack([np.cos(a), np.sin(a)]) * 1.2


def salle(x, longueur, part):  # écho d'une grande salle
    n = x.shape[1] + int(SR * longueur)
    queue = noise(longueur, 60, 2200) * np.exp(-6 * time(longueur) / longueur)
    queue /= np.sqrt((queue**2).sum(1, keepdims=True))
    return x + part * np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(queue, n), n)[:, : x.shape[1]]


def grondement():  # il surgit, gronde de plus en plus fort et tourne de plus en plus vite
    d = 3.0
    t = time(d)
    tours = lambda u: 0.5 * u + 0.35 * u**2
    phase = 2 * np.pi * np.cumsum(2 ** (0.9 * (t / d) ** 1.5)) / SR
    basse = np.tanh(2.2 * sum(a * np.sin(f * phase) for f, a in ((41, 1), (61.7, 0.7), (82.4, 0.6), (123.5, 0.45))))
    basse = basse * (1 - 0.3 * (0.5 + 0.5 * np.sin(2 * np.pi * (5 * t + 1.6 * t**2))))  # le disque bat
    parts = [
        (0, forme(np.stack([basse, basse]), (0, 0), (0.08, 0), (0.3, 0.35), (1.2, 0.45), (2.6, 1), (2.8, 0.9), (d, 0)) * 0.8),
        (0, tourne(forme(vent(d, lambda u: 220 * 2 ** (2.6 * (u / d) ** 1.3)), (0, 0), (0.2, 0.15), (1.2, 0.4), (2.6, 1), (d, 0)), tours) * 0.5),
        (0.06, glide(0.9, 210, 42, 0.3, 0.12) * 0.75),  # il s'ouvre
        (0.06, noise(0.6, 90, 1100) * np.exp(-time(0.6) / 0.12) * 0.4),
        (AVALE - 0.22, forme(glide(0.4, 620, 95, 0.3, 0.13), (0, 0), (0.16, 1), (0.4, 0)) * 0.45),  # le joueur est avalé
    ]
    for _ in range(26):  # morceaux du sol qui s'arrachent et s'entrechoquent
        at, f = 0.25 + 1.7 * emotes.rng.random() ** 1.2, emotes.rng.uniform(240, 900)
        parts.append((at, ring(0.12, [f, f * 1.7, f * 2.6], [0.03, 0.02, 0.012], [1, 0.6, 0.35]) * emotes.rng.uniform(0.08, 0.3), emotes.rng.uniform(-0.8, 0.8)))
    return salle(mix(d, *parts), 1.0, 0.25)


def souffle():  # la plongée : il monte, passe d'un coup, puis tout est étouffé
    d = NOIR + 0.45
    monte = lambda u: 260 * 2 ** (4.3 * np.clip(u / NOIR, 0, 1) ** 1.8 - 5.5 * np.clip((u - NOIR) / 0.3, 0, 1))
    air = forme(vent(d, monte, 0.9), (0, 0), (0.5, 0.12), (1.0, 0.45), (NOIR, 1), (NOIR + 0.1, 0.5), (d, 0))
    t = time(d)
    ton = np.sin(2 * np.pi * np.cumsum(monte(t) * 0.35) / SR) * 0.35
    ton = forme(np.stack([ton, ton]), (0, 0), (0.7, 0.1), (NOIR, 1), (NOIR + 0.2, 0.3), (d, 0))
    return tourne(air + ton * 0.6, lambda u: 0.9 * u**2)


def boom():  # de l'autre côté : coup sourd, puis l'air s'ouvre avec l'écran
    d = 2.6
    t = time(d)
    coup = np.tanh(2.0 * (glide(d, 130, 36, 0.5, 0.09) + 0.5 * glide(d, 260, 73, 0.3, 0.09)))
    roule = noise(d, 35, 420) * np.exp(-t / 0.42) * (1 + 0.4 * np.sin(2 * np.pi * 6 * t))
    air = forme(vent(d, lambda u: 300 * 2 ** (2.4 * np.clip(u / IRIS, 0, 1) ** 2)), (0, 0.1), (IRIS * 0.5, 0.2), (IRIS, 1), (1.5, 0.35), (d, 0))
    return salle(mix(d, (0, coup * 1.2), (0, roule * 1.1), (0, air * 0.32)), 1.6, 0.35)


SOUNDS = {"HoleRumble": grondement, "HoleWhoosh": souffle, "HoleBoom": boom}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, make in SOUNDS.items():
        emotes.rng = np.random.default_rng(72 + sum(map(ord, name)))  # chaque son se refabrique pareil
        y = band(make(), 28, 16000)
        y = np.tanh(y / np.abs(y).max() * 1.4)
        fin = int(SR * 0.06)
        y[:, -fin:] *= np.linspace(1, 0, fin) ** 2
        y *= 0.8 / np.abs(y).max()
        path = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "6", path], input=(y.T * 32767).astype("<i2").tobytes(), check=True)
        petit = band(y, 350, 16000)  # à peu près ce qu'en rend un téléphone
        print(f"{name:11} {y.shape[1] / SR:4.2f} s  {os.path.getsize(path) // 1024} Ko  moyenne {20 * np.log10(np.sqrt((y**2).mean())):.0f} dB, sur téléphone {20 * np.log10(np.sqrt((petit**2).mean())):.0f} dB")
