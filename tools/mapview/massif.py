"""massif.py - Bergmassiv hinter der Eier-Tribüne (Design B "In den Berg gehauen", Entwurf 09.12.2026).

Quelle: Config/MapLook/Land.luau `massif` (Werte) und Map.getLayout().tribune (Lage der Tribüne). Port-Ziel:
Regions/LandDetail/Massif.luau (Terrain:WriteVoxels über das Raster, Materialien je Voxel, gleiche Rechnung).

Höhenfeld h(x, z) (lokal, +X Osten, -Z Norden):
  1. Felswand: Abstand d zum freien Bereich (Platz, Vorplatz und Tribüne, Grotte, Becken). Rand-Höhe am freien
     Bereich (Seiten: Stufe + rim, hinten: oberste Stufe, Platz: plazaRim), dann steiles Profil
     jump × (1 - e^(-d / falloff)) + slope × d, oben begrenzt auf cliff.cap.
  2. Gipfel und Grate (peaks, ridges) mit verbogenem Raster (warp), Form (1 - t)^peakShape; im Kessel um die
     Tribüne (basin) ausgeblendet (dort liegen die Felsbänder).
  3. h = max(1, 2) + Rauschen, nahe am Rand begrenzt (limit), Felsbänder (terrace), an den Enden ausgeblendet.
  4. Terrassen: unter den Felsbändern (hinten, Ringe) bleibt das Gelände am Fuss der Wand (wall_cap), dahinter
     liegt es auf Höhe der Oberkante (plateau), Rinnen der Fälle (gully) werden ausgehoben.
  5. Raster (heights): h an den Rasterpunkten, geglättet (smooth), freie Punkte bleiben.
Python zeichnet das Höhenfeld als Dreiecke (Teil "Mesh", zählt nicht). Material je Zelle nach mittlerer Neigung und
  Höhe: cap (über der Schneegrenze), ledge (flach), scree (mässig steil, tief), sonst cliff (bands > 0: cliff/band im
  Wechsel nach Höhe).
Felsbänder (strata_blocks): senkrechte Wände aus gedrehten Blöcken (Säulen × Bänder, mit Rücksprung, Absätzen und
Überhängen je Wand und Band durchgehend); in Luau Terrain:FillBlock(cframe, size, material). In Python Teile mit
extra.terrain (zählen nicht). Landschafts-Polish 09.12.2026: ruhiges, geglättetes Höhenfeld, gestaffelte Gipfel.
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
        for px, pz, h, r in self.peaks:
            t = math.hypot(wx - px, wz - pz) / r
            if t < 1:
                best = max(best, h * (1 - t) ** k)
        for a, b, width in self.ridges:
            ax, az, ha, _ = self.peaks[a]
            bx, bz, hb, _ = self.peaks[b]
            dx, dz = bx - ax, bz - az
            ll = dx * dx + dz * dz
            u = max(0.0, min(1.0, ((wx - ax) * dx + (wz - az) * dz) / ll))
            s = math.hypot(wx - (ax + dx * u), wz - (az + dz * u))
            if s < width:
                hh = (ha + (hb - ha) * u) * (0.8 + 0.2 * abs(2 * u - 1))
                best = max(best, hh * (1 - s / width) ** 1.3)
        # Kessel um die Tribüne (Felsbänder hinten und Ringe): dort keine Gipfel, sie steigen erst dahinter auf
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
        # Tribüne und Grotte (Index 1, 2): die ersten shift Studs bleiben auf Rand-Höhe (dort stehen die Felsbänder),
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
        # Felsbänder: Höhe auf Stufen ziehen (flache Absätze, steile Bänder)
        tr = cfg["terrace"]
        step = tr["step"]
        t = h / step
        f = t - math.floor(t)
        ht = step * (math.floor(t) + f ** tr["sharp"])
        snow = cfg["snowLine"][0]
        mix = tr["mix"] * (1 - smoothstep(snow - 20, snow + 40, h)) * smoothstep(0.0, 10.0, dmin)
        h = h + (ht - h) * mix
        # Unter den Felsbändern (hinten, Ringe) bleibt das Gelände am Fuss der Wand, dahinter die Terrasse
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
        Felsbänder (strata_blocks)."""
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

    # -- Felsbänder (Terrain:FillBlock): senkrechte Wand um die Tribüne und am Fuss neben dem Platz
    def band_edges(self):
        st = self.cfg["strata"]
        out = [-4.0]
        i = 0
        while out[-1] < 420:
            t = st["thickness"]
            out.append(out[-1] + t[0] + (t[1] - t[0]) * hash01(i, 3, self.seed + 211))
            i += 1
        return out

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
        # weitere Ringe weiter oben (gewellt, Enden flacher)
        for ri, (dist, height, half, wave) in enumerate(st.get("rings") or []):
            half = math.radians(half)
            r0 = self.r_back + dist
            n = max(2, int(math.ceil(2 * half * r0 / (st["column"] * 1.3))))
            pts, hs = [], []
            for i in range(n + 1):
                a = -half + 2 * half * i / n
                r, hh = self.ring_rh(ri, a)
                pts.append((self.cx + math.sin(a) * r, self.cz - math.cos(a) * r))
                hs.append(hh)
            paths.append((pts, hs, None, "ring"))
        # neben dem Platz: Linie wing (gespiegelt), Wand schaut nach Süden
        for d in (-1, 1):
            pts, hs = [], []
            for w in self.wing:
                pts.append((d * w[0], w[1]))
                hs.append(w[2])
            # unterteilen
            fine_p, fine_h = [], []
            for i in range(len(pts) - 1):
                (x0, z0), (x1, z1) = pts[i], pts[i + 1]
                ln = math.hypot(x1 - x0, z1 - z0)
                k = max(1, int(math.ceil(ln / st["column"])))
                for j in range(k):
                    t = j / k
                    fine_p.append((x0 + (x1 - x0) * t, z0 + (z1 - z0) * t))
                    fine_h.append(hs[i] + (hs[i + 1] - hs[i]) * t)
            fine_p.append(pts[-1])
            fine_h.append(hs[-1])
            if d < 0:
                fine_p, fine_h = fine_p[::-1], fine_h[::-1]
            paths.append((fine_p, fine_h, -4.0, "wing"))
        return paths

    def cut_faces(self):
        """Glatte Fels-Flächen hinter der obersten Stufe: [(Winkel, Breite, Bänder)]."""
        out = []
        row = self.T["slots"][-1]
        for a, b, w, nb in self.cfg["strata"]["cutFaces"]:
            out.append(((row[int(a)]["angle"] + row[int(b)]["angle"]) / 2, w, int(nb)))
        return out

    def strata_blocks(self):
        """Blöcke der Felsbänder: [(CFrame, Grösse, Rolle)] (lokal). Terrain:FillBlock in Luau."""
        st = self.cfg["strata"]
        edges = self.band_edges()
        cuts = self.cut_faces()
        self.strata_ledges = []
        gw = self.grotto[0] + 2
        out = []
        top4 = self.tops[-1]
        for pi, (pts, hs, base, kind) in enumerate(self._paths()):
            for i in range(len(pts) - 1):
                (x0, z0), (x1, z1) = pts[i], pts[i + 1]
                seg = math.hypot(x1 - x0, z1 - z0)
                if seg < 0.5:
                    continue
                tx, tz = (x1 - x0) / seg, (z1 - z0) / seg
                nx, nz = tz, -tx  # nach hinten (weg vom freien Bereich), Wand schaut nach -n
                mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
                if kind == "wing":
                    if nz > 0:
                        nx, nz = -nx, -nz
                elif kind in ("back", "ring"):
                    rr = math.hypot(mx - self.cx, mz - self.cz)
                    nx, nz = (mx - self.cx) / rr, (mz - self.cz) / rr
                else:
                    # Seite: weg von der Tribüne
                    _, phi_t = self.polar(mx + nx * 6, mz + nz * 6)
                    if abs(phi_t) < self.theta:
                        nx, nz = -nx, -nz
                height = (hs[i] + hs[i + 1]) / 2
                rho, phi = self.polar(mx, mz)
                lat = abs(rho * math.sin(phi))
                cut = None
                if kind == "back":
                    for ca, cw, nb in cuts:
                        if abs(phi - ca) * rho < cw / 2:
                            cut = nb
                in_grotto = kind == "back" and lat < gw / 2 + 4
                if kind == "wing" and any(abs(mx - f[0]) < f[2] + 4 for f in self.falls):
                    cut = 99  # hinter dem Fall: glatte Wand ohne Rücksprung
                yaw = math.atan2(-nx, -nz)
                cid = pi * 1000 + i
                sb = 0.0
                y_base = base
                if kind == "back":
                    y_base = top4 - 1
                elif kind == "ring":
                    # Sockel: Höhenfeld vor dem Ring (die Bänder stehen auf dem Hang)
                    y_base = self.height(mx - nx * 4, mz - nz * 4)[0] - 6
                b0 = 0
                while edges[b0 + 1] <= y_base + 0.5:
                    b0 += 1
                j = 0
                bi = b0
                carry = None  # Unterkante eines zu dünnen untersten Stücks (geht ins nächste Band)
                h_col = height + (hash01(cid, 1, self.seed) - 0.5) * 2 * st["jitter"][1]
                while bi < len(edges) - 1:
                    y0 = max(edges[bi], y_base) if carry is None else carry
                    y1 = min(edges[bi + 1], h_col)
                    if y1 - y0 < 2.0:
                        if j == 0 and carry is None and edges[bi + 1] < h_col:
                            carry = y0
                            bi += 1
                            continue
                        break
                    carry = None
                    flat = cut is not None and j < cut
                    if j > 0 and not flat:
                        add = st["setback"][0] + (st["setback"][1] - st["setback"][0]) * hash01(bi, 5, self.seed + 3)
                        if hash01(pi, 20 + bi, self.seed) < st["ledge"][0]:
                            add += st["ledge"][1]
                            # breiter Absatz: Platz für einen Baum
                            if kind in ("back", "ring", "wing") and y0 > 40:
                                lx = mx + nx * (sb + add / 2)
                                lz = mz + nz * (sb + add / 2)
                                self.strata_ledges.append((lx, y0, lz, add))
                        if hash01(pi, 60 + bi, self.seed) < st["overhang"][0] and y0 > self.tier_top(rho) + 10:
                            add = -st["overhang"][1]
                        sb += add
                    jf = 0.0 if flat else (hash01(cid, 30 + j, self.seed) - 0.5) * 2 * st["jitter"][0]
                    front = max(0.0, sb + jf) if j == 0 else sb + jf
                    if in_grotto and y0 < top4 + 30 + 10:
                        bi += 1
                        j += 1
                        continue
                    dep = st["depth"]
                    if kind == "wing":
                        dep = self._clip_depth(mx, mz, tx, tz, nx, nz, seg, front, dep)
                        if dep < 2:
                            bi += 1
                            j += 1
                            continue
                    cxp = mx + nx * (front + dep / 2)
                    czp = mz + nz * (front + dep / 2)
                    yj = 0.0 if flat else math.radians((hash01(cid, 40 + j, self.seed) - 0.5) * 2 * st["jitter"][1])
                    rl = 0.0 if flat else math.radians((hash01(cid, 50 + j, self.seed) - 0.5) * 2 * st["jitter"][2])
                    cf = CF.new(cxp, (y0 + y1) / 2, czp) * CF.angles(0, yaw + yj, 0) * CF.angles(0, 0, rl)
                    role = "band" if bi % 3 == 1 else ("scree" if bi % 5 == 3 else "cliff")
                    out.append((cf, (seg + 3.0, y1 - y0, dep), role))
                    bi += 1
                    j += 1
        return out

    def _clip_depth(self, mx, mz, tx, tz, nx, nz, seg, front, dep):
        """Tiefe eines Blocks so kürzen, dass er nicht in die Tribüne ragt (Ecken und Mitte geprüft)."""
        while dep >= 2:
            ok = True
            for u in (-0.5, 0.0, 0.5):
                for v in (front, front + dep / 2, front + dep):
                    x = mx + tx * (seg + 3) * u + nx * v
                    z = mz + tz * (seg + 3) * u + nz * v
                    rho, phi = self.polar(x, z)
                    if abs(phi) < self.theta + 2.5 / max(rho, 1) and rho < self.r_out + 4:
                        ok = False
            if ok:
                return dep
            dep -= 4
        return 0

    def ring_rh(self, ri, a):
        """Ring ri der Felsbänder beim Winkel a: (Radius, Höhe der Oberkante)."""
        st = self.cfg["strata"]
        dist, height, half, wave = st["rings"][ri]
        half = math.radians(half)
        r = self.r_back + dist + fbm(a * 3.1 + ri * 5, ri * 1.7, self.seed + 333, 2) * wave
        e = min(1.0, abs(a) / half)
        k = 1 - smoothstep(1 - st["taper"], 1.0, e) * 0.55
        return r, height * k + fbm(a * 7 + ri, 3.3, self.seed + 334, 2) * st["ringNoise"]

    def wall_cap(self, rho, phi):
        """Höchste Gelände-Höhe unter den Felsbändern hinten und in den Ringen (0 <= Abstand hinter der Wand <
        strata.depth): Fuss der Wand + 2, so liegt das Gelände dort ganz im untersten Band (keine Zacken zwischen
        den Bändern). Fuss hinten = oberste Stufe - 1, Ring = Höhe 4 vor dem Ring - 6 (wie strata_blocks)."""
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
        """Absatz hinter jeder Wand der Felsbänder: das Gelände liegt dort auf Höhe der Oberkante (Terrasse),
        dahinter fällt es mit plateau.fall ab, bis das Massiv wieder höher ist. Ergibt Fels-Stufen statt Mauern."""
        st = self.cfg["strata"]
        pw, fall = st["plateau"]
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
            y = hh - 1.5 - max(0.0, d - pw) * fall
            best = max(best, self.gy + (y - self.gy) * w)
        return best

    def strata_tree_spots(self):
        """Bäume auf breiten Absätzen der Felsbänder (nach strata_blocks)."""
        tc = self.cfg["strata"]["trees"]
        snow = self.cfg["snowLine"][0]
        cands = sorted(((hash01(int(x), int(z), 97), x, y, z) for x, y, z, w in getattr(self, "strata_ledges", [])
                        if y < snow - 30 and not self.height(x, z)[1]))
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
