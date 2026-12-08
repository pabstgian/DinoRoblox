"""geom.py - CFrame-Mathe (wie Roblox) und Teile -> Flächen.

Roblox-Konventionen:
  - Rechtshändig, Y oben, LookVector = -Z der Rotation.
  - CFrame.Angles(x, y, z) = Rx(x) * Ry(y) * Rz(z).
  - CFrame.lookAt(pos, ziel): -Z zeigt zum Ziel, Welt-Y ist "oben".
  - WedgePart: volle Unterseite, senkrechte Fläche hinten (+Z), Schräge zeigt nach vorne/oben (-Z, +Y).
  - Cylinder: Achse entlang lokal X.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field

IDENT = (1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0)


def v_add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def v_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def v_mul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def v_dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def v_cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def v_len(a):
    return math.sqrt(v_dot(a, a))


def v_unit(a):
    n = v_len(a)
    if n < 1e-12:
        return (0.0, 0.0, 0.0)
    return (a[0] / n, a[1] / n, a[2] / n)


def v_lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


class CF:
    """Roblox-CFrame: Rotation (zeilenweise 3x3) und Position."""

    __slots__ = ("r", "p")

    def __init__(self, r=IDENT, p=(0.0, 0.0, 0.0)):
        self.r = r
        self.p = (float(p[0]), float(p[1]), float(p[2]))

    @staticmethod
    def new(x=0.0, y=0.0, z=0.0) -> "CF":
        return CF(IDENT, (x, y, z))

    def __mul__(self, o: "CF") -> "CF":
        a, b = self.r, o.r
        r = (
            a[0] * b[0] + a[1] * b[3] + a[2] * b[6], a[0] * b[1] + a[1] * b[4] + a[2] * b[7], a[0] * b[2] + a[1] * b[5] + a[2] * b[8],
            a[3] * b[0] + a[4] * b[3] + a[5] * b[6], a[3] * b[1] + a[4] * b[4] + a[5] * b[7], a[3] * b[2] + a[4] * b[5] + a[5] * b[8],
            a[6] * b[0] + a[7] * b[3] + a[8] * b[6], a[6] * b[1] + a[7] * b[4] + a[8] * b[7], a[6] * b[2] + a[7] * b[5] + a[8] * b[8],
        )
        return CF(r, self.point(o.p))

    def point(self, v):
        r = self.r
        return (
            r[0] * v[0] + r[1] * v[1] + r[2] * v[2] + self.p[0],
            r[3] * v[0] + r[4] * v[1] + r[5] * v[2] + self.p[1],
            r[6] * v[0] + r[7] * v[1] + r[8] * v[2] + self.p[2],
        )

    def vector(self, v):
        r = self.r
        return (
            r[0] * v[0] + r[1] * v[1] + r[2] * v[2],
            r[3] * v[0] + r[4] * v[1] + r[5] * v[2],
            r[6] * v[0] + r[7] * v[1] + r[8] * v[2],
        )

    def inverse(self) -> "CF":
        r = self.r
        rt = (r[0], r[3], r[6], r[1], r[4], r[7], r[2], r[5], r[8])
        p = self.p
        ip = (
            -(rt[0] * p[0] + rt[1] * p[1] + rt[2] * p[2]),
            -(rt[3] * p[0] + rt[4] * p[1] + rt[5] * p[2]),
            -(rt[6] * p[0] + rt[7] * p[1] + rt[8] * p[2]),
        )
        return CF(rt, ip)

    @property
    def look(self):
        r = self.r
        return (-r[2], -r[5], -r[8])

    @property
    def right(self):
        r = self.r
        return (r[0], r[3], r[6])

    @property
    def up(self):
        r = self.r
        return (r[1], r[4], r[7])

    @staticmethod
    def angles(rx: float, ry: float, rz: float) -> "CF":
        cx, sx = math.cos(rx), math.sin(rx)
        cy, sy = math.cos(ry), math.sin(ry)
        cz, sz = math.cos(rz), math.sin(rz)
        rxm = CF((1, 0, 0, 0, cx, -sx, 0, sx, cx))
        rym = CF((cy, 0, sy, 0, 1, 0, -sy, 0, cy))
        rzm = CF((cz, -sz, 0, sz, cz, 0, 0, 0, 1))
        return rxm * rym * rzm

    @staticmethod
    def angles_deg(rx: float, ry: float, rz: float) -> "CF":
        return CF.angles(math.radians(rx), math.radians(ry), math.radians(rz))

    @staticmethod
    def look_at(pos, target, up=(0.0, 1.0, 0.0)) -> "CF":
        f = v_unit(v_sub(target, pos))
        r = v_cross(f, up)
        if v_len(r) < 1e-9:
            r = v_cross(f, (0.0, 0.0, 1.0))
        r = v_unit(r)
        u = v_cross(r, f)
        z = (-f[0], -f[1], -f[2])
        return CF((r[0], u[0], z[0], r[1], u[1], z[1], r[2], u[2], z[2]), pos)

    @staticmethod
    def from_quat(x, y, z, qx, qy, qz, qw) -> "CF":
        n = math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw) or 1.0
        qx, qy, qz, qw = qx / n, qy / n, qz / n, qw / n
        r = (
            1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy - qz * qw), 2 * (qx * qz + qy * qw),
            2 * (qx * qy + qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz - qx * qw),
            2 * (qx * qz - qy * qw), 2 * (qy * qz + qx * qw), 1 - 2 * (qx * qx + qy * qy),
        )
        return CF(r, (x, y, z))


def lerp_color(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


@dataclass
class Part:
    """Ein Teil wie in Roblox (Masse in Studs, Farbe 0..255)."""

    name: str
    cf: CF
    size: tuple
    color: tuple
    material: str = "SmoothPlastic"
    transparency: float = 0.0
    reflectance: float = 0.0
    shape: str = "Block"  # Block, Wedge, Cylinder, Pyramid
    shadow: bool = True
    group: str = ""  # Zone / Bereich (für Filter und Beschriftung)
    sign: dict | None = None  # SurfaceGui auf der Vorderseite (-Z): {"kind": "sign"/"board", ...}
    note: str = ""  # Hinweis, falls Platzhalter/Annäherung
    local_only: bool = False  # nur auf dem Client (z. B. Portal-Schleier)
    extra: dict = field(default_factory=dict)


@dataclass
class Label:
    """BillboardGui (schwebender Name) oder Kartenbeschriftung."""

    pos: tuple
    title: str
    subtitle: str | None
    color: tuple
    max_distance: float = 160.0
    size_px: tuple = (260, 64)
    kind: str = "zone"  # zone, lock, nameplate
    group: str = ""
    studs: tuple | None = None  # Grösse in Studs (BillboardGui mit Scale-Grösse)
    extra: dict = field(default_factory=dict)


# ---------------------------------------------------------------------------
# Teile -> Flächen (lokale Polygone)
# ---------------------------------------------------------------------------

def _box_faces(sx, sy, sz):
    x, y, z = sx / 2, sy / 2, sz / 2
    return [
        ("Right", (1, 0, 0), [(x, -y, -z), (x, y, -z), (x, y, z), (x, -y, z)]),
        ("Left", (-1, 0, 0), [(-x, -y, z), (-x, y, z), (-x, y, -z), (-x, -y, -z)]),
        ("Top", (0, 1, 0), [(-x, y, -z), (-x, y, z), (x, y, z), (x, y, -z)]),
        ("Bottom", (0, -1, 0), [(-x, -y, z), (-x, -y, -z), (x, -y, -z), (x, -y, z)]),
        ("Back", (0, 0, 1), [(x, -y, z), (x, y, z), (-x, y, z), (-x, -y, z)]),
        ("Front", (0, 0, -1), [(-x, -y, -z), (-x, y, -z), (x, y, -z), (x, -y, -z)]),
    ]


def _wedge_faces(sx, sy, sz):
    x, y, z = sx / 2, sy / 2, sz / 2
    n = v_unit((0.0, sz, -sy))
    return [
        ("Bottom", (0, -1, 0), [(-x, -y, z), (-x, -y, -z), (x, -y, -z), (x, -y, z)]),
        ("Back", (0, 0, 1), [(x, -y, z), (x, y, z), (-x, y, z), (-x, -y, z)]),
        ("Front", n, [(-x, -y, -z), (-x, y, z), (x, y, z), (x, -y, -z)]),
        ("Right", (1, 0, 0), [(x, -y, -z), (x, y, z), (x, -y, z)]),
        ("Left", (-1, 0, 0), [(-x, -y, z), (-x, y, z), (-x, -y, -z)]),
    ]


def _pyramid_faces(sx, sy, sz):
    # Annäherung: Pyramide mit Spitze mittig über der Grundfläche (Absicht von tools/modelgen).
    x, y, z = sx / 2, sy / 2, sz / 2
    apex = (0.0, y, 0.0)
    base = [(-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z)]
    faces = [("Bottom", (0, -1, 0), [base[3], base[2], base[1], base[0]])]
    centroid = (0.0, -y / 2, 0.0)
    for i in range(4):
        a, b = base[i], base[(i + 1) % 4]
        nrm = v_unit(v_cross(v_sub(b, a), v_sub(apex, a)))
        mid = ((a[0] + b[0] + apex[0]) / 3, (a[1] + b[1] + apex[1]) / 3, (a[2] + b[2] + apex[2]) / 3)
        if v_dot(nrm, v_sub(mid, centroid)) < 0:
            nrm = v_mul(nrm, -1)
        faces.append(("Side", nrm, [a, apex, b]))
    return faces


def _cylinder_faces(sx, sy, sz, segs=16):
    r = min(sy, sz) / 2
    x = sx / 2
    ring = [(math.cos(2 * math.pi * i / segs) * r, math.sin(2 * math.pi * i / segs) * r) for i in range(segs)]
    faces = [
        ("Right", (1, 0, 0), [(x, a, b) for a, b in ring]),
        ("Left", (-1, 0, 0), [(-x, a, b) for a, b in reversed(ring)]),
    ]
    for i in range(segs):
        a0, b0 = ring[i]
        a1, b1 = ring[(i + 1) % segs]
        am, bm = (a0 + a1) / 2, (b0 + b1) / 2
        faces.append(("Side", v_unit((0.0, am, bm)), [(-x, a0, b0), (-x, a1, b1), (x, a1, b1), (x, a0, b0)]))
    return faces


def part_faces(part: Part):
    """Liste (Flächenname, Welt-Normale, [Welt-Punkte])."""
    sx, sy, sz = part.size
    if part.shape == "Wedge":
        local = _wedge_faces(sx, sy, sz)
    elif part.shape == "Cylinder":
        local = _cylinder_faces(sx, sy, sz)
    elif part.shape == "Pyramid":
        local = _pyramid_faces(sx, sy, sz)
    else:
        local = _box_faces(sx, sy, sz)
    out = []
    cf = part.cf
    for name, n, pts in local:
        out.append((name, cf.vector(n), [cf.point(p) for p in pts]))
    return out


def part_corners(part: Part):
    sx, sy, sz = part.size
    x, y, z = sx / 2, sy / 2, sz / 2
    return [part.cf.point((a, b, c)) for a in (-x, x) for b in (-y, y) for c in (-z, z)]


# ---------------------------------------------------------------------------
# Angehängt (Stufe B, LOBBY): Kugel/Ellipsoid ("Ball"). In Roblox ist ein Ball rund; gestreckte Eier sind ein
# Block mit SpecialMesh "Sphere" (füllt die Teil-Grösse). Hier beides als Ellipsoid in der Teil-Grösse.
# Andere Formen gehen unverändert an den bisherigen part_faces.
# ---------------------------------------------------------------------------

def _ball_faces(sx, sy, sz, segs=12, rings=7):
    a, b, c = sx / 2, sy / 2, sz / 2
    pts = []
    for i in range(rings + 1):
        th = math.pi * i / rings
        row = []
        for j in range(segs):
            ph = 2 * math.pi * j / segs
            row.append((a * math.sin(th) * math.cos(ph), b * math.cos(th), c * math.sin(th) * math.sin(ph)))
        pts.append(row)
    faces = []
    for i in range(rings):
        for j in range(segs):
            j2 = (j + 1) % segs
            p00, p01 = pts[i][j], pts[i][j2]
            p10, p11 = pts[i + 1][j], pts[i + 1][j2]
            if i == 0:
                poly = [p00, p11, p10]
            elif i == rings - 1:
                poly = [p00, p01, p10]
            else:
                poly = [p00, p01, p11, p10]
            m = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly), sum(p[2] for p in poly) / len(poly))
            n = v_unit((m[0] / (a * a or 1), m[1] / (b * b or 1), m[2] / (c * c or 1)))
            # Reihenfolge so, dass die Normale nach aussen zeigt (wie die anderen Formen).
            e1 = v_sub(poly[1], poly[0])
            e2 = v_sub(poly[2], poly[0])
            if v_dot(v_cross(e1, e2), n) < 0:
                poly = list(reversed(poly))
            faces.append(("Side", n, poly))
    return faces


_part_faces_before_ball = part_faces


def part_faces(part: Part):  # noqa: F811 - bewusst erweitert (nur "Ball")
    if part.shape == "Ball":
        sx, sy, sz = part.size
        out = []
        cf = part.cf
        segs = 12 if max(sx, sy, sz) > 3 else 8
        for name, n, pts in _ball_faces(sx, sy, sz, segs=segs, rings=7 if segs == 12 else 5):
            out.append((name, cf.vector(n), [cf.point(p) for p in pts]))
        return out
    return _part_faces_before_ball(part)
