"""Moteur des emotes de la boutique (#160) : une emote = quelques poses clés (secondes), calculées 30 fois par seconde.

Réglages d'une pose (degrés et studs ; tous facultatifs, chacun garde sa propre courbe douce) :
  x y z      décalage du bassin (0 = debout) ; il descend tout seul si un pied posé est trop loin
  flip       corps penché en avant si négatif ; tilt = sur le côté ; yaw = cap (positif = vers sa gauche)
  pivot      il se tourne avec ses pieds ; wx wy wz : taille (wx négatif = en avant) ; nx ny nz : tête (nx positif = lève le menton)
  bras       af = levé devant (180 = au-dessus de la tête), as_ = écarté, at = tourné, ae = coude plié, hx hy hz = poignet
  jambes     lf = levée devant, ls = écartée, lk = genou plié, lp = pointe tendue (sans effet si le pied est posé)
  Préfixe r ou l pour un seul côté (raf, llk...).
  RF LF      (x, hauteur, z, force) : pied posé là ; rfo = pointe vers l'extérieur, rfp = talon levé
  RT LT      (x, y, z, force) : poignet amené sur ce point, dans le repère du buste (menton à y 0,85 ; avant = z négatif)
  RC LC      (x, y, z) : direction du coude, même repère
Ondes : petits mouvements ajoutés par-dessus (respirer, trembler, se balancer) : (réglage, ampleur, période, phase, début, fin).
Il faut numpy."""
import numpy as np

SOL, IPS = -3.19, 30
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
    "UpperArm": (0.9, 1.12, 0.9), "LowerArm": (0.9, 1.0, 0.9), "Hand": (0.88, 0.29, 0.93),
    "UpperLeg": (0.99, 1.36, 0.97), "LowerLeg": (0.99, 1.3, 0.97), "Foot": (1.01, 0.31, 1),
}
CUISSE, TIBIA, CHEVILLE = 0.92, 1.009, 0.261
MEMBRES = [p for _, _, p, _, _ in RIG]
DEFAUT = {"as_": 8, "ae": 12, "ls": 3, "fo": 8}
COMMUNS = ("af", "as_", "at", "ae", "hx", "hy", "hz", "lf", "ls", "lt", "lk", "lp", "fo", "fp")
POINTS = {"RF": 4, "LF": 4, "RT": 4, "LT": 4, "RC": 3, "LC": 3}
COUDE = np.array([0.55, -0.85, 0.35])
# la tête et les bouts de bras suivent le corps avec un léger retard : le geste a du poids
RETARDS = {"nx": 0.05, "ny": 0.03, "nz": 0.06, "wx": 0.02, "wz": 0.03, "ae": 0.04, "hx": 0.07, "hy": 0.07, "hz": 0.07}


def rx(a): a = np.radians(a); c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): a = np.radians(a); c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(a): a = np.radians(a); c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def unit(v):
    return v / (np.linalg.norm(v) + 1e-9)


def taille(partie):
    return np.array(TAILLES.get(partie) or TAILLES[partie.replace("Left", "").replace("Right", "")])


class Courbe:
    """Passe par chaque valeur sans la dépasser (cubique monotone) ; dans une boucle, la fin s'enchaîne avec le début."""

    def __init__(self, cles, boucle):
        self.t, self.v = map(list, zip(*sorted(dict(cles).items())))
        t, v = self.t, self.v
        d = [(v[i + 1] - v[i]) / (t[i + 1] - t[i]) for i in range(len(t) - 1)]

        def douce(a, b):
            return 0 if a * b <= 0 else 2 * a * b / (a + b)
        self.p = [0 if i in (0, len(t) - 1) else douce(d[i - 1], d[i]) for i in range(len(t))]
        if boucle and boucle[0] in t and boucle[1] in t:
            a, b = t.index(boucle[0]), t.index(boucle[1])
            if b > a:
                assert abs(v[a] - v[b]) < 1e-6, ("la boucle ne se referme pas", v[a], v[b])
                self.p[a] = self.p[b] = douce(d[b - 1], d[a])

    def __call__(self, x):
        t, v, p = self.t, self.v, self.p
        if x <= t[0]:
            return v[0]
        if x >= t[-1]:
            return v[-1]
        i = int(np.searchsorted(t, x, "right")) - 1
        h = t[i + 1] - t[i]
        s = (x - t[i]) / h
        return (2 * s**3 - 3 * s**2 + 1) * v[i] + (s**3 - 2 * s**2 + s) * h * p[i] + (3 * s**2 - 2 * s**3) * v[i + 1] + (s**3 - s**2) * h * p[i + 1]


def deplier(pose):
    """Un réglage commun est donné aux deux côtés ; un point donne trois ou quatre nombres."""
    plein = {}
    for nom, v in pose.items():
        if nom in COMMUNS:
            plein.setdefault("r" + nom, v)
            plein.setdefault("l" + nom, v)
        elif nom in POINTS:
            v = tuple(v) + (1,) * (POINTS[nom] - len(v))
            plein.update({nom + str(i): w for i, w in enumerate(v)})
    plein.update({n: v for n, v in pose.items() if n not in COMMUNS and n not in POINTS})
    return plein


class Emote:
    def __init__(self, poses, boucle=None, ondes=(), reperes=(), duree=None):
        """poses : [(t, {...})] ; boucle : (début, fin) rejouée jusqu'à ce que le joueur bouge ; reperes : {nom: t} pour les effets."""
        pistes = {}
        for t, pose in sorted(poses, key=lambda p: p[0]):
            for nom, v in deplier(pose).items():
                pistes.setdefault(nom, []).append((t, float(v)))
        for nom, cles in pistes.items():  # un point donné en route : le membre y va depuis sa pose libre
            if nom[:2] in ("RF", "LF", "RT", "LT") and nom[2:] == "3" and cles[0][0] > 0 and cles[0][1] > 0:
                cles.insert(0, (max(0, cles[0][0] - 0.3), 0.0))
            elif cles[0][0] > 0 and nom[:2] not in POINTS:  # un réglage qui arrive en route part de sa valeur au repos
                cles.insert(0, (0, float(DEFAUT.get(nom[1:], 0) if nom[0] in "rl" else 0)))
        self.duree = duree or max(t for t, _ in poses)
        self.boucle = boucle
        if boucle:  # ce que la dernière pose ne dit pas reprend la valeur du début de la boucle
            for nom, cles in pistes.items():
                debut = Courbe(cles, None)(boucle[0])
                cles[:] = [c for c in cles if c[0] not in boucle] + [(boucle[0], debut), (boucle[1], debut)]
        self.pistes = {nom: Courbe(cles, boucle) for nom, cles in pistes.items()}
        self.ondes, self.reperes = list(ondes), dict(reperes)

    def lire(self, nom, t):
        r = RETARDS.get(nom, RETARDS.get(nom[1:], 0) if nom[0] in "rl" else 0)
        if r and self.boucle:
            a, b = self.boucle
            if a > 0:  # pas de retard aux deux bouts de la boucle : elle se referme juste
                r *= np.clip(min(abs(t - a), abs(b - t)) / 0.25, 0, 1)
            elif t - r < a:
                t += b - a
        v = self.pistes[nom](t - r) if nom in self.pistes else DEFAUT.get(nom[1:], 0) if nom[0] in "rl" else 0
        for onde in self.ondes:
            if onde[0] == nom:
                _, ampleur, periode, phase, *bornes = onde
                a, b = bornes or (-1, 1e9)
                if a - 0.3 < t < b + 0.3:
                    v += ampleur * np.sin(2 * np.pi * (t / periode + phase)) * np.clip((t - a) / 0.3 + 1e-9, 0, 1) * np.clip((b - t) / 0.3 + 1e-9, 0, 1)
        return v

    def pose(self, t):
        v = lambda nom: self.lire(nom, t)
        a = lambda nom, n: np.array([v(nom + str(i)) for i in range(n)])
        tour = ry(v("pivot"))
        corps = tour @ ry(v("yaw")) @ rx(v("flip")) @ rz(v("tilt"))
        bassin = tour @ np.array([v("x"), 0, v("z")]) + np.array([0, v("y"), 0])
        nul = np.zeros(3)
        o = {"Waist": (rx(v("wx")) @ ry(v("wy")) @ rz(v("wz")), nul), "Neck": (rx(v("nx")) @ ry(v("ny")) @ rz(v("nz")), nul)}
        # le corps tourne autour du bassin (0,8 sous le centre)
        pivot = np.array([0, -0.8, 0])
        place = lambda b: (corps, b + pivot - corps @ pivot - np.array([0, -1, 0]) + corps @ np.array([0, -1, 0]))
        pieds = {}
        for cote, c, k in (("Right", "r", 1), ("Left", "l", -1)):
            force = np.clip(v(c.upper() + "F3"), 0, 1) if c.upper() + "F3" in self.pistes else 0
            if force > 0:
                x, h, z = a(c.upper() + "F", 3)
                leve = np.radians(max(v(c + "fp"), 0))
                pieds[cote] = (tour @ np.array([x, 0, z]) + np.array([0, SOL + h + CHEVILLE * np.cos(leve) + 0.42 * np.sin(leve), 0]), force)
        for _ in range(3):  # le bassin descend juste assez pour que les pieds touchent
            o["Root"] = place(bassin)
            R, p = enchainer({"Root": o["Root"]}, 1)["LowerTorso"]
            trop = 0
            for cote, (but, force) in pieds.items():
                hanche = p + R @ np.array([0.5 if cote == "Right" else -0.5, -0.2, 0])
                plat = min(np.hypot(*(hanche - but)[[0, 2]]), 1.8)
                trop = max(trop, force * ((hanche - but)[1] - np.sqrt((0.997 * (CUISSE + TIBIA))**2 - plat**2)))
            if trop < 1e-3:
                break
            bassin = bassin - np.array([0, trop, 0])
        for cote, c, k in (("Right", "r", 1), ("Left", "l", -1)):
            o[cote + "Shoulder"] = (rx(v(c + "af")) @ rz(k * v(c + "as_")) @ ry(k * v(c + "at")), nul)
            o[cote + "Elbow"] = (rx(v(c + "ae")), nul)
            o[cote + "Wrist"] = (rx(v(c + "hx")) @ ry(v(c + "hy")) @ rz(v(c + "hz")), nul)
            o[cote + "Hip"] = (rx(v(c + "lf")) @ rz(k * v(c + "ls")) @ ry(-k * v(c + "lt")), nul)
            o[cote + "Knee"] = (rx(-v(c + "lk")), nul)
            o[cote + "Ankle"] = (rx(-v(c + "lp")), nul)
            G = c.upper()
            if cote in pieds:
                but, force = pieds[cote]
                hanche = p + R @ np.array([0.5 * k, -0.2, 0])
                sortie = tour @ ry(-k * v(c + "fo"))
                Q, pli = jambe(hanche, but, sortie @ np.array([0.12 * k, 0, -1]))
                pose = {"Hip": R.T @ Q, "Knee": rx(-pli), "Ankle": (Q @ rx(-pli)).T @ sortie @ rx(-max(v(c + "fp"), 0))}
                for nom, r in pose.items():
                    o[cote + nom] = (melange(o[cote + nom][0], r, force), nul)
            force = np.clip(v(G + "T3"), 0, 1) if G + "T3" in self.pistes else 0
            if force > 0:
                vers = a(G + "C", 3) if G + "C0" in self.pistes else COUDE * (k, 1, 1)
                Q, pli = bras(a(G + "T", 3) - np.array([0.972 * k, 0.598, 0]), vers, k)
                o[cote + "Shoulder"] = (melange(o[cote + "Shoulder"][0], Q, force), nul)
                o[cote + "Elbow"] = (melange(o[cote + "Elbow"][0], rx(pli), force), nul)
        return o

    def images(self):
        return [(i / IPS, self.pose(i / IPS)) for i in range(round(self.duree * IPS) + 1)]


def jambe(hanche, but, vers):
    """Cuisse et tibia de la hanche à la cheville, genou tourné vers `vers` : rotation de la cuisse (monde), pli."""
    d = but - hanche
    far = np.clip(np.linalg.norm(d), 0.25, (CUISSE + TIBIA) * 0.999)
    ligne = unit(d)
    cote = unit(np.cross(ligne, vers))
    R = np.stack([cote, -ligne, np.cross(cote, -ligne)], 1)
    ouvre = np.degrees(np.arccos(np.clip((CUISSE**2 + far**2 - TIBIA**2) / (2 * CUISSE * far), -1, 1)))
    pli = np.degrees(np.arccos(np.clip((far**2 - CUISSE**2 - TIBIA**2) / (2 * CUISSE * TIBIA), -1, 1)))
    return R @ rx(ouvre), pli


def bras(but, vers, k):
    """Épaule au poignet : `but` depuis l'épaule, coude tourné vers `vers`. Le bras est décalé de 0,501 sur le côté de l'épaule."""
    haut, bas = 0.774, 0.807
    far = np.clip(np.linalg.norm(but), 0.72, 1.655)
    pli = np.degrees(np.arccos(np.clip((far**2 - 0.251 - haut**2 - bas**2) / (2 * haut * bas), -1, 1)))
    coude = np.array([0.501 * k, -haut, 0])
    poignet = coude + rx(pli) @ np.array([0, -bas, 0])
    a1, a2 = unit(poignet), unit(but)
    b1, b2 = unit(coude - a1 * (coude @ a1)), unit(vers - a2 * (vers @ a2))
    return np.stack([a2, b2, np.cross(a2, b2)], 1) @ np.stack([a1, b1, np.cross(a1, b1)], 1).T, pli


def quat(m):
    w = np.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = np.sqrt(max(0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2
    y = np.sqrt(max(0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2
    z = np.sqrt(max(0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2
    return np.array([w, np.copysign(x, m[2, 1] - m[1, 2]), np.copysign(y, m[0, 2] - m[2, 0]), np.copysign(z, m[1, 0] - m[0, 1])])


def melange(a, b, k):
    if k >= 1:
        return b
    p, q = quat(a), quat(b)
    q = q if p @ q >= 0 else -q
    w, x, y, z = unit(p + (q - p) * k)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def enchainer(transforms, combien=99):
    """Place chaque partie dans le repère de la HumanoidRootPart."""
    parties = {"HumanoidRootPart": (np.eye(3), np.zeros(3))}
    for nom, parent, partie, dans_parent, dans_partie in RIG[:combien]:
        R, p = parties[parent]
        r, d = transforms.get(nom, (np.eye(3), np.zeros(3)))
        Q = R @ r
        parties[partie] = (Q, p + R @ (np.array(dans_parent) + d) - Q @ np.array(dans_partie))
    return parties


def coins(nom, place):
    R, p = place
    s = taille(nom) / 2
    return np.array([p + R @ (s * np.array((i, j, k))) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)])


def miroir(pose):
    """La même pose de l'autre côté."""
    o = {}
    for nom, v in pose.items():
        if nom in ("x", "tilt", "yaw", "pivot", "wy", "wz", "ny", "nz"):
            o[nom] = -v
        elif nom in POINTS:
            o[{"R": "L", "L": "R"}[nom[0]] + nom[1]] = (-v[0], *v[1:])
        elif nom[0] in "rl" and nom[1:] in COMMUNS:
            o[{"r": "l", "l": "r"}[nom[0]] + nom[1:]] = -v if nom[1:] in ("hy", "hz") else v
        else:
            o[nom] = v
    return o


if __name__ == "__main__":  # contrôle : le poignet et la cheville arrivent où on les demande
    e = Emote([(0, dict(RT=(0.3, 0.7, -1.1), LT=(-0.4, -0.5, -0.8), RF=(0.7, 0, -0.3), LF=(-0.6, 0, 0.4), wy=20, flip=-10, y=-0.3))])
    p = enchainer(e.pose(0))
    R, c = p["UpperTorso"]
    for cote, but in (("Right", (0.3, 0.7, -1.1)), ("Left", (-0.4, -0.5, -0.8))):
        Q, d = p[cote + "LowerArm"]
        assert np.linalg.norm(R.T @ (d + Q @ np.array([0, -0.532, 0]) - c) - but) < 1e-3, cote
    for cote in ("Right", "Left"):
        assert abs(coins(cote + "Foot", p[cote + "Foot"])[:, 1].min() - SOL) < 0.02, (cote, coins(cote + "Foot", p[cote + "Foot"])[:, 1].min() - SOL)
    print("ok")
