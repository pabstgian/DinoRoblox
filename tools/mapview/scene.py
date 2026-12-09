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
    """Contracts.portalCore: "disk", "rect" oder "sphere" (Zeitalter-Portal seit 09.12.2026) plus Kugeln (LobbySwirl)."""
    neon = {"material": NEON, "transparency": spec.get("transparency", 0.35), "shadow": False}
    cy = spec["centerY"]
    sphere = spec["shape"] == "sphere"
    if spec["shape"] == "disk":
        plane = ctx.part("Plane", CF.new(0, cy, 0) * CF.angles(0, math.pi / 2, 0), (0.6, spec["width"], spec["width"]),
                         color, shape="Cylinder", **neon)
        rx, ry = spec["width"] * 0.28, spec["width"] * 0.28
    elif sphere:
        plane = ctx.part("Plane", CF.new(0, cy, 0), (spec["width"], spec["width"], spec["width"]), color, shape="Ball", **neon)
        rx, ry = 0.0, 0.0
    else:
        plane = ctx.part("Plane", CF.new(0, cy, 0), (spec["width"], spec["height"], 0.5), color, **neon)
        rx, ry = spec["width"] * 0.28, spec["height"] * 0.28
    size = spec["swirlSize"]
    orb = lerp((255, 255, 255), color, 0.25)
    n = int(spec["swirlCount"])
    for i in range(1, n + 1):
        # Im Spiel kreisen die Kugeln um ihre Lage (LobbyController). Für das Standbild nach SwirlPhase verteilt.
        phase = (i - 1) * (math.pi * 2 / n)
        if sphere:
            # Bahn-Mitte rund um die Kugel-Mitte (Abstand orbRadius), wie Contracts.portalCore
            cf = CF.new(0, cy, 0) * CF.angles(0, phase, 0) * CF.new(0, 0, -spec.get("orbRadius", 0))
        else:
            cf = CF.new(math.cos(phase) * rx, cy + math.sin(phase) * ry, -0.8)
        ctx.part("Swirl" + str(i), cf, (size, size, size), orb, material=NEON, shadow=False)
    return plane


# ---------------------------------------------------------------------------
# Regions/Backdrop
# ---------------------------------------------------------------------------

def build_backdrop(scene: Scene, ctx: Ctx):
    """Regions/Backdrop (Stufe B, LAND): Terrain, Wald, Berge, Licht-Marker. Port in detail_land.py."""
    import detail_land  # noqa: E402 - eigene Datei des Bereichs LAND

    detail_land.build(scene, ctx)


# ---------------------------------------------------------------------------
# Regions/Lobby und Regions/Fuser (Stufe B, LOBBY): Nachbau in detail_lobby.py
# ---------------------------------------------------------------------------

def build_lobby(scene: Scene, ctx: Ctx):
    """Regions/Lobby (Stufe B): Platz, Muster-Feld, Mauer, Tribüne, Glaswand, Bänke, Deko, Stationen."""
    import detail_lobby  # noqa: E402 - eigene Datei des Bereichs LOBBY

    detail_lobby.build_lobby(scene, ctx)


def build_fuser(scene: Scene, ctx: Ctx):
    """Regions/Fuser (Stufe B): Fusions-Maschine (Zone Lab)."""
    import detail_lobby  # noqa: E402

    detail_lobby.build_fuser(scene, ctx)


# ---------------------------------------------------------------------------
# Regions/Arena
# ---------------------------------------------------------------------------

def build_arena(scene: Scene, ctx: Ctx):
    """Regions/Arena (Stufe B): Nachbau in detail_arena.py (Boden, Mauern, Tribünen, Zuschauer, Flutlicht, Tafel, Typen)."""
    import detail_arena
    detail_arena.build_arena(scene, ctx)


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
