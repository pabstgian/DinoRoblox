"""massif.py - Bergmassiv hinter der Eier-Tribüne (Design B "In den Berg gehauen", Entwurf 09.12.2026).

Quelle: Config/MapLook/Land.luau `massif` (Werte) und Map.getLayout().tribune (Lage der Tribüne). Port-Ziel:
Regions/LandDetail/Massif.luau (Terrain:WriteVoxels über das Raster, Materialien je Voxel, gleiche Rechnung).

Höhenfeld h(x, z) (lokal, +X Osten, -Z Norden):
  1. Felswand: Abstand d zum freien Bereich (Platz, Vorplatz und Tribüne, Grotte, Becken). Rand-Höhe am freien
     Bereich (Seiten: Stufe + rim, hinten: oberste Stufe, Platz: plazaRim), dann steiles Profil
     jump × (1 - e^(-d / falloff)) + slope × d, oben begrenzt auf cliff.cap.
  2. Gipfel und Grate (peaks, ridges) mit verbogenem Raster (warp), Form (1 - t)^peakShape; Gipfel mit Seiten >= 3
     als Pyramide (Abstand als Vieleck, Grate an den Ecken); im Kessel um die Tribüne (basin) ausgeblendet.
  3. h = max(1, 2) + Rauschen, nahe am Rand begrenzt (limit), Stufen (terrace), an den Enden ausgeblendet.
  4. Terrassen: unter den Säulen-Wänden (hinten, Ringe) bleibt das Gelände am Fuss der Wand (wall_cap), dahinter
     liegt es knapp unter der Krone (plateau), Rinnen der Fälle (gully) werden ausgehoben.
  5. Raster (heights): h an den Rasterpunkten, geglättet (smooth), freie Punkte bleiben.
Python zeichnet das Höhenfeld als Dreiecke (Teil "Mesh", zählt nicht). Material je Zelle nach mittlerer Neigung und
  Höhe: cap (über der Schneegrenze), ledge (flach), scree (mässig steil, tief), sonst cliff (bands > 0: cliff/band im
  Wechsel nach Höhe).
Felsen (rock_shapes): runde Säulen (Zylinder mit Kugel-Kuppe, Füllung dahinter) hinter der Tribüne, an den Seiten,
in zwei Ringen (Terrassen) und als Klippen hinter den Findlingen; Findlinge (Kugeln) neben dem Platz. In Luau
Terrain:FillCylinder / FillBall / FillBlock, in Python Teile mit extra.terrain (zählen nicht). Neubau nach
Referenzbild 09.12.2026: Pyramiden-Hauptgipfel, Säulen-Wände, gestufte Terrassen mit Fällen, Findlinge.
Zufall: Ganzzahl-Hash (Park-Miller), in Luau und Python gleich (keine math.noise).
"""
from __future__ import annotations

import math

from geom import CF, Part  # noqa: F401 - Teile der Fälle

M31 = 2147483647


# ---------------------------------------------------------------------------
# Rauschen (Wert-Rauschen, Ganzzahl-Hash; gleich in Luau)
# ---------------------------------------------------------------------------

def hash01(i: int, j: int, seed: int) -> float:
    s = (seed * 1013 + i * 7919 + j * 104729) % M31
    if s <= 0:
        s += M31 - 1
    s = (s * 16807) % M31
    s = (s * 16807) % M31
    return s / M31


def _smooth(t):
    return t * t * (3 - 2 * t)


def vnoise(x: float, z: float, seed: int) -> float:
    """Wert-Rauschen -1..1 (Gitter 1)."""
    i, j = math.floor(x), math.floor(z)
    fx, fz = _smooth(x - i), _smooth(z - j)
    a = hash01(i, j, seed)
    b = hash01(i + 1, j, seed)
    c = hash01(i, j + 1, seed)
    d = hash01(i + 1, j + 1, seed)
    return (a + (b - a) * fx + (c - a) * fz + (a - b - c + d) * fx * fz) * 2 - 1


def fbm(x: float, z: float, seed: int, octaves=4) -> float:
    s, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        s += vnoise(x, z, seed + o * 31) * amp
        norm += amp
        x, z, amp = x * 2.03, z * 2.03, amp * 0.5
    return s / norm


def _seg_dist(ax, az, bx, bz, x, z):
    dx, dz = bx - ax, bz - az
    ll = dx * dx + dz * dz
    t = 0.0 if ll <= 1e-12 else max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / ll))
    return math.hypot(x - (ax + dx * t), z - (az + dz * t))


def smoothstep(a, b, x):
    if b == a:
        return 1.0 if x >= b else 0.0
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------------------
# Massiv
# ---------------------------------------------------------------------------

class Massif:
    """Höhenfeld und Teile des Bergmassivs eines Zeitalters (lokal)."""

    def __init__(self, mp: dict, L: dict, land: dict, age_id: str):
        self.mp, self.L, self.land, self.age_id = mp, L, land, age_id
        self.cfg = land["massif"]
        cfg = self.cfg
        T = L["tribune"]
        self.T = T
        self.cx, self.cz = T["center"]["x"], T["center"]["z"]
        self.theta = T["halfAngle"]
        self.fronts = [t["front"] for t in T["tiers"]]
        self.backs = [t["back"] for t in T["tiers"]]
        self.tops = [t["top"] for t in T["tiers"]]
        self.r_back = T["back"]
        self.r_out = T["outer"]
        pl = L["lobby"]["plaza"]
        self.hw, self.hd = pl["xMax"], -pl["zMin"]
        self.gy = mp["backdrop"]["groundY"]
        self.seed = int(cfg["noise"]["seed"])
        self.peaks = [tuple(p) for p in cfg["peaks"]]
        self.ridges = [(int(r[0]) - 1, int(r[1]) - 1, r[2]) for r in cfg["ridges"]]
        g = cfg["grotto"]
        self.grotto = (g[0] / 2, self.r_back + g[1])
        self.wing = [tuple(w) for w in cfg["wing"]]
        fl = cfg["falls"]
        # Fall: (x, z der Wand, Breite, Höhe der Wand dort); Becken davor
        self.falls = [(f[0], f[1], f[2], self.wing_height(abs(f[0]))) for f in fl["list"]]
        self.pools = [(f[0], f[1] + fl["pool"] + 1, fl["pool"]) for f in self.falls]
        te = land["terrain"]["ages"].get(age_id) or land["terrain"]["ages"]["Jura"]
        self.mats = te["materials"]
        self.cols = te["colors"]
        self._h = {}
        self._grid = None

    # -- Tribüne in Polar-Koordinaten (Winkel ab Norden, + nach Osten)
    def polar(self, x, z):
        dx, dz = x - self.cx, self.cz - z
        return math.hypot(dx, dz), math.atan2(dx, dz)

    def tier_top(self, rho):
        if rho < self.fronts[0]:
            return 0.0
        for k, b in enumerate(self.backs):
            if rho < b:
                return self.tops[k]
        return self.tops[-1]

    def tier_ramp(self, rho):
        """Stufen-Höhe als Rampe (Rand-Höhe neben der Tribüne ohne Treppen-Kanten): linear durch (Vorderkante
        Stufe 1, 0) und (Hinterkante Stufe k, Oberkante Stufe k)."""
        pts = [(self.fronts[0], 0.0)] + list(zip(self.backs, self.tops))
        if rho <= pts[0][0]:
            return 0.0
        for (r0, y0), (r1, y1) in zip(pts, pts[1:]):
            if rho <= r1:
                return y0 + (y1 - y0) * (rho - r0) / (r1 - r0)
        return self.tops[-1]

    def _wing_at(self, ax, idx):
        w = self.wing
        if ax <= w[0][0]:
            return w[0][idx]
        for i in range(len(w) - 1):
            if w[i][0] <= ax <= w[i + 1][0]:
                t = (ax - w[i][0]) / max(1e-9, w[i + 1][0] - w[i][0])
                return w[i][idx] + (w[i + 1][idx] - w[i][idx]) * t
        return None

    def wing_height(self, ax):
        h = self._wing_at(ax, 2)
        return self.wing[-1][2] if h is None else h

    def edge_z(self, x):
        """Fuss des Massivs neben der Tribüne (Linie wing, dahinter zurückweichend)."""
        ax = abs(x)
        z = self._wing_at(ax, 1)
        if z is None:
            last = self.wing[-1]
            z = last[1] - (ax - last[0]) * self.cfg["edge"]["slope"]
        return z

    def free_dist(self, x, z):
        """(Abstand zum freien Bereich, Rand-Höhe dort). Abstand 0 = frei (Platz, Tribüne, Grotte, Becken)."""
        cfg = self.cfg
        out = []
        # Platz und Gelände südlich der Massiv-Kante
        dp = self.edge_z(x) - z
        rim_p = cfg["plazaRim"] if abs(x) <= self.hw else 0.0
        out.append((max(0.0, dp), rim_p))
        rho, phi = self.polar(x, z)
        # Tribüne (Kreis-Ausschnitt bis zur Felswand)
        ap = abs(phi)
        if ap <= self.theta:
            ds = max(0.0, rho - self.r_out)
        else:
            da = ap - self.theta
            if da >= math.pi / 2:
                ds = rho
            else:
                along, across = rho * math.cos(da), rho * math.sin(da)
                ds = across if along <= self.r_out else math.hypot(across, along - self.r_out)
        rim_s = self.tier_ramp(rho) + cfg["rim"]
        if ap <= self.theta and rho >= self.r_back:
            rim_s = self.tops[-1]
        out.append((ds, rim_s))
        # Grotte hinter der obersten Stufe (Mitte)
        gw, gr = self.grotto
        lat = abs(rho * math.sin(phi))
        rad = rho * math.cos(phi)
        dg = math.hypot(max(0.0, lat - gw), max(0.0, rad - gr)) if rad > self.r_back - 4 else 1e9
        out.append((dg, self.tops[-1]))
        # Becken der Fälle
        for px, pz, pr in self.pools:
            out.append((max(0.0, math.hypot(x - px, z - pz) - pr), 0.0))
        return out

    def _profile(self, d, jump, falloff, slope):
        return jump * (1 - math.exp(-d / falloff)) + slope * d

    def mountains(self, x, z):
        cfg = self.cfg
        w = cfg["warp"]
        wx = x + fbm(x / w["scale"], z / w["scale"], self.seed + 7, 3) * w["amp"]
        wz = z + fbm(x / w["scale"] + 9.3, z / w["scale"] - 4.1, self.seed + 13, 3) * w["amp"]
        best = 0.0
        k = cfg["peakShape"]
        pyr = cfg["pyramid"]
        for px, pz, h, r, sides, rot in self.peaks:
            dx, dz = wx - px, wz - pz
            d = math.hypot(dx, dz)
            if sides >= 3:
                # Pyramide: Abstand als Vieleck (sides Flächen, Flächen-Richtung rot + 360/sides × i, Winkel ab
                # Süden zur Tribüne hin, + nach Osten); die Ecken laufen als Grate weiter ins Tal
                m = 0.0
                for i in range(int(sides)):
                    a = math.radians(rot) + 2 * math.pi * i / sides
                    m = max(m, dx * math.sin(a) + dz * math.cos(a))
                d = d + (m - d) * pyr
            t = d / r
            if t < 1:
                best = max(best, h * (1 - t) ** k)
        for a, b, width in self.ridges:
            ax, az, ha = self.peaks[a][:3]
            bx, bz, hb = self.peaks[b][:3]
            dx, dz = bx - ax, bz - az
            ll = dx * dx + dz * dz
            u = max(0.0, min(1.0, ((wx - ax) * dx + (wz - az) * dz) / ll))
            s = math.hypot(wx - (ax + dx * u), wz - (az + dz * u))
            if s < width:
                hh = (ha + (hb - ha) * u) * (0.8 + 0.2 * abs(2 * u - 1))
                best = max(best, hh * (1 - s / width) ** 1.3)
        # Kessel um die Tribüne (Säulen-Wände hinten und Ringe): dort keine Gipfel, sie steigen erst dahinter auf
        b0, b1, bh = cfg["basin"]
        rho, phi = self.polar(x, z)
        w = (1 - smoothstep(math.radians(bh) - 0.12, math.radians(bh), abs(phi))) * (1 - smoothstep(self.r_back + b0, self.r_back + b1, rho))
        return best * (1 - w)

    def height(self, x, z):
        """(Höhe, frei?) an einem Rasterpunkt. Frei = keine Felsen (Platz, Tribüne, Grotte, Becken)."""
        key = (round(x, 3), round(z, 3))
        if key in self._h:
            return self._h[key]
        cfg = self.cfg
        cands = self.free_dist(x, z)
        if any(d <= 0.0 for d, _ in cands):
            rho, phi = self.polar(x, z)
            inside = abs(phi) <= self.theta and rho <= self.r_out and z < -self.hd
            in_grotto = cands[2][0] <= 0.0
            y = (self.tier_top(rho) - 1.5) if (inside or in_grotto) else self.gy - 1.0
            res = (y, True)
            self._h[key] = res
            return res
        c = cfg["cliff"]
        lim = cfg["limit"]
        # Tribüne und Grotte (Index 1, 2): die ersten shift Studs bleiben auf Rand-Höhe (dort stehen die Säulen-Wände),
        # erst dahinter steigt die Wand; Platz und Becken ohne Versatz
        sh = [c["shift"] if ci in (1, 2) else 0.0 for ci in range(len(cands))]
        base = min(rim + min(c["cap"], self._profile(max(0.0, d - sh[ci]), c["jump"], c["falloff"], c["slope"]))
                   for ci, (d, rim) in enumerate(cands))
        limit = min(rim + self._profile(d, lim["jump"], lim["falloff"], lim["slope"]) for d, rim in cands)
        dmin = min(d for d, _ in cands)
        h = max(base, self.mountains(x, z))
        n = cfg["noise"]
        wgt = smoothstep(0.0, 26.0, dmin)
        h += (fbm(x / n["scale"], z / n["scale"], self.seed, 4) * n["amp"]
              + fbm(x / n["fineScale"], z / n["fineScale"], self.seed + 101, 2) * n["fineAmp"]) * wgt
        h = min(h, limit)
        # Terrassen im Höhenfeld (terrace.mix, aus): Höhe auf Stufen ziehen (flache Absätze, steile Bänder)
        tr = cfg["terrace"]
        step = tr["step"]
        t = h / step
        f = t - math.floor(t)
        ht = step * (math.floor(t) + f ** tr["sharp"])
        snow = cfg["snowLine"][0]
        mix = tr["mix"] * (1 - smoothstep(snow - 20, snow + 40, h)) * smoothstep(0.0, 10.0, dmin)
        h = h + (ht - h) * mix
        # Unter den Säulen-Wänden (hinten, Ringe) bleibt das Gelände am Fuss der Wand, dahinter die Terrasse
        rho, phi = self.polar(x, z)
        h = min(h, self.wall_cap(rho, phi))
        h = max(h, min(self.plateau(rho, phi), limit + 40))
        # Rinnen der Fälle (vom Fall nach Norden ins Massiv)
        gd, gw, gl = cfg["falls"]["gully"]
        for f in self.falls:
            sd = _seg_dist(f[0], f[1], f[0] * 1.15, f[1] - gl, x, z)
            if sd < gw:
                h -= gd * (1 - sd / gw) * smoothstep(0.0, 12.0, dmin)
        # Enden ausblenden
        fa = cfg["fade"]
        k = 1 - smoothstep(fa[0], fa[1], abs(x))
        h = self.gy + (h - self.gy) * k
        res = (h, False)
        self._h[key] = res
        return res

    # -- Raster
    def grid(self):
        cfg = self.cfg
        cell = cfg["cell"]
        ex = cfg["extent"]
        xs = []
        x = ex[0]
        while x <= ex[1] + 1e-6:
            xs.append(x)
            x += cell
        zs = []
        z = -self.hd
        while z >= ex[2] - 1e-6:
            zs.append(z)
            z -= cell
        return xs, zs

    def heights(self):
        """Raster-Höhen (xs, zs, H, F) mit H[j][i] = Höhe, F[j][i] = frei. h(x, z) an den Rasterpunkten, dann
        geglättet (smooth { radius, passes }): jeder Fels-Punkt wird mit seinen Fels-Nachbarn gemittelt
        (Dreiecks-Gewichte radius + 1 - |k|, erst entlang x, dann entlang z), freie Punkte bleiben. So laufen
        Kanten, die schräg zum Raster liegen, als ruhige Hänge statt als Zacken; senkrechte Wände geben die
        Säulen-Wände (rock_shapes)."""
        if self._grid is not None:
            return self._grid
        xs, zs = self.grid()
        raw = [[self.height(x, z) for x in xs] for z in zs]
        H = [[v[0] for v in row] for row in raw]
        F = [[v[1] for v in row] for row in raw]
        sm = self.cfg["smooth"]
        r = int(sm["radius"])
        nx_, nz_ = len(xs), len(zs)
        for _ in range(int(sm["passes"])):
            for axis in (0, 1):
                out = [row[:] for row in H]
                for j in range(nz_):
                    for i in range(nx_):
                        if F[j][i]:
                            continue
                        s, wsum = 0.0, 0.0
                        for k in range(-r, r + 1):
                            ii, jj = (i + k, j) if axis == 0 else (i, j + k)
                            if 0 <= ii < nx_ and 0 <= jj < nz_ and not F[jj][ii]:
                                w = r + 1 - abs(k)
                                s += H[jj][ii] * w
                                wsum += w
                        out[j][i] = s / wsum
                H = out
        self._grid = (xs, zs, H, F)
        return self._grid

    def role_color(self, role, theme):
        mat = self.mats.get(role) or self.mats.get("rock")
        col = self.cols.get(mat)
        if col is None:
            col = theme.get("snow") if role == "cap" else theme.get("rock")
        return mat, tuple(col)

    def material_of(self, ym, ny, x, z):
        cfg = self.cfg
        sl = cfg["snowLine"]
        line = sl[0] + fbm(x / 70, z / 70, self.seed + 55, 2) * sl[1]
        if (ym > line and ny > 0.4) or ym > line + 70:
            return "cap"
        if ny > 0.8:
            return "ledge"
        if ny > 0.55 and ym < 60:
            return "scree"
        if cfg["bands"] <= 0:
            return "cliff"
        b = int(math.floor((ym + fbm(x / 40, z / 40, self.seed + 77, 2) * 5) / cfg["bands"]))
        return "band" if b % 3 == 2 else "cliff"

    def faces(self, theme, origin=(0.0, 0.0, 0.0), albedo=0.84):
        """Dreiecke des Höhenfelds (Welt), Liste wie detail_land: (Normale, Punkte, Farbe, Material)."""
        ox, oy, oz = origin
        xs, zs, Hs, Fs = self.heights()
        H = [[(Hs[j][i], Fs[j][i]) for i in range(len(xs))] for j in range(len(zs))]
        out = []
        cache = {}
        self.ledges = []
        for j in range(len(zs) - 1):
            for i in range(len(xs) - 1):
                q = [(xs[i], zs[j], H[j][i]), (xs[i + 1], zs[j], H[j][i + 1]), (xs[i + 1], zs[j + 1], H[j + 1][i + 1]),
                     (xs[i], zs[j + 1], H[j + 1][i])]
                if all(v[2][1] for v in q):
                    continue
                if all(v[2][0] <= self.gy + 0.25 for v in q):
                    continue
                pts = [(v[0], v[2][0], v[1]) for v in q]
                # Diagonale entlang des kleineren Höhen-Unterschieds (folgt Graten und Rinnen)
                if abs(pts[0][1] - pts[2][1]) <= abs(pts[1][1] - pts[3][1]):
                    tris = ((pts[0], pts[1], pts[2]), (pts[0], pts[2], pts[3]))
                else:
                    tris = ((pts[0], pts[1], pts[3]), (pts[1], pts[2], pts[3]))
                # Rolle je Zelle (beide Dreiecke gleich): mittlere Neigung und Höhe der Zelle, Mitte der Zelle
                normals = []
                for a, b, c in tris:
                    e1 = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
                    e2 = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
                    n = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
                    ln = math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2) or 1.0
                    normals.append((n[0] / ln, n[1] / ln, n[2] / ln))
                ny_cell = (abs(normals[0][1]) + abs(normals[1][1])) / 2
                y_cell = (pts[0][1] + pts[1][1] + pts[2][1] + pts[3][1]) / 4
                role = self.material_of(y_cell, ny_cell, (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2)
                for (a, b, c), n in zip(tris, normals):
                    tri = [a, b, c]
                    if n[1] < 0:
                        n = (-n[0], -n[1], -n[2])
                        tri = [a, c, b]
                    mx = (a[0] + b[0] + c[0]) / 3
                    my = (a[1] + b[1] + c[1]) / 3
                    mz = (a[2] + b[2] + c[2]) / 3
                    if role not in cache:
                        cache[role] = self.role_color(role, theme)
                    mat, col = cache[role]
                    jit = 1 + (hash01(int(mx * 3), int(mz * 3), self.seed + 5) - 0.5) * 0.08
                    colr = tuple(max(0.0, min(255.0, v * albedo * jit)) for v in col)
                    out.append((n, [(p[0] + ox, p[1] + oy, p[2] + oz) for p in tri], colr, mat))
                    if role == "ledge":
                        self.ledges.append((mx, my, mz, n[1]))
        return out

    # -- Bäume auf Absätzen
    def tree_spots(self):
        tc = self.cfg["trees"]
        snow = self.cfg["snowLine"][0]
        cands = []
        for (x, y, z, ny) in self.ledges:
            if ny < 0.9 or y < tc["minHeight"] or y > snow - tc["snowGap"]:
                continue
            cands.append((hash01(int(x), int(z), int(tc["seed"])), x, y, z))
        cands.sort()
        out = []
        for _, x, y, z in cands:
            if len(out) >= tc["count"]:
                break
            if any(math.hypot(x - a, z - b) < tc["spacing"] for a, _, b in out):
                continue
            if any(abs(x - f[0]) < 26 and z > f[1] - 110 for f in self.falls):
                continue
            out.append((x, y, z))
        return out

    # -- Felsen (Terrain): Säulen-Wände um die Tribüne und Findlinge neben dem Platz
    def _paths(self):
        """Wand-Linien: (Punkte [(x, z)], Höhen, Sockel, Art). Blick der Wand = links der Laufrichtung."""
        T = self.T
        st = self.cfg["strata"]
        top4 = self.tops[-1]
        back_h = top4 + st["backHeight"]
        paths = []
        # hinten: Bogen hinter der obersten Stufe (von West nach Ost), Wand schaut zur Mitte
        rw = self.r_back + 0.2
        n = max(2, int(math.ceil(2 * self.theta * rw / st["column"])))
        pts = []
        for i in range(n + 1):
            a = -self.theta + 2 * self.theta * i / n
            pts.append((self.cx + math.sin(a) * rw, self.cz - math.cos(a) * rw))
        paths.append((pts, [back_h] * len(pts), top4 - 1, "back"))
        # Seiten: entlang der Seitenlinie (aussen), von der Platz-Kante bis hinten
        side = self.mp["lobby"]["tribune"]["side"][0]
        for d in (-1, 1):
            a = d * self.theta
            r0 = (self.cz + self.hd + math.sin(self.theta) * side) / math.cos(self.theta)
            r1 = self.r_back + 6
            m = max(2, int(math.ceil((r1 - r0) / st["column"])))
            pts, hs = [], []
            for i in range(m + 1):
                r = r0 + (r1 - r0) * i / m
                x = self.cx + math.sin(a) * r + d * math.cos(self.theta) * side
                z = self.cz - math.cos(a) * r + math.sin(self.theta) * side
                pts.append((x, z))
                hs.append(self.wing[0][2] + (back_h - self.wing[0][2]) * (i / m) ** 1.4)
            if d > 0:
                pts, hs = pts[::-1], hs[::-1]
            paths.append((pts, hs, -4.0, "side"))
        # weitere Wände weiter oben (Ringe, gewellt, Enden flacher)
        for ri, (dist, height, half, wave) in enumerate(st.get("rings") or []):
            half = math.radians(half)
            r0 = self.r_back + dist
            n = max(2, int(math.ceil(2 * half * r0 / st["column"])))
            pts, hs = [], []
            for i in range(n + 1):
                a = -half + 2 * half * i / n
                r, hh = self.ring_rh(ri, a)
                pts.append((self.cx + math.sin(a) * r, self.cz - math.cos(a) * r))
                hs.append(hh)
            paths.append((pts, hs, None, "ring"))
        # neben dem Platz: Linie wing (gespiegelt), Wand schaut nach Süden
        for d in (-1, 1):
            pts = [(d * w[0], w[1]) for w in self.wing]
            hs = [w[2] for w in self.wing]
            if d < 0:
                pts, hs = pts[::-1], hs[::-1]
            paths.append((pts, hs, -4.0, "wing"))
        return paths

    def cut_faces(self):
        """Glatte Fels-Flächen hinter der obersten Stufe: [(Winkel, Breite, Höhe über der obersten Stufe)]."""
        out = []
        row = self.T["slots"][-1]
        for a, b, w, hh in self.cfg["strata"]["cutFaces"]:
            out.append(((row[int(a)]["angle"] + row[int(b)]["angle"]) / 2, w, hh))
        return out

    def _normal(self, kind, x, z, tx, tz):
        """Richtung in den Fels (weg vom freien Bereich) an einem Punkt der Wand-Linie."""
        nx, nz = tz, -tx
        if kind == "wing":
            if nz > 0:
                nx, nz = -nx, -nz
        elif kind in ("back", "ring"):
            rr = math.hypot(x - self.cx, z - self.cz)
            nx, nz = (x - self.cx) / rr, (z - self.cz) / rr
        else:
            _, phi_t = self.polar(x + nx * 6, z + nz * 6)
            if abs(phi_t) < self.theta:
                nx, nz = -nx, -nz
        return nx, nz

    @staticmethod
    def _along(pts, s):
        """Punkt auf der Linie pts bei Bogenlänge s: (x, z, tx, tz, Abschnitt, Anteil)."""
        for i in range(len(pts) - 1):
            (x0, z0), (x1, z1) = pts[i], pts[i + 1]
            ln = math.hypot(x1 - x0, z1 - z0)
            if s <= ln or i == len(pts) - 2:
                t = max(0.0, min(1.0, s / ln)) if ln > 1e-9 else 0.0
                return x0 + (x1 - x0) * t, z0 + (z1 - z0) * t, (x1 - x0) / max(ln, 1e-9), (z1 - z0) / max(ln, 1e-9), i, t
            s -= ln
        return pts[-1][0], pts[-1][1], 1.0, 0.0, len(pts) - 2, 1.0

    def terrace_falls(self):
        """Fälle über die Ring-Wände: [(Winkel, Ring, Breite, x, z, Richtung n, Oberkante, Fuss)]. Oberkante = Terrasse
        hinter der Wand (dort tritt das Wasser aus), Fuss = Gelände vor der Wand."""
        st = self.cfg["strata"]
        out = []
        for fa, ri, w in self.cfg["falls"].get("terrace") or []:
            ri = int(ri) - 1
            a = math.radians(fa)
            r, hh = self.ring_rh(ri, a)
            nx, nz = math.sin(a), -math.cos(a)
            x, z = self.cx + nx * r, self.cz + nz * r
            top = hh - st["plateau"][2] - 1.5
            foot = self.height(x - nx * 8, z - nz * 8)[0]
            out.append((a, ri, w, x, z, nx, nz, top, foot))
        return out

    def rock_shapes(self):
        """Felsen als Terrain: [(Form, CFrame, Grösse, Rolle)] (lokal). Form Block (FillBlock), Ball (FillBall,
        Grösse = Durchmesser) oder Cylinder (FillCylinder, Achse = Y des CFrame, Grösse (Durchmesser, Höhe,
        Durchmesser)). Hinten, an den Seiten und in den Ringen: senkrechte Säulen mit runder Kuppe (Breite, Vorsprung
        und Höhe je Säule verschieden), dahinter eine Füllung bis zur Terrasse. Neben dem Platz: Findlinge
        (gestapelte Kugeln) vor Felsklippen, hinter den Fällen eine glatte Wand, aussen verstreute Findlinge auf dem
        Hang."""
        bo = self.cfg["boulders"]
        cuts = self.cut_faces()
        tfalls = self.terrace_falls()
        self.strata_ledges = []
        top4 = self.tops[-1]
        seed = self.seed
        out = []
        for pi, (pts, hs, base, kind) in enumerate(self._paths()):
            total = sum(math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]) for i in range(len(pts) - 1))
            self._pillar_row(out, pi, pts, hs, base, kind, total, cuts, tfalls)
            if kind == "wing":
                self._boulder_line(out, pi, pts, hs, total)
        # Glatte Fels-Flächen (Stollen, Ausgrabung): Platte vor den Säulen
        for ca, cw, ch in cuts:
            rc = self.r_back + 0.2 + 3.0
            x, z = self.cx + math.sin(ca) * rc, self.cz - math.cos(ca) * rc
            out.append(("Block", CF.new(x, (top4 - 1 + top4 + ch) / 2, z) * CF.angles(0, math.atan2(-math.sin(ca), math.cos(ca)), 0),
                        (cw, ch + 1, 6.0), "cliff"))
        # Findlinge aussen auf dem Hang (flach auslaufend)
        sc_ = bo["scatter"]
        for d in (-1, 1):
            for k in range(int(sc_["count"])):
                h1, h2, h3 = (hash01(k, 7 + q + (3 if d > 0 else 0), seed + 600) for q in range(3))
                ax = sc_["x"][0] + (sc_["x"][1] - sc_["x"][0]) * h1
                x = d * ax
                z = self.edge_z(x) - 8 - sc_["depth"] * h2
                h, free = self.height(x, z)
                if free:
                    continue
                f = (ax - sc_["x"][0]) / (sc_["x"][1] - sc_["x"][0])
                r = (bo["radius"][1] + (bo["radius"][0] - bo["radius"][1]) * f) * (0.7 + 0.6 * h3)
                r = self._ball_room(x, z, r)
                if r < 3:
                    continue
                out.append(("Ball", CF.new(x, h - r * 0.35, z), (2 * r, 2 * r, 2 * r), "boulder"))
        return out

    def _pillar_row(self, out, pi, pts, hs, base, kind, total, cuts, tfalls):
        """Säulen entlang einer Wand-Linie (Zylinder, Kuppe, Füllung dahinter). Linie wing: Felsklippen hinter den
        Findlingen (um boulders.cliffBack zurück, Krone + cliffRise), nicht hinter den Fällen und nicht in der
        Tribüne."""
        st = self.cfg["strata"]
        pc = st["pillars"]
        bo = self.cfg["boulders"]
        gw = self.grotto[0] + 2
        top4 = self.tops[-1]
        seed = self.seed
        ri = pi - 3
        sc = pc["ringScale"] if kind == "ring" else 1.0
        s, k = 0.0, 0
        while s < total - 1.0:
            h1, h2, h3, h4 = (hash01(pi, 4 * k + q, seed + 500) for q in range(4))
            dia = (pc["width"][0] + (pc["width"][1] - pc["width"][0]) * h1) * sc
            r = dia / 2
            x, z, tx, tz, i, t = self._along(pts, min(total, s + r))
            nx, nz = self._normal(kind, x, z, tx, tz)
            crown = hs[i] + (hs[i + 1] - hs[i]) * t + (h3 - 0.5) * 2 * pc["vary"] + fbm(s / 45, pi * 3.7, seed + 401, 2) * pc["wave"]
            off = pc["offset"][0] + (pc["offset"][1] - pc["offset"][0]) * h2
            rho, phi = self.polar(x, z)
            lat = abs(rho * math.sin(phi))
            y_base = base
            dep = st["depth"]
            fill_top = None
            skip = False
            if kind == "back":
                y_base = top4 - 1
                for ca, cw, ch in cuts:
                    if abs(phi - ca) * rho < cw / 2 + r:
                        off = 2.0
                        crown = max(crown, top4 + ch + r * 0.6)
                if lat < gw / 2 + r:
                    # Grotte: Säulen erst über dem Sturz, Füllung über die ganze Tiefe der Grotte
                    y_base = top4 + st["lintel"]
                    crown = max(crown, y_base + dia + 2)
                    dep = self.cfg["grotto"][1] + 6
            elif kind == "ring":
                y_base = self.height(x - nx * 4, z - nz * 4)[0] - 6
                for fa, fri, fw, *rest in tfalls:
                    if fri == ri and abs(phi - fa) * rho < fw / 2 + r:
                        # Kerbe für den Fall: Säule bündig, Kuppe auf Höhe der Terrasse dahinter
                        off = 0.0
                        crown = rest[4] - 0.5
                        fill_top = crown - 1.0
            elif kind == "wing":
                off += bo["cliffBack"]
                crown += bo["cliffRise"]
                if any(abs(x - f[0]) < f[2] / 2 + 6 + r for f in self.falls):
                    skip = True
                elif self._ball_room(x + nx * (r + off), z + nz * (r + off), r) < r:
                    skip = True
            if not skip:
                cx_, cz_ = x + nx * (r + off), z + nz * (r + off)
                role = "band" if h4 < pc["bandShare"] else "cliff"
                y_ball = crown - r
                if y_ball > y_base + 1.0:
                    out.append(("Cylinder", CF.new(cx_, (y_base + y_ball) / 2, cz_), (dia, y_ball - y_base, dia), role))
                out.append(("Ball", CF.new(cx_, max(y_ball, y_base + r * 0.5), cz_), (dia, dia, dia), role))
                # Füllung dahinter (bis zur Tiefe der Wand), etwas unter der Kuppe
                ln = dep - (r + off)
                ftop = fill_top if fill_top is not None else crown - r * pc["fill"]
                if ln > 2 and ftop > y_base + 2:
                    yaw = math.atan2(-nx, -nz)
                    mid = r + off + ln / 2
                    out.append(("Block", CF.new(x + nx * mid, (y_base + ftop) / 2, z + nz * mid) * CF.angles(0, yaw, 0),
                                (dia * 0.92, ftop - y_base, ln), "cliff"))
                # Platz für Bäume auf der Terrasse hinter der Wand
                if kind in ("back", "ring") and h2 < st["trees"]["share"]:
                    dd = st["depth"] + 6 + 14 * h3
                    self.strata_ledges.append((x + nx * dd, z + nz * dd))
            s += dia * (1 - pc["overlap"])
            k += 1

    def _ball_room(self, x, z, r):
        """Radius so kürzen, dass ein Findling nicht in die Tribüne, in ein Becken oder auf den Platz ragt."""
        cands = self.free_dist(x, z)
        ds = min(cands[1][0], min((c[0] for c in cands[3:]), default=1e9))
        dp = self.edge_z(x) - z if abs(x) <= self.hw + 4 else 1e9
        return min(r, ds - 2.0, dp + r * 0.3 if dp < 1e8 else 1e9)

    def _boulder_line(self, out, pi, pts, hs, total):
        """Findlinge entlang der Linie wing (gestapelt bis zur Höhe der Linie), hinter den Fällen glatte Wand."""
        bo = self.cfg["boulders"]
        seed = self.seed
        st = self.cfg["strata"]
        for fx, fz, w, top in self.falls:
            if (fx < 0) != (pts[0][0] < 0):
                continue
            out.append(("Block", CF.new(fx, (top - 4) / 2 + 0.5, fz - st["depth"] / 2), (w + 10, top + 3, st["depth"]), "cliff"))
        s, k = 0.0, 0
        while s < total - 1.0:
            h1, h2, h3 = (hash01(pi, 3 * k + q, seed + 700) for q in range(3))
            x, z, tx, tz, i, t = self._along(pts, s)
            hgt = hs[i] + (hs[i + 1] - hs[i]) * t
            R = max(bo["radius"][0], min(bo["radius"][1], hgt * 0.45)) * (0.8 + 0.4 * h1)
            step = R * bo["spacing"]
            if any(abs(x - f[0]) < f[2] / 2 + 6 + R * 0.4 for f in self.falls):
                s += step
                k += 1
                continue
            nx, nz = self._normal("wing", x, z, tx, tz)
            y_top, back = self.gy - 2.0, 0.0
            j = 0
            while y_top < hgt - 4 and j < 3:
                r = R * 0.74 ** j
                if j > 0:
                    back += r * (0.55 + 0.3 * h2)
                bx, bz = x + nx * (r + back), z + nz * (r + back)
                r2 = self._ball_room(bx, bz, r)
                if r2 < 3:
                    break
                cy = y_top + r2 * 0.5
                out.append(("Ball", CF.new(bx, cy, bz), (2 * r2, 2 * r2, 2 * r2), "boulder" if (j + k) % 4 else "scree"))
                y_top = cy + r2
                j += 1
            s += step * (0.85 + 0.3 * h3)
            k += 1

    def ring_rh(self, ri, a):
        """Ring ri der Felswände beim Winkel a: (Radius, Höhe der Oberkante)."""
        st = self.cfg["strata"]
        dist, height, half, wave = st["rings"][ri]
        half = math.radians(half)
        r = self.r_back + dist + fbm(a * 3.1 + ri * 5, ri * 1.7, self.seed + 333, 2) * wave
        e = min(1.0, abs(a) / half)
        k = 1 - smoothstep(1 - st["taper"], 1.0, e) * 0.55
        return r, height * k

    def wall_cap(self, rho, phi):
        """Höchste Gelände-Höhe unter den Säulen-Wänden hinten und in den Ringen (0 <= Abstand hinter der Wand <
        strata.depth): Fuss der Wand + 2, so steht die Wand auf dem Gelände davor. Fuss hinten = oberste Stufe - 1,
        Ring = Höhe 4 vor dem Ring - 6 (wie rock_shapes)."""
        st = self.cfg["strata"]
        dep = st["depth"]
        cap = 1e9
        if abs(phi) <= self.theta and 0.0 <= rho - (self.r_back + 0.2) < dep:
            cap = self.tops[-1] + 1.0
        for ri, ring in enumerate(st.get("rings") or []):
            if abs(phi) > math.radians(ring[2]):
                continue
            r, _ = self.ring_rh(ri, phi)
            if 0.0 <= rho - r < dep:
                fx, fz = self.cx + math.sin(phi) * (r - 4), self.cz - math.cos(phi) * (r - 4)
                cap = min(cap, self.height(fx, fz)[0] - 4.0)
        return cap

    def plateau(self, rho, phi):
        """Terrasse hinter jeder Säulen-Wand: das Gelände liegt dort drop unter der Oberkante (die Kuppen schauen
        heraus), dahinter fällt es mit plateau.fall ab, bis das Massiv wieder höher ist. Ergibt gestufte Absätze."""
        st = self.cfg["strata"]
        pw, fall, drop = st["plateau"]
        best = -1e9
        walls = [(self.r_back + 0.2, self.tops[-1] + st["backHeight"], self.theta)]
        for ri, ring in enumerate(st.get("rings") or []):
            r, hh = self.ring_rh(ri, phi)
            walls.append((r, hh, math.radians(ring[2])))
        for r, hh, half in walls:
            d = rho - r
            if d < st["depth"]:
                continue
            w = 1 - smoothstep(half - 0.05, half + 0.02, abs(phi))
            if w <= 0:
                continue
            y = hh - drop - 1.5 - max(0.0, d - pw) * fall
            best = max(best, self.gy + (y - self.gy) * w)
        return best

    def strata_tree_spots(self):
        """Bäume auf den Terrassen hinter den Säulen-Wänden (nach rock_shapes)."""
        tc = self.cfg["strata"]["trees"]
        snow = self.cfg["snowLine"][0]
        cands = []
        for x, z in getattr(self, "strata_ledges", []):
            y, free = self.height(x, z)
            if free or y > snow - 30:
                continue
            cands.append((hash01(int(x), int(z), 97), x, y, z))
        cands.sort()
        out = []
        for _, x, y, z in cands:
            if len(out) >= tc["count"]:
                break
            if any(math.hypot(x - a, z - b) < tc["spacing"] for a, _, b in out):
                continue
            if any(abs(x - f[0]) < 20 and z > f[1] - 40 for f in self.falls):
                continue
            out.append((x, y, z))
        return out
