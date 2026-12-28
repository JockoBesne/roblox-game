"""PierreMeduse1 (1024) : le sol changé en pierre autour du joueur, dalles fendues qui se détachent, lueur émeraude dans les fentes.
Usage : <python de Blender> meduse_pierre.py dossier, puis python meduse.py dossier   (monte l'image)"""
import sys
import numpy as np

def main(dossier):
    R, n = np.random.default_rng(7), 1024
    y, x = np.mgrid[0:n, 0:n] / (n / 2) - 1 + 1 / n
    def bruit(f, graine):  # bruit de valeur, lissé
        q = np.random.default_rng(graine).random((f + 2, f + 2))
        u, v = (x + 1) / 2 * f, (y + 1) / 2 * f
        i, j = u.astype(int), v.astype(int)
        a, b = u - i, v - j
        a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
        return (q[j, i] * (1 - a) + q[j, i + 1] * a) * (1 - b) + (q[j + 1, i] * (1 - a) + q[j + 1, i + 1] * a) * b
    fin = sum(bruit(8 * 2 ** k, k) * .5 ** k for k in range(6)) / 1.97
    X, Y = x + .05 * (bruit(9, 20) - .5) + .02 * (bruit(40, 21) - .5), y + .05 * (bruit(9, 22) - .5) + .02 * (bruit(40, 23) - .5)
    r, a = np.sqrt(R.random(170)) * 1.0, R.random(170) * 2 * np.pi
    px, py = r * np.cos(a), r * np.sin(a)
    for _ in range(6):  # écarte les graines trop proches : pas de miettes au milieu
        ex, ey = px[:, None] - px, py[:, None] - py
        l = np.hypot(ex, ey) + np.eye(170)
        f = np.clip(.115 - l, 0, 1) / l * .5
        px, py = px + (ex * f).sum(1), py + (ey * f).sum(1)
    r = np.hypot(px, py)
    D = np.sqrt((X[..., None] - px) ** 2 + (Y[..., None] - py) ** 2)
    o = np.argpartition(D, 1, axis=-1)[..., :2]
    d = np.take_along_axis(D, o, -1)
    i = np.where(d[..., 0] <= d[..., 1], o[..., 0], o[..., 1])
    ecart = np.abs(d[..., 1] - d[..., 0])
    # une dalle tient d'autant moins qu'elle est loin ; celles du bord sont plus petites et plus écartées
    tient = (r + .16 * R.standard_normal(170) < .80) & (r < .88)
    marge = .007 + .022 * np.clip((r - .5) / .4, 0, 1) + .005 * R.random(170)
    dalle = np.clip((ecart - marge[i]) / .012, 0, 1) * tient[i]
    biseau = np.clip((ecart - marge[i]) / .035, 0, 1)
    gy, gx = np.gradient(biseau * 14 + fin * 9)
    lum = np.clip(.60 + .34 * (gx * -.7 + gy * -.7) * 3 + .20 * (R.random(170)[i] - .5) + .55 * (fin - .5), .10, 1.15)
    pierre = lum[..., None] * np.array((150, 150, 134.))
    rr = np.hypot(x, y)
    fente = np.exp(-(ecart / .007) ** 2) * np.clip((.84 - rr) / .22, 0, 1) * (tient[o[..., 0]] & tient[o[..., 1]])
    creux = np.clip((.030 - ecart) / .012, 0, 1) * (tient[o[..., 0]] | tient[o[..., 1]]) * .85  # ombre au fond des fentes
    lueur = np.clip(fente * (.25 + 1.1 * bruit(6, 30)), 0, 1)
    al = np.maximum(dalle, np.maximum(creux, lueur))
    fond = np.array((6, 22, 14.)) + lueur[..., None] * np.array((34, 210, 112.))
    rgb = pierre * dalle[..., None] + fond * (1 - dalle[..., None])
    al *= np.clip((.97 - rr) / .04, 0, 1)
    im = np.dstack([np.clip(rgb, 0, 255), al * 255]).round().astype(np.uint8)
    assert max(im[:3, :, 3].max(), im[-3:, :, 3].max(), im[:, :3, 3].max(), im[:, -3:, 3].max()) == 0, "touche le bord"
    im.tofile(f"{dossier}/pierre.raw")

main(sys.argv[1])
