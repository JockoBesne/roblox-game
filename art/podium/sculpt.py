"""Sculpte les ailes, le cadre et la couronne du podium (Controllers/Podium) : python sculpt.py <dossier de sortie>.

Repère : carte de 14 x 20 studs centrée en 0, face avant vers -Z. Ailes : origine à l'épaule.
Un fichier JSON par maillage : v sommets, n normales, c nuance (0 à 1, multiplie la couleur de la pièce), t triangles.
"""
import json
import math
import os
import sys

import numpy as np

rng = np.linspace


class Mesh:
    def __init__(self):
        self.v, self.n, self.c, self.t = [], [], [], []

    def add(self, v, n, c, t):
        base = len(self.v)
        self.v += [list(p) for p in v]
        self.n += [list(p) for p in n]
        self.c += [float(x) for x in c]
        self.t += [[a + base, b + base, d + base] for a, b, d in t]

    def grid(self, p, shade, closed):
        """p[i][j] : points ; j fermé sur lui-même si closed. Normales lissées, tournées vers l'extérieur."""
        p = np.asarray(p, float)
        h, w = p.shape[:2]
        tris = []
        for i in range(h - 1):
            for j in range(w if closed else w - 1):
                a, b = i * w + j, i * w + (j + 1) % w
                tris += [[a, b, a + w], [b, b + w, a + w]]
        flat = p.reshape(-1, 3)
        tris = np.array(tris)
        a, b, c = flat[tris[:, 0]], flat[tris[:, 1]], flat[tris[:, 2]]
        face = np.cross(b - a, c - a)
        keep = np.linalg.norm(face, axis=1) > 1e-7  # pointes : triangles vides
        tris, face, a = tris[keep], face[keep], a[keep]
        if np.sum(np.einsum("ij,ij->i", a - flat.mean(0), face)) < 0:
            tris, face = tris[:, [0, 2, 1]], -face
        n = np.zeros_like(flat)
        for k in range(3):
            np.add.at(n, tris[:, k], face)
        # Les sommets confondus d'une pointe partagent leur normale.
        for i in (0, h - 1):
            if np.ptp(p[i], axis=0).max() < 1e-6:
                n[i * w : (i + 1) * w] = n[i * w : (i + 1) * w].sum(0)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        s = np.broadcast_to(np.asarray(shade, float), (h, w)).reshape(-1)
        self.add(flat, n, s, tris.tolist())

    def gem(self, center, rx, ry, depth, sides=8):
        """Pierre taillée : facettes nettes (normales par face)."""
        cx, cy, cz = center
        ring = lambda k, z, off=0.0: [
            np.array([cx + rx * k * math.cos(2 * math.pi * (i + off) / sides),
                      cy + ry * k * math.sin(2 * math.pi * (i + off) / sides), cz - z])
            for i in range(sides)
        ]
        outer, table = ring(1, 0), ring(0.55, depth, 0.5)
        top = np.array([cx, cy, cz - depth * 1.12])
        for i in range(sides):
            j = (i + 1) % sides
            h = (i - 1) % sides
            for k, (a, b, c) in enumerate(((outer[i], outer[j], table[i]), (table[h], outer[i], table[i]), (table[i], table[(i + 1) % sides], top))):
                n = np.cross(b - a, c - a)
                order = (a, b, c)
                if n[2] > 0:
                    n, order = -n, (a, c, b)
                n = n / np.linalg.norm(n)
                light = 0.62 + 0.38 * max(0.0, float(n @ np.array([-0.45, 0.7, -0.55])))
                self.add(order, [n] * 3, [light if k < 2 else 1.0] * 3, [[0, 1, 2]])

    def ball(self, center, r, shade=1.0, rows=7, cols=12):
        c = np.array(center, float)
        p = [[c + r * np.array([math.sin(a) * math.cos(b), math.cos(a), math.sin(a) * math.sin(b)])
              for b in rng(0, 2 * math.pi, cols, endpoint=False)] for a in rng(0, math.pi, rows)]
        self.grid(p, shade, True)

    def tube(self, path, radius, flat=0.8, sides=8, shade=1.0, z=0.0):
        """Tige lisse le long d'un tracé plan (x, y) ; radius par point, 0 aux bouts pour une pointe."""
        path = np.asarray(path, float)
        t = np.gradient(path, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        side = np.stack([-t[:, 1], t[:, 0]], 1)
        rows = []
        for q, s, r in zip(path, side, radius):
            rows.append([[q[0] + s[0] * r * math.cos(a), q[1] + s[1] * r * math.cos(a), z - flat * r * math.sin(a)]
                         for a in rng(0, 2 * math.pi, sides, endpoint=False)])
        self.grid(rows, shade, True)

    def feather(self, root, angle, length, half, bend, z, dark=0.55, thick=0.3, rows=11):
        """Plume galbée : tige courbe, dos bombé, arête centrale, bout arrondi, plus sombre à la racine."""
        ts = np.concatenate([rng(0, 0.7, rows - 5), 0.7 + 0.3 * np.sin(rng(0, math.pi / 2, 6))[1:]])
        fine = rng(0, 1, 101)
        a = angle + bend * fine**1.5
        cx = np.concatenate([[0], np.cumsum(np.cos(a[:-1]))]) * length / 100
        cy = np.concatenate([[0], np.cumsum(np.sin(a[:-1]))]) * length / 100
        us = [-1, -0.72, -0.34, 0, 0.34, 0.72, 1, 0]  # le dernier : au dos
        pts, shades = [], []
        for t in ts:
            x, y = root[0] + np.interp(t, fine, cx), root[1] + np.interp(t, fine, cy)
            d = angle + bend * t**1.5
            grow = min(t / 0.6, 1)
            w = half * (0.42 + 0.58 * grow * grow * (3 - 2 * grow))
            if t > 0.7:
                w *= max(0.0, 1 - ((t - 0.7) / 0.3) ** 2) ** 0.55
            nx, ny = -math.sin(d), math.cos(d)
            row, shade = [], []
            for k, u in enumerate(us):
                if k == 7:
                    out = -0.35 * thick
                else:
                    out = thick * (1 - abs(u) ** 2.2) + (0.32 * thick if u == 0 else 0)
                k_end = w / half if t > 0.7 else 1
                # Creux vers l'avant au bout : la plume se redresse.
                row.append([x + nx * w * u, y + ny * w * u, z - out * min(1, k_end * 1.3) - 0.35 * t * t])
                tone = dark + (1 - dark) * min(1, t / 0.75) ** 1.2
                shade.append(tone * (0.8 if abs(u) == 1 else 1.0))
            pts.append(row)
            shades.append(shade)
        self.grid(pts, shades, True)

    def curl(self, start, angle, length, turn, r, z=0.0, power=2.4, flip=1, bead=True, shade=1.0):
        """Volute : part tout droit puis s'enroule, et finit par une perle."""
        s = rng(0, 1, 20)
        a = angle + flip * turn * s**power
        step = length / 19
        x = start[0] + np.concatenate([[0], np.cumsum(np.cos(a[:-1]))]) * step
        y = start[1] + np.concatenate([[0], np.cumsum(np.sin(a[:-1]))]) * step
        rad = r * np.minimum(1, 0.35 + 3 * s) * (1 - 0.62 * s)
        rad[0] = 0
        rad[-1] = 0
        self.tube(np.stack([x, y], 1), rad, z=z, shade=shade)
        if bead:
            self.ball((x[-1], y[-1], z - 0.05), r * 0.72, shade, 6, 8)

    def mirrored(self):
        m = Mesh()
        m.v = [[-x, y, z] for x, y, z in self.v]
        m.n = [[-x, y, z] for x, y, z in self.n]
        m.c, m.t = list(self.c), [[a, c, b] for a, b, c in self.t]
        return m

    def both(self, build):
        """Ajoute build(m) et son reflet."""
        half = Mesh()
        build(half)
        for m in (half, half.mirrored()):
            self.add(m.v, m.n, m.c, m.t)


def spline(points, n, closed=False):
    """Catmull-Rom."""
    p = np.asarray(points, float)
    k = len(p)
    out = []
    spans = k if closed else k - 1
    for u in rng(0, spans, n, endpoint=not closed):
        i = min(int(u), spans - 1)
        f = u - i
        q = [p[(i + d) % k] if closed else p[min(max(i + d, 0), k - 1)] for d in (-1, 0, 1, 2)]
        out.append(0.5 * (2 * q[1] + (q[2] - q[0]) * f + (2 * q[0] - 5 * q[1] + 4 * q[2] - q[3]) * f * f
                          + (3 * q[1] - q[0] - 3 * q[2] + q[3]) * f**3))
    return np.array(out)


def rounded_rect(w, h, r, arc=9, side=4):
    pts, normals = [], []
    for k, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        c = np.array([sx * (w - r), sy * (h - r)])
        for a in rng(k * math.pi / 2, (k + 1) * math.pi / 2, arc):
            d = np.array([math.cos(a), math.sin(a)])
            pts.append(c + r * d)
            normals.append(d)
        # Côté droit jusqu'au coin suivant.
        nx, ny = ((-1, 1), (-1, -1), (1, -1), (1, 1))[k]
        d = normals[-1]
        end = np.array([nx * (w - r), ny * (h - r)]) + r * d
        for f in rng(0, 1, side + 1)[1:-1]:
            pts.append((1 - f) * (c + r * d) + f * end)
            normals.append(d)
    return np.array(pts), np.array(normals)


def rim():
    """Cadre : moulure lisse, volutes, palmettes et sertissages."""
    m = Mesh()
    path, out = rounded_rect(7.45, 10.45, 1.7)
    profile = spline([(-0.72, 0.1), (-0.66, 0.5), (-0.42, 0.62), (-0.2, 0.36), (0.12, 0.34), (0.34, 0.74), (0.68, 0.92),
                      (0.98, 0.62), (1.0, 0.05), (0.7, -0.4), (-0.5, -0.4)], 16, True)
    rows = [[[p[0] + d[0] * a, p[1] + d[1] * a, -b] for a, b in profile] for p, d in zip(path, out)]
    rows.append(rows[0])
    tone = [0.72 if 0.2 < b < 0.45 and -0.3 < a < 0.25 else 1.0 for a, b in profile]
    # Orientation : le barycentre d'un anneau ne dit pas où est l'extérieur, chaque quart est traité à part.
    quarter = (len(rows) - 1) // 4
    for k in range(4):
        m.grid(rows[k * quarter : (k + 1) * quarter + 1], [tone] * (quarter + 1), True)

    # Fronton : palmette derrière la pierre, puis volutes qui coulent jusqu'aux coins.
    def top(h):
        h.curl((0.7, 11.75), math.radians(8), 6.4, math.radians(330), 0.42, -0.35, flip=1)
        h.curl((0.9, 11.6), math.radians(52), 4.6, math.radians(300), 0.34, -0.15, flip=-1)
        h.curl((3.4, 11.7), math.radians(-6), 4.3, math.radians(290), 0.3, -0.45, flip=1)
        h.feather((0.5, 11.9), math.radians(60), 2.9, 0.62, math.radians(-24), 0.15, 0.62, 0.26, 9)
        h.feather((0.8, 11.7), math.radians(33), 2.6, 0.55, math.radians(-26), 0.25, 0.62, 0.24, 9)

    m.both(top)
    m.feather((0, 11.9), math.radians(90), 3.3, 0.72, 0, 0.0, 0.62, 0.3, 9)

    # Bas : la même chose en plus petit, avec une goutte.
    def bottom(h):
        h.curl((0.6, -11.7), math.radians(-6), 5.0, math.radians(320), 0.36, -0.35, flip=-1)
        h.curl((0.6, -11.8), math.radians(-48), 3.3, math.radians(290), 0.27, -0.2, flip=1)
        h.feather((0.4, -11.9), math.radians(-62), 2.1, 0.46, math.radians(22), 0.1, 0.62, 0.22, 8)

    m.both(bottom)
    m.feather((0, -12.0), math.radians(-90), 1.9, 0.5, 0, 0.0, 0.62, 0.26, 9)

    # Coins : trois feuilles en éventail et deux petites volutes qui longent la moulure.
    def corners(h):
        for sy in (1, -1):
            c = (7.35, sy * 10.35)
            for spread, size in ((-38, 1.9), (38, 1.9), (0, 2.6)):
                h.feather(c, sy * math.radians(45 + spread), size, 0.5, 0, 0.1 if spread else 0.0, 0.62, 0.24, 8)
            h.curl((8.35, sy * 9.4), sy * math.radians(-86), 3.6, math.radians(300), 0.27, -0.3, flip=sy)

    m.both(corners)

    # Sertissages.
    for x, y, r in ((0, 11.55, 1.12), (0, -11.5, 0.86), (7.3, 10.3, 0.82), (-7.3, 10.3, 0.82), (7.3, -10.3, 0.82), (-7.3, -10.3, 0.82)):
        p = [[[x + (r + 0.2 * math.cos(b)) * math.cos(a), y + (r + 0.2 * math.cos(b)) * math.sin(a), -0.85 - 0.24 * math.sin(b)]
              for b in rng(0, 2 * math.pi, 6, endpoint=False)] for a in rng(0, 2 * math.pi, 21)]
        for k in range(4):
            m.grid(p[k * 5 : k * 5 + 6], 1.0, True)
    return m


def inlay():
    """Filet violet au fond de la moulure, et fonds des sertissages."""
    m = Mesh()
    path, out = rounded_rect(7.45, 10.45, 1.7)
    ring = [p - d * 0.04 for p, d in zip(path, out)]
    ring.append(ring[0])
    quarter = (len(ring) - 1) // 4
    d = list(out) + [out[0]]
    rows = [[[p[0] + n[0] * 0.19 * math.cos(a), p[1] + n[1] * 0.19 * math.cos(a), -0.34 - 0.17 * math.sin(a)]
             for a in rng(0, 2 * math.pi, 7, endpoint=False)] for p, n in zip(ring, d)]
    for k in range(4):
        m.grid(rows[k * quarter : (k + 1) * quarter + 1], 1.0, True)
    return m


def gems():
    m = Mesh()
    m.gem((0, 11.55, -0.8), 1.08, 1.08, 0.75, 10)
    m.gem((0, -11.5, -0.8), 0.82, 0.82, 0.6, 8)
    for x in (7.3, -7.3):
        for y in (10.3, -10.3):
            m.gem((x, y, -0.8), 0.78, 0.78, 0.55, 8)
    return m


ARM = spline([(-0.6, -1.6), (1.0, 0.8), (3.4, 3.4), (6.3, 5.2), (9.4, 5.7)], 60)


def at(u):
    return ARM[int(round(u * 59))]


def wing(layer):
    """Trois rangées de plumes, de l'arrière (rémiges) vers l'avant (duvet et bras)."""
    m = Mesh()
    count, first, long, half, z = ((11, 0.05, 1.0, 1.45, 0.55), (10, 0.05, 0.6, 1.25, 0.0), (9, 0.06, 0.33, 1.0, -0.5))[layer]
    for i in range(count):
        u = i / (count - 1)
        root = at(first + (0.99 - first) * u)
        angle = math.radians(-66 + 116 * u**0.95)
        size = (5.0 + 7.0 * math.sin(math.pi / 2 * min(1, u / 0.86)) ** 1.3 - (1.3 if u > 0.95 else 0)) * long
        # Les plumes du bout passent derrière.
        m.feather(root, angle, size, half * (0.8 + 0.2 * u), math.radians(20), z + 0.05 * i, (0.7, 0.76, 0.82)[layer])
    if layer == 2:
        s = rng(0, 1, 60)
        r = 0.62 * (1 - 0.6 * s) * np.minimum(1, 0.3 + 6 * s)
        r[0] = r[-1] = 0
        m.tube(ARM[::2], r[::2], z=-0.75)
        m.ball((ARM[-1][0], ARM[-1][1], -0.75), 0.42)
        m.curl(ARM[0] + np.array([0.1, 0.4]), math.radians(-70), 3.4, math.radians(310), 0.5, -0.85, flip=1)
    return m


def crown():
    """Couronne : bandeau bombé, cinq pointes galbées et leurs perles. Origine : son socle."""
    m = Mesh()
    points, around = 7, 84
    rows = []
    for k in range(7):
        f = k / 6
        row = []
        for j in range(around):
            a = 2 * math.pi * j / around
            peak = (0.5 + 0.5 * math.cos(points * a)) ** 1.6
            top = 1.15 + 2.3 * peak
            r = 2.35 + 0.5 * f + 0.35 * f * f
            row.append([r * math.sin(a), 0.4 + (top - 0.4) * f, -r * math.cos(a)])
        rows.append(row)
    inner = [[[x * 0.93, y, z * 0.93] for x, y, z in row] for row in rows]
    m.grid(rows + inner[::-1], [[0.72 + 0.28 * k / 6] * around for k in range(7)] + [[0.5] * around] * 7, True)
    for y, r in ((0.42, 0.34), (1.05, 0.2)):
        ring = [[[(2.42 + r * math.cos(b)) * math.sin(a), y + r * math.sin(b), -(2.42 + r * math.cos(b)) * math.cos(a)]
                 for b in rng(0, 2 * math.pi, 8, endpoint=False)] for a in rng(0, 2 * math.pi, 33)]
        for k in range(4):
            m.grid(ring[k * 8 : k * 8 + 9], 1.0, True)
    for i in range(points):
        a = 2 * math.pi * i / points
        m.ball((3.22 * math.sin(a), 3.75, -3.22 * math.cos(a)), 0.4)
    return m


def nimbus():
    """Soleil derrière une statue : deux anneaux et des rayons en flamme."""
    m = Mesh()
    for radius, r in ((1.5, 0.13), (1.12, 0.07)):
        ring = [[[(radius + r * math.cos(b)) * math.cos(a), (radius + r * math.cos(b)) * math.sin(a), -r * math.sin(b)]
                 for b in rng(0, 2 * math.pi, 7, endpoint=False)] for a in rng(0, 2 * math.pi, 41)]
        for k in range(4):
            m.grid(ring[k * 10 : k * 10 + 11], 1.0, True)
    for i in range(20):
        a = 2 * math.pi * i / 20
        root = (1.62 * math.cos(a), 1.62 * math.sin(a))
        m.feather(root, a, 0.75 if i % 2 else 1.35, 0.14 if i % 2 else 0.19, 0, 0.0, 0.75, 0.07, 7)
    return m


def save(folder, name, mesh):
    v = np.array(mesh.v)
    data = {
        "v": [round(float(x), 3) for x in v.reshape(-1)],
        "n": [round(float(x), 2) for x in np.array(mesh.n).reshape(-1)],
        "c": [round(x, 2) for x in mesh.c],
        "t": [int(i) for tri in mesh.t for i in tri],
    }
    with open(os.path.join(folder, name + ".json"), "w") as f:
        json.dump(data, f, separators=(",", ":"))
    print(name, len(v), "sommets", len(mesh.t), "triangles", v.min(0).round(1), v.max(0).round(1),
          os.path.getsize(os.path.join(folder, name + ".json")) // 1024, "Ko")


if __name__ == "__main__":
    folder = sys.argv[1]
    os.makedirs(folder, exist_ok=True)
    for k in range(3):
        w = wing(k)
        save(folder, f"WingR{k + 1}", w)
        save(folder, f"WingL{k + 1}", w.mirrored())
    save(folder, "Rim", rim())
    save(folder, "Inlay", inlay())
    save(folder, "Gems", gems())
    save(folder, "Crown", crown())
    save(folder, "Nimbus", nimbus())
