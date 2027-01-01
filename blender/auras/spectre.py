"""Aura légendaire L5 « Samouraï des âmes » : samouraï d'os et d'énergie violette ; ses côtes entourent le joueur, ses bras le protègent.
Personnage original : squelette humain sculpté, casque bas à lames rivetées, croissant ébréché au front, masque d'oni en deux mâchoires, couvre-nuque et épaulières en lamelles lacées, grandes mains aux doigts en pointe.
Repère Studio : centre du corps du joueur, l'arrière vers +Z ; le spectre regarde vers -Z.
Sculpture, texture et maillages : spectre_sculpt.py.
pose(t) et nuage(t) servent à simuler_aura.py."""
import json
import math
import os
import sys

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.dirname(ICI)]

# ---------------------------------------------------------------- mouvement
G = 2.45  # échelle de la tête
COU, L1, L2 = (0, 3.16, .66), 2.2, 2.3
MACHOIRE = (0, .44 * G, .06 * G)  # articulation
BAS = -.55  # le squelette descend autour du joueur, dont les épaules passent entre les côtes
CYCLE, GARDE = 8.0, 5.0  # à GARDE, il rugit et referme les bras devant le joueur
EMOTE = ("PoingD", "PoingG", "Poignee", "Lame", "Saya", "Regard")  # pièces de l'emote seulement
TOURS = 5  # points qui tournent autour des pieds

def opacite(nom):
    """Tout le guerrier est un spectre, sauf le visage : plein, sinon Studio dessine l'arrière du casque par-dessus."""
    return 1 if nom in ("Crane", "Machoire") else .54 if nom.startswith(("Epaule", "Casque")) else .72 if nom.startswith("Main") else .62

def doux(x):
    x = min(1, max(0, x))
    return x * x * (3 - 2 * x)

def rugit(t):
    e = t % CYCLE - GARDE
    return doux(e / .35) * (1 - doux((e - 1.5) / .8))

def pose(t):
    """[(nom du maillage, place du centre, axes en colonnes)], points suivis par des particules."""
    import numpy as np
    from gardien import segment
    from marionnettiste import rot
    C = json.load(open(f"{ICI}/objets/Spectre.json"))
    f, k, o = 2 * math.pi * t, rugit(t), []
    souffle = np.array([0, BAS + .07 * math.sin(f / 4.3), 0])
    R0 = rot("x", -.03 + .02 * math.sin(f / 4.3) - .05 * k)
    def ajoute(nom, a, R):
        o.append((nom, a + R @ np.array(C[nom]), R))
        return o[-1][1]
    for nom in ("Cage", "EpauleD", "EpauleG"):
        ajoute(nom, souffle, R0)
    tete = souffle + R0 @ np.array(COU)
    RT = R0 @ rot("y", .22 * math.sin(f / 7.1) * (1 - k)) @ rot("x", -.12 + .04 * math.sin(f / 5.3) + .14 * k)
    ajoute("Crane", tete, RT), ajoute("Casque", tete, RT)
    ajoute("Machoire", tete + RT @ np.array(MACHOIRE), RT @ rot("x", -.16 - .26 * k - .03 * math.sin(f / 2.9)))
    suivis = {"Tete": tete + RT @ np.array([0, 1.9, .9]), "Gueule": tete + RT @ np.array([0, .1, -1.0])}
    for s, l in ((1, "D"), (-1, "G")):
        suivis["Oeil" + l] = tete + RT @ np.array([s * .158, .604, -.372]) * G
        S = souffle + R0 @ np.array([s * 2.52, 2.50, .80])
        garde = np.array([s * 2.70, -.45 + .10 * math.sin(f / 3.7 + s), -2.05 + .08 * math.sin(f / 4.7 - s)])
        T = garde * (1 - k) + np.array([s * 2.05, -.30 + .30 * s, -2.10]) * k
        dehors = R0 @ np.array([s * .85, -.55, .45])
        d = np.linalg.norm(T - S)
        n, d = (T - S) / d, min(d, L1 + L2 - .03)
        a = (L1 ** 2 - L2 ** 2 + d * d) / (2 * d)
        w = dehors - n * (dehors @ n)
        E = S + n * a + w / np.linalg.norm(w) * math.sqrt(L1 ** 2 - a * a)
        for p, q, nom in ((S, E, "Bras"), (E, S + n * d, "Avant")):
            A, R = segment(p, q, dehors, s)
            ajoute(nom + l, A, R)
        ajoute("Main" + l, S + n * d, R)
        suivis["Main" + l], suivis["Epaule" + l] = S + n * d + R @ np.array([0, .8, 0]), S + np.array([s * .25, .45, 0])
    for j in range(TOURS):  # la tempête autour des pieds
        a = 2 * math.pi * (t / 2.6 + j / TOURS)
        r = 2.2 + .45 * math.sin(f / 3.1 + 2 * j)
        suivis[f"Tour{j + 1}"] = np.array([r * math.cos(a), -2.35 + .45 * math.sin(f / 2.3 + 1.7 * j), r * math.sin(a)])
    return o, suivis

def nuage(t, peau, lueur, serre=95):
    """Points colorés pour l'aperçu."""
    import numpy as np
    from dragon import lire
    A, X, K, O, I = np.random.default_rng(1), [], [], [], []
    jour = np.array([-.35, .8, -.48]) / np.linalg.norm([-.35, .8, -.48])
    for num, (nom, p, R) in enumerate(pose(t)[0]):
        v, tr = lire(f"{ICI}/objets/Spectre{nom}.mesh")
        a, b, c = (v[tr[:, i], :3] for i in range(3))
        n = np.maximum(1, np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2 * serre ** 2 * 1.6).astype(int)
        i = np.repeat(np.arange(len(tr)), n)
        a, b = A.random(i.size), A.random(i.size)
        g = a + b > 1
        a[g], b[g] = 1 - a[g], 1 - b[g]
        w = np.stack([1 - a - b, a, b], 1)
        mix = lambda col: sum(w[:, [j]] * col[tr[i, j]] for j in range(3))
        no, uv = mix(v[:, 3:6]) @ R.T, mix(v[:, 6:8])
        y, x = (np.clip(uv[:, 1], 0, .999) * peau.shape[0]).astype(int), (np.clip(uv[:, 0], 0, .999) * peau.shape[1]).astype(int)
        X.append(mix(v[:, :3]) @ R.T + p)
        O.append(np.full(i.size, opacite(nom))), I.append(np.full(i.size, num))
        K.append(np.clip(peau[y, x] * (.55 + .5 * np.clip(no @ jour, 0, 1) + 1.0 * lueur[y, x])[:, None], 0, 1))
    X, K = np.concatenate(X), np.concatenate(K)
    return X[:0], K[:0], X, K, np.concatenate(O), np.concatenate(I)
