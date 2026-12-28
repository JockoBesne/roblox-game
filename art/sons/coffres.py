# Sons de l'ouverture des coffres (issue #172, Controllers/ChestOpening), fabriqués par calcul : rien n'est emprunté.
#   "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" art/sons/coffres.py [noms…]
# Sortie : art/sons/coffres/*.ogg (il faut ffmpeg). Tout est en ré majeur, pour que les notes des appuis mènent à l'accord
# de l'ouverture. Les moments à l'intérieur d'un son (T_*) suivent SWAP dans ChestOpening.luau : changer les deux ensemble.
import os, subprocess, sys
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "coffres")
T_SWAP, T_DAWN, T_BLAST = 0.16, 1.05, 2.5  # échange des coffres : normal, lever du soleil, éclipse
rng = np.random.default_rng(172)


def note(s):  # demi-tons au-dessus du ré 4
    return 293.66 * 2 ** (s / 12)


def time(d):
    return np.arange(int(SR * d)) / SR


def noise(d):
    return rng.standard_normal((2, int(SR * d)))


def band(x, lo, hi):  # passe-bande doux, par transformée de Fourier
    n = x.shape[-1]
    f = np.fft.rfftfreq(2 * n, 1 / SR) + 1e-9
    gain = 1 / np.sqrt(1 + (lo / f) ** 4) / np.sqrt(1 + (f / hi) ** 4)
    return np.fft.irfft(np.fft.rfft(x, 2 * n) * gain, 2 * n)[..., :n]


def swept(d, freq, width=0.5):  # souffle dont la hauteur bouge : freq(t) en Hz
    t, x = time(d), noise(d)
    g = np.tan(np.pi * np.clip(np.broadcast_to(freq(t), t.shape), 30, 16000) / SR)
    k, y = 2 * width, np.zeros_like(x)
    a1 = 1 / (1 + g * (g + k))
    s1, s2 = np.zeros(2), np.zeros(2)
    for i in range(len(t)):
        v3 = x[:, i] - s2
        v1 = a1[i] * s1 + a1[i] * g[i] * v3
        v2 = s2 + g[i] * v1
        s1, s2 = 2 * v1 - s1, 2 * v2 - s2
        y[:, i] = v1
    return y


def pan(x, p):  # p de -1 (gauche) à 1 (droite)
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)]) * 1.2


def die(t):  # une note ne s'arrête jamais d'un coup : ce serait un clic
    return np.clip((len(t) / SR - t) / (0.35 * len(t) / SR), 0, 1)


def modes(d, freqs, decays, amps, soft=0.0006):  # objet frappé : somme de résonances amorties
    t = time(d)
    y = sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / q) for f, q, a in zip(freqs, decays, amps))
    return y * (1 - np.exp(-t / soft)) * die(t)


def wood(amp=1.0, pitch=1.0, d=0.35):
    y = modes(d, [150 * pitch, 265 * pitch, 430 * pitch, 760 * pitch, 1280 * pitch], [0.07, 0.05, 0.035, 0.02, 0.012], [1, 0.8, 0.6, 0.4, 0.25])
    click = band(noise(d), 900, 5200) * np.exp(-time(d) / 0.006) * 0.5
    return amp * (pan(y, 0) * 0.6 + click)


def latch(amp=1.0, pitch=1.0, d=0.4):  # ferrure qui claque
    f = np.array([1730, 2610, 3940, 5270, 7310]) * pitch
    y = modes(d, f, [0.05, 0.04, 0.03, 0.022, 0.015], [0.8, 1, 0.7, 0.5, 0.3], 0.0003)
    return amp * (pan(y, rng.uniform(-0.3, 0.3)) * 0.35 + band(noise(d), 2500, 9000) * np.exp(-time(d) / 0.004) * 0.4)


def boom(d, top, low, decay, amp=1.0, rumble=0.35):
    t = time(d)
    y = np.sin(2 * np.pi * np.cumsum(low + (top - low) * np.exp(-t / 0.05)) / SR) * np.exp(-t / decay) * (1 - np.exp(-t / 0.003))
    air = band(noise(d), 40, 420) * np.exp(-t / (decay * 0.8))
    return amp * (pan(y, 0) + rumble * air) * die(t)


def bell(f, d, decay=0.9, amp=1.0, p=0.0, bright=1.0):  # clochette : partiels peu harmoniques, un battement léger
    t, y = time(d), 0
    for ratio, a, q in ((1, 1, 1), (2, 0.35, 0.7), (2.76, 0.4 * bright, 0.45), (5.4, 0.22 * bright, 0.22), (8.93, 0.1 * bright, 0.1)):
        if f * ratio < 17000:
            y = y + a * np.exp(-t / (decay * q)) * (np.sin(2 * np.pi * f * ratio * t) + np.sin(2 * np.pi * f * ratio * 1.0016 * t)) / 2
    return amp * pan(y * (1 - np.exp(-t / 0.0012)) * die(t), p)


def glitter(d, count, lo, hi, amp=0.2, fall=1.0, scale=(0, 2, 4, 7, 9)):  # poussière de cristal, dans la gamme
    y = np.zeros((2, int(SR * d)))
    for _ in range(count):
        at = d * 0.92 * rng.random() ** fall
        semis = scale[rng.integers(len(scale))] + 12 * rng.integers(lo, hi)
        put(y, at, bell(note(semis), 0.35, 0.09, amp * rng.uniform(0.3, 1) * (1 - 0.6 * at / d), rng.uniform(-0.9, 0.9), 0.5))
    return y


def shatter(d, amp=1.0, heavy=0.0):  # éclats : beaucoup de petits bris, de plus en plus rares
    y = band(noise(d), 1800, 11000) * np.exp(-time(d) / 0.05) * 0.5
    for _ in range(46):
        at = min(rng.exponential(0.11), d * 0.8)
        f = rng.uniform(1700, 8200) * (1 - 0.45 * heavy)
        shard = modes(0.14, [f, f * 1.47, f * 2.09], [0.022, 0.014, 0.009], [1, 0.6, 0.4], 0.0002)
        put(y, at, pan(shard, rng.uniform(-0.9, 0.9)) * rng.uniform(0.05, 0.3) * np.exp(-at / 0.25))
    return amp * y


AH, OH = ((730, 130, 1), (1150, 160, 0.6), (2700, 260, 0.25), (3600, 400, 0.12)), ((430, 110, 1), (820, 140, 0.5), (2500, 260, 0.1))


def choir(freqs, d, attack, release, amp=1.0, vowel=AH, bend=None):  # voix : harmoniques pesées par la bouche
    t, y = time(d), np.zeros((2, int(SR * d)))
    for f in freqs:
        for voice in range(3):
            wobble = 1 + 0.0035 * np.sin(2 * np.pi * rng.uniform(4.6, 5.8) * t + rng.uniform(0, 6)) * np.clip(t / 0.4, 0, 1) + rng.uniform(-0.004, 0.004)
            phase = 2 * np.pi * np.cumsum(f * wobble * (1 if bend is None else bend(t))) / SR + rng.uniform(0, 6)
            x = 0
            for h in range(1, int(min(28, 6500 / f)) + 1):
                w = sum(a * np.exp(-(((h * f - c) / b) ** 2) / 3) for c, b, a in vowel) + 0.12 / h
                x = x + w / h ** 0.35 * np.sin(h * phase)
            y += pan(x, (voice - 1) * 0.7)
    env = np.clip(t / attack, 0, 1) ** 1.5 * np.where(t > d - release, np.clip((d - t) / release, 0, 1) ** 2, 1)
    return amp * y * env / (len(freqs) * 2.2)


def brass(freqs, d, decay, amp=1.0, open_=9.0, drive=0.0):  # cuivre : s'ouvre puis se referme
    t, y = time(d), np.zeros((2, int(SR * d)))
    shine = 1.2 + open_ * (1 - np.exp(-t / 0.035)) * np.exp(-t / (decay * 0.8))
    for f in freqs:
        for side in (-1, 1):
            phase = 2 * np.pi * f * (1 + side * 0.0022) * t + rng.uniform(0, 6)
            y += pan(sum(np.sin(h * phase) * np.exp(-h / shine) for h in range(1, int(min(24, 9000 / f)) + 1)), side * 0.6)
    y *= np.exp(-t / decay) * (1 - np.exp(-t / 0.012)) * die(t) / len(freqs)
    return amp * (np.tanh(y * (1 + drive)) / (1 + 0.35 * drive))


def put(y, at, x):
    i = int(SR * at)
    n = min(x.shape[1], y.shape[1] - i)
    if n > 0:
        y[:, i : i + n] += x[:, :n]


def mix(d, *parts):
    y = np.zeros((2, int(SR * d)))
    for at, x in parts:
        put(y, at, x)
    return y


def room(x, length, wet, bright=5000):  # grande salle : bruit qui s'éteint, les aigus d'abord
    n, t = int(SR * length), time(length)
    tail = band(noise(length), 180, bright) * np.exp(-t * 6.9 / length) * 0.6 + band(noise(length), 180, 1500) * np.exp(-t * 5 / length) * 0.4
    tail *= np.clip(t / 0.012, 0, 1)
    tail /= np.sqrt((tail**2).sum(axis=1, keepdims=True))
    size = x.shape[1] + n
    wetted = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)[:, : x.shape[1]]
    return x + wet * wetted


def rise(d, power=2.5):
    return (time(d) / d) ** power


def shut(x, fade=0.006):  # coupe net, sans clic
    n = int(SR * fade)
    x[:, -n:] *= np.linspace(1, 0, n)
    return x


# --- Les sons ---------------------------------------------------------------------------------------------------------
def land():  # le coffre tombe : lourd, puis ses ferrures cliquettent
    return room(mix(0.9, (0, boom(0.6, 125, 46, 0.12, 1.0)), (0, wood(0.9, 0.7)), (0.012, latch(0.35, 0.7)), (0.075, latch(0.22, 0.9)), (0.13, latch(0.14, 1.05)), (0.1, wood(0.25, 0.9))), 0.5, 0.3)


def knock():  # un appui : on frappe, le couvercle claque un instant après
    return room(mix(0.45, (0, wood(1.0, 1.05)), (0, boom(0.25, 170, 75, 0.05, 0.6, 0.2)), (0.17, latch(0.5, 0.85)), (0.175, wood(0.35, 1.3))), 0.3, 0.18)


def chime():  # la note de l'appui, jouée plus haut à chaque fois
    return room(mix(1.5, (0, bell(note(0), 1.4, 0.55, 1.0)), (0.0, bell(note(12), 1.2, 0.35, 0.35, 0.4)), (0.03, bell(note(19), 0.9, 0.2, 0.15, -0.5))), 0.9, 0.3)


def evolve():  # bleu, violet : il se tasse, éclate, devient un autre coffre
    pull = band(noise(T_SWAP), 500, 7000) * rise(T_SWAP, 3) * 0.7
    parts = [(0, shut(pull)), (T_SWAP, boom(0.6, 150, 48, 0.14, 0.9)), (T_SWAP, shatter(0.8, 0.75)), (T_SWAP, brass([note(-12), note(-5)], 0.7, 0.22, 0.35))]
    for i, s in enumerate((0, 4, 7, 12, 16)):
        parts.append((T_SWAP + 0.02 + 0.055 * i, bell(note(s + 12), 1.1, 0.45, 0.34, -0.6 + 0.3 * i)))
    parts.append((T_SWAP + 0.2, glitter(1.0, 16, 2, 4, 0.12)))
    return room(mix(1.9, *parts), 1.1, 0.32)


def dawn():  # violet → or : le soleil se lève, l'accord éclate avec la lumière, puis la pluie de plumes
    t = time(T_DAWN)
    wind = swept(T_DAWN, lambda u: 260 * 2 ** (4.4 * (u / T_DAWN) ** 1.4)) * rise(T_DAWN, 2.2) * 0.55
    voices = choir([note(-12), note(-5), note(0)], T_DAWN, T_DAWN, 0.02, 0.9, OH, lambda u: 2 ** (-(5 / 12) * (1 - u / T_DAWN) ** 2))
    shake = 1 - 0.35 * (t / T_DAWN) * (0.5 + 0.5 * np.sin(2 * np.pi * (6 * t + 7 * t**2)))
    parts = [(0, bell(note(0), 1.0, 0.5, 0.35)), (0, shut(wind * shake, 0.03)), (0, shut(voices * shake, 0.03))]
    harp = [s + 12 * o for o in range(-1, 2) for s in (0, 2, 4, 7, 9)]
    for i, s in enumerate(harp):
        parts.append((0.2 + 0.78 * (i / len(harp)) ** 0.85, bell(note(s), 0.7, 0.28, 0.09 + 0.014 * i, -0.8 + 1.6 * i / len(harp), 0.6)))
    at = T_DAWN
    parts += [(at, boom(1.2, 130, 40, 0.3, 1.0)), (at, shatter(0.8, 0.45)), (at, brass([note(-24), note(-12), note(-5), note(0), note(4)], 1.5, 0.5, 0.75))]
    parts.append((at, choir([note(0), note(4), note(7), note(12)], 1.9, 0.05, 1.5, 1.0)))
    for i, s in enumerate((12, 16, 19, 24)):
        parts.append((at + 0.02 * i, bell(note(s), 1.8, 0.8, 0.3, -0.6 + 0.4 * i)))
    parts.append((at + 0.1, glitter(2.2, 42, 2, 4, 0.13, 1.2)))
    return room(mix(3.6, *parts), 1.7, 0.4)


def eclipse():  # or → mythique : fausse ouverture, la lune éteint tout, un éclat, la lumière rouge fuit, l'or explose
    y = [(0, boom(0.6, 140, 50, 0.16, 0.7)), (0, wood(0.6)), (0.01, latch(0.4, 0.8))]
    for i, s in enumerate((0, 4, 7, 12)):  # le joueur croit que l'or s'ouvre
        y.append((0.03 * i, bell(note(s + 12), 1.0, 0.4, 0.26, -0.5 + 0.33 * i)))
    fall = choir([note(0), note(4), note(7)], 1.45, 0.08, 0.5, 0.75, AH, lambda u: 2 ** (-1.4 * np.clip((u - 0.3) / 1.15, 0, 1) ** 1.6))
    y.append((0.05, fall))
    veil = swept(1.35, lambda u: 5200 * 2 ** (-5.2 * u / 1.35)) * np.sin(np.pi * time(1.35) / 1.35) ** 1.3 * 0.5
    y.append((0.25, veil))
    t = time(1.0)  # noir complet : un bourdon à peine audible
    y.append((0.75, pan(np.sin(2 * np.pi * 73.4 * t) + 0.5 * np.sin(2 * np.pi * 77.8 * t), 0) * np.sin(np.pi * t) ** 2 * 0.22))
    ping = bell(note(43), 1.0, 0.5, 0.34, 0.35, 0.3)  # l'éclat au bord de la lune
    ping *= np.clip(time(1.0) / 0.12, 0, 1)
    y.append((1.72, ping))
    leak = T_BLAST - 1.9 - 0.05  # la lumière rouge fuit : grondement qui monte, coupé net avant le choc
    u = time(leak)
    growl = np.tanh(4 * sum(np.sin(2 * np.pi * f * u * (1 + 0.25 * u)) for f in (36.7, 55.2, 73.9)) * rise(leak, 1.6))
    y.append((1.9, shut(pan(band(growl[None], 30, 900)[0], 0) * 0.42 * (0.7 + 0.3 * np.sin(2 * np.pi * 17 * u)), 0.012)))
    y.append((1.9, shut(swept(leak, lambda v: 200 * 2 ** (4.5 * v / leak)) * rise(leak, 2.6) * 0.5, 0.012)))
    at = T_BLAST
    y += [(at, boom(2.0, 120, 29, 0.55, 1.25, 0.5)), (at, shatter(1.0, 0.6, 0.7)), (at, band(noise(1.4), 90, 1600) * np.exp(-time(1.4) / 0.28) * 0.5)]
    y.append((at, brass([note(-36), note(-24), note(-17), note(-12), note(-9)], 2.0, 0.7, 0.95, 11, 1.6)))
    y.append((at, choir([note(-12), note(-5), note(0), note(3), note(7)], 2.0, 0.04, 1.6, 0.95, OH)))
    for i, s in enumerate((12, 15, 19)):
        y.append((at + 0.03 * i, bell(note(s), 1.6, 0.7, 0.16, -0.5 + 0.5 * i)))
    for _ in range(60):  # braises
        y.append((at + 0.3 + 1.7 * rng.random() ** 1.3, pan(modes(0.03, [rng.uniform(1500, 5200)], [0.004], [1], 0.0002), rng.uniform(-0.9, 0.9)) * rng.uniform(0.03, 0.14)))
    return room(mix(5.0, *y), 2.0, 0.4, 4200)


def hush():  # souffle retenu : tout est aspiré dans le coffre, coupé net à l'ouverture
    d = 0.7
    air = swept(d, lambda u: 350 * 2 ** (3.8 * (u / d) ** 1.5)) * rise(d, 3) * 0.8
    back = room(mix(d, (0, bell(note(12), d, 0.25, 0.5)), (0, bell(note(19), d, 0.2, 0.3))), 0.5, 0.5)[:, ::-1] * rise(d, 1.2)
    return shut(air + back, 0.01)


def lid(big):  # serrure qui saute, couvercle qui s'ouvre, souffle de lumière
    gust = swept(0.5, lambda u: 500 + 3200 * np.sin(np.pi * np.clip(u / 0.5, 0, 1))) * np.sin(np.pi * np.clip(time(0.5) / 0.5, 0, 1)) ** 1.5
    return mix(0.7, (0, latch(0.7, 0.75)), (0, wood(0.8, 0.8)), (0.02, gust * (0.25 + 0.08 * big)), (0.13, wood(0.3, 0.6)))


def opened(rank):  # l'ouverture : la même serrure, un accord de plus en plus grand
    d = (1.9, 2.3, 2.9, 4.0, 4.8)[rank - 1]
    y = [(0, lid(rank))]
    if rank >= 2:
        y.append((0, boom(1.0, 120 + 8 * rank, 50 - 4 * rank, 0.1 + 0.07 * rank, 0.35 + 0.17 * rank)))
    if rank < 5:
        run = ((12, 16, 19), (12, 16, 19, 24), (7, 12, 16, 19, 24), (7, 12, 16, 19, 24, 28))[rank - 1]
        for i, s in enumerate(run):
            y.append((0.03 + 0.06 * i, bell(note(s), 1.7, 0.55 + 0.08 * rank, 0.42 - 0.03 * rank, -0.7 + 1.4 * i / len(run))))
    if rank == 3:
        y.append((0, brass([note(-24), note(-12), note(-5), note(2)], 1.4, 0.45, 0.6)))
        y.append((0.02, choir([note(0), note(4), note(7), note(14)], 2.0, 0.06, 1.6, 0.8)))
    if rank == 4:  # fanfare : ta-ta-taaa
        for at, chord, amp in ((0, (-12, -5, 0), 0.65), (0.17, (-12, -5, 4), 0.65), (0.34, (-24, -12, 0, 4, 7), 0.95)):
            y.append((at, brass([note(s) for s in chord], 0.5 if at < 0.3 else 2.0, 0.12 if at < 0.3 else 0.75, amp, 10)))
        y.append((0.34, choir([note(0), note(4), note(7), note(12), note(16)], 2.8, 0.06, 2.2, 1.0)))
        y.append((0.34, boom(0.9, 110, 38, 0.25, 0.7)))
    if rank == 5:  # si bémol, do, puis ré majeur quand la carte se pose : la nuit se résout en lumière
        for at, root, long in ((0, -4, 0.62), (0.57, -2, 0.62), (1.14, 0, 3.0)):
            chord = [note(root + s) for s in (-24, -12, -5, 0, 4)]
            y.append((at, brass(chord, long, 0.3 if long < 1 else 1.0, 1.0, 11, 1.2)))
            y.append((at, choir([note(root + s) for s in (0, 4, 7, 12)], long + 0.05, 0.05, 0.15 if long < 1 else 2.4, 0.95)))
            y.append((at, boom(0.9, 110, 34, 0.2 if long < 1 else 0.4, 0.8)))
        for i, s in enumerate((12, 16, 19, 24, 28)):
            y.append((1.14 + 0.05 * i, bell(note(s), 2.0, 0.9, 0.26, -0.7 + 0.35 * i)))
    y.append((0.2 if rank < 4 else 0.45, glitter(d - 0.9, (8, 14, 24, 60, 40)[rank - 1], 2, 4, 0.13, 1.1)))
    return room(mix(d, *y), (0.8, 1.0, 1.4, 1.8, 2.2)[rank - 1], 0.25 + 0.04 * rank)


def card():  # la carte se pose : choc sec, reflet
    parts = [(0, boom(0.4, 180, 62, 0.08, 0.9)), (0, wood(0.4, 1.5)), (0, latch(0.45, 1.2))]
    parts += [(0.03 + 0.045 * i, bell(note(s), 0.9, 0.35, 0.3, -0.4 + 0.4 * i)) for i, s in enumerate((24, 31, 36))]
    return room(mix(1.2, *parts), 0.8, 0.28)


SOUNDS = {"Land": land, "Knock": knock, "Note": chime, "Evolve": evolve, "Dawn": dawn, "Eclipse": eclipse, "Hush": hush, "Card": card}
for r in range(1, 6):
    SOUNDS[f"Open{r}"] = lambda r=r: opened(r)


def save(name, y):
    y = y - y.mean(axis=1, keepdims=True)
    y = band(y, 28, 19000)
    y = np.tanh(y / np.abs(y).max() * 1.25)  # colle l'ensemble, arrondit les pointes
    if name != "Hush":
        fade = int(SR * 0.12)
        y[:, -fade:] *= np.linspace(1, 0, fade) ** 2
    y *= 0.8 / np.abs(y).max()
    raw = (y.T * 32767).astype("<i2").tobytes()
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "7", path], input=raw, check=True)
    print(f"{name:8} {y.shape[1] / SR:4.2f} s  {os.path.getsize(path) // 1024} Ko")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or SOUNDS:
        rng = np.random.default_rng(172 + sum(map(ord, name)))  # chaque son se refabrique pareil, seul ou avec les autres
        save(name, SOUNDS[name]())
