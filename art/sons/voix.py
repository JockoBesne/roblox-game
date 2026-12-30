# Voix humaines par calcul : cris, « hey ! », chants de supporters, murmures, plaintes, et la foule qu'on en fait.
# Une foule en simple souffle fait « bruit de plage » (Paul, 30/12/2026) : il faut des voix distinctes, chacune sa hauteur,
# sa bouche, sa place et sa distance. Orgue d'église aussi, pour l'Inferno.
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio import *

BOUCHE = {  # résonances de la bouche pour chaque voyelle : (Hz, largeur, force)
    "a": ((750, 110, 1), (1200, 130, 0.7), (2600, 200, 0.35), (3500, 300, 0.2)),
    "e": ((520, 90, 1), (1850, 140, 0.6), (2550, 200, 0.4), (3500, 300, 0.2)),
    "i": ((300, 70, 1), (2250, 150, 0.5), (3000, 220, 0.4), (3700, 300, 0.2)),
    "o": ((450, 90, 1), (820, 110, 0.7), (2550, 220, 0.15), (3400, 300, 0.08)),
    "u": ((320, 70, 1), (750, 100, 0.4), (2400, 220, 0.08), (3300, 300, 0.05)),
}


def gorge(f, d, dit="a", rauque=0.3, air=0.15, taille=1.0):  # f : hauteur (Hz, nombre ou tableau) ; dit : voyelles qui se suivent
    n0 = int(SR * d)
    n = -(-n0 // 2048) * 2048  # longueur ronde : calcul bien plus rapide ; on recoupe à la fin
    t = np.arange(n) / SR
    tremble = band(rng.standard_normal(n), 2, 14)
    f = np.pad(np.broadcast_to(np.asarray(f, float), (n0,)), (0, n - n0), mode="edge") * (1 + 0.012 * tremble / (np.abs(tremble).max() + 1e-9))
    x = scie(f, (n + 0.5) / SR, rng.random())
    if rauque:  # voix cassée : une période sur deux plus faible, et du grain
        grain = band(rng.standard_normal(n), 25, 140)
        x = x * (1 - rauque * 0.5 * (1 + np.sin(np.pi * np.cumsum(f) / SR * 1.0))) * (1 + rauque * 1.2 * grain / grain.std() * 0.35)
        x = np.tanh(x * (1 + 2 * rauque))
    x = x + air * band(rng.standard_normal(n), 600, 7000) * 2
    F = np.fft.rfftfreq(2 * n, 1 / SR)
    X = np.fft.rfft(x, 2 * n)
    y = np.zeros(n)
    u = np.linspace(0, len(dit) - 1, n) if len(dit) > 1 else np.zeros(n)
    for i, v in enumerate(dit):
        g = 0.015 + sum(a / (1 + ((F - c * taille) / (b * 0.8)) ** 2) for c, b, a in BOUCHE[v])
        y += np.fft.irfft(X * g, 2 * n)[:n] * np.clip(1 - np.abs(u - i), 0, 1)
    return (y * np.clip(t / 0.02, 0, 1) * np.clip((d - t) / min(0.12, d / 3), 0, 1))[:n0]


def _gens():  # une personne : hauteur de voix, taille de bouche
    femme = rng.random() < 0.4
    return (rng.uniform(230, 330), rng.uniform(1.08, 1.2)) if femme else (rng.uniform(130, 215), rng.uniform(0.92, 1.05))


def cri(sorte="joie"):
    f, k = _gens()
    if sorte == "joie":  # « ouaaais ! », « allez ! »
        d = rng.uniform(0.5, 1.5)
        u = np.linspace(0, 1, int(SR * d))
        return niveau(gorge(f * 1.5 * (0.8 + 0.6 * np.sin(np.pi * np.clip(u * 1.1, 0, 1)) ** 0.6 - 0.25 * u), d, ("ua", "oa", "ae", "uae", "a")[rng.integers(5)], rng.uniform(0.2, 0.7), 0.2, k))
    if sorte == "hey":
        d = rng.uniform(0.28, 0.42)
        u = np.linspace(0, 1, int(SR * d))
        y = gorge(f * 1.45 * (1.1 - 0.35 * u), d, "ei", rng.uniform(0.4, 0.8), 0.3, k)
        return niveau(y)
    if sorte == "rage":  # arène antique : grave, cassé, long
        d = rng.uniform(0.6, 1.8)
        u = np.linspace(0, 1, int(SR * d))
        return niveau(gorge(f * 1.25 * (0.75 + 0.7 * np.sin(np.pi * u) ** 0.7), d, ("a", "oa", "ao", "ua")[rng.integers(4)], rng.uniform(0.7, 1.0), 0.35, k * 0.95))
    if sorte == "murmure":  # bout de phrase, sans mot reconnaissable
        y = np.zeros(int(SR * 1.6))
        at = 0.0
        while at < 1.2:
            d = rng.uniform(0.09, 0.22)
            s = gorge(f * rng.uniform(0.85, 1.2), d, "aeiou"[rng.integers(5)] + "aeiou"[rng.integers(5)], 0.1, 0.25, k) * rng.uniform(0.5, 1)
            i = int(SR * at)
            y[i : i + len(s)] += s
            at += d + rng.uniform(0.01, 0.07)
        return niveau(y)
    d = rng.uniform(1.6, 3.2)  # plainte : elle monte, puis tombe longuement
    u = np.linspace(0, 1, int(SR * d))
    return niveau(gorge(f * 1.9 * 2 ** (0.25 * np.sin(np.pi * np.clip(u * 3, 0, 1)) - 1.1 * u**1.5) * (1 + 0.025 * np.sin(TAU * 5.5 * u * d)), d, ("ao", "au", "eao")[rng.integers(3)], 0.35, 0.3, k)) * np.sin(np.pi * u) ** 0.6


def ajoute(y, at, x, v=1.0, cote=0.0):  # dans une boucle : ce qui dépasse revient au début
    x = pan(x, cote) if x.ndim == 1 else x
    i, k = int(at * SR) % y.shape[1], 0
    while k < x.shape[1]:
        m = min(x.shape[1] - k, y.shape[1] - i)
        y[:, i : i + m] += x[:, k : k + m] * v
        k, i = k + m, 0


def foule_vive(d, combien, sorte="joie", energie=None, proche=0.5, salle_=2.0, part=0.5, rond=True):
    # combien : cris par seconde ; energie(u) de 0 à 1 selon l'avancement ; proche : part de voix qu'on distingue
    banque = [cri(sorte) for _ in range(36)]
    loin = [band(b, 150, 1600) for b in banque]
    marge = 0 if rond else 2.0
    y = np.zeros((2, int(SR * (d + marge))))
    for _ in range(int(combien * d)):
        u = rng.random()
        e = energie(u) if energie else 1
        if rng.random() > 0.25 + 0.75 * e:
            continue
        pres = rng.random() < proche * 0.3
        b = (banque if pres else loin)[rng.integers(36)]
        r = rng.uniform(0.88, 1.13)  # la même voix ne revient jamais pareille
        b = np.interp(np.arange(0, len(b) - 1, r), np.arange(len(b)), b)
        ajoute(y, u * d, b, (0.55 if pres else 0.32) * rng.uniform(0.5, 1) * (0.4 + 0.6 * e), rng.uniform(-0.95, 0.95))
    y = reverb(y, salle_, part, rond=rond)
    return y if rond else forme(y, (0, 0), (0.05, 1), (d, 1), (d + marge, 0))


@lru_cache(None)
def hey(n=40, rauque=False):  # tout le monde crie « hey ! » ensemble, donc jamais tout à fait ensemble
    y = np.zeros((2, int(SR * 0.75)))
    for _ in range(n):
        ajoute(y, abs(rng.normal(0.02, 0.022)), band(cri("hey"), 120, 5000), rng.uniform(0.4, 1), rng.uniform(-0.9, 0.9))
    y[:, int(SR * 0.7) :] = 0
    y = niveau(y)
    return np.tanh(y * 1.8) if rauque else y


@lru_cache(None)
def chant(s, d, n=16, dit="o"):  # une note chantée par les supporters : hommes une octave sous le thème, à peu près juste
    y = np.zeros((2, int(SR * (d + 0.35))))
    for i in range(n):
        h = s - 12 + (12 if i % 4 == 3 else 0) + rng.normal(0, 0.16)
        D = d + rng.uniform(-0.04, 0.12)
        t = time(D)
        f = note(h) * (1 - 0.05 * np.exp(-t / 0.06)) * (1 + 0.006 * np.sin(TAU * rng.uniform(4, 6) * t))
        ajoute(y, abs(rng.normal(0.01, 0.025)), gorge(f, D, dit, rng.uniform(0.1, 0.45), 0.12, rng.uniform(0.92, 1.12)), rng.uniform(0.5, 1), rng.uniform(-0.9, 0.9))
    return niveau(y)


@lru_cache(None)
def mains(n=30, etale=0.018):  # des dizaines de mains ensemble
    y = np.zeros((2, int(SR * 0.4)))
    for _ in range(n):
        f = rng.uniform(700, 1900)
        ajoute(y, abs(rng.normal(0, etale)), noise(0.09, f, f * 2.4)[0] * np.exp(-time(0.09) / rng.uniform(0.007, 0.016)), rng.uniform(0.3, 1), rng.uniform(-0.9, 0.9))
    y[:, int(SR * 0.36) :] = 0
    return niveau(y)


def sifflet(d=0.9):  # sifflet entre les doigts
    t = time(d)
    f = 1700 + 900 * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 0.7 - 500 * t / d
    return np.sin(TAU * np.cumsum(f) / SR) * env(d, 0.03, d * 0.8, 0.05) + band(rng.standard_normal(len(t)), 1800, 4000) * 0.12 * env(d, 0.03, d * 0.8, 0.05)


@lru_cache(None)
def orgue(s, d, plein=1.0):  # grand orgue : tuyaux de 16 pieds jusqu'aux mixtures ; plein : 0 doux, 1 tous les jeux
    D = d + 0.3
    t = time(D)
    y = np.zeros((2, len(t)))
    jeux = [(0.5, 0.6), (1, 1), (2, 0.7), (3, 0.3 * plein), (4, 0.45 * plein), (6, 0.22 * plein), (8, 0.2 * plein)]
    for i, (k, a) in enumerate(jeux):
        f = note(s) * k
        for c, cote in ((-0.0011, -0.6), (0.0013, 0.6)):
            p = TAU * f * (1 + c + 0.0004 * i) * t + rng.uniform(0, 6)
            y += pan((np.sin(p) + (0.3 * np.sin(2 * p) + 0.15 * np.sin(3 * p) if f * 3 < 9000 else 0)) * a, cote * (-1) ** i)
    y += band(rng.standard_normal(len(t)), note(s) * 2, note(s) * 8) * np.exp(-t / 0.03) * 0.5  # l'air qui entre dans le tuyau
    return y / 4 * np.clip(t / 0.03, 0, 1) * np.where(t < d, 1, np.exp(-(t - d) / 0.06)) * np.clip((D - t) / 0.02, 0, 1)


@lru_cache(None)
def robot(s, d, dit="ae"):  # voix de machine : un synthé qui parle
    D = d + 0.06
    x = scie(note(s), D) + 0.7 * scie(note(s) * 1.005, D, 0.4) + 0.7 * carre(note(s - 12), D)
    n = len(x)
    F = np.fft.rfftfreq(2 * n, 1 / SR)
    X = np.fft.rfft(x + 0.05 * rng.standard_normal(n), 2 * n)
    u = np.clip(np.linspace(-0.15, len(dit) - 0.85, n), 0, len(dit) - 1)
    y = 0
    for i, v in enumerate(dit):
        y = y + np.fft.irfft(X * (0.05 + sum(a / (1 + ((F - c) / (b * 1.1)) ** 2) for c, b, a in BOUCHE[v])), 2 * n)[:n] * np.clip(1 - np.abs(u - i), 0, 1)
    return np.tanh(niveau(y, 2.0)) * env(D, 0.008, d, 0.02)


@lru_cache(None)
def puce(s, d=0.08, large=0.25):  # console 8 bits
    t = time(d)
    return carre(note(s), d, large) * np.exp(-t / (d * 0.6)) * np.clip((d - t) / 0.005, 0, 1)
