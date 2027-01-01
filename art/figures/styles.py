"""Les styles de figures de la boutique, du commun au mythique : les poses clés (voir moteur.py pour les réglages).
Chaque style refait les 2 figures du jeu : JumpOverCourt (vers l'avant, on le voit de dos) et RoueSautee (sur le côté : le
personnage regarde là où il va, on le voit de profil).
Règle : UN geste par figure, reconnaissable sans effets et tenu l'essentiel du vol (contrôle : comparer.py). Le corps testé par
les balles reste celui des figures de base ; exporter.py refuse une pose qui s'en éloigne trop. En l'air, y et z sont recalés
tout seuls sur la figure de base : ne les régler qu'au sol."""

DEBOUT = dict(y=0, z=0, flip=0, tilt=0, twist=0, yaw=0, wx=0, wy=0, wz=0, nx=0, ny=0, nz=0, af=0, as_=8, at=0, ae=12, lf=0, ls=3, lt=0, lk=0, lp=0, sol=1)


def elan(**plie):
    """Prise d'élan (presque invisible en jeu : l'animation démarre juste avant le saut)."""
    creux = dict(y=-0.7, z=0.1, flip=-28, wx=-12, nx=15, af=-55, ae=25, lf=62, lk=78, lp=-18, sol=1)
    creux.update(plie)
    return [(-1, DEBOUT), (-0.6, creux)]


def fin(tour=0, vrille=0, **pose):
    """Retour debout ; `tour` et `vrille` : tours complets déjà faits, en degrés."""
    p = dict(DEBOUT, flip=tour, twist=vrille)
    p.update(pose)
    return [(2, p)]


def alterne(u0, u1, n, un, autre):
    """n + 1 poses de u0 à u1 où la droite fait `un` pendant que la gauche fait `autre`, puis l'inverse (courir, pédaler, nager)."""
    cote = lambda k, p: {k + nom: v for nom, v in p.items()}
    return [(u0 + (u1 - u0) * i / n, {**cote("r", un if i % 2 == 0 else autre), **cote("l", autre if i % 2 == 0 else un)}) for i in range(n + 1)]


STYLES = {}

# ------------------------------------------------------------------ COMMUNS : de nouvelles animations

# Ninja : boule qui file en triple salto, réception accroupie une main au sol ; sur le côté, la course bras en arrière.
BOULE = dict(wx=-24, nx=-28, af=48, as_=6, at=0, ae=69, lf=108, ls=5, lk=114, lp=25)
STYLES["Shinobi"] = {
    "JumpOverCourt": elan(flip=-40, wx=-25) + [
        (0, dict(flip=-45, wx=-28, nx=5, af=35, as_=12, ae=50, lf=50, lk=70, lp=30, sol=0)),
        (0.14, dict(flip=-160, **BOULE)),
        (0.8, dict(flip=-955, **BOULE)),
        (0.91, dict(flip=-1060, wx=-28, nx=-5, af=25, as_=28, ae=40, lf=100, lk=115, lp=0, sol=0)),
        (1, dict(y=-0.9, z=-0.1, flip=-1105, wx=-18, nx=25, raf=65, rae=15, laf=-60, lae=10, rlf=100, llf=70, rls=25, lls=30, rlk=120, llk=95, sol=1, RH3=0, RF=(0.6, 0.26, -0.7, 0), LF=(-1.0, 0.3, 0.9, 0))),
        (1.12, dict(y=-1.35, z=-0.1, flip=-1120, wx=-22, nx=45, laf=-75, RH=(0.75, 0.3, -1.6, 1), RF=(0.6, 0.26, -0.7, 1), LF=(-1.0, 0.3, 0.9, 1))),
        (1.5, dict(y=-1.3, z=-0.15, flip=-1118, wx=-22, nx=48, laf=-80, RH=(0.75, 0.3, -1.6, 1), RF=(0.6, 0.26, -0.7, 1), LF=(-1.0, 0.3, 0.9, 1))),
        (1.75, dict(y=-0.5, flip=-1095, wx=-8, nx=15, laf=-40, RH=(0.75, 0.6, -1.4, 0), RF=(0.55, 0.26, -0.4, 0.8), LF=(-0.7, 0.3, 0.5, 0.8))),
    ] + fin(-1080, 0, RF=(0.5, 0.26, 0, 0), LF=(-0.5, 0.26, 0, 0)),
    "RoueSautee": elan(flip=-45, af=-40) + [
        (0, dict(flip=-48, wx=-18, nx=45, af=-42, as_=14, ae=0, sol=0)),
        (0.2, dict(flip=-58, wx=-20, nx=62, af=-38, as_=12, ae=0)),
        (0.8, dict(flip=-58, wx=-20, nx=62, af=-38, as_=12, ae=0)),
        # il freine en travers, une main au sol
        (1, dict(y=-0.9, z=0.3, flip=-30, twist=20, wx=-15, nx=35, af=-45, as_=25, ae=5, sol=1, RF=(0.9, 0.26, 0.3, 0), LF=(-0.9, 0.26, -1.3, 0), LH=(-1.1, 0.3, 0.6, 0))),
        (1.15, dict(y=-1.5, z=0.35, flip=-8, twist=40, wx=-25, nx=30, raf=-60, rae=0, RF=(0.8, 0.26, 0.6, 1), LF=(-0.9, 0.26, -1.4, 1), LH=(-0.9, 0.3, -0.35, 1))),
        (1.5, dict(y=-1.45, z=0.1, flip=-4, twist=30, wx=-25, nx=32, raf=-70, rae=0, RF=(0.8, 0.26, 0.5, 1), LF=(-0.9, 0.26, -1.4, 1), LH=(-0.9, 0.3, -0.45, 1))),
    ] + alterne(0, 0.9, 6, dict(lf=112, lk=80, ls=3, lp=0), dict(lf=-8, lk=35, ls=3, lp=45)) + fin(0, 0, RF=(0.5, 0.26, 0, 0), LF=(-0.5, 0.26, 0, 0), LH=(-1, 1.2, 0, 0)),
}

# Parkour : salto arrière grand ouvert en avançant (« gainer ») ; sur le côté, il franchit un obstacle pieds devant. Il repart en courant.
FOULEE, APPUI = dict(lf=72, lk=80, ls=2, lp=-5, af=-45, as_=10, ae=80), dict(lf=-28, lk=45, ls=2, lp=35, af=60, as_=6, ae=90)
STYLES["FreeRunner"] = {
    "JumpOverCourt": elan(af=60) + [
        (0, dict(flip=-6, wx=10, nx=12, af=130, as_=55, ae=10, rlf=60, llf=-15, rlk=10, llk=15, ls=8, lp=40, sol=0)),
        (0.16, dict(flip=84, wx=16, nx=30, af=117, as_=78, ae=8, rlf=80, llf=5, rlk=8, llk=20, ls=22, lp=50)),
        (0.42, dict(flip=96, wx=0, nx=25, af=60, as_=74, ae=10, rlf=94, llf=49, rlk=20, llk=87, ls=28, lp=45)),
        (0.72, dict(flip=204, wx=-8, nx=15, af=40, as_=80, ae=15, rlf=60, llf=85, rlk=45, llk=80, ls=28, lp=30)),
        (0.84, dict(flip=345, wx=-10, nx=10, af=40, as_=50, ae=40, ls=12, sol=0)),
        (1, dict(y=-0.4, z=0.1, flip=350, wx=-6, nx=8, sol=1)),
        (1.7, dict(y=-0.2, flip=346, wx=-6, nx=12)),
    ] + alterne(0.95, 1.8, 4, FOULEE, APPUI) + fin(360),
    "RoueSautee": elan(af=30) + [
        (0, dict(flip=-8, wx=-8, nx=5, af=40, as_=20, ae=25, rlf=95, llf=25, rlk=45, llk=55, ls=4, lp=20, sol=0)),
        # assis dans le vide, les deux mains poussent sur l'obstacle derrière lui
        (0.18, dict(flip=26, wx=-14, nx=-4, af=-42, as_=20, ae=0, lf=92, ls=5, lk=4, lp=15)),
        (0.66, dict(flip=44, wx=-24, nx=-12, af=-66, as_=20, ae=0, lf=84, ls=5, lk=2, lp=15)),
        (1, dict(y=-0.3, flip=-12, wx=-8, nx=10, sol=1)),
        (1.7, dict(y=-0.2, flip=-14, wx=-6, nx=12)),
    ] + alterne(0.95, 1.8, 4, FOULEE, APPUI) + fin(0),
}

# Breakdance : vrille jambes en V puis il tourne sur la tête ; sur le côté il tourne sur les mains et se fige sur une seule.
STYLES["BBoy"] = {
    "JumpOverCourt": elan(af=10, twist=-20) + [
        (0, dict(flip=-42, twist=20, nx=10, raf=140, laf=40, as_=35, ae=20, rlf=-35, llf=30, ls=20, lk=15, lp=20, sol=0)),
        (0.25, dict(flip=-88, twist=-90, wx=-10, raf=110, laf=30, as_=60, ae=30, rlf=45, llf=-20, ls=52, lk=5, lp=40)),
        (0.5, dict(flip=-128, twist=-270, wx=-12, af=60, as_=70, ae=30, rlf=10, llf=40, ls=62, lk=4, lp=45)),
        (0.78, dict(flip=-168, twist=-480, wx=-4, nx=0, af=40, as_=75, ae=60, rlf=30, llf=-10, ls=58, lk=6, lp=45)),
        # la toupie, tête au sol
        (1, dict(flip=-180, twist=-640, wx=0, nx=0, af=35, as_=82, ae=80, rlf=30, llf=-30, ls=50, lk=4, lp=50, sol=1)),
        (1.2, dict(rlf=-25, llf=25, ls=62)),
        (1.45, dict(flip=-180, twist=-1040, wx=0, nx=0, af=35, as_=82, ae=80, rlf=30, llf=-30, ls=50, lk=4, lp=50, sol=1)),
        (1.62, dict(y=-0.9, z=0.2, flip=-262, twist=-1080, wx=10, nx=10, af=120, as_=40, ae=30, lf=40, ls=16, lk=80, lp=0)),
        (1.8, dict(y=-0.7, z=0, flip=-345, wx=0, af=45, as_=25, ae=30, lf=60, ls=14, lk=85)),
    ] + fin(-360, -1080),
    "RoueSautee": elan(twist=30) + [
        (0, dict(flip=-50, twist=30, af=130, as_=25, ae=10, rlf=-40, llf=30, ls=20, lk=8, lp=30, sol=0)),
        (0.2, dict(flip=-140, twist=-40, wx=-6, nx=25, af=172, as_=20, ae=4, rlf=50, llf=-30, ls=52, lk=2, lp=50)),
        (0.45, dict(flip=-176, twist=-250, wx=-8, rlf=35, llf=-35, ls=68, lk=2)),
        (0.75, dict(flip=-182, twist=-520, wx=-6, nx=25, af=174, as_=20, ae=4, rlf=45, llf=-30, ls=62, lk=2, lp=50)),
        # figé sur une main, l'autre bras ouvert
        (1, dict(flip=-182, tilt=-14, twist=-720, wx=0, nx=20, raf=178, rae=4, laf=20, lae=70, rlf=60, rls=18, rlk=95, llf=-25, lls=30, llk=70, lp=40, sol=1)),
        (1.4, dict(flip=-184, tilt=-18, nx=25, raf=178, rae=8, laf=15, lae=80, rlf=72, rlk=105, llf=-30, lls=34, llk=80, lp=40, sol=1)),
        (1.6, dict(y=-0.9, z=0.2, flip=-262, tilt=-8, wx=20, nx=10, raf=165, rae=20, laf=70, lae=30, rlf=30, llf=0, ls=16, lk=70, lp=0)),
        (1.8, dict(y=-0.7, z=0, flip=-345, tilt=0, twist=-720, wx=0, raf=60, laf=30, ae=30, lf=50, ls=14, lk=75)),
    ] + fin(-360, -720),
}

# Gymnaste : grand écart de face, mains aux pieds ; sur le côté, double salto carpé. Réception sans bouger, bras en Y.
SALUT = dict(af=172, as_=26, at=0, ae=0)
TENU = [(1.42, dict(y=0, z=0, flip=0, wx=6, nx=14, lf=-3, ls=0, lk=0, lp=0, **SALUT)), (1.8, dict(y=0, z=0, flip=0, wx=6, nx=14, lf=-3, ls=0, lk=0, lp=0, **SALUT))]
STYLES["PerfectTen"] = {
    "JumpOverCourt": elan(af=10) + [
        (0, dict(flip=-8, wx=6, nx=8, af=168, as_=10, ae=0, lf=0, ls=2, lk=2, lp=60, sol=0)),
        (0.22, dict(flip=34, wx=-22, nx=0, af=80, as_=50, ae=0, lf=88, ls=50, lk=0, lp=65)),
        (0.62, dict(flip=46, wx=-30, nx=-6, af=82, as_=52, ae=0, lf=90, ls=52, lk=0, lp=65)),
        (0.84, dict(flip=4, wx=-8, nx=4, af=110, as_=80, ae=0, lf=40, ls=24, lk=5, lp=50)),
        (1, dict(y=-0.3, flip=-8, wx=-4, nx=8, af=110, as_=62, ae=0, lf=28, ls=0, lk=34, lp=0, sol=1)),
        (1.16, dict(y=-0.5, flip=-8, wx=-6, nx=12, af=100, as_=62, ae=0, lf=44, ls=0, lk=64, lp=-10)),
    ] + TENU + fin(0),
    "RoueSautee": elan(af=-60) + [
        (0, dict(flip=-40, wx=2, nx=8, af=110, as_=10, ae=0, lf=5, ls=0, lk=2, lp=60, sol=0)),
        (0.17, dict(flip=-114, wx=-20, nx=-14, af=118, as_=4, ae=0, lf=110, ls=0, lk=0, lp=65)),
        (0.74, dict(flip=-575, wx=-20, nx=-14, af=118, as_=4, ae=0, lf=110, ls=0, lk=0, lp=65)),
        (0.88, dict(flip=-672, wx=-4, nx=6, af=140, as_=40, ae=0, lf=30, ls=0, lk=4, lp=40)),
        (1, dict(y=-0.3, flip=-716, wx=-4, nx=8, af=120, as_=60, ae=0, lf=30, ls=0, lk=34, lp=0, sol=1)),
        (1.16, dict(y=-0.5, flip=-728, wx=-6, nx=12, af=100, as_=62, ae=0, lf=44, ls=0, lk=64, lp=-10)),
    ] + [(u, dict(p, flip=-720)) for u, p in TENU] + fin(-720),
}

# Mannequin de crash-test : il pédale dans le vide et tombe sur les fesses ; sur le côté il nage le crawl et s'écrase sur le ventre.
STYLES["CrashDummy"] = {
    "JumpOverCourt": elan(raf=60, laf=-60) + [
        (0, dict(flip=6, wx=5, nx=-5, raf=0, laf=-180, as_=40, ae=5, ls=8, sol=0)),
        (0.2, dict(flip=44, tilt=-18, wx=4, nx=-12, nz=-14)),
        (0.45, dict(flip=48, tilt=20, wx=6, nx=-12, nz=14)),
        (0.7, dict(flip=40, tilt=-18, wx=0, nx=-15, nz=-14)),
        (0.86, dict(flip=24, tilt=0, wx=-6, nx=-10, nz=0, raf=-600, laf=-780, as_=50, ae=5, sol=0)),
        (1, dict(flip=12, wx=-12, nx=10, raf=-590, laf=-770, as_=60, ae=10, lf=92, ls=18, lk=12, lp=-5, sol=1)),
        # les fesses, puis le dos, bras en croix
        (1.1, dict(flip=8, wx=-24, nx=18, as_=50)),
        (1.3, dict(flip=88, wx=4, nx=-8, raf=-720, laf=-720, as_=88, ae=8, lf=58, ls=26, lk=30, lp=0)),
        (1.48, dict(flip=90, wx=0, nx=-4, as_=92, ae=4, lf=6, ls=26, lk=8, lp=20)),
        (1.7, dict(y=-1.2, flip=30, tilt=6, wx=-34, nz=22, nx=0, as_=40, ae=30, lf=108, ls=12, lk=112, lp=-5)),
        (1.86, dict(y=-0.5, flip=-10, tilt=-8, wx=-10, nz=-18, as_=30, lf=40, lk=60)),
    ] + alterne(0, 0.86, 6, dict(lf=105, lk=95, lp=0), dict(lf=12, lk=30, lp=20)) + fin(0, 0, raf=-720, laf=-720),
    "RoueSautee": elan(raf=60, laf=-60) + [
        # le crawl : les bras tournent, les pieds battent
        (0, dict(flip=-55, wx=8, nx=35, raf=180, laf=0, as_=12, ae=6, ls=4, sol=0)),
        (0.18, dict(flip=-84, wx=12, nx=48, wy=16)),
        (0.36, dict(wy=-16)), (0.54, dict(wy=16)), (0.72, dict(wy=-16)),
        (0.84, dict(flip=-86, wx=12, nx=46, wy=0)),
        (0.9, dict(raf=-520, laf=-640, as_=16)),
        (1, dict(flip=-90, wx=12, nx=40, raf=-560, laf=-670, as_=35, ae=20, lf=-5, ls=10, lk=20, lp=40, sol=1)),
        # le nez par terre, les jambes passent par-dessus, puis il s'étale
        (1.16, dict(flip=-104, wx=24, nx=55, raf=-600, laf=-690, as_=70, ae=30, lf=-38, ls=14, lk=95, lp=40)),
        (1.36, dict(flip=-90, wx=2, nx=5, raf=-615, laf=-700, as_=70, ae=20, lf=0, ls=30, lk=4, lp=60)),
        (1.52, dict(flip=-90, wx=2, nx=5, ny=40, raf=-615, laf=-700, as_=70, ae=20, lf=0, ls=30, lk=4, lp=60)),
        (1.72, dict(y=-1.0, flip=-52, tilt=6, wx=-20, nx=20, ny=0, nz=20, raf=-650, laf=-650, as_=30, ae=20, lf=105, ls=14, lk=100, lp=-5)),
        (1.86, dict(y=-0.5, flip=-12, tilt=-8, nz=-18, wx=-8, nx=0, lf=40, lk=60)),
    ] + alterne(0.05, 0.92, 10, dict(lf=18, lk=8, lp=50), dict(lf=-24, lk=26, lp=50)) + fin(0, 0, raf=-720, laf=-720),
}

# ------------------------------------------------------------------ RARES : + un son et un effet quand l'esquive est réussie

# Arts martiaux : coup de pied sauté tenu, puis garde ; sur le côté, rafale de coups de pied à l'horizontale.
GARDE = dict(raf=70, rae=105, laf=85, lae=70)
STYLES["MartialSpirit"] = {
    "JumpOverCourt": elan(twist=20, af=30, ae=90) + [
        (0, dict(flip=-10, twist=40, yaw=0, nx=0, ny=-30, raf=20, rae=110, laf=60, lae=95, rlf=50, rls=10, rlk=95, llf=-20, llk=20, lp=20, sol=0)),
        (0.18, dict(flip=52, twist=80, yaw=-26, tilt=0, ny=-70, raf=20, rae=115, laf=60, lae=100, rlf=35, rls=60, rlk=80, llf=65, lls=5, llk=110, lp=-10)),
        # la jambe part : talon vers l'avant, corps couché derrière elle
        (0.3, dict(flip=74, twist=88, yaw=-32, ny=-75, raf=-10, rae=60, laf=40, lae=80, rlf=4, rls=26, rlk=0, llf=75, lls=0, llk=125, lp=-25)),
        (0.68, dict(flip=68, twist=88, yaw=-32, ny=-75, raf=-15, rae=50, laf=35, lae=70, rlf=2, rls=28, rlk=0, llf=78, lls=0, llk=125, lp=-25)),
        (0.86, dict(flip=16, twist=190, yaw=-10, ny=-20, raf=60, rae=100, laf=70, lae=80, rlf=60, rls=15, rlk=80, llf=10, llk=40, lp=0)),
        (1, dict(y=-0.7, z=-0.1, flip=-12, twist=320, yaw=0, ny=0, nx=8, rlf=20, rls=25, rlk=55, llf=45, lls=25, llk=55, sol=1, RF=(0.9, 0.3, 0.9, 0), LF=(-0.7, 0.26, -1.0, 0), **GARDE)),
        (1.15, dict(y=-1.0, z=0, flip=-10, twist=335, nx=10, ny=20, RF=(0.9, 0.3, 1.0, 1), LF=(-0.7, 0.26, -1.1, 1), **GARDE)),
        # un poing qui claque, retour en garde
        (1.32, dict(y=-0.95, z=-0.2, flip=-16, twist=385, ny=-20, raf=88, rae=0, laf=20, lae=125)),
        (1.55, dict(y=-0.9, z=0, flip=-8, twist=340, ny=18, RF=(0.9, 0.3, 1.0, 1), LF=(-0.7, 0.26, -1.1, 1), **GARDE)),
    ] + fin(0, 360, RF=(0.5, 0.26, 0, 0), LF=(-0.5, 0.26, 0, 0)),
    "RoueSautee": elan(af=30, ae=90) + [
        (0, dict(flip=0, wx=-5, nx=0, sol=0, **GARDE)),
        (0.18, dict(flip=44, wx=-10, nx=-20, **GARDE)),
        (0.78, dict(flip=46, wx=-10, nx=-20, **GARDE)),
        (1, dict(y=-0.6, z=0.2, flip=-4, twist=0, wx=0, nx=0, sol=1, **GARDE)),
        # coup de pied retourné pour finir
        (1.22, dict(y=-0.2, z=0.1, flip=0, tilt=-38, twist=-190, wz=-10, ny=-40, raf=20, rae=60, laf=60, lae=60, rlf=5, rls=112, rlk=0, llf=0, lls=30, llk=8, lp=-20)),
        (1.38, dict(y=-0.2, z=0, flip=0, tilt=-30, twist=-290, wz=-6, ny=-20, rlf=20, rls=95, rlk=20, llf=0, lls=26, llk=10, lp=-10)),
        (1.62, dict(y=-0.7, z=0, flip=-10, tilt=0, twist=-385, wz=0, ny=20, rlf=-25, rls=16, rlk=35, llf=48, lls=14, llk=50, lp=0, **GARDE)),
    ] + alterne(0.06, 0.86, 4, dict(lf=98, lk=120, ls=8, lp=-10), dict(lf=72, lk=0, ls=2, lp=-25)) + [(1, dict(rlf=70, rls=20, rlk=80, llf=5, lls=14, llk=25, lp=0))] + fin(0, -360),
}

# Danse classique : grand jeté, puis pirouette ; sur le côté, saut de biche dos cambré, puis arabesque.
COURONNE = dict(af=162, as_=22, at=-30, ae=42)
STYLES["PrimaDonna"] = {
    "JumpOverCourt": elan(af=40, as_=40, ae=20) + [
        (0, dict(y=0, z=-0.6, flip=-18, wx=4, nx=8, raf=80, laf=60, ae=15, rlf=60, llf=-30, rlk=20, llk=5, lt=0, lp=60, sol=0)),
        # grand écart en l'air, dos cambré
        (0.25, dict(y=1.0, z=-0.8, flip=-22, wx=14, nx=14, raf=105, rae=8, laf=70, lae=10, rlf=104, llf=-68, ls=2, lk=0, lp=70)),
        (0.48, dict(y=1.6, z=-0.8, flip=-30, wx=22, nx=20, raf=112, rae=8, laf=60, lae=10, rlf=112, llf=-62, ls=2, lk=0, lp=70)),
        (0.68, dict(y=1.2, z=-0.6, flip=-14, wx=8, nx=6, twist=-40, rlf=70, llf=-35, rlk=10, llk=5, **COURONNE)),
        # pirouette, un pied au genou
        (0.84, dict(y=0.7, z=-0.3, flip=0, wx=0, nx=0, twist=-230, rlf=58, rls=38, rlt=40, rlk=118, llf=0, lls=0, llk=0, lp=70, **COURONNE)),
        (1, dict(y=0.1, z=0, flip=0, twist=-460, rlf=58, rls=38, rlt=40, rlk=118, llf=0, lls=0, llk=8, lp=50, sol=1, **COURONNE)),
        (1.3, dict(y=0.1, z=0, flip=0, twist=-720, wx=0, rlf=58, rls=38, rlt=40, rlk=118, llf=0, lls=0, llk=0, rlp=70, llp=62, **COURONNE)),
        # révérence
        (1.5, dict(y=-0.5, z=0, flip=-6, wx=-4, nx=6, raf=60, laf=60, at=0, ae=10, rlf=-42, rls=6, rlt=0, rlk=40, llf=40, lls=4, llk=62, lp=20)),
        (1.72, dict(y=-0.7, z=0, flip=-10, wx=-28, nx=-12, raf=20, laf=70, ae=20, rlf=-48, rlk=45, llf=45, llk=72, lp=20)),
    ] + fin(0, -720),
    "RoueSautee": elan(af=40, as_=40, ae=20) + [
        (0, dict(flip=-14, wx=4, nx=8, raf=90, laf=40, ae=10, rlf=60, llf=-30, rlk=60, llk=5, ls=2, lp=60, sol=0)),
        (0.24, dict(flip=-6, wx=22, nx=25, raf=150, rae=16, laf=60, lae=10, rlf=98, llf=-58, rlk=0, llk=20, lp=70)),
        # la jambe arrière se replie jusqu'à la tête
        (0.46, dict(flip=-2, wx=34, nx=42, raf=168, rae=24, laf=66, lae=8, rlf=104, llf=-66, rlk=0, llk=92, lp=70)),
        (0.68, dict(flip=-6, wx=32, nx=38, raf=165, rae=24, laf=62, lae=8, rlf=98, llf=-64, rlk=0, llk=80, lp=70)),
        # arabesque : une jambe levée derrière, bras ouverts
        (1, dict(y=-0.3, z=0, flip=-12, wx=6, nx=16, raf=110, rae=8, laf=40, lae=8, rlf=12, rls=0, rlk=18, llf=-52, lls=4, llk=5, rlp=0, llp=70, sol=1)),
        (1.2, dict(y=-0.1, z=0, flip=-24, wx=24, nx=26, raf=118, rae=0, laf=30, lae=0, rlf=24, rlk=0, llf=-78, lls=4, llk=0, rlp=0, llp=70)),
        (1.6, dict(y=0, z=0, flip=-26, wx=26, nx=26, raf=122, rae=0, laf=26, lae=0, rlf=26, rlk=0, llf=-82, lls=4, llk=0, rlp=0, llp=70)),
    ] + fin(0),
}

# Apesanteur : allongé dans le vide, mains derrière la tête ; sur le côté, assis en tailleur. Il touche à peine le sol.
TRANSAT = dict(af=160, as_=55, at=60, ae=128, rlf=70, rls=-4, rlt=0, rlk=62, llf=62, lls=6, llt=42, llk=108, lp=10)
TAILLEUR = dict(af=58, as_=22, at=0, ae=38, lf=80, ls=43, lt=0, lk=100, lp=20)
STYLES["ZeroGravity"] = {
    "JumpOverCourt": elan(af=-20, as_=30) + [
        (0, dict(flip=5, nx=0, af=60, as_=50, at=20, ae=50, lf=40, ls=4, lk=45, lp=10, sol=0)),
        (0.2, dict(flip=68, yaw=-34, wx=-10, nx=-30, **TRANSAT)),
        (0.42, dict(flip=74, tilt=5, rlk=50, llk=112)),
        (0.68, dict(flip=58, yaw=-40, tilt=-4, wx=-10, nx=-28, **TRANSAT)),
        (1, dict(y=0.35, z=0, flip=52, tilt=0, wx=-12, nx=-28, sol=0, **TRANSAT)),
        # il reste suspendu au ras du sol, puis pose les pieds
        (1.36, dict(y=0.1, flip=48, yaw=-40, tilt=0, wx=-12, nx=-28, sol=0, **TRANSAT)),
        (1.66, dict(y=0, flip=4, yaw=-10, wx=0, nx=0, af=40, as_=55, at=0, ae=30, lf=25, ls=4, lt=0, lk=30, lp=10, sol=0.4)),
    ] + fin(0),
    "RoueSautee": elan(af=-20, as_=30) + [
        (0, dict(flip=0, nx=0, af=50, as_=45, ae=30, lf=60, ls=25, lk=70, lp=10, sol=0)),
        (0.2, dict(flip=63, wx=-6, nx=-4, **TAILLEUR)),
        (0.76, dict(flip=290, wx=-6, nx=-4, **TAILLEUR)),
        (1, dict(y=-0.3, z=0, flip=360, wx=0, nx=0, sol=0, **TAILLEUR)),
        (1.2, dict(y=-0.55, flip=360, tilt=4, sol=0, **TAILLEUR)),
        (1.42, dict(y=-0.35, flip=360, tilt=-3, sol=0, **TAILLEUR)),
        (1.7, dict(y=0, flip=358, tilt=0, af=35, as_=45, ae=25, lf=30, ls=8, lk=40, lp=5, sol=0.6)),
    ] + fin(360),
}

# ------------------------------------------------------------------ ÉPIQUES : + des effets au départ et à l'arrivée, et un final à combo x10

# Vedette : double vrille bras croisés puis glissade à genoux, bras ouverts ; sur le côté, saut de rockeur, guitare en main.
MANCHE = dict(laf=66, lat=20, lae=34)
A_GENOUX = dict(RF=(0.55, 0.42, 1.7, 0), LF=(-0.55, 0.42, 1.7, 0))
STYLES["Showstopper"] = {
    "JumpOverCourt": elan(twist=30, raf=40, laf=0) + [
        (0, dict(flip=-42, twist=20, wx=6, nx=10, raf=170, laf=150, as_=16, ae=10, rlf=-20, llf=10, lk=10, lp=50, sol=0)),
        (0.18, dict(flip=-72, twist=-90, wx=6, nx=6, af=62, as_=-14, at=0, ae=112, lf=-4, ls=0, lk=0, lp=70)),
        (0.62, dict(flip=-123, twist=-610, wx=4, nx=4, af=62, as_=-14, ae=112, lf=-2, ls=0, lk=0, lp=70)),
        (0.74, dict(flip=-168, twist=-720, wx=-20, nx=-5, af=80, as_=60, ae=40, lf=60, ls=8, lk=70, lp=30)),
        (0.9, dict(flip=-290, wx=-20, nx=-5, af=70, as_=40, ae=40, lf=60, ls=10, lk=110, lp=40, sol=0)),
        # glissade à genoux, dos cambré, bras grands ouverts
        (1, dict(flip=-352, twist=-720, wx=0, nx=10, af=95, as_=60, ae=20, lf=12, ls=12, lk=98, lp=70, sol=1)),
        (1.14, dict(flip=-338, wx=20, nx=26, af=150, as_=52, ae=0, lf=0, ls=16, lk=112, lp=75)),
        (1.52, dict(flip=-334, wx=26, nx=34, af=156, as_=56, ae=0, lf=-2, ls=16, lk=112, lp=75)),
        (1.76, dict(y=-0.9, flip=-372, wx=-12, nx=0, af=60, as_=30, ae=40, rlf=95, llf=20, rlk=100, llk=95, ls=6, rlp=0, llp=40)),
    ] + fin(-360, -720),
    "RoueSautee": elan(af=20) + [
        (0, dict(flip=-6, wx=4, nx=5, lf=10, ls=8, lk=50, lp=30, sol=0, **MANCHE)),
        # genoux pliés, talons aux fesses, dos cambré
        (0.24, dict(flip=6, wx=24, nx=26, lf=-34, ls=18, lk=112, lp=60, **MANCHE)),
        (0.7, dict(flip=12, wx=30, nx=34, lf=-30, ls=20, lk=118, lp=60, **MANCHE)),
        (0.9, dict(flip=2, wx=6, nx=10, lf=24, ls=16, lk=60, lp=10)),
        (1, dict(y=-0.6, flip=-4, wx=-8, nx=-10, twist=-10, rlf=35, llf=10, ls=26, lk=50, lp=0, sol=1, **MANCHE)),
        (1.2, dict(y=-0.7, flip=4, wx=12, nx=-16, twist=-25, rlf=48, llf=4, ls=30, rlk=62, llk=30)),
        # un grand moulinet, le bras finit en l'air
        (1.45, dict(y=-0.7, flip=8, wx=16, nx=28, twist=-25, raf=174 - 1080, rae=0, rlf=48, llf=4, ls=30, rlk=62, llk=30, **MANCHE)),
        (1.75, dict(y=-0.6, flip=6, wx=12, nx=24, raf=174 - 1080, rae=0)),
    ] + [(0, dict(raf=60)), (0.9, dict(raf=60 - 1080, rae=12)), (1.2, dict(raf=30 - 1080, rae=60))] + fin(0, 0, raf=-1080),
}

# Surf du ciel : une planche de lumière sous ses pieds ; salto en la tenant, ou vague surfée debout, bras écartés.
SURF = dict(rlf=42, llf=48, rls=30, lls=30, rlk=66, llk=74, rlp=-22, llp=-24, lt=0)
STYLES["SkySurfer"] = {
    "JumpOverCourt": elan(twist=60, af=10, as_=40) + [
        (0, dict(y=-0.3, z=-0.6, flip=-22, twist=80, wx=-8, ny=-60, nx=5, raf=30, laf=40, as_=62, ae=20, sol=0, **SURF)),
        (0.22, dict(y=0.7, z=-0.8, flip=-62, twist=86, ny=-60, raf=20, laf=60, as_=85, ae=10, **SURF)),
        # attrape la planche, tête en bas
        (0.5, dict(y=1.4, z=-0.8, flip=-138, twist=90, wx=-22, wz=-16, ny=-50, raf=30, rae=12, laf=60, lae=5, rlf=66, llf=62, rls=24, lls=30, rlk=100, llk=88, rlp=-32, llp=-26)),
        (0.74, dict(y=0.9, z=-0.6, flip=-225, twist=90, wx=-18, wz=-10, ny=-50, raf=30, rae=14, laf=60, lae=5, rlf=62, llf=58, rls=26, lls=30, rlk=96, llk=86, rlp=-32, llp=-26)),
        (1, dict(y=-0.7, z=-0.1, flip=-352, twist=88, wx=-10, wz=0, ny=-60, raf=30, laf=40, as_=80, ae=15, sol=1, **SURF)),
        # glisse : très bas, bras ouverts, puis se redresse
        (1.16, dict(y=-1.2, z=0, flip=-360, tilt=8, twist=88, wx=-20, nx=8, ny=-62, raf=20, laf=60, as_=88, ae=10, rlf=62, llf=68, rls=32, lls=34, rlk=100, llk=108, rlp=-38, llp=-40)),
        (1.6, dict(y=-0.9, z=0, flip=-360, tilt=4, twist=88, wx=-14, nx=8, ny=-62, raf=30, laf=50, as_=80, ae=15, **SURF)),
    ] + fin(-360),
    "RoueSautee": elan(twist=60, as_=40) + [
        (0, dict(flip=12, twist=80, wx=-6, ny=-55, raf=20, laf=20, as_=70, ae=12, sol=0, **SURF)),
        # il monte sur la vague, passe la crête, redescend
        (0.24, dict(flip=34, twist=90, wx=-10, wz=10, ny=-70, raf=10, laf=20, ae=8, **SURF)),
        (0.5, dict(flip=2, twist=90, wx=-24, wz=0, ny=-70, raf=25, laf=25, as_=92, ae=5, **SURF)),
        (0.78, dict(flip=-30, twist=90, wx=-12, wz=-10, ny=-70, raf=20, laf=10, ae=8, **SURF)),
        (1, dict(y=-0.7, z=0.1, flip=8, twist=90, wx=-10, wz=0, ny=-60, raf=40, laf=30, as_=80, ae=15, sol=1, **SURF)),
        # virage appuyé, une main dans l'eau
        (1.2, dict(y=-1.3, z=0, flip=0, tilt=-22, twist=100, wx=-34, nx=8, ny=-60, raf=70, laf=20, ae=5, rlf=74, llf=66, rls=34, lls=32, rlk=112, llk=104, rlp=-40, llp=-38)),
        (1.55, dict(y=-0.9, z=0, flip=0, tilt=-8, twist=90, wx=-12, nx=8, ny=-60, raf=50, laf=30, as_=80, ae=15, **SURF)),
    ] + fin(0),
}

# Valkyrie : un seul axe, une seule pose tenue. En avant, elle plane bien droite, la lance pointée devant, et se pose un genou
# à terre ; sur le côté, un grand salto le corps droit, bras ouverts comme des ailes, sans vrille, et elle finit debout.
PLANE = dict(raf=172, ras_=4, rae=0, laf=-14, las_=42, lae=0, rlf=-4, llf=-4, rlk=4, llk=4, ls=3, lp=66, nx=42, wx=8)
CROIX = dict(af=0, as_=64, at=0, ae=0, lf=18, ls=2, lk=42, lp=66, wx=8, nx=10)
STYLES["Valkyrie"] = {
    "JumpOverCourt": elan(y=-0.9, raf=70, rae=10) + [
        (0, dict(flip=-40, raf=150, ras_=5, rae=6, laf=-10, las_=30, lae=5, rlf=0, llf=0, rlk=16, llk=16, ls=3, lp=50, wx=4, nx=26, sol=0)),
        (0.2, dict(flip=-68, **PLANE)),
        (0.74, dict(flip=-94, **PLANE)),
        (0.88, dict(flip=-60, wx=0, nx=20, raf=140, ras_=6, rae=10, laf=-24, las_=56, rlf=30, llf=62, rlk=50, llk=70, ls=6, lp=20, sol=0)),
        (1, dict(y=-1.3, z=0.1, flip=-10, wx=-10, nx=-8, raf=62, ras_=4, rae=0, laf=-40, las_=62, lae=4, rlf=10, llf=80, rlk=80, llk=88, ls=9, lp=10, sol=1, RF=(0.6, 0.42, 1.4, 0.5), LF=(-0.7, 0.26, -0.9, 0.5))),
        (1.14, dict(y=-1.5, z=0.1, flip=-6, wx=-8, nx=-10, raf=52, ras_=4, rae=0, laf=-46, las_=66, lae=2, RF=(0.6, 0.42, 1.45, 1), LF=(-0.75, 0.26, -1.0, 1))),
        (1.56, dict(y=-1.45, z=0.1, flip=-4, wx=-2, nx=14, raf=52, ras_=4, rae=0, laf=-46, las_=66, lae=2, RF=(0.6, 0.42, 1.45, 1), LF=(-0.75, 0.26, -1.0, 1))),
        (1.8, dict(y=-0.6, z=0, flip=-4, wx=-4, nx=8, raf=40, ras_=10, rae=10, laf=-10, las_=26, lae=12, RF=(0.55, 0.26, 0.5, 0.9), LF=(-0.55, 0.26, -0.4, 0.9))),
    ] + fin(0, RF=(0.5, 0.26, 0, 0), LF=(-0.5, 0.26, 0, 0)),
    "RoueSautee": elan(af=30, as_=30) + [
        (0, dict(flip=-14, af=60, as_=50, ae=0, lf=-6, ls=2, lk=10, lp=50, wx=6, nx=6, sol=0)),
        (0.14, dict(flip=-72, **CROIX)),
        (0.84, dict(flip=-280, **CROIX)),
        (1, dict(y=-0.7, z=0, flip=-354, wx=-8, nx=0, af=20, as_=60, ae=6, lf=34, ls=8, lk=62, lp=0, sol=1)),
        (1.18, dict(y=-0.2, flip=-360, wx=0, nx=-6, raf=0, ras_=88, rae=0, laf=-8, las_=22, lae=8, lf=4, ls=10, lk=10)),
        (1.6, dict(y=-0.05, flip=-360, wx=2, nx=10, raf=0, ras_=88, rae=0, laf=-10, las_=22, lae=8, lf=0, ls=10, lk=2)),
    ] + fin(-360),
}

# Matador : la cape bouge, pas lui. En avant, un grand cambré tenu, les deux bras jetés au-dessus de la tête, puis il se fige pieds
# joints ; sur le côté, l'estocade : un trait à l'horizontale, l'épée tendue, reçu en fente.
CAMBRE = dict(raf=166, ras_=30, laf=166, las_=30, ae=0, rlf=62, llf=-22, rlk=104, llk=2, ls=3, lp=66, wx=18, nx=24)
ESTOC = dict(twist=-20, wx=8, wy=-14, nx=56, raf=174, ras_=2, rae=0, laf=-30, las_=50, lae=4, rlf=-4, llf=-8, rlk=6, llk=2, ls=3, lp=68)
STYLES["Matador"] = {
    "JumpOverCourt": elan(af=30, as_=30) + [
        (0, dict(flip=10, wx=12, nx=14, af=110, as_=34, ae=8, rlf=50, llf=-12, rlk=80, llk=6, ls=3, lp=60, sol=0)),
        (0.2, dict(flip=30, **CAMBRE)),
        (0.72, dict(flip=34, **CAMBRE)),
        (0.88, dict(flip=22, wx=10, nx=10, af=90, as_=50, ae=8, rlf=40, llf=6, rlk=60, llk=14, ls=3, lp=40, sol=0)),
        (1, dict(y=-0.5, z=0, flip=0, wx=-4, nx=-6, af=30, as_=50, ae=16, rlf=28, llf=24, rlk=50, llk=46, ls=2, lp=10, sol=1)),
        # pieds joints, reins cambrés, une main haute, l'autre à la hanche
        (1.2, dict(y=0, flip=3, wx=12, nx=-8, raf=-14, ras_=40, rae=70, laf=150, las_=24, lae=14, rlf=0, llf=0, rlk=2, llk=2, ls=0, lp=0)),
        (1.7, dict(y=0, flip=4, wx=18, nx=12, raf=-14, ras_=42, rae=74, laf=168, las_=18, lae=12)),
    ] + fin(0),
    "RoueSautee": elan(raf=-30, rae=100, laf=40, las_=40) + [
        (0, dict(flip=-36, twist=0, wx=-4, nx=22, raf=80, ras_=16, rae=70, laf=10, las_=30, lae=20, rlf=30, llf=-20, rlk=40, llk=10, ls=3, lp=50, sol=0)),
        (0.16, dict(flip=-74, **ESTOC)),
        (0.78, dict(flip=-78, **ESTOC)),
        (0.9, dict(flip=-48, twist=-20, wx=4, wy=-18, nx=34, raf=134, ras_=4, rae=0, laf=-40, las_=64, rlf=70, llf=-30, rlk=60, llk=8, lp=20, sol=0)),
        (1, dict(y=-1.2, z=0, flip=-20, twist=-20, wx=0, wy=-14, nx=16, raf=104, ras_=2, rae=0, laf=-40, las_=66, lae=6, rlf=70, llf=-40, rlk=70, llk=16, ls=6, lp=0, sol=1, RF=(0.4, 0.26, -1.7, 0.3), LF=(-0.5, 0.35, 1.7, 0.3))),
        (1.16, dict(y=-1.55, z=-0.1, flip=-14, wx=0, nx=8, raf=100, RF=(0.4, 0.26, -1.9, 1), LF=(-0.6, 0.35, 1.9, 1))),
        (1.56, dict(y=-1.5, z=-0.1, flip=-12, wx=2, nx=6, raf=98, ras_=2, rae=0, laf=-44, las_=70, RF=(0.4, 0.26, -1.9, 1), LF=(-0.6, 0.35, 1.9, 1))),
        (1.8, dict(y=-0.4, z=0, flip=-4, twist=-8, wx=0, wy=0, nx=6, raf=40, ras_=16, rae=20, laf=-10, las_=26, lae=12, RF=(0.45, 0.26, -0.5, 0.9), LF=(-0.45, 0.26, 0.5, 0.9))),
    ] + fin(0, RF=(0.5, 0.26, 0, 0), LF=(-0.5, 0.26, 0, 0)),
}

# ------------------------------------------------------------------ LÉGENDAIRE : + des traces dans le décor

# Tigre blanc : bond étiré griffes en avant, réception à quatre pattes ; sur le côté, attaque en vrille à l'horizontale.
STYLES["TigerInstinct"] = {
    "JumpOverCourt": elan(y=-1.2, flip=-45, af=20, ae=60, lf=80, lk=110) + [
        (0, dict(flip=-42, wx=10, nx=30, af=110, as_=45, at=20, ae=70, lf=-10, ls=22, lk=30, lp=50, sol=0)),
        # pattes arrière repliées et écartées, griffes levées
        (0.22, dict(flip=-66, wx=14, nx=42, af=158, as_=52, at=20, ae=42, lf=58, ls=52, lk=112, lp=30)),
        # un coup de griffes de chaque patte
        (0.42, dict(flip=-74, wy=-24, raf=70, rae=15, laf=172, lae=45)),
        (0.62, dict(flip=-80, wy=24, raf=168, rae=45, laf=70, lae=15, lf=40, ls=50, lk=95)),
        (0.84, dict(flip=-122, wy=0, wx=8, nx=55, af=140, as_=24, at=0, ae=20, lf=36, ls=34, lk=80, lp=30, sol=0)),
        (1, dict(y=-0.3, z=0.3, flip=-112, wx=10, nx=62, af=120, as_=14, ae=20, lf=80, ls=22, lk=95, lp=30, sol=1, RH=(1.05, 0.25, -1.55, 0.6), LH=(-1.05, 0.25, -1.2, 0.6), RF=(0.85, 0.3, 1.0, 0), LF=(-0.85, 0.3, 1.6, 0))),
        # à quatre pattes, le dos creux, prêt à repartir
        (1.2, dict(y=-1.5, z=0.35, flip=-82, wx=16, nx=62, lp=30, RH=(1.05, 0.25, -1.55, 1), LH=(-1.05, 0.25, -1.1, 1), RF=(0.85, 0.3, 1.0, 1), LF=(-0.85, 0.3, 1.6, 1))),
        (1.55, dict(y=-1.35, z=0.2, flip=-78, wx=20, nx=70, lp=30, RH=(1.05, 0.25, -1.55, 1), LH=(-1.05, 0.25, -1.1, 1), RF=(0.85, 0.3, 1.0, 1), LF=(-0.85, 0.3, 1.6, 1))),
        (1.76, dict(y=-0.6, z=0, flip=-26, wx=4, nx=24, af=30, as_=40, ae=50, lf=50, lk=70, lp=-10, RH=(1.2, 0.9, -1.0, 0), LH=(-1.2, 0.9, -0.8, 0), RF=(0.7, 0.26, 0.4, 0.9), LF=(-0.7, 0.26, 0.6, 0.9))),
    ] + fin(0, RF=(0.5, 0.26, 0, 0), LF=(-0.5, 0.26, 0, 0), RH=(1, 1.4, 0, 0), LH=(-1, 1.4, 0, 0)),
    "RoueSautee": elan(y=-1.0, flip=-45, af=20, ae=60, lf=80, lk=110) + [
        (0, dict(flip=-58, twist=0, wx=8, nx=35, af=130, as_=30, at=20, ae=50, rlf=-25, llf=10, rlk=20, llk=50, ls=10, lp=50, sol=0)),
        (0.18, dict(flip=-84, twist=-60, wx=10, nx=45, raf=172, laf=150, as_=26, at=20, ae=12, rlf=-18, llf=0, ls=14, rlk=12, llk=30, lp=60)),
        (0.44, dict(twist=-370, raf=140, laf=175, rlf=0, llf=-18, rlk=30, llk=12)),
        (0.72, dict(flip=-84, twist=-660, wx=8, nx=45, raf=172, laf=150, as_=26, ae=12, rlf=-18, llf=0, ls=14, rlk=12, llk=30, lp=50)),
        (0.86, dict(flip=-50, twist=-712, wx=-6, nx=40, af=130, as_=36, ae=30, rlf=50, llf=20, ls=22, lk=60, lp=10, sol=0)),
        (1, dict(y=-0.9, z=0.3, flip=-14, twist=-720, wx=-14, nx=25, raf=150, rae=50, laf=-40, lae=40, rlf=70, llf=10, ls=34, rlk=90, llk=30, lp=0, sol=1, RF=(1.0, 0.26, -0.6, 0), LF=(-1.4, 0.3, 1.0, 0), RH=(0.9, 0.3, -1.6, 0))),
        # fente basse, une patte laboure le sol, l'autre reste armée
        (1.16, dict(y=-1.5, z=0.1, flip=-28, twist=-720, wx=-14, wy=12, nx=52, laf=-20, lae=70, RF=(1.0, 0.26, -0.75, 1), LF=(-1.4, 0.3, 1.1, 1), RH=(0.4, 0.25, -1.9, 1))),
        (1.5, dict(y=-1.45, z=0.1, flip=-26, twist=-720, wx=-12, wy=-6, nx=52, laf=-20, lae=75, RF=(1.0, 0.26, -0.75, 1), LF=(-1.4, 0.3, 1.1, 1), RH=(1.5, 0.25, -1.4, 1))),
    ] + fin(0, -720, RF=(0.5, 0.26, 0, 0), LF=(-0.5, 0.26, 0, 0), RH=(1, 1.4, 0, 0)),
}

# ------------------------------------------------------------------ MYTHIQUE : tout à la fois

# Éclipse totale : il s'élève bras en croix, l'ombre au milieu de la couronne, puis plonge et frappe le sol du poing ;
# sur le côté, un grand salto arrière, le corps cambré en croissant de lune, puis il se pose calmement et claque des doigts.
CROIX = dict(af=6, at=0, ae=4, rlf=-16, rlk=6, llf=34, llk=84, ls=3, lp=62)
CROISSANT = dict(wx=40, nx=42, raf=198, laf=184, as_=22, at=0, ae=6, rlf=-22, rlk=18, llf=-38, llk=40, ls=6, lp=62)
STYLES["TotalEclipse"] = {
    "JumpOverCourt": elan(y=-1.0, af=-60, as_=26) + [
        (0, dict(flip=-26, wx=6, nx=20, af=-30, as_=44, ae=8, rlf=-20, llf=50, rlk=10, llk=80, lp=55, sol=0)),
        # l'ascension : les bras s'ouvrent comme des ailes, poitrine offerte, un genou plié
        (0.2, dict(flip=-54, wx=20, nx=36, as_=66, **CROIX)),
        (0.58, dict(flip=-68, wx=30, nx=50, as_=128, **CROIX)),
        # il se referme et bascule, le poing armé derrière l'épaule
        (0.74, dict(flip=-132, wx=-14, nx=-10, raf=-50, ras_=40, rae=105, laf=60, las_=40, lae=50, rlf=70, llf=92, rlk=92, llk=112, ls=8, lp=30)),
        (0.89, dict(flip=-268, wx=-18, nx=0, raf=-70, ras_=50, rae=110, laf=30, las_=70, lae=20, rlf=62, llf=84, rlk=84, llk=100, ls=12, lp=10, sol=0)),
        (1, dict(y=-1.1, z=0.2, flip=-376, wx=-20, wy=14, nx=-6, raf=60, ras_=8, rae=20, laf=-50, las_=60, lae=6, rlf=30, llf=78, rlk=80, llk=90, ls=14, lp=0, sol=1, RH=(0.45, 0.4, -1.35, 0.7), RF=(0.7, 0.4, 1.35, 0.4), LF=(-0.85, 0.26, -0.7, 0.4))),
        # le poing dans le sol, l'autre bras rejeté vers le ciel, tête baissée ; puis il lève les yeux
        (1.07, dict(y=-1.62, z=0.1, flip=-392, wx=-30, wy=26, nx=-16, laf=-78, las_=62, lae=0, RH=(0.4, 0.16, -1.45, 1), RF=(0.7, 0.42, 1.45, 1), LF=(-0.9, 0.26, -0.8, 1))),
        (1.46, dict(y=-1.56, z=0.1, flip=-390, wx=-28, wy=24, nx=-12, laf=-84, las_=66, lae=0, RH=(0.4, 0.16, -1.45, 1), RF=(0.7, 0.42, 1.45, 1), LF=(-0.9, 0.26, -0.8, 1))),
        (1.64, dict(y=-1.5, z=0.1, flip=-386, wx=-22, wy=18, nx=52, laf=-80, las_=62, lae=4, RH=(0.4, 0.16, -1.45, 1), RF=(0.7, 0.42, 1.45, 1), LF=(-0.9, 0.26, -0.8, 1))),
        (1.84, dict(y=-0.7, z=0, flip=-372, wx=-8, wy=4, nx=20, laf=-30, las_=30, lae=10, RH=(0.9, 1.0, -0.7, 0), RF=(0.6, 0.26, 0.6, 0.9), LF=(-0.6, 0.26, -0.4, 0.9))),
    ] + fin(-360, RF=(0.5, 0.26, 0, 0), LF=(-0.5, 0.26, 0, 0), RH=(1, 1.4, 0, 0)),
    "RoueSautee": elan(af=-50, as_=26) + [
        (0, dict(flip=8, wx=10, nx=12, af=120, as_=24, ae=14, rlf=48, llf=-12, rlk=30, llk=12, ls=5, lp=50, sol=0)),
        (0.2, dict(flip=62, **CROISSANT)),
        (0.5, dict(flip=172, **CROISSANT)),
        (0.74, dict(flip=270, **CROISSANT)),
        (0.88, dict(flip=326, wx=4, nx=16, af=70, as_=60, ae=16, rlf=30, llf=14, rlk=40, llk=44, ls=4, lp=30, sol=0)),
        # posé, droit, tête baissée, une main dans le dos, l'autre bras levé devant lui
        (1, dict(y=-0.3, z=0, flip=360, wx=-6, nx=-14, raf=60, ras_=30, rae=80, laf=-10, las_=24, lae=50, rlf=20, llf=8, rlk=34, llk=22, ls=4, lp=0, sol=1)),
        (1.12, dict(y=0, z=0, flip=360, wx=2, nx=-24, raf=70, ras_=30, rat=0, rae=78, laf=-30, las_=10, lat=-60, lae=74, rlf=3, llf=-3, rlk=4, llk=2, ls=4)),
        # il claque des doigts : le bras se tend d'un coup
        (1.18, dict(y=0, z=0, flip=362, wx=4, nx=-22, raf=88, ras_=34, rae=0, laf=-30, las_=10, lat=-60, lae=78)),
        (1.5, dict(y=0, z=0, flip=362, wx=5, nx=-4, ny=0, raf=84, ras_=34, rae=2, laf=-30, las_=10, lat=-60, lae=78)),
        (1.68, dict(y=0, z=0, flip=361, wx=3, nx=6, ny=-46, raf=52, ras_=26, rae=14, laf=-24, las_=10, lat=-40, lae=60)),
    ] + fin(360),
}

RARETES = {"Common": ["Shinobi", "FreeRunner", "BBoy", "PerfectTen", "CrashDummy"], "Rare": ["MartialSpirit", "PrimaDonna", "ZeroGravity"],
           "Epic": ["Showstopper", "SkySurfer", "Valkyrie", "Matador"], "Legendary": ["TigerInstinct"], "Mythic": ["TotalEclipse"]}
