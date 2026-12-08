"""scene.py - Python-Port der Map-Bauer (MapService: Blocks, Contracts, Level, Regions/*) als geom.Part-Listen.

Gleiche Masse und Reihenfolge wie die Luau-Bauer, aber ohne Roblox: Marker, Prompts und Lichter werden nicht
gezeichnet, ihre Lage steht in `Scene.marks` und `Scene.zones` (für die Beschriftung). Die Karte steht im
Map-Rahmen (Ursprung = Mitte Lobby-Platz, Boden; +X Osten, -Z Norden), also wie live mit Map.origin = 0.

Bei Änderungen an src/server/Services/MapService/** hier nachziehen.
"""
from __future__ import annotations

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import mapcfg  # noqa: E402
from geom import CF, Label, Part  # noqa: E402
from layout import get_layout  # noqa: E402

NEON = "Neon"


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


class Scene:
    """Ergebnis eines Baus: Teile, schwebende Namen, Marker und Zonen (je Region)."""

    def __init__(self, data: dict):
        self.data = data
        self.cfg = data["map"]
        self.worlds = data["worlds"]
        self.layout = get_layout(self.cfg, self.worlds)
        self.parts: list[Part] = []
        self.labels: list[Label] = []
        self.marks: dict = {}
        self.zones: dict = {}
        self.count: dict = {}

    def region_parts(self, name):
        return [p for p in self.parts if p.group == name]


class Ctx:
    """Port von Blocks.Ctx: Ursprung (CFrame) und Region (für Zählung und Filter)."""

    def __init__(self, scene: Scene, origin: CF, region: str):
        self.scene = scene
        self.origin = origin
        self.region = region

    # -- Rahmen
    def sub(self, local_cf: CF | None = None) -> "Ctx":
        return Ctx(self.scene, self.origin * local_cf if local_cf is not None else self.origin, self.region)

    def at(self, x, y, z, face=0.0) -> "Ctx":
        return self.sub(CF.new(x, y, z) * CF.angles(0, math.radians(face), 0))

    def world(self, local):
        return self.origin.point(local)

    # -- Teile
    def part(self, name, local_cf: CF, size, color, material=None, transparency=0.0, shadow=True, wedge=False,
             sign=None, **extra) -> Part:
        p = Part(name=name, cf=self.origin * local_cf, size=tuple(float(s) for s in size), color=tuple(color),
                 material=material or self.scene.cfg["blockout"].get("material", "SmoothPlastic"),
                 transparency=transparency, shape="Wedge" if wedge else "Block", shadow=shadow, group=self.region,
                 sign=sign, extra=dict(extra))
        self.scene.parts.append(p)
        self.scene.count[self.region] = self.scene.count.get(self.region, 0) + 1
        return p

    def box(self, name, center, size, color, yaw=0.0, **kw) -> Part:
        cf = CF.new(*center) * CF.angles(0, math.radians(yaw), 0)
        return self.part(name, cf, size, color, **kw)

    def rect(self, name, x0, x1, z0, z1, y0, y1, color, **kw) -> Part | None:
        sx, sy, sz = x1 - x0, y1 - y0, z1 - z0
        if sx <= 0.01 or sy <= 0.01 or sz <= 0.01:
            return None
        return self.part(name, CF.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (sx, sy, sz), color, **kw)

    def ramp_north(self, name, x0, x1, z0, z1, y_low, y_high, color, **kw) -> Part | None:
        sx, sy, sz = x1 - x0, y_high - y_low, z1 - z0
        if sx <= 0.01 or sy <= 0.01 or sz <= 0.01:
            return None
        cf = CF.new((x0 + x1) / 2, (y_low + y_high) / 2, (z0 + z1) / 2) * CF.angles(0, math.pi, 0)
        return self.part(name, cf, (sx, sy, sz), color, wedge=True, **kw)

    def marker(self, name, local_cf: CF):
        """Unsichtbarer Marker: zählt wie in Luau als Teil, wird nicht gezeichnet."""
        cf = self.origin * local_cf
        self.scene.marks[name] = cf.p
        self.scene.count[self.region] = self.scene.count.get(self.region, 0) + 1
        return cf.p

    def sign(self, name, local_cf: CF, size, background, lines, text_color, pps=24) -> Part:
        """Blocks.sign: Schild mit SurfaceGui auf der Vorderseite (lokal -Z)."""
        out = []
        for ln in lines:
            out.append({"text": ln["text"], "color": ln.get("color") or text_color, "weight": ln.get("weight", 1),
                        "font": ln.get("font", "FredokaOne")})
        return self.part(name, local_cf, size, background, shadow=False, sign={"kind": "sign", "lines": out, "pps": pps})


# ---------------------------------------------------------------------------
# Contracts (nur was man sieht: Zonen-Name, Spawn, Tafel, Portal-Kern)
# ---------------------------------------------------------------------------

def zone(scene: Scene, ctx: Ctx, spec: dict) -> Ctx:
    """Contracts.zone: Rückgabe = Bau-Kontext im Stations-Rahmen. Zonen-Daten landen in scene.zones."""
    scene.zones[spec["zone"]] = {"zone": spec["zone"], "kind": spec["kind"], "displayName": spec["displayName"],
                                 "action": spec["action"], "portalId": spec.get("portalId"), "region": ctx.region,
                                 "frame": spec["frame"]}
    return ctx.sub(spec["frame"])


def finish_zone(scene: Scene, zone_name: str, ctx: Ctx, anchor_local, label_local, subtitle=None):
    cfg = scene.cfg
    z = scene.zones[zone_name]
    z["anchor"] = ctx.marker("PromptAnchor_" + zone_name, CF.new(*anchor_local))
    pos = ctx.marker("Label_" + zone_name, CF.new(*label_local))
    z["label"] = pos
    lb = cfg["labels"]
    scene.labels.append(Label(pos=pos, title=z["displayName"], subtitle=subtitle, color=cfg["blockout"]["accent"],
                              max_distance=lb["maxDistance"], size_px=tuple(lb["size"]), group=ctx.region))
    return z["anchor"]


def spawn(scene: Scene, ctx: Ctx, local_cf: CF, size, color):
    p = ctx.part("LobbySpawn", local_cf, size, color, shadow=False)
    scene.marks["LobbySpawn"] = p.cf.p
    scene.marks["LobbySpawnLook"] = p.cf.look
    return p


def board(scene: Scene, ctx: Ctx, board_id: str, board_def: dict | None, local_cf: CF, size):
    cfg = scene.cfg
    bo = cfg["blockout"]
    sign = {"kind": "board", "pps": cfg["boards"]["pixelsPerStud"], "rows": cfg["boards"]["rows"],
            "title": (board_def or {}).get("displayName", board_id), "unit": (board_def or {}).get("unitLabel", ""),
            "status": cfg["text"]["boardsLoading"], "note": cfg["text"]["boardsNote"], "accent": bo["accent"],
            "background": bo["sign"]}
    return ctx.part("Board_" + board_id, local_cf, size, bo["sign"], shadow=False, sign=sign)


def portal_core(scene: Scene, ctx: Ctx, color):
    p = scene.cfg["portals"]
    pl = p["plane"]
    plane = ctx.part("Plane", CF.new(0, pl["bottom"] + pl["height"] / 2, 0), (pl["width"], pl["height"], 0.5), color,
                     material=NEON, transparency=0.35, shadow=False)
    size = p["swirlSize"] if p["swirlCount"] > 0 else 1
    orb_color = lerp((255, 255, 255), color, 0.25)
    for i in range(1, int(p["swirlCount"]) + 1):
        # Im Spiel kreisen die Kugeln (LobbyController). Für das Standbild nach SwirlPhase auf dem Kreis verteilt.
        phase = (i - 1) * (math.pi * 2 / p["swirlCount"])
        r = pl["width"] * 0.3
        ctx.part("Swirl" + str(i), CF.new(math.cos(phase) * r, p["planeCenterY"] + math.sin(phase) * r * 0.6, -0.6),
                 (size, size, size), orb_color, material=NEON, shadow=False)
    return plane


# ---------------------------------------------------------------------------
# Regions/Lobby
# ---------------------------------------------------------------------------

def frame_of(d: dict) -> CF:
    return CF.new(d["pos"][0], d.get("floorY", 0), d["pos"][1]) * CF.angles(0, math.radians(d["face"]), 0)


def zone_for(scene: Scene, ctx: Ctx, d: dict) -> Ctx:
    info = scene.cfg["text"]["zones"][d["zone"]]
    return zone(scene, ctx, {"zone": d["zone"], "kind": d["kind"], "displayName": info["name"], "action": info["action"],
                             "frame": frame_of(d)})


def lobby_ground(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    L = scene.layout["lobby"]
    thick = cfg["lobby"]["floorThickness"]
    p = L["plaza"]
    ctx.rect("PlazaFloor", p["xMin"], p["xMax"], p["zMin"], p["zMax"], -thick, 0, cfg["blockout"]["floor"], shadow=False)
    for i, band in enumerate(L["funnel"], start=1):
        ctx.rect("FunnelFloor%d" % i, -band["openHalf"], band["openHalf"], band["zMin"], band["zMax"], -thick, 0,
                 cfg["blockout"]["floor"], shadow=False)


def lobby_mountains(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    lobby = cfg["lobby"]
    L = scene.layout["lobby"]
    bo = cfg["blockout"]
    thick = lobby["floorThickness"]
    half = lobby["plazaHalf"]
    outer = L["outerHalf"]
    ri = L["ridgeInner"]
    st = lobby["stands"]
    sh = st["halfWidth"]
    for tier in L["tiers"]:
        i, inner, top = tier["index"], tier["inner"], tier["top"]
        ctx.rect("TierW%d" % i, -ri, -inner, -half, ri, -thick, top, bo["terrace"])
        ctx.rect("TierE%d" % i, inner, ri, -half, ri, -thick, top, bo["terrace"])
        if i >= st["fromTier"]:
            ctx.rect("TierS%dW" % i, -ri, -sh, inner, ri, -thick, top, bo["terrace"])
            ctx.rect("TierS%dE" % i, sh, ri, inner, ri, -thick, top, bo["terrace"])
        else:
            ctx.rect("TierS%d" % i, -ri, ri, inner, ri, -thick, top, bo["terrace"])
    tiers = L["tiers"]
    frm = max(1, min(st["fromTier"], len(tiers)))
    base_top = tiers[frm - 2]["top"] if frm > 1 else 0
    z_start = tiers[frm - 1]["inner"]
    rise = lobby["terraces"]["rise"]
    steps = int(math.floor((len(tiers) - frm + 1) * rise / st["stepRise"] + 0.5))
    for k in range(1, steps + 1):
        ctx.rect("StandStep%d" % k, -sh, sh, z_start + (k - 1) * st["stepDepth"], ri, base_top,
                 base_top + k * st["stepRise"], bo["floorAlt"])
    ridge = lobby["ridge"]
    west_len = (outer + half) / len(ridge["west"])
    for j, h in enumerate(ridge["west"], start=1):
        z0 = -half + (j - 1) * west_len
        ctx.rect("RidgeW%d" % j, -outer, -ri, z0, z0 + west_len, -thick, h, bo["cliff"])
    east_len = (outer + half) / len(ridge["east"])
    for j, h in enumerate(ridge["east"], start=1):
        z0 = -half + (j - 1) * east_len
        ctx.rect("RidgeE%d" % j, ri, outer, z0, z0 + east_len, -thick, h, bo["cliff"])
    south_len = 2 * outer / len(ridge["south"])
    for j, h in enumerate(ridge["south"], start=1):
        x0 = -outer + (j - 1) * south_len
        ctx.rect("RidgeS%d" % j, x0, x0 + south_len, ri, outer, -thick, h, bo["cliff"])
    for i, band in enumerate(L["funnel"], start=1):
        ctx.rect("FunnelW%d" % i, -outer, -band["openHalf"], band["zMin"], band["zMax"], -thick, lobby["funnel"]["height"], bo["cliff"])
        ctx.rect("FunnelE%d" % i, band["openHalf"], outer, band["zMin"], band["zMax"], -thick, lobby["funnel"]["height"], bo["cliff"])


def st_gate(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    bo = cfg["blockout"]
    c = zone_for(scene, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    for side in (-1, 1):
        c.box("Pillar", (side * (w / 2 - 3), h / 2, 0), (6, h, dd), bo["terrace"])
    c.box("Lintel", (0, h - 3, 0), (w, 6, dd), bo["cliff"])
    c.box("Opening", (0, (h - 6) / 2, dd / 2 - 0.5), (w - 12, h - 6, 1), bo["opening"])
    c.box("Accent", (0, h - 3, -dd / 2 - 0.3), (w - 4, 2, 0.6), bo["accent"], material=NEON, shadow=False)
    finish_zone(scene, d["zone"], c, (0, 3, -(dd / 2 + 3)), (0, h + cfg["labels"]["above"], 0))


def st_stand(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    bo = cfg["blockout"]
    c = zone_for(scene, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("Base", (0, 0.5, 0), (w, 1, dd), bo["floorAlt"], shadow=False)
    c.box("Back", (0, h / 2, dd / 2 - 2), (w, h, 4), bo["terrace"])
    c.box("Counter", (0, 2, -dd / 2 + 2.5), (w - 4, 4, 3), bo["terrace"])
    c.box("Accent", (0, 3, -dd / 2 + 0.85), (w - 4, 1.2, 0.3), bo["accent"], material=NEON, shadow=False)
    c.box("Roof", (0, h + 0.5, 0), (w + 2, 1, dd + 2), bo["cliff"])
    finish_zone(scene, d["zone"], c, (0, 3, -(dd / 2 + 3)), (0, h + cfg["labels"]["above"], 0))


def st_boards(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    bo = cfg["blockout"]
    b = cfg["boards"]
    c = zone_for(scene, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("BoardWall", (0, h / 2, 0), (w, h, dd), bo["terrace"])
    defs = scene.data.get("boards") or []
    n = len(defs)
    bw, bh = b["size"][0], b["size"][1]
    for i, bd in enumerate(defs, start=1):
        x = (i - (n + 1) / 2) * b["spacing"]
        y = b["bottom"] + bh / 2
        c.box("BoardFrame", (x, y, -dd / 2 - 0.2), (bw + 1.6, bh + 1.6, 0.4), bo["accent"], shadow=False)
        board(scene, c, bd["id"], bd, CF.new(x, y, -dd / 2 - 0.6), (bw, bh, 0.4))
    finish_zone(scene, d["zone"], c, (0, 3, -(dd / 2 + 5)), (0, h + cfg["labels"]["above"], 0))


def st_vip(scene: Scene, ctx: Ctx, d: dict):
    cfg = scene.cfg
    bo = cfg["blockout"]
    v = cfg["vip"]
    c = zone_for(scene, ctx, d)
    frame = frame_of(d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("Floor", (0, 0.3, 0), (w, 0.6, dd), bo["floorAlt"], shadow=False)
    c.box("WallFront", (0, h / 2, -dd / 2 + 0.75), (w, h, 1.5), bo["terrace"])
    c.box("WallBack", (0, h / 2, dd / 2 - 0.75), (w, h, 1.5), bo["terrace"])
    for side in (-1, 1):
        c.box("WallSide", (side * (w / 2 - 0.75), h / 2, 0), (1.5, h, dd - 3), bo["terrace"])
    c.box("Roof", (0, h + 0.5, 0), (w + 2, 1, dd + 2), bo["cliff"])
    c.box("RoofAccent", (0, h + 1.2, -dd / 2 - 0.6), (w, 0.8, 0.8), bo["accent"], material=NEON, shadow=False)
    dx, dz = v["door"]
    dw, dh = v["doorSize"]
    ctx.rect("DoorFrame", dx - dw / 2 - 2, dx + dw / 2 + 2, dz - 1.4, dz, 0, dh + 2, bo["terrace"])
    ctx.rect("Door", dx - dw / 2, dx + dw / 2, dz - 2, dz - 1.4, 0, dh, bo["accent"], material=NEON, shadow=False)
    ctx.marker("VipOutside", CF.new(dx, 3.5, dz - v["outsideDistance"]))
    c.marker("VipInside", CF.new(0, 0.6 + 3.5, 2))
    c.marker("VipExitAnchor", CF.new(0, 2.2, -dd / 2 + 4))
    inv = frame.inverse()
    anchor_local = inv.point((dx, 3, dz - 4))
    label_local = inv.point((dx, dh + cfg["labels"]["above"], dz - 2))
    finish_zone(scene, d["zone"], c, anchor_local, label_local)


STATION_BUILDERS = {"Battle": st_gate, "Park": st_gate, "Shop": st_stand, "Trade": st_stand,
                    "Leaderboards": st_boards, "Vip": st_vip}


def build_lobby(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    lobby_ground(scene, ctx)
    lobby_mountains(scene, ctx)
    sp = cfg["spawn"]
    size = tuple(sp["size"])
    spawn(scene, ctx, CF.new(sp["pos"][0], size[1] / 2, sp["pos"][1]) * CF.angles(0, math.radians(sp["face"]), 0), size,
          cfg["blockout"]["spawn"])
    for d in cfg["stations"]:
        if d["region"] == "Lobby":
            fn = STATION_BUILDERS.get(d["kind"])
            if fn is not None:
                fn(scene, ctx, d)


# ---------------------------------------------------------------------------
# Regions/Fuser, Regions/Corridor
# ---------------------------------------------------------------------------

def build_fuser(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    bo = cfg["blockout"]
    d = next((s for s in cfg["stations"] if s["id"] == "Fuser"), None)
    if d is None:
        return
    c = zone_for(scene, ctx, d)
    w, dd, h = d["size"][0], d["size"][1], d["height"]
    c.box("Base", (0, 0.6, 0), (w, 1.2, dd), bo["floorAlt"], shadow=False)
    c.box("Core", (0, 1.2 + h * 0.35, 2), (w * 0.4, h * 0.7, dd * 0.5), bo["terrace"])
    for side in (-1, 1):
        c.box("Dome", (side * w * 0.32, 1.2 + 6, 0), (12, 12, 12), bo["floorAlt"], transparency=0.35)
        c.box("Tube", (side * 6, 1.2 + (h - 1.2) / 2, dd / 2 - 3), (3, h - 1.2, 3), bo["accent"], material=NEON, shadow=False)
    c.box("Screen", (0, 5, -dd / 2 + 2), (w * 0.4, 6, 1), bo["accent"], material=NEON, shadow=False)
    finish_zone(scene, d["zone"], c, (0, 3, -(dd / 2 + 3)), (0, h + cfg["labels"]["above"], 0))


def build_corridor(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    c = cfg["corridor"]
    bo = cfg["blockout"]
    r = scene.layout["corridor"]["rect"]
    thick = cfg["lobby"]["floorThickness"]
    hw = c["halfWidth"]
    wall_h = c["wallHeight"]
    lobby_outer = scene.layout["lobby"]["outerHalf"]
    ctx.rect("Floor", -hw, hw, r["zMin"], r["zMax"], -thick, 0, bo["floor"], shadow=False)
    ctx.rect("WallW", -c["wallOuterHalf"], -hw, r["zMin"], r["zMax"], -thick, wall_h, bo["cliff"])
    ctx.rect("WallE", hw, c["wallOuterHalf"], r["zMin"], r["zMax"], -thick, wall_h, bo["cliff"])
    if lobby_outer > c["wallOuterHalf"]:
        ctx.rect("FlankW", -lobby_outer, -c["wallOuterHalf"], r["zMin"], r["zMax"], -thick, wall_h, bo["cliff"])
        ctx.rect("FlankE", c["wallOuterHalf"], lobby_outer, r["zMin"], r["zMax"], -thick, wall_h, bo["cliff"])
    a = c["arch"]
    for z in (r["zMax"], r["zMin"]):
        z0, z1 = z - a["thickness"] / 2, z + a["thickness"] / 2
        ctx.rect("ArchPillarW", -hw, -hw + a["pillarWidth"], z0, z1, 0, a["height"], bo["terrace"])
        ctx.rect("ArchPillarE", hw - a["pillarWidth"], hw, z0, z1, 0, a["height"], bo["terrace"])
        ctx.rect("ArchLintel", -hw, hw, z0, z1, a["height"], a["height"] + a["lintel"], bo["terrace"])
    sign_cf = CF.new(0, a["height"] + a["lintel"] / 2, r["zMax"] + a["thickness"] / 2 + 0.3) * CF.angles(0, math.pi, 0)
    ctx.sign("Sign", sign_cf, (2 * hw - 2 * a["pillarWidth"] - 4, a["lintel"] - 2, 0.4), bo["sign"],
             [{"text": cfg["text"]["corridorSign"], "font": "LuckiestGuy"}], bo["signText"])
    spacing = c["torchSpacing"]
    z = r["zMax"] - spacing / 2
    while z > r["zMin"]:
        for side in (-1, 1):
            ctx.box("Torch", (side * (hw - 0.5), 8, z), (1, 4, 1), cfg["palette"]["wood"], shadow=False)
        z -= spacing


# ---------------------------------------------------------------------------
# Level (Trias, Jura, Kreide, Eiszeit)
# ---------------------------------------------------------------------------

def level_portal(scene: Scene, ctx: Ctx, zn: dict):
    cfg = scene.cfg
    bo = cfg["blockout"]
    p = cfg["portals"]
    frame = CF.new(zn["portal"]["x"], zn["floorY"], zn["portal"]["z"]) * CF.angles(0, math.radians(zn["portal"]["face"]), 0)
    c = zone(scene, ctx, {"zone": zn["zoneName"], "kind": "Portal", "displayName": zn["name"],
                          "action": cfg["text"]["portalAction"], "portalId": zn["stageId"], "frame": frame})
    w, dd, h = p["size"][0], p["size"][1], p["height"]
    pw = p["plane"]["width"]
    c.box("Step", (0, 0.5, 0), (w, 1, dd), bo["floorAlt"], shadow=False)
    for side in (-1, 1):
        c.box("Pillar", (side * (pw / 2 + 2), 1 + (h - 6) / 2, 0), (4, h - 6, 4), bo["terrace"])
    c.box("Lintel", (0, h - 2.5, 0), (pw + 12, 5, 5), bo["cliff"])
    c.box("Accent", (0, h - 2.5, -2.8), (pw + 8, 1.2, 0.4), bo["accent"], material=NEON, shadow=False)
    portal_core(scene, c, bo["accent"])
    finish_zone(scene, zn["zoneName"], c, (0, 3, -(dd / 2 + 2)), (0, h + cfg["labels"]["above"], 0), cfg["text"]["portalAction"])


def build_level(scene: Scene, ctx: Ctx, level: dict):
    cfg = scene.cfg
    lv = cfg["levels"]
    bo = cfg["blockout"]
    thick = cfg["lobby"]["floorThickness"]
    fh = lv["floorHalf"]
    outer = fh + lv["sideWallThickness"]
    y = level["floorY"]
    for i, zn in enumerate(level["zones"], start=1):
        r = zn["rect"]
        color = bo["floorAlt"] if i % 2 == 0 else bo["floor"]
        ctx.rect("Floor_" + zn["stageId"], r["xMin"], r["xMax"], r["zMin"], r["zMax"], -thick, y, color, shadow=False)
        if i > 1:
            ctx.rect("Gap_" + zn["stageId"], -fh, fh, r["zMax"], r["zMax"] + lv["zoneGap"], -thick, y, bo["ramp"], shadow=False)
    R = level["rect"]
    ctx.rect("WallW", -outer, -fh, R["zMin"], R["zMax"], -thick, y + level["wallHeight"], bo["cliff"])
    ctx.rect("WallE", fh, outer, R["zMin"], R["zMax"], -thick, y + level["wallHeight"], bo["cliff"])
    if level["index"] == len(scene.layout["levels"]):
        cap = scene.layout["endCap"]
        cr = cap["rect"]
        ctx.rect("EndCap", cr["xMin"], cr["xMax"], cr["zMin"], cr["zMax"], -thick, cap["floorY"] + cap["height"], bo["cliff"])
    for zn in level["zones"]:
        level_portal(scene, ctx, zn)


# ---------------------------------------------------------------------------
# Regions/LuckWalls
# ---------------------------------------------------------------------------

def wall_values(scene: Scene, wall: dict):
    th = scene.data["thresholds"].get(wall["stageId"], 0)
    return {"stage": mapcfg.stage_name(scene.worlds, wall["stageId"]), "luck": mapcfg.format_integer(th)}, th


def build_luckwalls(scene: Scene, ctx: Ctx):
    cfg = scene.cfg
    lv = cfg["levels"]
    bo = cfg["blockout"]
    thick = cfg["lobby"]["floorThickness"]
    fh = lv["floorHalf"]
    outer = fh + lv["sideWallThickness"]
    previous = None
    for level in scene.layout["levels"]:
        b = level["belt"]
        if b and previous:
            lid = level["id"]
            ctx.rect("BeltBase_" + lid, -fh, fh, b["rampZMin"], b["zMax"], -thick, b["fromY"], bo["ramp"], shadow=False)
            ctx.ramp_north("BeltRamp_" + lid, -fh, fh, b["rampZMin"], b["zMax"], b["fromY"], b["toY"], bo["ramp"], shadow=False)
            ctx.rect("BeltPlatform_" + lid, -fh, fh, b["zMin"], b["rampZMin"], -thick, b["toY"], bo["floor"], shadow=False)
            top = max(previous["floorY"] + previous["wallHeight"], level["floorY"] + level["wallHeight"])
            ctx.rect("BeltWallW_" + lid, -outer, -fh, b["zMin"], b["zMax"], -thick, top, bo["cliff"])
            ctx.rect("BeltWallE_" + lid, fh, outer, b["zMin"], b["zMax"], -thick, top, bo["cliff"])
        previous = level
    lw = cfg["luckWalls"]
    for wall in scene.layout["walls"]:
        values, th = wall_values(scene, wall)
        fh_w, y, z = wall["halfWidth"], wall["floorY"], wall["z"]
        if wall["kind"] == "big":
            c = lw["big"]
            p = ctx.rect(wall["id"], -fh_w + c["pillar"], fh_w - c["pillar"], z - c["thickness"] / 2, z + c["thickness"] / 2,
                         y, y + c["height"], bo["wallLocked"], material=NEON, transparency=c["transparency"], shadow=False,
                         luck_wall=wall["id"], threshold=th)
            for side in (-1, 1):
                x0 = -fh_w if side < 0 else fh_w - c["pillar"]
                ctx.rect("Pillar", x0, x0 + c["pillar"], z - c["pillar"] / 2, z + c["pillar"] / 2, y, y + c["height"] + 4, bo["cliff"])
            sw, sh = c["signSize"]
            ctx.sign("Sign_" + wall["stageId"],
                     CF.new(0, y + c["signBottom"] + sh / 2, z + c["thickness"] / 2 + 0.5) * CF.angles(0, math.pi, 0),
                     (sw, sh, 0.6), bo["sign"],
                     [{"text": mapcfg.fill(cfg["text"]["bigWallTitle"], values), "color": bo["accent"], "weight": 1.1,
                       "font": "LuckiestGuy"},
                      {"text": mapcfg.fill(cfg["text"]["bigWallBody"], values), "weight": 1, "font": "FredokaOne"}],
                     bo["signText"])
        else:
            c = lw["small"]
            p = ctx.rect(wall["id"], -fh_w + c["post"], fh_w - c["post"], z - c["thickness"] / 2, z + c["thickness"] / 2,
                         y, y + c["height"], bo["wallLocked"], material=NEON, transparency=c["transparency"], shadow=False,
                         luck_wall=wall["id"], threshold=th)
            for x0 in (-fh_w, -c["post"] / 2, fh_w - c["post"]):
                ctx.rect("Post", x0, x0 + c["post"], z - c["post"] / 2, z + c["post"] / 2, y, y + c["height"] + 2, bo["cliff"])
            sw, sh = c["signSize"]
            text = mapcfg.fill(cfg["text"]["smallWall"], values)
            for side in (-1, 1):
                ctx.sign("Sign_" + wall["stageId"],
                         CF.new(side * fh_w / 2, y + c["signBottom"] + sh / 2, z + c["thickness"] / 2 + 0.3) * CF.angles(0, math.pi, 0),
                         (sw, sh, 0.4), bo["sign"], [{"text": text, "font": "FredokaOne"}], bo["signText"])
        if p is not None:
            scene.marks[wall["id"]] = p.cf.p


# ---------------------------------------------------------------------------
# Ganze Map (Reihenfolge = Map.regionOrder)
# ---------------------------------------------------------------------------

def build(data: dict | None = None) -> Scene:
    data = data or mapcfg.load_all()
    scene = Scene(data)
    origin = CF.new(0, 0, 0)
    levels = {lvl["world"]: lvl for lvl in scene.layout["levels"]}
    for name in scene.cfg["regionOrder"]:
        ctx = Ctx(scene, origin, name)
        if name == "Lobby":
            build_lobby(scene, ctx)
        elif name == "Fuser":
            build_fuser(scene, ctx)
        elif name == "Corridor":
            build_corridor(scene, ctx)
        elif name == "LuckWalls":
            build_luckwalls(scene, ctx)
        elif name in levels:
            build_level(scene, ctx, levels[name])
    return scene


if __name__ == "__main__":
    sc = build()
    budgets = sc.cfg["budgets"]
    for region in sc.cfg["regionOrder"]:
        print(f"{region:10s} {sc.count.get(region, 0):5d} Teile (Budget {budgets.get(region)})")
    print("Zonen:", len(sc.zones), "Namen:", len(sc.labels), "Teile gesamt:", len(sc.parts))
