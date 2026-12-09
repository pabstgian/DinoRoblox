"""detail_land.py - Python-Nachbau der Landschaft (Regions/Backdrop + Regions/LandDetail/*, Stufe B, LAND).

Quelle: Config/MapLook/Land.luau (Werte) und Config/Map.luau (Masse, Berg-Ring, Themes). Gleiche Rechnung wie
LandDetail/Plan.luau: Zufall Park-Miller (16807 mod 2^31-1), gleiche Reihenfolge der Ziehungen, gleiche Prüfungen.

Terrain gibt es in Python nicht. Es wird als Flächen-Netz gezeichnet (Teil mit shape "Mesh", render.py):
  Grundschicht   Zeilen wie FillBlock (Höhe 4), ohne Platz, Tribüne, Nische und Arena
  Hügel          Kuppe einer Kugel (FillBall), Flecken/Wege/Teiche als flache Flächen knapp über dem Boden
  Berg-Füsse     Keile (FillWedge = Form eines WedgePart), Felsen gedrehte Blöcke (FillBlock)
Terrain-Teile zählen nicht ins Teile-Budget. Licht und Stimmung: ein unsichtbares Teil "_Look" (extra.look) als
erstes Teil der Szene; render.py liest daraus Sonne, Himmel, Dunst, Wolken und Farbkorrektur.

Aufruf für Zählung und Prüfung:  python -I -B tools/mapview/detail_land.py
"""
from __future__ import annotations

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import mapcfg  # noqa: E402
from geom import CF, Part  # noqa: E402

LAND_PATH = os.path.join(mapcfg.CFG, "MapLook", "Land.luau")
_LAND = None
M31 = 2147483647
NEON = "Neon"


def land_cfg():
    global _LAND
    if _LAND is None:
        _LAND = mapcfg.load_fields(LAND_PATH, "Land")
    return _LAND


# ---------------------------------------------------------------------------
# Zufall (gleich in LandDetail/Plan.luau)
# ---------------------------------------------------------------------------

class Rng:
    def __init__(self, seed):
        self.s = int(seed) % M31
        if self.s <= 0:
            self.s += M31 - 1

    def next(self):
        self.s = (self.s * 16807) % M31
        return self.s / M31

    def range(self, a, b):
        return a + (b - a) * self.next()

    def int(self, a, b):
        return a + min(b - a, int(math.floor(self.next() * (b - a + 1))))


def lerp(a, b, t):
    return a + (b - a) * t


def lerp3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


# ---------------------------------------------------------------------------
# Flächen-Geometrie (konvexe Vielecke als Listen von (x, z))
# ---------------------------------------------------------------------------

def rect_poly(r):
    return [(r["xMin"], r["zMin"]), (r["xMax"], r["zMin"]), (r["xMax"], r["zMax"]), (r["xMin"], r["zMax"])]


def poly_offset(pts, d):
    """Konvexes Vieleck um d nach aussen schieben (Gehrung an den Ecken)."""
    if abs(d) < 1e-9:
        return list(pts)
    n = len(pts)
    cx = sum(p[0] for p in pts) / n
    cz = sum(p[1] for p in pts) / n
    lines = []
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        dx, dz = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dz)
        ux, uz = dx / ln, dz / ln
        nx, nz = -uz, ux
        mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        if (mx - cx) * nx + (mz - cz) * nz < 0:
            nx, nz = -nx, -nz
        lines.append((a[0] + nx * d, a[1] + nz * d, ux, uz))
    out = []
    for i in range(n):
        px, pz, ux, uz = lines[i - 1]
        qx, qz, vx, vz = lines[i]
        det = -ux * vz + vx * uz
        if abs(det) < 1e-9:
            out.append((qx, qz))
            continue
        t = ((qx - px) * (-vz) + vx * (qz - pz)) / det
        out.append((px + ux * t, pz + uz * t))
    return out


def poly_x_range(pts, z0, z1):
    """x-Bereich eines konvexen Vielecks im Streifen z0..z1 (Ränder, Mitte und Ecken im Streifen)."""
    xs = []
    n = len(pts)
    for z in (z0, (z0 + z1) / 2, z1):
        for i in range(n):
            a, b = pts[i], pts[(i + 1) % n]
            if a[1] == b[1]:
                continue
            if (a[1] - z) * (b[1] - z) <= 0:
                xs.append(a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]))
    for p in pts:
        if z0 <= p[1] <= z1:
            xs.append(p[0])
    if not xs:
        return None
    return min(xs), max(xs)


def point_in_poly(pts, x, z):
    sign = 0
    n = len(pts)
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        c = (b[0] - a[0]) * (z - a[1]) - (b[1] - a[1]) * (x - a[0])
        if abs(c) < 1e-9:
            continue
        s = 1 if c > 0 else -1
        if sign == 0:
            sign = s
        elif s != sign:
            return False
    return True


def seg_dist(ax, az, bx, bz, x, z):
    dx, dz = bx - ax, bz - az
    ll = dx * dx + dz * dz
    t = 0.0 if ll <= 1e-12 else max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / ll))
    return math.hypot(x - (ax + dx * t), z - (az + dz * t))


def poly_dist(pts, x, z):
    if point_in_poly(pts, x, z):
        return 0.0
    n = len(pts)
    return min(seg_dist(pts[i][0], pts[i][1], pts[(i + 1) % n][0], pts[(i + 1) % n][1], x, z) for i in range(n))


def subtract(intervals, cut):
    out = []
    c0, c1 = cut
    for a, b in intervals:
        if c1 <= a or c0 >= b:
            out.append((a, b))
            continue
        if c0 > a:
            out.append((a, c0))
        if c1 < b:
            out.append((c1, b))
    return out


# ---------------------------------------------------------------------------
# Plan (Port von LandDetail/Plan.luau)
# ---------------------------------------------------------------------------

SQ3H = math.sqrt(3) / 2  # Höhe der oberen Ecke über dem Würfel-Mittelpunkt (Anteil der Kante)
CORNER_UP = CF.angles(math.radians(-35.2644), 0, 0) * CF.angles(0, 0, math.radians(45))


class Plan:
    """Alle Lagen der Landschaft eines Zeitalters (lokal). Gleich für alle Kopien bis auf Materialien und Arten."""

    def __init__(self, mp: dict, L: dict, land: dict, age_id: str, massif=None):
        self.mp, self.L, self.land, self.age_id = mp, L, land, age_id
        # Design B: Bergmassiv hinter der Eier-Tribüne (massif.py). Bäume, Felsen, Büsche und Hügel bleiben draussen.
        self.massif = massif
        bd = mp["backdrop"]
        self.gy = bd["groundY"]
        mc = bd["mountains"]
        self.cx, self.cz = mc["center"]
        self.rx, self.rz = mc["radiusX"], mc["radiusZ"]
        self.mlist = sorted(mc["list"], key=lambda m: m[0])
        te = land["terrain"]
        lob = L["lobby"]
        outline = [(p["x"], p["z"]) for p in lob["outline"]]
        # Eier-Tribüne (09.12.2026): Grundfläche = konvexer Umriss (tribuneOutline), nicht das Rechteck drumherum
        tribune = [(p["x"], p["z"]) for p in lob["tribuneOutline"]]
        self.lobby_polys = [outline, tribune, rect_poly(lob["nook"])]
        self.arena_poly = [(p["x"], p["z"]) for p in L["arena"]["polygon"]]
        self.play_polys = self.lobby_polys + [rect_poly(L["arena"]["outer"])]
        lm = te["lobbyMargin"]
        self.cut_polys = [poly_offset(p, lm) for p in self.lobby_polys] + [poly_offset(self.arena_poly, te["arenaMargin"])]
        self.paths = te["paths"]
        self.path_lines = [[(p[0], p[1]) for p in line] for line in te["paths"]["lines"]]
        # Teiche: gemeinsame Liste plus die des Zeitalters (terrain.ages[...].ponds)
        self.age_te = te["ages"].get(age_id) or {}
        self.ponds = te["ponds"]
        if self.age_te.get("ponds"):
            self.ponds = {"list": list(te["ponds"]["list"]) + list(self.age_te["ponds"]),
                          "shoreWidth": te["ponds"]["shoreWidth"], "depth": te["ponds"]["depth"]}
        self.hills = []
        self.ramps = []
        self.issues = []
        self._make_hills()
        self._make_mountains()
        self._make_ramps()
        self.rows = self._make_rows()
        self.rocks = self._make_rocks()
        self.trees = self._make_trees()
        self.bushes = self._make_bushes()

    # -- Design B: Punkt im Bergmassiv (Fels höher als der Boden)?
    def in_massif(self, x, z, margin=1.0):
        if self.massif is None:
            return False
        h, free = self.massif.height(x, z)
        return (not free) and h > self.gy + margin

    # -- Abstände
    def play_dist(self, x, z):
        return min(poly_dist(p, x, z) for p in self.play_polys)

    def lobby_dist(self, x, z):
        return min(poly_dist(p, x, z) for p in self.lobby_polys)

    def path_dist(self, x, z):
        best = 1e9
        for line in self.path_lines:
            for i in range(len(line) - 1):
                best = min(best, seg_dist(line[i][0], line[i][1], line[i + 1][0], line[i + 1][1], x, z))
        return best

    def pond_dist(self, x, z):
        """Abstand zum Ufer-Rand (negativ = im Teich mit Ufer)."""
        best = 1e9
        sw = self.ponds["shoreWidth"]
        for p in self.ponds["list"]:
            best = min(best, math.hypot(x - p[0], z - p[1]) - p[2] - sw)
        return best

    # -- Berg-Ring
    def mountain_factor(self, ang):
        lst = self.mlist
        n = len(lst)
        a = ang % 360.0
        for i in range(n):
            a0, f0 = lst[i][0], lst[i][1]
            a1, f1 = lst[(i + 1) % n][0], lst[(i + 1) % n][1]
            if a1 <= a0:
                a1 += 360.0
            aa = a if a >= a0 else a + 360.0
            if a0 <= aa < a1:
                return lerp(f0, f1, (aa - a0) / (a1 - a0))
        return lst[0][1]

    def ring_point(self, ang, r):
        k = self.mountain_factor(ang)
        a = math.radians(ang)
        return self.cx + math.sin(a) * self.rx * k * r, self.cz - math.cos(a) * self.rz * k * r

    def r_rel(self, x, z):
        u = (x - self.cx) / self.rx
        v = -(z - self.cz) / self.rz
        ang = math.degrees(math.atan2(u, v)) % 360.0
        return math.hypot(u, v) / self.mountain_factor(ang)

    # -- Oberfläche (Hügel und Rampen)
    def surface(self, x, z):
        y, role = self.gy, "ground"
        for h in self.hills:
            d = math.hypot(x - h["x"], z - h["z"])
            if d < h["R"]:
                yy = h["cy"] + math.sqrt(h["R"] ** 2 - d * d)
                if yy > y:
                    y, role = yy, "ground"
        for r in self.ramps:
            yy = wedge_top(r, x, z)
            if yy is not None and yy > y:
                y, role = yy, r["role"]
        return y, role

    # -- Bau-Schritte
    def _make_hills(self):
        te = self.land["terrain"]
        clear = te["clear"]
        width = self.paths["width"]
        for i, h in enumerate(te["hills"]):
            x, z, f, ht = h
            R = (f * f + ht * ht) / (2 * ht)
            if self.in_massif(x, z):
                continue  # Design B: im Bergmassiv (Terrain) entfällt der Hügel
            if self.play_dist(x, z) < f + clear:
                self.issues.append(f"Hügel {i + 1} zu nah an Platz/Arena")
                continue
            if self.path_dist(x, z) < f + width / 2:
                self.issues.append(f"Hügel {i + 1} liegt auf einem Weg")
            if self.pond_dist(x, z) < f:
                self.issues.append(f"Hügel {i + 1} liegt auf einem Teich")
            self.hills.append({"x": x, "z": z, "f": f, "h": ht, "R": R, "cy": self.gy - R + ht})

    def _make_mountains(self):
        mo = self.land["mountains"]
        sc = mo["scale"]
        rad = sc.get("radius", 1.0)
        self.front = []
        rr = (self.land.get("massif") or {}).get("replaceRing") if self.massif is not None else None
        for i, m in enumerate(self.L["mountains"]):
            if rr is not None:
                a = (-m["yaw"]) % 360.0
                if (rr[0] <= a or a <= rr[1]) if rr[0] > rr[1] else (rr[0] <= a <= rr[1]):
                    continue  # Design B: das Massiv ersetzt diesen Berg des vorderen Rings
            self.front.append({"x": self.cx + (m["x"] - self.cx) * rad, "z": self.cz + (m["z"] - self.cz) * rad,
                               "h": m["height"] * sc["height"], "w": m["width"], "ang": -m["yaw"], "i": i})
        self.back = []
        for i, b in enumerate(mo["back"]["list"]):
            a = math.radians(b[0])
            self.back.append({"x": self.cx + math.sin(a) * self.rx * b[1], "z": self.cz - math.cos(a) * self.rz * b[1],
                              "h": b[2], "w": b[3], "ang": b[0], "i": i})
        # Nahe Vulkane (nur Kreide, mountains.ages.Kreide.near): Winkel wie im Ring, von der Mitte aus gemessen
        near_spec = ((mo.get("ages") or {}).get(self.age_id) or {}).get("near")
        self.near = []
        if near_spec:
            for i, v in enumerate(near_spec["list"]):
                ang = math.degrees(math.atan2(v[0] - self.cx, -(v[1] - self.cz))) % 360.0
                self.near.append({"x": v[0], "z": v[1], "h": v[2], "w": v[3], "ang": ang, "i": i})
        rings = [("front", self.front, mo["peaks"]), ("back", self.back, mo["back"]["peaks"])]
        if near_spec:
            rings.append(("near", self.near, near_spec["peaks"]))
        # Gipfel (Würfel auf der Ecke): Lage, Höhe, Drehung, Neigung, Schnee, Farb-Streuung, Kante und Rahmen
        self.peaks = []
        for ring, lst, specs in rings:
            for m in lst:
                a = math.radians(m["ang"])
                tx, tz = math.cos(a), math.sin(a)
                rx, rz = math.sin(a), -math.cos(a)
                i = m["i"] + {"front": 0, "back": 100}.get(ring, 200)
                for j, p in enumerate(specs):
                    pk = {
                        "ring": ring, "mi": m["i"], "j": j, "h": m["h"] * p[2], "snow": p[3],
                        "x": m["x"] + tx * p[0] * m["w"] + rx * p[1] * m["w"],
                        "z": m["z"] + tz * p[0] * m["w"] + rz * p[1] * m["w"],
                        "yaw": -m["ang"] + mo["facing"] + ((((i * 37 + j * 53) % 61) - 30) / 30) * mo["yawJitter"],
                        "tx": (((i * 13 + j * 7) % 7) - 3) / 3 * mo["tilt"],
                        "tz": (((i * 5 + j * 11) % 7) - 3) / 3 * mo["tilt"],
                        "shade": mo["shade"] * ((((i * 7 + j * 3) % 5) - 2) / 2),
                    }
                    pk["a"] = pk["h"] / (SQ3H - mo["sink"])
                    pk["cf"] = (CF.new(pk["x"], self.gy - mo["sink"] * pk["a"], pk["z"]) * CF.angles(0, math.radians(pk["yaw"]), 0)
                                * CF.angles(math.radians(pk["tx"]), 0, math.radians(pk["tz"])) * CORNER_UP)
                    pk["inv"] = pk["cf"].inverse()
                    self.peaks.append(pk)

    def in_mountain(self, x, z, y=None, margin=0.0):
        """Punkt (Boden-Höhe, falls y fehlt) im Gipfel-Würfel (plus margin)?"""
        y = self.gy + 1 if y is None else y
        for pk in self.peaks:
            if abs(x - pk["x"]) > pk["a"] * 1.5 or abs(z - pk["z"]) > pk["a"] * 1.5:
                continue
            lx, ly, lz = pk["inv"].point((x, y, z))
            h = pk["a"] / 2 + margin
            if abs(lx) <= h and abs(ly) <= h and abs(lz) <= h:
                return True
        return False

    def _make_ramps(self):
        rp = self.land["terrain"]["ramps"]
        for m in self.front:
            ux, uz = self.cx - m["x"], self.cz - m["z"]
            ln = math.hypot(ux, uz) or 1.0
            ux, uz = ux / ln, uz / ln
            yaw = math.atan2(-ux, -uz)
            for role, spec in (("ground", rp["meadow"]), ("ramp", rp["rock"])):
                length = m["w"] * spec["length"]
                height = m["h"] * spec["height"]
                sy = height + 4
                self.ramps.append({"role": role, "cx": m["x"] + ux * length / 2, "cz": m["z"] + uz * length / 2,
                                   "cy": self.gy - 4 + sy / 2, "sx": m["w"] * spec["width"], "sy": sy, "sz": length, "yaw": yaw})

    def row_range(self, z, f, x_min, x_max):
        """x-Bereich der Zeile z mit Berg-Ring-Anteil <= f (Halbierung nach links und rechts)."""
        if self.r_rel(self.cx, z) > f:
            return None
        out = []
        for edge_x in (x_min, x_max):
            if self.r_rel(edge_x, z) <= f:
                out.append(edge_x)
                continue
            a, b = self.cx, edge_x
            for _ in range(24):
                m = (a + b) / 2
                if self.r_rel(m, z) <= f:
                    a = m
                else:
                    b = m
            out.append(a)
        return out[0], out[1]

    def _make_rows(self):
        te = self.land["terrain"]
        ge = self.mp["backdrop"]["groundExtent"]
        step = te["rowStep"]
        f = te["outerFactor"]
        rows = []
        z = ge[2]
        while z < ge[3] - 1e-6:
            z1 = min(z + step, ge[3])
            zm = (z + z1) / 2
            rg0 = self.row_range(zm, f, ge[0], ge[1])
            if rg0:
                iv = [rg0]
                for p in self.cut_polys:
                    rg = poly_x_range(p, z, z1)
                    if rg:
                        iv = subtract(iv, rg)
                for a, b in iv:
                    if b - a > 0.5:
                        rows.append((a, b, z, z1))
            z = z1
        return rows

    def _make_rocks(self):
        rk = self.land["terrain"]["rocks"]
        clear = self.land["terrain"]["clear"]
        width = self.paths["width"]
        rng = Rng(rk["seed"])
        out = []
        groups = self.age_te.get("rockGroups") or {}
        for key in ("meadow", "foot"):
            spec = rk[key]
            smax = spec["size"][1]
            for _ in range(int(groups.get(key) or spec["groups"])):
                found = None
                for _t in range(12):
                    ang = rng.next() * 360
                    rr = rng.range(spec["from"], spec["to"])
                    x, z = self.ring_point(ang, rr)
                    if found is None and self.play_dist(x, z) >= clear + smax and \
                            self.path_dist(x, z) >= rk["pathClear"] + width / 2 + smax / 2 and self.pond_dist(x, z) >= smax:
                        found = (x, z)
                n = rng.int(spec["stones"][0], spec["stones"][1])
                for _s in range(n):
                    size = rng.range(spec["size"][0], spec["size"][1])
                    ox = (rng.next() - 0.5) * size * 1.4
                    oz = (rng.next() - 0.5) * size * 1.4
                    yaw = rng.next() * 360
                    tx = (rng.next() - 0.5) * 30
                    tz = (rng.next() - 0.5) * 30
                    sy = size * (0.5 + 0.35 * rng.next())
                    sz = size * (0.65 + 0.3 * rng.next())
                    if found and self.in_massif(found[0] + ox, found[1] + oz, -2.0):
                        continue
                    if found:
                        x, z = found[0] + ox, found[1] + oz
                        y, _ = self.surface(x, z)
                        out.append({"x": x, "y": y + sy * 0.18, "z": z, "sx": size, "sy": sy, "sz": sz, "yaw": yaw, "tx": tx,
                                    "tz": tz, "kind": key})
        return out

    def _make_trees(self):
        fo = self.land["forest"]
        ge = self.mp["backdrop"]["groundExtent"]
        rng = Rng(fo["seed"])
        cell = fo["cell"]
        gr = fo["grove"]
        cmax = int(gr["count"][1])
        nx = int(math.floor((ge[1] - ge[0]) / cell))
        nz = int(math.floor((ge[3] - ge[2]) / cell))
        kinds = fo["ages"].get(self.age_id) or fo["ages"]["Jura"]
        out = []
        for iz in range(nz):
            for ix in range(nx):
                # Feste Zahl Ziehungen je Zelle (gleiche Folge in Luau): 6 + 4 je möglichem Hain-Baum
                jx, jz, keep, sp, cn, yaw0 = (rng.next() for _ in range(6))
                members = [tuple(rng.next() for _ in range(4)) for _ in range(cmax)]
                x0 = ge[0] + (ix + 0.5 + (jx - 0.5) * fo["jitter"]) * cell
                z0 = ge[2] + (iz + 0.5 + (jz - 0.5) * fo["jitter"]) * cell
                if self.r_rel(x0, z0) > fo["edge"]:
                    continue
                pd = self.play_dist(x0, z0)
                if pd < fo["clear"]:
                    continue
                if pd < fo["meadowWidth"]:
                    dens, count = fo["meadowDensity"], 1
                else:
                    t = min(1.0, (pd - fo["meadowWidth"]) / fo["forestRamp"])
                    dens = lerp(fo["meadowDensity"], fo["forestDensity"], t)
                    count = gr["count"][0] + min(cmax - gr["count"][0], int(math.floor(cn * (cmax - gr["count"][0] + 1))))
                if keep >= dens:
                    continue
                acc = 0.0
                kind = kinds[-1]["kind"]
                for k in kinds:
                    acc += k["share"]
                    if sp < acc:
                        kind = k["kind"]
                        break
                for k in range(count):
                    ox, oz, sz, yw = members[k]
                    if k == 0:
                        x, z = x0, z0
                    else:
                        x = x0 + (ox - 0.5) * 2 * gr["spread"]
                        z = z0 + (oz - 0.5) * 2 * gr["spread"]
                    if self.play_dist(x, z) < fo["clear"]:
                        continue
                    if self.path_dist(x, z) < fo["pathClear"] + self.paths["width"] / 2:
                        continue
                    if self.pond_dist(x, z) < fo["pondClear"]:
                        continue
                    y, role = self.surface(x, z)
                    if role != "ground":
                        continue
                    if self.in_mountain(x, z, y + 2, fo["mountainClear"]):
                        continue
                    if self.in_massif(x, z, -2.0) or self.in_massif(x + 6, z, -2.0) or self.in_massif(x - 6, z, -2.0)                             or self.in_massif(x, z - 6, -2.0):
                        continue
                    d = self.lobby_dist(x, z)
                    lod = "near" if d < fo["lod"]["near"] else ("mid" if d < fo["lod"]["mid"] else "far")
                    acc = 0.0
                    weights = fo["sizeWeights"][lod]
                    size = len(weights)
                    for i, w in enumerate(weights):
                        acc += w
                        if sz < acc:
                            size = i + 1
                            break
                    out.append({"x": x, "y": y, "z": z, "kind": kind, "lod": lod, "size": size, "yaw": (yaw0 + yw) * 180})
        return out

    def _make_bushes(self):
        bu = self.land["forest"]["bushes"]
        rng = Rng(bu["seed"])
        out = []
        width = self.paths["width"]
        outer = rect_poly(self.L["arena"]["outer"])
        for _ in range(int(bu["tries"])):
            x = rng.range(-240, 200)
            z = rng.range(-200, 140)
            s = rng.range(bu["size"][0], bu["size"][1])
            alt = rng.next()
            d = self.lobby_dist(x, z)
            if d < bu["from"] + s / 2 or d > bu["to"]:
                continue
            if poly_dist(outer, x, z) < 6 + s / 2:
                continue
            if self.path_dist(x, z) < width / 2 + s / 2 + 1:
                continue
            if self.in_massif(x, z, -2.0):
                continue
            y, _ = self.surface(x, z)
            out.append({"x": x, "y": y, "z": z, "s": s, "alt": alt})
        return out


def wedge_top(r, x, z):
    """Oberkante eines Keils (FillWedge / WedgePart: hoch bei lokal +Z) oder None ausserhalb."""
    c, s = math.cos(r["yaw"]), math.sin(r["yaw"])
    dx, dz = x - r["cx"], z - r["cz"]
    lx = c * dx - s * dz
    lz = s * dx + c * dz
    if abs(lx) > r["sx"] / 2 or abs(lz) > r["sz"] / 2:
        return None
    return r["cy"] - r["sy"] / 2 + r["sy"] * (lz + r["sz"] / 2) / r["sz"]


# ---------------------------------------------------------------------------
# Terrain als Flächen-Netz
# ---------------------------------------------------------------------------

TERRAIN_ALBEDO = 0.84  # nur Python: mittlere Helligkeit der Terrain-Texturen (Gras, Fels, Schnee)


def _mesh(name, faces, group):
    return Part(name=name, cf=CF.new(), size=(4000.0, 1.0, 4000.0), color=(0, 0, 0), material="Terrain", shape="Mesh",
                shadow=False, group=group, extra={"faces": faces})


def _disc(cx, y, cz, r, segs=20):
    return [(cx + math.cos(2 * math.pi * i / segs) * r, y, cz - math.sin(2 * math.pi * i / segs) * r) for i in range(segs)]


def patch_discs(i: int, p):
    """Fleck als Klecks aus drei Scheiben (gleich in LandDetail/Terrain.luau). i zählt ab 0."""
    x, z, r = p
    a = math.radians(i * 70)
    b = math.radians(i * 70 + 40)
    return [(x, z, r), (x + math.cos(a) * 0.55 * r, z + math.sin(a) * 0.55 * r, 0.7 * r),
            (x - math.cos(b) * 0.5 * r, z - math.sin(b) * 0.5 * r, 0.6 * r)]


def terrain_parts(plan: Plan, theme: dict, origin, group):
    te = plan.land["terrain"]
    age = te["ages"].get(plan.age_id) or te["ages"]["Jura"]
    mats = age["materials"]
    cols = age["colors"]

    def col(role, fallback):
        # Terrain-Texturen dunkeln die Material-Farbe in Roblox ab; flache Flächen hier mit TERRAIN_ALBEDO
        return tuple(v * TERRAIN_ALBEDO for v in cols.get(mats[role], fallback))

    ox, oy, oz = origin
    gy = plan.gy + oy
    up = (0.0, 1.0, 0.0)
    ground = col("ground", theme["ground"])
    faces = []
    for a, b, z0, z1 in plan.rows:
        faces.append((up, [(a + ox, gy, z0 + oz), (a + ox, gy, z1 + oz), (b + ox, gy, z1 + oz), (b + ox, gy, z0 + oz)], ground, mats["ground"]))
    # Flecken, Wege, Teiche (knapp über der Grundschicht)
    patch = col("patch", theme["ground"])
    for i, p in enumerate(te["patches"]):
        for (x, z, r) in patch_discs(i, p):
            faces.append((up, _disc(x + ox, gy + 0.2, z + oz, r), patch, mats["patch"]))
    path = col("path", theme["sand"])
    w = plan.paths["width"]
    for line in plan.path_lines:
        for i in range(len(line) - 1):
            (ax, az), (bx, bz) = line[i], line[i + 1]
            dx, dz = bx - ax, bz - az
            ln = math.hypot(dx, dz)
            nx, nz = -dz / ln * w / 2, dx / ln * w / 2
            y = gy + 0.3
            faces.append((up, [(ax + nx + ox, y, az + nz + oz), (bx + nx + ox, y, bz + nz + oz), (bx - nx + ox, y, bz - nz + oz),
                               (ax - nx + ox, y, az - nz + oz)], path, mats["path"]))
        for (x, z) in line:
            faces.append((up, _disc(x + ox, gy + 0.32, z + oz, w / 2, 12), path, mats["path"]))
    shore = col("shore", theme["sand"])
    pond_mat = mats["pond"]
    pond_col = tuple(cols.get(pond_mat, theme["water"])) if pond_mat != "Water" else tuple(theme["water"])
    sw = plan.ponds["shoreWidth"]
    for p in plan.ponds["list"]:
        faces.append((up, _disc(p[0] + ox, gy + 0.25, p[1] + oz, p[2] + sw, 24), shore, mats["shore"]))
        faces.append((up, _disc(p[0] + ox, gy + 0.36, p[1] + oz, p[2], 24), pond_col, "Water" if pond_mat == "Water" else pond_mat))
    # Hügel: Kugelkappe in Ringen
    for h in plan.hills:
        rings, segs = 6, 20
        pts = []
        for i in range(rings + 1):
            rr = h["f"] * i / rings
            yy = h["cy"] + math.sqrt(max(0.0, h["R"] ** 2 - rr * rr))
            pts.append([(h["x"] + math.cos(2 * math.pi * j / segs) * rr, max(plan.gy, yy), h["z"] - math.sin(2 * math.pi * j / segs) * rr)
                        for j in range(segs)])
        for i in range(rings):
            for j in range(segs):
                j2 = (j + 1) % segs
                quad = [pts[i][j], pts[i + 1][j], pts[i + 1][j2], pts[i][j2]]
                if i == 0:
                    quad = [pts[0][0], pts[1][j], pts[1][j2]]
                mx = sum(q[0] for q in quad) / len(quad)
                my = sum(q[1] for q in quad) / len(quad)
                mz = sum(q[2] for q in quad) / len(quad)
                n = ((mx - h["x"]) / h["R"], (my - h["cy"]) / h["R"], (mz - h["z"]) / h["R"])
                ln = math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2) or 1.0
                n = (n[0] / ln, n[1] / ln, n[2] / ln)
                # Reihenfolge so, dass die Fläche nach oben zeigt
                e1 = (quad[1][0] - quad[0][0], quad[1][1] - quad[0][1], quad[1][2] - quad[0][2])
                e2 = (quad[2][0] - quad[0][0], quad[2][1] - quad[0][1], quad[2][2] - quad[0][2])
                cr = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
                if cr[0] * n[0] + cr[1] * n[1] + cr[2] * n[2] < 0:
                    quad = list(reversed(quad))
                faces.append((n, [(q[0] + ox, q[1] + oy, q[2] + oz) for q in quad], ground, mats["ground"]))
    parts = [_mesh("Terrain", faces, group)]
    # Berg-Füsse (Keile) und Felsen (gedrehte Blöcke)
    ramp = col("ramp", theme["rock"])
    for r in plan.ramps:
        c = ground if r["role"] == "ground" else ramp
        cf = CF.new(r["cx"] + ox, r["cy"] + oy, r["cz"] + oz) * CF.angles(0, r["yaw"], 0)
        parts.append(Part(name="TerrainRamp", cf=cf, size=(r["sx"], r["sy"], r["sz"]), color=c, material=mats[r["role"]],
                          shape="Wedge", shadow=False, group=group, extra={"terrain": True}))
    rock = col("rock", theme["rock"])
    for k in plan.rocks:
        cf = (CF.new(k["x"] + ox, k["y"] + oy, k["z"] + oz) * CF.angles(0, math.radians(k["yaw"]), 0)
              * CF.angles(math.radians(k["tx"]), 0, math.radians(k["tz"])))
        parts.append(Part(name="TerrainRock", cf=cf, size=(k["sx"], k["sy"], k["sz"]), color=rock, material=mats["rock"],
                          shadow=k["kind"] == "meadow", group=group, extra={"terrain": True}))
    return parts


# ---------------------------------------------------------------------------
# Bäume (Port von LandDetail/Trees.luau). Lokaler Rahmen: Fuss des Stamms, Y oben.
# ---------------------------------------------------------------------------

class TB:
    """Baum-Baukasten: Teile im Rahmen `frame` (Welt), gezählt über ctx.part."""

    def __init__(self, ctx, frame: CF, shadow: bool, name: str):
        self.ctx, self.frame, self.shadow, self.name = ctx, frame, shadow, name

    def _p(self, local, size, color, material, shape="Block", shadow=None):
        return self.ctx.part(self.name, CF.new() if local is None else local, size, color, material=material, shape=shape,
                             shadow=self.shadow if shadow is None else shadow)

    def cyl(self, x, y, z, length, d, color, material="Wood", tilt=(0.0, 0.0)):
        cf = self.frame * CF.new(x, y, z) * CF.angles(math.radians(tilt[0]), 0, math.radians(tilt[1])) * CF.angles(0, 0, math.pi / 2)
        return self._p(cf, (length, d, d), color, material, "Cylinder")

    def disc(self, x, y, z, d, t, color, material="Grass"):
        cf = self.frame * CF.new(x, y, z) * CF.angles(0, 0, math.pi / 2)
        return self._p(cf, (t, d, d), color, material, "Cylinder")

    def ball(self, x, y, z, d, color, material="Grass"):
        return self._p(self.frame * CF.new(x, y, z), (d, d, d), color, material, "Ball")

    def block(self, local: CF, size, color, material="Grass"):
        return self._p(self.frame * local, size, color, material)

    def gable(self, x, y, z, width, height, length, yaw, color, material="Grass", shadow=None):
        fr = self.frame * CF.new(x, y, z) * CF.angles(0, math.radians(yaw), 0)
        size = (length, height, width / 2)
        self._p(fr * CF.new(0, height / 2, -width / 4), size, color, material, "Wedge", shadow)
        self._p(fr * CF.new(0, height / 2, width / 4) * CF.angles(0, math.pi, 0), size, color, material, "Wedge", shadow)

    def frond(self, y, yaw, tilt, length, width, color, r0=0.0, thick=0.4):
        """Wedel: flaches Brett vom Stamm-Kopf nach aussen, tilt > 0 hebt das äussere Ende."""
        cf = (CF.new(0, y, 0) * CF.angles(0, math.radians(yaw), 0) * CF.angles(math.radians(tilt), 0, 0)
              * CF.new(0, 0, -(r0 + length / 2)))
        return self.block(cf, (width, thick, length), color)


def build_tree(tb: TB, kind: str, s: float, lod: str, th: dict, fc: dict):
    fol, alt, trunk = th["foliage"], th["foliageAlt"], th["trunk"]
    dark = lerp3(fol, (0, 0, 0), 0.22)
    if kind == "SparseConifer":
        if lod == "far":
            tb.gable(0, 2 * s, 0, 11 * s, 28 * s, 3 * s, 0, fol)
            return
        tb.cyl(0, 15 * s, 0, 30 * s, 1.7 * s, trunk)
        tiers = [(10, 13, 9, 0, fol), (17, 10.5, 8, 90, alt), (23.5, 8, 7, 0, fol), (29, 4.5, 6, 90, alt)]
        if lod == "mid":
            tiers = [(10, 13, 13, 0, fol), (21, 8.5, 11, 90, alt)]
        for y, w, h, yaw, c in tiers:
            tb.gable(0, y * s, 0, w * s, h * s, w * s * 0.7, yaw, c)
        if lod == "near":
            tb.block(CF.new(0, 7 * s, 0) * CF.angles(0, 0, math.radians(55)) * CF.new(0, 2.5 * s, 0), (0.6 * s, 5 * s, 0.6 * s), trunk, "Wood")
        return
    if kind == "Cycad":
        tb.cyl(0, 3.5 * s, 0, 7 * s, 3.4 * s, trunk)
        if lod == "far":
            tb.disc(0, 7.5 * s, 0, 17 * s, 2.4 * s, fol)
            return
        n = {"near": 7, "mid": 4}[lod]
        for i in range(n):
            tb.frond(7 * s, i * 360 / n + 15, 24 if i % 2 == 0 else 14, 10 * s, 3.4 * s, fol if i % 2 == 0 else alt, 0.6 * s, 0.9 * s)
        if lod == "near":
            tb.ball(0, 7.4 * s, 0, 3 * s, dark)
        return
    if kind == "TreeFern":
        if lod == "near":
            tb.cyl(0, 7 * s, 0, 14 * s, 2.1 * s, trunk)
            tb.cyl(0.6 * s, 19.5 * s, 0, 12 * s, 1.6 * s, trunk, tilt=(0, -5))
        else:
            tb.cyl(0, 12.5 * s, 0, 25 * s, 1.9 * s, trunk)
        top = 25.5 * s
        if lod == "far":
            tb.disc(0, top - 1.5 * s, 0, 21 * s, 3.5 * s, fol)
            return
        n = {"near": 7, "mid": 5}[lod]
        for i in range(n):
            tb.frond(top, i * 360 / n, -16 if i % 2 == 0 else -24, 12 * s, 3 * s, fol if i % 2 == 0 else alt, 0.5 * s)
        if lod == "near":
            tb.ball(0, top + 0.6 * s, 0, 3.2 * s, dark)
        return
    if kind == "Araucaria":
        tb.cyl(0, 21 * s, 0, 42 * s, 2.2 * s, trunk)
        discs = [(29, 17, 3), (35.5, 13, 3), (41, 8.5, 3)]
        if lod == "mid":
            discs = [(30, 16, 3.5), (38, 10, 3.5)]
        elif lod == "far":
            discs = [(34, 15, 6)]
        for i, (y, d, t) in enumerate(discs):
            tb.disc(0, y * s, 0, d * s, t * s, dark if i % 2 == 0 else fol)
        if lod == "near":
            tb.ball(0, 44.5 * s, 0, 5 * s, fol)
        return
    if kind == "Ginkgo":
        tb.cyl(0, 8 * s, 0, 16 * s, 2.2 * s, trunk)
        balls = [(0, 18, 0, 13, alt), (-4.5, 22, 2, 10, fol), (4, 23, -2, 9, alt)]
        if lod == "mid":
            balls = balls[:2]
        elif lod == "far":
            balls = [(0, 19, 0, 15, alt)]
        for x, y, z, d, c in balls:
            tb.ball(x * s, y * s, z * s, d * s, c)
        if lod == "near":
            tb.block(CF.new(0, 12 * s, 0) * CF.angles(0, 0, math.radians(-40)) * CF.new(0, 3 * s, 0), (0.9 * s, 6 * s, 0.9 * s), trunk, "Wood")
        return
    if kind == "Magnolia":
        tb.cyl(0, 6.5 * s, 0, 13 * s, 2.0 * s, trunk)
        greens = [(0, 16, 0, 12), (-5, 18, 2, 9), (5, 19, -1, 9)]
        blooms = [(-3, 22, -3, 3.6, "blossom"), (4, 21.5, 3, 3.2, "blossomAlt"), (-6.5, 17, 4.5, 3.2, "blossomAlt"), (6.5, 15.5, -4, 3.4, "blossom")]
        if lod == "mid":
            greens, blooms = greens[:2], blooms[:2]
        elif lod == "far":
            greens, blooms = [(0, 17, 0, 14)], [(0, 22.5, 0, 6, "blossom")]
        for x, y, z, d in greens:
            tb.ball(x * s, y * s, z * s, d * s, fol)
        for x, y, z, d, key in blooms:
            tb.ball(x * s, y * s, z * s, d * s, fc[key], "SmoothPlastic")
        if lod == "near":
            for sgn in (-1, 1):
                tb.block(CF.new(0, 10 * s, 0) * CF.angles(0, 0, math.radians(32 * sgn)) * CF.new(0, 3 * s, 0), (0.8 * s, 6 * s, 0.8 * s), trunk, "Wood")
        return
    if kind == "Sequoia":
        bark = lerp3(trunk, (150, 70, 45), 0.45)
        if lod == "far":
            tb.gable(0, 4 * s, 0, 14 * s, 42 * s, 4 * s, 0, dark)
            return
        tb.cyl(0, 22 * s, 0, 44 * s, 3.2 * s, bark)
        tiers = [(14, 16, 14, 0, dark), (24, 13, 13, 90, fol), (33, 10, 12, 0, dark), (41.5, 6, 9, 90, fol)]
        if lod == "mid":
            tiers = [(14, 16, 18, 0, dark), (30, 11, 16, 90, fol)]
        for y, w, h, yaw, c in tiers:
            tb.gable(0, y * s, 0, w * s, h * s, w * s * 0.72, yaw, c)
        return
    if kind == "SnowFir":
        snow = fc["snow"]
        if lod != "far":
            tb.cyl(0, 5 * s, 0, 10 * s, 2 * s, trunk)
        if lod == "far":
            tb.gable(0, 2 * s, 0, 15 * s, 30 * s, 4 * s, 0, fol)
            tb.gable(0, 2 * s + 30 * s * 0.62 + 0.3, 0, 15 * s * 0.38, 30 * s * 0.38, 4 * s * 0.98, 0, snow, "Snow", False)
            return
        tiers = [(4, 16, 13, 0), (12, 12.5, 11, 90), (19.5, 9, 10, 0)]
        if lod == "mid":
            tiers = [(4, 16, 16, 0), (15, 11, 15, 90)]
        for i, (y, w, h, yaw) in enumerate(tiers):
            c = fol if i % 2 == 0 else alt
            tb.gable(0, y * s, 0, w * s, h * s, w * s * 0.7, yaw, c)
        snowy = tiers[-2:] if lod == "near" else tiers[-1:]
        for y, w, h, yaw in snowy:
            k = 0.36
            tb.gable(0, (y + h * (1 - k)) * s + 0.3, 0, w * s * k, h * s * k, w * s * 0.7 * 0.98, yaw, snow, "Snow", False)
        return
    if kind == "Birch":
        bark = fc["birch"]
        tb.cyl(0, 11 * s, 0, 22 * s, 1.4 * s, bark, "SmoothPlastic")
        pale = lerp3(alt, (235, 245, 240), 0.35)
        if lod == "near":
            tb.block(CF.new(0, 12 * s, 0) * CF.angles(0, 0, math.radians(35)) * CF.new(0, 3 * s, 0), (0.6 * s, 6 * s, 0.6 * s), bark, "SmoothPlastic")
            tb.block(CF.new(0, 15 * s, 0) * CF.angles(0, math.radians(120), math.radians(-30)) * CF.new(0, 2.5 * s, 0), (0.5 * s, 5 * s, 0.5 * s), bark,
                     "SmoothPlastic")
            tb.ball(0, 21 * s, 0, 9 * s, pale)
            tb.ball(2.5 * s, 17 * s, 1.5 * s, 6.5 * s, pale)
            tb.cyl(0, 6 * s, 0, 0.5 * s, 1.5 * s, fc["birchMark"], "SmoothPlastic")
        else:
            tb.ball(0, 20 * s, 0, 10 * s, pale)
        return
    # Unbekannte Art: einfacher Laubbaum
    tb.cyl(0, 6 * s, 0, 12 * s, 2 * s, trunk)
    tb.ball(0, 15 * s, 0, 12 * s, fol)


class _CountCtx:
    """Zählt nur (für Baum-Kosten je Vorlage)."""

    def __init__(self):
        self.n = 0

    def part(self, *a, **k):
        self.n += 1


def tree_cost(kind: str, s: float, lod: str, theme: dict, fc: dict) -> int:
    cc = _CountCtx()
    build_tree(TB(cc, CF.new(), False, "x"), kind, s, lod, theme, fc)
    return cc.n


def fit_trees(trees: list, cost, allowed: int):
    """Bäume gleichmässig ausdünnen (erst far, dann mid), bis die Teile in `allowed` passen. Gleich in Trees.luau."""
    total = sum(cost(t) for t in trees)
    if total <= allowed:
        return trees, 0
    keep = {id(t): True for t in trees}
    for lod in ("far", "mid"):
        group = [t for t in trees if t["lod"] == lod]
        gsum = sum(cost(t) for t in group)
        over = total - allowed
        if gsum <= 0:
            continue
        frac = max(0.0, (gsum - over) / gsum)
        acc = 0.0
        for t in group:
            acc += frac
            if acc >= 1.0 - 1e-9:
                acc -= 1.0
            else:
                keep[id(t)] = False
                total -= cost(t)
        if total <= allowed:
            break
    out = [t for t in trees if keep[id(t)]]
    return out, len(trees) - len(out)


def tree_parts(plan: Plan, ctx, theme: dict, origin, allowed: int):
    fo = plan.land["forest"]
    counts = {}
    memo = {}

    def cost(t):
        key = (t["kind"], t["size"], t["lod"])
        if key not in memo:
            memo[key] = tree_cost(t["kind"], fo["sizes"][t["size"] - 1], t["lod"], theme, fo["colors"])
        return memo[key]

    trees, dropped = fit_trees(plan.trees, cost, allowed - len(plan.bushes))
    plan.trees_built = trees
    counts["dropped"] = dropped
    for t in trees:
        s = fo["sizes"][t["size"] - 1]
        frame = CF.new(t["x"], t["y"], t["z"]) * CF.angles(0, math.radians(t["yaw"]), 0)
        shadow = bool(fo["nearShadows"]) and t["lod"] == "near"
        before = len(ctx.scene.parts)
        build_tree(TB(ctx, frame, shadow, "Tree_" + t["kind"]), t["kind"], s, t["lod"], theme, fo["colors"])
        counts[t["lod"]] = counts.get(t["lod"], 0) + (len(ctx.scene.parts) - before)
    for b in plan.bushes:
        c = theme["foliage"] if b["alt"] < 0.55 else theme["foliageAlt"]
        if plan.age_id == "Eiszeit":
            c = lerp3(c, fo["colors"]["snow"], 0.55)
        ctx.part("Bush", CF.new(b["x"], b["y"] + b["s"] * 0.3, b["z"]), (b["s"], b["s"], b["s"]), c, material="Grass", shape="Ball",
                 shadow=True)
    counts["bushes"] = len(plan.bushes)
    return counts


# ---------------------------------------------------------------------------
# Berge (Port von LandDetail/Mountains.luau)
# ---------------------------------------------------------------------------

def cap_frame(cf: CF, a: float, edge: float, lift: float) -> CF:
    """Kleinerer Würfel (Kante edge), gleiche Drehung, obere Ecke `lift` (Welt-Y) über der oberen Ecke des grossen."""
    d = (a - edge) / 2
    return CF.new(0, lift, 0) * cf * CF.new(d, d, d)


def mountain_parts(plan: Plan, ctx, theme: dict, look_haze):
    mo = plan.land["mountains"]
    age = (mo.get("ages") or {}).get(plan.age_id) or {}
    rock = tuple(theme["rock"])
    rmat = theme.get("matRock", "Rock")
    cap = tuple(age.get("capColor") or theme["snow"])
    cmat = age.get("capMaterial") or theme.get("matSnow", "Snow")
    lift = mo["snowLift"]
    hz = mo["back"]["haze"]
    volc = set(age.get("volcanoes") or [])
    lava = age.get("lava")
    dark = lerp3(rock, (30, 24, 24), 0.35)
    for p in plan.peaks:
        a, cf = p["a"], p["cf"]
        back = p["ring"] == "back"
        is_volc = bool(lava and ((back and (p["mi"] + 1) in volc) or p["ring"] == "near"))
        sh = p["shade"]
        rc = lerp3(rock, (255, 255, 255) if sh > 0 else (0, 0, 0), abs(sh))
        cc = cap
        if back:
            rc = lerp3(rc, look_haze, hz)
            cc = lerp3(cap, look_haze, hz * 0.6)
        if is_volc:
            rc = lerp3(dark, look_haze, hz * 0.5)
        tag = "Volcano" if is_volc else ("MountainBack" if back else "Mountain")
        ctx.part(tag, cf, (a, a, a), rc, material=rmat, shadow=False, meshSlot="MountainPeak")
        if is_volc:
            if p["j"] == 0:
                # Glut-Spitze und drei Lava-Bahnen auf den oberen Flächen (+X, +Y, +Z im Würfel)
                k = a * lava["tip"]
                ctx.part("Lava", cap_frame(cf, a, k, 0.6), (k, k, k), lava["color"], material=NEON, shadow=False)
                L = lava["flowLength"] * a * math.sqrt(2)
                w = lava["flowWidth"] * a
                t = 1.2
                e = a / 2 - L / (2 * math.sqrt(2))
                f = a / 2 + t / 2 - 0.1
                for local, size in ((CF.new(f, e, e) * CF.angles(math.radians(-45), 0, 0), (t, w, L)),
                                    (CF.new(e, f, e) * CF.angles(0, math.radians(45), 0), (w, t, L)),
                                    (CF.new(e, e, f) * CF.angles(0, 0, math.radians(45)), (L, w, t))):
                    ctx.part("LavaFlow", cf * local, size, lava["glow"], material=NEON, shadow=False)
            continue
        if p["snow"] > 0:
            k = a * p["snow"]
            ctx.part("Snow", cap_frame(cf, a, k, lift), (k, k, k), cc, material=cmat, shadow=False, meshSlot="MountainSnow")


# ---------------------------------------------------------------------------
# Licht und Stimmung (für render.py)
# ---------------------------------------------------------------------------

def look_of(age_id: str):
    at = land_cfg()["atmosphere"]
    lk = (at.get("ages") or {}).get(age_id)
    if not lk:
        return None
    return dict(lk, ageId=age_id)


def haze_color(look):
    if not look:
        return (200, 196, 190)
    return tuple(look["atmosphere"]["color"])


# ---------------------------------------------------------------------------
# Bau (aufgerufen von scene.build_backdrop)
# ---------------------------------------------------------------------------

def massif_parts(plan: Plan, ctx, theme: dict, origin, look):
    """Design B: Bergmassiv hinter der Eier-Tribüne. Höhenfeld als Terrain (zählt nicht), Bäume auf den
    Absätzen und Fälle (Wasser, Lava; Eis als Terrain). Port: LandDetail/Massif.luau."""
    m = plan.massif
    group = ctx.region
    ox, oy, oz = origin
    faces = m.faces(theme, origin, TERRAIN_ALBEDO)
    ctx.scene.parts.append(Part(name="Massif", cf=CF.new(), size=(4000.0, 1.0, 4000.0), color=(0, 0, 0), material="Terrain",
                                shape="Mesh", shadow=False, group=group, extra={"faces": faces}))
    # Bäume auf Absätzen (Arten des Zeitalters, mittlere Detail-Stufe)
    fo = plan.land["forest"]
    kinds = fo["ages"].get(plan.age_id) or fo["ages"]["Jura"]
    tc = m.cfg["trees"]
    spots = m.tree_spots()
    m.trees_built = spots
    for i, (x, y, z) in enumerate(spots):
        kind = kinds[i % len(kinds)]["kind"]
        size = fo["sizes"][int(tc["sizes"][i % len(tc["sizes"])]) - 1]
        frame = CF.new(x, y - 0.5, z) * CF.angles(0, math.radians((i * 67) % 360), 0)
        build_tree(TB(ctx, frame, False, "MassifTree_" + kind), kind, size, "mid", theme, fo["colors"])
    # Felsen (Terrain: Säulen mit Kuppe, Füllung, Findlinge) um die Tribüne, in den Ringen und am Fuss des Massivs
    shapes = m.rock_shapes()
    for i, (x, y, z) in enumerate(m.strata_tree_spots()):
        kind = kinds[(i + 1) % len(kinds)]["kind"]
        frame = CF.new(x, y - 0.3, z) * CF.angles(0, math.radians((i * 83) % 360), 0)
        build_tree(TB(ctx, frame, False, "LedgeTree_" + kind), kind, fo["sizes"][i % 2], "mid", theme, fo["colors"])
    for shape, cf, size, role in shapes:
        tmat, tcol = m.role_color(role, theme)
        col = tuple(v * TERRAIN_ALBEDO for v in tcol)
        if shape == "Cylinder":
            # FillCylinder: Achse = Y des CFrame; Python-Zylinder: Achse = X
            cf, size = cf * CF.angles(0, 0, math.pi / 2), (size[1], size[0], size[2])
        ctx.scene.parts.append(Part(name="TerrainRock", cf=CF.new(ox, oy, oz) * cf, size=size, color=col, material=tmat,
                                    shape=shape, shadow=False, group=group, extra={"terrain": True}))
    # Fälle: über die glatte Wand in das Becken davor (Wasser, Lava; Eis als Terrain)
    fl = m.cfg["falls"]
    kind = m.mats.get("fall", "Water")
    lava = (((plan.land["mountains"].get("ages") or {}).get(plan.age_id) or {}).get("lava")) or {}
    for (fx, fz, w, top), (px, pz, pr) in zip(m.falls, m.pools):
        y0 = plan.gy + 0.3
        hh = top - y0
        sheet = [  # (Mitte x, Mitte y, Mitte z, Breite, Höhe, Tiefe): Lippe oben, Vorhang, 2 helle Strähnen, Gischt unten
            (fx, top + 0.3, fz - 1.0, w, 1.4, 6.0),
            (fx, (top + y0) / 2 + 0.3, fz + 1.4, w, hh, 1.0),
            (fx - w * 0.22, (top + y0) / 2 - hh * 0.05, fz + 2.0, w * 0.22, hh * 0.9, 0.6),
            (fx + w * 0.25, (top + y0) / 2 + hh * 0.08, fz + 2.0, w * 0.16, hh * 0.84, 0.6),
            (fx, y0 + 5, fz + 2.8, w * 1.35, 10, 1.6),
        ]
        for i, (sx, sy, sz, sw_, sh, sd_) in enumerate(sheet):
            # ctx.part setzt den Ursprung selbst; Terrain-Teile (direkt in die Szene) brauchen ihn hier
            cf = CF.new(sx, sy, sz)
            if kind == "Ice":
                col = tuple(v * TERRAIN_ALBEDO for v in (m.cols.get("Ice") or theme.get("ice") or (168, 220, 244)))
                ctx.scene.parts.append(Part(name="TerrainIceFall", cf=CF.new(ox, oy, oz) * cf * CF.new(0, 0, 0.8), size=(sw_ + 3, sh, sd_ + 2.5), color=col,
                                            material="Ice", shadow=False, group=group, extra={"terrain": True}))
            elif kind == "Lava":
                c = lava.get("glow") if i in (0, 1, 3) else lava.get("color")
                ctx.part("LavaFall", cf, (sw_, sh, sd_), c or (255, 106, 26), material=NEON, shadow=False)
            else:
                c = lerp3(theme["water"], (255, 255, 255), (0.35, 0.45, 0.85, 0.8, 0.9)[i])
                ctx.part("WaterFall", cf, (sw_, sh, sd_), c, material="Glass", transparency=(0.1, 0.15, 0.25, 0.3, 0.35)[i], shadow=False)
        pcf = CF.new(px, y0 - 0.4, pz) * CF.angles(0, 0, math.pi / 2)
        if kind == "Ice":
            col = tuple(v * TERRAIN_ALBEDO for v in (m.cols.get("Ice") or (168, 220, 244)))
            ctx.scene.parts.append(Part(name="TerrainIcePool", cf=CF.new(ox, oy, oz) * pcf, size=(1.6, pr * 2, pr * 2), color=col, material="Ice",
                                        shape="Cylinder", shadow=False, group=group, extra={"terrain": True}))
        elif kind == "Lava":
            ctx.part("LavaPool", pcf, (1.2, pr * 2, pr * 2), lava.get("color") or (255, 106, 26), material=NEON, shape="Cylinder",
                     shadow=False)
        else:
            ctx.part("WaterPool", pcf, (1.2, pr * 2, pr * 2), theme["water"], material="Glass", transparency=0.05, shape="Cylinder",
                     shadow=False)
            for k in range(4):
                a = k * 1.7
                ctx.part("WaterFoam", CF.new(fx + math.cos(a) * w * 0.35, y0 + 1.0, fz + 5 + math.sin(a) * 2),
                         (7.5 - k, 3.6 - k * 0.5, 6.5 - k), (245, 250, 255), material="SmoothPlastic", shape="Ball", shadow=False)
    # Fälle über die Terrassen-Wände (Ringe): Lippe in der Kerbe, Vorhang, Schaum am Fuss
    for a, _ri, w, x, z, nx, nz, top, foot in m.terrace_falls():
        yaw = math.atan2(-nx, -nz)
        hh = top - foot
        if hh < 4:
            continue
        sheet = [  # (Abstand in den Fels, Mitte y, Breite, Höhe, Tiefe)
            (3.0, top + 0.3, w, 1.2, 7.0),
            (-0.8, (top + foot) / 2, w, hh, 1.0),
            (-3.0, foot + 1.5, w * 1.4, 3.0, 5.0),
        ]
        for i, (dn, sy, sw_, sh, sd_) in enumerate(sheet):
            cf = CF.new(x + nx * dn, sy, z + nz * dn) * CF.angles(0, yaw, 0)
            if kind == "Ice":
                col = tuple(v * TERRAIN_ALBEDO for v in (m.cols.get("Ice") or theme.get("ice") or (168, 220, 244)))
                ctx.scene.parts.append(Part(name="TerrainIceFall", cf=CF.new(ox, oy, oz) * cf, size=(sw_ + 2, sh, sd_ + 2), color=col,
                                            material="Ice", shadow=False, group=group, extra={"terrain": True}))
            elif kind == "Lava":
                c = lava.get("glow") if i < 2 else lava.get("color")
                ctx.part("LavaFall", cf, (sw_, sh, sd_), c or (255, 106, 26), material=NEON, shadow=False)
            else:
                c = lerp3(theme["water"], (255, 255, 255), (0.35, 0.45, 0.9)[i])
                ctx.part("WaterFall", cf, (sw_, sh, sd_), c, material="Glass", transparency=(0.1, 0.15, 0.3)[i], shadow=False)


def build(scene, ctx):
    land = land_cfg()
    mas = None
    if (land.get("massif") or {}).get("enabled"):
        import massif as massif_mod
        mas = massif_mod.Massif(scene.cfg, scene.layout, land, scene.age["id"])
        scene.massif = mas
    plan = Plan(scene.cfg, scene.layout, land, scene.age["id"], massif=mas)
    scene.land_plan = plan
    look = look_of(scene.age["id"])
    if look:
        # Unsichtbarer Marker (zählt nicht): Licht und Stimmung für render.py. Muss das erste Teil der Szene sein.
        scene.parts.append(Part(name="_Look", cf=CF.new(*scene.origin), size=(1, 1, 1), color=(0, 0, 0), transparency=1.0,
                                group=ctx.region, extra={"look": look, "hidden": True}))
    th = scene.theme
    if land["terrain"]["enabled"]:
        scene.parts.extend(terrain_parts(plan, th, scene.origin, ctx.region))
    n0 = scene.count.get(ctx.region, 0)
    if mas is not None:
        massif_parts(plan, ctx, th, scene.origin, look)
    mountain_parts(plan, ctx, th, haze_color(look))
    used = scene.count.get(ctx.region, 0) - n0
    scene.land_counts = tree_parts(plan, ctx, th, scene.origin, land["budget"] - land["budgetReserve"] - used)
    scene.land_counts["mountains"] = used
    return plan


def material_conflicts(land: dict):
    """Gleiches Terrain-Material mit verschiedenen Farben in zwei Zeitaltern (SetMaterialColor gilt weltweit)."""
    seen = {}
    out = []
    for age, spec in land["terrain"]["ages"].items():
        for mat, colr in spec["colors"].items():
            c = tuple(int(v) for v in colr)
            if mat in seen and seen[mat][1] != c:
                out.append(f"{mat}: {seen[mat][0]} {seen[mat][1]} / {age} {c}")
            seen.setdefault(mat, (age, c))
        for role, mat in spec["materials"].items():
            if role == "fall":
                continue  # Design B: Wasser/Lava/Eis der Fälle (Teile oder Terrain Ice)
            if mat not in spec["colors"] and mat not in ("Water", "Snow"):
                out.append(f"{age}: Farbe für {role} = {mat} fehlt")
    return out


if __name__ == "__main__":
    import scene as scene_mod

    data = mapcfg.load_all()
    land = land_cfg()
    print("Material-Konflikte:", material_conflicts(land) or "keine")
    for age in data["map"]["ages"]:
        sc = scene_mod.build(data, age["id"])
        plan = sc.land_plan
        n = sc.count.get("Backdrop", 0)
        lods = {}
        for t in plan.trees_built:
            lods[t["lod"]] = lods.get(t["lod"], 0) + 1
        print(f"{age['id']:8s} Teile Backdrop {n}/{land['budget']} | Bäume {len(plan.trees_built)}/{len(plan.trees)} {lods} Teile {sc.land_counts} | "
              f"Büsche {len(plan.bushes)} | Felsen {len(plan.rocks)} | Zeilen {len(plan.rows)} | Hügel {len(plan.hills)} | "
              f"Prüfung: {plan.issues or 'ok'}")
