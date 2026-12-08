"""scene.py - Python-Port der Map-Bauer (MapService: Blocks, Contracts, Regions/*) als geom.Part-Listen.

Gleiche Masse und Reihenfolge wie die Luau-Bauer, aber ohne Roblox: Marker, Prompts und Lichter werden nicht
gezeichnet, ihre Lage steht in `Scene.marks` und `Scene.zones` (für die Beschriftung). Eine Scene ist EIN Zeitalter
(gleicher Bauplan, eigenes Theme). Standard-Ursprung (0, 0, 0) = lokaler Rahmen: Mitte Lobby-Platz, Boden;
+X Osten, -Z Norden. Mit origin = Map.ages[i].origin steht die Kopie wie live in der Welt.

Bei Änderungen an src/server/Services/MapService/** hier nachziehen.
"""
from __future__ import annotations

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import mapcfg  # noqa: E402
from geom import CF, Label, Part  # noqa: E402
from layout import get_age, get_layout, theme_of  # noqa: E402

NEON = "Neon"


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


class Scene:
    """Ergebnis eines Baus (ein Zeitalter): Teile, schwebende Namen, Marker und Zonen."""

    def __init__(self, data: dict, age_id: str, origin=(0.0, 0.0, 0.0)):
        self.data = data
        self.cfg = data["map"]
        self.layout = get_layout(self.cfg)
        age, index = get_age(self.cfg, age_id)
        self.age = age or self.cfg["ages"][0]
        self.age_index = (index or 0) + 1
        self.theme = theme_of(self.cfg, self.age["id"])
        self.origin = tuple(float(x) for x in origin)
        self.parts: list[Part] = []
        self.labels: list[Label] = []
        self.marks: dict = {}
        self.zones: dict = {}
        self.count: dict = {}

    def region_parts(self, name):
        return [p for p in self.parts if p.group == name]

    def world(self, x, y, z):
        return (self.origin[0] + x, self.origin[1] + y, self.origin[2] + z)


class Ctx:
    """Port von Blocks.Ctx: Ursprung (CFrame) und Region (für Zählung und Filter)."""

    def __init__(self, scene: Scene, origin: CF, region: str):
        self.scene = scene
        self.origin = origin
        self.region = region

    def sub(self, local_cf: CF | None = None) -> "Ctx":
        return Ctx(self.scene, self.origin * local_cf if local_cf is not None else self.origin, self.region)

    def _count(self):
        self.scene.count[self.region] = self.scene.count.get(self.region, 0) + 1

    # -- Teile (Blocks.part / box / rect / along / gable / ring)
    def part(self, name, local_cf: CF, size, color, material=None, transparency=0.0, shadow=True, shape="Block",
             sign=None, **extra) -> Part:
        p = Part(name=name, cf=self.origin * local_cf, size=tuple(float(s) for s in size), color=tuple(color),
                 material=material or self.scene.cfg["blockout"].get("material", "SmoothPlastic"),
                 transparency=transparency, shape=shape, shadow=shadow, group=self.region, sign=sign, extra=dict(extra))
        self.scene.parts.append(p)
        self._count()
        return p

    def box(self, name, center, size, color, yaw=0.0, **kw) -> Part:
        cf = CF.new(*center) * CF.angles(0, math.radians(yaw), 0)
        return self.part(name, cf, size, color, **kw)

    def rect(self, name, x0, x1, z0, z1, y0, y1, color, **kw) -> Part | None:
        sx, sy, sz = x1 - x0, y1 - y0, z1 - z0
        if sx <= 0.01 or sy <= 0.01 or sz <= 0.01:
            return None
        return self.part(name, CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (sx, sy, sz), color, **kw)

    def along(self, name, ax, az, bx, bz, offset, thickness, y0, y1, color, extra=0.0, **kw) -> Part | None:
        dx, dz = bx - ax, bz - az
        length = math.hypot(dx, dz)
        if length <= 0.01 or y1 - y0 <= 0.01:
            return None
        ux, uz = dx / length, dz / length
        cx = (ax + bx) / 2 + uz * offset
        cz = (az + bz) / 2 - ux * offset
        yaw = math.atan2(-uz, ux)
        cf = CF.new(cx, (y0 + y1) / 2, cz) * CF.angles(0, yaw, 0)
        return self.part(name, cf, (length + extra, y1 - y0, thickness), color, **kw)

    def gable(self, name, base, width, height, length, yaw, color, **kw):
        frame = CF.new(*base) * CF.angles(0, math.radians(yaw), 0)
        size = (length, height, width / 2)
        self.part(name, frame * CF.new(0, height / 2, -width / 4), size, color, shape="Wedge", **kw)
        self.part(name, frame * CF.new(0, height / 2, width / 4) * CF.angles(0, math.pi, 0), size, color, shape="Wedge", **kw)

    def ring(self, name, center_y, ra, rb, thickness, depth, segments, color, **kw):
        for i in range(int(segments)):
            t0 = i / segments * math.pi * 2
            t1 = (i + 1) / segments * math.pi * 2
            x0, y0 = math.cos(t0) * ra, math.sin(t0) * rb
            x1, y1 = math.cos(t1) * ra, math.sin(t1) * rb
            length = math.hypot(x1 - x0, y1 - y0) + thickness * 0.5
            roll = math.atan2(y1 - y0, x1 - x0)
            cf = CF.new((x0 + x1) / 2, center_y + (y0 + y1) / 2, 0) * CF.angles(0, 0, roll)
            self.part(name, cf, (length, thickness, depth), color, **kw)

    def marker(self, name, local_cf: CF):
        """Unsichtbarer Marker: zählt wie in Luau als Teil, wird nicht gezeichnet."""
        cf = self.origin * local_cf
        self.scene.marks[name] = cf.p
        self._count()
        return cf.p

    def sign(self, name, local_cf: CF, size, background, lines, text_color, pps=24) -> Part:
        """Blocks.sign: Schild mit SurfaceGui auf der Vorderseite (lokal -Z)."""
        out = []
        for ln in lines:
            out.append({"text": ln["text"], "color": ln.get("color") or text_color, "weight": ln.get("weight", 1),
                        "font": ln.get("font", "FredokaOne")})
        return self.part(name, local_cf, size, background, shadow=False, sign={"kind": "sign", "lines": out, "pps": pps})


def rects_world(scene, x0, x1, z0, z1):
    o = scene.origin
    return x0 + o[0], x1 + o[0], z0 + o[2], z1 + o[2]


# ---------------------------------------------------------------------------
# Contracts (nur was man sieht: Zonen-Name, Spawn, Tafel, Portal-Kern)
# ---------------------------------------------------------------------------

def frame_of(d: dict) -> CF:
    return CF.new(d["pos"][0], d.get("floorY", 0), d["pos"][1]) * CF.angles(0, math.radians(d["face"]), 0)


def zone_for(scene: Scene, ctx: Ctx, d: dict) -> Ctx:
    """Contracts.zone: Rückgabe = Bau-Kontext im Stations-Rahmen. Zonen-Daten landen in scene.zones."""
    cfg = scene.cfg
    info = cfg["text"]["zones"][d["zone"]]
    color = cfg["stationColors"].get(d["zone"], cfg["blockout"]["accent"])
    frame = ctx.origin * frame_of(d)
    scene.zones[d["zone"]] = {"zone": d["zone"], "kind": d["kind"], "id": d["id"], "displayName": info["name"],
                              "action": info["action"], "color": color, "region": ctx.region, "frame": frame}
    return ctx.sub(frame_of(d))


def finish_zone(scene: Scene, zone_name: str, ctx: Ctx, anchor_local, label_local, subtitle=None):
    cfg = scene.cfg
    z = scene.zones[zone_name]
    z["anchor"] = ctx.marker("PromptAnchor_" + zone_name, CF.new(*anchor_local))
    pos = ctx.marker("Label_" + zone_name, CF.new(*label_local))
    z["label"] = pos
    lb = cfg["labels"]
    scene.labels.append(Label(pos=pos, title=z["displayName"], subtitle=subtitle, color=z["color"],
                              max_distance=lb["maxDistance"], size_px=tuple(lb["size"]), group=ctx.region,
                              extra={"zone": zone_name}))
    return z["anchor"]


def spawn(scene: Scene, ctx: Ctx, local_cf: CF, size, color):
    home = scene.age_index == 1
    name = scene.cfg["spawn"]["name"] if home else scene.cfg["spawn"]["agePrefix"] + scene.age["id"]
    p = ctx.part(name, local_cf, size, color, shadow=False)
    scene.marks["Spawn"] = p.cf.p
    scene.marks["SpawnLook"] = p.cf.look
    scene.marks["SpawnName"] = name
    return p


def board(scene: Scene, ctx: Ctx, board_id: str, board_def: dict | None, local_cf: CF, size):
    cfg = scene.cfg
    bo = cfg["blockout"]
    sign = {"kind": "board", "pps": cfg["boards"]["pixelsPerStud"], "rows": cfg["boards"]["rows"],
            "title": (board_def or {}).get("displayName", board_id), "unit": (board_def or {}).get("unitLabel", ""),
            "status": cfg["text"]["boardsLoading"], "note": cfg["text"]["boardsNote"], "accent": bo["accent"],
            "background": bo["sign"]}
    return ctx.part("Board_" + board_id, local_cf, size, bo["sign"], shadow=False, sign=sign)


def portal_core(scene: Scene, ctx: Ctx, color, spec: dict):
    neon = {"material": NEON, "transparency": 0.35, "shadow": False}
    cy = spec["centerY"]
    if spec["shape"] == "disk":
        plane = ctx.part("Plane", CF.new(0, cy, 0) * CF.angles(0, math.pi / 2, 0), (0.6, spec["width"], spec["width"]),
                         color, shape="Cylinder", **neon)
        rx, ry = spec["width"] * 0.28, spec["width"] * 0.28
    else:
        plane = ctx.part("Plane", CF.new(0, cy, 0), (spec["width"], spec["height"], 0.5), color, **neon)
        rx, ry = spec["width"] * 0.28, spec["height"] * 0.28
    size = spec["swirlSize"]
    orb = lerp((255, 255, 255), color, 0.25)
    n = int(spec["swirlCount"])
    for i in range(1, n + 1):
        # Im Spiel kreisen die Kugeln um ihre Lage (LobbyController). Für das Standbild nach SwirlPhase verteilt.
        phase = (i - 1) * (math.pi * 2 / n)
        ctx.part("Swirl" + str(i), CF.new(math.cos(phase) * rx, cy + math.sin(phase) * ry, -0.8), (size, size, size), orb,
                 material=NEON, shadow=False)
    return plane


# ---------------------------------------------------------------------------
# Regions/Backdrop
# ---------------------------------------------------------------------------

def build_backdrop(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    bd = cfg["backdrop"]
    a = cfg["arena"]
    L = scene.layout
    th = scene.theme
    top = bd["groundY"]
    bottom = top - bd["groundThickness"]
    ge = bd["groundExtent"]
    inner = L["arena"]["inner"]
    wt = a["wallThickness"]
    hole = {"xMin": inner["xMin"] - wt, "xMax": inner["xMax"] + wt, "zMin": L["glass"]["z"], "zMax": inner["zMax"] + wt}
    color = th["ground"]
    ctx.rect("GroundN", ge[0], ge[1], ge[2], hole["zMin"], bottom, top, color, shadow=False)
    ctx.rect("GroundS", ge[0], ge[1], hole["zMax"], ge[3], bottom, top, color, shadow=False)
    ctx.rect("GroundW", ge[0], hole["xMin"], hole["zMin"], hole["zMax"], bottom, top, color, shadow=False)
    ctx.rect("GroundE", hole["xMax"], ge[1], hole["zMin"], hole["zMax"], bottom, top, color, shadow=False)
    for e in L["arena"]["edges"]:
        if e["name"] not in ("East", "West", "South"):
            leg_x = abs(e["b"]["x"] - e["a"]["x"])
            leg_z = abs(e["b"]["z"] - e["a"]["z"])
            width = leg_x * leg_z / e["length"] + wt * 1.5 + 4
            ctx.along("GroundFill", e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], wt + width / 2, width, bottom, top,
                      color, extra=2 * wt, shadow=False)
    # Wald
    y = bd["groundY"]
    for f in L["forest"]:
        ctx.box("Forest", (f["x"], y + f["height"] / 2, f["z"]), (f["size"], f["height"], f["size"]), th["forest"])
    # Berge
    mc = bd["mountains"]
    s = mc["snowShare"]
    k = mc["crossShare"]
    for m in L["mountains"]:
        base = (m["x"], y, m["z"])
        w, h = m["width"], m["height"]
        ctx.gable("Mountain", base, w, h, w, m["yaw"], th["rock"])
        ctx.gable("Mountain", base, w * k, h * 0.92, w * k, m["yaw"] + 90, th["rock"])
        ctx.gable("Snow", (m["x"], y + h * (1 - s) + 0.6, m["z"]), w * s, h * s, w * 0.98, m["yaw"], th["snow"], shadow=False)
        h2 = h * 0.92
        ctx.gable("Snow", (m["x"], y + h2 * (1 - s) + 0.6, m["z"]), w * k * s, h2 * s, w * k * 0.98, m["yaw"] + 90, th["snow"],
                  shadow=False)


# ---------------------------------------------------------------------------
# Regions/Lobby
# ---------------------------------------------------------------------------

def lobby_ground(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    L = scene.layout["lobby"]
    th = scene.theme
    thick = cfg["lobby"]["floorThickness"]
    p = L["plaza"]
    ch = cfg["lobby"]["plaza"]["frontChamfer"]
    color = th["plaza"]
    ctx.rect("PlazaFloor", p["xMin"], p["xMax"], p["zMin"], p["zMax"] - ch, -thick, 0, color, shadow=False)
    ctx.rect("PlazaFront", p["xMin"] + ch, p["xMax"] - ch, p["zMax"] - ch, p["zMax"], -thick, 0, color, shadow=False)
    alt = ch / math.sqrt(2)
    for side in (-1, 1):
        ax, az = side * p["xMax"], p["zMax"] - ch
        bx, bz = side * (p["xMax"] - ch), p["zMax"]
        if side < 0:
            ax, az, bx, bz = bx, bz, ax, az
        ctx.along("PlazaCorner", ax, az, bx, bz, -alt / 2, alt, -thick, 0, color, shadow=False)
    nk = L["nook"]
    ctx.rect("NookFloor", nk["xMin"], nk["xMax"], nk["zMin"], nk["zMax"], -thick, 0, color, shadow=False)
    pf = cfg["lobby"]["portalField"]
    portal = scene.layout["stations"]["AgePortal"]
    n = max(1, int(math.floor(pf["size"] / pf["tile"] + 0.5)))
    x0, z0 = portal["pos"][0] - pf["size"] / 2, portal["pos"][1] - pf["size"] / 2
    for i in range(n):
        for j in range(n):
            c = th["plazaAlt"] if (i + j) % 2 == 0 else color
            ctx.rect("FieldTile", x0 + i * pf["tile"], x0 + (i + 1) * pf["tile"], z0 + j * pf["tile"], z0 + (j + 1) * pf["tile"],
                     0, 0.15, c, shadow=False)


def wall_edges(scene: Scene):
    L = scene.layout["lobby"]
    cl = scene.cfg["lobby"]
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


def lobby_walls(scene: Scene, ctx: Ctx):
    cl = scene.cfg["lobby"]
    w = cl["wall"]
    b = cl["boundary"]
    for e in wall_edges(scene):
        ctx.along("Wall", e[0], e[1], e[2], e[3], w["thickness"] / 2, w["thickness"], 0, w["height"], scene.theme["stone"],
                  extra=w["thickness"])
        ctx.along("Boundary", e[0], e[1], e[2], e[3], w["thickness"] / 2, w["thickness"], w["height"], b["height"],
                  scene.theme["stone"], extra=w["thickness"], transparency=1.0, shadow=False)


def lobby_tribune(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    tr = cfg["lobby"]["tribune"]
    T = scene.layout["lobby"]["tribune"]
    th = scene.theme
    stone = th["stone"]
    shop = cfg["stationColors"]["Shop"]
    front, back = T["zMax"], T["zMin"]
    hw = tr["width"] / 2
    sw = tr["stairWidth"] / 2
    for k in range(1, tr["rows"] + 1):
        z1 = front - (k - 1) * tr["rowDepth"]
        top = k * tr["rowRise"]
        color = th["wood"] if k % 2 == 0 else shop
        ctx.rect("RowW%d" % k, -hw, -sw, back, z1, 0, top, color)
        ctx.rect("RowE%d" % k, sw, hw, back, z1, 0, top, color)
    depth = tr["rows"] * tr["rowDepth"]
    steps = max(1, int(math.floor(depth / tr["stairStepDepth"] + 0.5)))
    rise = (tr["rows"] * tr["rowRise"]) / steps
    for k in range(1, steps + 1):
        ctx.rect("Stair%d" % k, -sw, sw, back, front - (k - 1) * tr["stairStepDepth"], 0, k * rise, stone, shadow=False)
    roof_y = tr["roofHeight"]
    for side in (-1, 1):
        x0 = -hw - tr["sideWall"] if side < 0 else hw
        ctx.rect("SideWall", x0, x0 + tr["sideWall"], back, front, 0, roof_y, stone)
        ctx.rect("RoofPost", side * hw - 1, side * hw + 1, front - tr["roofOverhang"] - 2, front - tr["roofOverhang"], 0, roof_y, stone)
    ctx.rect("BackWall", -hw - tr["sideWall"], hw + tr["sideWall"], back - tr["sideWall"], back, 0, roof_y, stone)
    ctx.rect("Roof", -hw - tr["sideWall"] - 2, hw + tr["sideWall"] + 2, back - tr["sideWall"], front - tr["roofOverhang"], roof_y,
             roof_y + tr["roofThickness"], shop, roof=True)


def lobby_glass(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    g = cfg["glass"]
    G = scene.layout["glass"]
    bo = cfg["blockout"]
    z0, z1 = G["z"], G["z"] + G["thickness"]
    ctx.rect("GlassPane", G["xMin"], G["xMax"], z0, z1, 0, G["top"], bo["glass"], transparency=g["transparency"], shadow=False,
             material="Glass")
    count = max(1, int(math.floor((G["xMax"] - G["xMin"]) / g["postSpacing"] + 0.5)))
    step = (G["xMax"] - G["xMin"]) / count
    for i in range(count + 1):
        x = G["xMin"] + i * step
        ctx.rect("GlassPost", x - g["post"] / 2, x + g["post"] / 2, z0 - 0.3, z1 + 0.3, 0, G["top"], bo["frame"])
    ctx.rect("GlassRail", G["xMin"], G["xMax"], z0 - 0.3, z1 + 0.3, G["top"] - g["rail"], G["top"], bo["frame"])
    for side in (-1, 1):
        x = side * (G["xMax"] + 4)
        ctx.rect("LampPost", x - 0.75, x + 0.75, z0 - 3.75, z0 - 2.25, 0, g["lampHeight"], bo["frame"])
        ctx.rect("LampHead", x - g["lampHead"] / 2, x + g["lampHead"] / 2, z0 - 3 - g["lampHead"] / 2, z0 - 3 + g["lampHead"] / 2,
                 g["lampHeight"], g["lampHeight"] + 2, bo["lamp"], material=NEON, shadow=False)


def lobby_benches(scene: Scene, ctx: Ctx):
    b = scene.cfg["lobby"]["benches"]
    for z in b["rows"]:
        for side in (-1, 1):
            for j in range(1, b["perSide"] + 1):
                x0 = b["aisleHalf"] + (j - 1) * (b["length"] + b["gap"])
                ctx.box("Bench", (side * (x0 + b["length"] / 2), b["height"] / 2, z), (b["length"], b["height"], b["depth"]),
                        scene.theme["wood"])


def to_local(d, x, y, z):
    return frame_of(d).inverse().point((x, y, z))


def st_egg_shop(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    e = cfg["eggs"]
    zone_for(scene, ctx, d)
    half = math.ceil(len(e["list"]) / 2)
    ped, egg = e["pedestal"], e["egg"]
    for i, entry in enumerate(e["list"], start=1):
        side = -1 if i <= half else 1
        j = half - i + 1 if i <= half else i - half
        x = side * (e["firstX"] + (j - 1) * e["spacing"])
        z = e["z"] + (j - 1) * e["arc"]
        ctx.box("Pedestal", (x, ped[1] / 2, z), ped, scene.theme["stone"])
        ctx.box("Egg_" + entry["pack"], (x, ped[1] + egg[1] / 2, z), egg, entry["color"], pack=entry["pack"])
        ctx.marker("EggPrompt_" + entry["pack"], CF.new(x, 3, z + ped[2] / 2 + 2))
    c = ctx.sub(frame_of(d))
    tr = cfg["lobby"]["tribune"]
    finish_zone(scene, d["zone"], c, to_local(d, 0, 3, e["z"] + 6),
                to_local(d, 0, tr["roofHeight"] + tr["roofThickness"] + cfg["labels"]["above"], d["pos"][1] - 16))


def st_boards(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    b = cfg["boards"]
    bo = cfg["blockout"]
    color = cfg["stationColors"]["Leaderboards"]
    c = zone_for(scene, ctx, d)
    defs = scene.data.get("boards") or []
    by_id = {x["id"]: x for x in defs}
    order = [x["id"] for x in defs]
    bw, bh = b["size"]
    first = 0
    screen_h = 2 * bh + 3 * b["gapY"]
    n_screens = len(b["perScreen"])
    for s, count in enumerate(b["perScreen"], start=1):
        ids = order[first:first + count]
        first += count
        sx = (s - (n_screens + 1) / 2) * (b["screenWidth"] + b["screenGap"])
        top = b["bottom"] + screen_h
        c.box("Screen", (sx, b["bottom"] + screen_h / 2, 0), (b["screenWidth"], screen_h, 1), bo["sign"])
        c.box("ScreenGlow", (sx, b["bottom"] + screen_h / 2, 0.3), (b["screenWidth"] + 1.2, screen_h + 1.2, 0.6), color,
              material=NEON, shadow=False)
        for lx in (-1, 1):
            c.box("Leg", (sx + lx * (b["screenWidth"] / 2 - 3), b["bottom"] / 2, 0.3), (1.5, b["bottom"], 1.5), bo["frame"])
        cols = math.ceil(len(ids) / 2)
        for j, board_id in enumerate(ids, start=1):
            r = (j - 1) // cols
            cc = (j - 1) % cols
            in_row = min(cols, len(ids) - r * cols)
            x = sx + (cc - (in_row - 1) / 2) * (bw + b["gapX"])
            y = top - b["gapY"] - bh / 2 - r * (bh + b["gapY"])
            board(scene, c, board_id, by_id.get(board_id), CF.new(x, y, -0.7), (bw, bh, 0.4))
    finish_zone(scene, d["zone"], c, (0, 3, -6), (0, d["height"] + cfg["labels"]["above"], 0))


def st_age_portal(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    r = cfg["ring"]
    bo = cfg["blockout"]
    color = cfg["stationColors"]["AgePortal"]
    ages = cfg["ages"]
    nxt = ages[scene.age_index] if scene.age_index < len(ages) else None
    c = zone_for(scene, ctx, d)
    scene.zones[d["zone"]]["targetAge"] = nxt["id"] if nxt else ""
    base = r["base"]
    c.box("Base", (0, base[1] / 2, 0), base, scene.theme["stone"])
    center_y = base[1] + r["outerRadius"]
    mid = r["outerRadius"] - r["thickness"] / 2
    c.ring("Ring", center_y, mid, mid, r["thickness"], r["depth"], r["segments"], color)
    portal_core(scene, c, color, {"shape": "disk", "width": r["planeDiameter"], "height": r["planeDiameter"], "centerY": center_y,
                                  "swirlCount": r["swirlCount"], "swirlSize": r["swirlSize"]})
    c.part("LockBarrier", CF.new(0, center_y, 0) * CF.angles(0, math.pi / 2, 0),
           (r["depth"] - 1, r["planeDiameter"] + 2, r["planeDiameter"] + 2), bo["locked"], shape="Cylinder", material=NEON,
           transparency=r["barrier"]["transparency"], shadow=False, lock=True)
    c.sign("LockSign", CF.new(0, base[1] / 2, -base[2] / 2 - 0.25), (base[0] - 8, base[1] - 0.6, 0.4), bo["sign"],
           [{"text": cfg["text"]["lockedSign"], "color": bo["locked"], "font": "LuckiestGuy"}], bo["signText"])
    sub = mapcfg.fill(cfg["text"]["agePortalNext"], {"age": nxt["name"]}) if nxt else cfg["text"]["agePortalLast"]
    finish_zone(scene, d["zone"], c, (0, 3, -(base[2] / 2 + 3)), (0, d["height"] + cfg["labels"]["above"], 0), subtitle=sub)


def st_park_portal(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    pr = cfg["parkRing"]
    color = cfg["stationColors"]["Park"]
    c = zone_for(scene, ctx, d)
    c.box("Base", (0, pr["base"] / 2, 0), (pr["width"] + 6, pr["base"], pr["depth"] + 2), scene.theme["stone"])
    center_y = pr["base"] + pr["height"] / 2
    c.ring("Ring", center_y, pr["width"] / 2 - pr["thickness"] / 2, pr["height"] / 2 - pr["thickness"] / 2, pr["thickness"],
           pr["depth"], pr["segments"], color)
    portal_core(scene, c, cfg["palette"]["water"], {"shape": "rect", "width": pr["plane"][0], "height": pr["plane"][1],
                                                    "centerY": center_y, "swirlCount": pr["swirlCount"], "swirlSize": pr["swirlSize"]})
    finish_zone(scene, d["zone"], c, (0, 3, -6), (0, d["height"] + cfg["labels"]["above"], 0))


def st_battle(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    color = cfg["stationColors"]["Battle"]
    c = zone_for(scene, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("Console", (0, h / 2, 0), (w, h, dd), color)
    c.box("Strip", (0, h - 1, -dd / 2 - 0.2), (w - 2, 1, 0.4), cfg["blockout"]["lamp"], material=NEON, shadow=False)
    finish_zone(scene, d["zone"], c, (0, 3, -(dd / 2 + 3)), (0, h + cfg["labels"]["above"] + 4, 0))


def st_stand(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    color = cfg["stationColors"][d["zone"]]
    c = zone_for(scene, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("Base", (0, 0.5, 0), (w, 1, dd), scene.theme["stone"], shadow=False)
    c.box("Back", (0, h / 2, dd / 2 - 2), (w, h, 4), color)
    c.box("Counter", (0, 2, -dd / 2 + 2.5), (w - 4, 4, 3), color)
    c.box("Accent", (0, 3, -dd / 2 + 0.85), (w - 4, 1.2, 0.3), cfg["blockout"]["accent"], material=NEON, shadow=False)
    c.box("Roof", (0, h + 0.5, 0), (w + 2, 1, dd + 2), scene.theme["stone"])
    finish_zone(scene, d["zone"], c, (0, 3, -(dd / 2 + 3)), (0, h + cfg["labels"]["above"], 0))


def st_vip(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    v = cfg["vip"]
    color = cfg["stationColors"]["VipLounge"]
    c = zone_for(scene, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("Floor", (0, 0.3, 0), (w, 0.6, dd), scene.theme["plaza"], shadow=False)
    c.box("WallFront", (0, h / 2, -dd / 2 + 0.75), (w, h, 1.5), color)
    c.box("WallBack", (0, h / 2, dd / 2 - 0.75), (w, h, 1.5), color)
    for side in (-1, 1):
        c.box("WallSide", (side * (w / 2 - 0.75), h / 2, 0), (1.5, h, dd - 3), color)
    c.box("Ceiling", (0, h - 0.5, 0), (w, 1, dd), color)
    dw, dh = v["doorSize"]
    c.box("Door", (0, dh / 2, -dd / 2 - 0.3), (dw, dh, 0.6), cfg["blockout"]["accent"], material=NEON, shadow=False)
    c.marker("VipOutside", CF.new(0, 3.5, -dd / 2 - v["outsideDistance"]))
    c.marker("VipInside", CF.new(0, 0.6 + 3.5, 1))
    c.marker("VipExitAnchor", CF.new(0, 2.2, -dd / 2 + 2.5))
    finish_zone(scene, d["zone"], c, (0, 3, -dd / 2 - 3), (0, h - 2, -dd / 2 - 1.5))


BUILDERS = {"Shop": st_egg_shop, "Leaderboards": st_boards, "AgePortal": st_age_portal, "Park": st_park_portal,
            "Battle": st_battle, "Trade": st_stand, "Vip": st_vip}


def lobby_stations(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    sp = cfg["spawn"]
    size = tuple(sp["size"])
    spawn(scene, ctx, CF.new(sp["pos"][0], size[1] / 2, sp["pos"][1]) * CF.angles(0, math.radians(sp["face"]), 0), size,
          cfg["blockout"]["spawn"])
    for d in cfg["stations"]:
        if d["region"] == "Lobby":
            BUILDERS[d["kind"]](scene, ctx, d)


def build_lobby(scene: Scene, ctx: Ctx):
    lobby_ground(scene, ctx)
    lobby_walls(scene, ctx)
    lobby_tribune(scene, ctx)
    lobby_glass(scene, ctx)
    lobby_benches(scene, ctx)
    lobby_stations(scene, ctx)


# ---------------------------------------------------------------------------
# Regions/Fuser
# ---------------------------------------------------------------------------

def build_fuser(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    bo = cfg["blockout"]
    d = next(s for s in cfg["stations"] if s["region"] == "Fuser")
    color = cfg["stationColors"][d["zone"]]
    c = zone_for(scene, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    podium = 5
    k = w / 56
    up = CF.angles(0, 0, math.pi / 2)
    stone = scene.theme["stone"]
    c.box("Podium", (0, podium / 2, 0), (w, podium, dd), stone)
    c.part("Stairs", CF.new(0, podium / 2, -dd / 2 - 4), (16 * k, podium, 8), stone, shape="Wedge", shadow=False)
    tube_h = h - podium - 6
    c.box("CoreBase", (0, podium + 1.5, 4 * k), (20 * k, 3, 20 * k), bo["frame"])
    c.part("Glass", CF.new(0, podium + 3 + tube_h / 2, 4 * k) * up, (tube_h, 16 * k, 16 * k), bo["glass"], shape="Cylinder",
           transparency=0.45, material="Glass")
    c.part("Energy", CF.new(0, podium + 3 + tube_h / 2, 4 * k) * up, (tube_h - 2, 6 * k, 6 * k), color, shape="Cylinder",
           material=NEON, shadow=False)
    c.box("CoreCap", (0, h - 1.5, 4 * k), (20 * k, 3, 20 * k), bo["frame"])
    for side in (-1, 1):
        c.part("Tank", CF.new(side * 19 * k, podium + 8 * k, 8 * k) * up, (16 * k, 9 * k, 9 * k), color, shape="Cylinder",
               transparency=0.2)
        c.box("Pipe", (side * 13 * k, podium + 17 * k, 8 * k), (12 * k, 2, 2), color, material=NEON, shadow=False)
        c.box("Console", (side * 11 * k, podium + 2, -14 * k), (7, 4, 3), bo["frame"])
        c.box("ConsoleScreen", (side * 11 * k, podium + 3, -14 * k - 1.6), (5, 2, 0.3), color, material=NEON, shadow=False)
    finish_zone(scene, d["zone"], c, (0, 3, -(dd / 2 + 10)), (0, h + cfg["labels"]["above"], 0))


# ---------------------------------------------------------------------------
# Regions/Arena
# ---------------------------------------------------------------------------

def build_arena(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    a = cfg["arena"]
    A = scene.layout["arena"]
    G = scene.layout["glass"]
    th = scene.theme
    inner = A["inner"]
    y = A["floorY"]
    # Boden
    ctx.rect("Sand", inner["xMin"], inner["xMax"], inner["zMin"], inner["zMax"], y - a["floorThickness"], y, th["sand"], shadow=False)
    ctx.rect("GlassBase", G["xMin"], G["xMax"], G["z"], inner["zMin"], y - a["floorThickness"], 0, th["concrete"])
    c = A["center"]
    mc = a["midCircle"]
    line = cfg["blockout"]["line"]
    for i in range(int(mc["segments"])):
        t0 = i / mc["segments"] * math.pi * 2
        t1 = (i + 1) / mc["segments"] * math.pi * 2
        ctx.along("MidCircle", c["x"] + math.cos(t0) * mc["radius"], c["z"] + math.sin(t0) * mc["radius"],
                  c["x"] + math.cos(t1) * mc["radius"], c["z"] + math.sin(t1) * mc["radius"], 0, mc["width"], y, y + 0.15, line,
                  extra=mc["width"] * 0.5, shadow=False)
    ctx.box("MidPoint", (c["x"], y + 0.075, c["z"]), (4, 0.15, 4), line, shadow=False)
    dark = lerp(th["sand"], (0, 0, 0), 0.22)
    for k in a["craters"]:
        ctx.part("Crater", CF.new(c["x"] + k[0], y + 0.1, c["z"] + k[1]) * CF.angles(0, 0, math.pi / 2), (0.2, k[2], k[2]), dark,
                 shape="Cylinder", shadow=False)
    # Mauern und Zaun
    wt = a["wallThickness"]
    bottom = A["floorY"] - a["floorThickness"]
    for e in A["edges"]:
        ctx.along("Wall_" + e["name"], e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], wt / 2, wt, bottom, A["wallTop"],
                  th["concrete"], extra=wt * 0.9)
        ctx.along("Fence_" + e["name"], e["a"]["x"], e["a"]["z"], e["b"]["x"], e["b"]["z"], 0.3, 0.6, A["wallTop"],
                  A["wallTop"] + a["fenceHeight"], cfg["blockout"]["frame"], transparency=0.3, shadow=False)
    # Tribünen
    st = a["stands"]
    ground = cfg["backdrop"]["groundY"]
    z0 = inner["zMin"] + a["northChamferZ"]
    z1 = inner["zMax"] - a["southChamfer"]
    depth = st["rows"] * st["rowDepth"]
    for k in range(1, st["rows"] + 1):
        top = A["wallTop"] + k * st["rowRise"]
        x0 = inner["xMax"] + wt + (k - 1) * st["rowDepth"]
        x1 = inner["xMax"] + wt + depth
        ctx.rect("StandE%d" % k, x0, x1, z0, z1, ground, top, th["wood"])
        ctx.rect("StandW%d" % k, -x1, -x0, z0, z1, ground, top, th["wood"])
    sx = inner["xMax"] - a["southChamfer"]
    s_depth = st["southRows"] * st["rowDepth"]
    for k in range(1, st["southRows"] + 1):
        top = A["wallTop"] + k * st["rowRise"]
        ctx.rect("StandS%d" % k, -sx, sx, inner["zMax"] + wt + (k - 1) * st["rowDepth"], inner["zMax"] + wt + s_depth, ground, top,
                 th["wood"])
    # Masten
    m = a["masts"]
    for e in A["edges"]:
        if e["name"] in ("NorthEast", "SouthEast", "SouthWest", "NorthWest"):
            out = wt + m["offset"]
            px = (e["a"]["x"] + e["b"]["x"]) / 2 + e["dz"] * out
            pz = (e["a"]["z"] + e["b"]["z"]) / 2 - e["dx"] * out
            ctx.rect("Mast", px - m["size"] / 2, px + m["size"] / 2, pz - m["size"] / 2, pz + m["size"] / 2, ground, m["height"],
                     cfg["blockout"]["frame"])
            vx, vz = c["x"] - px, c["z"] - pz
            yaw = math.degrees(math.atan2(-vx, -vz))
            ctx.box("MastHead", (px, m["height"] - m["head"][1] / 2, pz), m["head"], cfg["blockout"]["lamp"], yaw=yaw, material=NEON,
                    shadow=False)
    # Marker
    half = a["fighterSpacing"] / 2
    ctx.marker("ArenaCenter", CF.new(c["x"], c["y"] + 3, c["z"]))
    ctx.marker("FighterA", CF.new(c["x"] - half, c["y"] + 3, c["z"]))
    ctx.marker("FighterB", CF.new(c["x"] + half, c["y"] + 3, c["z"]))


# ---------------------------------------------------------------------------
# Ein Zeitalter (Reihenfolge = Map.regionOrder)
# ---------------------------------------------------------------------------

REGIONS = {"Backdrop": build_backdrop, "Lobby": build_lobby, "Fuser": build_fuser, "Arena": build_arena}


def build(data: dict | None = None, age_id: str | None = None, origin=(0.0, 0.0, 0.0)) -> Scene:
    data = data or mapcfg.load_all()
    age_id = age_id or data["map"]["ages"][0]["id"]
    scene = Scene(data, age_id, origin)
    base = CF.new(*scene.origin)
    for name in scene.cfg["regionOrder"]:
        REGIONS[name](scene, Ctx(scene, base, name))
    return scene


if __name__ == "__main__":
    d = mapcfg.load_all()
    for age in d["map"]["ages"]:
        sc = build(d, age["id"])
        budgets = sc.cfg["budgets"]
        row = ", ".join(f"{r} {sc.count.get(r, 0)}/{budgets.get(r)}" for r in sc.cfg["regionOrder"])
        print(f"{age['id']:8s} {row} | Zonen {len(sc.zones)}, Namen {len(sc.labels)}, Teile {len(sc.parts)}")
