"""Les 16 emotes de la boutique, de la commune à la légendaire : les poses clés (réglages : voir moteur.py).
Un geste reconnaissable à la silhouette, tenu assez longtemps pour être lu ; une rareté de plus = une mise en scène de plus :
  commune = le geste, en boucle ; rare = + un son et un accent ; épique = + une scène autour du joueur ; légendaire = + le décor.
En jeu, l'emote tourne d'abord le joueur vers sa caméra : « devant » (z négatif) est le côté de celui qui regarde."""
from moteur import Emote, miroir

PIEDS = dict(RF=(0.52, 0, 0.05, 1), LF=(-0.52, 0, -0.05, 1))
DEBOUT = dict(x=0, y=0, z=0, flip=0, tilt=0, yaw=0, wx=0, wy=0, wz=0, nx=0, ny=0, nz=0, af=0, as_=8, ae=12, **PIEDS)
LIBRE = dict(RT=(1.35, -1.0, 0.0, 0), LT=(-1.35, -1.0, 0.0, 0))  # mains rendues au balancement des bras
EMOTES = {}


def p(*poses, **plus):
    """Superpose des poses : la dernière l'emporte."""
    o = {}
    for q in (*poses, plus):
        o.update(q)
    return o


# ------------------------------------------------------------------ COMMUNES : le geste, en boucle
# Le V près de l'œil, penché vers l'objectif ; il change de côté d'un petit bond.
V = dict(x=0.2, y=-0.22, z=0, flip=-7, yaw=10, wx=-13, wy=-14, wz=10, nx=17, ny=6, nz=-13,
         RT=(0.72, 1.42, -0.78, 1), RC=(1, 0.15, -0.25), LT=(-1.18, -1.0, 0.12, 1), LC=(-1, 0.1, 0.35),
         RF=(0.85, 0, 0.35, 1), LF=(-0.62, 0, -0.45, 1), rfo=25, lfo=15)
BOND = dict(x=0, y=0.55, z=0, flip=0, yaw=0, wx=4, wy=0, wz=0, nx=8, ny=0, nz=0, RT=(1.35, -0.1, -0.7, 1), RC=(0.6, -0.8, 0.4),
            LT=(-1.35, -0.1, -0.7, 1), LC=(-0.6, -0.8, 0.4), RF=(0.5, 0.75, 0.25, 1), LF=(-0.5, 0.75, 0.25, 1), rfo=10, lfo=10)
CREUX = dict(y=-0.5, wx=-10, nx=8)
EMOTES["PeaceSign"] = Emote([
    (0, V), (0.18, p(V, y=-0.32)), (0.5, p(V, y=-0.2, nz=-16)), (0.75, p(V, y=-0.3)), (1.05, p(V, nz=-15)), (1.3, p(V, CREUX, RT=(1.0, 1.0, -0.9, 1))),
    (1.48, BOND),
    (1.66, p(miroir(V), y=-0.42)), (1.84, miroir(V)), (2.15, p(miroir(V), y=-0.2, nz=16)), (2.4, p(miroir(V), y=-0.3)), (2.7, p(miroir(V), nz=15)),
    (2.95, p(miroir(V), CREUX, LT=(-1.0, 1.0, -0.9, 1))), (3.13, BOND), (3.31, p(V, y=-0.42)), (3.5, V),
], boucle=(0, 3.5))

# Il applaudit au-dessus de sa tête en se balançant ; le regard suit les mains.
OUVERT, FERME = dict(RT=(1.12, 1.72, -0.72, 1), LT=(-1.12, 1.72, -0.72, 1)), dict(RT=(0.45, 1.93, -0.82, 1), LT=(-0.45, 1.93, -0.82, 1))
CLAP = dict(y=-0.08, wx=3, nx=16, RC=(1, 0.1, -0.2), LC=(-1, 0.1, -0.2), RF=(0.78, 0, 0.05, 1), LF=(-0.78, 0, -0.05, 1), rfo=18, lfo=18)
temps = []
for i in range(4):
    cote = 1 if i < 2 else -1
    temps += [(i * 0.5, p(CLAP, OUVERT, x=0.16 * cote, wz=-7 * cote, nz=-4 * cote, y=-0.06)),
              (i * 0.5 + 0.2, p(CLAP, FERME, x=0.2 * cote, wz=-9 * cote, nz=-6 * cote, y=-0.2, wx=-2)),
              (i * 0.5 + 0.27, p(CLAP, FERME, x=0.2 * cote, wz=-9 * cote, nz=-6 * cote, y=-0.17, wx=0))]
EMOTES["Clap"] = Emote(temps + [(2.0, temps[0][1])], boucle=(0, 2.0))

# Poing serré : trois coups de piston, puis les deux bras en l'air.
SOCLE = dict(RF=(0.85, 0, 0.45, 1), LF=(-0.7, 0, -0.5, 1), rfo=30, lfo=10, LT=(-1.15, -0.25, -0.85, 1), LC=(-0.8, -0.8, 0.6))
HAUT = p(SOCLE, y=-0.12, yaw=-12, wx=7, wy=10, wz=-4, nx=14, ny=4, nz=-3, RT=(1.2, 2.12, -0.42, 1), RC=(1, -0.2, 0.3))
BAS = p(SOCLE, y=-0.55, yaw=-12, wx=-15, wy=-10, wz=3, nx=12, ny=6, nz=0, RT=(1.05, 0.05, -1.12, 1), RC=(0.9, -0.8, 0.5))
JOIE = p(SOCLE, y=0.35, yaw=0, wx=14, wy=0, wz=0, nx=22, ny=0, nz=0, RT=(1.6, 2.1, -0.1, 1), RC=(1, 0.1, 0.4), LT=(-1.6, 2.1, -0.1, 1), LC=(-1, 0.1, 0.4),
         RF=(0.7, 0.35, 0.3, 1), LF=(-0.7, 0.35, 0.1, 1), rfp=25, lfp=25)
EMOTES["LetsGo"] = Emote([
    (0, HAUT), (0.2, BAS), (0.28, BAS), (0.52, HAUT), (0.72, BAS), (0.8, BAS), (1.04, HAUT), (1.24, p(BAS, y=-0.7)), (1.36, p(BAS, y=-0.72, LT=(-1.05, 0.05, -1.12, 1), wy=0, yaw=0)),
    (1.6, JOIE), (1.82, p(JOIE, y=-0.35, RF=(0.8, 0, 0.35, 1), LF=(-0.75, 0, 0, 1), rfp=0, lfp=0, wx=9)), (2.05, p(JOIE, y=-0.1, RF=(0.8, 0, 0.35, 1), LF=(-0.75, 0, 0, 1), rfp=0, lfp=0)), (2.4, p(JOIE, y=-0.18, RF=(0.8, 0, 0.35, 1), LF=(-0.75, 0, 0, 1), rfp=0, lfp=0, wx=11)), (2.75, HAUT),
], boucle=(0, 2.75))

# La vague du stade : tout le corps penche, les bras suivent avec un temps de retard.
VAGUE = dict(y=-0.12, wx=5, nx=10, RT=(1.5, 2.16, -0.2, 1), RC=(1, 0, 0.2), LT=(-1.5, 2.16, -0.2, 1), LC=(-1, 0, 0.2), RF=(0.85, 0, 0, 1), LF=(-0.85, 0, 0, 1), rfo=20, lfo=20)
def balance(k):
    leve = dict(rfp=max(0, -k) * 32, lfp=max(0, k) * 32)
    return p(VAGUE, x=0.42 * k, y=-0.2, tilt=-9 * k, wz=-13 * k, nz=-9 * k, RT=(1.45 + 0.42 * k, 2.14 - 0.24 * max(k, 0), -0.2, 1), LT=(-1.45 + 0.42 * k, 2.14 - 0.24 * max(-k, 0), -0.2, 1), **leve)
EMOTES["StadiumWave"] = Emote([(0, balance(1)), (0.18, p(balance(1), nz=-12)), (0.72, p(VAGUE, y=0)), (1.2, balance(-1)), (1.38, p(balance(-1), nz=12)), (1.92, p(VAGUE, y=0)), (2.4, balance(1))], boucle=(0, 2.4))

# La main sur le visage : il y croit une demi-seconde, puis il secoue la tête.
MAIN = dict(y=-0.14, x=0.05, flip=-3, wx=-17, wy=4, nx=-16, ny=0, nz=5, RT=(0.2, 0.98, -1.02, 1), RC=(0.55, -1, -0.35), LT=(0.18, -0.12, -1.02, 1), LC=(-0.6, -1, -0.1), RF=(0.6, 0, 0.15, 1), LF=(-0.55, 0, -0.15, 1), rfo=18)
EMOTES["Facepalm"] = Emote([
    (0, DEBOUT), (0.3, p(DEBOUT, y=-0.02, wx=7, nx=12, af=14, as_=30, ae=40, RT=(1.6, -0.2, -0.75, 0.2))), (0.55, p(wx=5, nx=10, RT=(1.0, 0.55, -1.2, 1), RC=(0.8, -0.8, 0), LT=(-1.1, -0.5, -0.6, 0.6))),
    (0.72, p(MAIN, y=-0.24, wx=-22, nx=-24)), (0.95, MAIN), (1.35, p(MAIN, ny=13, wy=7)), (1.85, p(MAIN, ny=-13, wy=0)), (2.35, p(MAIN, ny=11, wy=6)), (2.8, p(MAIN, ny=-6, y=-0.1, wx=-13)), (3.15, p(MAIN, ny=0, y=-0.24, wx=-20, nx=-20)), (3.7, MAIN),
], boucle=(0.95, 3.7))

# « Chut », puis la main glisse le long de la mâchoire et le menton se lève.
PROFIL = dict(x=0.08, y=-0.06, yaw=-34, wx=3, wy=-4, wz=0, nx=6, ny=-16, nz=0, RT=(1.25, -1.0, 0.1, 1), RC=(1, 0, 0.5), RF=(0.6, 0, 0.3, 1), LF=(-0.45, 0, -0.45, 1), rfo=40, lfo=-20)
CHUT = p(PROFIL, yaw=-12, ny=-4, nx=-5, LT=(-0.3, 0.95, -1.12, 1), LC=(-0.8, -0.8, -0.2))
EMOTES["Jawline"] = Emote([
    (0, CHUT), (0.16, p(CHUT, nx=-9, LT=(-0.22, 0.98, -1.05, 1))), (0.7, p(CHUT, nx=-8, LT=(-0.22, 0.98, -1.05, 1))),
    (1.05, p(PROFIL, LT=(-1.02, 1.22, -0.25, 1), LC=(-1, -0.5, 0.2), nx=8)), (1.2, p(PROFIL, LT=(-1.02, 1.2, -0.28, 1), LC=(-1, -0.5, 0.2), nx=8)),
    (1.85, p(PROFIL, LT=(-0.6, 0.72, -1.0, 1), LC=(-1, -0.6, -0.2), nx=16, ny=-20)), (2.05, p(PROFIL, LT=(-0.62, 0.62, -1.28, 1), LC=(-0.9, -0.8, -0.2), nx=24, ny=-22, wx=6)),
    (2.35, p(PROFIL, LT=(-1.25, -0.85, -0.3, 1), LC=(-1, -0.2, 0.5), nx=20, ny=-22, wx=6)), (3.05, p(PROFIL, LT=(-1.25, -0.9, -0.2, 1), LC=(-1, -0.2, 0.5), nx=17, ny=-20, wx=5)), (3.3, p(PROFIL, LT=(-1.1, 0.1, -0.9, 1), LC=(-1, -0.6, 0), nx=2, ny=-8, yaw=-22)), (3.6, CHUT),
], boucle=(0, 3.6))

# Deux coups sur une épaule, un sur l'autre, il remet son col et relève le menton.
CALME = dict(x=0.1, y=-0.05, yaw=-8, wx=2, wy=0, wz=0, nx=8, ny=0, nz=-3, RT=(1.28, -0.98, -0.1, 1), RC=(1, -0.1, 0.5), LT=(-1.28, -0.98, -0.1, 1), LC=(-1, -0.1, 0.5), RF=(0.62, 0, 0.28, 1), LF=(-0.55, 0, -0.22, 1), rfo=30, lfo=8)
EPAULE = p(CALME, wy=8, nx=-7, ny=36, nz=6, RT=(-0.38, 0.82, -0.72, 1), RC=(0.4, -0.6, -1))
CHASSE = p(EPAULE, wy=2, ny=32, RT=(0.05, 1.05, -1.2, 1))
AUTRE, AUTRE2 = p(CALME, wy=-8, nx=-7, ny=-36, nz=-6, LT=(0.38, 0.82, -0.72, 1), LC=(-0.4, -0.6, -1)), p(CALME, wy=-2, nx=-5, ny=-30, nz=-6, LT=(-0.05, 1.05, -1.2, 1), LC=(-0.4, -0.6, -1))
COL = p(CALME, y=-0.1, wx=-3, nx=2, nz=0, RT=(0.42, 0.55, -0.82, 1), RC=(1, -0.5, -0.2), LT=(-0.42, 0.55, -0.82, 1), LC=(-1, -0.5, -0.2))
EMOTES["DustOff"] = Emote([
    (0, CALME), (0.3, EPAULE), (0.42, CHASSE), (0.62, EPAULE), (0.74, CHASSE), (0.98, p(CALME, ny=8)), (1.26, AUTRE), (1.38, AUTRE2), (1.7, COL), (1.86, p(COL, RT=(0.5, 0.3, -0.95, 1), LT=(-0.5, 0.3, -0.95, 1), wx=5, nx=14, y=-0.02)), (2.05, COL), (2.2, p(COL, RT=(0.5, 0.3, -0.95, 1), LT=(-0.5, 0.3, -0.95, 1), wx=6, nx=18, y=0)),
    (2.55, p(CALME, wx=5, nx=18)), (3.2, p(CALME, wx=4, nx=16, nz=-6)), (3.7, CALME),
], boucle=(0, 3.7))

# ------------------------------------------------------------------ RARES : + un son et un accent
# Bras croisés, il tourne le dos et regarde par-dessus l'épaule : « hmph ».
CROISES = dict(RT=(-0.22, 0.02, -0.86, 1), RC=(0.75, -0.75, -0.35), LT=(0.1, -0.22, -1.0, 1), LC=(-0.75, -0.75, -0.35))
DOS = p(CROISES, x=0.06, y=-0.03, pivot=132, wx=4, wy=-20, wz=3, nx=5, ny=-62, nz=4, RF=(0.62, 0, 0.1, 1), LF=(-0.55, 0, -0.1, 1), rfo=22, lfo=15)
EMOTES["TooCool"] = Emote([
    (0, p(DEBOUT, pivot=0)), (0.35, p(DEBOUT, CROISES, nx=-10, wx=-4)), (0.55, p(DEBOUT, CROISES, nx=-6, y=-0.06, pivot=0)),
    (0.8, p(CROISES, pivot=66, y=-0.1, wy=0, ny=10, nx=-8, RF=(0.55, 0.3, 0.1, 1), LF=(-0.52, 0, 0, 1))), (1.08, p(DOS, wy=0, ny=0, nx=-8, y=-0.12)),
    (1.45, p(DOS, wy=-6, ny=-14, nx=-10)), (1.7, p(DOS, nx=13, ny=-64, y=0.0, wx=9)), (1.88, p(DOS, nx=2, y=-0.08, wx=2)), (2.15, DOS), (4.2, p(DOS, nx=8, ny=-58)), (6.15, DOS),
], boucle=(2.15, 6.15), ondes=[("wx", 1.6, 2.0, 0, 2.2, 6.1), ("y", 0.025, 2.0, 0.1, 2.2, 6.1)], reperes=dict(Hmph=1.68))

# Il gonfle la poitrine et souffle dans une corne invisible : deux coups brefs, un long.
CORNE = dict(RT=(0.3, 1.0, -1.05, 1), RC=(0.9, -0.5, -0.2), LT=(-0.28, 1.12, -1.34, 1), LC=(-0.9, -0.5, -0.4), RF=(0.75, 0, 0.45, 1), LF=(-0.6, 0, -0.45, 1), rfo=30, lfo=8)
PLEIN = p(CORNE, y=-0.18, z=0.15, wx=15, nx=10, yaw=0, wy=0, wz=0)
SOUFFLE = p(CORNE, y=-0.3, z=-0.12, wx=-9, nx=12, wy=0, wz=0)
EMOTES["HypeHorn"] = Emote([
    (0, DEBOUT), (0.4, p(PLEIN, RT=(0.75, 0.2, -1.2, 1), LT=(-0.75, 0.2, -1.2, 1), wx=5)), (0.75, PLEIN),
    (0.87, SOUFFLE), (1.02, p(SOUFFLE, wx=-6)), (1.12, p(PLEIN, wx=6)), (1.22, SOUFFLE), (1.38, p(SOUFFLE, wx=-6)), (1.62, p(PLEIN, wx=18, nx=16)),
    (1.78, p(SOUFFLE, y=-0.36)), (2.1, p(SOUFFLE, wy=16, wz=5, nx=17)), (2.55, p(SOUFFLE, wy=-16, wz=-5, nx=20, wx=2)), (2.95, p(SOUFFLE, wx=5, nx=24, y=-0.12)),
    (3.15, p(CORNE, y=-0.45, wx=-10, nx=8, RT=(1.0, 0.1, -1.1, 1), LT=(-0.9, -0.3, -0.8, 1), LC=(-0.8, -0.8, 0.4))), (3.4, p(CORNE, y=0, wx=8, nx=18, RT=(1.15, 1.9, -0.35, 1), RC=(1, 0, 0.3), LT=(-1.15, -0.6, -0.5, 1), LC=(-0.8, -0.8, 0.4))),
    (3.75, p(CORNE, y=-0.1, wx=6, nx=16, RT=(1.15, 1.85, -0.35, 1), RC=(1, 0, 0.3), LT=(-1.15, -0.6, -0.5, 1), LC=(-0.8, -0.8, 0.4))), (4.2, p(DEBOUT, LIBRE)),
], boucle=(0, 4.2), reperes=dict(Coup1=0.85, Coup2=1.2, Coup3=1.76, Fin=2.95))

# La main sur le visage, l'épaule qui tremble : il rit. Puis il renverse la tête, bras ouverts.
OEIL = dict(x=0, y=-0.12, flip=-4, wx=-20, wy=12, wz=4, nx=-14, ny=-8, nz=-9, RT=(0.22, 1.05, -1.0, 1), RC=(0.9, -0.6, -0.5), LT=(-0.55, -0.62, -0.75, 1), LC=(-1, -0.4, 0.3), RF=(0.7, 0, 0.35, 1), LF=(-0.6, 0, -0.35, 1), rfo=28, lfo=10)
RIRE = dict(x=0, y=-0.08, z=0.12, flip=5, wx=22, wy=0, wz=0, nx=24, ny=0, nz=0, RT=(2.4, 0.2, -0.3, 1), RC=(0.6, -0.9, 0.4), LT=(-2.4, 0.2, -0.3, 1), LC=(-0.7, -0.9, 0.4), hx=-25, RF=(0.8, 0, 0.35, 1), LF=(-0.75, 0, -0.35, 1), rfo=28, lfo=20)
EMOTES["VillainArc"] = Emote([
    (0, DEBOUT), (0.55, OEIL), (0.8, p(OEIL, hx=0)), (1.9, p(OEIL, wx=-14, nx=-4, y=-0.08)), (2.35, p(OEIL, wx=-10, nx=6, nz=-14)), (2.6, p(OEIL, y=-0.5, wx=-34, nx=-20, flip=-6)), (2.68, p(OEIL, y=-0.52, wx=-35, nx=-20, flip=-6)),
    (2.88, p(RIRE, y=0, wx=27, nx=30)), (3.1, RIRE), (4.7, p(RIRE, nx=20, wx=19)), (5.1, p(RIRE, wx=6, nx=4, RT=(0.95, 0.9, -1.15, 1), LT=(-1.3, -0.4, -0.6, 1))), (5.45, p(OEIL, wx=-8, nx=2, nz=-14)), (6.0, p(OEIL, hx=0)),
], boucle=(0.8, 6.0), ondes=[("wx", 1.8, 0.14, 0, 1.0, 2.3), ("y", 0.035, 0.14, 0.2, 1.0, 2.3), ("nx", 1.6, 0.14, 0.4, 1.2, 2.3), ("wx", 2.6, 0.17, 0, 3.1, 4.7), ("nx", 2.2, 0.17, 0.3, 3.1, 4.7), ("y", 0.05, 0.17, 0.2, 3.1, 4.7)],
    reperes=dict(Oeil=1.9, Eclate=2.86, Reprise=5.45))

# Il quitte le sol sans effort, mains dans le dos, et regarde tout le monde de haut.
VOL = dict(x=0, y=1.75, z=0, flip=3, wx=7, wy=0, wz=0, nx=-15, ny=0, nz=0, RT=(0.42, -0.62, 0.72, 1), RC=(1, -0.2, 0.3), LT=(-0.42, -0.62, 0.72, 1), LC=(-1, -0.2, 0.3), RF=(0.5, 1.5, 0, 0), LF=(-0.5, 1.5, 0, 0),
           rlf=4, llf=26, ls=2, rlk=10, llk=58, rlp=48, llp=40)
EMOTES["AboveYou"] = Emote([
    (0, DEBOUT), (0.45, p(DEBOUT, y=-0.32, wx=-9, nx=-14, af=-20, ae=20, lf=0, lk=0, lp=0)), (0.8, p(DEBOUT, y=0.12, wx=4, nx=-10, fp=34, RT=(0.8, -0.8, 0.4, 0.6), LT=(-0.8, -0.8, 0.4, 0.6))),
    (1.0, dict(RF=(0.5, 0.2, 0.1, 0.6), LF=(-0.5, 0.2, 0.1, 0.6), RT=(0.42, -0.62, 0.72, 1), LT=(-0.42, -0.62, 0.72, 1), lf=3, lk=6, lp=30)), (1.25, dict(RF=(0.5, 0.6, 0.1, 0), LF=(-0.5, 0.6, 0.1, 0))),
    (2.0, p(VOL, nx=-4)), (2.4, VOL), (4.4, p(VOL, y=1.98, yaw=5, ny=-14, nx=-17, llk=50, llf=20)), (6.4, p(VOL, y=1.75, yaw=0, ny=0)), (8.4, p(VOL, y=1.98, yaw=-5, ny=14, nx=-17, llk=50, llf=20)), (10.4, VOL),
], boucle=(2.4, 10.4), ondes=[("wx", 1.5, 2.0, 0, 2.4, 10.4)], reperes=dict(Decolle=0.82, Regard=2.3))

# La danse de l'aura farmer : 120 temps par minute, huit temps, un rebond à chaque temps.
T = 0.5
BASE = dict(RF=(0.78, 0, 0.1, 1), LF=(-0.78, 0, -0.1, 1), rfo=25, lfo=25, RC=(0.9, -0.7, 0.2), LC=(-0.9, -0.7, 0.2))
def rouleau(k, x):  # les avant-bras tournent l'un autour de l'autre
    from math import cos, pi, sin
    c, s = cos(2 * pi * k), sin(2 * pi * k)
    return dict(RT=(0.18, 0.12 + 0.3 * c, -1.05 + 0.27 * s, 1), LT=(-0.18, 0.12 - 0.3 * c, -1.05 - 0.27 * s, 1), x=x, wz=-22 * x, nz=16 * x, wx=-4, nx=6, wy=0, ny=0, yaw=0)
POINTE = dict(x=0.3, yaw=-10, wx=4, wy=-14, wz=-7, nx=9, ny=-34, nz=6, RT=(2.35, 1.35, -0.55, 1), RC=(0.6, -0.8, 0.5), LT=(-0.5, -0.05, -0.92, 1), LC=(-0.9, -0.6, -0.1), rfo=45, lfp=30)
COIFFE = dict(x=-0.2, yaw=10, wx=9, wy=8, wz=7, nx=13, ny=12, nz=9, RT=(0.68, 1.78, -0.62, 1), RC=(1, 0.3, -0.4), LT=(-1.25, -0.9, 0.1, 1), LC=(-1, 0, 0.4), rfp=25)
POSE = dict(x=0, y=-0.3, yaw=0, wx=-5, wy=0, wz=0, nx=15, ny=0, nz=-9, RT=(1.55, -0.55, -0.75, 1), RC=(0.9, 0.1, 0.5), LT=(-1.55, -0.55, -0.75, 1), LC=(-0.9, 0.1, 0.5), hx=30, rfp=0)
danse = [(t * 0.125, p(BASE, rouleau(t * 0.25, 0.24 * (-1 if t < 4 else 1) * min(1, (t % 4 + 0.6) / 1.6) if t < 8 else 0.24), hx=0, rfo=25, lfo=25, rfp=0, lfp=0)) for t in range(0, 8)]
danse += [(2 * T + 0.12, p(BASE, POINTE)), (4 * T - 0.16, p(BASE, POINTE, RT=(2.4, 1.45, -0.5, 1))),
          (4 * T + 0.12, p(BASE, miroir(POINTE))), (6 * T - 0.16, p(BASE, miroir(POINTE), LT=(-2.4, 1.45, -0.5, 1))),
          (6 * T + 0.14, p(BASE, COIFFE, lfp=0)), (6 * T + 0.42, p(BASE, COIFFE, RT=(0.72, 1.78, 0.02, 1), nx=20, ny=8)), (7 * T + 0.03, p(BASE, POSE, y=-0.1, RT=(1.95, 0.7, -0.95, 1), RC=(0.4, -0.9, 0.3))), (7 * T + 0.14, p(BASE, POSE)), (8 * T - 0.1, p(BASE, POSE, nx=17)), (8 * T, danse[0][1])]
EMOTES["AuraFarmer"] = Emote(danse, boucle=(0, 8 * T), ondes=[("y", 0.09, T, 0.25)], reperes=dict(Aura1=2 * T + 0.1, Aura2=4 * T + 0.1, Aura3=7 * T + 0.08))

# ------------------------------------------------------------------ ÉPIQUES : + une scène autour du joueur
# Poings serrés, il monte en puissance en trois paliers, puis tout lâche d'un cri.
LARGE = dict(x=0, z=0, RF=(1.08, 0, 0.05, 1), LF=(-1.08, 0, -0.05, 1), rfo=38, lfo=38, RC=(1, 0, 0.7), LC=(-1, 0, 0.7), wy=0, wz=0, ny=0, nz=0, flip=0)
CHARGE = p(LARGE, y=-0.6, wx=-17, nx=-6, RT=(1.42, -0.5, -0.72, 1), LT=(-1.42, -0.5, -0.72, 1))
PALIER = p(LARGE, y=-0.48, wx=-5, nx=10, RT=(1.55, -0.42, -0.6, 1), LT=(-1.55, -0.42, -0.6, 1))
RAMASSE = p(LARGE, y=-0.98, wx=-40, nx=-26, RT=(-0.12, 0.0, -1.0, 1), LT=(0.12, -0.12, -1.02, 1), RC=(1, -0.4, 0), LC=(-1, -0.4, 0))
CRI = p(LARGE, y=-0.28, z=0.1, wx=20, nx=30, RT=(1.95, -0.5, 0.3, 1), LT=(-1.95, -0.5, 0.3, 1))
PLEINS = p(LARGE, y=-0.12, z=0, wx=4, nx=-9, RT=(1.55, -0.9, -0.18, 1), LT=(-1.55, -0.9, -0.18, 1))
EMOTES["PowerUp"] = Emote([
    (0, DEBOUT), (0.3, p(DEBOUT, y=0.05, wx=6, nx=4, RF=(0.85, 0.55, -0.1, 1), RT=(1.2, 0.2, -0.95, 1), LT=(-1.2, 0.2, -0.95, 1))), (0.5, p(CHARGE, y=-0.72, wx=-22)), (0.85, CHARGE),
    (1.25, p(CHARGE, y=-0.72, wx=-23, nx=-12)), (1.45, PALIER), (1.9, CHARGE), (2.1, p(CHARGE, y=-0.76, wx=-25, nx=-14)), (2.28, p(PALIER, wx=-1, nx=14)), (2.65, CHARGE), (2.82, p(CHARGE, y=-0.8, wx=-26, nx=-14)), (2.98, p(PALIER, wx=2, nx=18)),
    (3.3, RAMASSE), (3.52, p(RAMASSE, y=-1.02, wx=-42)), (3.64, p(CRI, y=-0.18, wx=26, nx=36)), (3.85, CRI), (5.2, p(CRI, wx=17, nx=26)), (6.0, p(PLEINS, nx=-14)), (6.5, PLEINS), (8.5, p(PLEINS, nx=-6, wx=6, y=-0.08)), (10.5, PLEINS),
], boucle=(6.5, 10.5), ondes=[("wx", 0.7, 0.09, 0, 0.9, 1.5), ("wx", 1.1, 0.085, 0, 1.6, 2.4), ("wx", 1.7, 0.08, 0, 2.4, 3.5), ("y", 0.02, 0.09, 0.3, 1.0, 3.5), ("x", 0.02, 0.075, 0, 1.6, 3.5),
                              ("wx", 2.0, 0.08, 0, 3.7, 5.3), ("nx", 1.8, 0.09, 0.3, 3.7, 5.3), ("x", 0.03, 0.07, 0, 3.7, 5.2)], reperes=dict(Appui=0.48, Palier1=1.42, Palier2=2.25, Palier3=2.95, Cri=3.6, Calme=5.6))

# Une pichenette par-dessus l'épaule, il s'éloigne au ralenti ; tout explose dans son dos, il remet ses manches.
MARCHE = dict(x=0, wx=3, wz=0, nx=2, ny=0, nz=0, flip=0, rfo=10, lfo=10, RC=(1, -0.3, 0.6), LC=(-1, -0.3, 0.6))
POCHE = dict(RT=(1.12, -0.86, -0.42, 1), LT=(-1.12, -0.86, -0.42, 1))
MANCHES = dict(RT=(-0.12, -0.2, -1.05, 1), RC=(1, -0.5, 0), LT=(-0.12, -0.42, -1.12, 1), LC=(-1, -0.5, 0))
FIN = p(MARCHE, z=-2.25, y=-0.04, RF=(0.66, 0, -2.1, 1), LF=(-0.55, 0, -2.35, 1), rfo=30, rfp=0, lfp=0, wx=4, nx=8, nz=-4, **POCHE)
EMOTES["DontLookBack"] = Emote([
    (0, DEBOUT), (0.28, p(DEBOUT, wy=-8, RT=(1.35, -0.85, 0.25, 1), RC=(0.8, -0.4, 0.8))), (0.52, p(DEBOUT, wy=4, nx=3, RT=(1.3, 0.75, -0.9, 1), RC=(0.7, -0.9, 0), LT=(-1.2, -0.95, -0.1, 1))),
    (0.66, p(DEBOUT, wy=-6, nx=6, ny=8, RT=(1.42, 1.62, -0.02, 1), RC=(0.9, 0.3, -0.6))), (0.95, p(DEBOUT, wy=-4, nx=5, ny=6, RT=(1.45, 1.5, -0.05, 1), RC=(0.9, 0.3, -0.6))),
    (1.13, p(DEBOUT, wy=-2, nx=4, ny=4, RT=(1.95, 0.3, -0.9, 1), RC=(0.2, -0.9, 0.5))), (1.3, p(MARCHE, POCHE, z=-0.1, y=-0.05, RF=(0.42, 0.12, -0.1, 1), LF=(-0.42, 0, -0.05, 1), rfp=12)), (1.62, p(MARCHE, z=-0.38, y=-0.02, x=-0.1, wy=5, RF=(0.36, 0.34, -0.55, 1), LF=(-0.36, 0, -0.05, 1), rfp=0, **POCHE)),
    (2.05, p(MARCHE, z=-0.72, y=-0.1, x=0, wy=-6, RF=(0.34, 0, -1.3, 1), LF=(-0.36, 0, -0.05, 1), lfp=34, **POCHE)),
    (2.17, p(MARCHE, z=-0.86, y=-0.16, wx=-7, nx=-6, RF=(0.34, 0, -1.3, 1), LF=(-0.36, 0, -0.05, 1), lfp=38, RT=(1.45, -0.7, -0.6, 1), LT=(-1.45, -0.7, -0.6, 1))),
    (2.6, p(MARCHE, z=-1.2, y=-0.04, x=0.1, wy=-5, RF=(0.36, 0, -1.3, 1), LF=(-0.34, 0.34, -1.4, 1), lfp=0, **POCHE)), (3.05, p(MARCHE, z=-1.6, y=-0.1, x=0, wy=6, RF=(0.36, 0, -1.3, 1), LF=(-0.36, 0, -2.25, 1), rfp=34, **POCHE)),
    (3.4, p(MARCHE, z=-2.0, y=-0.03, RF=(0.45, 0.26, -1.75, 1), LF=(-0.45, 0, -2.3, 1), rfp=10, **POCHE)), (3.75, p(FIN, wy=0)),
    (4.15, p(FIN, MANCHES, nx=-10, nz=0)), (4.32, p(FIN, MANCHES, nx=-8, RT=(0.12, -0.12, -0.98, 1), wy=-4)), (4.5, p(FIN, MANCHES, nx=-10)), (4.66, p(FIN, MANCHES, nx=-6, RT=(0.12, -0.12, -0.98, 1), wy=-4)),
    (5.05, p(FIN, nx=2, wy=0)), (5.45, p(FIN, nx=13, wx=6)), (5.8, p(FIN, nx=10)), (7.8, p(FIN, nx=11, nz=-6, wx=6)), (9.8, p(FIN, nx=10)),
], boucle=(5.8, 9.8), ondes=[("wx", 1.2, 2.0, 0, 5.8, 9.8)], reperes=dict(Pichenette=0.62, Boum=2.05, Boum2=4.3, Fin=5.45))

# Mains dans le dos. Les balles s'arrêtent dans l'air autour de lui ; il en touche une du doigt, elles repartent toutes.
TRANQUILLE = p(DEBOUT, wx=5, nx=6, RT=(0.42, -0.62, 0.72, 1), RC=(1, -0.2, 0.3), LT=(-0.42, -0.62, 0.72, 1), LC=(-1, -0.2, 0.3), RF=(0.55, 0, 0.12, 1), LF=(-0.5, 0, -0.15, 1), rfo=22, lfo=10, y=-0.02)
DOIGT = p(TRANQUILLE, wx=1, nx=2, ny=-36, nz=-6, wy=-4, RT=(2.05, 0.7, -1.0, 1), RC=(0.3, -1, 0.2))
EMOTES["Untouchable"] = Emote([
    (0, DEBOUT), (0.25, p(DEBOUT, RT=(1.3, -0.85, 0.35, 0.8), LT=(-1.3, -0.85, 0.35, 0.8), RC=(1, -0.2, 0.3), LC=(-1, -0.2, 0.3))), (0.65, TRANQUILLE), (1.75, p(TRANQUILLE, nx=7)),
    (2.15, p(TRANQUILLE, ny=36, nx=3, nz=5)), (2.5, p(TRANQUILLE, ny=34, nx=2, nz=5)), (2.95, p(TRANQUILLE, ny=-34, nx=4, nz=-5)), (3.2, p(TRANQUILLE, ny=-30, nx=4, nz=-8)),
    (3.5, p(DOIGT, RT=(1.6, -0.35, -0.5, 1), ny=-32)), (3.9, DOIGT), (4.12, p(DOIGT, RT=(1.95, 0.66, -0.92, 1), nx=0)), (4.2, p(DOIGT, wy=-9, RT=(2.18, 0.74, -1.14, 1))), (4.42, p(DOIGT, wy=-8, RT=(2.14, 0.72, -1.1, 1))),
    (4.75, p(DOIGT, wy=-3, RT=(1.95, 0.2, -0.75, 1), nx=8, ny=-14)), (5.05, p(TRANQUILLE, RT=(1.4, -0.7, 0.0, 1), nx=9)), (5.4, p(TRANQUILLE, nx=11)), (5.8, TRANQUILLE),
], boucle=(0.65, 5.8), reperes=dict(Balle1=0.95, Balle2=1.13, Balle3=1.28, Balle4=1.4, Balle5=1.5, Balle6=1.58, Touche=4.2))

# Le doigt levé, il fait surgir un échiquier. Quatre pions tombent ensemble autour de lui, puis le roi s'écrase derrière lui ; il le renverse d'un doigt et s'assoit sur sa tête.
JUGE = p(DEBOUT, wx=3, nx=4, RF=(0.6, 0, 0.1, 1), LF=(-0.6, 0, -0.1, 1), rfo=20, lfo=16)
ORDRE = p(JUGE, RT=(1.15, 2.1, -0.3, 1), RC=(1, 0.1, 0.2), LT=(-1.3, -0.95, 0.1, 1), LC=(-1, -0.2, 0.4))
FLANC = p(JUGE, wy=-34, ny=-30, nx=8, LT=(-1.3, -0.95, 0.1, 1), LC=(-1, -0.2, 0.4), RC=(0.3, -1, 0.2))
ASSIS = dict(x=0.05, y=0.02, z=0.62, flip=0, yaw=0, tilt=0, wx=-24, wy=6, wz=-5, nx=12, ny=-4, nz=7, RF=(0.72, 0, -0.32, 1), LF=(-0.9, 0, -0.52, 1), rfo=18, lfo=30, rfp=0, lfp=0,
             RT=(0.28, 0.42, -0.98, 1), RC=(0.7, -1, -0.5), LT=(-1.05, -0.72, -0.95, 1), LC=(-1, -0.1, 0.4))
EMOTES["Checkmate"] = Emote([
    (0, DEBOUT), (0.25, p(JUGE, y=-0.12, RT=(1.2, -0.4, -0.5, 1), RC=(1, -0.5, 0.2))), (0.58, ORDRE), (0.78, p(ORDRE, nx=9, RT=(1.12, 2.16, -0.24, 1))),
    (1.06, p(JUGE, y=-0.3, wx=-14, nx=6, RT=(0.95, -0.35, -1.45, 1), RC=(1, -0.2, 0.2), LT=(-1.45, -0.6, 0.3, 1))), (1.3, p(JUGE, y=-0.22, wx=-9, nx=6, RT=(1.0, -0.4, -1.35, 1), RC=(1, -0.2, 0.2), LT=(-1.45, -0.65, 0.3, 1))),
    (1.66, p(JUGE, y=-0.26, wx=-4, nx=2)), (1.95, p(JUGE, nx=5)), (2.3, p(JUGE, nx=6)), (2.47, p(JUGE, y=-0.42, wx=-12, nx=-4, ny=-8, RT=(1.7, -0.6, 0.0, 1), LT=(-1.7, -0.6, 0.0, 1), RF=(0.8, 0, 0.15, 1), LF=(-0.8, 0, -0.15, 1))), (2.8, p(JUGE, nx=2, ny=-8)),
    (3.15, p(FLANC, wy=-18, ny=-46, nx=16, nz=-5, RT=(1.35, -0.95, 0.05, 1))), (3.5, p(FLANC, ny=-40, nx=18, RT=(1.4, -0.8, 0.05, 1))), (3.85, p(FLANC, RT=(1.95, 0.7, 0.15, 1))), (4.05, p(FLANC, RT=(1.9, 0.72, 0.13, 1), nx=5)), (4.13, p(FLANC, wy=-40, RT=(2.35, 0.82, 0.12, 1))), (4.3, p(FLANC, wy=-39, RT=(2.33, 0.8, 0.12, 1))),
    (4.65, p(JUGE, wy=-6, ny=8, nx=8, RT=(1.4, -0.7, -0.1, 1), RC=(1, -0.3, 0.4))), (4.98, p(JUGE, nx=7)), (5.08, p(JUGE, y=-0.3, wx=-7, nx=2)), (5.4, p(JUGE, nx=8)), (6.05, p(JUGE, nx=6)),
    (6.25, p(JUGE, y=-0.35, wx=-18, z=0.05, RT=(1.4, -0.5, 0.35, 1), LT=(-1.4, -0.5, 0.35, 1))), (6.45, p(ASSIS, y=0.32, z=0.4, wx=-10, RT=(1.4, -0.3, -0.4, 1), LT=(-1.4, -0.3, -0.4, 1), RF=(0.6, 0.3, -0.7, 1), LF=(-0.7, 0.35, -0.8, 1))), (6.66, p(ASSIS, y=-0.02, wx=-12, nx=2, RT=(1.0, -0.6, -0.8, 1))),
    (7.05, p(ASSIS, wx=-25)), (7.6, ASSIS), (9.6, p(ASSIS, wx=-22, nx=9, nz=10)), (11.6, ASSIS),
], boucle=(7.6, 11.6), ondes=[("wx", 0.8, 2.0, 0, 7.6, 11.6)], reperes=dict(Ordre=1.0, Pion1=1.6, Pion2=1.6, Pion3=1.6, Pion4=1.6, Roi=2.42, Touche=4.12, Brise=5.0, Trone=6.15, Assis=6.62))

# ------------------------------------------------------------------ LÉGENDAIRE : + le décor, vu par tous
# Une balle géante tombe du ciel. Il dégaine, tranche, range la lame sans se presser ; au « clic », la balle s'ouvre en deux.
BOUCHE, SORTIE = (-0.25, -0.4, -0.85), (0.77, 0.31, -0.56)  # l'entrée du fourreau, et la direction où sort la lame
fourreau = lambda d: tuple(b + (d + 0.3) * s for b, s in zip(BOUCHE, SORTIE)) + (1,)  # d = longueur de lame sortie
SAYA = dict(LT=(*BOUCHE, 1), LC=(-1, -0.6, 0.2))
GARDE = p(SAYA, x=0, y=-0.85, z=0, flip=0, yaw=14, wx=-27, wy=16, wz=0, nx=-6, ny=-14, nz=0, RT=fourreau(0.16), RC=(1, -0.4, 0), RF=(0.7, 0, -0.85, 1), LF=(-0.75, 0, 0.95, 1), rfo=8, lfo=38, lfp=12)
TRANCHE = p(SAYA, x=0.12, y=-0.95, z=-0.15, yaw=0, wx=-12, wy=-34, wz=-6, nx=10, ny=26, nz=4, RT=(2.42, 1.05, 0.05, 1), RC=(0.4, -1, 0.3), RF=(0.85, 0, -1.0, 1), LF=(-0.8, 0, 1.0, 1), rfo=14, lfo=42, lfp=16)
DROIT = p(SAYA, x=0, y=-0.05, z=0, yaw=4, wx=3, wy=0, wz=0, nx=-4, ny=0, nz=0, RC=(1, -0.5, 0.1), RF=(0.55, 0, -0.15, 1), LF=(-0.55, 0, 0.2, 1), rfo=14, lfo=22, lfp=0)
SEREIN = p(DROIT, nx=6, wx=5, RT=(1.3, -0.98, -0.12, 1), RC=(1, -0.2, 0.4), LT=(-1.28, -0.98, -0.12, 1), LC=(-1, -0.2, 0.4))
EMOTES["CleanCut"] = Emote([
    (0, DEBOUT), (0.3, p(DEBOUT, y=-0.12, RF=(0.62, 0.22, -0.45, 1), LF=(-0.55, 0, 0.1, 1), LT=(*BOUCHE, 1), LC=(-1, -0.6, 0.2), nx=-6)), (0.62, p(GARDE, RT=fourreau(0.62), y=-0.75)), (1.0, p(GARDE, RT=fourreau(0.42), nx=-16)), (1.85, p(GARDE, RT=fourreau(0.3), y=-0.9, nx=-18)),
    (2.12, p(GARDE, y=-1.0, wx=-30, nx=16, ny=-16)), (2.24, p(GARDE, y=-1.02, wx=-30, wy=22, nx=18)),
    (2.3, p(TRANCHE, wy=-2, yaw=6, RT=(0.95, 0.5, -1.6, 1), wx=-20, nx=14, ny=4)), (2.37, TRANCHE), (2.5, p(TRANCHE, wy=-40, RT=(2.38, 1.15, 0.25, 1))), (3.15, p(TRANCHE, wy=-37, RT=(2.38, 1.12, 0.2, 1))),
    (3.7, p(DROIT, y=-0.35, wy=-18, RT=(2.3, 0.9, -0.25, 1), nx=2, ny=8)), (3.88, p(DROIT, y=-0.3, wy=-20, RT=(2.25, 1.0, -0.2, 1), nx=2, ny=8)), (4.0, p(DROIT, y=-0.36, wy=-8, RT=(2.0, -0.35, -0.8, 1), nx=-4, ny=-4)), (4.3, p(DROIT, y=-0.3, wy=-8, RT=(2.0, -0.3, -0.8, 1), nx=-4, ny=-4)),
    (4.75, p(DROIT, y=-0.16, wy=6, RT=fourreau(1.12), nx=-8, ny=10)), (4.95, p(DROIT, y=-0.14, wy=8, RT=fourreau(1.08), nx=-12, ny=12)), (6.05, p(DROIT, y=-0.1, wy=10, RT=fourreau(0.3), nx=-22, ny=10)), (6.4, p(DROIT, y=-0.1, wy=10, RT=fourreau(0.24), nx=-24, ny=10)),
    (6.46, p(DROIT, y=-0.13, wy=11, RT=fourreau(0.1), nx=-22, ny=10)), (7.0, p(DROIT, y=-0.1, wy=10, RT=fourreau(0.1), nx=-20, ny=8)), (7.12, p(DROIT, y=-0.16, wx=-5, wy=8, RT=fourreau(0.1), nx=-18, ny=6)),
    (7.9, p(DROIT, y=-0.06, wy=2, RT=fourreau(0.12), nx=-6)), (8.5, p(SEREIN, nx=2)), (9.0, p(SEREIN, RT=(0.98, 0.2, -1.3, 1), RC=(0.8, -1, 0), nx=-6, ny=-12, nz=-5)), (9.9, p(SEREIN, RT=(0.98, 0.26, -1.32, 1), RC=(0.8, -1, 0), nx=-8, ny=-13, nz=-6)),
    (10.3, p(SEREIN, RT=(1.15, 0.0, -1.15, 1), RC=(0.9, -0.8, 0.1), nx=2, ny=-4)), (10.8, SEREIN), (12.8, p(SEREIN, nx=9, nz=-3)), (14.8, SEREIN),
], boucle=(10.8, 14.8), ondes=[("wx", 0.8, 1.7, 0, 0.9, 2.0), ("wx", 1.2, 2.0, 0, 10.8, 14.8)], reperes=dict(Garde=0.6, Chute=0.9, Regard=2.1, Tranche=2.3, Rengaine=4.95, Clic=6.44, Ouvre=6.75, Petales=8.3, Fin=10.8))
