"""detail_lobby.py - Stufe B: Python-Port der Lobby-Details und der Fusions-Maschine für den Map-Renderer.

Port von src/server/Services/MapService/Regions/Lobby.luau, Regions/LobbyDetail/* und Regions/Fuser.luau. Gleiche
Masse, Reihenfolge und Teile-Zahl wie in Luau (Marker zählen mit, Lichter und Partikel nicht). scene.build_lobby
und scene.build_fuser rufen build_lobby / build_fuser hier auf. Werte: Config/Map.luau (Masse, Stationen, Themes)
und Config/MapLook/Lobby.luau (Aussehen). Bei Änderungen an den Luau-Bauern hier nachziehen.

Annäherungen im Bild: Material-Texturen (Cobblestone, Slate, WoodPlanks ...) nur als Farbe; ForceField als
durchscheinende Fläche; Ei-Ellipsoide (Roblox: Block mit SpecialMesh "Sphere") als Ellipsoid; Partikel, Lichter
und Bewegung (Eier schweben, Strudel dreht) fehlen. Gesperrt-Zustand: gedimmter Strudel ("dimmed").

Kontroll-Bilder (nur Lobby, eigener Ordner):
    "$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/detail_lobby.py --out <Ordner> [ansicht ...]
    ... detail_lobby.py --list
    ... detail_lobby.py --count        # Teile je Region und Zeitalter
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import mapcfg  # noqa: E402
import scene as S  # noqa: E402
from geom import CF  # noqa: E402

WHITE = (255.0, 255.0, 255.0)
BLACK = (0.0, 0.0, 0.0)
NEON = "Neon"
LOOK_PATH = os.path.join(mapcfg.CFG, "MapLook", "Lobby.luau")
ECONOMY_PATH = os.path.join(mapcfg.CFG, "Economy.luau")

_cache = {}


def look() -> dict:
    if "look" not in _cache:
        _cache["look"] = mapcfg.load_fields(LOOK_PATH, "Look")
    return _cache["look"]


def pack_names() -> dict:
    if "packs" not in _cache:
        try:
            eco = mapcfg.load_fields(ECONOMY_PATH, "Economy")
            _cache["packs"] = {p["id"]: p.get("displayName", p["id"]) for p in eco.get("packs", []) if isinstance(p, dict)}
        except Exception:  # pragma: no cover
            _cache["packs"] = {}
    return _cache["packs"]


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


# ---------------------------------------------------------------------------
# Kit (Port von Regions/LobbyDetail/Kit.luau)
# ---------------------------------------------------------------------------

def style(sc) -> dict:
    """Kit.style: Materialien und Farben eines Zeitalters (Theme mit Ersatzwerten aus MapLook)."""
    lk = look()
    th = sc.theme
    mm = lk["materials"]
    lc = lk["colors"]

    def m(key, fb):
        return th.get(key) or fb

    def c(key, fb):
        return th.get(key) or fb

    mat = {
        "plaza": m("matPlaza", mm["plaza"]),
        "plazaAlt": m("matPlazaAlt", mm["plazaAlt"]),
        "stone": m("matStone", mm["stone"]),
        "rock": m("matRock", mm["rock"]),
        "wood": m("matWood", mm["wood"]),
        "concrete": m("matConcrete", mm["concrete"]),
        "planks": mm["planks"],
        "metal": mm["metal"],
        "plate": mm["plate"],
        "glass": mm["glass"],
        "foliage": mm["foliage"],
        "soil": mm["soil"],
        "fabric": mm["fabric"],
    }
    stone = th["stone"]
    col = {
        "plaza": th["plaza"],
        "plazaAlt": th["plazaAlt"],
        "border": mix(th["plazaAlt"], th["plaza"], 0.45),
        "path": mix(th["plaza"], th["plazaAlt"], 0.22),
        "pathEdge": mix(th["plazaAlt"], BLACK, 0.1),
        "fieldBase": mix(th["plazaAlt"], th["plaza"], 0.6),
        "fieldLine": mix(th["plazaAlt"], BLACK, 0.2),
        "fieldInner": mix(th["plaza"], th["plazaAlt"], 0.3),
        "stone": stone,
        "stoneLight": mix(stone, WHITE, 0.3),
        "stoneDark": mix(stone, BLACK, 0.2),
        "cap": mix(stone, WHITE, 0.4),
        "wood": th["wood"],
        "woodLight": mix(th["wood"], WHITE, 0.2),
        "woodDark": mix(th["wood"], BLACK, 0.25),
        "metal": c("metal", lc["metal"]),
        "metalDark": lc["metalDark"],
        "roof": mix(lc["roof"], stone, 0.12),
        "glow": c("glow", lc["glow"]),
        "accent": c("accent", lc["accent"]),
        "foliage": c("foliage", lc["foliage"]),
        "foliageAlt": c("foliageAlt", lc["foliageAlt"]),
        "trunk": c("trunk", lc["trunk"]),
        "water": c("water", lc["water"]),
        "soil": lc["soil"],
        "ring": mix(stone, lc["portalStone"], 0.45),
        "screen": lc["screen"],
        "gold": lc["gold"],
        "glass": lc["glass"],
        "white": lc["white"],
    }
    return {"mat": mat, "col": col}


def deco(**kw):
    """Reine Deko: kein Schatten (collide/query aus nur in Luau)."""
    kw.setdefault("shadow", False)
    return kw


def cyl_y(c, name, x, y0, y1, z, d, color, **kw):
    return c.part(name, CF.new(x, (y0 + y1) / 2, z) * CF.angles(0, 0, math.pi / 2), (y1 - y0, d, d), color, shape="Cylinder", **kw)


def cyl_z(c, name, x, y, z0, z1, d, color, **kw):
    """Zylinder mit Achse entlang lokal Z (z. B. Scheibe, die nach vorne zeigt)."""
    return c.part(name, CF.new(x, y, (z0 + z1) / 2) * CF.angles(0, math.pi / 2, 0), (z1 - z0, d, d), color, shape="Cylinder", **kw)


def _dir(a, b):
    d = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
    ln = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2)
    return d, ln


def cyl_between(c, name, a, b, d, color, **kw):
    v, ln = _dir(a, b)
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
    if abs(v[1]) / ln > 0.999:
        cf = CF.new(*mid) * CF.angles(0, 0, math.pi / 2)
    else:
        cf = CF.look_at(mid, b) * CF.angles(0, math.pi / 2, 0)
    return c.part(name, cf, (ln, d, d), color, shape="Cylinder", **kw)


def beam(c, name, a, b, w, h, color, **kw):
    v, ln = _dir(a, b)
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
    if abs(v[1]) / ln > 0.999:
        cf = CF.new(*mid) * CF.angles(math.pi / 2, 0, 0)
    else:
        cf = CF.look_at(mid, b)
    return c.part(name, cf, (w, h, ln), color, **kw)


def ball(c, name, center, d, color, **kw):
    return c.part(name, CF.new(*center), (d, d, d), color, shape="Ball", **kw)


def ellipsoid(c, name, cf, size, color, **kw):
    return c.part(name, cf, size, color, shape="Ball", **kw)


def wedge(c, name, cf, size, color, **kw):
    return c.part(name, cf, size, color, shape="Wedge", **kw)


def bench(c, name, cf, length, st):
    """Kit.bench: Sitz, Lehne (hinten = lokal +Z), 2 Seitenteile, 2 Lehnen-Stützen. cf = Mitte am Boden, -Z = Blick."""
    b = look()["bench"]
    seat_h = 2.5
    col, mat = st["col"], st["mat"]
    k = c.sub(cf)
    sd = b["seatDepth"]
    k.box(name + "Seat", (0, seat_h - b["seat"] / 2, 0), (length, b["seat"], sd), col["wood"], material=mat["planks"])
    bz = sd / 2 - b["backThickness"] / 2
    k.box(name + "Back", (0, seat_h + 0.4 + b["back"] / 2, bz), (length, b["back"], b["backThickness"]), col["wood"],
          material=mat["planks"])
    for sx in (-1, 1):
        x = sx * (length / 2 - 1.2)
        k.box(name + "Leg", (x, (seat_h - b["seat"]) / 2, 0), (b["legWidth"], seat_h - b["seat"], sd - 0.2), col["metalDark"],
              material=mat["metal"])
        k.box(name + "Upright", (x, seat_h + (0.4 + b["back"]) / 2, bz), (0.4, 0.4 + b["back"], b["backThickness"]),
              col["metalDark"], material=mat["metal"], **deco())


def lantern(c, x, z, st, light=False):
    lk = look()["decor"]
    col, mat = st["col"], st["mat"]
    h = lk["lanternHeight"]
    c.box("LanternBase", (x, 0.4, z), (1.8, 0.8, 1.8), col["stoneDark"], material=mat["stone"])
    cyl_y(c, "LanternPole", x, 0.8, h, z, 0.6, col["metalDark"], material=mat["metal"])
    c.box("LanternHead", (x, h + 1, z), (1.6, 2, 1.6), col["glow"], material=NEON, **deco())
    c.box("LanternCap", (x, h + 2.25, z), (2.2, 0.5, 2.2), col["metalDark"], material=mat["metal"], **deco())


def planter(c, entry, st):
    x, z, s, kind = entry[0], entry[1], entry[2], entry[3]
    col, mat = st["col"], st["mat"]
    c.box("PlanterBox", (x, 1.1, z), (s, 2.2, s), col["stoneLight"], material=mat["stone"])
    c.box("PlanterSoil", (x, 2.15, z), (s - 0.8, 0.3, s - 0.8), col["soil"], material=mat["soil"], **deco())
    if kind == "tree":
        cyl_y(c, "PlanterTrunk", x, 2.2, 8, z, 0.9, col["trunk"], material=mat["wood"])
        ball(c, "PlanterLeaves", (x, 8.6, z), s * 0.85, col["foliage"], material=mat["foliage"])
        ball(c, "PlanterLeaves", (x + s * 0.3, 7.6, z + s * 0.12), s * 0.6, col["foliageAlt"], material=mat["foliage"], **deco())
        ball(c, "PlanterLeaves", (x - s * 0.25, 7.9, z - s * 0.2), s * 0.55, col["foliage"], material=mat["foliage"], **deco())
    else:
        ball(c, "PlanterBush", (x, 3.2, z), s * 0.75, col["foliage"], material=mat["foliage"], **deco())
        ball(c, "PlanterBush", (x + s * 0.22, 2.9, z + s * 0.15), s * 0.5, col["foliageAlt"], material=mat["foliage"], **deco())
        ball(c, "PlanterBush", (x - s * 0.2, 3.0, z - s * 0.18), s * 0.55, col["foliage"], material=mat["foliage"], **deco())


# ---------------------------------------------------------------------------
# LobbyDetail/Plaza: Boden, Wege, Muster-Feld, Mauer, Deko
# ---------------------------------------------------------------------------

def plaza_ground(sc, ctx, st):
    cfg = sc.cfg
    lk = look()
    L = sc.layout["lobby"]
    col, mat = st["col"], st["mat"]
    thick = cfg["lobby"]["floorThickness"]
    p = L["plaza"]
    ch = cfg["lobby"]["plaza"]["frontChamfer"]
    o = {"shadow": False, "material": mat["plaza"]}
    ctx.rect("PlazaFloor", p["xMin"], p["xMax"], p["zMin"], p["zMax"] - ch, -thick, 0, col["plaza"], **o)
    ctx.rect("PlazaFront", p["xMin"] + ch, p["xMax"] - ch, p["zMax"] - ch, p["zMax"], -thick, 0, col["plaza"], **o)
    alt = ch / math.sqrt(2)
    for side in (-1, 1):
        ax, az = side * p["xMax"], p["zMax"] - ch
        bx, bz = side * (p["xMax"] - ch), p["zMax"]
        if side < 0:
            ax, az, bx, bz = bx, bz, ax, az
        ctx.along("PlazaCorner", ax, az, bx, bz, -alt / 2, alt, -thick, 0, col["plaza"], **o)
    nk = L["nook"]
    ctx.rect("NookFloor", nk["xMin"], nk["xMax"], nk["zMin"], nk["zMax"], -thick, 0, col["plaza"], **o)

    pl = lk["plaza"]
    hts = pl["heights"]
    band = pl["border"]
    ov = {"shadow": False, "material": mat["plazaAlt"]}
    outline = L["outline"]
    n = len(outline)
    for i in range(n):
        a, b = outline[i], outline[(i + 1) % n]
        ctx.along("PlazaBorder", a["x"], a["z"], b["x"], b["z"], -band / 2, band, 0, hts["border"], col["border"], **ov)

    # Wege: Tribünen-Treppe -> Feld, Feld -> Glaswand, Feld -> Park-Durchgang, Feld -> Fusions-Treppe
    st_ = sc.layout["stations"]
    portal = st_["AgePortal"]
    half = cfg["lobby"]["portalField"]["size"] / 2
    fx, fz = portal["pos"]
    pw = pl["path"] / 2
    pe = pl["pathEdge"]
    park = st_["ParkPortal"]
    fus = st_["Fusion"]
    fdef = lk["fuser"]
    fus_front = fus["pos"][0] - fus["size"][1] / 2 - fdef["steps"] * fdef["stepDepth"]
    paths = [
        ("x", fx - pw, fx + pw, p["zMin"] + band, fz - half),
        ("x", fx - pw, fx + pw, fz + half, p["zMax"] - band),
        ("z", park["pos"][0] + 6, fx - half, park["pos"][1] - pw, park["pos"][1] + pw),
        ("z", fx + half, fus_front, fus["pos"][1] - pw, fus["pos"][1] + pw),
    ]
    for axis, x0, x1, z0, z1 in paths:
        if axis == "x":
            ctx.rect("Path", x0, x1, z0, z1, 0, hts["path"], col["path"], **ov)
            ctx.rect("PathEdge", x0, x0 + pe, z0, z1, 0, hts["pathEdge"], col["pathEdge"], **ov)
            ctx.rect("PathEdge", x1 - pe, x1, z0, z1, 0, hts["pathEdge"], col["pathEdge"], **ov)
        else:
            ctx.rect("Path", x0, x1, z0, z1, 0, hts["path"], col["path"], **ov)
            ctx.rect("PathEdge", x0, x1, z0, z0 + pe, 0, hts["pathEdge"], col["pathEdge"], **ov)
            ctx.rect("PathEdge", x0, x1, z1 - pe, z1, 0, hts["pathEdge"], col["pathEdge"], **ov)
    # Medaillon unter dem Spawn
    sp = cfg["spawn"]["pos"]
    cyl_y(ctx, "SpawnMedallion", sp[0], 0, hts["medallion"], sp[1], pl["medallion"], col["border"], **ov)


def portal_field(sc, ctx, st):
    cfg = sc.cfg
    f = look()["field"]
    hts = f["heights"]
    col, mat = st["col"], st["mat"]
    portal = sc.layout["stations"]["AgePortal"]
    cx, cz = portal["pos"]
    half = cfg["lobby"]["portalField"]["size"] / 2
    ov = {"shadow": False, "material": mat["plazaAlt"]}
    ln = {"shadow": False, "material": mat["stone"]}
    ctx.rect("FieldBase", cx - half, cx + half, cz - half, cz + half, 0, hts["base"], col["fieldBase"], **ov)
    fr = f["frame"]
    ctx.rect("FieldFrame", cx - half, cx + half, cz - half, cz - half + fr, 0, hts["frame"], col["fieldLine"], **ln)
    ctx.rect("FieldFrame", cx - half, cx + half, cz + half - fr, cz + half, 0, hts["frame"], col["fieldLine"], **ln)
    ctx.rect("FieldFrame", cx - half, cx - half + fr, cz - half + fr, cz + half - fr, 0, hts["frame"], col["fieldLine"], **ln)
    ctx.rect("FieldFrame", cx + half - fr, cx + half, cz - half + fr, cz + half - fr, 0, hts["frame"], col["fieldLine"], **ln)
    co = f["corner"]
    for sx in (-1, 1):
        for sz in (-1, 1):
            d = half - fr - co * 0.75
            ctx.box("FieldCorner", (cx + sx * d, hts["corner"] / 2, cz + sz * d), (co, hts["corner"], co), col["plazaAlt"], yaw=45,
                    **ov)
    cyl_y(ctx, "FieldInner", cx, 0, hts["inner"], cz, f["innerRadius"] * 2, col["fieldInner"], **ov)
    r = f["circleRadius"]
    w = f["circleWidth"]
    nseg = int(f["circleSegments"])
    for i in range(nseg):
        t0 = i / nseg * math.pi * 2
        t1 = (i + 1) / nseg * math.pi * 2
        ctx.along("FieldCircle", cx + math.cos(t0) * r, cz + math.sin(t0) * r, cx + math.cos(t1) * r, cz + math.sin(t1) * r, 0, w, 0,
                  hts["circle"], col["fieldLine"], extra=w * 0.5, **ln)
    rw = f["rayWidth"]
    for k in range(8):
        a = k * math.pi / 4
        diag = k % 2 == 1
        r1 = (half - fr - co * 1.5) * math.sqrt(2) if diag else half - fr
        r0 = f["innerRadius"]
        ctx.along("FieldRay", cx + math.cos(a) * r0, cz + math.sin(a) * r0, cx + math.cos(a) * r1, cz + math.sin(a) * r1, 0, rw, 0,
                  hts["ray"], col["fieldLine"], **ln)


def wall_edges(sc):
    L = sc.layout["lobby"]
    cl = sc.cfg["lobby"]
    p = L["plaza"]
    ch = cl["plaza"]["frontChamfer"]
    tw = cl["tribune"]["width"] / 2
    op = L["opening"]
    nk = L["nook"]
    return [
        (p["xMin"], p["zMin"], -tw, p["zMin"]),
        (tw, p["zMin"], p["xMax"], p["zMin"]),
        (p["xMax"], p["zMin"], p["xMax"], p["zMax"] - ch),
        (p["xMax"], p["zMax"] - ch, p["xMax"] - ch, p["zMax"]),
        (p["xMin"] + ch, p["zMax"], p["xMin"], p["zMax"] - ch),
        (p["xMin"], p["zMax"] - ch, p["xMin"], op["zMax"]),
        (p["xMin"], op["zMin"], p["xMin"], p["zMin"]),
        (nk["xMax"], nk["zMax"], nk["xMin"], nk["zMax"]),
        (nk["xMin"], nk["zMax"], nk["xMin"], nk["zMin"]),
        (nk["xMin"], nk["zMin"], nk["xMax"], nk["zMin"]),
    ]


def plaza_walls(sc, ctx, st):
    cl = sc.cfg["lobby"]
    w = cl["wall"]
    b = cl["boundary"]
    lw = look()["wall"]
    col, mat = st["col"], st["mat"]
    t = w["thickness"]
    body = w["height"] - lw["capHeight"]
    seen = set()
    pil = []
    for e in wall_edges(sc):
        ctx.along("Wall", e[0], e[1], e[2], e[3], t / 2, t, 0, body, col["stone"], extra=t, material=mat["stone"])
        capw = t + 2 * lw["capOverhang"]
        ctx.along("WallCap", e[0], e[1], e[2], e[3], t / 2, capw, body, w["height"], col["cap"], extra=capw, material=mat["concrete"])
        ctx.along("Boundary", e[0], e[1], e[2], e[3], t / 2, t, w["height"], b["height"], col["stone"], extra=t, transparency=1.0,
                  shadow=False)
        dx, dz = e[2] - e[0], e[3] - e[1]
        ln = math.hypot(dx, dz)
        ux, uz = dx / ln, dz / ln
        yaw = math.degrees(math.atan2(-uz, ux))
        n = max(1, int(math.floor(ln / lw["pilasterEvery"] + 0.5)))
        for i in range(n + 1):
            px = e[0] + dx * i / n + uz * t / 2
            pz = e[1] + dz * i / n - ux * t / 2
            key = (math.floor(px + 0.5), math.floor(pz + 0.5))  # wie Luau math.floor(x + 0.5)
            if key in seen:
                continue
            seen.add(key)
            pil.append((px, pz, yaw))
    ps, ph = lw["pilaster"], lw["pilasterHeight"]
    for px, pz, yaw in pil:
        ctx.box("Pilaster", (px, (ph - lw["pilasterCap"]) / 2, pz), (ps, ph - lw["pilasterCap"], ps), col["stoneDark"], yaw=yaw,
                material=mat["stone"])
        ctx.box("PilasterCap", (px, ph - lw["pilasterCap"] / 2, pz), (ps + 0.6, lw["pilasterCap"], ps + 0.6), col["cap"], yaw=yaw,
                material=mat["concrete"], shadow=False)


def plaza_decor(sc, ctx, st):
    lk = look()["decor"]
    every = max(1, int(lk["lanternLightEvery"]))
    for i, pos in enumerate(lk["lanterns"]):
        lantern(ctx, pos[0], pos[1], st, light=(i % every == 0))
    for entry in lk["planters"]:
        planter(ctx, entry, st)
    for bdef in lk["benches"]:
        cf = CF.new(bdef[0], 0, bdef[1]) * CF.angles(0, math.radians(bdef[2]), 0)
        bench(ctx, "PlazaBench", cf, bdef[3], st)


# ---------------------------------------------------------------------------
# LobbyDetail/Tribune
# ---------------------------------------------------------------------------

def tribune(sc, ctx, st):
    cfg = sc.cfg
    tr = cfg["lobby"]["tribune"]
    T = sc.layout["lobby"]["tribune"]
    lt = look()["tribune"]
    col, mat = st["col"], st["mat"]
    shop = cfg["stationColors"]["Shop"]
    front, back = T["zMax"], T["zMin"]
    hw, sw = tr["width"] / 2, tr["stairWidth"] / 2
    riser = mix(col["stone"], WHITE, 0.12)
    for k in range(1, tr["rows"] + 1):
        z1 = front - (k - 1) * tr["rowDepth"]
        top = k * tr["rowRise"]
        ctx.rect("RowW%d" % k, -hw, -sw, back, z1, 0, top, riser, material=mat["stone"])
        ctx.rect("RowE%d" % k, sw, hw, back, z1, 0, top, riser, material=mat["stone"])
        s0, s1 = z1 - lt["seatInset"] - lt["seatDepth"], z1 - lt["seatInset"]
        ctx.rect("SeatW%d" % k, -hw + 0.5, -sw - 0.5, s0, s1, top, top + lt["seatHeight"], col["wood"], material=mat["planks"])
        ctx.rect("SeatE%d" % k, sw + 0.5, hw - 0.5, s0, s1, top, top + lt["seatHeight"], col["wood"], material=mat["planks"])
    ctx.rect("FrontTrim", -hw, -sw, front, front + 0.3, 0.6, 2.4, shop, shadow=False)
    ctx.rect("FrontTrim", sw, hw, front, front + 0.3, 0.6, 2.4, shop, shadow=False)
    # Mitteltreppe mit Geländer
    depth = tr["rows"] * tr["rowDepth"]
    steps = max(1, int(math.floor(depth / tr["stairStepDepth"] + 0.5)))
    top_y = tr["rows"] * tr["rowRise"]
    rise = top_y / steps
    stair_col = mix(col["stone"], WHITE, 0.25)
    for k in range(1, steps + 1):
        ctx.rect("Stair%d" % k, -sw, sw, back, front - (k - 1) * tr["stairStepDepth"], 0, k * rise, stair_col, material=mat["stone"],
                 shadow=False)
    zb = front - tr["stairStepDepth"] / 2
    zt = front - (steps - 1) * tr["stairStepDepth"] - tr["stairStepDepth"] / 2
    for side in (-1, 1):
        x = side * (sw - 0.4)
        cyl_between(ctx, "StairRail", (x, rise + 3, zb), (x, top_y + 3, zt), 0.35, col["metalDark"], material=mat["metal"], **deco())
        cyl_y(ctx, "StairPost", x, rise, rise + 3, zb, 0.45, col["metalDark"], material=mat["metal"], **deco())
        cyl_y(ctx, "StairPost", x, top_y, top_y + 3, zt, 0.45, col["metalDark"], material=mat["metal"], **deco())
    # Seitenwände: unten, Schräge, hinten bis zum Dach
    roof_y = tr["roofHeight"]
    row_top_front = front - (tr["rows"] - 1) * tr["rowDepth"]
    high = top_y + 2
    for side in (-1, 1):
        x0 = -hw - tr["sideWall"] if side < 0 else hw
        x1 = x0 + tr["sideWall"]
        ctx.rect("SideWall", x0, x1, back, front, 0, lt["sideLow"], col["stone"], material=mat["stone"])
        cx, cz = (x0 + x1) / 2, (row_top_front + front) / 2
        wedge(ctx, "SideRamp", CF.new(cx, (lt["sideLow"] + high) / 2, cz) * CF.angles(0, math.pi, 0),
              (x1 - x0, high - lt["sideLow"], front - row_top_front), col["stone"], material=mat["stone"])
        ctx.rect("SideTower", x0, x1, back, row_top_front, lt["sideLow"], roof_y, col["stone"], material=mat["stone"])
    ctx.rect("BackWall", -hw - tr["sideWall"], hw + tr["sideWall"], back - tr["sideWall"], back, 0, roof_y, col["stone"],
             material=mat["stone"])
    # Dach (vorne tiefer), Blende mit Schild, Rippen, Träger, Stützen, Lampen, Fahnen
    r_front = front + lt["roofFront"]
    r_back = back - tr["sideWall"]
    y_f, y_b = roof_y - lt["roofDrop"], roof_y + lt["roofRise"]
    span = r_front - r_back
    theta = math.atan2(y_b - y_f, span)
    slope = math.hypot(span, y_b - y_f)
    rw = tr["width"] + 2 * tr["sideWall"] + 6
    zc, yc = (r_front + r_back) / 2, (y_f + y_b) / 2
    rt = lt["roofThickness"]
    ctx.part("Roof", CF.new(0, yc, zc) * CF.angles(theta, 0, 0), (rw, rt, slope), col["roof"], material=mat["concrete"], roof=True)
    ctx.box("RoofFascia", (0, y_f - 0.6, r_front + 0.4), (rw + 0.4, 2.6, 1.0), shop, material="SmoothPlastic", roof=True)
    S_sign(ctx, "ShopSign", CF.new(0, y_f - 0.6, r_front + 0.95) * CF.angles(0, math.pi, 0), (40, 2.2, 0.2), shop,
           [{"text": look()["text"]["shopSign"], "color": WHITE, "font": "LuckiestGuy"}], WHITE, 30)
    nrib = int(lt["roofRibs"])
    for i in range(nrib):
        x = -rw / 2 + 2 + i * (rw - 4) / (nrib - 1)
        ctx.part("RoofRib", CF.new(x, yc, zc) * CF.angles(theta, 0, 0) * CF.new(0, rt / 2 + 0.4, 0), (0.8, 0.8, slope - 1),
                 col["metal"], material=mat["metal"], shadow=False, roof=True)
    beam_y = y_f - rt / 2 - 0.7
    pz = r_front - 1
    ctx.box("RoofBeam", (0, beam_y, pz), (rw - 4, 1.2, 1.2), col["metalDark"], material=mat["metal"], shadow=False)
    ps = lt["postSize"]
    for x in lt["posts"]:
        cyl_y(ctx, "RoofPost", x, 0.8, beam_y, pz, ps, col["metalDark"], material=mat["metal"])
        ctx.box("RoofPostFoot", (x, 0.4, pz), (ps + 0.8, 0.8, ps + 0.8), col["stoneDark"], material=mat["stone"])
    for x in lt["lamps"]:
        ctx.box("RoofLamp", (x, beam_y - 1.0, pz), (2, 0.8, 2), col["glow"], material=NEON, shadow=False)
    fh = lt["flagHeight"]
    fl = lt["flag"]
    for side in (-1, 1):
        x = side * (rw / 2 - 1)
        cyl_y(ctx, "FlagPole", x, y_f, y_f + fh, r_front - 1, 0.35, col["metalDark"], material=mat["metal"], **deco())
        wedge(ctx, "Flag", CF.new(x + side * fl[1] / 2, y_f + fh - fl[0] / 2 - 0.2, r_front - 1) * CF.angles(0, -side * math.pi / 2, 0),
              (0.2, fl[0], fl[1]), col["accent"] if side < 0 else shop, **deco())


def S_sign(ctx, name, cf, size, background, lines, text_color, pps=24):
    return ctx.sign(name, cf, size, background, lines, text_color, pps)


# ---------------------------------------------------------------------------
# LobbyDetail/Glass: Glaswand, Eck-Pfeiler mit Lampen, Zuschauerbänke
# ---------------------------------------------------------------------------

def glass_wall(sc, ctx, st):
    cfg = sc.cfg
    g = cfg["glass"]
    lg = look()["glass"]
    G = sc.layout["glass"]
    col, mat = st["col"], st["mat"]
    z0, z1 = G["z"], G["z"] + G["thickness"]
    top = G["top"]
    pane = ctx.rect("GlassPane", G["xMin"], G["xMax"], z0, z1, 0, top, col["glass"], transparency=lg["transparency"], shadow=False,
                    material="Glass")
    if pane:
        pane.reflectance = lg["reflectance"]
    ctx.rect("GlassCurb", G["xMin"], G["xMax"], z0 - 1.2, z1 + 1.2, 0, lg["curbHeight"], col["cap"], material=mat["concrete"])
    count = max(1, int(math.floor((G["xMax"] - G["xMin"]) / g["postSpacing"] + 0.5)))
    step = (G["xMax"] - G["xMin"]) / count
    for i in range(count + 1):
        x = G["xMin"] + i * step
        ctx.rect("GlassPost", x - g["post"] / 2, x + g["post"] / 2, z0 - 0.6, z1 + 0.6, 0, top, col["metal"], material=mat["metal"])
    ctx.rect("GlassRail", G["xMin"], G["xMax"], z0 - 0.6, z1 + 0.6, top - g["rail"], top, col["metal"], material=mat["metal"])
    ctx.rect("GlassCoping", G["xMin"] - 1, G["xMax"] + 1, z0 - 1, z1 + 1, top, top + 0.6, col["cap"], material=mat["concrete"],
             shadow=False)
    for y in lg["mullions"]:
        ctx.rect("GlassMullion", G["xMin"], G["xMax"], z0 - 0.4, z1 + 0.4, y - 0.4, y + 0.4, col["metal"], material=mat["metal"],
                 shadow=False)
    rh = lg["railHeight"]
    cyl_between(ctx, "GlassHandrail", (G["xMin"], rh, z0 - 0.9), (G["xMax"], rh, z0 - 0.9), 0.5, col["metalDark"],
                material=mat["metal"], **deco())
    pw = lg["pillar"]
    ptop = top + lg["pillarExtra"]
    for side in (-1, 1):
        x = side * (G["xMax"] + pw / 2)
        zc = (z0 + z1) / 2
        ctx.box("GlassPillar", (x, ptop / 2, zc), (pw, ptop, pw), col["stoneDark"], material=mat["stone"])
        ctx.box("GlassPillarCap", (x, ptop + 0.6, zc), (pw + 1.2, 1.2, pw + 1.2), col["cap"], material=mat["concrete"])
        house = CF.new(x, ptop + 2.6, zc + 0.6) * CF.angles(0, math.pi, 0) * CF.angles(math.radians(-lg["lampTilt"]), 0, 0)
        ctx.part("GlassLampHousing", house, (7.2, 2.8, 1.4), col["metalDark"], material=mat["metal"], shadow=False)
        for lx in (-1.8, 1.8):
            ctx.part("GlassLamp", house * CF.new(lx, 0, -0.75), (3.0, 2.0, 0.3), col["glow"], material=NEON, shadow=False)


def spectator_benches(sc, ctx, st):
    b = sc.cfg["lobby"]["benches"]
    for z in b["rows"]:
        for side in (-1, 1):
            for j in range(1, b["perSide"] + 1):
                x0 = b["aisleHalf"] + (j - 1) * (b["length"] + b["gap"])
                cf = CF.new(side * (x0 + b["length"] / 2), 0, z) * CF.angles(0, math.pi, 0)
                bench(ctx, "Bench", cf, b["length"], st)


# ---------------------------------------------------------------------------
# LobbyDetail/Stations: Eier, Tafeln, Portale, Kampf-Terminal, Handels-Ecke, VIP
# ---------------------------------------------------------------------------

def to_local(d, x, y, z):
    return S.frame_of(d).inverse().point((x, y, z))


def egg_radius(egg, h):
    a, b = egg[0] / 2, egg[1] / 2
    q = 1 - (h / b) ** 2
    return a * math.sqrt(max(0.0, q))


def egg_shop(sc, ctx, d, st):
    cfg = sc.cfg
    e = cfg["eggs"]
    le = look()["eggs"]
    col, mat = st["col"], st["mat"]
    S.zone_for(sc, ctx, d)
    names = pack_names()
    half = math.ceil(len(e["list"]) / 2)
    ped, egg = e["pedestal"], e["egg"]
    for i, entry in enumerate(e["list"], start=1):
        side = -1 if i <= half else 1
        j = half - i + 1 if i <= half else i - half
        x = side * (e["firstX"] + (j - 1) * e["spacing"])
        z = e["z"] + (j - 1) * e["arc"]
        c = entry["color"]
        glow = int(le["glow"].get(entry["pack"], 0))
        pl = le["plinth"]
        ph = ped[1]
        ctx.box("EggPlinth", (x, pl / 2, z), (ped[0] + 0.8, pl, ped[2] + 0.8), col["stoneDark"], material=mat["stone"])
        cyl_y(ctx, "EggColumn", x, pl, ph - le["plate"], z, ped[0] - 1, col["stoneLight"], material=mat["stone"])
        cyl_y(ctx, "EggPlate", x, ph - le["plate"], ph, z, ped[0], col["gold"] if glow >= 2 else col["metal"], material=mat["metal"])
        cyl_y(ctx, "EggRing", x, ph, ph + le["ring"], z, ped[0] - 0.6, c, material=NEON, **deco())
        S_sign(ctx, "EggName", CF.new(x, (pl + ph - le["plate"]) / 2, z + (ped[0] - 1) / 2 + 0.05) * CF.angles(0, math.pi, 0),
               (ped[0] - 1.6, 1.0, 0.2), col["screen"],
               [{"text": names.get(entry["pack"], entry["pack"]), "color": WHITE, "font": "FredokaOne"}], WHITE, 40)
        cy = ph + le["ring"] + le["hover"] + egg[1] / 2
        shell = ellipsoid(ctx, "Egg_" + entry["pack"], CF.new(x, cy, z), egg, c, pack=entry["pack"], **deco())
        shell.reflectance = le["reflectance"]
        h1 = -0.2
        r1 = egg_radius(egg, h1)
        cyl_y(ctx, "EggBand", x, cy + h1 - 0.275, cy + h1 + 0.275, z, 2 * r1 + 0.16, mix(c, WHITE, 0.55),
              material=NEON if glow >= 2 else "SmoothPlastic", **deco())
        h2 = egg[1] / 2 * 0.45
        r2 = egg_radius(egg, h2)
        cyl_y(ctx, "EggBand", x, cy + h2 - 0.175, cy + h2 + 0.175, z, 2 * r2 + 0.16, mix(c, BLACK, 0.25), **deco())
        for s, h in enumerate((-egg[1] / 2 * 0.5, egg[1] / 2 * 0.2, egg[1] / 2 * 0.72)):
            ang = i * 1.7 + s * 2.1
            rr = egg_radius(egg, h) - 0.12
            ball(ctx, "EggSpot", (x + math.cos(ang) * rr, cy + h, z + math.sin(ang) * rr), le["spot"], mix(c, WHITE, 0.7), **deco())
        if glow >= 2:
            ellipsoid(ctx, "EggAura", CF.new(x, cy, z), (egg[0] * 1.2, egg[1] * 1.16, egg[2] * 1.2), c, material=NEON,
                      transparency=0.82, **deco())
        ctx.marker("EggPrompt", CF.new(x, 3, z + ped[2] / 2 + 2))
    c2 = ctx.sub(S.frame_of(d))
    tr = cfg["lobby"]["tribune"]
    S.finish_zone(sc, d["zone"], c2, to_local(d, 0, 3, e["z"] + 6),
                  to_local(d, 0, tr["roofHeight"] + tr["roofThickness"] + cfg["labels"]["above"], d["pos"][1] - 16))


def boards(sc, ctx, d, st):
    cfg = sc.cfg
    b = cfg["boards"]
    lb = look()["boards"]
    col, mat = st["col"], st["mat"]
    color = cfg["stationColors"]["Leaderboards"]
    c = S.zone_for(sc, ctx, d)
    defs = sc.data.get("boards") or []
    by_id = {x["id"]: x for x in defs}
    order = [x["id"] for x in defs]
    bw, bh = b["size"]
    first = 0
    screen_h = 2 * bh + 3 * b["gapY"]
    n_screens = len(b["perScreen"])
    total_w = n_screens * b["screenWidth"] + (n_screens - 1) * b["screenGap"] + 4
    c.box("BoardPlinth", (0, 0.4, 0.3), (total_w, 0.8, 5), col["stoneDark"], material=mat["stone"])
    fw = lb["frame"]
    for s, count in enumerate(b["perScreen"], start=1):
        ids = order[first:first + count]
        first += count
        sx = (s - (n_screens + 1) / 2) * (b["screenWidth"] + b["screenGap"])
        top = b["bottom"] + screen_h
        mid_y = b["bottom"] + screen_h / 2
        c.box("Screen", (sx, mid_y, 0), (b["screenWidth"], screen_h, 1), col["screen"])
        c.box("ScreenGlow", (sx, mid_y, 0.3), (b["screenWidth"] + 1.2, screen_h + 1.2, 0.6), color, material=NEON, shadow=False)
        gw, gh = b["screenWidth"] + 1.2, screen_h + 1.2
        c.box("ScreenFrame", (sx, mid_y + gh / 2 + fw / 2, 0), (gw + 2 * fw, fw, 2), col["metalDark"], material=mat["metal"])
        c.box("ScreenFrame", (sx, mid_y - gh / 2 - fw / 2, 0), (gw + 2 * fw, fw, 2), col["metalDark"], material=mat["metal"])
        for lx in (-1, 1):
            c.box("ScreenFrame", (sx + lx * (gw / 2 + fw / 2), mid_y, 0), (fw, gh, 2), col["metalDark"], material=mat["metal"])
        cap_y = mid_y + gh / 2 + fw
        c.box("ScreenCap", (sx, cap_y + lb["capHeight"] / 2, 0.2), (gw + 2 * fw + 1.2, lb["capHeight"], 3.2), col["metalDark"],
              material=mat["metal"])
        title = lb["titles"][(s - 1) % len(lb["titles"])]
        S_sign(c, "ScreenTitle", CF.new(sx, cap_y + lb["capHeight"] + lb["signHeight"] / 2, 0.2), (b["screenWidth"] - 4,
               lb["signHeight"], 0.4), color, [{"text": title, "color": WHITE, "font": "LuckiestGuy"}], WHITE, 30)
        for lx in (-1, 1):
            c.box("ScreenLamp", (sx + lx * (b["screenWidth"] / 2 - 3), cap_y + 0.2, -1.8), (1.6, 0.8, 1.2), col["glow"], material=NEON,
                  shadow=False)
        leg_h = mid_y - gh / 2 - fw
        for lx in (-1, 1):
            x = sx + lx * lb["legOffset"]
            c.box("ScreenLeg", (x, leg_h / 2, 0.3), (1.6, leg_h, 1.6), col["metalDark"], material=mat["metal"])
            c.box("ScreenFoot", (x, 1.0, 0.3), (3.2, 0.4, 3.2), col["metalDark"], material=mat["metal"], shadow=False)
        cols = math.ceil(len(ids) / 2)
        for j, board_id in enumerate(ids, start=1):
            r = (j - 1) // cols
            cc = (j - 1) % cols
            in_row = min(cols, len(ids) - r * cols)
            x = sx + (cc - (in_row - 1) / 2) * (bw + b["gapX"])
            y = top - b["gapY"] - bh / 2 - r * (bh + b["gapY"])
            S.board(sc, c, board_id, by_id.get(board_id), CF.new(x, y, -0.7), (bw, bh, 0.4))
    S.finish_zone(sc, d["zone"], c, (0, 3, -6), (0, d["height"] + cfg["labels"]["above"], 0))


def swirl_arm_points(n_arms, n_seg, r0, r1, turn, k_arm):
    pts = []
    for i in range(n_seg + 1):
        t = i / n_seg
        a = k_arm * 2 * math.pi / n_arms + math.radians(turn) * t
        r = r0 + (r1 - r0) * t
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return pts


def age_portal(sc, ctx, d, st):
    cfg = sc.cfg
    r = cfg["ring"]
    lp = look()["portal"]
    lt = look()["text"]
    pc = lp["colors"]
    col, mat = st["col"], st["mat"]
    bo = cfg["blockout"]
    color = cfg["stationColors"]["AgePortal"]
    ages = cfg["ages"]
    nxt = ages[sc.age_index] if sc.age_index < len(ages) else None
    c = S.zone_for(sc, ctx, d)
    sc.zones[d["zone"]]["targetAge"] = nxt["id"] if nxt else ""
    base = r["base"]
    # Sockel: zwei runde Stufen und Platte (Oberkante = base[2])
    cyl_y(c, "DaisLow", 0, 0, 1, 0, lp["daisLow"], col["stoneLight"], material=mat["stone"])
    cyl_y(c, "DaisHigh", 0, 1, 2, 0, lp["daisHigh"], mix(col["stone"], WHITE, 0.15), material=mat["stone"])
    c.box("Base", (0, base[1] - 0.5, 0), (base[0] - 2, 1, base[2] - 2), col["stone"], material=mat["stone"])
    center_y = base[1] + r["outerRadius"]
    mid = r["outerRadius"] - r["thickness"] / 2
    c.ring("Ring", center_y, mid, mid, r["thickness"], r["depth"], r["segments"], col["ring"], material=mat["rock"])
    inner = r["outerRadius"] - r["thickness"]
    lip = lp["lipThickness"]
    c.ring("RingLip", center_y, inner + lip / 2 - 0.3, inner + lip / 2 - 0.3, lip, r["depth"] + 1, r["segments"],
           mix(col["ring"], BLACK, 0.3), material=mat["rock"])
    rs = lp["runeSize"]
    nr = int(lp["runes"])
    for face in (-1, 1):
        for k in range(nr):
            a = math.pi * 2 * (k + 0.5) / nr
            c.part("Rune", CF.new(math.cos(a) * mid, center_y + math.sin(a) * mid, face * (r["depth"] / 2 + rs[2] / 2 - 0.1)) *
                   CF.angles(0, 0, a), rs, pc["rune"], material=NEON, shadow=False, fx="Pulse")
    ks = lp["keystone"]
    ktop = center_y + r["outerRadius"]
    c.box("Keystone", (0, ktop - ks[1] / 2 + 1, 0), ks, col["stoneLight"], material=mat["stone"])
    for face in (-1, 1):
        ball(c, "KeystoneGem", (0, ktop - ks[1] / 2 + 1, face * (ks[2] / 2 + 0.2)), 2.4, pc["rune"], material=NEON, shadow=False)
    for side in (-1, 1):
        c.box("Buttress", (side * 14.5, base[1] + 3, 0), (5, 6, r["depth"] + 2), col["stone"], material=mat["stone"])
        wedge(c, "ButtressSlope", CF.new(side * 19.5, base[1] + 3, 0) * CF.angles(0, -side * math.pi / 2, 0), (r["depth"] + 2, 6, 5),
              col["stone"], material=mat["stone"])
    # Strudel: Plane (Vertrag) + Rückseite + Innenscheibe + Arme + Kern + Partikel-Träger
    S.portal_core(sc, c, pc["swirl"], {"shape": "disk", "width": r["planeDiameter"], "height": r["planeDiameter"],
                                       "centerY": center_y, "swirlCount": r["swirlCount"], "swirlSize": r["swirlSize"]})
    for p in sc.parts[-(int(r["swirlCount"]) + 1):]:
        p.extra["dimmed"] = True
    cyl_z(c, "SwirlBack", 0, center_y, 0.3, 0.7, r["planeDiameter"] + 0.4, pc["swirlBack"], material=NEON, shadow=False,
          dimmed=True)
    cyl_z(c, "SwirlInner", 0, center_y, -0.65, -0.35, r["planeDiameter"] * 0.62, pc["swirlInner"], material=NEON, transparency=0.3,
          shadow=False, dimmed=True)
    na, ns = int(lp["arms"]), int(lp["armSegments"])
    rad = r["planeDiameter"] / 2
    for k in range(na):
        pts = swirl_arm_points(na, ns, 1.5, rad - 1, lp["armTurn"], k)
        for i in range(ns):
            a, b = pts[i], pts[i + 1]
            w = 1.1 * (1 - 0.5 * i / ns)
            beam(c, "SwirlArm", (a[0], center_y + a[1], -0.8), (b[0], center_y + b[1], -0.8), w, 0.25, pc["arm"], material=NEON,
                 transparency=0.15, shadow=False, dimmed=True)
    ball(c, "SwirlCore", (0, center_y, -0.9), 3.2, pc["core"], material=NEON, shadow=False, dimmed=True)
    c.box("SwirlFx", (0, center_y, 0), (r["planeDiameter"] + 1, r["planeDiameter"] + 1, 1), pc["swirl"], transparency=1.0,
          shadow=False)
    # Sperre (LockVisual): Barriere, Projektor-Knoten, Schild
    cyl_z(c, "LockBarrier", 0, center_y, -(r["depth"] - 1) / 2, (r["depth"] - 1) / 2, r["planeDiameter"] + 2, bo["locked"],
          material="ForceField", transparency=0.7, shadow=False, lock=True)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        rr = inner + 0.4
        c.part("LockNode", CF.new(math.cos(a) * rr, center_y + math.sin(a) * rr, -(r["depth"] / 2 + 0.7)) * CF.angles(0, 0, a),
               (1.4, 1.4, 0.8), bo["locked"], material=NEON, shadow=False, lock=True)
    sl = lp["stele"]
    zs = lp["steleZ"]
    target = nxt["name"] if nxt else sc.age["name"]
    S_sign(c, "Stele", CF.new(0, 2 + sl[1] / 2, zs), sl, col["stoneLight"],
           [{"text": lt["portalNext"] if nxt else lt["portalLast"], "color": WHITE, "weight": 0.8},
            {"text": target.upper(), "color": col["accent"], "weight": 1.4, "font": "LuckiestGuy"}], WHITE, 24)
    first = ages[0]["name"]
    hint = mapcfg.fill(lt["lockHint"], {"age": nxt["name"]}) if nxt else mapcfg.fill(lt["lastHint"], {"first": first})
    lc = look()["colors"]
    sign = S_sign(c, "LockSign", CF.new(0, 2 + sl[1] / 2, zs - sl[2] / 2 - 0.15), (sl[0] - 0.6, sl[1] - 0.4, 0.2), lc["lockSign"],
                  [{"text": lt["lockTitle"].upper() if nxt else lt["portalLast"].upper(), "color": bo["locked"], "weight": 1.2,
                    "font": "LuckiestGuy"},
                   {"text": hint, "color": WHITE, "weight": 0.9}], WHITE, 24)
    sign.extra["lock"] = True
    sub = mapcfg.fill(cfg["text"]["agePortalNext"], {"age": nxt["name"]}) if nxt else cfg["text"]["agePortalLast"]
    S.finish_zone(sc, d["zone"], c, (0, 3, -(base[2] / 2 + 3)), (0, d["height"] + cfg["labels"]["above"], 0), subtitle=sub)


def park_portal(sc, ctx, d, st):
    cfg = sc.cfg
    pr = cfg["parkRing"]
    lp = look()["parkPortal"]
    col, mat = st["col"], st["mat"]
    color = cfg["stationColors"]["Park"]
    water = col["water"]
    c = S.zone_for(sc, ctx, d)
    c.box("Base", (0, pr["base"] / 2, 0), (pr["width"] + 6, pr["base"], pr["depth"] + 2), col["stone"], material=mat["stone"])
    stp = lp["step"]
    c.box("BaseStep", (0, stp[1] / 2, -(pr["depth"] + 2) / 2 - stp[2] / 2), stp, col["stoneLight"], material=mat["stone"])
    center_y = pr["base"] + pr["height"] / 2
    ra = pr["width"] / 2 - pr["thickness"] / 2
    rb = pr["height"] / 2 - pr["thickness"] / 2
    ring_col = mix(col["stone"], col["foliage"], 0.18)
    c.ring("Ring", center_y, ra, rb, pr["thickness"], pr["depth"], pr["segments"], ring_col, material=mat["rock"])
    lip = lp["lipThickness"]
    ia = pr["width"] / 2 - pr["thickness"] + lip / 2 - 0.2
    ib = pr["height"] / 2 - pr["thickness"] + lip / 2 - 0.2
    c.ring("RingLip", center_y, ia, ib, lip, pr["depth"] + 0.8, pr["segments"], mix(ring_col, BLACK, 0.3), material=mat["rock"])
    oa, ob = pr["width"] / 2, pr["height"] / 2
    for m in lp["moss"]:
        a = math.radians(m[0])
        ball(c, "Moss", (math.cos(a) * oa, center_y + math.sin(a) * ob, -0.6), m[1], col["foliage"], material=mat["foliage"], **deco())
    for deg in lp["stones"]:
        a = math.radians(deg)
        c.part("GlowStone", CF.new(math.cos(a) * ra, center_y + math.sin(a) * rb, -(pr["depth"] / 2 + 0.2)) * CF.angles(0, 0, a),
               (1.6, 1.2, 0.5), color, material=NEON, shadow=False, fx="Pulse")
    S.portal_core(sc, c, water, {"shape": "rect", "width": pr["plane"][0], "height": pr["plane"][1], "centerY": center_y,
                                 "swirlCount": pr["swirlCount"], "swirlSize": pr["swirlSize"]})
    c.box("PlaneInner", (0, center_y, -0.4), (pr["plane"][0] * 0.7, pr["plane"][1] * 0.78, 0.3), mix(water, WHITE, 0.4), material=NEON,
          transparency=0.4, shadow=False)
    na, ns = int(lp["arms"]), int(lp["armSegments"])
    for k in range(na):
        pts = swirl_arm_points(na, ns, 0.8, pr["plane"][0] / 2 - 0.6, 160, k)
        for i in range(ns):
            a, b = pts[i], pts[i + 1]
            beam(c, "SwirlArm", (a[0], center_y + a[1], -0.7), (b[0], center_y + b[1], -0.7), 0.7, 0.2, mix(water, WHITE, 0.7),
                 material=NEON, transparency=0.2, shadow=False)
    c.box("SwirlFx", (0, center_y, 0), (pr["plane"][0] - 1, pr["plane"][1] - 2, 0.5), water, transparency=1.0, shadow=False)
    S.finish_zone(sc, d["zone"], c, (0, 3, -6), (0, d["height"] + cfg["labels"]["above"], 0))
    # Wegweiser an der Durchgangs-Öffnung (Map-Rahmen)
    sp = lp["signpost"]
    k = ctx.sub(CF.new(sp[0], 0, sp[1]) * CF.angles(0, math.radians(sp[2]), 0))
    k.box("SignPost", (0, 3, 0.3), (0.6, 6, 0.6), col["woodDark"], material=mat["wood"])
    S_sign(k, "ParkSign", CF.new(0, 5.2, 0), (6, 1.8, 0.3), col["wood"], [{"text": look()["text"]["parkSign"] + "  >", "color": WHITE}],
           WHITE, 30)


def battle_terminal(sc, ctx, d, st):
    cfg = sc.cfg
    lt = look()["text"]
    col, mat = st["col"], st["mat"]
    color = cfg["stationColors"]["Battle"]
    c = S.zone_for(sc, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("Plinth", (0, 0.3, 0), (w, 0.6, dd + 0.4), col["stoneDark"], material=mat["stone"])
    c.box("Console", (0, 0.6 + 1.7, 0.4), (w - 2, 3.4, 4), col["metalDark"], material=mat["metal"])
    wedge(c, "ConsoleTop", CF.new(0, 4.0 + 0.7, 0.4), (w - 2, 1.4, 4), col["metalDark"], material=mat["metal"])
    alpha = math.atan2(1.4, 4)
    nrm = (0, math.cos(alpha), -math.sin(alpha))
    S_sign(c, "DeskScreen", CF.new(0, 4.7 + nrm[1] * 0.12, 0.4 + nrm[2] * 0.12) * CF.angles(math.pi / 2 - alpha, 0, 0),
           (w - 6, 3.6, 0.2), col["screen"], [{"text": lt["battleDesk"].upper(), "color": color, "font": "LuckiestGuy"}], WHITE, 30)
    c.box("Strip", (0, 3.2, 0.4 - 2 - 0.15), (w - 2, 0.5, 0.3), color, material=NEON, shadow=False)
    for lx in (-1, 1):
        c.box("DisplayLeg", (lx * 6, 5, 2.2), (0.8, 2, 0.8), col["metalDark"], material=mat["metal"])
    S_sign(c, "Display", CF.new(0, 8.25, 2.2), (w - 4, 4.5, 0.6), col["screen"],
           [{"text": lt["battleTitle"].upper(), "color": color, "weight": 1.3, "font": "LuckiestGuy"},
            {"text": lt["battleSub"], "color": WHITE, "weight": 0.8}], WHITE, 24)
    for lx in (-1, 1):
        c.box("LampPillar", (lx * (w / 2 - 0.4), 0.6 + 2.5, 0), (1.2, 5, 1.2), col["metalDark"], material=mat["metal"])
        c.box("LampCube", (lx * (w / 2 - 0.4), 5.6 + 0.8, 0), (1.6, 1.6, 1.6), color, material=NEON, shadow=False, fx="Pulse")
    S.finish_zone(sc, d["zone"], c, (0, 3, -(dd / 2 + 3)), (0, h + cfg["labels"]["above"] + 4, 0))


def trade_stand(sc, ctx, d, st):
    cfg = sc.cfg
    lt = look()["text"]
    col, mat = st["col"], st["mat"]
    color = cfg["stationColors"][d["zone"]]
    c = S.zone_for(sc, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("Base", (0, 0.3, 0), (w, 0.6, dd), col["woodLight"], material=mat["planks"])
    c.box("Back", (0, 0.6 + 4.5, dd / 2 - 0.4), (w, 9, 0.8), col["woodDark"], material=mat["planks"])
    for lx in (-1, 1):
        c.box("SideWall", (lx * (w / 2 - 0.4), 0.6 + 2, 0.5), (0.8, 4, dd - 2), col["wood"], material=mat["planks"])
    c.box("Counter", (0, 0.6 + 1.7, -dd / 2 + 2.6), (w - 4, 3.4, 2.2), col["wood"], material=mat["planks"])
    c.box("CounterTop", (0, 4.2, -dd / 2 + 2.6), (w - 3, 0.4, 2.8), col["woodLight"], material=mat["wood"])
    c.box("Accent", (0, 3.0, -dd / 2 + 1.45), (w - 5, 0.5, 0.2), color, material=NEON, shadow=False)
    for lx in (-1, 1):
        c.box("Post", (lx * (w / 2 - 0.4), 0.6 + 4, -dd / 2 + 0.6), (0.8, 8, 0.8), col["woodDark"], material=mat["wood"])
    y_b, y_f = 11, 8.6
    z_b, z_f = dd / 2, -dd / 2 - 0.6
    theta = -math.atan2(y_b - y_f, z_b - z_f)
    slope = math.hypot(z_b - z_f, y_b - y_f)
    n = 6
    for i in range(n):
        x = -w / 2 + (i + 0.5) * w / n
        c.part("Awning", CF.new(x, (y_b + y_f) / 2, (z_b + z_f) / 2) * CF.angles(theta, 0, 0), (w / n, 0.4, slope),
               color if i % 2 == 0 else WHITE, material=look()["materials"]["fabric"])
    c.box("Valance", (0, y_f - 0.5, z_f), (w, 1.0, 0.25), color, material=look()["materials"]["fabric"], shadow=False)
    S_sign(c, "TradeSign", CF.new(0, y_b + 1.5, dd / 2 - 0.4), (12, 2.6, 0.4), color,
           [{"text": lt["tradeSign"].upper(), "color": WHITE, "font": "LuckiestGuy"}], WHITE, 30)
    rar = [(176, 92, 255), (255, 176, 32), (63, 169, 255)]
    for i, rc in enumerate(rar):
        c.part("Card", CF.new(-3 + i * 3, 4.4 + 0.85, -dd / 2 + 2.9) * CF.angles(math.radians(-15), math.radians(-10 + i * 10), 0),
               (1.2, 1.7, 0.1), rc, shadow=False)
    c.box("Crate", (w / 2 + 1.6, 1.2, -dd / 2 + 2), (2.4, 2.4, 2.4), col["woodLight"], material=mat["planks"])
    c.box("Crate", (w / 2 + 1.6, 3.3, -dd / 2 + 2.2), (1.8, 1.8, 1.8), col["wood"], material=mat["planks"], yaw=15)
    cyl_y(c, "Barrel", -w / 2 - 1.6, 0, 3, -dd / 2 + 2, 2.2, col["woodDark"], material=mat["wood"])
    ball(c, "Lantern", (0, y_f - 1.4, z_f + 1.2), 1.2, col["glow"], material=NEON, shadow=False)
    for lx in (-1, 1):
        cyl_y(c, "StoolLeg", lx * 4, 0, 2.2, -dd / 2 - 2.5, 0.5, col["metalDark"], material=mat["metal"])
        cyl_y(c, "StoolSeat", lx * 4, 2.2, 2.6, -dd / 2 - 2.5, 1.8, col["woodLight"], material=mat["wood"])
    S.finish_zone(sc, d["zone"], c, (0, 3, -(dd / 2 + 3)), (0, h + cfg["labels"]["above"], 0))


def vip_lounge(sc, ctx, d, st):
    cfg = sc.cfg
    v = cfg["vip"]
    lv = look()["vip"]
    lc = look()["colors"]
    col, mat = st["col"], st["mat"]
    color = cfg["stationColors"]["VipLounge"]
    c = S.zone_for(sc, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    gold = col["gold"]
    c.box("Floor", (0, 0.3, 0), (w, 0.6, dd), mix(color, BLACK, 0.2), material=mat["fabric"], shadow=False)
    c.box("WallBack", (0, h / 2, dd / 2 - 0.75), (w, h, 1.5), color, material=mat["concrete"])
    for side in (-1, 1):
        c.box("WallSide", (side * (w / 2 - 0.75), h / 2, 0), (1.5, h, dd - 3), color, material=mat["concrete"])
    c.box("Ceiling", (0, h - 0.5, 0), (w + 1.2, 1, dd + 1.2), mix(color, BLACK, 0.3), material=mat["concrete"])
    c.box("CeilingTrim", (0, h - 1.3, 0), (w + 1.4, 0.6, dd + 1.4), gold, material=mat["metal"], shadow=False)
    dw, dh = v["doorSize"]
    zf = -dd / 2 + 0.75
    sill, win = lv["sill"], lv["window"]
    xo = w / 2
    xi = dw / 2 + 1
    for side in (-1, 1):
        x0, x1 = (-xo, -xi) if side < 0 else (xi, xo)
        c.rect("FrontSill", x0, x1, zf - 0.75, zf + 0.75, 0, sill, color, material=mat["concrete"])
        c.rect("FrontWindow", x0, x1, zf - 0.3, zf + 0.3, sill, sill + win, col["glass"], transparency=0.5, material="Glass",
               shadow=False)
        c.box("DoorPier", (side * (dw / 2 + 0.5), (sill + win) / 2, zf), (1, sill + win, 1.6), gold, material=mat["metal"])
        c.box("CornerPilaster", (side * (w / 2 - 0.5), h / 2, zf - 0.2), (1, h, 1.8), gold, material=mat["metal"])
    c.rect("FrontLintel", -xo, xo, zf - 0.75, zf + 0.75, sill + win, h - 1, color, material=mat["concrete"])
    c.box("Door", (0, dh / 2, -dd / 2 - 0.3), (dw, dh, 0.6), cfg["blockout"]["accent"], material=NEON, transparency=0.2, shadow=False)
    S_sign(c, "VipSign", CF.new(0, sill + win + (h - 1 - sill - win) / 2, zf - 0.9), (10, 2.0, 0.2), color,
           [{"text": look()["text"]["vipSign"], "color": gold, "font": "LuckiestGuy"}], WHITE, 30)
    so = lv["sofa"]
    c.box("Sofa", (0, 0.6 + so[1] / 2, dd / 2 - 1.5 - so[2] / 2), so, lc["cushion"], material=mat["fabric"])
    c.box("SofaBack", (0, 0.6 + so[1] + 1.2, dd / 2 - 1.5 - 0.5), (so[0], 2.4, 1), lc["cushion"], material=mat["fabric"])
    cyl_y(c, "TableFoot", 0, 0.6, 2.0, -0.5, 0.6, gold, material=mat["metal"])
    cyl_y(c, "TableTop", 0, 2.0, 2.3, -0.5, 3, col["glass"], material="Glass", transparency=0.3)
    rz = -dd / 2 - lv["ropeDistance"]
    rx = lv["ropeHalf"]
    for side in (-1, 1):
        cyl_y(c, "RopePost", side * rx, 0.6, 3.2, rz, 0.5, gold, material=mat["metal"], **deco())
    cyl_between(c, "Rope", (-rx, 2.7, rz), (rx, 2.7, rz), 0.3, lc["velvet"], material=mat["fabric"], **deco())
    c.marker("VipOutside", CF.new(0, 3.5, -dd / 2 - v["outsideDistance"]))
    c.marker("VipInside", CF.new(0, 0.6 + 3.5, 1))
    c.marker("VipExitAnchor", CF.new(0, 2.2, -dd / 2 + 2.5))
    S.finish_zone(sc, d["zone"], c, (0, 3, -dd / 2 - 3), (0, h - 2, -dd / 2 - 1.5))


BUILDERS = {"Shop": egg_shop, "Leaderboards": boards, "AgePortal": age_portal, "Park": park_portal, "Battle": battle_terminal,
            "Trade": trade_stand, "Vip": vip_lounge}


def stations(sc, ctx, st):
    cfg = sc.cfg
    sp = cfg["spawn"]
    size = tuple(sp["size"])
    S.spawn(sc, ctx, CF.new(sp["pos"][0], size[1] / 2, sp["pos"][1]) * CF.angles(0, math.radians(sp["face"]), 0), size,
            mix(st["col"]["plaza"], WHITE, 0.6))
    for d in cfg["stations"]:
        if d["region"] == "Lobby":
            BUILDERS[d["kind"]](sc, ctx, d, st)


def build_lobby(sc, ctx):
    st = style(sc)
    plaza_ground(sc, ctx, st)
    portal_field(sc, ctx, st)
    plaza_walls(sc, ctx, st)
    tribune(sc, ctx, st)
    glass_wall(sc, ctx, st)
    spectator_benches(sc, ctx, st)
    plaza_decor(sc, ctx, st)
    stations(sc, ctx, st)


# ---------------------------------------------------------------------------
# Regions/Fuser
# ---------------------------------------------------------------------------

def build_fuser(sc, ctx):
    cfg = sc.cfg
    st = style(sc)
    col, mat = st["col"], st["mat"]
    lf = look()["fuser"]
    fc = lf["colors"]
    d = next(s for s in cfg["stations"] if s["region"] == "Fuser")
    color = cfg["stationColors"][d["zone"]]
    c = S.zone_for(sc, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    k = w / 56
    pod = lf["podium"]
    ch = lf["chamfer"]
    pod_col = mix(col["stone"], col["metal"], 0.5)
    # Podest (Achteck), Riffelblech, Leuchtkante
    c.box("Podium", (0, pod / 2, 0), (w, pod, dd - 2 * ch), pod_col, material=mat["stone"])
    c.box("Podium", (0, pod / 2, 0), (w - 2 * ch, pod, dd), pod_col, material=mat["stone"])
    for sx in (-1, 1):
        for sz in (-1, 1):
            c.box("PodiumCorner", (sx * (w / 2 - ch), pod / 2, sz * (dd / 2 - ch)), (ch * math.sqrt(2), pod, ch * math.sqrt(2)),
                  pod_col, yaw=45, material=mat["stone"])
    pl = w - 2 * ch - 4
    c.box("PodiumPlate", (0, pod + 0.15, 0), (pl, 0.3, pl), col["metal"], material=mat["plate"], shadow=False)
    c.box("PodiumTrim", (0, pod - 1, -dd / 2 - 0.15), (w - 2 * ch, 0.5, 0.3), color, material=NEON, shadow=False, fx="Pulse")
    # Treppe mit Geländer
    nst = int(lf["steps"])
    sd = lf["stepDepth"]
    sw = 16 * k
    for i in range(1, nst + 1):
        c.rect("Stairs%d" % i, -sw / 2, sw / 2, -dd / 2 - (nst + 1 - i) * sd, -dd / 2, 0, i * pod / nst, col["stoneLight"],
               material=mat["stone"], shadow=False)
    zb, zt = -dd / 2 - nst * sd + sd / 2, -dd / 2 - sd / 2
    for side in (-1, 1):
        x = side * (sw / 2 - 0.3)
        cyl_between(c, "StairRail", (x, pod / nst + 3, zb), (x, pod + 3, zt), 0.35, col["metalDark"], material=mat["metal"], **deco())
        cyl_y(c, "StairPost", x, pod / nst, pod / nst + 3, zb, 0.45, col["metalDark"], material=mat["metal"], **deco())
        cyl_y(c, "StairPost", x, pod, pod + 3, zt, 0.45, col["metalDark"], material=mat["metal"], **deco())
    # Rückgehäuse
    hz = dd / 2 - 8
    c.box("Housing", (0, pod + 10, hz), (34 * k, 20, 12), col["metal"], material=mat["metal"])
    c.box("HousingTop", (0, pod + 20.5, hz), (34 * k + 2, 1, 14), col["metalDark"], material=mat["metal"])
    for i in range(3):
        c.box("HousingVent", (0, pod + 13 + i * 2, hz - 6.1), (26 * k, 0.6, 0.3), col["metalDark"], material=mat["metal"],
              shadow=False)
    for lx in (-1, 1):
        c.box("HousingLight", (lx * 15 * k, pod + 17, hz - 6.2), (1.4, 1.4, 0.4), color, material=NEON, shadow=False, fx="Pulse")
    for lx in (-1, 1):
        c.box("SteamVent", (lx * 12 * k, pod + 21.75, hz + 2), (2, 1.5, 2), col["metalDark"], material=mat["metal"], shadow=False,
              role="Steam")
    # Kern: Sockel, Kragen, Glas, Energie, Hülle, Ringe, Streben, Bänder, Deckel, Kuppel, Spule
    cz = 4 * k
    top = h - 3
    cyl_y(c, "CoreBase", 0, pod, pod + 3, cz, 20 * k, col["metalDark"], material=mat["metal"])
    cyl_y(c, "CoreCollar", 0, pod + 3, pod + 3.8, cz, 17.4 * k, color, material=NEON, shadow=False, fx="Pulse")
    g = cyl_y(c, "Glass", 0, pod + 3, top, cz, 16 * k, col["glass"], material="Glass", transparency=0.55, shadow=False)
    g.reflectance = 0.2
    cyl_y(c, "Energy", 0, pod + 4, top - 1, cz, 6 * k, color, material=NEON, shadow=False, role="Core")
    cyl_y(c, "EnergyShell", 0, pod + 4, top - 1, cz, 12 * k, fc["shell"], material="ForceField", transparency=0.6, shadow=False,
          role="Shell")
    for i, y in enumerate((pod + 9, pod + 17, pod + 25)):
        cyl_y(c, "EnergyRing", 0, y, y + 0.5, cz, 13.4 * k, fc["ring"], material=NEON, transparency=0.2, shadow=False, role="Ring")
    sr = 8.6 * k
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        c.box("CoreStrut", (math.cos(a) * sr, (pod + 3 + top) / 2, cz + math.sin(a) * sr), (1.2, top - pod - 3, 1.2), col["metalDark"],
              material=mat["metal"])
    for y in (pod + 13, pod + 24):
        cyl_y(c, "CoreBand", 0, y, y + 1, cz, 16 * k + 1.2, col["metalDark"], material=mat["metal"], shadow=False)
    cyl_y(c, "CoreCap", 0, top, top + 3, cz, 20 * k, col["metalDark"], material=mat["metal"])
    ellipsoid(c, "CoreDome", CF.new(0, top + 3, cz), (16 * k, 6, 16 * k), col["metal"], material=mat["metal"])
    cyl_y(c, "CoilRod", 0, top + 5, top + 11, cz, 1, col["metalDark"], material=mat["metal"])
    for y in (top + 7, top + 9):
        cyl_y(c, "CoilRing", 0, y, y + 0.5, cz, 4, look()["colors"]["copper"], material=mat["metal"], shadow=False)
    ball(c, "CoilTip", (0, top + 11.5, cz), 2, fc["ring"], material=NEON, shadow=False, role="Spark")
    # Seitentanks
    tz = 8 * k
    tank_top = pod + 1.5 + 14 * k
    for side in (-1, 1):
        tx = side * 19 * k
        liq = fc["liquid"] if side < 0 else fc["liquidAlt"]
        cyl_y(c, "TankBase", tx, pod, pod + 1.5, tz, 10 * k, col["metalDark"], material=mat["metal"])
        tg = cyl_y(c, "TankGlass", tx, pod + 1.5, tank_top, tz, 9 * k, col["glass"], material="Glass", transparency=0.45, shadow=False)
        tg.reflectance = 0.2
        cyl_y(c, "TankLiquid", tx, pod + 1.6, pod + 1.6 + 10 * k, tz, 8.2 * k, liq, material=NEON, transparency=0.2, shadow=False,
              role="Liquid")
        cyl_y(c, "TankCap", tx, tank_top, tank_top + 1.5, tz, 10 * k, col["metalDark"], material=mat["metal"])
        ellipsoid(c, "TankDome", CF.new(tx, tank_top + 1.5, tz), (8 * k, 3, 8 * k), col["metal"], material=mat["metal"])
    # Rohre (Pink/Lila) mit Leuchtringen
    py = top + 1.5
    for side in (-1, 1):
        tx = side * 19 * k
        pc = fc["pipe"] if side < 0 else fc["pipeAlt"]
        cyl_y(c, "PipeUp", tx, tank_top + 2.5, py, tz, 1.8, pc, material="SmoothPlastic")
        ball(c, "PipeElbow", (tx, py, tz), 2.6, pc, shadow=False)
        cyl_between(c, "PipeOver", (tx, py, tz), (side * 10 * k, py, cz + 1), 1.8, pc)
        for y in (tank_top + 6, tank_top + 11):
            cyl_y(c, "PipeRing", tx, y, y + 0.6, tz, 2.6, mix(pc, WHITE, 0.3), material=NEON, shadow=False, role="PipeRing")
        cyl_between(c, "PipeLow", (side * 15 * k, pod + 1, tz), (side * 10 * k, pod + 1, cz), 1.6, fc["pipeAlt"] if side < 0 else fc["pipe"],
                    shadow=False)
    for x, y, pc in ((-6, pod + 9, fc["pipe"]), (6, pod + 19, fc["pipeAlt"])):
        cyl_between(c, "PipeBack", (x * k, y, hz - 6), (x * k, y, cz + 8 * k - 0.3), 1.8, pc)
        cyl_z(c, "PipeFlange", x * k, y, hz - 6.6, hz - 5.8, 2.8, col["metalDark"], material=mat["metal"], shadow=False)
    # Bedienpulte mit Druckanzeige und Hebel
    for side in (-1, 1):
        x, z = side * 11 * k, -14 * k
        c.box("Console", (x, pod + 1.5, z), (7, 3, 3), col["metalDark"], material=mat["metal"])
        wedge(c, "ConsoleTop", CF.new(x, pod + 3.6, z), (7, 1.2, 3), col["metalDark"], material=mat["metal"])
        alpha = math.atan2(1.2, 3)
        c.part("ConsoleScreen", CF.new(x, pod + 3.6 + math.cos(alpha) * 0.1, z - math.sin(alpha) * 0.1) *
               CF.angles(math.pi / 2 - alpha, 0, 0),
               (5.4, 2.2, 0.15), color, material=NEON, shadow=False, fx="Pulse")
        for i, bc in enumerate(((255, 61, 110), (91, 224, 91), (255, 197, 49))):
            cyl_z(c, "ConsoleButton", x - 2.6 + i * 1.0, pod + 1.6, z - 1.65, z - 1.45, 0.6, bc, material=NEON, shadow=False)
        cyl_z(c, "GaugeDial", x + 1.8, pod + 1.7, z - 1.7, z - 1.5, 1.8, WHITE, shadow=False)
        c.box("GaugeNeedle", (x + 1.8, pod + 1.7 + 0.35, z - 1.78), (0.15, 0.8, 0.1), (255, 61, 110), shadow=False, role="Needle")
        cyl_between(c, "Lever", (x + 2.8, pod + 4.2, z + 0.5), (x + 2.8, pod + 5.8, z), 0.3, col["metal"], material=mat["metal"],
                    shadow=False)
        ball(c, "LeverKnob", (x + 2.8, pod + 5.9, z - 0.05), 0.8, (255, 61, 110), shadow=False)
    for lx in (-1, 1):
        c.box("FloorLight", (lx * 10 * k, pod + 0.35, -dd / 2 + 9), (0.6, 0.12, 12), color, material=NEON, shadow=False)
    S.finish_zone(sc, d["zone"], c, (0, 3, -(dd / 2 + 10)), (0, h + cfg["labels"]["above"], 0))


# ---------------------------------------------------------------------------
# Kontroll-Ansichten (nur Lobby)
# ---------------------------------------------------------------------------

def _safe_scene(data, age_id):
    """Wie scene.build, aber ein Fehler in einer fremden Region stoppt die Lobby-Bilder nicht."""
    sc = S.Scene(data, age_id)
    base = CF.new(*sc.origin)
    for name in sc.cfg["regionOrder"]:
        try:
            S.REGIONS[name](sc, S.Ctx(sc, base, name))
        except Exception as exc:  # pragma: no cover - fremder Bereich in Arbeit
            print(f"  ! Region {name} fehlgeschlagen: {exc}")
    return sc


def _views():
    import mapview as MV
    from render import Camera

    def shot(ctx, sc, pos, target, fov, title, sub, fname, open_portal=False, fog=MV.FOG_NEAR, labels=True, ratio=0.5625):
        parts = []
        for p in sc.parts:
            if open_portal and p.extra.get("lock"):
                continue
            if open_portal and p.extra.get("dimmed"):
                q = p.__class__(**{**p.__dict__, "extra": {k: v for k, v in p.extra.items() if k != "dimmed"}})
                parts.append(q)
                continue
            parts.append(p)
        W = ctx.w
        H = int(W * ratio)
        s = W / 1600.0
        cam = Camera(pos, target, fov=fov, width=W, height=H)
        img, _ = MV.render_parts(ctx, parts, cam, labels=sc.labels if labels else None, fog=fog, ingame=True)
        MV.footer(img, "Stufe B Lobby, Python-Nachbau (MapService Regions/Lobby, LobbyDetail, Fuser). Material-Texturen nur als "
                       "Farbe, ForceField durchscheinend, keine Partikel, Lichter und Bewegung (Eier schweben, Strudel dreht im "
                       "Spiel). " + ("Portal offen (NextAgeOpen)." if open_portal else "Portal gesperrt (Standard)."))
        MV.texts.title_bar(img, title, sub, scale=s)
        return MV.save(ctx, img, fname)

    def v_lobby(ctx, age=None, fname="01_lobby_schraeg.png"):
        sc = ctx.scene(age)
        n = sc.count.get("Lobby", 0) + sc.count.get("Fuser", 0)
        return shot(ctx, sc, (0, 230, 210), (0, 0, -20), 42, f"Lobby {sc.age['name']} schräg von oben",
                    f"Lobby {sc.count.get('Lobby', 0)} + Fusion {sc.count.get('Fuser', 0)} = {n} Teile (Budget 2200)", fname,
                    fog=MV.FOG_WIDE)

    def v_spawn(ctx):
        sc = ctx.scene()
        sp = sc.marks["Spawn"]
        eye = sp[1] + 4.8
        return shot(ctx, sc, (sp[0], eye, sp[2]), (sp[0], eye + 6, sp[2] + 60), 70, "Blick vom Spawn",
                    "Augenhöhe, Blick nach Süden: Portal, Muster-Feld, Glaswand, Arena", "02_spawn.png")

    def v_eggs(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-8, 9, -48), (6, 6, -76), 62, "Dino-Eier-Shop und Tribüne",
                    "10 Eier auf Sockeln (Kauf-Punkt je Ei), Holz-Sitzreihen, Treppe, Dach mit Stützen, VIP-Loge oben", "03_eier.png")

    def v_tribune(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (30, 34, -30), (0, 14, -100), 60, "Tribüne von schräg oben", "Dach, Blende mit Schild, Fahnen, VIP-Loge",
                    "04_tribuene.png")

    def v_portal(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-14, 9, -50), (0, 18, -8), 55, "Zeitalter-Portal (gesperrt)",
                    "Steinring mit Leuchtsteinen, Strudel gedimmt, Energiebarriere, Schild mit Anforderung", "05_portal_gesperrt.png")

    def v_portal_open(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-14, 9, -50), (0, 18, -8), 55, "Zeitalter-Portal (offen)",
                    "Wie der Spieler es sieht, wenn NextAgeOpen = true", "06_portal_offen.png", open_portal=True)

    def v_fuser(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (24, 26, 14), (84, 16, -28), 58, "Fusions-Maschine",
                    "Podest mit Treppe, Glaszylinder mit Energie, Seitentanks, Rohre Pink/Lila, Bedienpulte", "07_fusion.png")

    def v_boards(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-58, 11, -36), (-88, 15, -62), 62, "Bestenlisten", "2 Bildschirm-Tafeln mit Rahmen, Leuchtkante, Ständern",
                    "08_tafeln.png")

    def v_glass(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-30, 14, 40), (0, 8, 84), 66, "Glaswand und Zuschauerbänke",
                    "Glas mit Metallrahmen, Pfosten, Eck-Pfeiler mit Lampen, Bänke, Kampf-Terminal", "09_glas.png")

    def v_park(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-104, 10, 14), (-150, 14, -2), 60, "Park-Portal und Handels-Ecke",
                    "kleines, ruhiges Portal in der Nische, Wegweiser, Markt-Stand", "10_park_handel.png")

    views = {
        "lobby": v_lobby,
        "spawn": v_spawn,
        "eier": v_eggs,
        "tribuene": v_tribune,
        "portal": v_portal,
        "portal_offen": v_portal_open,
        "fusion": v_fuser,
        "tafeln": v_boards,
        "glas": v_glass,
        "park": v_park,
    }
    for i, age in enumerate(("Trias", "Jura", "Kreide", "Eiszeit")):
        views["lobby_" + age.lower()] = (lambda a, n: (lambda ctx: v_lobby(ctx, a, f"{11 + n:02d}_lobby_{a.lower()}.png")))(age, i)
    return views


def main(argv):
    import time

    import mapview as MV
    args = {"out": os.path.join(MV.ROOT, "build", "mapview_lobby"), "ss": 2, "width": 1600}
    names = []
    it = iter(argv)
    count_only = False
    for a in it:
        if a == "--out":
            args["out"] = next(it)
        elif a == "--ss":
            args["ss"] = int(next(it))
        elif a == "--width":
            args["width"] = int(next(it))
        elif a == "--count":
            count_only = True
        elif a == "--list":
            for k in _views():
                print(k)
            return 0
        else:
            names.append(a)
    data = mapcfg.load_all()
    if count_only:
        for age in data["map"]["ages"]:
            sc = _safe_scene(data, age["id"])
            print(f"{age['id']:8s} Lobby {sc.count.get('Lobby', 0)}  Fuser {sc.count.get('Fuser', 0)}  "
                  f"zusammen {sc.count.get('Lobby', 0) + sc.count.get('Fuser', 0)} (Budget 2200)")
        return 0
    ctx = MV.Ctx(args)
    scenes = {}

    def scene_for(age_id=None):
        age_id = age_id or data["map"]["ages"][0]["id"]
        if age_id not in scenes:
            scenes[age_id] = _safe_scene(ctx.data, age_id)
        return scenes[age_id]

    ctx.scene = scene_for
    views = _views()
    t0 = time.time()
    for n in names or list(views):
        t = time.time()
        print(f"[{n}]")
        views[n](ctx)
        print(f"  {time.time() - t:.1f}s")
    print(f"fertig in {time.time() - t0:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
