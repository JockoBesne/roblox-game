"""Moteur des figures de la boutique (#160) : une figure = quelques poses clés, calculées image par image (30 par seconde).

Temps `u` d'une pose clé : -1 = début, 0 = le pied quitte le sol (repère Saut), 1 = réception (repère Impact), 2 = fin.
Entre 0 et 1 le personnage est en l'air (0,6 s en jeu). Mêmes durées que les deux figures de base : le code du jeu ne change pas.

Réglages d'une pose (degrés ; tous facultatifs, chacun garde sa propre courbe) :
  x y z      décalage du milieu du corps (studs), 0 = debout
  flip       rotation vers l'avant si négatif ; tilt = penché sur le côté ; twist = vrille autour du corps ; yaw = cap
  wx wy wz   taille (wx négatif = penché en avant) ; nx ny nz : tête
  bras       af = levé devant (180 = au-dessus de la tête), as_ = écarté, at = tourné, ae = coude plié
  jambes     lf = levée devant (négatif = derrière), ls = écartée, lt = tournée, lk = genou plié, lp = pointe tendue
  Préfixe r ou l pour un seul côté (raf, ras_, llk...).
  RF LF RH LH = (x, y, z, force) : cheville ou poignet posé sur ce point, y au-dessus du sol (force 0 à 1)
  sol        1 = le point le plus bas du corps est posé sur le sol
Il faut numpy."""
import json
import os

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
BASE = json.load(open(os.path.join(ICI, "base.json")))  # les deux figures de Gwendal, publiées par le groupe
TEMPS = {"JumpOverCourt": (0.2, 1.0, 1.9), "RoueSautee": (0.7333, 1.5667, 2.4333)}  # Saut, Impact, fin
SOL = -3.19
IPS = 30
# articulation : partie parente, partie, point dans la parente, point dans la partie (mannequin R15 standard)
RIG = [
    ("Root", "HumanoidRootPart", "LowerTorso", (0, -1, 0), (0, -0.2, 0)),
    ("Waist", "LowerTorso", "UpperTorso", (0, 0.2, 0), (0, -0.849, 0)),
    ("Neck", "UpperTorso", "Head", (0, 0.849, 0), (0, -0.576, 0)),
]
for cote, k in (("Left", -1), ("Right", 1)):
    RIG += [
        (cote + "Shoulder", "UpperTorso", cote + "UpperArm", (0.972 * k, 0.598, 0), (-0.501 * k, 0.419, 0)),
        (cote + "Elbow", cote + "UpperArm", cote + "LowerArm", (0, -0.355, 0), (0, 0.275, 0)),
        (cote + "Wrist", cote + "LowerArm", cote + "Hand", (0, -0.532, 0), (0, 0.132, 0)),
        (cote + "Hip", "LowerTorso", cote + "UpperLeg", (0.5 * k, -0.2, 0), (0, 0.471, 0)),
        (cote + "Knee", cote + "UpperLeg", cote + "LowerLeg", (0, -0.449, 0), (0, 0.413, 0)),
        (cote + "Ankle", cote + "LowerLeg", cote + "Foot", (0, -0.596, 0), (0, 0.106, 0)),
    ]
TAILLES = {
    "LowerTorso": (1.99, 0.4, 1), "UpperTorso": (1.94, 1.7, 1), "Head": (1.16, 1.18, 1.16),
    "UpperArm": (1, 1.24, 1), "LowerArm": (1, 1.12, 1), "Hand": (0.98, 0.32, 1.03),
    "UpperLeg": (0.99, 1.36, 0.97), "LowerLeg": (0.99, 1.3, 0.97), "Foot": (1.01, 0.31, 1),
}


def taille(partie):
    return np.array(TAILLES.get(partie) or TAILLES[partie.replace("Left", "").replace("Right", "")]) * (0.9 if "Arm" in partie else 1)


def rx(a): a = np.radians(a); c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): a = np.radians(a); c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(a): a = np.radians(a); c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def courbe(cles, u):
    """Courbe douce qui passe par chaque valeur sans la dépasser (cubique monotone)."""
    us, vs = zip(*cles)
    if u <= us[0]:
        return vs[0]
    if u >= us[-1]:
        return vs[-1]
    i = max(k for k in range(len(us)) if us[k] <= u)
    d = [(vs[k + 1] - vs[k]) / (us[k + 1] - us[k]) for k in range(len(us) - 1)]

    def pente(k):
        if k == 0 or k == len(us) - 1:
            return 0
        a, b = d[k - 1], d[k]
        return 0 if a * b <= 0 else 2 * a * b / (a + b)
    h = us[i + 1] - us[i]
    t = (u - us[i]) / h
    return ((2 * t**3 - 3 * t**2 + 1) * vs[i] + (t**3 - 2 * t**2 + t) * h * pente(i) + (3 * t**2 - 2 * t**3) * vs[i + 1] + (t**3 - t**2) * h * pente(i + 1))


DEFAUT = {"as_": 8, "ae": 12, "ls": 3}
COMMUNS = ("af", "as_", "at", "ae", "lf", "ls", "lt", "lk", "lp")
POINTS = ("RF", "LF", "RH", "LH")
CONNUS = {"x", "y", "z", "flip", "tilt", "twist", "yaw", "wx", "wy", "wz", "nx", "ny", "nz", "sol", *COMMUNS, *POINTS, *(c + n for c in "rl" for n in COMMUNS), *(p + str(i) for p in POINTS for i in range(4))}


def ranger(poses):
    """[(u, {réglage: valeur})] -> une courbe par réglage ; un réglage commun est donné aux deux côtés."""
    pistes = {}
    for u, pose in sorted(poses, key=lambda p: p[0]):
        assert not set(pose) - CONNUS, f"réglage inconnu : {set(pose) - CONNUS}"
        plein = {}
        for nom, v in pose.items():
            if nom in COMMUNS:
                plein.setdefault("r" + nom, v)
                plein.setdefault("l" + nom, v)
        plein.update({n: v for n, v in pose.items() if n not in COMMUNS})
        for nom, v in plein.items():
            if nom in POINTS:
                for i, w in enumerate(v):
                    pistes.setdefault(nom + str(i), []).append((u, w))
            else:
                pistes.setdefault(nom, []).append((u, v))
    for nom in POINTS:  # un point posé ne tire pas le membre avant sa première pose clé
        force = pistes.get(nom + "3")
        if force and force[0][1] > 0:
            force.insert(0, (force[0][0] - 0.2, 0))
    return pistes


def lire(pistes, nom, u):
    if nom in pistes:
        return courbe(pistes[nom], u)
    return DEFAUT.get(nom[1:], 0) if nom[0] in "rl" else 0


def enchainer(transforms):
    """Place chaque partie dans le repère de la HumanoidRootPart."""
    parties = {"HumanoidRootPart": (np.eye(3), np.zeros(3))}
    for nom, parent, partie, dans_parent, dans_partie in RIG:
        R, p = parties[parent]
        r, d = transforms.get(nom, (np.eye(3), np.zeros(3)))
        o = p + R @ (np.array(dans_parent) + d)
        Q = R @ r
        parties[partie] = (Q, o - Q @ np.array(dans_partie))
    return parties


def viser(hanche, but, a, b, vers):
    """Deux os a et b, de `hanche` à `but`, pli tourné vers `vers` : rotation du premier os (monde) et angle du pli."""
    d = but - hanche
    far = min(max(np.linalg.norm(d), abs(a - b) + 0.02), (a + b) * 0.999)
    ligne = d / np.linalg.norm(d)
    cote = np.cross(ligne, vers)
    cote /= np.linalg.norm(cote)
    haut = -ligne
    R = np.stack([cote, haut, np.cross(cote, haut)], 1)
    ouvre = np.degrees(np.arccos(np.clip((a * a + far * far - b * b) / (2 * a * far), -1, 1)))
    pli = np.degrees(np.arccos(np.clip((far * far - a * a - b * b) / (2 * a * b), -1, 1)))
    return R @ rx(ouvre), pli


def pose(pistes, u):
    v = lambda nom: lire(pistes, nom, u)
    corps = ry(v("yaw")) @ rx(v("flip")) @ rz(v("tilt")) @ ry(v("twist"))
    plus = lambda axe: courbe(pistes["+" + axe], u) if "+" + axe in pistes else 0
    milieu = np.array([v("x"), v("y") + 0.6 + plus("y"), v("z") + plus("z")])
    t = {
        "Root": (corps, milieu - corps @ np.array([0, 0.6, 0])),
        "Waist": (rx(v("wx")) @ ry(v("wy")) @ rz(v("wz")), np.zeros(3)),
        "Neck": (rx(v("nx")) @ ry(v("ny")) @ rz(v("nz")), np.zeros(3)),
    }
    for cote, c, k in (("Right", "r", 1), ("Left", "l", -1)):
        t[cote + "Shoulder"] = (rx(v(c + "af")) @ rz(k * v(c + "as_")) @ ry(k * v(c + "at")), np.zeros(3))
        t[cote + "Elbow"] = (rx(v(c + "ae")), np.zeros(3))
        t[cote + "Hip"] = (rx(v(c + "lf")) @ rz(k * v(c + "ls")) @ ry(-k * v(c + "lt")), np.zeros(3))
        t[cote + "Knee"] = (rx(-v(c + "lk")), np.zeros(3))
        t[cote + "Ankle"] = (rx(-v(c + "lp")), np.zeros(3))
    sol = np.clip(v("sol"), 0, 1) * (np.clip((u - 0.9) / 0.1, 0, 1) if u >= 0 else 1)  # jamais en l'air
    for passe in range(2 if sol else 1):
        parties = enchainer(t)
        for point in POINTS:
            force = np.clip(lire(pistes, point + "3", u), 0, 1) if point + "3" in pistes else 0
            if force <= 0:
                continue
            but = np.array([v(point + "0"), SOL + v(point + "1"), v(point + "2")])
            cote = "Right" if point[0] == "R" else "Left"
            jambe = point[1] == "F"
            parent = "LowerTorso" if jambe else "UpperTorso"
            R, p = parties[parent]
            k = 1 if cote == "Right" else -1
            attache = p + R @ (np.array((0.5 * k, -0.2, 0)) if jambe else np.array((0.972 * k, 0.598, 0)))
            if jambe:
                vers = R @ np.array([0.35 * k, 0, -1])
                Q, pli = viser(attache, but, 0.92, 1.009, vers)
                neuf = {"Hip": R.T @ Q, "Knee": rx(-pli)}
                plat = (Q @ rx(-pli)).T @ ry(v("yaw") + v("twist") * 0 - 12 * k)
                neuf["Ankle"] = plat
            else:
                decale = np.array([-0.501 * k + 0.501 * k, 0.774, 0])
                Q, pli = viser(attache, but, decale[1], 0.807, R @ np.array([0.3 * k, -0.4, 1]))
                Q, pli = Q @ ry(180), pli  # le coude plie vers l'avant du bras
                neuf = {"Elbow": rx(pli), "Shoulder": R.T @ Q}
            for nom, r in neuf.items():
                t[cote + nom] = (melange(t[cote + nom][0], r, force), np.zeros(3))
        parties = enchainer(t)
        if sol:
            bas = min(coins(n, parties[n])[:, 1].min() for n in parties if n != "HumanoidRootPart")
            r, p = t["Root"]
            t["Root"] = (r, p + np.array([0, (SOL - bas) * sol, 0]))
    return t


def recaler(figure, pistes):
    """En l'air, pose le corps sur celui de la figure de base (rien au départ ni à la réception) : milieu sur milieu, puis
    jusqu'à 0,6 stud de mieux si ça couvre mieux les membres que les balles touchent."""
    cles = {"y": [(-0.15, 0)], "z": [(-0.15, 0)]}
    essais = [np.array((0, y, z)) for y in np.linspace(-0.6, 0.6, 7) for z in np.linspace(-0.6, 0.6, 7)]
    for u in (0.12, 0.25, 0.38, 0.5, 0.62, 0.75, 0.86):
        b = segments(enchainer(base(figure, u)))[0]
        s, rayons = segments(enchainer(pose(pistes, u)))
        d = b.mean(0) - s.mean(0)
        vide = lambda e: np.percentile((np.linalg.norm(b[:, None] - (s + d + e)[None], axis=2) - rayons).min(1), 92) + 0.2 * np.linalg.norm(e)
        d = d + min(essais, key=vide)
        cles["y"].append((u, d[1]))
        cles["z"].append((u, d[2]))
    for axe in "yz":
        cles[axe].append((1, 0))
        pistes["+" + axe] = cles[axe]
    return pistes


def quat(m):
    w = np.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = np.sqrt(max(0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2
    y = np.sqrt(max(0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2
    z = np.sqrt(max(0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2
    return np.array([w, np.copysign(x, m[2, 1] - m[1, 2]), np.copysign(y, m[0, 2] - m[2, 0]), np.copysign(z, m[1, 0] - m[0, 1])])


def melange(a, b, k):
    p, q = quat(a), quat(b)
    q = q if p @ q >= 0 else -q
    w, x, y, z = (lambda r: r / np.linalg.norm(r))(p + (q - p) * k)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def coins(nom, place):
    R, p = place
    s = taille(nom) / 2
    return np.array([p + R @ (s * np.array((i, j, k))) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)])


def vers_u(figure, t):
    saut, impact, fin = TEMPS[figure]
    return t / saut - 1 if t < saut else (t - saut) / (impact - saut) if t < impact else 1 + (t - impact) / (fin - impact)


def vers_t(figure, u):
    saut, impact, fin = TEMPS[figure]
    return (u + 1) * saut if u < 0 else saut + u * (impact - saut) if u < 1 else impact + (u - 1) * (fin - impact)


def base(figure, u):
    """Transforms de la figure de base au temps u (l'image la plus proche)."""
    image = min(BASE[figure], key=lambda f: abs(f["t"] - vers_t(figure, u)))["poses"]
    return {nom: (np.array(image[partie][3:]).reshape(3, 3), np.array(image[partie][:3])) for nom, _, partie, _, _ in RIG}


MEMBRES = [p for _, _, p, _, _ in RIG]


def segments(parties):
    """Axe de chaque membre (6 points) et rayon, comme Shared/FigurePoses."""
    pts, rayons = [], []
    for nom in MEMBRES:
        R, p = parties[nom]
        s = taille(nom)
        axe = int(np.argmax(s))
        r = float(np.sort(s)[1]) / 2
        for k in np.linspace(-1, 1, 6):
            e = np.zeros(3)
            e[axe] = k * max(s[axe] / 2 - r, 0)
            pts.append(p + R @ e)
            rayons.append(r)
    return np.array(pts), np.array(rayons)


def ecart(figure, pistes):
    """Pour chaque instant en l'air : distance entre le corps que le serveur teste (base) et le corps que l'on voit.
    Sous 1,5 (rayon d'une balle), une balle qui touche passe toujours visiblement contre le joueur."""
    tout = []
    for u in np.linspace(0, 1, 13):
        b, rb = segments(enchainer(base(figure, u)))
        s, rs = segments(enchainer(pose(pistes, u)))
        d = np.linalg.norm(b[:, None] - s[None], axis=2) - rs[None]
        tout.append(np.maximum(d.min(1), 0))
    return np.array(tout)
