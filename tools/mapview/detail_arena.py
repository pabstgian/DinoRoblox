"""detail_arena.py - Python-Nachbau der Riesen-Arena (Stufe B): Regions/Arena.luau und Regions/ArenaDetail/*.

Gleiche Reihenfolge, gleiche Masse und gleiche Zufallsfolge (Park-Miller) wie Luau, damit die Bilder und die
Teile-Zählung zum Spiel passen. Werte: Config/Map.luau (arena, Layout) und Config/MapLook/Arena.luau (Aussehen).

scene.py ruft build_arena(scene, ctx). Nur für die Bilder (nicht im Spiel):
  scene.arena_type   "Land" (Standard), "Wasser" oder "Luft": die anderen Schichten sind ausgeblendet
  scene.arena_lights True = Flutlicht an (Lampen Neon), Standard False

Eigene Kontroll-Bilder (Ordner frei wählbar):
    "$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/detail_arena.py --out <Ordner> [Ansicht ...]
    ... detail_arena.py --count        # Teile je Zeitalter
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import mapcfg  # noqa: E402
from geom import CF, v_cross  # noqa: E402

LOOK_PATH = os.path.join(mapcfg.CFG, "MapLook", "Arena.luau")
_LOOK = None

WHITE = (255.0, 255.0, 255.0)
BLACK = (0.0, 0.0, 0.0)
PI = math.pi


def look() -> dict:
    global _LOOK
    if _LOOK is None:
        _LOOK = mapcfg.load_fields(LOOK_PATH, "ArenaLook")
    return _LOOK


# ---------------------------------------------------------------------------
# Util (Port von ArenaDetail/Util.luau)
# ---------------------------------------------------------------------------

class Rng:
    """Park-Miller (16807, 2^31 - 1). In Luau exakt gleich (alle Zwischenwerte < 2^53)."""

    def __init__(self, seed):
        s = int(math.floor(seed)) % 2147483647
        if s <= 0:
            s += 2147483646
        self.state = s

    def next(self):
        self.state = (self.state * 16807) % 2147483647
        return (self.state - 1) / 2147483646

    def range(self, a, b):
        return a + (b - a) * self.next()

    def pick(self, lst):
        i = int(math.floor(self.next() * len(lst)))
        return lst[min(i, len(lst) - 1)]

    def int(self, a, b):
        """Util.int: ganze Zahl a..b (beide eingeschlossen), ein Zug."""
        a, b = int(a), int(b)
        return min(b, a + int(math.floor(self.next() * (b - a + 1))))


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def tone(c, t):
    """t > 0 heller (zu Weiss), t < 0 dunkler (zu Schwarz)."""
    if t >= 0:
        return lerp(c, WHITE, t)
    return lerp(c, BLACK, -t)


def from_axes(pos, xv, yv):
    """CFrame.fromMatrix(pos, xv, yv)."""
    zv = v_cross(xv, yv)
    return CF((xv[0], yv[0], zv[0], xv[1], yv[1], zv[1], xv[2], yv[2], zv[2]), pos)


def vertical(x, y0, y1, z):
    """Zylinder mit senkrechter Achse von y0 bis y1 (Mitte x, z)."""
    return CF.new(x, (y0 + y1) / 2, z) * CF.angles(0, 0, PI / 2)


class Kit:
    """Gemeinsame Werte aller Arena-Bauteile (Port von Util.kit)."""

    def __init__(self, scene, ctx):
        cfg = scene.cfg
        self.scene = scene
        self.ctx = ctx
        self.cfg = cfg
        self.a = cfg["arena"]
        self.A = scene.layout["arena"]
        self.G = scene.layout["glass"]
        self.look = look()
        th = scene.theme
        self.th = th
        age = scene.age["id"]
        self.age = age
        ac = self.look["ages"].get(age) or {}
        self.sand = th["sand"]
        self.concrete = th["concrete"]
        self.wood = th["wood"]
        self.rock = th["rock"]
        self.stone = th["stone"]
        self.metal = th.get("metal") or (110, 113, 128)
        self.water = th.get("water") or (57, 196, 255)
        self.trunk = th.get("trunk") or tone(self.wood, -0.3)
        self.banner = ac.get("banner") or th.get("accent") or (255, 182, 39)
        self.trim = ac.get("trim") or (255, 255, 255)
        self.ac = ac
        self.line = ac.get("line") or self.look.get("line") or (255, 255, 255)
        self.joint = ac.get("joint")
        self.sand_alt = th.get("sandAlt") or tone(th["sand"], -0.15)
        self.lava = th.get("lava") or th.get("glow") or (255, 106, 26)
        self.ice = th.get("ice") or (168, 220, 244)
        self.m_sand = th.get("matSand") or "Sand"
        self.m_conc = th.get("matConcrete") or "Concrete"
        self.m_wood = th.get("matWood") or "Wood"
        self.m_rock = th.get("matRock") or "Rock"
        self.floor_mats = self.look["floorMaterials"].get(age) or ["Sand", "Ground", "Sandstone"]
        self.seed = self.look["seed"]
        self.ground = cfg["backdrop"]["groundY"]
        self.y = self.A["floorY"]
        self.c = self.A["center"]
        self.wt = self.a["wallThickness"]
        self.top = self.A["wallTop"]
        self.lights = bool(getattr(scene, "arena_lights", False))
        self.kind = getattr(scene, "arena_type", None) or self.look["types"]["default"]
        names = ["Glass", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest"]
        poly = self.A["polygon"]
        self.poly_edges = []
        for i in range(len(poly)):
            p, q = poly[i], poly[(i + 1) % len(poly)]
            dx, dz = q["x"] - p["x"], q["z"] - p["z"]
            ln = math.hypot(dx, dz)
            self.poly_edges.append({"name": names[i], "a": p, "b": q, "length": ln, "dx": dx / ln, "dz": dz / ln})

    def edge(self, name):
        for e in self.A["edges"]:
            if e["name"] == name:
                return e
        return None


def P(ctx, name, cf, size, color, mat="SmoothPlastic", tr=0.0, shadow=False, shape="Block", reflectance=0.0, **extra):
    """Util.part: Deko-Teil (Standard ohne Kollision, ohne Schatten)."""
    p = ctx.part(name, cf, size, color, material=mat, transparency=tr, shadow=shadow, shape=shape, **extra)
    if reflectance:
        p.reflectance = reflectance
    return p


def strip(ctx, name, ax, az, bx, bz, off, thick, y0, y1, color, extra=0.0, **kw):
    """Util.strip (wie Blocks.along): Quader von a nach b, `off` senkrecht (positiv = nach (dz, -dx))."""
    dx, dz = bx - ax, bz - az
    ln = math.hypot(dx, dz)
    if ln <= 0.01 or y1 - y0 <= 0.01:
        return None
    ux, uz = dx / ln, dz / ln
    cx = (ax + bx) / 2 + uz * off
    cz = (az + bz) / 2 - ux * off
    cf = CF.new(cx, (y0 + y1) / 2, cz) * CF.angles(0, math.atan2(-uz, ux), 0)
    return P(ctx, name, cf, (ln + extra, y1 - y0, thick), color, **kw)


def edge_cf(e, s, y=0.0, off=0.0):
    """Rahmen auf der Kante bei Abstand s ab a: lokal -Z zeigt in die Arena, +Z nach aussen, X entlang der Kante."""
    x = e["a"]["x"] + e["dx"] * s + e["dz"] * off
    z = e["a"]["z"] + e["dz"] * s - e["dx"] * off
    return CF.new(x, y, z) * CF.angles(0, math.atan2(-e["dz"], e["dx"]) + PI, 0)


def inside(K, x, z, margin):
    for e in K.poly_edges:
        if (x - e["a"]["x"]) * (-e["dz"]) + (z - e["a"]["z"]) * e["dx"] < margin:
            return False
    return True


def random_point(K, rng, margin, clear):
    inner = K.A["inner"]
    c = K.c
    x, z = c["x"], c["z"]
    for _ in range(30):
        px = rng.range(inner["xMin"], inner["xMax"])
        pz = rng.range(inner["zMin"], inner["zMax"])
        if inside(K, px, pz, margin) and math.hypot(px - c["x"], pz - c["z"]) >= clear:
            return px, pz
    return x, z


def disc(ctx, name, x, z, d, y0, y1, color, mat="SmoothPlastic", **kw):
    return P(ctx, name, vertical(x, y0, y1, z), (y1 - y0, d, d), color, mat=mat, shape="Cylinder", **kw)


def rock(ctx, name, x, y, z, s, h, yaw, tilt, color, mat, **kw):
    cf = CF.new(x, y, z) * CF.angles(tilt, yaw, -tilt * 0.6)
    return P(ctx, name, cf, (s, h, s * 0.8), color, mat=mat, mesh=name, **kw)


def craters_of(K):
    """Util.craters: Map.arena.craters plus floor.craterExtra."""
    return list(K.a["craters"]) + list(K.look["floor"]["craterExtra"])


def clear_of_marks(K, x, z, pad):
    """Util.clearOfMarks: Abstand zu Kratern (0.8 × Durchmesser + pad) und Start-Linien."""
    c = K.c
    for k in craters_of(K):
        if math.hypot(x - (c["x"] + k[0]), z - (c["z"] + k[1])) < k[2] * 0.8 + pad:
            return False
    sl = K.look["floor"]["startLine"]
    half = K.a["fighterSpacing"] / 2
    for side in (-1, 1):
        lx = c["x"] + side * (half + sl["back"])
        if abs(x - lx) < sl["tick"] + pad and abs(z - c["z"]) < sl["length"] / 2 + pad:
            return False
    return True


# ---------------------------------------------------------------------------
# Boden (ArenaDetail/Floor.luau)
# ---------------------------------------------------------------------------

def build_floor(K, ctx):
    f = K.look["floor"]
    a, A, c, y = K.a, K.A, K.c, K.y
    inner = A["inner"]
    rng = Rng(K.seed + 1)
    lv = f["levels"]
    sand = K.sand
    mats = K.floor_mats
    ft = a["floorThickness"]
    # Grundplatte (Kollision, Kampf-Boden)
    P(ctx, "Sand", CF.new((inner["xMin"] + inner["xMax"]) / 2, y - ft / 2, (inner["zMin"] + inner["zMax"]) / 2),
      (inner["xMax"] - inner["xMin"], ft, inner["zMax"] - inner["zMin"]), sand, mat=K.m_sand, collide=True)
    # Flecken: grosse Scheibe (patch) und Nebenlappen (patch2), dunkler als der Boden bzw. Eis
    ac = K.ac
    blob_base = lerp(sand, K.sand_alt, ac.get("blobMix") or 0)
    reflect = ac.get("blobReflect") or 0
    lobe = f["lobe"]
    for b in f["blobs"]:
        dx, dz, r, tn, mi, dr = b
        x, z = c["x"] + dx, c["z"] + dz
        if not inside(K, x, z, f["edge"]["width"] + 2 + r * (lobe["offset"] + lobe["size"])):
            continue
        col = tone(blob_base, tn)
        m = mats[int(mi) - 1]
        P(ctx, "FloorBlob", vertical(x, y, y + lv["patch"], z), (lv["patch"], 2 * r, 2 * r), col, mat=m, shape="Cylinder",
          reflectance=reflect)
        ang = math.radians(dr)
        lx, lz = x + math.cos(ang) * r * lobe["offset"], z + math.sin(ang) * r * lobe["offset"]
        lr = r * lobe["size"]
        P(ctx, "FloorBlob", vertical(lx, y, y + lv["patch2"], lz), (lv["patch2"], 2 * lr, 2 * lr), tone(col, -0.02), mat=m,
          shape="Cylinder", reflectance=reflect)
    level = y + lv["edge"]
    # Festgetretener Rand an jeder Mauer
    ed = f["edge"]
    for e in K.poly_edges:
        strip(ctx, "FloorEdge", e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], -ed["width"] / 2, ed["width"], y, level,
              tone(sand, ed["tone"]), extra=ed["width"], mat=mats[int(ed["material"]) - 1])
    l_scorch = y + lv["scorch"]
    l_lobe = y + lv["patch2"]
    l_track = y + lv["track"]
    l_pit = y + lv["pit"]
    l_line = y + lv["line"]
    l_crack = y + lv["crack"]
    l_core = y + lv["core"]
    # Mittelkreis, Mittelpunkt, Start-Linien
    mc = a["midCircle"]
    n = int(f["midSegments"])
    line = K.line
    for i in range(n):
        t0 = i / n * PI * 2
        t1 = (i + 1) / n * PI * 2
        strip(ctx, "MidCircle", c["x"] + math.cos(t0) * mc["radius"], c["z"] + math.sin(t0) * mc["radius"],
              c["x"] + math.cos(t1) * mc["radius"], c["z"] + math.sin(t1) * mc["radius"], 0, mc["width"], y, l_line, line,
              extra=mc["width"] * 0.5)
    disc(ctx, "MidPoint", c["x"], c["z"], f["centerSpot"], y, l_line, line)
    sl = f["startLine"]
    half = a["fighterSpacing"] / 2
    for side in (-1, 1):
        x = c["x"] + side * (half + sl["back"])
        z0, z1 = c["z"] - sl["length"] / 2, c["z"] + sl["length"] / 2
        strip(ctx, "StartLine", x, z0, x, z1, 0, sl["width"], y, l_line, line, extra=sl["width"])
        for zz in (z0, z1):
            strip(ctx, "StartTick", x, zz, x - side * sl["tick"], zz, 0, sl["width"], y, l_line, line, extra=sl["width"] * 0.5)
    # Krater (jeder anders)
    cr = f["crater"]
    rim_color = lerp(sand, K.rock, 0.35)
    dark = tone(sand, -0.4)
    kind = ac.get("crater") or "dust"
    TAU = PI * 2
    for k in craters_of(K):
        dx, dz, d = k
        cx, cz = c["x"] + dx, c["z"] + dz
        ox = rng.range(-1, 1) * cr["offset"] * d
        oz = rng.range(-1, 1) * cr["offset"] * d
        pit_f = rng.range(cr["pit"][0], cr["pit"][1])
        core_f = rng.range(cr["core"][0], cr["core"][1])
        lobe_a = rng.range(0, TAU)
        lobe_f = rng.range(cr["lobe"][0], cr["lobe"][1])
        nr = rng.int(cr["rimStones"][0], cr["rimStones"][1])
        nc = rng.int(cr["cracks"][0], cr["cracks"][1])
        gap0 = rng.range(0, TAU)
        px, pz = cx + ox, cz + oz
        rs = d * 0.65
        disc(ctx, "CraterScorch", cx, cz, 2 * rs, y, l_scorch, tone(sand, -0.12))
        disc(ctx, "CraterScorch", cx + math.cos(lobe_a) * rs * 0.75, cz + math.sin(lobe_a) * rs * 0.75, 2 * rs * lobe_f, y, l_lobe,
             tone(sand, -0.1))
        if kind == "lava":
            pit_col = K.sand_alt
        elif kind == "ice":
            pit_col = lerp(sand, K.ice, 0.35)
        else:
            pit_col = tone(sand, -0.3)
        disc(ctx, "CraterPit", px, pz, d * pit_f, y, l_pit, pit_col, mat=mats[1])
        cdx, cdz = px - ox * 0.5, pz - oz * 0.5
        csz = (l_core - y, d * core_f, d * core_f)
        if kind == "lava":
            P(ctx, "CraterCore", vertical(cdx, y, l_core, cdz), csz, K.lava, mat="Neon", shape="Cylinder", lavaGlow=True)
        elif kind == "puddle":
            P(ctx, "CraterCore", vertical(cdx, y, l_core, cdz), csz, K.water, mat="Glass", tr=0.15, shape="Cylinder", reflectance=0.2)
        elif kind == "ice":
            P(ctx, "CraterCore", vertical(cdx, y, l_core, cdz), csz, K.ice, mat="Ice", shape="Cylinder", reflectance=0.2)
        else:
            disc(ctx, "CraterCore", cdx, cdz, d * core_f, y, l_core, tone(sand, -0.45), mat=mats[1])
        span = (1 - cr["gap"]) * TAU
        for j in range(nr):
            ang = gap0 + cr["gap"] * TAU + (j + 0.5) / nr * span + rng.range(-0.2, 0.2)
            r = d * pit_f * 0.5 + rng.range(-0.3, 1.8)
            s_ = d * rng.range(0.1, 0.22)
            h = s_ * rng.range(0.4, 0.75)
            yaw = rng.range(0, TAU)
            tilt = rng.range(-0.3, 0.3)
            tn = rng.range(-0.08, 0.05)
            rock(ctx, "Rock", px + math.cos(ang) * r, l_scorch + h * 0.2, pz + math.sin(ang) * r, s_, h, yaw, tilt, tone(rim_color, tn),
                 K.m_rock)
        for _j in range(nc):
            ang = rng.range(0, TAU)
            length = d * rng.range(0.45, 1.15)
            x0, z0 = px + math.cos(ang) * d * pit_f * 0.5, pz + math.sin(ang) * d * pit_f * 0.5
            a1 = ang + rng.range(-0.35, 0.35)
            x1, z1 = x0 + math.cos(a1) * length / 2, z0 + math.sin(a1) * length / 2
            a2 = a1 + rng.range(-0.45, 0.45)
            x2, z2 = x1 + math.cos(a2) * length / 2, z1 + math.sin(a2) * length / 2
            strip(ctx, "Crack", x0, z0, x1, z1, 0, 0.9, y, l_crack, dark, extra=0.45)
            strip(ctx, "Crack", x1, z1, x2, z2, 0, 0.6, y, l_crack, dark, extra=0.3)
    # Freie Risse (Kreide: glühende Lava-Risse)
    ck = f["cracks"]
    glow = ac.get("crackGlow") is True
    crack_color = K.lava if glow else tone(sand, -0.38)
    crack_kw = {"mat": "Neon", "lavaGlow": True} if glow else {}
    for _ in range(int(ck["count"])):
        x, z = random_point(K, rng, 25, mc["radius"] + 8)
        ang = rng.range(0, PI * 2)
        w = ck["width"]
        for _s in range(int(ck["segments"])):
            ln = rng.range(ck["minLength"], ck["maxLength"])
            ang += rng.range(-0.6, 0.6)
            nx, nz = x + math.cos(ang) * ln, z + math.sin(ang) * ln
            strip(ctx, "Crack", x, z, nx, nz, 0, w, y, l_crack, crack_color, extra=w * 0.5, **crack_kw)
            x, z = nx, nz
            w = max(0.35, w * 0.8)
    # Steine
    rk = f["rocks"]
    for _ in range(int(rk["count"])):
        x, z = random_point(K, rng, rk["margin"], rk["clearCenter"])
        s = rng.range(rk["min"], rk["max"])
        h = s * rng.range(0.45, 0.8)
        yaw = rng.range(0, PI * 2)
        tilt = rng.range(-0.25, 0.25)
        col = lerp(K.rock, sand, rng.range(0.15, 0.45))
        rock(ctx, "Rock", x, level + h * 0.3, z, s, h, yaw, tilt, col, K.m_rock)
        if rng.next() < rk["pairChance"]:
            s2 = s * rng.range(0.4, 0.65)
            a2 = rng.range(0, PI * 2)
            rock(ctx, "Rock", x + math.cos(a2) * s * 0.8, level + s2 * 0.2, z + math.sin(a2) * s * 0.8, s2, s2 * 0.7, yaw + 1.1,
                 -tilt, tone(col, -0.05), K.m_rock)
    # Spurrillen
    segs = int(f["trackSegments"])
    tcol = tone(sand, f["trackTone"])
    for tr in f["tracks"]:
        dx0, dz0, dx1, dz1, bend, gap = tr
        x0, z0 = c["x"] + dx0, c["z"] + dz0
        x1, z1 = c["x"] + dx1, c["z"] + dz1
        ln = math.hypot(x1 - x0, z1 - z0)
        px, pz = -(z1 - z0) / ln, (x1 - x0) / ln
        mx, mz = (x0 + x1) / 2 + px * bend, (z0 + z1) / 2 + pz * bend
        for side in (-1, 1):
            o = side * gap / 2
            prev = None
            for i in range(segs + 1):
                t = i / segs
                bx = (1 - t) ** 2 * x0 + 2 * (1 - t) * t * mx + t * t * x1 + px * o
                bz = (1 - t) ** 2 * z0 + 2 * (1 - t) * t * mz + t * t * z1 + pz * o
                if prev is not None:
                    strip(ctx, "Track", prev[0], prev[1], bx, bz, 0, f["trackWidth"], y, l_track, tcol, extra=f["trackWidth"] * 0.5)
                prev = (bx, bz)
    # Büschel am Mauerfuss
    tf = f["tufts"]
    tl = K.look["tufts"].get(K.age) or {"color": "foliage", "material": "Grass"}  # Trias Ocker, Eiszeit Schnee
    tuft_color = K.th.get(tl["color"]) or (95, 203, 58)
    walls = K.A["edges"]
    for _ in range(int(tf["count"])):
        e = rng.pick(walls)
        s = rng.range(0.05, 0.95) * e["length"]
        inward = rng.range(3, 10)
        sx = rng.range(tf["min"], tf["max"])
        sz = sx * rng.range(0.5, 0.9)
        h = rng.range(0.8, 2.0)
        jit = rng.range(-0.4, 0.4)
        P(ctx, "Tuft", edge_cf(e, s, level + h / 2 - 0.3, -inward) * CF.angles(0, jit, 0), (sx, h, sz), tone(tuft_color, -0.05),
          mat=tl["material"])


# ---------------------------------------------------------------------------
# Mauern (ArenaDetail/Walls.luau)
# ---------------------------------------------------------------------------

def panels_of(K, e):
    n = max(1, int(math.floor(e["length"] / K.look["walls"]["panel"] + 0.5)))
    return n, e["length"] / n


def gate_panel(K, e):
    """Platte mit dem Tor: die, deren Mitte der Arena-Mitte am nächsten liegt (nur West und Ost)."""
    if e["name"] not in ("East", "West"):
        return None
    n, seg = panels_of(K, e)
    s = (K.c["x"] - e["a"]["x"]) * e["dx"] + (K.c["z"] - e["a"]["z"]) * e["dz"]
    return max(0, min(n - 1, int(math.floor(s / seg))))


def build_walls(K, ctx):
    w = K.look["walls"]
    a, A = K.a, K.A
    wt, top, y = K.wt, K.top, K.y
    bottom = y - a["floorThickness"]
    cap = w["capHeight"]
    conc = K.concrete
    mc = K.m_conc
    edges = A["edges"]
    joint_col = K.joint or tone(conc, -0.22)
    # Platten, Pfeiler, Fugen, Krone
    for ei, e in enumerate(edges, start=1):
        n, seg = panels_of(K, e)
        ax, az = e["a"]["x"], e["a"]["z"]
        for i in range(n):
            ext0 = wt * 0.45 if i == 0 else 0.05
            ext1 = wt * 0.45 if i == n - 1 else 0.05
            s0, s1 = i * seg - ext0, (i + 1) * seg + ext1
            t = w["panelTone"] if (i + ei) % 2 == 0 else -w["panelTone"]
            strip(ctx, "WallPanel", ax + e["dx"] * s0, az + e["dz"] * s0, ax + e["dx"] * s1, az + e["dz"] * s1, wt / 2, wt, bottom,
                  top - cap, tone(conc, t), mat=mc, collide=True, shadow=True)
        last = 1 if ei == len(edges) else 0
        for k in range(n + last):
            P(ctx, "WallPillar", edge_cf(e, k * seg, (y + top - cap) / 2, 0) * CF.new(0, 0, -w["pillarDepth"] / 2 + 0.1),
              (w["pillarWidth"], top - cap - y, w["pillarDepth"] + 0.2), tone(conc, -0.1), mat=mc)
        for jy in w["joints"]:
            strip(ctx, "WallJoint", ax, az, e["b"]["x"], e["b"]["z"], -0.05, w["jointDepth"] + 0.1, jy - w["jointHeight"] / 2,
                  jy + w["jointHeight"] / 2, joint_col, mat=mc)
        strip(ctx, "WallCap", ax, az, e["b"]["x"], e["b"]["z"], wt / 2, wt + 2 * w["capOverhang"], top - cap, top, tone(conc, 0.14),
              extra=wt * 1.2, mat=mc)
    # Sockel (auch unter der Glaswand)
    for e in K.poly_edges:
        strip(ctx, "WallPlinth", e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], -w["plinthDepth"] / 2 + 0.25,
              w["plinthDepth"] + 0.5, y, y + w["plinthHeight"], tone(conc, -0.18), extra=w["plinthDepth"] * 2, mat=mc)
    # Stützmauer unter der Glaswand
    G = K.G
    inner = A["inner"]
    P(ctx, "GlassBase", CF.new((G["xMin"] + G["xMax"]) / 2, (bottom + 0) / 2, (G["z"] + inner["zMin"]) / 2),
      (G["xMax"] - G["xMin"], 0 - bottom, inner["zMin"] - G["z"]), conc, mat=mc, collide=True, shadow=True)
    gp = int(w["glassPillars"])
    gw = G["xMax"] - G["xMin"]
    for k in range(1, gp + 1):
        x = G["xMin"] + k * gw / (gp + 1)
        P(ctx, "WallPillar", CF.new(x, (y + 0) / 2, inner["zMin"] + w["pillarDepth"] / 2 - 0.1),
          (w["pillarWidth"], -y, w["pillarDepth"] + 0.2), tone(conc, -0.1), mat=mc)
    P(ctx, "WallJoint", CF.new((G["xMin"] + G["xMax"]) / 2, -12, inner["zMin"] + 0.05), (gw, w["jointHeight"], w["jointDepth"] + 0.1),
      joint_col, mat=mc)
    # Zaun auf der Krone
    fz = w["fence"]
    fh = fz["height"]
    metal = K.metal
    for ei, e in enumerate(edges, start=1):
        cnt = max(1, int(math.floor(e["length"] / fz["spacing"])))
        step = e["length"] / cnt
        last = 1 if ei == len(edges) else 0
        for k in range(cnt + last):
            P(ctx, "FencePost", edge_cf(e, k * step, top + fh / 2, wt / 2), (fz["post"], fh, fz["post"]), metal, mat="Metal")
        ax, az, bx, bz = e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"]
        strip(ctx, "FenceRail", ax, az, bx, bz, wt / 2, fz["rail"], top + fh - fz["rail"], top + fh, metal, mat="Metal")
        strip(ctx, "FenceRail", ax, az, bx, bz, wt / 2, fz["rail"], top + fh * 0.5 - fz["rail"] / 2, top + fh * 0.5 + fz["rail"] / 2,
              metal, mat="Metal")
        strip(ctx, "FenceMesh", ax, az, bx, bz, wt / 2, 0.15, top, top + fh - fz["rail"], tone(metal, -0.25), tr=fz["transparency"],
              mat="DiamondPlate")
    # Banner
    bn = w["banner"]
    bw = bn["width"]
    for name in bn["edges"]:
        e = K.edge(name)
        if e is None:
            continue
        n, seg = panels_of(K, e)
        gate = gate_panel(K, e)
        for i in range(0, n, 2):
            if i == gate:
                continue
            F = edge_cf(e, (i + 0.5) * seg, 0, 0)
            bt, bb = bn["top"], bn["bottom"]
            P(ctx, "BannerRod", F * CF.new(0, bt + 0.6, -0.9) * CF.angles(0, 0, 0), (bw + 2, 0.8, 0.8), metal, mat="Metal",
              shape="Cylinder")
            P(ctx, "Banner", F * CF.new(0, (bt + bb) / 2, -0.5), (bw, bt - bb, 0.3), K.banner, mat="Fabric", mesh="Banner")
            P(ctx, "BannerTrim", F * CF.new(0, bb + 2 + bn["trim"] / 2, -0.55), (bw + 0.1, bn["trim"], 0.4), K.trim, mat="Fabric")
            p = bn["point"]
            P(ctx, "BannerTip", F * from_axes((-bw / 4, bb - p / 2, -0.5), (0, 0, 1), (0, -1, 0)), (0.3, p, bw / 2), K.banner,
              mat="Fabric", shape="Wedge")
            P(ctx, "BannerTip", F * from_axes((bw / 4, bb - p / 2, -0.5), (0, 0, -1), (0, -1, 0)), (0.3, p, bw / 2), K.banner,
              mat="Fabric", shape="Wedge")
    # Einlass-Tore (West und Ost)
    gt = w["gate"]
    for name in ("East", "West"):
        e = K.edge(name)
        if e is None:
            continue
        n, seg = panels_of(K, e)
        i = gate_panel(K, e)
        F = edge_cf(e, (i + 0.5) * seg, 0, 0)
        gw2 = seg - w["pillarWidth"] + 0.4
        gh = gt["height"]
        P(ctx, "GateDoor", F * CF.new(0, y + gh / 2, -0.6), (gw2, gh, 1), tone(metal, -0.35), mat="Metal", mesh="ArenaGate")
        P(ctx, "GateLintel", F * CF.new(0, y + gh + gt["lintel"] / 2, -1.5), (gw2 + 1, gt["lintel"], 3), tone(conc, -0.2), mat=mc,
          shadow=True)
        nb = int(gt["bars"])
        for k in range(1, nb + 1):
            P(ctx, "GateBar", F * CF.new(-gw2 / 2 + gw2 * k / (nb + 1), y + gh / 2, -1.3), (0.8, gh, 0.8), metal, mat="Metal")
        nd = int(gt["bands"])
        for k in range(1, nd + 1):
            P(ctx, "GateBand", F * CF.new(0, y + gh * k / (nd + 1), -1.4), (gw2, 1.2, 0.8), tone(metal, -0.1), mat="Metal")
        P(ctx, "GateLamp", F * CF.new(0, y + gh + gt["lintel"] + 1.6, -0.9), (6, gt["lamp"], 1), K.trim, mat="Neon")
    # Aussenseite der Schrägen: Strebepfeiler und Fugen
    bt = w["buttress"]
    for name in bt["edges"]:
        e = K.edge(name)
        if e is None:
            continue
        n, seg = panels_of(K, e)
        for k in range(n):
            F = edge_cf(e, (k + 0.5) * seg, 0, 0)
            P(ctx, "Buttress", F * CF.new(0, (K.ground + bt["height"]) / 2, wt + bt["depth"] / 2 - 0.2) * CF.angles(0, PI, 0),
              (bt["width"], bt["height"] - K.ground, bt["depth"]), tone(conc, -0.06), mat=mc, shape="Wedge", shadow=True)
        for jy in w["outerJoints"]:
            strip(ctx, "WallJoint", e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], wt + 0.05, w["jointDepth"] + 0.1,
                  jy - w["jointHeight"] / 2, jy + w["jointHeight"] / 2, joint_col, mat=mc)


# ---------------------------------------------------------------------------
# Tribünen und Zuschauer (ArenaDetail/Stands.luau)
# ---------------------------------------------------------------------------

def stand_list(K):
    """Holztribünen: Rahmen (lokal -Z zur Arena, X entlang), Länge, Reihen, Name. Reihenfolge Ost, West, Süd."""
    a, A = K.a, K.A
    inner = A["inner"]
    st = a["stands"]
    z0 = inner["zMin"] + a["northChamferZ"]
    z1 = inner["zMax"] - a["southChamfer"]
    zc = (z0 + z1) / 2
    x0 = inner["xMax"] + K.wt
    sx = inner["xMax"] - a["southChamfer"]
    return [
        {"name": "East", "cf": CF.new(x0, 0, zc) * CF.angles(0, PI / 2, 0), "length": z1 - z0, "rows": int(st["rows"])},
        {"name": "West", "cf": CF.new(-x0, 0, zc) * CF.angles(0, -PI / 2, 0), "length": z1 - z0, "rows": int(st["rows"])},
        {"name": "South", "cf": CF.new(K.c["x"], 0, inner["zMax"] + K.wt), "length": 2 * sx, "rows": int(st["southRows"])},
    ]


def aisle_xs(L, na):
    return [-L / 2 + L * j / (na + 1) for j in range(1, na + 1)]


def sections(L, xs, aw):
    out = []
    left = -L / 2
    for xa in xs:
        out.append((left, xa - aw / 2))
        left = xa + aw / 2
    out.append((left, L / 2))
    return out


def build_stands(K, ctx):
    s = K.look["stands"]
    st = K.a["stands"]
    rd, rr = st["rowDepth"], st["rowRise"]
    top, g = K.top, K.ground
    wood = K.wood
    for sd in stand_list(K):
        c = ctx.sub(sd["cf"])
        L, n = sd["length"], sd["rows"]
        D = n * rd
        top_n = top + n * rr
        # Unterbau mit Pfosten, Riegeln und Streben (Aussenseite)
        P(c, "StandBody", CF.new(0, (g + top) / 2, D / 2), (L, top - g, D), tone(wood, s["bodyTone"]), mat="WoodPlanks", shadow=True)
        cnt = int(math.floor(L / s["postSpacing"])) + 1
        xs = [-L / 2 + k * L / (cnt - 1) for k in range(cnt)]
        for x in xs:
            P(c, "StandPost", CF.new(x, (g + top_n) / 2, D + 0.5), (s["postWidth"], top_n - g, 1.2), K.trunk, mat=K.m_wood)
        for by in s["beams"]:
            P(c, "StandBeam", CF.new(0, by, D + 0.6), (L, s["beamHeight"], 1), K.trunk, mat=K.m_wood)
        b0, b1 = s["beams"][0], s["beams"][1]
        for k in range(cnt - 1):
            bw = xs[k + 1] - xs[k]
            hh = b1 - b0
            ang = math.atan2(hh, bw) * (1 if k % 2 == 0 else -1)
            P(c, "StandBrace", CF.new((xs[k] + xs[k + 1]) / 2, (b0 + b1) / 2, D + 0.7) * CF.angles(0, 0, ang),
              (math.hypot(bw, hh), 1, 0.8), K.trunk, mat=K.m_wood)
        # Sitzreihen
        for k in range(1, n + 1):
            P(c, "StandRow", CF.new(0, (top + top + k * rr) / 2, (k - 0.5) * rd), (L, k * rr, rd),
              tone(wood, 0.04 if k % 2 == 0 else -0.02), mat=K.m_wood, shadow=True)
        xa = aisle_xs(L, int(s["aisles"][sd["name"]]))
        aw = s["aisleWidth"]
        se = s["seat"]
        seat_color = tone(wood, se["tone"])
        for k in range(1, n + 1):
            tk = top + k * rr
            zs = (k - 1) * rd + se["inset"] + se["depth"] / 2
            for s0, s1 in sections(L, xa, aw):
                P(c, "Seat", CF.new((s0 + s1) / 2, tk + se["height"] / 2, zs), (s1 - s0 - 0.6, se["height"], se["depth"]), seat_color,
                  mat="WoodPlanks")
        stair = tone(K.concrete, 0.1)
        for x in xa:
            for k in range(1, n + 1):
                tk = top + k * rr
                P(c, "StairStep", CF.new(x, tk + rr / 4, (k - 0.25) * rd), (aw, rr / 2, rd / 2), stair, mat=K.m_conc)
            y0, y1 = top + rr + 3, top_n + 3
            dy, dz = y1 - y0, D - rd / 2
            P(c, "Handrail", CF.new(x + aw / 2, (y0 + y1) / 2, rd / 4 + dz / 2) * CF.angles(-math.atan2(dy, dz), 0, 0),
              (0.4, 0.4, math.hypot(dy, dz)), K.metal, mat="Metal")
        # Brüstung, Fahnen, Seitenwände
        dark = tone(wood, -0.25)
        P(c, "Parapet", CF.new(0, top_n + s["parapet"] / 2, D - 0.4), (L, s["parapet"], 0.8), dark, mat="WoodPlanks")
        P(c, "ParapetCap", CF.new(0, top_n + s["parapet"] + 0.25, D - 0.4), (L + 0.4, 0.5, 1.4), K.trunk, mat=K.m_wood)
        nf = int(s["flags"][sd["name"]])
        fw, fh = s["flagSize"]
        bwid = K.look["board"]["width"]
        for fi in range(1, nf + 1):
            x = -L / 2 + L * (fi - 0.5) / nf
            if sd["name"] == "South" and abs(x) < bwid / 2 + 8:
                continue
            y0 = top_n + s["parapet"]
            P(c, "FlagPole", vertical(x, y0, y0 + s["flagHeight"], D - 0.4), (s["flagHeight"], 0.5, 0.5), K.metal, mat="Metal",
              shape="Cylinder")
            P(c, "Flag", CF.new(x + fw / 2 + 0.25, y0 + s["flagHeight"] - fh / 2 - 0.4, D - 0.4), (fw, fh, 0.2),
              K.banner if fi % 2 == 1 else K.trim, mat="Fabric", mesh="Flag")
        for side in (-1, 1):
            P(c, "StandEnd", CF.new(side * (L / 2 + 0.75), (top + top_n + s["parapet"]) / 2, D / 2),
              (1.5, top_n + s["parapet"] - top, D), dark, mat="WoodPlanks", shape="Wedge")


def build_crowd(K, ctx):
    cr = K.look["crowd"]
    s = K.look["stands"]
    st = K.a["stands"]
    rd, rr = st["rowDepth"], st["rowRise"]
    rng = Rng(K.seed + 3)
    se = s["seat"]
    tw, th_, td = cr["torso"]
    hd = cr["head"]
    count = 0
    for sd in stand_list(K):
        c = ctx.sub(sd["cf"])
        L, n = sd["length"], sd["rows"]
        xa = aisle_xs(L, int(s["aisles"][sd["name"]]))
        for k in range(1, n + 1):
            ys = K.top + k * rr + se["height"]
            zs = (k - 1) * rd + se["inset"] + se["depth"] / 2
            for s0, s1 in sections(L, xa, s["aisleWidth"]):
                x = s0 + cr["spacing"] / 2
                while x <= s1 - cr["spacing"] / 2:
                    if rng.next() < cr["density"] and count < cr["max"]:
                        count += 1
                        shirt = rng.pick(cr["shirts"])
                        skin = rng.pick(cr["skins"])
                        r = rng.next()
                        F = CF.new(x, ys, zs) * CF.angles(0, rng.range(-0.3, 0.3), 0)
                        P(c, "FanTorso", F * CF.new(0, th_ / 2, 0), (tw, th_, td), shirt, mesh="Spectator")
                        P(c, "FanHead", F * CF.new(0, th_ + hd / 2, 0), (hd, hd, hd), skin)
                        if r < cr["armChance"]:
                            side = -1 if rng.next() < 0.5 else 1
                            P(c, "FanArm", F * CF.new(side * (tw / 2 + 0.25), th_ + 0.6, 0), (0.5, 1.8, 0.5), skin)
                        elif r < cr["armChance"] + cr["hatChance"]:
                            hat = rng.pick(cr["shirts"])
                            P(c, "FanHat", F * CF.new(0, th_ + hd + 0.2, 0), (hd + 0.15, 0.4, hd + 0.15), hat)
                    x += cr["spacing"]
    return count


# ---------------------------------------------------------------------------
# Flutlicht (ArenaDetail/Masts.luau)
# ---------------------------------------------------------------------------

def build_masts(K, ctx):
    m = K.a["masts"]
    ml = K.look["masts"]
    c = K.c
    g = K.ground
    H = m["height"]
    metal = K.metal
    on = K.lights
    for name in ("NorthEast", "SouthEast", "SouthWest", "NorthWest"):
        e = K.edge(name)
        if e is None:
            continue
        out = K.wt + m["offset"]
        px = (e["a"]["x"] + e["b"]["x"]) / 2 + e["dz"] * out
        pz = (e["a"]["z"] + e["b"]["z"]) / 2 - e["dx"] * out
        vx, vz = c["x"] - px, c["z"] - pz
        vl = math.hypot(vx, vz)
        ox, oz = -vx / vl, -vz / vl
        fx, fy, fz = ml["footing"]
        P(ctx, "MastFooting", CF.new(px, g + fy / 2, pz), (fx, fy, fz), tone(K.concrete, -0.1), mat=K.m_conc, shadow=True)
        y0 = g + fy
        sp = ml["split"]
        P(ctx, "MastPole", vertical(px, y0, sp, pz), (sp - y0, ml["lower"], ml["lower"]), metal, mat="Metal", shape="Cylinder",
          shadow=True)
        P(ctx, "MastPole", vertical(px, sp, H - 10, pz), (H - 10 - sp, ml["upper"], ml["upper"]), metal, mat="Metal", shape="Cylinder",
          shadow=True)
        P(ctx, "MastCollar", vertical(px, sp - 0.6, sp + 0.6, pz), (1.2, ml["lower"] + 1.2, ml["lower"] + 1.2), tone(metal, -0.2),
          mat="Metal", shape="Cylinder")
        lh = H - 14 - y0
        P(ctx, "MastLadder", CF.new(px + ox * (ml["lower"] / 2 + 0.3), y0 + lh / 2, pz + oz * (ml["lower"] / 2 + 0.3))
          * CF.angles(0, math.atan2(ox, oz), 0), (1.2, lh, 0.3), tone(metal, -0.3), mat="Metal")
        yaw = math.atan2(-vx, -vz)
        pw, ph, pd = ml["platform"]
        P(ctx, "MastPlatform", CF.new(px, H - 11, pz) * CF.angles(0, yaw, 0), (pw, ph, pd), tone(metal, -0.15), mat="DiamondPlate")
        P(ctx, "MastRail", CF.new(px, H - 11, pz) * CF.angles(0, yaw, 0) * CF.new(0, ph / 2 + 1.25, pd / 2 - 0.15), (pw, 2.5, 0.3),
          metal, mat="Metal")
        hx, hy, hz = ml["head"]
        aim = (c["x"] + ml["aimShare"] * (px - c["x"]), K.y, c["z"] + ml["aimShare"] * (pz - c["z"]))
        head = CF.look_at((px, H - hy / 2 - 1, pz), aim)
        P(ctx, "MastHead", head, (hx, hy, hz), tone(metal, -0.3), mat="Metal", mesh="FloodlightHead", shadow=True)
        cols, rows = ml["lamps"]
        ls = ml["lampSize"]
        for ri in range(int(rows)):
            for ci in range(int(cols)):
                lx = (ci - (cols - 1) / 2) * (hx / cols)
                ly = (ri - (rows - 1) / 2) * (hy / rows)
                P(ctx, "FloodLamp", head * CF.new(lx, ly, -hz / 2 - 0.4), (ls, ls, 0.8), ml["lampOn"] if on else ml["lampOff"],
                  mat="Neon" if on else "Glass")
        ctx.marker("FloodFill", CF.new(c["x"] + ml["fillShare"] * (px - c["x"]), K.y + ml["fillHeight"],
                                       c["z"] + ml["fillShare"] * (pz - c["z"])))


# ---------------------------------------------------------------------------
# Anzeigetafel (ArenaDetail/Board.luau)
# ---------------------------------------------------------------------------

def build_board(K, ctx):
    b = K.look["board"]
    a, A = K.a, K.A
    st = a["stands"]
    g = K.ground
    W, H, dep = b["width"], b["height"], b["depth"]
    zb = A["inner"]["zMax"] + K.wt + st["southRows"] * st["rowDepth"] + b["behind"]
    x0 = K.c["x"]
    bot = b["bottom"]
    leg = b["leg"]
    zl = zb + dep + leg / 2
    concrete = tone(K.concrete, -0.1)
    for side in (-1, 1):
        P(ctx, "BoardLeg", CF.new(x0 + side * b["legX"], (g + bot + H / 2) / 2, zl), (leg, bot + H / 2 - g, leg), concrete,
          mat=K.m_conc, shadow=True)
    P(ctx, "BoardBeam", CF.new(x0, bot - 2, zl), (2 * b["legX"] + leg, 3, 3), concrete, mat=K.m_conc)
    hy0, hy1 = 30, bot - 3.5
    span = 2 * b["legX"]
    ang = math.atan2(hy1 - hy0, span)
    for side in (-1, 1):
        P(ctx, "BoardBrace", CF.new(x0, (hy0 + hy1) / 2, zl) * CF.angles(0, 0, side * ang), (math.hypot(span, hy1 - hy0), 1.2, 1.2),
          K.metal, mat="Metal")
    yc = bot + H / 2
    P(ctx, "BoardHousing", CF.new(x0, yc, zb + dep / 2), (W + 4, H + 4, dep), b["housing"], mat="Metal", mesh="Scoreboard",
      shadow=True)
    lines = [
        {"text": b["left"] + "   " + b["vs"] + "   " + b["right"], "color": (255, 255, 255), "weight": 1.3, "font": "LuckiestGuy"},
        {"text": b["modeText"]["Idle"], "color": K.trim, "weight": 0.8, "font": "FredokaOne"},
    ]
    P(ctx, "ArenaScreen", CF.new(x0, yc, zb - 0.2), (W - 2 * b["screenInset"], H - 2 * b["screenInset"], 0.4), b["background"],
      sign={"kind": "sign", "lines": lines, "pps": 12})
    for yy in (bot - 2 + 0.4, bot + H + 2 - 0.4):
        P(ctx, "BoardStrip", CF.new(x0, yy, zb - 0.3), (W + 4, 0.8, 0.6), K.trim, mat="Neon")
    P(ctx, "BoardCrown", CF.new(x0, bot + H + 2 + 3.5, zb + dep / 2), (44, 7, 2), K.banner, mesh="ScoreboardCrown",
      sign={"kind": "sign", "lines": [{"text": b["title"], "color": (255, 255, 255), "font": "LuckiestGuy"}], "pps": 12})
    for side in (-1, 1):
        P(ctx, "BoardSide", CF.new(x0 + side * (W / 2 + 2 + 2.5), yc, zb + dep / 2), (5, H * 0.7, dep + 1), K.banner, shadow=True)
    P(ctx, "BoardBack", CF.new(x0, yc, zb + dep + 0.2), (W, H, 0.4), tone(K.banner, -0.2))


# ---------------------------------------------------------------------------
# Zeitalter-Deko (ArenaDetail/Decor.luau)
# ---------------------------------------------------------------------------

def decor_point(K, rng, margin, clear, pad):
    """Decor.point: Zufalls-Punkt mit Abstand zu Mauer, Mitte, Kratern und Start-Linien; 30 Versuche, sonst None."""
    inner = K.A["inner"]
    c = K.c
    for _ in range(30):
        px = rng.range(inner["xMin"], inner["xMax"])
        pz = rng.range(inner["zMin"], inner["zMax"])
        if inside(K, px, pz, margin) and math.hypot(px - c["x"], pz - c["z"]) >= clear and clear_of_marks(K, px, pz, pad):
            return px, pz
    return None, None


def at_gate(K, e, s, pad):
    """Decor.atGate: liegt Abstand s auf Kante e vor einem Tor?"""
    g = gate_panel(K, e)
    if g is None:
        return False
    _, seg = panels_of(K, e)
    return abs(s - (g + 0.5) * seg) < seg / 2 + pad


def _decor_trias(K, ctx, d, rng):
    lv = K.look["floor"]["levels"]
    y = K.y
    base = y + lv["decor"]
    st = d["stones"]
    for _ in range(int(st["clusters"])):
        x, z = decor_point(K, rng, st["margin"], st["clear"], st["pad"])
        n = rng.int(st["per"][0], st["per"][1])
        for j in range(1, n + 1):
            s_ = rng.range(st["size"][0], st["size"][1]) * (1 if j == 1 else 0.6)
            ang = rng.range(0, PI * 2)
            dist = 0 if j == 1 else s_ * rng.range(0.9, 1.6)
            h = s_ * rng.range(0.5, 0.9)
            yaw = rng.range(0, PI * 2)
            tilt = rng.range(-0.25, 0.25)
            tn = rng.range(-0.1, 0.06)
            if x is not None:
                rock(ctx, "RedRock", x + math.cos(ang) * dist, base + h * 0.3, z + math.sin(ang) * dist, s_, h, yaw, tilt,
                     tone(K.sand_alt, tn), st["material"])
    # Dürre Büschel: zwei gekreuzte, dünne Halm-Platten
    dr = d["dry"]
    for _ in range(int(dr["count"])):
        x, z = decor_point(K, rng, dr["margin"], dr["clear"], dr["pad"])
        s_ = rng.range(dr["size"][0], dr["size"][1])
        h = rng.range(1.4, 2.8)
        yaw = rng.range(0, PI * 2)
        tn = rng.range(-0.08, 0.06)
        if x is not None:
            col = tone(dr["color"], tn)
            for k in range(2):
                P(ctx, "DryTuft", CF.new(x, base + h / 2 - 0.3, z) * CF.angles(0, yaw + k * PI / 2, 0), (s_, h, 0.4), col,
                  mat=dr["material"])


def _decor_jura(K, ctx, d, rng):
    lv = K.look["floor"]["levels"]
    y = K.y
    l1, l2 = y + lv["decor"], y + lv["decor2"]
    wl = K.look["walls"]
    cap = wl["capHeight"]
    top = K.top
    th = K.th
    fol = th.get("foliage") or (46, 138, 60)
    fol_alt = th.get("foliageAlt") or fol
    edges = K.A["edges"]
    TAU = PI * 2
    # Gras-Flecken mit Büscheln
    gr = d["grass"]
    for _ in range(int(gr["count"])):
        x, z = decor_point(K, rng, gr["margin"], gr["clear"], gr["pad"])
        dm = rng.range(gr["size"][0], gr["size"][1])
        la = rng.range(0, TAU)
        tn = rng.range(-0.06, 0.04)
        col = tone(K.sand_alt, tn)
        if x is not None:
            P(ctx, "GrassPatch", vertical(x, y, l1, z), (l1 - y, dm, dm), col, mat=gr["material"], shape="Cylinder")
            lx, lz = x + math.cos(la) * dm * 0.4, z + math.sin(la) * dm * 0.4
            P(ctx, "GrassPatch", vertical(lx, y, l2, lz), (l2 - y, dm * 0.6, dm * 0.6), tone(col, 0.03), mat=gr["material"],
              shape="Cylinder")
        for _t in range(int(gr["tufts"])):
            ta = rng.range(0, TAU)
            tr = rng.range(0, dm * 0.35)
            s_ = rng.range(2.5, 4.5)
            h = rng.range(1.2, 2.6)
            if x is not None:
                P(ctx, "Tuft", CF.new(x + math.cos(ta) * tr, l2 + h / 2 - 0.3, z + math.sin(ta) * tr) * CF.angles(0, ta, 0),
                  (s_, h, s_ * 0.7), tone(fol_alt, -0.05), mat=gr["material"])
    # Pfützen
    pu = d["puddles"]
    for _ in range(int(pu["count"])):
        x, z = decor_point(K, rng, pu["margin"], pu["clear"], pu["pad"])
        dm = rng.range(pu["size"][0], pu["size"][1])
        if x is not None:
            P(ctx, "PuddleRim", vertical(x, y, l1, z), (l1 - y, dm + 2 * pu["rim"], dm + 2 * pu["rim"]), tone(K.sand, -0.25),
              mat="Mud", shape="Cylinder")
            P(ctx, "Puddle", vertical(x, y, l2, z), (l2 - y, dm, dm), K.water, mat="Glass", tr=pu["transparency"], shape="Cylinder",
              reflectance=pu["reflectance"])
    # Farne am Mauerfuss
    fe = d["ferns"]
    tilt = math.radians(fe["tilt"])
    level = y + lv["edge"]
    nf = int(fe["fronds"])
    for _ in range(int(fe["count"])):
        e = rng.pick(edges)
        s_ = rng.range(0.06, 0.94) * e["length"]
        inward = rng.range(3, 8)
        base = rng.range(0, TAU)
        skip = at_gate(K, e, s_, K.look["decor"]["gatePad"])
        for k in range(1, nf + 1):
            yaw = base + k * TAU / nf + rng.range(-0.3, 0.3)
            L = rng.range(fe["length"][0], fe["length"][1])
            tn = rng.range(-0.08, 0.08)
            if not skip:
                cf = (edge_cf(e, s_, level, -inward) * CF.angles(0, yaw, 0)
                      * CF.new(0, math.sin(tilt) * L / 2 + 0.2, -math.cos(tilt) * L / 2) * CF.angles(tilt, 0, 0))
                kw = {"mesh": "Fern"} if k == 1 else {}
                P(ctx, "Fern", cf, (fe["width"], 0.3, L), tone(fol, tn), mat="Grass", **kw)
    # Wasserfall mit Teich
    wf = d["waterfall"]
    we = K.edge(wf["edge"])
    wf_panel = -1
    if we is not None:
        _, seg = panels_of(K, we)
        wf_panel = int(wf["panel"])
        s_ = (wf["panel"] + 0.5) * seg
        h = top - cap - y
        water = K.water
        P(ctx, "Waterfall", edge_cf(we, s_, y + h / 2, -0.7), (wf["width"], h, 0.6), tone(water, 0.25), mat="Glass",
          tr=wf["transparency"], reflectance=0.1, mesh="Waterfall")
        for side in (-1, 1):
            P(ctx, "WaterfallStreak", edge_cf(we, s_ + side * wf["width"] * 0.25, y + h / 2, -1.1), (1, h, 0.3), tone(water, 0.7), tr=0.3)
        P(ctx, "WaterfallLip", edge_cf(we, s_, top - cap - 1, -1.5), (wf["width"] + 4, 2, 3), tone(K.rock, -0.1), mat=K.m_rock)
        pr = wf["pool"] / 2
        F = edge_cf(we, s_, 0, -pr * 0.6)
        px, pz = F.p[0], F.p[2]
        P(ctx, "PondRim", vertical(px, y, l1, pz), (l1 - y, wf["pool"] + 5, wf["pool"] + 5), tone(K.sand, -0.25), mat="Mud",
          shape="Cylinder")
        P(ctx, "Pond", vertical(px, y, l2, pz), (l2 - y, wf["pool"], wf["pool"]), water, mat="Glass", tr=0.2, shape="Cylinder",
          reflectance=0.2)
        fy = l2 + 0.15
        Ff = edge_cf(we, s_, 0, -wf["width"] * 0.45)
        P(ctx, "Foam", vertical(Ff.p[0], y, fy, Ff.p[2]), (fy - y, wf["width"] * 1.3, wf["width"] * 1.3), tone(water, 0.8), tr=0.25,
          shape="Cylinder")
        for side in (-1, 1):
            r = edge_cf(we, s_ + side * (pr + 2), 0, -4)
            rock(ctx, "Rock", r.p[0], level + 1.2, r.p[2], 7, 4, side * 0.6, 0.15, tone(K.rock, -0.05), K.m_rock)
    # Ranken und Moos
    vi = d["vines"]
    moss = d["moss"]
    for e in edges:
        n, seg = panels_of(K, e)
        gate = gate_panel(K, e)
        for i in range(n):
            if rng.next() >= vi["chance"]:
                continue
            L = rng.range(vi["length"][0], vi["length"][1])
            s_ = (i + rng.range(0.1, 0.24)) * seg
            if i == gate or (e is we and i == wf_panel):
                continue
            P(ctx, "Vine", edge_cf(e, s_, top - cap - L / 2, -0.35), (vi["width"], L, 0.4), tone(fol, -0.1), mat="Grass")
            P(ctx, "VineLeaf", edge_cf(e, s_, top - cap - L + 1, -0.6), (vi["leaf"], vi["leaf"] * 0.8, 0.5), fol_alt, mat="Grass")
        strip(ctx, "Moss", e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], K.wt / 2, K.wt + 2 * wl["capOverhang"] - 0.6, top,
              top + moss["thickness"], moss["color"], extra=K.wt * 1.2, mat="LeafyGrass")


def _decor_kreide(K, ctx, d, rng):
    lv = K.look["floor"]["levels"]
    y = K.y
    c = K.c
    l1, l2 = y + lv["decor"], y + lv["decor2"]
    lava = K.lava
    crust = K.sand_alt
    rw, cw = d["riverWidth"], d["riverWidth"] + 2 * d["crust"]
    # Lava-Bahnen
    for river in d["rivers"]:
        for j in range(1, len(river)):
            p, q = river[j - 1], river[j]
            ax, az, bx, bz = c["x"] + p[0], c["z"] + p[1], c["x"] + q[0], c["z"] + q[1]
            strip(ctx, "LavaCrust", ax, az, bx, bz, 0, cw, y, l1, crust, extra=cw * 0.5, mat="CrackedLava")
            kw = {"mesh": "LavaFlow"} if j == 1 else {}
            strip(ctx, "LavaFlow", ax, az, bx, bz, 0, rw, y, l2, lava, extra=rw * 0.5, mat="Neon", lavaGlow=True, **kw)
            if j > 1:
                P(ctx, "LavaCrust", vertical(ax, y, l1, az), (l1 - y, cw, cw), crust, mat="CrackedLava", shape="Cylinder")
                P(ctx, "LavaFlow", vertical(ax, y, l2, az), (l2 - y, rw, rw), lava, mat="Neon", shape="Cylinder", lavaGlow=True)
    # Lava-Becken (PointLight: in den Bildern nur Neon-Leuchten)
    for pool in d["pools"]:
        x, z, dm = c["x"] + pool[0], c["z"] + pool[1], pool[2]
        P(ctx, "LavaRim", vertical(x, y, l1, z), (l1 - y, dm + 2 * d["poolRim"], dm + 2 * d["poolRim"]), crust, mat="CrackedLava",
          shape="Cylinder")
        P(ctx, "LavaPool", vertical(x, y, l2, z), (l2 - y, dm, dm), lava, mat="Neon", shape="Cylinder", mesh="LavaPool", lavaGlow=True)
    # Basalt-Säulen
    co = d["columns"]
    level = y + lv["edge"]
    lst = [e for e in (K.edge(n) for n in co["edges"]) if e is not None]
    if not lst:
        return
    for _ in range(int(co["clusters"])):
        e = rng.pick(lst)
        s_ = rng.range(0.1, 0.9) * e["length"]
        n = rng.int(co["per"][0], co["per"][1])
        for _k in range(n):
            along = rng.range(-6, 6)
            inward = rng.range(1.5, 6)
            dm = rng.range(co["diameter"][0], co["diameter"][1])
            h = rng.range(co["height"][0], co["height"][1])
            tn = rng.range(-0.06, 0.08)
            F = edge_cf(e, s_ + along, 0, -inward - dm / 2)
            P(ctx, "BasaltColumn", vertical(F.p[0], level - 0.5, level + h, F.p[2]), (h + 0.5, dm, dm), tone(K.rock, tn), mat="Basalt",
              shape="Cylinder", mesh="BasaltColumn")


def _decor_eiszeit(K, ctx, d, rng):
    lv = K.look["floor"]["levels"]
    y = K.y
    level = y + lv["edge"]
    wl = K.look["walls"]
    cap = wl["capHeight"]
    top = K.top
    wt = K.wt
    edges = K.A["edges"]
    gate_pad = K.look["decor"]["gatePad"]
    # Schneewehen
    dr = d["drifts"]
    per = int(dr["perEdge"])
    for e in edges:
        for k in range(1, per + 1):
            s_ = ((k - 0.5) / per + rng.range(-0.12, 0.12) / per) * e["length"]
            L = min(rng.range(dr["length"][0], dr["length"][1]), e["length"] / per)
            H = rng.range(dr["height"][0], dr["height"][1])
            D = rng.range(dr["depth"][0], dr["depth"][1])
            tn = rng.range(-0.03, 0.02)
            if at_gate(K, e, s_, gate_pad + L / 2):
                continue
            col = tone(dr["color"], tn)
            P(ctx, "SnowDrift", edge_cf(e, s_, level + H / 2 - 0.2, -D / 2), (L, H, D), col, mat="Snow", shape="Wedge", mesh="SnowDrift")
            P(ctx, "SnowDrift", edge_cf(e, s_, level + H * 0.22 - 0.2, -D * 0.75), (L * 1.3, H * 0.45, D * 1.5), tone(col, 0.02),
              mat="Snow", shape="Wedge")
    # Eiszapfen, Reif-Band, Schnee auf der Krone
    ic = d["icicles"]
    fr = d["frost"]
    lip = -wl["capOverhang"] + 0.6
    npp = int(ic["perPanel"])
    for e in edges:
        n, seg = panels_of(K, e)
        for i in range(n):
            for k in range(1, npp + 1):
                frac = 0.15 + 0.7 * (k - 0.5) / npp + rng.range(-0.06, 0.06)
                L = rng.range(ic["length"][0], ic["length"][1])
                w = rng.range(ic["width"][0], ic["width"][1])
                cf = edge_cf(e, (i + frac) * seg, top - cap - L / 2 + 0.1, lip) * CF.angles(PI, 0, 0)
                P(ctx, "Icicle", cf, (w, L, w), K.ice, mat="Ice", shape="Wedge", tr=0.1, reflectance=0.15)
        strip(ctx, "Frost", e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], -0.15, 0.3, top - cap - fr["height"], top - cap,
              fr["color"], mat="Ice", tr=fr["transparency"])
        strip(ctx, "SnowCap", e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], wt / 2, wt + 2 * wl["capOverhang"] + 0.2, top,
              top + d["snowCap"], d["snow"], extra=wt * 1.2, mat="Snow")


def build_decor(K, ctx):
    """Decor.build: Zeitalter-Deko (Zufall seed + 5)."""
    dec = K.look.get("decor") or {}
    d = dec.get(K.age)
    fn = {"Trias": _decor_trias, "Jura": _decor_jura, "Kreide": _decor_kreide, "Eiszeit": _decor_eiszeit}.get(K.age)
    if d is None or fn is None:
        return
    fn(K, ctx, d, Rng(K.seed + 5))


# ---------------------------------------------------------------------------
# Arena-Typen (ArenaDetail/Types.luau)
# ---------------------------------------------------------------------------

def build_types(K, ctx):
    tl = K.look["types"]
    types = K.a["types"]
    c, y = K.c, K.y
    rng = Rng(K.seed + 4)
    top = y + K.look["floor"]["levels"]["core"]
    sand = K.sand

    def layer(kind):
        return {"layer": kind, "hidden": kind != K.kind}

    # Land: Felsbrocken
    kw = layer("Land")
    for bx, bz, s in tl["land"]["boulders"]:
        yaw = rng.range(0, PI * 2)
        tilt = rng.range(-0.2, 0.2)
        col = lerp(K.rock, sand, 0.2)
        rock(ctx, "Boulder", c["x"] + bx, top + s * 0.25, c["z"] + bz, s, s * 0.7, yaw, tilt, col, K.m_rock, shadow=True, **kw)
        a2 = rng.range(0, PI * 2)
        rock(ctx, "Boulder", c["x"] + bx + math.cos(a2) * s * 0.7, top + s * 0.1, c["z"] + bz + math.sin(a2) * s * 0.7, s * 0.55,
             s * 0.4, yaw + 0.8, -tilt, tone(col, -0.06), K.m_rock, **kw)
    # Wasser: zwei Becken
    kw = layer("Wasser")
    wt_ = tl["water"]
    wcol = K.water
    for pool in types["Wasser"]["pools"]:
        dx, dz, w, d = pool
        cx, cz = c["x"] + dx, c["z"] + dz
        bd = wt_["border"]
        P(ctx, "PoolBorder", CF.new(cx, (y + top) / 2, cz), (w + 2 * bd, top - y, d + 2 * bd), tone(sand, -0.28), mat=K.m_sand, **kw)
        P(ctx, "PoolDeep", CF.new(cx, top + 0.1, cz), (w * wt_["deep"], 0.2, d * wt_["deep"]), tone(wcol, -0.4), mat="Glass",
          tr=wt_["deepTransparency"], **kw)
        P(ctx, "Water", CF.new(cx, top + 0.6, cz), (w, 1.2, d), wcol, mat="Glass", tr=wt_["transparency"],
          reflect=wt_["reflectance"], mesh="ArenaWater", **kw)
        for j in range(int(wt_["rimStones"])):
            side = j % 4
            u = rng.range(0.1, 0.9)
            if side == 0:
                x, z = cx - w / 2 + u * w, cz - d / 2 - bd / 2
            elif side == 1:
                x, z = cx + w / 2 + bd / 2, cz - d / 2 + u * d
            elif side == 2:
                x, z = cx - w / 2 + u * w, cz + d / 2 + bd / 2
            else:
                x, z = cx - w / 2 - bd / 2, cz - d / 2 + u * d
            s = rng.range(2, 4.5)
            rock(ctx, "Rock", x, top + s * 0.15, z, s, s * 0.6, rng.range(0, PI * 2), rng.range(-0.2, 0.2),
                 lerp(K.rock, sand, 0.3), K.m_rock, **kw)
        fol = K.th.get("foliage") or (95, 203, 58)
        for j in range(int(wt_["reeds"])):
            sx = -1 if j % 2 == 0 else 1
            sz = -1 if j < 2 else 1
            h = rng.range(3, 6)
            P(ctx, "Reed", CF.new(cx + sx * (w / 2 - 2), top + h / 2, cz + sz * (d / 2 - 2)) * CF.angles(0, rng.range(0, PI), 0),
              (1.6, h, 0.6), fol, mat="Grass", **kw)
    # Luft: Felssäulen mit Plattform, Wind-Säulen
    kw = layer("Luft")
    ar = tl["air"]
    rock_col = lerp(K.rock, sand, 0.15)
    fol = K.th.get("foliage") or (95, 203, 58)
    for isl in types["Luft"]["islands"]:
        dx, dz, s, h = isl
        cx, cz = c["x"] + dx, c["z"] + dz
        ytop = y + h
        P(ctx, "RockPillar", CF.new(cx, y + h * 0.275, cz) * CF.angles(0, rng.range(0, PI), 0), (s * 0.42, h * 0.55, s * 0.38), rock_col,
          mat=K.m_rock, mesh="RockPillar", shadow=True, **kw)
        P(ctx, "RockPillar", CF.new(cx, y + h * 0.675, cz) * CF.angles(0, rng.range(0, PI), 0), (s * 0.34, h * 0.35, s * 0.3),
          tone(rock_col, -0.05), mat=K.m_rock, shadow=True, **kw)
        P(ctx, "RockPillar", CF.new(cx, ytop - ar["slab"] - h * 0.06, cz) * CF.angles(0, rng.range(0, PI), 0),
          (s * 0.55, h * 0.12, s * 0.5), tone(rock_col, 0.04), mat=K.m_rock, **kw)
        yaw = rng.range(0, PI)
        P(ctx, "RockSlab", CF.new(cx, ytop - ar["slab"] / 2, cz) * CF.angles(0, yaw, 0), (s, ar["slab"], s * 0.8), rock_col,
          mat=K.m_rock, shadow=True, **kw)
        P(ctx, "RockCap", CF.new(cx, ytop + 0.4, cz) * CF.angles(0, yaw, 0), (s * 0.92, 0.8, s * 0.72), fol, mat="Grass", **kw)
        for j in range(2):
            a2 = yaw + j * PI + rng.range(-0.5, 0.5)
            r = s * 0.3
            P(ctx, "RockUnder", CF.new(cx + math.cos(a2) * r, ytop - ar["slab"] - 2, cz + math.sin(a2) * r)
              * CF.angles(rng.range(-0.3, 0.3), a2, 0), (s * 0.3, 5, s * 0.25), tone(rock_col, -0.1), mat=K.m_rock, **kw)
    for wx, wz in ar["wind"]:
        P(ctx, "WindColumn", vertical(c["x"] + wx, y, y + ar["windHeight"], c["z"] + wz),
          (ar["windHeight"], ar["windDiameter"], ar["windDiameter"]), (207, 244, 255), mat="ForceField", tr=ar["windTransparency"],
          shape="Cylinder", **kw)


# ---------------------------------------------------------------------------
# Regions/Arena.build
# ---------------------------------------------------------------------------

def build_arena(scene, ctx):
    K = Kit(scene, ctx)
    build_floor(K, ctx)
    build_walls(K, ctx)
    build_stands(K, ctx)
    build_crowd(K, ctx)
    build_masts(K, ctx)
    build_board(K, ctx)
    build_decor(K, ctx)
    build_types(K, ctx)
    a, c = K.a, K.c
    half = a["fighterSpacing"] / 2
    ctx.marker("ArenaCenter", CF.new(c["x"], c["y"] + 3, c["z"]))
    ctx.marker("FighterA", CF.new(c["x"] - half, c["y"] + 3, c["z"]))
    ctx.marker("FighterB", CF.new(c["x"] + half, c["y"] + 3, c["z"]))


# ---------------------------------------------------------------------------
# Kontroll-Bilder (nur Werkzeug)
# ---------------------------------------------------------------------------

def _views():
    import mapview
    import scene as scene_mod
    import texts
    from render import Camera

    def build(ctx, age_id=None, kind="Land", lights=False):
        data = ctx.data
        age_id = age_id or data["map"]["ages"][0]["id"]
        sc = scene_mod.Scene(data, age_id)
        sc.arena_type = kind
        sc.arena_lights = lights
        base = CF.new(*sc.origin)
        for name in sc.cfg["regionOrder"]:
            scene_mod.REGIONS[name](sc, scene_mod.Ctx(sc, base, name))
        return sc

    def shot(ctx, sc, pos, target, fov, title, sub, fname, parts=None, labels=True, h_ratio=0.5625, fog=None):
        W = ctx.w
        H = int(W * h_ratio)
        s = W / 1600.0
        cam = Camera(pos, target, fov=fov, width=W, height=H)
        img, _r = mapview.render_parts(ctx, parts if parts is not None else sc.parts, cam, labels=sc.labels if labels else None,
                                       fog=fog or mapview.FOG_NEAR, ingame=True)
        mapview.footer(img, "Stufe B Arena (Python-Nachbau). Licht, Schatten, Materialien angenähert; im Spiel mit "
                            "Roblox-Material-Texturen. " + f"Arena-Teile je Kopie: {sc.count.get('Arena', 0)}")
        texts.title_bar(img, title, sub, scale=s)
        return mapview.save(ctx, img, fname)

    def v_overview(ctx):
        """Übersicht wie 01 (Trias)."""
        sc = build(ctx)
        W = ctx.w
        cam = Camera((0, 960, 960), (0, -10, 45), fov=29, width=W, height=W)
        img, _r = mapview.render_parts(ctx, sc.parts, cam, labels=sc.labels, fog=mapview.FOG_WIDE, ingame=False, ui=W / 1600 * 0.62)
        texts.title_bar(img, "Arena Stufe B · Übersicht Trias", f"Arena {sc.count.get('Arena', 0)} Teile", scale=W / 1600)
        return mapview.save(ctx, img, "a01_uebersicht.png")

    def v_near(ctx):
        """Arena schräg von Südwesten."""
        sc = build(ctx)
        return shot(ctx, sc, (-330, 210, 560), (10, -30, 230), 55, "Arena schräg von Südwesten", "Trias, Typ Land",
                    "a02_nah.png", fog=(900.0, 4200.0, 0.3))

    def v_inside(ctx):
        """Vom Sand zur Ostmauer (Tor, Banner, Tribüne)."""
        sc = build(ctx)
        return shot(ctx, sc, (-110, -32, 330), (120, 10, 210), 70, "Im Sand: Blick nach Nordosten", "Ost-Tor, Banner, Tribüne",
                    "a03_innen.png", fog=(900.0, 4200.0, 0.3))

    def v_board(ctx):
        """Von den Lobby-Bänken zur Anzeigetafel, Flutlicht an."""
        sc = build(ctx, lights=True)
        return shot(ctx, sc, (-20, 9, 66), (0, 24, 300), 62, "Von den Bänken: Tafel und Flutlicht (an)",
                    "Kampf läuft: Lights = true", "a04_baenke_tafel.png", fog=(900.0, 4200.0, 0.3))

    def v_lights(ctx):
        """Übersicht Arena mit Flutlicht an."""
        sc = build(ctx, lights=True)
        return shot(ctx, sc, (0, 300, -150), (0, -35, 255), 58, "Flutlicht an (Kampf läuft), Blick von der Lobby", "Trias",
                    "a05_licht.png",
                    fog=(900.0, 4200.0, 0.3))

    def v_types(ctx):
        """Arena-Typen Wasser und Luft."""
        out = []
        for kind, fname in (("Wasser", "a06_typ_wasser.png"), ("Luft", "a07_typ_luft.png")):
            sc = build(ctx, kind=kind)
            out.append(shot(ctx, sc, (0, 300, -150), (0, -35, 255), 58, f"Arena-Typ {kind}", "setArenaType(Zeitalter, \"" + kind + "\")",
                            fname, fog=(900.0, 4200.0, 0.3)))
        return out

    def v_ages(ctx):
        """Alle 4 Zeitalter (gleicher Blick)."""
        from PIL import Image
        imgs = []
        W = ctx.w // 2
        for age in ctx.cfg["ages"]:
            sc = build(ctx, age["id"])
            cam = Camera((-330, 210, 560), (10, -30, 230), fov=55, width=W, height=int(W * 0.5625))
            img, _r = mapview.render_parts(ctx, sc.parts, cam, fog=(900.0, 4200.0, 0.3), ingame=True)
            texts.title_bar(img, age["name"], f"Arena {sc.count.get('Arena', 0)} Teile", scale=W / 1600)
            imgs.append(img)
        sheet = Image.new("RGB", (W * 2, imgs[0].height * 2))
        for i, im in enumerate(imgs):
            sheet.paste(im, ((i % 2) * W, (i // 2) * im.height))
        return mapview.save(ctx, sheet, "a08_zeitalter.png")

    def v_ages_sheet(ctx, pos, target, fov, fname, sub):
        from PIL import Image
        imgs = []
        W = ctx.w // 2
        for age in ctx.cfg["ages"]:
            sc = build(ctx, age["id"])
            cam = Camera(pos, target, fov=fov, width=W, height=int(W * 0.5625))
            img, _r = mapview.render_parts(ctx, sc.parts, cam, fog=(900.0, 4200.0, 0.3), ingame=True)
            texts.title_bar(img, age["name"], sub + f" · Arena {sc.count.get('Arena', 0)} Teile", scale=W / 1600)
            imgs.append(img)
        sheet = Image.new("RGB", (W * 2, imgs[0].height * 2))
        for i, im in enumerate(imgs):
            sheet.paste(im, ((i % 2) * W, (i // 2) * im.height))
        return mapview.save(ctx, sheet, fname)

    def v_ages_lobby(ctx):
        """Alle 4 Zeitalter, Blick von der Lobby über die Glaswand."""
        return v_ages_sheet(ctx, (0, 300, -150), (0, -35, 255), 58, "a09_zeitalter_lobby.png", "Blick von der Lobby")

    def v_ages_floor(ctx):
        """Alle 4 Zeitalter, tief über dem Boden Richtung Nordwest-Mauer (Deko, Krater)."""
        return v_ages_sheet(ctx, (60, -5, 330), (-150, -30, 170), 62, "a10_zeitalter_boden.png", "Boden und Nordwest-Mauer")

    return {"uebersicht": v_overview, "nah": v_near, "innen": v_inside, "tafel": v_board, "licht": v_lights, "typen": v_types,
            "zeitalter": v_ages, "zeitalter_lobby": v_ages_lobby, "zeitalter_boden": v_ages_floor}


def count_parts():
    import scene as scene_mod
    data = mapcfg.load_all()
    for age in data["map"]["ages"]:
        sc = scene_mod.build(data, age["id"])
        print(f"{age['id']:8s} Arena {sc.count.get('Arena', 0)} Teile (Budget {look()['budget']})")


def main(argv):
    import time

    import mapview
    args = {"out": os.path.join(mapview.ROOT, "build", "mapview_arena"), "ss": 1, "width": 1600}
    names = []
    it = iter(argv)
    for a in it:
        if a == "--out":
            args["out"] = next(it)
        elif a == "--ss":
            args["ss"] = int(next(it))
        elif a == "--width":
            args["width"] = int(next(it))
        elif a == "--count":
            count_parts()
            return 0
        else:
            names.append(a)
    views = _views()
    ctx = mapview.Ctx(args)
    for n in names or list(views):
        t = time.time()
        print(f"[{n}]")
        views[n](ctx)
        print(f"  {time.time() - t:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
