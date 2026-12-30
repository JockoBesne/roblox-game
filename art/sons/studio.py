# Studio des musiques et de l'ambiance (musiques.py, effets.py) : instruments, réverbération, mixage et mastering.
# Complète la boîte à outils du skill fabrique-son (sons.py). Il faut seulement numpy. Tout est calculé, rien n'est emprunté.
# Notes : s = demi-tons au-dessus du ré 4, comme note(). Tout le jeu est en ré, avec un fa dièse : les sons de combo
# (validés, ré majeur) tombent juste par-dessus chaque musique, même les sombres (mode phrygien dominant).
import os, sys
from functools import lru_cache

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "../../.claude/skills/fabrique-son/scripts"))
sys.dont_write_bytecode = True
from sons import *

TAU = 2 * np.pi


# --- Outils --------------------------------------------------------------------------------------------------------------
def env(d, a, h, r):  # attaque, tenue jusqu'à h, puis relâche r
    t = time(d)
    return np.clip(t / a, 0, 1) * np.where(t < h, 1, np.exp(-(t - h) / r)) * np.clip((d - t) / 0.02, 0, 1)


def scie(f, d, p0=0.0):  # dent de scie sans repliement (polyBLEP) ; f : Hz, fixe ou tableau
    dt = np.broadcast_to(np.asarray(f, float) / SR, (int(SR * d),))
    p = (p0 + np.cumsum(dt)) % 1
    y = 2 * p - 1
    m = p < dt
    u = p[m] / dt[m]
    y[m] -= 2 * u - u * u - 1
    m = p > 1 - dt
    u = (p[m] - 1) / dt[m]
    y[m] -= u * u + 2 * u + 1
    return y


def carre(f, d, large=0.5):
    return scie(f, d) - scie(f, d, large)


def filtre(x, fc, q=0.0, ordre=2, haut=False):  # passe-bas (ou passe-haut) qui bouge ; fc : Hz ou fonction du temps ; q : résonance
    mono = x.ndim == 1
    x = np.atleast_2d(x)
    n, h = 1024, 256
    L = x.shape[1]
    y = np.pad(x, ((0, 0), (n, 2 * n)))
    k = (y.shape[1] - n) // h + 1
    w = np.sqrt(np.hanning(n + 1)[:n])
    t = (np.arange(k) * h - n / 2) / SR
    c = np.maximum(np.broadcast_to(fc(np.clip(t, 0, L / SR)) if callable(fc) else fc, k), 20)[:, None]
    f = np.fft.rfftfreq(n, 1 / SR)[None] + 1e-6
    r = (c / f) if haut else (f / c)
    g = 1 / np.sqrt(1 + r ** (2 * ordre)) + q * np.exp(-((np.log2(f / c) / 0.22) ** 2))
    out = np.zeros_like(y)
    for ch in range(len(y)):
        fr = np.fft.irfft(np.fft.rfft(np.lib.stride_tricks.sliding_window_view(y[ch], n)[::h][:k] * w, axis=1) * g, n, axis=1) * w / 2
        for o in range(4):  # trames qui ne se chevauchent pas : ajoutées d'un bloc
            b = fr[o::4]
            out[ch, o * h : o * h + b.size] += b.ravel()
    out = out[:, n : n + L]
    return out[0] if mono else out


@lru_cache(None)
def _ir(taille, clair):  # réponse d'une salle : premiers échos, puis queue où les aigus meurent d'abord
    g = np.random.default_rng(int(taille * 100) + 7)
    n = int(SR * taille * 1.25)
    t = np.arange(n) / SR
    y = np.zeros((2, n))
    for lo, hi, k in ((120, 400, 0.9), (400, 1200, 1.0), (1200, 3500, 0.75), (3500, 9000, 0.45 * clair)):
        y += band(g.standard_normal((2, n)), lo, hi) * np.exp(-6.9 * t / (taille * k)) * (1 if lo < 3500 else clair)
    y *= np.clip((t - 0.012) / 0.02, 0, 1)
    for _ in range(9):
        i = int(SR * g.uniform(0.008, 0.06))
        y[g.integers(2), i] += g.uniform(-1, 1) * 0.5
    return y / np.sqrt((y**2).sum(1, keepdims=True))


def reverb(x, taille=1.2, part=0.25, clair=0.6, rond=False):  # rond : pour une boucle, la queue revient au début
    x = pan(x, 0) if x.ndim == 1 else x
    ir = _ir(taille, clair)
    n = x.shape[1] if rond else x.shape[1] + ir.shape[1]
    if ir.shape[1] > n:
        ir = ir[:, :n]
    return x + part * np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)[:, : x.shape[1]]


def echo(x, pas, retour=0.35, part=0.3, rond=False):  # répétitions d'une oreille à l'autre
    y, src = x.copy(), band(np.roll(x[::-1], 0, 1), 300, 4500)
    for k in range(1, 6):
        s = np.roll(src if k % 2 else src[::-1], int(SR * pas * k), 1)
        if not rond:
            s[:, : int(SR * pas * k)] = 0
        y += s * part * retour ** (k - 1)
    return y


def bruit_rond(d, lo, hi, pente=0.0):  # souffle stéréo qui boucle tout seul, sans raccord
    n = int(SR * d)
    f = np.fft.rfftfreq(n, 1 / SR) + 1e-9
    g = 1 / np.sqrt(1 + (lo / f) ** 6) / np.sqrt(1 + (f / hi) ** 6) * (f / 1000) ** pente
    y = np.fft.irfft(g * np.exp(1j * rng.uniform(0, TAU, (2, len(f)))), n)
    return y / y.std() * 0.2


def houle(d, tours, bas=0.4):  # volume qui respire, et boucle
    t = time(d) / d
    y = sum(np.sin(TAU * k * t + rng.uniform(0, 6)) / (i + 1) for i, k in enumerate(tours))
    return bas + (1 - bas) * (y - y.min()) / (y.max() - y.min())


def niveau(y, v=1.0):
    return y / (np.abs(y).max() + 1e-9) * v


def lufs(y, bloc=0.4):  # force ressentie (norme de la radio et du streaming), sur les passages non silencieux
    n = 2 * y.shape[1]
    f = np.fft.rfftfreq(n, 1 / SR) + 1e-6
    k = np.sqrt((1 + (1.585 * f / 1500) ** 2) / (1 + (f / 1500) ** 2)) / (1 + (38 / f) ** 2)
    z = np.fft.irfft(np.fft.rfft(y, n) * k, n)[:, : y.shape[1]]
    e = np.concatenate([[0], np.cumsum((z**2).sum(0))])
    b = max(1, min(int(SR * bloc), y.shape[1]))
    p = (e[b:] - e[:-b])[:: max(1, b // 4)] / b + 1e-12
    p = p[p > p.max() * 1e-2]
    return -0.691 + 10 * np.log10(p.mean()), -0.691 + 10 * np.log10(p.max())


def limite(y, plafond=0.89):  # limiteur à anticipation : aucune pointe ne dépasse, sans écraser
    b = 64
    n = y.shape[1]
    e = np.abs(np.pad(y, ((0, 0), (0, -n % b)))).max(0).reshape(-1, b).max(1)
    g = np.minimum(1, plafond / np.maximum(e, 1e-9))
    g = np.min([np.roll(g, k) for k in range(-4, 5)], 0)
    k = np.hanning(11)[1:-1]
    g = np.convolve(np.pad(g, 4, "wrap"), k / k.sum(), "valid")
    return np.clip(y * np.interp(np.arange(n), np.arange(len(g)) * b + b / 2, g), -plafond, plafond)


# --- Batterie ------------------------------------------------------------------------------------------------------------
def tape(d, lo, hi, q):
    return noise(d, lo, hi) * np.exp(-time(d) / q)


@lru_cache(None)
def kick(sorte="rond", v=0):
    if sorte == "rond":  # doux et boisé, cousin du « toum » des combos
        return mix(0.35, (0, glide(0.35, 210, 52, 0.11, 0.018)), (0, ring(0.1, [294, 440], [0.018, 0.012], [0.3, 0.2])), (0, tape(0.02, 900, 5000, 0.003) * 0.25))
    if sorte == "club":
        return mix(0.36, (0, np.tanh(glide(0.36, 330, 49, 0.13, 0.016) * 2.2)), (0, tape(0.02, 2000, 9000, 0.003) * 0.4))
    return mix(0.5, (0, np.tanh(glide(0.5, 240, 43, 0.2, 0.03) * 4)), (0, tape(0.03, 1200, 7000, 0.005) * 0.4))  # lourd


@lru_cache(None)
def caisse(sorte="nette", v=0):
    if sorte == "bord":  # baguette sur le bord : léger
        return pan(ring(0.12, [780, 1240, 1890], [0.02, 0.014, 0.008], [1, 0.7, 0.4]), 0.1) + tape(0.12, 1500, 6000, 0.008) * 0.4
    if sorte == "claps":
        y = np.zeros((2, int(SR * 0.3)))
        for o, a in ((0, 0.6), (0.011, 0.7), (0.021, 0.6), (0.031, 1)):
            i = int(SR * (o + rng.uniform(0, 0.002)))
            c = tape(0.26, 800, 5500, 0.009 if a < 1 else 0.06) * a
            y[:, i : i + c.shape[1]] += c
        return y
    d, q = (0.45, 0.13) if sorte == "large" else (0.25, 0.06)
    return mix(d, (0, glide(0.16, 330, 185, 0.05, 0.02) * 0.8), (0, ring(0.2, [331, 468], [0.04, 0.03], [0.3, 0.2])), (0, tape(d, 1100, 9000, q) * 0.8), (0, tape(0.02, 2500, 10000, 0.003) * 0.6))


@lru_cache(None)
def charley(ouvert=False, v=0):
    d = 0.32 if ouvert else 0.07
    t = time(d)
    m = sum(np.sign(np.sin(TAU * f * t + v)) for f in (3111, 4123, 5321, 6277, 7411, 8233))
    return (band(np.stack([m, m]), 7000, 14000) * 0.12 + noise(d, 7500, 14000) * 0.5) * np.exp(-t / (0.09 if ouvert else 0.016 + 0.004 * v))


@lru_cache(None)
def oeuf(v=0):  # shaker : le grain monte puis retombe
    return noise(0.09, 4500, 11000) * np.sin(np.pi * np.clip(time(0.09) / 0.09, 0, 1)) ** 2 * (0.8 + 0.1 * v)


@lru_cache(None)
def cymbale(d=2.2, v=0):
    t = time(d)
    fs = np.random.default_rng(v).uniform(2200, 11000, 26)
    y = sum(np.sin(TAU * f * t + i) * np.exp(-t / (d * 0.22 * (3500 / f) ** 0.4)) for i, f in enumerate(fs)) / 12
    return np.stack([y, np.roll(y, 40)]) * 0.5 + noise(d, 4000, 13000) * np.exp(-t / (d * 0.18)) * 0.6


@lru_cache(None)
def tambour(f=62, d=1.1, dur_=1.0, v=0):  # taïko : peau qui se détend, fût, claque
    return mix(d, (0, np.tanh(1.8 * dur_ * glide(d, f * 2.4, f, d * 0.24, 0.035))), (0, ring(d * 0.6, [f * 1.59, f * 2.14, f * 2.65, f * 3.6], [0.14, 0.1, 0.07, 0.04], [0.4, 0.3, 0.2, 0.15])),
               (0, tape(0.12, 180, 1600, 0.022) * 0.8), (0, tape(0.02, 1500, 6000, 0.003) * 0.35 * dur_))


@lru_cache(None)
def main_(f=200, sec=False, v=0):  # conga
    d = 0.14 if sec else 0.35
    return mix(d, (0, glide(d, f * 1.25, f, 0.03 if sec else 0.09, 0.012)), (0, ring(d, [f * 1.55, f * 2.3], [0.03, 0.02], [0.3, 0.2])), (0, tape(0.03, 700, 4500, 0.005) * (0.8 if sec else 0.35)))


@lru_cache(None)
def bloc(f=900, v=0):  # petit bois
    return pan(ring(0.12, [f, f * 1.48, f * 2.7], [0.028, 0.018, 0.008], [1, 0.4, 0.2]), 0) + tape(0.12, 1500, 6000, 0.003) * 0.2


# --- Instruments ----------------------------------------------------------------------------------------------------------
@lru_cache(None)
def basse(s, d, sorte="ronde"):  # toujours du médium : elle s'entend aussi sur un téléphone
    f, D = note(s), d + 0.08
    t = time(D)
    e = env(D, 0.004, d, 0.025)
    sub = np.sin(TAU * f * t)
    if sorte == "ronde":
        x = np.tanh(1.6 * sub + 0.5 * np.sin(TAU * 2 * f * t) + 0.35 * np.sin(TAU * 3 * f * t) * np.exp(-t / 0.12)) + ring(D, [f * 4, f * 5], [0.05, 0.03], [0.25, 0.15])
        return x * e * np.exp(-t / 1.4)
    if sorte == "slap":  # funk : la corde claque
        x = filtre(scie(f, D) + 0.6 * carre(f * 1.003, D), lambda u: 350 + 3800 * np.exp(-u / 0.06), 0.8)
        return np.tanh((x * 0.7 + sub * 0.7) * 1.4) * e * np.exp(-t / 0.7) + band(rng.standard_normal(len(t)), 1800, 6000) * np.exp(-t / 0.004) * 0.35
    if sorte == "neon":
        x = filtre(scie(f, D) + scie(f * 1.007, D, 0.3) + 0.8 * carre(f * 0.5, D), lambda u: 260 + 1900 * np.exp(-u / 0.13), 0.9)
        return np.tanh(x * 0.8 + sub * 0.5) * e
    x = np.tanh(3.5 * filtre(scie(f, D) + scie(f * 1.011, D, 0.4), lambda u: 420 + 1500 * np.exp(-u / 0.2), 0.5) + 1.5 * sub)  # saturée
    return filtre(x, 2600) * e


@lru_cache(None)
def supersaw(s, d, clair=3500, pince=0.0, a=0.01, r=0.12):  # sept voix désaccordées, larges ; pince : le son se referme vite
    D = d + r * 3
    y = np.zeros((2, int(SR * D)))
    for i, c in enumerate((-0.11, -0.062, -0.02, 0, 0.021, 0.064, 0.108)):
        y += pan(scie(note(s + c * 1.3), D, (i * 0.37) % 1), (i - 3) / 3.4 * (-1) ** i)
    fc = (lambda u: 350 + clair * np.exp(-u / pince)) if pince else clair
    return filtre(y / 4, fc, 0.35 if pince else 0.1) * env(D, a, d, r)


@lru_cache(None)
def marimba(s, d=0.7, dur_=1.0):
    f, t = note(s), time(d)
    q = 0.22 * (300 / f) ** 0.4
    y = np.sin(TAU * f * t) * np.exp(-t / q) + 0.3 * dur_ * np.sin(TAU * 3.93 * f * t) * np.exp(-t / (q * 0.22)) + 0.1 * np.sin(TAU * 9.2 * f * t) * np.exp(-t / 0.012)
    return y * (1 - np.exp(-t / 0.0012)) * meurt(t) + band(rng.standard_normal(len(t)), 500, 3000) * np.exp(-t / 0.005) * 0.12


@lru_cache(None)
def kalimba(s, d=1.3):  # lame de métal sur une caisse en bois : la voix du hub
    f, t = note(s), time(d)
    y = np.sin(TAU * f * t + 0.5 * np.sin(TAU * f * 2 * t) * np.exp(-t / 0.05)) * np.exp(-t / 0.4) + 0.22 * np.sin(TAU * 5.4 * f * t) * np.exp(-t / 0.05) + 0.12 * np.sin(TAU * f * 1.004 * 2 * t) * np.exp(-t / 0.25)
    return (y + ring(d, [310, 505], [0.03, 0.02], [0.18, 0.12])) * (1 - np.exp(-t / 0.0015)) * meurt(t)


@lru_cache(None)
def harpe(s, d=1.8):
    return filtre(corde(s, d), lambda u: 6500 * np.exp(-u / 0.8) + 900)


@lru_cache(None)
def piano_e(s, d, force=0.7):  # piano électrique : doux, un peu de grelot à l'attaque
    f, D = note(s), d + 0.35
    t = time(D)
    y = np.sin(TAU * f * t + force * 1.5 * np.exp(-t / 0.5) * np.sin(TAU * f * t)) + 0.16 * np.sin(TAU * f * t + 1.1 * np.exp(-t / 0.08) * np.sin(TAU * 14 * f * t)) * np.exp(-t / 0.25)
    y *= np.exp(-t / 1.6) * env(D, 0.004, d, 0.09)
    b = 0.16 * np.sin(TAU * 4.7 * t)
    return np.stack([y * (1 + b), y * (1 - b)])


@lru_cache(None)
def flute(s, d):
    D = d + 0.15
    t = time(D)
    f = note(s) * (1 + 0.006 * np.sin(TAU * 5.1 * t) * np.clip((t - 0.18) / 0.3, 0, 1)) * (1 - 0.03 * np.exp(-t / 0.025))
    p = TAU * np.cumsum(f) / SR
    y = np.sin(p) + 0.28 * np.sin(2 * p) + 0.12 * np.sin(3 * p) + 0.04 * np.sin(4 * p)
    air = band(rng.standard_normal(len(t)), note(s) * 0.9, note(s) * 3.5) * (0.1 + 0.35 * np.exp(-t / 0.04))
    return (y + air) * env(D, 0.045, d, 0.05)


@lru_cache(None)
def cuivre(s, d, force=1.0):  # pupitre de cuivres : trois joueurs, le son s'ouvre à l'attaque
    D = d + 0.2
    t = time(D)
    y = np.zeros((2, len(t)))
    for c, cote, ret in ((-0.06, -0.6, 0), (0, 0, 0.3), (0.05, 0.6, 0.7)):
        f = note(s + c) * (1 + 0.004 * np.sin(TAU * (4.8 + ret) * t + ret * 6) * np.clip((t - 0.25) / 0.3, 0, 1)) * (1 - 0.025 * np.exp(-t / 0.02))
        y += pan(scie(f, D, ret), cote)
    b = min(note(s) * 7, 6500) * force
    y = filtre(y, lambda u: 300 + b * np.clip(u / 0.045, 0, 1) * (0.5 + 0.5 * np.exp(-u / 0.22)), 0.15)
    return np.tanh(y * 0.7) * env(D, 0.014, d, 0.055)


@lru_cache(None)
def cordes(s, d, a=0.12, clair=2800):
    D = d + 0.4
    t = time(D)
    y = np.zeros((2, len(t)))
    for i in range(6):
        g = 4.5 + 0.3 * i
        y += pan(scie(note(s + (i - 2.5) * 0.035) * (1 + 0.0035 * np.sin(TAU * g * t + i)), D, i * 0.29 % 1), (i - 2.5) / 3)
    return filtre(y / 3, clair) * env(D, a, d, 0.14)


@lru_cache(None)
def voix(s, d, a=0.15, oh=False):
    return choir((s,), d + 0.4, a, 0.5, OH if oh else AH)


@lru_cache(None)
def guitare(s, d=0.16, ouvre=1.0):  # guitare funk étouffée
    return filtre(corde(s, max(0.3, d * 2)), 3400 * ouvre)[: int(SR * max(0.3, d * 2))] * env(max(0.3, d * 2), 0.002, d, 0.03)


@lru_cache(None)
def lead(s, d, sorte="neon", depuis=None):  # voix principale ; depuis : note d'où elle glisse
    D = d + 0.15
    t = time(D)
    h = s + ((depuis - s) * np.exp(-t / 0.03) if depuis is not None else 0) + 0.12 * np.sin(TAU * 5.4 * t) * np.clip((t - 0.2) / 0.2, 0, 1)
    f = note(h)
    x = scie(f, D) + 0.8 * scie(f * 1.006, D, 0.4) + 0.5 * carre(f * 0.5, D)
    if sorte == "neon":
        return filtre(x * 0.5, lambda u: 1300 + 3200 * np.exp(-u / 0.25), 0.3) * env(D, 0.008, d, 0.05)
    return filtre(np.tanh(4 * filtre(x, 2400)), 3600) * 0.6 * env(D, 0.008, d, 0.05)  # saturé


def cloche_d_airain(s, d=3.0):  # grosse cloche, partiels d'une vraie cloche (tierce mineure comprise : gardée discrète)
    f = note(s)
    return ring(d, [f * k for k in (0.5, 1, 1.5, 2, 2.67, 3.01, 4.1)], [d * k for k in (0.5, 0.35, 0.22, 0.2, 0.12, 0.08, 0.05)], [0.7, 1, 0.35, 0.7, 0.35, 0.25, 0.2])


def foule(d, rond=False, joie=1.0):  # public : des centaines de voix fondues, sans mot
    y = np.zeros((2, int(SR * d)))
    for c, l, a in ((480, 1.35, 1), (820, 1.3, 0.8), (1250, 1.25, 0.55 * joie), (2600, 1.3, 0.22 * joie)):
        x = bruit_rond(d, c / l, c * l) if rond else noise(d, c / l, c * l)
        y += x * a * houle(d, (3, 7, 11, 17, 29, 41), 0.45)
    return y


def facile(n):  # longueur la plus proche qui se divise par 2, 3, 5 et 7 : sinon le calcul prend cinq fois plus de temps
    def reste(k):
        for p in (2, 3, 5, 7):
            while k % p == 0:
                k //= p
        return k

    return next(n + e for a in range(n) for e in (a, -a) if reste(n + e) == 1)


# --- Morceau : des pistes, puis le mixage ----------------------------------------------------------------------------------
class Morceau:
    def __init__(self, bpm, mesures, swing=0.0, temps=4):
        self.n = facile(int(round(SR * 60 / bpm * temps * mesures)))
        self.t, self.mesures, self.swing, self.temps = self.n / SR / temps / mesures, mesures, swing, temps
        self.pistes, self.coups = {}, []

    def joue(self, piste, b, x, v=1.0, cote=0.0, humain=0.004):  # b : temps depuis le début ; ce qui dépasse revient au début
        bus = self.pistes.setdefault(piste, np.zeros((2, self.n)))
        at = b + (self.swing / 4 if abs((b * 4) % 2 - 1) < 0.02 else 0)
        i = int(SR * (at * self.t + abs(rng.normal(0, humain)))) % self.n
        v *= 1 + rng.uniform(-0.07, 0.07)
        x = pan(x, cote) if x.ndim == 1 else x
        k = 0
        while k < x.shape[1]:
            m = min(x.shape[1] - k, self.n - i)
            bus[:, i : i + m] += x[:, k : k + m] * v
            k, i = k + m, 0

    def grosse(self, piste, b, x, v=1.0):  # grosse caisse : le reste s'efface dessous
        self.joue(piste, b, x, v, 0, 0)
        self.coups.append(b)

    def creux(self, fond=0.35, d=0.24):  # volume qui plonge à chaque grosse caisse, et remonte
        g = np.ones(self.n)
        m = int(SR * d)
        c = fond + (1 - fond) * np.linspace(0, 1, m) ** 1.6
        for b in self.coups:
            ix = (int(SR * b * self.t) + np.arange(m)) % self.n
            g[ix] = np.minimum(g[ix], c)
        k = np.hanning(441)
        return np.fft.irfft(np.fft.rfft(g) * np.fft.rfft(np.roll(np.pad(k / k.sum(), (0, self.n - 441)), -220)), self.n)

    def mixe(self, reglages, cible=-16.0):
        # reglages : { piste: (force en dB, dict(bas, haut, salle, part, creux, echo, large)) } ; la force est mesurée, pas devinée
        total = np.zeros((2, self.n))
        for nom, (force, o) in reglages.items():
            if nom not in self.pistes:
                continue
            x = self.pistes[nom]
            f = np.fft.rfftfreq(self.n, 1 / SR) + 1e-9
            x = np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (o.get("bas", 30) / f) ** 4) / np.sqrt(1 + (f / o.get("haut", 16000)) ** 4), self.n)
            x = x * 10 ** ((force - 20 - lufs(x)[0]) / 20)
            if "echo" in o:
                x = echo(x, o["echo"] * self.t, part=0.3, rond=True)
            if o.get("part"):
                x = reverb(x, o.get("salle", 1.4), o["part"], o.get("clair", 0.6), True)
            if "creux" in o:
                x = x * self.creux(o["creux"])
            total += x
        return self.master(total, cible)

    def master(self, y, cible):
        f = np.fft.rfftfreq(self.n, 1 / SR) + 1e-9
        Y = np.fft.rfft(y) / np.sqrt(1 + (30 / f) ** 6) / np.sqrt(1 + (f / 16500) ** 8)
        g = 1 / (1 + (f / 120) ** 4)  # graves au centre
        Y = Y * (1 - g) + Y.mean(0) * g
        p = (np.abs(Y) ** 2).sum(0)  # équilibre des hauteurs ramené vers celui d'un mixage courant, sans forcer (5 dB au plus)
        juste, ecart = (-5, -5, -5.5, -11.5, -16.5), []
        for (lo, hi), j in zip(((30, 120), (120, 400), (400, 2000), (2000, 6000), (6000, 16000)), juste):
            ecart.append(np.clip(0.75 * (j - 10 * np.log10(p[(f >= lo) & (f < hi)].sum() / p.sum())), -4, 5))
        Y = Y * 10 ** (np.interp(np.log(f), np.log((60, 220, 900, 3500, 10000)), ecart) / 20)
        y = np.fft.irfft(Y, self.n)
        k = np.pad(np.hanning(3529), (0, self.n - 3529))  # colle : compresseur doux, 2 pour 1
        r = np.sqrt(np.maximum(np.fft.irfft(np.fft.rfft((y**2).mean(0)) * np.fft.rfft(np.roll(k / k.sum(), -1764)), self.n), 1e-12))
        y = y * np.minimum(1, (np.sqrt((y**2).mean()) * 1.25 / r) ** 0.5)
        for _ in range(3):
            y = y * 10 ** ((cible - lufs(y)[0]) / 20)
            y = limite(np.where(np.abs(y) > 0.6, np.sign(y) * (0.6 + 0.4 * np.tanh((np.abs(y) - 0.6) / 0.4)), y))
        return y
