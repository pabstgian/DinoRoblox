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

import eggmodels  # noqa: E402
import mapcfg  # noqa: E402
import scene as S  # noqa: E402
from geom import CF, Part  # noqa: E402
from layout import theme_of  # noqa: E402

WHITE = (255.0, 255.0, 255.0)
BLACK = (0.0, 0.0, 0.0)
NEON = "Neon"
LOOK_PATH = os.path.join(mapcfg.CFG, "MapLook", "Lobby.luau")
EGGS_PATH = os.path.join(mapcfg.CFG, "Eggs.luau")

_cache = {}


def look() -> dict:
    if "look" not in _cache:
        _cache["look"] = mapcfg.load_fields(LOOK_PATH, "Look")
    return _cache["look"]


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
        "portal": c("portal", lk["portal"]["colors"]["swirl"]),
        "portalGlow": c("portalGlow", lk["portal"]["colors"]["rune"]),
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

    # Wege: Tribünen-Treppe -> Feld, Glaswand -> Feld, Park-Durchgang -> Feld, Fusions-Treppe -> Feld (Startpunkt und
    # Richtung, Ende pw weit im Muster-Feld; der Fusions-Weg kommt gerade aus der gedrehten Treppe)
    st_ = sc.layout["stations"]
    portal = st_["AgePortal"]
    half = cfg["lobby"]["portalField"]["size"] / 2
    fx, fz = portal["pos"]
    pw = pl["path"] / 2
    pe = pl["pathEdge"]
    park = st_["ParkPortal"]
    fus = st_["Fusion"]
    fdef = lk["fuser"]
    fth = math.radians(fus["face"])
    fus_reach = fus["size"][1] / 2 + fdef["steps"] * fdef["stepDepth"]
    paths = [
        (fx, p["zMin"] + band, 0, 1),
        (fx, p["zMax"] - band, 0, -1),
        (park["pos"][0] + 6, park["pos"][1], 1, 0),
        (fus["pos"][0] - math.sin(fth) * fus_reach, fus["pos"][1] - math.cos(fth) * fus_reach, -math.sin(fth), -math.cos(fth)),
    ]
    for sx, sz, dx, dz in paths:
        t_in = 0.0
        for s0, d0, c0 in ((sx, dx, fx), (sz, dz, fz)):
            if abs(d0) > 1e-6:
                t_in = max(t_in, min((c0 - half - s0) / d0, (c0 + half - s0) / d0))
        ex, ez = sx + dx * (t_in + pw), sz + dz * (t_in + pw)
        ctx.along("Path", sx, sz, ex, ez, 0, pw * 2, 0, hts["path"], col["path"], **ov)
        ctx.along("PathEdge", sx, sz, ex, ez, pw - pe / 2, pe, 0, hts["pathEdge"], col["pathEdge"], **ov)
        ctx.along("PathEdge", sx, sz, ex, ez, -(pw - pe / 2), pe, 0, hts["pathEdge"], col["pathEdge"], **ov)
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
    tw = L["tribuneGap"]  # Lücke für die Eier-Tribüne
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

def age_color(sc, age_id):
    """Tribune.ageColor: Leitfarbe des Zeitalters einer Stufe (Theme ageColor, Ersatz Akzent)."""
    th = theme_of(sc.cfg, age_id) if age_id else {}
    return th.get("ageColor") or look()["colors"]["accent"]


def tribune(sc, ctx, st):
    """LobbyDetail/Tribune, Design B "In den Berg gehauen": Felsterrassen mit unregelmässiger Kante, Vorplatz,
    zwei Felsrippen mit breiten Treppen (Münzen | Spezial | Fossil), Kristalle und Goldleisten am Spezial-Ei,
    Grotte mit Felsbogen oben, Gold-Adern und Stollen links, Ausgrabung mit Knochen, Bernstein und Skelett rechts.
    Die Felswand dahinter ist Terrain (massif.py); Fels-Flächen für Skelett und Stollen sind Terrain-Blöcke."""
    import massif as massif_mod

    cfg = sc.cfg
    tr = cfg["lobby"]["tribune"]
    T = sc.layout["tribune"]
    lt = look()["tribune"]
    col, mat = st["col"], st["mat"]
    th = sc.theme
    cx, cz = T["center"]["x"], T["center"]["z"]
    theta = T["halfAngle"]
    n = max(1, int(math.floor(tr["segments"])))
    floor_y = -cfg["lobby"]["floorThickness"]
    ages = cfg["ages"]
    hd = -T["plazaZ"]
    rock = tuple(th["rock"])
    rock_mat = mat["rock"]
    riser = mix(col["stone"], rock, 0.45)
    deck_col = mix(col["plaza"], col["stone"], 0.32)
    stair_col = mix(col["plaza"], col["stone"], 0.18)
    gold = col["gold"]
    metal = look()["materials"]["metal"]

    def rnd(*k):
        return massif_mod.hash01(int(k[0]) * 31 + int(k[1]), int(k[2]) if len(k) > 2 else 0, 9137)

    def lerp(a, b, t):
        return a + (b - a) * t

    def frame(angle, r, y):
        return CF.new(cx + math.sin(angle) * r, y, cz - math.cos(angle) * r) * CF.angles(0, math.pi - angle, 0)

    def at(angle, r, y):
        return (cx + math.sin(angle) * r, y, cz - math.cos(angle) * r)

    def arc_piece(name, a0, a1, r0, r1, y0, y1, color, **kw):
        if y1 - y0 <= 0.01 or r1 - r0 <= 0.01:
            return None
        length = 2 * r1 * math.sin((a1 - a0) / 2) + 0.2
        return ctx.part(name, frame((a0 + a1) / 2, (r0 + r1) / 2, (y0 + y1) / 2), (length, y1 - y0, r1 - r0), color, **kw)

    def age_of(k):
        return ages[k - 1] if 1 <= k <= len(ages) else None

    sd = tr["stepDepth"]
    sw = tr["stairWidth"]

    def stair_of(tier):
        """Treppe hinauf auf `tier`: Anzahl Tritte (je höchstens 1 hoch), Tritt-Höhe, Lauf-Länge."""
        steps = max(1, int(math.ceil(tier["rise"] - 1e-6)))
        return steps, tier["rise"] / steps, steps * sd
    ah = T["aisleHalf"]

    def in_aisle(angle, r, pad=0.0):
        return any(abs(angle - a) * r < (2 * r * math.sin(ah)) / 2 + pad for a in T["aisles"])

    # Vorplatz: Boden zwischen Platz-Hinterkante und Stufe 1 (knapp über dem Platz-Rand)
    r1 = T["tiers"][0]["front"]
    for i in range(n):
        a0 = -theta + i * 2 * theta / n
        a1 = a0 + 2 * theta / n
        r_in = min((cz + hd) / math.cos(a0), (cz + hd) / math.cos(a1)) - 0.6
        if r_in < r1:
            arc_piece("Forecourt", a0, a1, r_in, r1 + 0.2, floor_y, 0.15, deck_col, material=mat["stone"], shadow=False)

    # Felsterrassen: Fels-Körper (Vorderkante je Stück versetzt) und Deckplatte (Überstand je Stück)
    deck = lt["deck"]
    for k, tier in enumerate(T["tiers"], start=1):
        for i in range(n):
            a0 = -theta + i * 2 * theta / n
            a1 = a0 + 2 * theta / n
            jf = lerp(lt["edge"][0], lt["edge"][1], rnd(k, i, 1))
            ov = lerp(lt["overhang"][0], lt["overhang"][1], rnd(k, i, 2))
            body = mix(riser, rock, 0.25 * rnd(k, i, 3))
            arc_piece("Tier%d" % k, a0, a1, tier["front"] + jf, tier["back"], floor_y, tier["top"] - deck, body, material=rock_mat)
            arc_piece("TierDeck%d" % k, a0, a1, tier["front"] - ov, tier["back"], tier["top"] - deck, tier["top"], deck_col,
                      material=mat["stone"], shadow=False)
        # Felsbrocken an der Kante (nicht vor den Treppen)
        ch = lt["chunks"]
        for j in range(int(ch["perTier"])):
            ang = -theta + (j + 0.5 + (rnd(k, j, 4) - 0.5) * 0.7) * 2 * theta / ch["perTier"]
            if in_aisle(ang, tier["front"], 6):
                continue
            size = lerp(ch["size"][0], ch["size"][1], rnd(k, j, 5))
            out = lerp(ch["out"][0], ch["out"][1], rnd(k, j, 6))
            y = tier["top"] - deck - size * 0.5 - rnd(k, j, 7) * 2.5
            cf = (frame(ang, tier["front"] + size / 2 - out, y) * CF.angles(math.radians((rnd(k, j, 8) - 0.5) * 30),
                  math.radians(rnd(k, j, 9) * 90), math.radians((rnd(k, j, 10) - 0.5) * 30)))
            ctx.part("TierRock", cf, (size, size * 0.8, size * 0.9), mix(rock, BLACK, 0.12 * rnd(k, j, 11)), material=rock_mat)

    # Treppen in den Felsrippen: je Stufe eine Treppe vor ihrer Vorderkante (Stufe 1: auf dem Vorplatz)
    for k, tier in enumerate(T["tiers"], start=1):
        base = tier["base"]
        steps, step_h, _ = stair_of(tier)
        for angle in T["aisles"]:
            for s in range(1, steps + 1):
                r0 = tier["front"] - (steps - s + 1) * sd
                ctx.part("Stair%d" % k, frame(angle, (r0 + tier["front"]) / 2, (base + base + s * step_h) / 2),
                         (sw, s * step_h, tier["front"] - r0), stair_col, material=mat["stone"], shadow=False)

    # Felsrippen: Wange links und rechts jeder Treppe (Sockel + Keil), Goldleiste innen (Rahmen der Spezial-Eier),
    # Stufen-Schild auf der äusseren Wange
    chk = lt["cheek"]
    gs = lt["goldStrip"]
    ts = lt["tierSign"]
    for k, tier in enumerate(T["tiers"], start=1):
        base = tier["base"]
        _, _, run = stair_of(tier)
        r1_ = tier["front"]
        r0_ = r1_ - run
        rm = (r0_ + r1_) / 2
        cw = r0_ * math.sin(ah) - sw / 2
        rise_top = tier["rise"] + chk["above"]
        age = age_of(k)
        age_col = age_color(sc, age["id"] if age else "")
        for angle in T["aisles"]:
            inner = -1 if angle < 0 else 1
            for side in (-1, 1):
                lat = side * (sw / 2 + cw / 2)
                body = mix(rock, riser, 0.3 + 0.3 * rnd(k, int(angle * 100), side + 5))
                ctx.part("RibBase", frame(angle, rm, base + chk["base"] / 2) * CF.new(lat, 0, 0), (cw, chk["base"], run + 0.4), body,
                         material=rock_mat)
                ctx.part("RibSlope", frame(angle, rm, base + chk["base"] + rise_top / 2) * CF.new(lat, 0, 0), (cw, rise_top, run + 0.4),
                         body, material=rock_mat, shape="Wedge")
                if side == inner:
                    li = side * (sw / 2 + cw - gs[0] / 2 + 0.05)
                    p0 = (frame(angle, r0_, base + chk["base"] + gs[1] / 2) * CF.new(li, 0, 0)).p
                    p1 = (frame(angle, r1_, base + chk["base"] + rise_top + gs[1] / 2) * CF.new(li, 0, 0)).p
                    beam(ctx, "RibGold", p0, p1, gs[0], gs[1], gold, material=metal, shadow=False)
                else:
                    S_sign(ctx, "TierSign", frame(angle, r0_ - 0.25, base + chk["base"] - ts[1] / 2 - 0.6) * CF.new(lat, 0, 0),
                           (min(ts[0], cw + 2), ts[1], 0.3), age_col,
                           [{"text": age["name"] if age else "Stufe %d" % k, "color": WHITE, "font": "LuckiestGuy"}], WHITE, 30)

    # Kristalle am Spezial-Ei (beide Seiten, an den Rippen)
    cr = lt["crystals"]
    eg = cfg["eggs"]
    for k, tier in enumerate(T["tiers"], start=1):
        s7 = T["slots"][k - 1].get(eg["specialSlot"])
        if not s7 or k == len(T["tiers"]):
            continue
        a0, a1 = s7["span"]
        for side in (-1, 1):
            edge_a = a1 if side > 0 else a0
            for j in range(int(cr["count"])):
                r = s7["radius"] - 2 + j * 2.6
                lat_in = 1.2 + (j % 2) * 1.1
                ang = edge_a - side * lat_in / r
                hgt = lerp(cr["height"][0], cr["height"][1], rnd(k, j + side * 7, 12)) * s7["scale"]
                ccol = cr["colors"][(k + j) % len(cr["colors"])]
                cf = (CF.new(*at(ang, r, tier["top"] + hgt * 0.35)) * CF.angles(0, math.radians(rnd(k, j, 13) * 180), 0)
                      * CF.angles(math.radians((rnd(k, j, 14) - 0.5) * 40), 0, math.radians(side * -18 - 8 * (j % 2))))
                ctx.part("Crystal", cf, (cr["width"], hgt, cr["width"]), ccol, material=NEON, shadow=False)

    # Grotte in der Felswand (oberste Stufe, Mitte): Boden, Fels-Pfeiler, Bogen, Dach, dunkle Rückwand,
    # Goldrahmen, Kristalle, Schild "Dino-Eier"
    g = lt["grotto"]
    mcfg = sc.land_plan.land["massif"] if getattr(sc, "land_plan", None) else {"grotto": (30, 26)}
    gw, gd = mcfg["grotto"][0], mcfg["grotto"][1]
    top = T["top"]
    rb = T["back"]
    rg = rb + gd / 2
    ctx.part("GrottoFloor", frame(0, rg + 0.5, (floor_y + top) / 2), (gw + 2, top - floor_y, gd + 1), deck_col, material=mat["stone"])
    ctx.part("GrottoBack", frame(0, rb + gd + 2, top + g["crown"] / 2 + 2), (gw + 8, g["crown"] + 4, 4), mix(rock, BLACK, 0.55),
             material=rock_mat)
    pw = g["pillar"]
    for side in (-1, 1):
        lx = side * (gw / 2 + pw / 2 - 1)
        ctx.part("GrottoPillar", frame(0, rb + gd / 2, top + g["spring"] / 2) * CF.new(lx, 0, 0), (pw, g["spring"], gd + 4), rock,
                 material=rock_mat)
        # Zwickel über dem Pfeiler (hinter dem Bogen)
        ctx.part("GrottoSpandrel", frame(0, rb + 2.5, top + (g["spring"] + g["crown"]) / 2) * CF.new(side * (gw / 2 + pw / 2 - 3), 0, 0),
                 (pw + 6, g["crown"] - g["spring"] + 1, 5), rock, material=rock_mat)
        # Goldrahmen an der Pfeiler-Kante
        ctx.part("GrottoGold", frame(0, rb - 1.1, top + g["spring"] / 2) * CF.new(side * (gw / 2 - 1 + g["frame"] / 2), 0, 0),
                 (g["frame"], g["spring"], g["frame"]), gold, material=metal, shadow=False)
    # Runder Bogen aus 5 Steinen mit Goldleiste innen (Halb-Ellipse vom Kämpfer zum Scheitel)
    ax_, ay_ = gw / 2 - 1, g["crown"] - g["spring"]
    nseg = 5
    for i in range(nseg):
        t0, t1 = math.pi * i / nseg, math.pi * (i + 1) / nseg
        p0 = (-math.cos(t0) * ax_, g["spring"] + math.sin(t0) * ay_)
        p1 = (-math.cos(t1) * ax_, g["spring"] + math.sin(t1) * ay_)
        tm = (t0 + t1) / 2
        nrm = (-math.cos(tm) / ax_, math.sin(tm) / ay_)
        ln = math.hypot(*nrm)
        nrm = (nrm[0] / ln, nrm[1] / ln)
        seg = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
        ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
        mx_, my_ = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
        th_ = 4.5
        vf = frame(0, rb - 0.2, top) * CF.new(-(mx_ + nrm[0] * th_ / 2), my_ + nrm[1] * th_ / 2, 0) * CF.angles(0, 0, -ang)
        ctx.part("GrottoArch", vf, (seg + 0.8, th_, 5), mix(rock, WHITE, 0.08), material=rock_mat)
        gf = frame(0, rb - 2.9, top) * CF.new(-(mx_ + nrm[0] * 0.4), my_ + nrm[1] * 0.4, 0) * CF.angles(0, 0, -ang)
        ctx.part("GrottoGold", gf, (seg + 0.4, g["frame"], g["frame"]), gold, material=metal, shadow=False)
    ctx.part("GrottoRoof", frame(0, rb + gd / 2 + 1, top + g["crown"] + 3.5), (gw + 2 * pw + 6, 9, gd + 10), rock, material=rock_mat)
    for j in range(int(g["crystals"])):
        side = -1 if j % 2 == 0 else 1
        lx = side * (gw / 2 - 2.5 - rnd(j, 1, 15) * 3)
        r = rb + 6 + rnd(j, 2, 16) * (gd - 9)
        hgt = 5 + rnd(j, 3, 17) * 8
        y = top + (hgt * 0.35 if j < 6 else g["spring"] - 2)
        tilt = (side * -22 if j < 6 else 160 + side * 15)
        cf = frame(0, r, y) * CF.new(lx, 0, 0) * CF.angles(math.radians((rnd(j, 4, 18) - 0.5) * 30), 0, math.radians(tilt))
        ctx.part("GrottoCrystal", cf, (cr["width"] * 1.3, hgt, cr["width"] * 1.3), cr["colors"][j % len(cr["colors"])], material=NEON,
                 shadow=False)
    sg = lt["sign"]
    sy = top + g["crown"] + 7 + lt["signLift"] + sg[1] / 2
    ctx.part("SignBack", frame(0, rb - 2.6, sy), (sg[0] + 2, sg[1] + 2, 0.6), col["metalDark"], material=mat["metal"], **deco())
    S_sign(ctx, "ShopSign", frame(0, rb - 3.2, sy), (sg[0], sg[1], sg[2]), cfg["stationColors"]["Shop"],
           [{"text": look()["text"]["shopSign"], "color": WHITE, "font": "LuckiestGuy"}], WHITE, 20)

    # Glatte Fels-Flächen in der Felswand (massif strata.cutFaces): links Stollen mit Gold-Adern, rechts Ausgrabung
    def wing_angle(slots):
        a = [T["slots"][-1][s]["angle"] for s in slots]
        return sum(a) / len(a)

    a_coin = wing_angle((2, 3))
    a_fos = wing_angle((5, 6))
    face_w = lt["oreField"][0]

    # Stollen: dunkle Öffnung, Holzrahmen, Gold-Brocken
    mw, mh = lt["mine"]
    mf = frame(a_coin, rb - 0.2, top)
    ctx.part("MineHole", mf * CF.new(0, mh / 2, 0.3), (mw, mh, 1), (18, 14, 12), material="SmoothPlastic", shadow=False)
    for side in (-1, 1):
        ctx.part("MineBeam", mf * CF.new(side * (mw / 2 + 0.6), mh / 2, -0.4), (1.4, mh + 0.6, 1.4), col["woodDark"], material=mat["wood"])
    ctx.part("MineBeam", mf * CF.new(0, mh + 0.9, -0.4), (mw + 4, 1.6, 1.8), col["woodDark"], material=mat["wood"])
    ore = lt["ore"]
    for j in range(9):
        u = (rnd(j, 5, 19) - 0.5) * (face_w - 8)
        v = mh + 4 + rnd(j, 6, 20) * (lt["oreField"][1] - mh - 12)
        if abs(u) < mw / 2 + 2 and v < mh + 4:
            continue
        s_ = 1.4 + rnd(j, 7, 21) * 1.8
        ctx.part("GoldOre", mf * CF.new(u, v, -0.2) * CF.angles(rnd(j, 8, 22) * 3, rnd(j, 9, 23) * 3, 0), (s_, s_ * 0.8, s_), ore,
                 material=metal, shadow=False)

    # Skelett (Seitenansicht, Kopf zur Mitte) auf der Ausgrabungs-Fläche, Knochen halb im Fels
    bone = lt["bone"]
    sf = frame(a_fos, rb - 0.4, top + 15)
    S = 1.25
    bones = [
        # Schädel, Kiefer, Hals
        ((-22, 30), (-13, 31), 4.6), ((-21.5, 27), (-14, 26.5), 1.4), ((-13, 29), (-9, 25), 2.2), ((-9, 25), (-6, 22), 2.2),
        # Wirbelsäule und Schwanz
        ((-6, 22), (0, 23.5), 2.4), ((0, 23.5), (7, 23.5), 2.4), ((7, 23.5), (13, 22), 2.2), ((13, 22), (19, 19), 2.0),
        ((19, 19), (24, 15), 1.6), ((24, 15), (28, 10), 1.3), ((28, 10), (30, 5), 1.0),
        # Rippen
        ((-3, 22), (-4, 14), 0.9), ((0.5, 23), (0, 13), 0.9), ((4, 23), (4, 13.5), 0.9), ((7.5, 23), (8, 15), 0.9),
        ((11, 22.5), (11.5, 16.5), 0.9),
        # Beine (Oberschenkel, Unterschenkel, Fuss), Arm
        ((11, 20), (8, 11), 2.0), ((8, 11), (11, 3), 1.6), ((11, 3), (6, 1), 1.2), ((15, 19), (17, 10), 1.6),
        ((17, 10), (15, 3), 1.3), ((-5, 19), (-7, 15), 0.8),
    ]
    for (u0, v0), (u1, v1, *_), w in [((b[0][0], b[0][1]), (b[1][0], b[1][1]), b[2]) for b in bones]:
        p0 = (sf * CF.new(-u0 * S, v0 * S, -0.1)).p
        p1 = (sf * CF.new(-u1 * S, v1 * S, -0.1)).p
        beam(ctx, "FossilBone", p0, p1, w * S, w * S * 0.7, bone, material="SmoothPlastic", shadow=False)
    ctx.part("FossilEye", sf * CF.new(19.5 * S, 30.6 * S, -1.2), (1.6, 1.6, 0.4), (40, 30, 26), material="SmoothPlastic", **deco())

    # Ausgrabung an den Stufen: Knochen und Bernstein zwischen den Fossil-Eiern, Rippen in der Stufen-Wand dahinter;
    # Münzen-Seite: Gold-Brocken in der Stufen-Wand zwischen den Eiern
    amber = lt["amber"]
    for k, tier in enumerate(T["tiers"], start=1):
        row = T["slots"][k - 1]
        y = tier["top"]
        rwall = tier["back"] - 0.3
        sc_ = row[1]["scale"]
        f5, f6 = row.get(5), row.get(6)
        if f5 and f6:
            am = (f5["angle"] + f6["angle"]) / 2
            rr = f5["radius"]
            # Oberschenkel-Knochen liegend
            p0 = at(am - 3.2 / rr, rr - 1, y + 0.7)
            p1 = at(am + 3.2 / rr, rr + 1.5, y + 0.7)
            beam(ctx, "DigBone", p0, p1, 1.3 * sc_, 1.1 * sc_, bone, material="SmoothPlastic", shadow=False)
            for pp in (p0, p1):
                ball(ctx, "DigBone", pp, 2.2 * sc_, bone, material="SmoothPlastic", **deco())
            for j, (aa, dr) in enumerate(((f6["span"][1] - 1.2 / rr * 4, -1), (am, 4))):
                s_ = (2.2 + rnd(k, j, 24)) * sc_
                ctx.part("Amber", CF.new(*at(aa, rr + dr, y + s_ * 0.4)) * CF.angles(0.4, rnd(k, j, 25) * 3, 0.3), (s_, s_ * 1.2, s_ * 0.9),
                         amber, material=NEON, transparency=0.15, shadow=False)
            if k < len(T["tiers"]):
                for j in range(3):
                    ra = am + (j - 1) * 2.4 / rwall
                    p0 = at(ra, rwall, y + 1.2)
                    p1 = at(ra + (0.6 + j * 0.2) / rwall, rwall, y + T["tiers"][k]["rise"] - 1.2)
                    beam(ctx, "WallRib", p0, p1, 0.9 * sc_, 0.9 * sc_, bone, material="SmoothPlastic", shadow=False)
        if k < len(T["tiers"]):
            for j in range(1, 4):
                a, b = row.get(j), row.get(j + 1)
                if not (a and b):
                    continue
                ma = (a["angle"] + b["angle"]) / 2
                s_ = (1.2 + rnd(k, j, 26)) * sc_
                ctx.part("GoldOre", CF.new(*at(ma, rwall, y + 2.5 + rnd(k, j, 27) * 4)) * CF.angles(0.5, rnd(k, j, 28) * 3, 0.4),
                         (s_, s_ * 0.8, s_), ore, material=metal, shadow=False)

    # Seiten: Felswand = Terrain (massif strata), hier nur die unsichtbare Grenze
    side_t = tr["side"][0]
    for dr in (-1, 1):
        angle = dr * theta

        def side(r, y, out, angle=angle, dr=dr):
            return frame(angle, r, y) * CF.new(-dr * out, 0, 0)

        r0 = T["tiers"][0]["front"]
        ctx.part("TribuneBoundary", side((r0 + T["outer"]) / 2, (T["top"] + tr["boundary"]) / 2, side_t / 2),
                 (side_t, T["top"] + tr["boundary"], T["outer"] - r0), col["stone"], transparency=1.0, shadow=False)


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
# LobbyDetail/Stations: Eier-Tribüne, Tafeln, Portale, Kampf-Terminal, Handels-Ecke
# ---------------------------------------------------------------------------

def to_local(d, x, y, z):
    return S.frame_of(d).inverse().point((x, y, z))


# ---------------------------------------------------------------------------
# LobbyDetail/EggDisplays: 28 Eier der Eier-Tribüne
# ---------------------------------------------------------------------------

KINDS = ["Coins", "Coins", "Coins", "Coins", "Fossils", "Fossils", "Special"]
#: Ei-Zustand in den Bildern (Client-Sperre nachgestellt): Trias offen, Rest gesperrt.
DEMO_UNLOCKED = frozenset("Trias_%d" % s for s in range(1, 8))


def _hex(s):
    s = s.lstrip("#")
    return (float(int(s[0:2], 16)), float(int(s[2:4], 16)), float(int(s[4:6], 16)))


def eggs_info() -> dict:
    """Config/Eggs.luau (nur gelesen, Vertrag der Spiellogik): Id -> kind, name, color, accent, currency, price.
    Nachbau der Schleife in Eggs.luau. Lässt sich die Datei nicht lesen: leer (Platzhalter, gleiche Teile)."""
    if "eggs" not in _cache:
        out = {}
        try:
            from luau_values import LuauModule
            m = LuauModule(EGGS_PATH)
            order = m.field("Eggs", "ageOrder")
            kinds = m.field("Eggs", "kindsPerTier")
            names = m.field("Eggs", "names") if m.has_field("Eggs", "names") else {}
            prices = m.field("Eggs", "prices") if m.has_field("Eggs", "prices") else {}
            palette = m.local("palette")
            kind_names = m.local("kindNames")
            for age in order:
                for slot, kind in enumerate(kinds, start=1):
                    cols = palette[age][slot - 1]
                    age_names = names.get(age) or []
                    name = age_names[slot - 1] if slot <= len(age_names) else None
                    if not name:
                        name = ("%s %s" % (age, kind_names[kind])) if kind == "Special" else ("%s-%s %d" % (age, kind_names[kind], slot))
                    age_prices = prices.get(age) or []
                    out["%s_%d" % (age, slot)] = {
                        "kind": kind, "name": name, "color": _hex(cols[0]), "accent": _hex(cols[1]),
                        "currency": "Coins" if kind == "Coins" else "Fossils",
                        "price": age_prices[slot - 1] if slot <= len(age_prices) else None,
                    }
        except Exception as exc:  # pragma: no cover - Datei der Spiellogik in Arbeit
            print(f"  ! Config/Eggs nicht lesbar, Platzhalter: {exc}")
            out = {}
        _cache["eggs"] = out
    return _cache["eggs"]


def format_price(v):
    """EggDisplays.formatPrice: 250, 5000, 30K, 1,5M."""
    def short(x, suffix):
        if x == math.floor(x):
            return "%d%s" % (x, suffix)
        return ("%.1f%s" % (x, suffix)).replace(".", ",")
    if v >= 1e6:
        return short(math.floor(v / 1e5) / 10, "M")
    if v >= 1e4:
        return short(math.floor(v / 1e2) / 10, "K")
    return "%d" % math.floor(v)


def egg_data(age, slot, fallback, fallback_accent):
    eid = "%s_%d" % (age, slot)
    info = eggs_info().get(eid)
    kind = info["kind"] if info else (KINDS[slot - 1] if slot <= len(KINDS) else "Coins")
    price = info.get("price") if info else None
    return {
        "id": eid, "age": age, "slot": slot, "kind": kind,
        "name": info["name"] if info else eid,
        "color": info["color"] if info else fallback,
        "accent": info["accent"] if info else fallback_accent,
        "currency": info["currency"] if info else ("Coins" if kind == "Coins" else "Fossils"),
        "priceText": format_price(price) if isinstance(price, (int, float)) else look()["text"]["priceUnknown"],
    }


def egg_radius(w, h, y):
    return w / 2 * math.sqrt(max(0.0, 1 - (y / (h / 2)) ** 2))


def _lock_color(p, open_c, locked_c):
    p.extra["open_color"] = tuple(open_c)
    p.extra["locked_color"] = tuple(locked_c)
    p.color = tuple(locked_c)


def _lock_show(p, open_t, locked_t):
    p.extra["open_transp"] = float(open_t)
    p.extra["locked_transp"] = float(locked_t)
    p.transparency = float(locked_t)


# Fertige Ei-Modelle (assets/eggs/pc/<EggId>.glb, eggmodels.py): ersetzen in den Bildern Scheibe, Nest und Ei.
# Im Spiel kommen sie nach dem Import in Studio (docs/systeme/Map.md, Eier-Tribüne). USE_EGG_MODELS = False zeigt die
# Platzhalter wie im Spiel ohne Import.
USE_EGG_MODELS = True
# Nur zum schnellen Probieren: MAPVIEW_EGG_RES=24 nimmt das grobe Würfel-Netz (Standard: volle Geometrie).
EGG_RES = int(os.environ.get("MAPVIEW_EGG_RES", "0")) or None
EGG_PLACEHOLDER_PARTS = {"EggRim", "EggDisc", "EggRimBit", "EggNestBowl", "EggTwig", "EggShell", "EggSpot", "EggBand",
                         "EggAura", "EggGoldRing"}


def set_egg_state(parts, unlocked):
    """Client-Sperre nachstellen (LobbyFxController, EggDisplay): offene Ei-Ids in `unlocked`, alle anderen gesperrt."""
    for p in parts:
        eid = p.extra.get("egg")
        if eid is None:
            continue
        is_open = eid in unlocked
        if "faces_open" in p.extra:
            p.extra["faces"] = p.extra["faces_open" if is_open else "faces_locked"]
        if "open_color" in p.extra:
            p.color = p.extra["open_color" if is_open else "locked_color"]
        if "open_transp" in p.extra:
            p.transparency = p.extra["open_transp" if is_open else "locked_transp"]


def egg_display(sc, c, st, s, tier, d, ground, model_h=0.0):
    """EggDisplays.buildOne. model_h = Höhe des fertigen Ei-Modells (0 = Platzhalter): hebt den Rahmen des Spezial-Eis."""
    cfg = sc.cfg
    eg = cfg["eggs"]
    le = look()["eggs"]
    lc = le["colors"]
    col = st["col"]
    D, k = s["disc"], s["scale"]
    special = s["special"]
    dim_k = le["lockedDim"]

    def dim(color):
        return mix(color, BLACK, dim_k)

    plain = "SmoothPlastic"
    metal = look()["materials"]["metal"]
    h = eg["discHeight"] * k
    rim_top = h - le["rimDrop"] * k
    gold = col["gold"]
    frame_w = eg["specialFrame"]

    # Scheibe
    if special:
        p = cyl_y(c, "EggGoldRing", 0, 0, rim_top * 0.75, 0, D + 2 * frame_w, gold, material=metal, shadow=False)
        _lock_color(p, gold, dim(gold))
    p = cyl_y(c, "EggRim", 0, 0, rim_top, 0, D, d["accent"], material=plain, shadow=False)
    _lock_color(p, d["accent"], dim(d["accent"]))
    p = cyl_y(c, "EggDisc", 0, 0, h, 0, D * (1 - 2 * le["rim"]), ground, material=plain, shadow=False)
    _lock_color(p, ground, dim(ground))
    bit = le["rimBit"] * D
    rb = D / 2 - le["rim"] * D / 2
    for i in range(1, int(le["rimBits"]) + 1):
        a = math.radians(-50 + (i - 1) * 85)
        bc = mix(d["accent"], WHITE, 0.35) if i % 2 == 1 else mix(d["accent"], BLACK, 0.2)
        p = c.part("EggRimBit", CF.new(math.sin(a) * rb, rim_top + bit / 2, math.cos(a) * rb) * CF.angles(0, a + 0.4, 0),
                   (bit, bit, bit), bc, material=plain, **deco())
        _lock_color(p, bc, dim(bc))

    # Nest
    nest = le["nest"]
    bowl_h = le["bowl"] * k
    p = cyl_y(c, "EggNestBowl", 0, h, h + bowl_h, 0, (nest[0] + nest[1]) / 2 * D, lc["bowl"], material="Wood", **deco())
    _lock_color(p, lc["bowl"], dim(lc["bowl"]))
    n_twig = max(3, int(math.floor(le["twigs"])))
    r_twig = (nest[0] + nest[1]) / 4 * D
    twig_len = 2 * (nest[0] / 2 * D) * math.sin(math.pi / n_twig) + 0.3 * k
    twig_d = (nest[0] - nest[1]) / 2 * D
    twig_h = nest[2] * D
    for j in range(1, n_twig + 1):
        a = (j - 1) * 2 * math.pi / n_twig + 0.3
        tilt = 0.18 if j % 2 == 0 else -0.12
        tc = lc["nestAlt"] if j % 2 == 0 else lc["nest"]
        p = c.part("EggTwig", CF.angles(0, a, 0) * CF.new(0, h + twig_h / 2, r_twig) * CF.angles(tilt, 0, 0),
                   (twig_len, twig_h, twig_d), tc, material="Wood", **deco())
        _lock_color(p, tc, dim(tc))

    ew, eh = le["egg"][0] * D, le["egg"][1] * D
    cy = h + bowl_h + le["hover"] * k + eh / 2
    top = cy + eh / 2

    # Spezial-Ei: goldener Rahmen mit Schild
    if special:
        sp = le["special"]
        px = D / 2 + frame_w / 2
        top_y = max(top, model_h) + sp["above"] * k
        pw = sp["post"] * k
        for side in (-1, 1):
            p = c.part("EggFramePost", CF.new(side * px, top_y / 2, 0), (pw, top_y, pw), gold, material=metal, **deco())
            _lock_color(p, gold, dim(gold))
        sign_h = sp["sign"] * k
        p = S_sign(c, "EggSpecialSign", CF.new(0, top_y + sign_h / 2, 0), (2 * px + pw, sign_h, 0.5), gold,
                   [{"text": look()["text"]["specialSign"], "color": lc["specialText"], "font": "LuckiestGuy"}], lc["specialText"], 30)
        _lock_color(p, gold, dim(gold))

    # Ei
    shell_locked = lc["lockedShell"]
    pattern_locked = mix(shell_locked, WHITE, 0.12)
    p = ellipsoid(c, "EggShell", CF.new(0, cy, 0), (ew, eh, ew), d["color"], material=plain, **deco())
    p.reflectance = le["reflectance"]
    _lock_color(p, d["color"], shell_locked)
    spot_d = le["spot"] * D

    def spot(i, y):
        ang = tier * 1.3 + d["slot"] * 1.7 + (i - 1) * 2.1
        rr = egg_radius(ew, eh, y) - 0.1 * k
        q = ball(c, "EggSpot", (math.cos(ang) * rr, cy + y, math.sin(ang) * rr), spot_d, d["accent"], material=plain, **deco())
        _lock_color(q, d["accent"], pattern_locked)

    def band(y, neon):
        bh = le["band"] * D
        q = cyl_y(c, "EggBand", 0, cy + y - bh / 2, cy + y + bh / 2, 0, 2 * egg_radius(ew, eh, y) + 0.12 * k, d["accent"],
                  material=NEON if neon else plain, **deco())
        _lock_color(q, d["accent"], pattern_locked)

    if d["kind"] == "Special":
        band(0, True)
        spot(1, -eh / 2 * 0.5)
        spot(2, eh / 2 * 0.55)
    elif d["kind"] == "Fossils":
        band(-eh / 2 * 0.25, False)
        band(eh / 2 * 0.3, False)
        spot(1, eh / 2 * 0.65)
    else:
        spot(1, -eh / 2 * 0.45)
        spot(2, eh / 2 * 0.1)
        spot(3, eh / 2 * 0.55)
    if special:
        sp = le["special"]
        a = ellipsoid(c, "EggAura", CF.new(0, cy, 0), (ew * sp["aura"], eh * sp["aura"], ew * sp["aura"]), d["color"], material=NEON,
                      **deco())
        _lock_show(a, 0.82, 1.0)

    # Preisschild mit Münze oder Fossil
    pw_, ph_ = le["price"][0] * k, le["price"][1] * k
    tilt = math.radians(le["priceTilt"])
    pz = -(s["footprint"] / 2 + 0.6 * k)
    sign_cf = CF.new(0, ph_ / 2 * math.cos(tilt) + 0.2, pz) * CF.angles(tilt, 0, 0)
    S_sign(c, "EggPrice", sign_cf, (pw_, ph_, 0.25), col["screen"],
           [{"text": d["name"], "color": WHITE, "weight": 1, "font": "FredokaOne"},
            {"text": d["priceText"], "color": lc["priceText"], "weight": 1.3, "font": "LuckiestGuy"}], WHITE, 40)
    icon_d = le["priceIcon"] * k
    icon_cf = sign_cf * CF.new(pw_ / 2 + icon_d / 2 + 0.1, 0, 0)
    if d["currency"] == "Coins":
        c.part("EggPriceIcon", icon_cf * CF.angles(0, math.pi / 2, 0), (0.3, icon_d, icon_d), lc["coin"], material=metal,
               shape="Cylinder", **deco())
        c.part("EggPriceIcon", icon_cf * CF.angles(0, math.pi / 2, 0), (0.4, icon_d * 0.62, icon_d * 0.62), mix(lc["coin"], BLACK, 0.18),
               material=metal, shape="Cylinder", **deco())
    else:
        c.part("EggPriceIcon", icon_cf * CF.angles(0, math.pi / 2, 0), (0.3, icon_d, icon_d), lc["fossil"], material="Slate",
               shape="Cylinder", **deco())
        ball(c, "EggPriceIcon", (icon_cf * CF.new(0, 0, -0.15)).p, icon_d * 0.5, mix(lc["fossil"], BLACK, 0.35), material="Slate",
             **deco())

    # Schloss "Locked" (nur gesperrt sichtbar)
    lk, sh = le["lock"], le["shackle"]
    lw, lh, ld = lk[0] * k, lk[1] * k, lk[2] * k
    ly = cy - eh * 0.1
    lz = -(ew / 2 + ld / 2 + 0.15 * k)
    p = S_sign(c, "EggLock", CF.new(0, ly, lz), (lw, lh, ld), lc["lockBody"],
               [{"text": look()["text"]["lockedSign"], "color": lc["lockText"], "font": "LuckiestGuy"}], lc["lockText"], 40)
    _lock_show(p, 1.0, 0.0)
    st2, sh2 = sh[0] * k, sh[1] * k
    sx = lw / 2 - 0.55 * k
    for side in (-1, 1):
        p = c.part("EggShackle", CF.new(side * sx, ly + lh / 2 + sh2 / 2, lz), (st2, sh2, st2), lc["shackle"], material=metal, **deco())
        _lock_show(p, 1.0, 0.0)
    p = c.part("EggShackle", CF.new(0, ly + lh / 2 + sh2 + st2 / 2, lz), (2 * sx + st2, st2, st2), lc["shackle"], material=metal,
               **deco())
    _lock_show(p, 1.0, 0.0)

    # Kauf-Punkt
    c.marker("EggPrompt", CF.new(0, 3, pz - 1.2 * k))


def egg_displays(sc, ctx, st):
    """EggDisplays.build: Stufe k = Map.ages[k], Platz 1..7 je Stufe. Jedes Teil bekommt extra["egg"] = EggId."""
    cfg = sc.cfg
    T = sc.layout["tribune"]
    for k, row in enumerate(T["slots"], start=1):
        if k > len(cfg["ages"]):
            continue
        age = cfg["ages"][k - 1]
        ground = theme_of(cfg, age["id"]).get("ground") or st["col"]["plaza"]
        tier = T["tiers"][k - 1]
        for slot in range(1, len(cfg["eggs"]["cells"]) + 1):
            s = row.get(slot)
            if s is None:
                continue
            d = egg_data(age["id"], slot, st["col"]["stoneLight"], st["col"]["accent"])
            frame = CF.new(s["x"], tier["top"], s["z"]) * CF.angles(0, math.radians(s["face"]), 0)
            n0 = len(sc.parts)
            model = eggmodels.load(d["id"], res=EGG_RES) if USE_EGG_MODELS else None
            egg_display(sc, ctx.sub(frame), st, s, k, d, ground, model["height"] * s["disc"] if model is not None else 0.0)
            if model is not None:
                sc.parts[n0:] = [p for p in sc.parts[n0:] if p.name not in EGG_PLACEHOLDER_PARTS]
                wcf = ctx.origin * frame
                scale = s["disc"]
                dim_k = look()["eggs"]["lockedDim"]
                mesh = Part(name="EggModel", cf=wcf, size=(scale, model["height"] * scale, scale), color=d["color"],
                            material="SmoothPlastic", shape="Mesh", shadow=False, group=ctx.region,
                            extra={"faces_open": eggmodels.world_faces(model, wcf, scale),
                                   "faces_locked": eggmodels.world_faces(model, wcf, scale, dim=dim_k, dim_to=(18, 18, 24))})
                mesh.extra["faces"] = mesh.extra["faces_open"]
                sc.parts.append(mesh)
            for p in sc.parts[n0:]:
                p.extra["egg"] = d["id"]
                p.extra["egg_kind"] = d["kind"]


def egg_shop(sc, ctx, d, st):
    """Station EggShop: Zone "Shop" am Fuss der Eier-Tribüne und die 28 Eier."""
    T = sc.layout["tribune"]
    S.zone_for(sc, ctx, d)
    egg_displays(sc, ctx, st)
    c2 = ctx.sub(S.frame_of(d))
    foot = T["center"]["z"] - T["tiers"][0]["front"]
    S.finish_zone(sc, d["zone"], c2, to_local(d, 0, 3, foot + 5), to_local(d, 0, 5, foot + 14))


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


def rib_profile(r):
    """Profil einer Rippe (Abstand von der Achse, Höhe) vom Fuss zur Spitze: kubische Bézier-Kurve (Portals.ribProfile)."""
    base_top = len(r["base"]) * r["baseStep"]
    fr = r["footRadius"]
    h = r["apex"] - base_top
    c1, c2 = r["curve"][0], r["curve"][1]
    p0 = (fr, base_top)
    p1 = (fr * c1[0], base_top + h * c1[1])
    p2 = (fr * c2[0], base_top + h * c2[1])
    p3 = (0.0, r["apex"])
    n = int(r["ribSegments"])
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        pts.append(tuple(p0[k] * u ** 3 + p1[k] * 3 * u * u * t + p2[k] * 3 * u * t * t + p3[k] * t ** 3 for k in range(2)))
    return pts


def sphere_arm_points(n_arms, n_seg, radius, turn, k_arm):
    """Spiral-Arm auf einer Kugel (Polwinkel 18°..162°, Drehung `turn` Grad um die Senkrechte; Portals.sphereArmPoints)."""
    pts = []
    for i in range(n_seg + 1):
        s_ = i / n_seg
        theta = math.pi * (0.1 + 0.8 * s_)
        phi = k_arm * 2 * math.pi / n_arms + math.radians(turn) * s_
        pts.append((radius * math.sin(theta) * math.cos(phi), radius * math.cos(theta), radius * math.sin(theta) * math.sin(phi)))
    return pts


def age_portal(sc, ctx, d, st):
    """Portals.agePortal (09.12.2026): runder Sockel, 3 gebogene Rippen mit Krone, schwebende Kugel, Sperre."""
    cfg = sc.cfg
    r = cfg["ring"]
    lp = look()["portal"]
    lt = look()["text"]
    pc = lp["colors"]
    col, mat = st["col"], st["mat"]
    bo = cfg["blockout"]
    ages = cfg["ages"]
    nxt = ages[sc.age_index] if sc.age_index < len(ages) else None
    c = S.zone_for(sc, ctx, d)
    sc.zones[d["zone"]]["targetAge"] = nxt["id"] if nxt else ""
    portal_col = col["portal"]
    rune_col = col["portalGlow"]
    stone_col = col["ring"]
    metal_col = mix(col["metal"], pc["band"], 0.6)
    step = r["baseStep"]
    base_top = len(r["base"]) * step
    sy = r["sphereY"]
    center = (0.0, sy, 0.0)

    # Sockel: drei runde Stufen, Leucht-Ring auf der Platte
    shades = [col["stoneLight"], mix(col["stone"], WHITE, 0.15), col["stone"]]
    for i, dd in enumerate(r["base"]):
        cyl_y(c, "Dais" + str(i + 1), 0, i * step, (i + 1) * step, 0, dd, shades[i] if i < len(shades) else col["stone"],
              material=mat["stone"])
    gr = lp["glowRing"]
    cyl_y(c, "BaseGlow", 0, base_top, base_top + 0.12, 0, gr[0], portal_col, material=NEON, shadow=False, fx="Pulse")
    cyl_y(c, "BaseInner", 0, base_top, base_top + 0.25, 0, gr[1], col["stoneLight"], material=mat["stone"], shadow=False)

    # Rippen
    prof = rib_profile(r)
    n = len(prof) - 1
    n_ribs = int(r["ribs"])
    w0, h0 = r["ribSize"][0], r["ribSize"][1]
    taper = r["ribTaper"]
    fo, sp, rs = lp["foot"], lp["spur"], lp["runeSize"]
    lock_joint = 1
    for j in range(1, n):
        if abs(prof[j][1] - sy) < abs(prof[lock_joint][1] - sy):
            lock_joint = j
    nodes = []
    for k in range(n_ribs):
        psi = math.radians(r["ribYaw"] + k * 360 / n_ribs)
        dx, dz = math.sin(psi), -math.cos(psi)

        def at(i, dx=dx, dz=dz):
            q = prof[i]
            return (dx * q[0], q[1], dz * q[0])

        foot_cf = CF.new(dx * r["footRadius"], 0, dz * r["footRadius"]) * CF.angles(0, -psi, 0)
        c.part("RibFoot", foot_cf * CF.new(0, base_top + fo[1] / 2, 0), fo, col["stoneDark"], material=mat["stone"])
        wedge(c, "RibSpur", foot_cf * CF.new(0, base_top - step + sp[1] / 2, -(fo[2] / 2 + sp[2] / 2)), sp, col["stoneDark"],
              material=mat["stone"])
        segs = []
        ov = lp["overlap"]
        for i in range(1, n + 1):
            pa, pb = at(i - 1), at(i)
            dv = (pb[0] - pa[0], pb[1] - pa[1], pb[2] - pa[2])
            ln = math.sqrt(dv[0] ** 2 + dv[1] ** 2 + dv[2] ** 2)
            du = (dv[0] / ln, dv[1] / ln, dv[2] / ln)
            kk = 1 - (1 - taper) * (i - 0.5) / n
            w, h = w0 * kk, h0 * kk
            a2 = (pa[0] - du[0] * ov / 2, pa[1] - du[1] * ov / 2, pa[2] - du[2] * ov / 2)
            b2 = pb if i == n else (pb[0] + du[0] * ov / 2, pb[1] + du[1] * ov / 2, pb[2] + du[2] * ov / 2)
            seg_len = math.sqrt(sum((b2[q] - a2[q]) ** 2 for q in range(3)))
            mid = ((a2[0] + b2[0]) / 2, (a2[1] + b2[1]) / 2, (a2[2] + b2[2]) / 2)
            cf = CF.look_at(mid, b2)
            c.part("Rib", cf, (w, h, seg_len), stone_col, material=mat["rock"])
            segs.append({"cf": cf, "w": w, "h": h, "len": seg_len})
        for j in range(1, n):
            if j % int(lp["bandEvery"]) == 0:
                s0, s1 = segs[j - 1], segs[j]
                q = at(j)
                l0, l1 = s0["cf"].look, s1["cf"].look
                dv = (l0[0] + l1[0], l0[1] + l1[1], l0[2] + l1[2])
                tgt = (q[0] + dv[0], q[1] + dv[1], q[2] + dv[2])
                bw = max(s0["w"], s1["w"]) + lp["band"]
                bh = max(s0["h"], s1["h"]) + lp["band"]
                c.part("RibBand", CF.look_at(q, tgt), (bw, bh, lp["bandLength"]), metal_col, material=mat["metal"], shadow=False)
        for i in range(1, n):
            if (i - 1) % int(lp["runeEvery"]) == 0:
                sg = segs[i - 1]
                for side in (1, -1):
                    c.part("RibRune", sg["cf"] * CF.new(0, side * (sg["h"] / 2 + rs[1] / 2 - 0.05), 0),
                           (sg["w"] * rs[0], rs[1], sg["len"] * rs[2]), rune_col, material=NEON, shadow=False, fx="Pulse")
        hj = max(segs[lock_joint - 1]["h"], segs[lock_joint]["h"])
        q = at(lock_joint)
        off = hj / 2 + lp["lockNode"][2] / 2
        np_ = (q[0] - dx * off, q[1], q[2] - dz * off)
        nodes.append(CF.look_at(np_, center))

    # Krone an der Spitze
    cr = lp["crown"]
    ap = r["apex"]
    cyl_y(c, "CrownCollar", 0, ap - cr["collarHeight"], ap + 0.5, 0, cr["collar"], metal_col, material=mat["metal"])
    ball(c, "CrownCap", (0, ap + 0.5, 0), cr["cap"], stone_col, material=mat["rock"])
    gem_y = ap + 0.5 + cr["cap"] / 2 - 0.4 + cr["gem"] / 2
    ball(c, "CrownGem", (0, gem_y, 0), cr["gem"], portal_col, material=NEON, shadow=False, fx="Pulse")
    cyl_y(c, "CrownSpike", 0, gem_y + cr["gem"] / 2 - 0.3, gem_y + cr["gem"] / 2 + cr["spikeLength"], 0, cr["spike"], metal_col,
          material=mat["metal"], shadow=False)

    # Kugel: Plane (Vertrag) mit Kugeln, Innenkugel, Kern, Spiral-Arme, Sog-Hülle
    S.portal_core(sc, c, portal_col, {"shape": "sphere", "width": r["sphere"], "height": r["sphere"], "centerY": sy,
                                      "swirlCount": r["swirlCount"], "swirlSize": r["swirlSize"], "orbRadius": r["orbRadius"],
                                      "transparency": 0.4})
    for q in sc.parts[-(int(r["swirlCount"]) + 1):]:
        q.extra["dimmed"] = True
    ball(c, "SwirlInner", center, r["sphere"] * lp["inner"], mix(portal_col, pc["deep"], lp["innerDeep"]), material="SmoothPlastic",
         transparency=lp["innerTransparency"], shadow=False, dimmed=True)
    ball(c, "SwirlCore", center, r["sphere"] * lp["core"], pc["core"], material=NEON, shadow=False, dimmed=True)
    na, ns = int(lp["arms"]), int(lp["armSegments"])
    arm_col = mix(portal_col, pc["arm"], 0.7)
    for k in range(na):
        pts = sphere_arm_points(na, ns, r["sphere"] / 2 + lp["armLift"], lp["armTurn"], k)
        for i in range(ns):
            pa = (pts[i][0], sy + pts[i][1], pts[i][2])
            pb = (pts[i + 1][0], sy + pts[i + 1][1], pts[i + 1][2])
            mid = ((pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2, (pa[2] + pb[2]) / 2)
            ln = math.sqrt(sum((pb[q] - pa[q]) ** 2 for q in range(3)))
            w = lp["armWidth"] * (0.45 + 0.55 * math.sin(math.pi * (i + 0.5) / ns))
            up = (mid[0] - center[0], mid[1] - center[1], mid[2] - center[2])
            c.part("SwirlArm", CF.look_at(mid, pb, up), (w, 0.3, ln), arm_col, material=NEON, transparency=0.15, shadow=False,
                   dimmed=True)
    ball(c, "SwirlFx", center, r["sphere"] + lp["suckExtra"], portal_col, transparency=1.0, shadow=False)

    # Sperre (LockVisual): rote Energie-Hülle, Projektor-Knoten mit Strahl, Schild
    barrier_d = r["sphere"] + r["barrier"]["extra"]
    ball(c, "LockBarrier", center, barrier_d, bo["locked"], material="ForceField", transparency=0.72, shadow=False, lock=True)
    ln_ = lp["lockNode"]
    for ncf in nodes:
        c.part("LockNode", ncf, ln_, bo["locked"], material=NEON, shadow=False, lock=True)
        npos = ncf.p
        tv = (center[0] - npos[0], center[1] - npos[1], center[2] - npos[2])
        tl = math.sqrt(sum(v * v for v in tv))
        tc = (tv[0] / tl, tv[1] / tl, tv[2] / tl)
        ra = (npos[0] + tc[0] * ln_[2] / 2, npos[1] + tc[1] * ln_[2] / 2, npos[2] + tc[2] * ln_[2] / 2)
        rb = (center[0] - tc[0] * barrier_d / 2, center[1] - tc[1] * barrier_d / 2, center[2] - tc[2] * barrier_d / 2)
        beam(c, "LockRay", ra, rb, lp["lockRay"], lp["lockRay"], bo["locked"], material=NEON, transparency=0.25, shadow=False,
             lock=True)
    sl = lp["stele"]
    zs = lp["steleZ"]
    target = nxt["name"] if nxt else sc.age["name"]
    S_sign(c, "Stele", CF.new(0, base_top + sl[1] / 2, zs), sl, col["stoneLight"],
           [{"text": lt["portalNext"] if nxt else lt["portalLast"], "color": WHITE, "weight": 0.8},
            {"text": target.upper(), "color": col["accent"], "weight": 1.4, "font": "LuckiestGuy"}], WHITE, 24)
    first = ages[0]["name"]
    hint = mapcfg.fill(lt["lockHint"], {"age": nxt["name"]}) if nxt else mapcfg.fill(lt["lastHint"], {"first": first})
    lc = look()["colors"]
    sign = S_sign(c, "LockSign", CF.new(0, base_top + sl[1] / 2, zs - sl[2] / 2 - 0.15), (sl[0] - 0.6, sl[1] - 0.4, 0.2),
                  lc["lockSign"],
                  [{"text": lt["lockTitle"].upper() if nxt else lt["portalLast"].upper(), "color": bo["locked"], "weight": 1.2,
                    "font": "LuckiestGuy"},
                   {"text": hint, "color": WHITE, "weight": 0.9}], WHITE, 24)
    sign.extra["lock"] = True
    sub = mapcfg.fill(cfg["text"]["agePortalNext"], {"age": nxt["name"]}) if nxt else cfg["text"]["agePortalLast"]
    S.finish_zone(sc, d["zone"], c, (0, 3, -(r["base"][0] / 2 + 3)), (0, d["height"] + cfg["labels"]["above"], 0), subtitle=sub)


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


BUILDERS = {"Shop": egg_shop, "Leaderboards": boards, "AgePortal": age_portal, "Park": park_portal, "Battle": battle_terminal,
            "Trade": trade_stand}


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
    set_egg_state(sc.parts, DEMO_UNLOCKED)  # Client-Sperre nachgestellt: Trias offen, Rest gesperrt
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
        return shot(ctx, sc, (0, 290, 250), (0, 0, -20), 44, f"Lobby {sc.age['name']} schräg von oben",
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
        return shot(ctx, sc, (-20, 12, -96), (-36, 10, -122), 62, "Eier-Tribüne: Trias-Eier",
                    "Scheibe mit Rand, Nest, Ei, Preisschild, Kauf-Punkt je Ei (Trias offen)", "03_eier.png")

    def v_tribune(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (60, 44, -40), (0, 16, -160), 60, "Eier-Tribüne von schräg oben",
                    "4 Stufen, Treppen, Brüstungen, Rückwand mit Fahnen, Schild", "04_tribuene.png")

    def v_portal(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-34, 14, -70), (2, 28, -8), 58, "Zeitalter-Portal (gesperrt)",
                    "3 Rippen mit Krone, Kugel gedimmt, rote Energie-Hülle mit Projektor-Strahlen, Schild mit Anforderung",
                    "05_portal_gesperrt.png")

    def v_portal_open(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-34, 14, -70), (2, 28, -8), 58, "Zeitalter-Portal (offen)",
                    "Wie der Spieler es sieht, wenn NextAgeOpen = true", "06_portal_offen.png", open_portal=True)

    def v_fuser(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (56, 26, -18), (112, 16, -60), 58, "Fusions-Maschine",
                    "Podest mit Treppe, Glaszylinder mit Energie, Seitentanks, Rohre Pink/Lila, Bedienpulte", "07_fusion.png")

    def v_boards(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-74, 12, -38), (-112, 14, -60), 62, "Bestenlisten", "2 Bildschirm-Tafeln mit Rahmen, Leuchtkante, Ständern",
                    "08_tafeln.png")

    def v_glass(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-30, 14, 65), (0, 8, 109), 66, "Glaswand und Zuschauerbänke",
                    "Glas mit Metallrahmen, Pfosten, Eck-Pfeiler mit Lampen, Bänke, Kampf-Terminal", "09_glas.png")

    def v_park(ctx):
        sc = ctx.scene()
        return shot(ctx, sc, (-112, 14, -30), (-170, 8, 26), 66, "Park-Portal und Handels-Ecke",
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
