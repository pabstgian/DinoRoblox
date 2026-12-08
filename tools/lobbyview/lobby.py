"""lobby.py - Nachbau der Lobby aus src/server/Services/LobbyService (Python-Port, gleiche Reihenfolge).

Quelle je Funktion:
  Build.box / sign / billboard ......... LobbyService/Build.luau
  ground, plaza, paths, volcano, rim ... LobbyService/World.luau
  build_zone, origin_for ............... LobbyService/Zones.luau
  portal ............................... LobbyService/PortalBuilder.luau
  battle, lab, park, trade, shop, lex .. LobbyService/Stations.luau
  board_hall ........................... LobbyService/BoardHall.luau
  vip .................................. LobbyService/VipBuilder.luau
  tree, rock, fern, scatter ............ LobbyService/Decor.luau
  portal_lock_veils .................... client/Controllers/LobbyController/PortalLocks.luau (nur Client)
  portal_stage_strips .................. dito, Etappen-Leiste I / II / III (Welle C, nur Client)

Einzige bekannte Abweichung in der Logik: Zufall. Roblox `Random.new(seed)` ist nicht nachbaubar; hier läuft
Python `random.Random(seed)` in derselben Aufruf-Reihenfolge. Deko, Gras-Flecken und Felswand-Höhen folgen also
denselben Regeln (Mengen, Abstände, Grössenbereiche), liegen aber an anderen Stellen als im Spiel.
"""
from __future__ import annotations

import math
import random

from geom import CF, Label, Part, lerp_color, v_mul

WHITE = (255.0, 255.0, 255.0)
BLACK = (0.0, 0.0, 0.0)


def rgb(r, g, b):
    return (float(r), float(g), float(b))


class Rng:
    """Ersatz für Roblox Random (gleiche Schnittstelle, anderer Zahlenstrom)."""

    def __init__(self, seed):
        self.r = random.Random(seed)

    def num(self, a=None, b=None):
        x = self.r.random()
        if a is None:
            return x
        return a + (b - a) * x

    def int(self, a, b):
        return self.r.randint(int(a), int(b))


class Scene:
    def __init__(self):
        self.parts: list[Part] = []
        self.labels: list[Label] = []
        self.notes: list[str] = []
        self.anchors: dict = {}  # benannte Punkte (Zonen-Mitten, Prompt-Anker ...)


class Ctx:
    __slots__ = ("scene", "origin", "group")

    def __init__(self, scene: Scene, origin: CF, group: str = ""):
        self.scene = scene
        self.origin = origin
        self.group = group


# ---------------------------------------------------------------------------
# Build.luau
# ---------------------------------------------------------------------------

def box(ctx: Ctx, name, pos, size, color, material=None, opts=None) -> Part:
    o = opts or {}
    cf = ctx.origin * CF.new(pos[0], pos[1] + size[1] / 2, pos[2])
    rot = o.get("rot")
    if rot is not None:
        cf = cf * CF.angles_deg(rot[0], rot[1], rot[2])
    shape = "Block"
    if o.get("wedge"):
        shape = "Wedge"
    elif o.get("shape"):
        shape = o["shape"]
    p = Part(
        name=name, cf=cf, size=tuple(float(s) for s in size), color=tuple(color), material=material or "SmoothPlastic",
        transparency=o.get("transparency", 0.0) or 0.0, reflectance=o.get("reflectance", 0.0) or 0.0, shape=shape,
        shadow=o.get("shadow", True), group=ctx.group,
    )
    ctx.scene.parts.append(p)
    return p


def marker_pos(ctx: Ctx, pos):
    return ctx.origin.point(pos)


def sign(ctx: Ctx, name, pos, size, background, lines, opts=None) -> Part:
    o = opts or {}
    p = box(ctx, name, pos, size, background, o.get("material"), {"shadow": False, "rot": o.get("rot")})
    p.sign = {
        "kind": "sign",
        "pps": o.get("pixelsPerStud", 30),
        "lines": [dict(text=ln["text"], color=ln.get("color", o.get("textColor", WHITE)), weight=ln.get("weight", 1),
                       font=ln.get("font", "GothamBlack" if i == 0 else "GothamBold")) for i, ln in enumerate(lines)],
    }
    return p


def billboard(ctx: Ctx, pos, text, subtitle, color, max_distance, size):
    lab = Label(pos=ctx.origin.point(pos), title=text, subtitle=subtitle, color=tuple(color), max_distance=max_distance,
                size_px=tuple(size), group=ctx.group)
    ctx.scene.labels.append(lab)
    return lab


# ---------------------------------------------------------------------------
# World.luau
# ---------------------------------------------------------------------------

def world_ground(scene, cfg, rng):
    ctx = Ctx(scene, CF.new(), "Boden")
    w = cfg["world"]
    c = cfg["colors"]
    box(ctx, "Ground", (0, -w["groundThickness"], 0), (w["groundHalf"] * 2, w["groundThickness"], w["groundHalf"] * 2),
        c["grass"], None, {"shadow": False})
    half = w["playableHalf"] - 20
    for i in range(1, cfg["decor"]["grassPatches"] + 1):
        sx, sz = rng.num(24, 60), rng.num(24, 60)
        x = rng.num(-half, half)
        z = rng.num(-half, half)
        box(ctx, "GrassPatch", (x, 0, z), (sx, cfg["layers"]["grassPatchTop"], sz),
            c["grassDark"] if i % 2 == 0 else c["grassLight"], None, {"shadow": False})


def world_plaza(scene, cfg):
    ctx = Ctx(scene, CF.new(), "Platz")
    p = cfg["plaza"]
    l = cfg["layers"]
    c = cfg["colors"]
    box(ctx, "PlazaBase", (0, 0, 0), (p["baseSize"], l["plazaBaseTop"], p["baseSize"]), c["plazaBase"], None, {"shadow": False})
    box(ctx, "PlazaInner", (0, 0, 0), (p["innerSize"], l["plazaInnerTop"], p["innerSize"]), c["plazaInner"], None, {"shadow": False})
    quarters = [("Trias", -1, -1), ("Jura", 1, -1), ("Kreide", 1, 1), ("Eiszeit", -1, 1)]
    mosaic_h = l["mosaicTop"] - l["plazaInnerTop"]
    half = p["mosaicSize"] / 2
    for pid, qx, qz in quarters:
        look = cfg["portalLook"][pid]
        box(ctx, "Mosaic_" + pid, (qx * half, l["plazaInnerTop"], qz * half), (p["mosaicSize"], mosaic_h, p["mosaicSize"]),
            lerp_color(look["color"], WHITE, 0.4), None, {"shadow": False})
        ox, oz = qx * p["obeliskOffset"], qz * p["obeliskOffset"]
        box(ctx, "ObeliskBase", (ox, l["plazaInnerTop"], oz), (5, 1, 5), c["stoneDark"])
        box(ctx, "Obelisk", (ox, l["plazaInnerTop"] + 1, oz), (3, p["obeliskHeight"], 3), look["stone"])
        box(ctx, "ObeliskCrystal", (ox, l["plazaInnerTop"] + 1 + p["obeliskHeight"] + 0.4, oz), (2, 2, 2), look["color"], "Neon",
            {"collide": False, "shadow": False, "rot": (45, 45, 0)})
    for x in (-20, 20):
        box(ctx, "BenchSeat", (x, l["plazaInnerTop"], p["benchOffset"] - 2), (6, 0.9, 2), c["wood"], None, {"shadow": False})
        box(ctx, "BenchBack", (x, l["plazaInnerTop"] + 0.9, p["benchOffset"] - 0.8), (6, 1.5, 0.5), c["woodDark"], None, {"shadow": False})
    s = cfg["spawn"]
    sp = Part(name=s["name"], cf=CF.new(0, l["mosaicTop"] + s["size"][1] / 2, 0), size=tuple(s["size"]), color=tuple(s["color"]),
              group="Platz")
    scene.parts.append(sp)
    scene.anchors["Spawn"] = sp.cf.p


def zone_origin(d) -> CF:
    a = math.radians(d["angle"])
    pos = (math.sin(a) * d["radius"], 0.0, -math.cos(a) * d["radius"])
    return CF.look_at(pos, (0.0, 0.0, 0.0))


def world_paths(scene, cfg, origins):
    result = []
    c = cfg["colors"]
    pc = cfg["paths"]
    for d in cfg["zones"]:
        a = math.radians(d["angle"])
        direction = (math.sin(a), 0.0, -math.cos(a))
        r0 = pc["startRadius"]
        r1 = d["radius"] - d["front"] - 1
        length = r1 - r0
        mid = v_mul(direction, (r0 + r1) / 2)
        ctx = Ctx(scene, CF.look_at(mid, (0.0, 0.0, 0.0)), "Wege")
        box(ctx, "Path_" + d["zone"], (0, 0, 0), (pc["width"], cfg["layers"]["pathTop"], length), c["path"], None, {"shadow": False})
        for side in (-1, 1):
            box(ctx, "PathEdge", ((pc["width"] / 2 + 0.3) * side, 0, 0), (0.6, cfg["layers"]["pathTop"], length), c["pathEdge"], None,
                {"shadow": False})
        result.append({"pos": origins[d["zone"]].p, "a": v_mul(direction, r0), "b": v_mul(direction, r1)})
    return result


LAVA_OFFSETS = [-6, 3, -2, 5, 0]


def world_volcano(scene, cfg):
    v = cfg["volcano"]
    c = cfg["colors"]
    ctx = Ctx(scene, CF.new(*v["center"]), "Vulkan")
    y = 0.0
    layers = v["layers"]
    for i, (size, height) in enumerate(layers, start=1):
        shade = lerp_color(c["basalt"], rgb(110, 96, 100), (i - 1) * 0.08)
        box(ctx, "Layer%d" % i, (0, y, 0), (size, height, size), shade)
        x = LAVA_OFFSETS[i - 1] if i - 1 < len(LAVA_OFFSETS) else 0
        box(ctx, "Lava%d" % i, (x, y, size / 2 + 0.2), (v["lavaWidth"], height, 0.5), c["lava"], "Neon", {"collide": False, "shadow": False})
        upper = layers[i] if i < len(layers) else None
        next_size = upper[0] if upper else size - 14
        step_depth = (size - next_size) / 2
        next_x = LAVA_OFFSETS[i] if i < len(LAVA_OFFSETS) else x
        box(ctx, "LavaStep%d" % i, ((x + next_x) / 2, y + height, size / 2 - step_depth / 2),
            (v["lavaWidth"] + abs(x - next_x), 0.3, step_depth), c["lava"], "Neon", {"collide": False, "shadow": False})
        y += height
    box(ctx, "RimFront", (0, y, 13), (30, 3, 4), c["basalt"])
    box(ctx, "RimBack", (0, y, -13), (30, 3, 4), c["basalt"])
    box(ctx, "RimLeft", (-13, y, 0), (4, 3, 22), c["basalt"])
    box(ctx, "RimRight", (13, y, 0), (4, 3, 22), c["basalt"])
    box(ctx, "CraterLava", (0, y, 0), (22, 2.2, 22), c["lava"], "Neon", {"collide": False, "shadow": False})
    box(ctx, "CraterGlow", (0, y + 1, 0), (10, 6, 10), c["lava"], "Neon", {"collide": False, "shadow": False, "transparency": 0.25})
    scene.anchors["VolcanoSmoke"] = ctx.origin.point((0, y + 4, 0))
    scene.anchors["VolcanoTop"] = ctx.origin.point((0, y, 0))


def world_rim(scene, cfg, rng):
    ctx = Ctx(scene, CF.new(), "Felswand")
    r = cfg["rim"]
    ph = cfg["world"]["playableHalf"]
    colors = cfg["colors"]["rock"]

    def block(name, cx, cz, sx, sz):
        h = rng.num(r["minHeight"], r["maxHeight"])
        col = colors[rng.int(1, len(colors)) - 1]
        box(ctx, name, (cx, -4, cz), (sx, h + 4, sz), col, None, {"shadow": False})

    depth = r["depth"]
    long_len = 2 * ph + 2 * depth
    count = math.ceil(long_len / r["blockWidth"])
    step = long_len / count
    for i in range(1, count + 1):
        t = -long_len / 2 + (i - 0.5) * step
        block("RimN", t, -(ph + depth / 2), step + 2, depth)
        block("RimS", t, ph + depth / 2, step + 2, depth)
    short_len = 2 * ph
    short_count = math.ceil(short_len / r["blockWidth"])
    short_step = short_len / short_count
    for i in range(1, short_count + 1):
        t = -short_len / 2 + (i - 0.5) * short_step
        block("RimW", -(ph + depth / 2), t, depth, short_step + 2)
        block("RimE", ph + depth / 2, t, depth, short_step + 2)


# ---------------------------------------------------------------------------
# Decor.luau (einzelne Stücke)
# ---------------------------------------------------------------------------

def tree(scene, cf: CF, kind, scale, rng, colors, group="Deko"):
    ctx = Ctx(scene, cf * CF.angles(0, rng.num(0, math.pi * 2), 0), group)
    s = scale
    nc = {"collide": False, "shadow": False}
    if kind == "lush":
        h = rng.num(5, 8) * s
        leaf = colors["leaf"][rng.int(1, len(colors["leaf"])) - 1]
        box(ctx, "Trunk", (0, 0, 0), (1.6 * s, h, 1.6 * s), colors["trunk"], None, {"shadow": False})
        box(ctx, "Crown1", (0, h - 1, 0), (7 * s, 3 * s, 7 * s), leaf, None, nc)
        box(ctx, "Crown2", (0, h + 2 * s - 1, 0), (5 * s, 3 * s, 5 * s), lerp_color(leaf, WHITE, 0.08), None, nc)
        box(ctx, "Crown3", (0, h + 5 * s - 1, 0), (3 * s, 2.4 * s, 3 * s), lerp_color(leaf, WHITE, 0.16), None, nc)
    elif kind == "palm":
        h = rng.num(6, 9) * s
        leaf = colors["leaf"][1]
        box(ctx, "Trunk", (0, 0, 0), (1.2 * s, h, 1.2 * s), colors["trunk"], None, {"shadow": False})
        box(ctx, "FrondA", (0, h, 0), (10 * s, 0.5, 2.2 * s), leaf, None, nc)
        box(ctx, "FrondB", (0, h + 0.1, 0), (2.2 * s, 0.5, 10 * s), leaf, None, nc)
        box(ctx, "Crown", (0, h + 0.5, 0), (2 * s, 1.6 * s, 2 * s), colors["leaf"][2], None, nc)
    elif kind == "dry":
        if rng.num() < 0.5:
            h = rng.num(4, 6.5) * s
            green = rgb(70, 140, 72)
            box(ctx, "Cactus", (0, 0, 0), (1.6 * s, h, 1.6 * s), green, None, {"shadow": False})
            box(ctx, "ArmSide", (1.5 * s, h * 0.45, 0), (1.5 * s, 1.1 * s, 1.1 * s), green, None, nc)
            box(ctx, "ArmUp", (2.0 * s, h * 0.45, 0), (1.1 * s, 2.4 * s, 1.1 * s), green, None, nc)
        else:
            h = rng.num(4.5, 7) * s
            wood = rgb(110, 86, 66)
            box(ctx, "Trunk", (0, 0, 0), (1.4 * s, h, 1.4 * s), wood, None, {"shadow": False})
            box(ctx, "BranchA", (0.2, h * 0.7, 0), (0.9 * s, 3.4 * s, 0.9 * s), wood, None, {"collide": False, "shadow": False, "rot": (0, 0, -38)})
            box(ctx, "BranchB", (-0.2, h * 0.8, 0), (0.9 * s, 3 * s, 0.9 * s), wood, None, {"collide": False, "shadow": False, "rot": (0, 0, 40)})
    else:
        pine = rgb(46, 104, 66)
        snow = rgb(244, 247, 252)
        box(ctx, "Trunk", (0, 0, 0), (1.2 * s, 4 * s, 1.2 * s), colors["trunk"], None, {"shadow": False})
        box(ctx, "Tier1", (0, 3 * s, 0), (8 * s, 2.2 * s, 8 * s), pine, None, nc)
        box(ctx, "Tier2", (0, 5 * s, 0), (6 * s, 2.2 * s, 6 * s), pine, None, nc)
        box(ctx, "Tier3", (0, 7 * s, 0), (4 * s, 2.2 * s, 4 * s), pine, None, nc)
        box(ctx, "Snow", (0, 9 * s, 0), (2.6 * s, 1.6 * s, 2.6 * s), snow, None, nc)


def rock(scene, cf: CF, scale, rng, colors, snow_cap=False, group="Deko"):
    ctx = Ctx(scene, cf * CF.angles(0, rng.num(0, math.pi * 2), 0), group)
    c = colors["rock"][rng.int(1, len(colors["rock"])) - 1]
    w, h, d = rng.num(3, 6) * scale, rng.num(2, 4.5) * scale, rng.num(3, 5.5) * scale
    box(ctx, "Rock", (0, -0.3, 0), (w, h, d), c, None, {"shadow": False})
    box(ctx, "RockSmall", (w * 0.45, -0.3, d * 0.3), (w * 0.5, h * 0.55, d * 0.5), lerp_color(c, BLACK, 0.12), None, {"shadow": False})
    if snow_cap:
        box(ctx, "Snow", (0, h - 0.5, 0), (w * 0.85, 0.9, d * 0.85), colors["snow"], None, {"collide": False, "shadow": False})


def fern(scene, cf: CF, scale, rng, colors, group="Deko"):
    ctx = Ctx(scene, cf * CF.angles(0, rng.num(0, math.pi * 2), 0), group)
    leaf = colors["leaf"][rng.int(1, len(colors["leaf"])) - 1]
    s = scale
    box(ctx, "LeafM", (0, 0, 0), (0.4, 3.4 * s, 1.8 * s), leaf, None, {"collide": False, "shadow": False})
    box(ctx, "LeafL", (-0.5 * s, 0, 0), (0.4, 3 * s, 1.6 * s), lerp_color(leaf, WHITE, 0.1), None,
        {"collide": False, "shadow": False, "rot": (0, 20, 24)})
    box(ctx, "LeafR", (0.5 * s, 0, 0), (0.4, 3 * s, 1.6 * s), lerp_color(leaf, BLACK, 0.1), None,
        {"collide": False, "shadow": False, "rot": (0, -20, -24)})


def _dist_to_segment(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    len_sq = dx * dx + dz * dz
    t = 0.0
    if len_sq > 0:
        t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / len_sq))
    cx, cz = ax + dx * t, az + dz * t
    return math.sqrt((px - cx) ** 2 + (pz - cz) ** 2)


def _tree_kind_for(angle_deg, rng):
    if -120 <= angle_deg < -30:
        return "dry"
    if -30 <= angle_deg < 30:
        return "lush"
    if 30 <= angle_deg < 100:
        return "snow"
    return "lush" if rng.num() < 0.5 else "palm"


def decor_scatter(scene, cfg, stations, rng):
    d = cfg["decor"]
    half = cfg["world"]["playableHalf"] - 8
    volcano = cfg["volcano"]["center"]
    colors = cfg["colors"]

    def is_free(x, z, shrink, path_margin):
        if math.sqrt(x * x + z * z) < d["plazaKeepOut"] - shrink:
            return False
        if math.sqrt((x - volcano[0]) ** 2 + (z - volcano[2]) ** 2) < d["volcanoKeepOut"]:
            return False
        for st in stations:
            if math.sqrt((x - st["pos"][0]) ** 2 + (z - st["pos"][2]) ** 2) < d["stationKeepOut"] - shrink:
                return False
            if _dist_to_segment(x, z, st["a"][0], st["a"][2], st["b"][0], st["b"][2]) < path_margin:
                return False
        return True

    def find_spot(shrink, path_margin):
        for _ in range(d["maxAttempts"]):
            x = rng.num(-half, half)
            z = rng.num(-half, half)
            if is_free(x, z, shrink, path_margin):
                return x, z
        return None, None

    placed = 0
    for _ in range(d["trees"]):
        x, z = find_spot(0, d["pathKeepOut"] + 1)
        if x is not None:
            angle = math.degrees(math.atan2(x, -z))
            kind = _tree_kind_for(angle, rng)
            tree(scene, CF.new(x, 0, z), kind, rng.num(0.85, 1.4), rng, colors)
            placed += 1
    for _ in range(d["rocks"]):
        x, z = find_spot(6, d["pathKeepOut"] + 2)
        if x is not None:
            angle = math.degrees(math.atan2(x, -z))
            rock(scene, CF.new(x, 0, z), rng.num(0.8, 1.6), rng, colors, 30 <= angle < 100)
            placed += 1
    for _ in range(d["ferns"]):
        x, z = find_spot(8, d["pathKeepOut"] - 1)
        if x is not None:
            fern(scene, CF.new(x, 0, z), rng.num(0.9, 1.4), rng, colors)
            placed += 1
    return placed


# ---------------------------------------------------------------------------
# PortalBuilder.luau
# ---------------------------------------------------------------------------

def _style_trias(ctx, look, cfg, rng):
    for side in (-1, 1):
        for i, y in enumerate((4, 8, 12), start=1):
            box(ctx, "Band%d" % i, (11 * side, y, 0), (4.2, 1, 4.2), look["stoneDark"])
    for side in (-1, 1):
        box(ctx, "MesaBase", (21 * side, 0, 3), (7, 6, 6), look["stoneDark"])
        box(ctx, "MesaTop", (21 * side, 6, 3), (5, 4, 4.5), look["stone"])
        cctx = Ctx(ctx.scene, ctx.origin * CF.new(18 * side, 0, -6), ctx.group)
        green = rgb(70, 140, 72)
        box(cctx, "Cactus", (0, 0, 0), (1.6, 5.5, 1.6), green, None, {"shadow": False})
        box(cctx, "CactusArm", (1.4, 2.4, 0), (1.4, 1.1, 1.1), green, None, {"collide": False, "shadow": False})
        box(cctx, "CactusArmUp", (1.9, 2.4, 0), (1.1, 2.2, 1.1), green, None, {"collide": False, "shadow": False})


def _style_jura(ctx, look, cfg, rng):
    leaf = cfg["colors"]["leaf"]
    for side in (-1, 1):
        box(ctx, "Moss", (11 * side, 17, 0), (4.6, 0.8, 4.6), leaf[0], None, {"shadow": False})
    for i, x in enumerate((-10, 0, 10), start=1):
        box(ctx, "Canopy%d" % i, (x, 22.5, 0), (8, 2.4, 6), leaf[(i % 3)], None, {"collide": False, "shadow": False})
    for i, (x, h) in enumerate(((-7.5, 5), (-3.5, 7), (4, 4.5), (8, 6.5)), start=1):
        box(ctx, "Vine%d" % i, (x, 17 - h, -1.6), (0.5, h, 0.5), leaf[1], None, {"collide": False, "shadow": False})
    for side in (-1, 1):
        fern(ctx.scene, ctx.origin * CF.new(19 * side, 0, -5), 1.3, rng, cfg["colors"], ctx.group)
        fern(ctx.scene, ctx.origin * CF.new(21 * side, 0, -2), 1.1, rng, cfg["colors"], ctx.group)
        tree(ctx.scene, ctx.origin * CF.new(23 * side, 0, 4), "lush", 1.0, rng, cfg["colors"], ctx.group)


def _style_kreide(ctx, look, cfg, rng):
    for side in (-1, 1):
        for i, y in enumerate((5, 9, 13), start=1):
            box(ctx, "Band%d" % i, (11 * side, y, 0), (4.2, 0.8, 4.2), look["color"])
        box(ctx, "ChalkBase", (20.5 * side, 0, 3), (8, 8, 6), look["stone"])
        box(ctx, "ChalkTop", (20.5 * side + 1.2 * side, 8, 3.5), (5, 5, 5), look["stoneDark"])
        tree(ctx.scene, ctx.origin * CF.new(17 * side, 0, -5), "palm", 1.1, rng, cfg["colors"], ctx.group)


def _style_eiszeit(ctx, look, cfg, rng):
    snow = cfg["colors"]["snow"]
    box(ctx, "SnowCap", (0, 22.5, 0), (31, 1.4, 6.2), snow, None, {"shadow": False})
    for side in (-1, 1):
        box(ctx, "Drift", (16 * side, 0, -1), (6, 1.4, 4), snow, None, {"shadow": False})
    for i, (x, h) in enumerate(((-9, 3), (-6, 4.5), (-3, 2.5), (3, 3.5), (6, 2.5), (9, 4)), start=1):
        box(ctx, "Icicle%d" % i, (x, 17 - h, -2), (0.6, h, 0.6), look["stone"], "Ice",
            {"collide": False, "shadow": False, "transparency": 0.15})
    for side in (-1, 1):
        tree(ctx.scene, ctx.origin * CF.new(21 * side, 0, 4), "snow", 1.1, rng, cfg["colors"], ctx.group)
        rock(ctx.scene, ctx.origin * CF.new(19 * side, 0, -6), 1.2, rng, cfg["colors"], True, ctx.group)


PORTAL_STYLES = {"Trias": _style_trias, "Jura": _style_jura, "Kreide": _style_kreide, "Eiszeit": _style_eiszeit}


def build_portal(ctx, portal_id, portal, cfg, rng):
    look = cfg["portalLook"][portal_id]
    color = look["color"]
    pc = cfg["portal"]
    box(ctx, "Patch", (0, 0, 4), (40, cfg["layers"]["patchTop"], 36), look["ground"], None, {"shadow": False})
    box(ctx, "StepLow", (0, 0, 0), (36, 0.5, 18), look["stoneDark"])
    box(ctx, "StepHigh", (0, 0, 0), (32, 1.0, 14), look["stone"])
    pillar_mat = "Ice" if portal_id == "Eiszeit" else None
    for side in (-1, 1):
        box(ctx, "Pillar", (11 * side, 1, 0), (4, 16, 4), look["stone"], pillar_mat)
    box(ctx, "Lintel", (0, 17, 0), (30, 5.5, 5), look["stoneDark"], pillar_mat)
    sign(ctx, "EraSign", (0, 17.45, -2.75), (26, 4.6, 0.5), rgb(26, 28, 38), [
        {"text": portal["displayName"], "color": WHITE, "weight": 2.1},
        {"text": portal["eraText"], "color": lerp_color(look["color"], WHITE, 0.55), "weight": 1.15, "font": "GothamBold"},
    ], {"pixelsPerStud": pc["signPixelsPerStud"]})
    plane = box(ctx, "Plane", (0, 1, 0), (18, 16, 0.5), color, "Neon", {"collide": False, "transparency": 0.35, "shadow": False})
    plane.extra["portalId"] = portal_id
    box(ctx, "PlaneBack", (0, 1, 1.2), (17.6, 15.6, 0.3), lerp_color(color, WHITE, 0.5), "Neon",
        {"collide": False, "transparency": 0.55, "shadow": False})
    # Kugeln: Bauposition = Mitte der Portalfläche. Der Client (LobbyController) lässt sie kreisen:
    # base * CFrame.new(cos(a) * radiusX, sin(a * 1.3) * radiusY, 0), a = t * speed + SwirlPhase. Hier: t = 0.
    sw = cfg["client"]["swirl"]
    for i in range(1, pc["swirlCount"] + 1):
        size = pc["swirlSize"]
        phase = (i - 1) * (math.pi * 2 / pc["swirlCount"])
        ox, oy = math.cos(phase) * sw["radiusX"], math.sin(phase * 1.3) * sw["radiusY"]
        orb = box(ctx, "Swirl%d" % i, (ox, pc["planeCenterY"] - size / 2 + oy, 0), (size, size, size), lerp_color(WHITE, color, 0.25),
                  "Neon", {"collide": False, "shadow": False})
        orb.extra["swirl"] = True
        orb.extra["portalId"] = portal_id
    for side in (-1, 1):
        box(ctx, "TorchPost", (17 * side, 0, -4), (1, 4, 1), cfg["colors"]["woodDark"], None, {"shadow": False})
        box(ctx, "TorchBowl", (17 * side, 4, -4), (2, 1, 2), cfg["colors"]["stoneDark"], None, {"shadow": False})
        box(ctx, "Flame", (17 * side, 5, -4), (1.2, 1.6, 1.2), cfg["colors"]["flame"], "Neon", {"collide": False, "shadow": False})
    style = PORTAL_STYLES.get(portal_id)
    if style:
        style(ctx, look, cfg, rng)


# ---------------------------------------------------------------------------
# Stations.luau
# ---------------------------------------------------------------------------

DETAIL = {"collide": False, "shadow": False}


def build_battle(ctx, d, info, cfg, rng, extra):
    c = cfg["colors"]
    red, fire, iron = rgb(170, 30, 40), rgb(224, 60, 50), rgb(50, 50, 58)
    box(ctx, "Steps", (0, 0, -10.5), (26, 0.5, 5), c["stoneDark"])
    box(ctx, "GateFloor", (0, 0, -4), (18, 0.25, 8), c["stone"])
    for side in (-1, 1):
        box(ctx, "TowerBase", (13 * side, 0, -4), (9, 3, 9), c["stoneDark"])
        box(ctx, "Tower", (13 * side, 3, -4), (8, 19, 8), c["stone"])
        for cx in (-3, 3):
            for cz in (-3, 3):
                box(ctx, "Crenel", (13 * side + cx, 22, -4 + cz), (2, 2, 2), c["stoneDark"])
        box(ctx, "Banner", (13 * side, 8, -8.2), (3.2, 9, 0.3), red, None, DETAIL)
        box(ctx, "Emblem", (13 * side, 11.2, -8.45), (1.4, 1.4, 0.2), c["gold"], "Neon", {"collide": False, "shadow": False, "rot": (0, 0, 45)})
    box(ctx, "Lintel", (0, 14, -4), (26, 6, 8), c["stone"])
    sign(ctx, "Sign", (0, 15.5, -8.25), (22, 4, 0.5), rgb(30, 22, 26), [
        {"text": info["name"], "color": rgb(255, 214, 190), "weight": 2.1},
        {"text": info["sub"], "color": rgb(255, 160, 140), "weight": 1.1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    box(ctx, "BoneA", (0, 22.4, -4), (14, 1.2, 1.2), c["bone"], None, {"shadow": False, "rot": (0, 0, 25)})
    box(ctx, "BoneB", (0, 22.4, -4), (14, 1.2, 1.2), c["bone"], None, {"shadow": False, "rot": (0, 0, -25)})
    for sx in (-6.34, 6.34):
        for y in (19.14, 25.06):
            box(ctx, "BoneKnob", (sx, y, -4), (1.8, 1.8, 1.8), c["bone"], None, {"shadow": False})
    for i in range(8):
        box(ctx, "Bar", (-8 + i * (16 / 7), 0.25, -4), (0.8, 13.75, 0.8), iron, None, DETAIL)
    box(ctx, "Glow", (0, 0.25, -1.5), (18, 13.75, 0.3), fire, "Neon", {"collide": False, "shadow": False, "transparency": 0.45})
    box(ctx, "Sand", (0, 0, 12), (44, 0.2, 24), rgb(218, 192, 132), None, {"shadow": False})
    box(ctx, "BackWall", (0, 0, 24), (44, 12, 3), c["stone"])
    for side in (-1, 1):
        box(ctx, "SideWall", (22.5 * side, 0, 12), (3, 12, 24), c["stone"])
    box(ctx, "RingN", (0, 0.2, 4), (16, 0.15, 0.8), fire, "Neon", DETAIL)
    box(ctx, "RingS", (0, 0.2, 20), (16, 0.15, 0.8), fire, "Neon", DETAIL)
    box(ctx, "RingW", (-7.6, 0.2, 12), (0.8, 0.15, 16), fire, "Neon", DETAIL)
    box(ctx, "RingE", (7.6, 0.2, 12), (0.8, 0.15, 16), fire, "Neon", DETAIL)
    for side in (-1, 1):
        box(ctx, "BrazierPost", (19 * side, 0, -12), (1.4, 3, 1.4), c["stoneDark"])
        box(ctx, "BrazierBowl", (19 * side, 3, -12), (3, 1, 3), iron)
        box(ctx, "Flame", (19 * side, 4, -12), (1.8, 2, 1.8), c["flame"], "Neon", DETAIL)
    return None


def build_lab(ctx, d, info, cfg, rng, extra):
    white, cyan, pink = rgb(236, 240, 246), rgb(70, 210, 240), rgb(255, 80, 200)
    dark, glass = rgb(50, 60, 80), rgb(150, 220, 235)
    box(ctx, "Floor", (0, 0, 0), (34, 0.5, 26), white)
    box(ctx, "BackWall", (0, 0.5, 11.75), (34, 12, 1.5), white)
    box(ctx, "BackStripe", (0, 5, 10.9), (34, 1.2, 0.2), cyan, None, DETAIL)
    for side in (-1, 1):
        box(ctx, "GlassWall", (16.4 * side, 0.5, 0), (1, 12, 24), glass, "Glass", {"transparency": 0.55, "shadow": False})
        for z in (-12, 0, 12):
            box(ctx, "Post", (16.4 * side, 0.5, z), (1.6, 12.2, 1.6), white)
    roof = box(ctx, "Roof", (0, 12.5, 0), (36, 1.2, 28), white)
    roof.extra["roof"] = True
    box(ctx, "Fascia", (0, 11.3, -13.2), (36, 3.4, 1.4), dark)
    sign(ctx, "Sign", (0, 11.65, -14.1), (28, 2.8, 0.4), rgb(20, 28, 40), [
        {"text": info["name"], "color": cyan, "weight": 1.8},
        {"text": info["sub"], "color": white, "weight": 1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    box(ctx, "TubeBase", (0, 0.5, 2), (8, 0.8, 8), dark)
    box(ctx, "Tube", (0, 1.3, 2), (5, 11, 5), glass, "Glass", {"transparency": 0.65, "shadow": False})
    for i in range(10):
        theta = math.radians(i * 40)
        y = 1.8 + i * 0.95
        cx, cz = math.cos(theta) * 1.6, math.sin(theta) * 1.6
        box(ctx, "HelixA", (cx, y, 2 + cz), (0.8, 0.8, 0.8), cyan, "Neon", DETAIL)
        box(ctx, "HelixB", (-cx, y, 2 - cz), (0.8, 0.8, 0.8), pink, "Neon", DETAIL)
        if i % 2 == 0:
            box(ctx, "HelixRung", (0, y + 0.3, 2), (3.2, 0.2, 0.2), white, "Neon", {"collide": False, "shadow": False, "rot": (0, -i * 40, 0)})
    flasks = [rgb(120, 255, 140), rgb(255, 120, 200), rgb(255, 230, 100)]
    for side in (-1, 1):
        box(ctx, "Table", (10 * side, 0.5, 8), (8, 2.6, 3), rgb(200, 210, 222))
        for k in range(3):
            box(ctx, "Flask", (10 * side - 2.5 + k * 2.5, 3.1, 8), (0.9, 1.2, 0.9), flasks[k], "Neon", DETAIL)
        box(ctx, "Monitor", (10 * side, 4.8, 10.7), (3, 2.2, 0.3), rgb(24, 28, 36), None, DETAIL)
        box(ctx, "Screen", (10 * side, 5.05, 10.45), (2.6, 1.7, 0.1), rgb(80, 255, 150), "Neon",
            {"collide": False, "shadow": False, "transparency": 0.2})
    return (0, 2.5, -4)


def build_park_gate(ctx, d, info, cfg, rng, extra):
    c = cfg["colors"]
    hedge = rgb(58, 118, 62)
    green = d["color"]
    for side in (-1, 1):
        box(ctx, "PillarBase", (9 * side, 0, 0), (4.6, 1.4, 4.6), c["stone"])
        box(ctx, "Pillar", (9 * side, 1.4, 0), (3.6, 9.6, 3.6), c["woodDark"])
        box(ctx, "Lantern", (11 * side, 16, 0), (1.2, 1.2, 1.2), rgb(255, 232, 150), "Neon", DETAIL)
        for x in (13, 16, 19, 22):
            box(ctx, "FencePost", (x * side, 0, 0), (0.8, 3.4, 0.8), c["wood"], None, {"shadow": False})
        box(ctx, "RailLow", (17.5 * side, 1, 0), (9.8, 0.5, 0.4), c["wood"], None, {"shadow": False})
        box(ctx, "RailHigh", (17.5 * side, 2.3, 0), (9.8, 0.5, 0.4), c["wood"], None, {"shadow": False})
        box(ctx, "Hedge", (17.5 * side, 0, 3), (9.8, 3.4, 2.6), hedge, None, {"shadow": False})
        box(ctx, "HedgeSide", (12 * side, 0, 8.5), (2.4, 5, 15), hedge, None, {"shadow": False})
    box(ctx, "Beam", (0, 11, 0), (24, 5, 3.4), c["wood"])
    sign(ctx, "Sign", (0, 11.7, -1.9), (18, 3.6, 0.4), rgb(52, 36, 24), [
        {"text": info["name"], "color": rgb(190, 255, 190), "weight": 2},
        {"text": info["sub"], "color": rgb(255, 240, 205), "weight": 1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    box(ctx, "Pad", (0, 0, 0), (14, 0.3, 8), green, "Neon", {"collide": False, "shadow": False, "transparency": 0.35})
    box(ctx, "Walk", (0, 0, 7.5), (8, 0.2, 13), c["path"], None, {"shadow": False})
    box(ctx, "HedgeBack", (0, 0, 14.5), (24, 5, 2.4), hedge, None, {"shadow": False})
    return None


def build_trade(ctx, d, info, cfg, rng, extra):
    c = cfg["colors"]
    blue, orange = rgb(60, 120, 220), rgb(240, 150, 50)
    box(ctx, "DaisLow", (0, 0, 0), (30, 0.35, 28), c["stoneDark"])
    box(ctx, "Dais", (0, 0, 0), (26, 0.7, 24), c["stoneLight"])
    box(ctx, "Table", (0, 0.7, 4), (8, 2.4, 3.2), c["wood"])
    box(ctx, "TableTop", (0, 3.1, 4), (9, 0.4, 4), c["woodDark"])
    for sx in (-2.6, 2.6):
        for sz in (0.2, 7.8):
            box(ctx, "Stool", (sx, 0.7, sz), (1.6, 1.5, 1.6), c["wood"], None, {"shadow": False})
    box(ctx, "PoleBlue", (-11, 0.7, 3), (0.6, 11, 0.6), c["woodDark"], None, {"shadow": False})
    box(ctx, "PoleOrange", (11, 0.7, 3), (0.6, 11, 0.6), c["woodDark"], None, {"shadow": False})
    box(ctx, "FlagBlue", (-8.5, 8.5, 3), (4.6, 2.6, 0.3), blue, None, DETAIL)
    box(ctx, "FlagOrange", (8.5, 8.5, 3), (4.6, 2.6, 0.3), orange, None, DETAIL)
    cyan_a, orange_a = rgb(80, 200, 255), rgb(255, 150, 60)
    ao = {"collide": False, "shadow": False, "transparency": 0.1}
    box(ctx, "ArrowBarR", (0, 7.4, 4), (6, 0.9, 0.9), cyan_a, "Neon", ao)
    box(ctx, "ArrowHeadR", (3.6, 7.05, 4), (1.6, 1.6, 0.9), cyan_a, "Neon", dict(ao, rot=(0, 0, 45)))
    box(ctx, "ArrowBarL", (0, 5.8, 4), (6, 0.9, 0.9), orange_a, "Neon", ao)
    box(ctx, "ArrowHeadL", (-3.6, 5.45, 4), (1.6, 1.6, 0.9), orange_a, "Neon", dict(ao, rot=(0, 0, 45)))
    for side in (-1, 1):
        box(ctx, "SignPost", (6 * side, 0.7, 11.6), (0.8, 9.5, 0.8), c["woodDark"], None, {"shadow": False})
    sign(ctx, "Sign", (0, 5.2, 11), (16, 4.4, 0.5), rgb(40, 34, 30), [
        {"text": info["name"], "color": rgb(255, 214, 140), "weight": 2},
        {"text": info["sub"], "color": rgb(235, 235, 240), "weight": 1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    for side in (-1, 1):
        box(ctx, "LampPost", (12.4 * side, 0.7, -10), (0.7, 6, 0.7), rgb(50, 50, 58), None, {"shadow": False})
        box(ctx, "Lamp", (12.4 * side, 6.7, -10), (1.5, 1.5, 1.5), rgb(255, 214, 130), "Neon", DETAIL)
    box(ctx, "CrateA", (-10, 0.7, 10), (2.2, 2, 2.2), c["wood"], None, {"shadow": False})
    box(ctx, "CrateB", (-10, 2.7, 10), (1.7, 1.6, 1.7), c["woodDark"], None, {"shadow": False})
    box(ctx, "CrateC", (10, 0.7, 10), (2.2, 2, 2.2), c["wood"], None, {"shadow": False})
    return (0, 2.5, -2)


def build_shop(ctx, d, info, cfg, rng, extra):
    c = cfg["colors"]
    red, cream, gold = rgb(214, 64, 64), rgb(250, 244, 230), c["gold"]
    box(ctx, "Floor", (0, 0, 0), (28, 0.5, 18), c["wood"])
    box(ctx, "BackWall", (0, 0.5, 7.25), (26, 10.5, 1.5), rgb(236, 214, 170))
    for side in (-1, 1):
        box(ctx, "Post", (12 * side, 0.5, -6.5), (1.4, 8.4, 1.4), c["woodDark"])
    for i in range(8):
        aw = box(ctx, "Awning%d" % (i + 1), (-11.375 + i * 3.25, 10, 0.5), (3.25, 0.5, 14.5), red if i % 2 == 0 else cream, None,
                 {"shadow": False, "rot": (-10, 0, 0)})
        aw.extra["roof"] = True
    box(ctx, "Counter", (0, 0.5, -2), (22, 3.2, 3), c["wood"])
    box(ctx, "CounterTop", (0, 3.7, -2), (23, 0.4, 3.8), rgb(180, 140, 96))
    box(ctx, "ShelfLow", (0, 3, 5.4), (22, 0.4, 2), c["wood"])
    box(ctx, "ShelfHigh", (0, 6.2, 5.4), (22, 0.4, 2), c["wood"])
    rlist = extra.get("rarities") or []
    for i in range(1, 8):
        col = rlist[i - 1]["color"] if i - 1 < len(rlist) else rgb(200, 200, 200)
        box(ctx, "Pack%d" % i, (-9 + (i - 1) * 3, 6.6, 5.4), (1.6, 2.2, 0.5), col, "Neon", {"collide": False, "shadow": False, "transparency": 0.15})
    for x in (-6, 0, 6):
        box(ctx, "Crate", (x, 3.4, 5.4), (2, 1.6, 2), c["woodDark"], None, {"shadow": False})
    for k in range(3):
        box(ctx, "Coin", (-6 + (k % 2) * 0.2, 2.9 + k * 0.6, -2), (0.6, 3, 3), gold, None,
            {"shadow": False, "shape": "Cylinder", "reflectance": 0.15, "rot": (0, 0, 90)})
    box(ctx, "CounterCrateA", (6, 4.1, -2), (2, 1.6, 2), c["woodDark"], None, {"shadow": False})
    box(ctx, "CounterCrateB", (8.6, 4.1, -2), (1.6, 1.2, 1.6), c["wood"], None, {"shadow": False})
    for side in (-1, 1):
        box(ctx, "SignPost", (7 * side, 10.6, 5.6), (0.8, 3, 0.8), c["woodDark"], None, {"shadow": False})
    sign(ctx, "Sign", (0, 11.8, 5), (16, 3.4, 0.5), rgb(60, 28, 28), [
        {"text": info["name"], "color": gold, "weight": 2},
        {"text": info["sub"], "color": cream, "weight": 1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    return None


BOOK_COLORS = [rgb(200, 60, 60), rgb(60, 120, 200), rgb(230, 190, 60), rgb(70, 170, 100), rgb(150, 80, 180), rgb(230, 120, 50)]


def build_lexicon(ctx, d, info, cfg, rng, extra):
    c = cfg["colors"]
    panel = rgb(96, 66, 46)
    box(ctx, "Floor", (0, 0, 0), (24, 0.5, 18), c["woodDark"])
    box(ctx, "Rug", (0, 0.5, -1), (10, 0.08, 8), rgb(140, 40, 50), None, {"collide": False, "shadow": False})
    box(ctx, "BackWall", (0, 0.5, 8.25), (24, 10, 1.5), panel)
    ci = 0
    for sx in (-7, 7):
        box(ctx, "Shelf", (sx, 0.5, 7), (8.6, 9.5, 1.2), c["wood"])
        for row in range(3):
            for j in range(3):
                ci += 1
                box(ctx, "Book", (sx - 2.7 + j * 2.7, 1 + row * 2.8, 6.1), (2.2, 2.4, 1.2), BOOK_COLORS[(ci - 1) % len(BOOK_COLORS)], None,
                    {"collide": False, "shadow": False})
    box(ctx, "LecternBase", (0, 0.5, 1), (3, 2.8, 2.4), c["wood"])
    box(ctx, "LecternTop", (0, 3.3, 1), (3.4, 0.4, 3), c["woodDark"], None, {"shadow": False, "rot": (-22, 0, 0)})
    box(ctx, "OpenBook", (0, 3.65, 1), (2.8, 0.2, 2.2), rgb(250, 244, 225), None, {"collide": False, "shadow": False, "rot": (-22, 0, 0)})
    for side in (-1, 1):
        for k in range(3):
            box(ctx, "Rib", (11 * side, 0.5, -6 + k * 2.6), (0.9, 6.5, 0.9), c["bone"], None, {"shadow": False, "rot": (0, 0, 14 * side)})
    for side in (-1, 1):
        box(ctx, "LampPost", (5 * side, 0.5, -6), (0.6, 7, 0.6), rgb(50, 50, 58), None, {"shadow": False})
        box(ctx, "Lamp", (5 * side, 7.5, -6), (1.4, 1.4, 1.4), rgb(255, 214, 130), "Neon", DETAIL)
    for side in (-1, 1):
        box(ctx, "RoofPost", (12 * side, 0.5, -8), (1.2, 10, 1.2), c["woodDark"])
    roof = box(ctx, "Roof", (0, 10.5, -0.5), (26, 1, 20), rgb(140, 50, 50))
    roof.extra["roof"] = True
    sign(ctx, "Sign", (0, 11.5, -9), (18, 3.2, 0.5), rgb(44, 30, 26), [
        {"text": info["name"], "color": rgb(255, 224, 170), "weight": 2},
        {"text": info["sub"], "color": rgb(235, 235, 240), "weight": 1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    return (0, 2.5, -3)


# ---------------------------------------------------------------------------
# BoardHall.luau
# ---------------------------------------------------------------------------

def build_board_hall(ctx, d, info, cfg, rng, extra):
    """BoardHall.luau (Welle B 08.12.2026): mehr als perRow Tafeln -> zwei Reihen mit kleineren Tafeln
    (compactSize/compactSpacing), Halle höher statt breiter; Pokale nur vor der unteren Reihe."""
    c = cfg["colors"]
    b = cfg["boards"]
    wall = rgb(46, 50, 66)
    order = extra["boards"]
    count = len(order)
    per_row = b.get("perRow") if isinstance(b.get("perRow"), (int, float)) and b.get("perRow") >= 1 else count
    two_rows = count > per_row
    size = b["compactSize"] if two_rows and b.get("compactSize") else b["size"]
    spacing = b["compactSpacing"] if two_rows and b.get("compactSpacing") else b["spacing"]
    row_gap = b.get("rowGap", 2.2)
    row_count = -(-count // int(per_row)) if two_rows else 1
    columns = int(per_row) if two_rows else count
    board_bottom = 3.2
    top_of_boards = board_bottom + row_count * size[1] + (row_count - 1) * row_gap
    sign_bottom = max(21.5, top_of_boards + 1.4)
    wall_h = max(24, sign_bottom + 3.4 + 0.4 - 1.2)
    pillar_h = wall_h + 2
    wall_w = max(44, spacing * columns + 2)
    half = wall_w / 2
    box(ctx, "Plinth", (0, 0, 0), (wall_w + 2, 1.2, 12), c["stoneDark"])
    box(ctx, "Steps", (0, 0, -7.5), (wall_w - 2, 0.6, 3), c["stone"])
    box(ctx, "Wall", (0, 1.2, 4.5), (wall_w, wall_h, 2), wall)
    bcfg = dict(b)
    bcfg["size"] = size
    for i, bd in enumerate(order):
        row, index_in_row = divmod(i, columns)
        in_this_row = min(columns, count - row * columns)
        x = -spacing * (in_this_row - 1) / 2 + index_in_row * spacing
        y = board_bottom + row * (size[1] + row_gap)
        accent = b["accent"].get(bd["id"], c["gold"])
        box(ctx, "Frame", (x, y - 0.9, 3.25), (size[0] + 1.8, size[1] + 1.8, 0.5), accent, None, {"shadow": False})
        board = box(ctx, "Board_" + bd["id"], (x, y, 2.8), (size[0], size[1], 0.4), b["background"], None, {"shadow": False})
        board.sign = {"kind": "board", "pps": b["pixelsPerStud"], "board": bd, "cfg": bcfg, "accent": accent,
                      "note": cfg["text"]["boardsNote"], "status": cfg["text"]["boardsLoading"]}
        if row == 0:
            box(ctx, "TrophyBase", (x, 1.2, -3), (2, 0.6, 2), c["gold"], None, {"shadow": False})
            box(ctx, "TrophyStem", (x, 1.8, -3), (0.7, 1.6, 0.7), c["gold"], None, {"shadow": False})
            box(ctx, "TrophyCup", (x, 3.4, -3), (2, 1.4, 2), c["gold"], None, {"shadow": False, "reflectance": 0.2})
    for side in (-1, 1):
        box(ctx, "Pillar", ((half + 1.5) * side, 1.2, 3.5), (3, pillar_h, 3), c["stoneDark"])
        box(ctx, "PillarCap", ((half + 1.5) * side, 1.2 + pillar_h, 3.5), (3.6, 1, 3.6), c["gold"], "Neon",
            {"collide": False, "shadow": False})
    sign(ctx, "Sign", (0, sign_bottom, 3), (26, 3.4, 0.5), rgb(26, 28, 40), [
        {"text": info["name"], "color": c["gold"], "weight": 2},
        {"text": info["sub"], "color": rgb(235, 235, 240), "weight": 1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    return None


# ---------------------------------------------------------------------------
# VipBuilder.luau
# ---------------------------------------------------------------------------

def build_vip(ctx, d, info, cfg, rng, extra):
    c = cfg["colors"]
    gold = c["gold"]
    purple, purple_dark = rgb(88, 50, 130), rgb(58, 30, 86)
    velvet = rgb(130, 30, 70)
    box(ctx, "Floor", (0, 0, 0), (32, 0.6, 26), purple_dark)
    box(ctx, "Carpet", (0, 0.6, 0), (6, 0.1, 22), rgb(150, 30, 60), None, DETAIL)
    box(ctx, "CarpetOutside", (0, 0, -18), (6, 0.3, 8), rgb(150, 30, 60), None, {"shadow": False})
    box(ctx, "WallFrontL", (-10.25, 0.6, -13.2), (11.5, 13.4, 1.6), purple)
    box(ctx, "WallFrontR", (10.25, 0.6, -13.2), (11.5, 13.4, 1.6), purple)
    box(ctx, "WallFrontTop", (0, 10.6, -13.2), (34, 3.4, 1.6), purple)
    box(ctx, "WallBack", (0, 0.6, 13.2), (34, 13.4, 1.6), purple)
    for side in (-1, 1):
        box(ctx, "WallSide", (16.2 * side, 0.6, 0), (1.6, 13.4, 26), purple)
        box(ctx, "DoorPillar", (5.2 * side, 0.6, -13.2), (1.4, 11.4, 2), gold, None, {"reflectance": 0.15})
    roof = box(ctx, "Roof", (0, 14, 0), (36, 1.4, 28.4), purple_dark)
    roof.extra["roof"] = True
    box(ctx, "Door", (0, 0.6, -13.2), (9, 10, 0.5), gold, "Neon", {"transparency": 0.3, "shadow": False})
    sign(ctx, "Sign", (0, 10.9, -14.2), (16, 2.8, 0.4), rgb(36, 20, 54), [
        {"text": info["name"], "color": gold, "weight": 1.9},
        {"text": info["sub"], "color": rgb(235, 225, 250), "weight": 1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    for side in (-1, 1):
        box(ctx, "CouchSeat", (12 * side, 0.7, 0), (4, 1.6, 9), velvet)
        box(ctx, "CouchBack", (14.2 * side, 0.7, 0), (0.8, 3.6, 9), velvet)
        box(ctx, "Table", (8 * side, 0.7, 0), (3, 1.2, 3), gold, None, {"reflectance": 0.15})
        for z in (-10, 10):
            box(ctx, "Column", (12.5 * side, 0.6, z), (2, 13.4, 2), gold, None, {"reflectance": 0.1})
    box(ctx, "ChandelierRing", (0, 11.6, 0), (6, 0.5, 6), gold, None, {"collide": False, "shadow": False, "reflectance": 0.2})
    for sx in (-2.2, 2.2):
        for sz in (-2.2, 2.2):
            box(ctx, "ChandelierGem", (sx, 10.4, sz), (1.2, 1.2, 1.2), rgb(255, 236, 170), "Neon", DETAIL)
    box(ctx, "PedestalBase", (0, 0.6, 8), (10, 0.6, 10), rgb(160, 120, 40))
    box(ctx, "Pedestal", (0, 1.2, 8), (8, 1.4, 8), rgb(250, 246, 235))
    st = cfg["vip"]["statue"]
    if st.get("enabled") and extra.get("dino_builder"):
        extra["dino_builder"](ctx.scene, st["dinoId"], ctx.origin * CF.new(0, 2.6, 8), st["scale"], st.get("variant", "None"),
                              st.get("detail", "low"), ctx.group)
    sign(ctx, "BackSign", (0, 5.5, 12.2), (14, 3, 0.4), rgb(36, 20, 54), [
        {"text": "VIP", "color": gold, "weight": 2},
        {"text": "Danke für deine Unterstützung!", "color": rgb(235, 225, 250), "weight": 1, "font": "GothamBold"},
    ], {"pixelsPerStud": 30})
    box(ctx, "ExitPad", (0, 0.7, -9), (6, 0.15, 3), gold, "Neon", {"collide": False, "shadow": False, "transparency": 0.3})
    return None


STATION_BUILDERS = {
    "Battle": build_battle, "Lab": build_lab, "Park": build_park_gate, "Trade": build_trade, "Shop": build_shop,
    "Lexicon": build_lexicon, "Leaderboards": build_board_hall, "Vip": build_vip,
}


# ---------------------------------------------------------------------------
# Zones.luau
# ---------------------------------------------------------------------------

def build_zone(scene, d, cfg, rng, extra):
    portal = extra["portals"].get(d.get("portalId")) if d.get("portalId") else None
    info = cfg["text"]["zones"].get(d["zone"])
    if d["kind"] == "Portal":
        display = portal["displayName"] if portal else d["zone"]
        subtitle = cfg["portalLook"][d["portalId"]]["tagline"]
    else:
        display = info["name"]
        subtitle = info["sub"]
    origin = zone_origin(d)
    ctx = Ctx(scene, origin, d["zone"])
    anchor = None
    if d["kind"] == "Portal":
        build_portal(ctx, d["portalId"], portal, cfg, rng)
    else:
        builder = STATION_BUILDERS.get(d["kind"])
        if builder:
            anchor = builder(ctx, d, info, cfg, rng, extra)
        else:
            scene.notes.append(f"Kein Bauplan für Zone {d['zone']} (Art {d['kind']})")
    lab = billboard(ctx, (0, d["labelHeight"], 0), display, subtitle, d["color"], cfg["labels"]["maxDistance"], cfg["labels"]["size"])
    lab.extra["zone"] = d["zone"]
    anchor_pos = anchor or (0, 2.5, -(d["front"] + 1))
    scene.anchors["Zone:" + d["zone"]] = {"origin": origin, "display": display, "subtitle": subtitle, "color": d["color"],
                                          "kind": d["kind"], "prompt": ctx.origin.point(anchor_pos), "def": d}


def portal_lock_veils(scene, worlds, unlocked=("Trias",), luck_text="1"):
    """Client-Anzeige gesperrter Portale (PortalLocks.luau): Schleier vor der Portalfläche + Schild."""
    if not worlds or not worlds.get("enabled", True):
        return
    veil_color = rgb(16, 18, 28)
    for p in list(scene.parts):
        if p.name != "Plane" or "portalId" not in p.extra:
            continue
        pid = p.extra["portalId"]
        if pid in unlocked or pid not in worlds["order"]:
            continue
        veil = Part(name="Veil_" + pid, cf=p.cf * CF.new(0, 0, 0.6), size=(p.size[0] + 0.4, p.size[1] + 0.4, 2.6), color=veil_color,
                    transparency=0.12, shadow=False, group=p.group, local_only=True)
        scene.parts.append(veil)
        p.extra["dimmed"] = True
        for q in scene.parts:
            if q.extra.get("swirl") and q.extra.get("portalId") == pid:
                q.extra["hidden"] = True
        thr = (worlds.get("thresholds") or {}).get(pid, 0)  # Welle C: config.stage_thresholds (Worlds.getThreshold(id, 0))
        short = worlds["texts"]["lockedShort"].replace("{luck}", format_integer(thr))
        lab = Label(pos=p.cf.point((0, 1, 0)), title="GESPERRT", subtitle=short, color=rgb(245, 245, 250), max_distance=240, kind="lock",
                    group=p.group, studs=(13, 8))
        lab.extra["have"] = "Dein %s: %s" % (worlds["texts"]["luckName"], luck_text)
        scene.labels.append(lab)


def portal_stage_strips(scene, worlds, open_stages):
    """Welle C 08.12.2026, PortalLocks.buildStrip: Etappen-Leiste I / II / III unten vor der Portalfläche jedes OFFENEN
    Welt-Portals (Welt gesperrt = keine Leiste). BillboardGui 15 x 3 Studs, Mitte 3 Studs über der Unterkante der
    Fläche, 1.2 Studs nach vorn (-Z), AlwaysOnTop, Sichtweite 160. Höchste offene Etappe = WorldLock.bestStage."""
    if not worlds or not worlds.get("enabled", True):
        return
    stages = worlds.get("stages") or []
    numerals = worlds.get("romanNumerals") or ["I", "II", "III"]
    open_set = set(open_stages)
    for p in list(scene.parts):
        if p.name != "Plane" or "portalId" not in p.extra:
            continue
        pid = p.extra["portalId"]
        own = [st for st in stages if st.get("world") == pid]
        if not own or p.extra.get("dimmed"):
            continue
        best = None
        for st in own:
            if st["id"] in open_set:
                best = st["id"]
        if best is None:
            continue
        pills = []
        for st in own:
            n = int(st.get("stage", 1))
            roman = numerals[n - 1] if 1 <= n <= len(numerals) else str(n)
            pills.append((roman, st["id"] not in open_set, st["id"] == best))
        lab = Label(pos=p.cf.point((0, -p.size[1] / 2 + 3, -1.2)), title="", subtitle=None, color=WHITE, max_distance=160,
                    kind="stages", group=p.group, studs=(15, 3))
        lab.extra["pills"] = pills
        scene.labels.append(lab)


def format_integer(n) -> str:
    s = "%.0f" % n
    sign_ = ""
    if s.startswith("-"):
        sign_, s = "-", s[1:]
    out = ""
    for i, ch in enumerate(s):
        out += ch
        rem = len(s) - i - 1
        if rem > 0 and rem % 3 == 0:
            out += "'"
    return sign_ + out


# ---------------------------------------------------------------------------
# LobbyService.buildLobby (Reihenfolge wie im Spiel)
# ---------------------------------------------------------------------------

def build_lobby(allcfg, dino_builder=None, with_decor=True) -> Scene:
    cfg = allcfg["lobby"]
    scene = Scene()
    rng = Rng(cfg["world"]["seed"])
    world_ground(scene, cfg, rng)
    world_plaza(scene, cfg)
    origins = {d["zone"]: zone_origin(d) for d in cfg["zones"]}
    stations = world_paths(scene, cfg, origins)
    world_volcano(scene, cfg)
    world_rim(scene, cfg, rng)
    extra = {"portals": allcfg["portals"], "boards": allcfg["boards"], "rarities": allcfg["rarities"], "dino_builder": dino_builder}
    for d in cfg["zones"]:
        build_zone(scene, d, cfg, rng, extra)
    scene.anchors["decorCount"] = decor_scatter(scene, cfg, stations, rng) if with_decor else 0
    return scene
