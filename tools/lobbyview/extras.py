"""extras.py - Dino-Modelle (ModelData + DinoBuilder), Park-Parzelle (PlotBuilder + ParkController),
Kampf-Arena (BattleUIController/Arena.luau).

Dino-Modelle: dieselben Teile-Daten wie im Spiel (src/shared/ModelData), Aufbau wie DinoBuilder.buildModel
(Gelenk-Position * Versatz mit Quaternion, Massstab, detail "low" = nur LOD 1, Varianten-Farben).
Annäherung: Pyramiden-Teile (CornerWedgePart im Spiel) werden als mittige Pyramide gezeichnet (wie die
Forma-Vorschau von tools/modelgen), ohne Animation (Ruhepose).
"""
from __future__ import annotations

import math

import config
from geom import CF, Part
from lobby import Ctx, Rng, Scene, box, rgb

VARIANTS = {
    "Gold": {
        "material": "Metal", "reflectance": 0.25,
        "colors": {"g": rgb(255, 196, 54), "gl": rgb(255, 225, 120), "gd": rgb(214, 150, 30), "gdd": rgb(160, 105, 20),
                   "b": rgb(255, 232, 160), "bd": rgb(230, 190, 100), "w": rgb(255, 248, 215)},
        "keep": {"k", "am", "p", "pd"},
    },
}
SHAPES = {"B": "Block", "W": "Wedge", "P": "Pyramid"}


def build_dino(scene: Scene, dino_id: str, cf: CF, scale: float, variant="None", detail="low", group="Dino", shadow=True):
    """DinoBuilder.build(...) mit anchored = true. Gibt (Teile, Modellgrösse bei Massstab 1) zurück."""
    used = dino_id
    data = config.load_model(dino_id)
    if data is None:
        used = "TyrannosaurusRex"  # DinoBuilder.Settings.fallbackId
        data = config.load_model(used)
        scene.notes.append(f"Kein Modell für {dino_id}: Platzhalter {used}")
    joints = {j[0]: CF.new(j[2] * scale, j[3] * scale, j[4] * scale) for j in data["joints"]}
    style = VARIANTS.get(variant)
    out = []
    low = detail == "low"
    shadow_min = 2.5 * scale ** 3
    for row in data["parts"]:
        if low and row["lod"] > 1:
            continue
        sz = tuple(s * scale for s in row["size"])
        px, py, pz = (c * scale for c in row["pos"])
        if row["quat"]:
            q = row["quat"]
            off = CF.from_quat(px, py, pz, q[0], q[1], q[2], q[3])
        else:
            off = CF.new(px, py, pz)
        local = joints.get(row["joint"], CF.new()) * off
        role = row["role"]
        color = data["palette"].get(role, (255, 0, 255))
        material = row["mat"] or "SmoothPlastic"
        refl = 0.0
        if style and role not in style["keep"]:
            color = style["colors"].get(role, color)
            material = style.get("material", material)
            refl = style.get("reflectance", 0.0)
        p = Part(name=row["name"], cf=cf * local, size=sz, color=color, material=material, reflectance=refl,
                 shape=SHAPES.get(row["shape"], "Block"), shadow=shadow and sz[0] * sz[1] * sz[2] >= shadow_min, group=group)
        p.extra["dino"] = dino_id
        scene.parts.append(p)
        out.append(p)
    return out, data["size"]


def dino_builder_for_lobby(scene, dino_id, cf, scale, variant, detail, group):
    build_dino(scene, dino_id, cf, scale, variant, detail, group)


def rarity_of(allcfg, dino_id):
    st = allcfg["dinoStats"].get(dino_id)
    return st.get("rarity", "Common") if isinstance(st, dict) else "Common"


def rarity_def(allcfg, rid):
    for r in allcfg["rarities"]:
        if r["id"] == rid:
            return r
    return allcfg["rarities"][0]


def natural_scale(allcfg, dino_id, rarity, level=1):
    ms = allcfg["modelSizes"]
    per = ms.get("perDino") or {}
    f = per.get(dino_id, ms.get("default", 1))
    f = max(ms.get("min", 0.25), min(ms.get("max", 4), f))
    s = f * rarity_def(allcfg, rarity)["modelScale"]
    return s  # Level 1: Leveling.getLevelScale = 1


# ---------------------------------------------------------------------------
# Park (PlotBuilder.luau + ParkController.createView)
# ---------------------------------------------------------------------------

SAMPLE_PARK = [
    # (Platz, Dino-ID)  erfundene Beispiel-Belegung eines Spielers
    (1, "Coelophysis"), (2, "Velociraptor"), (3, "Triceratops"), (4, "Stegosaurus"), (5, "Parasaurolophus"),
    (6, "Ankylosaurus"), (7, "Dilophosaurus"), (8, "Pteranodon"), (9, "Dodo"), (10, "Mammoth"),
    (11, "Brachiosaurus"), (13, "Spinosaurus"), (15, "TyrannosaurusRex"), (17, "Sabertooth"), (19, "Plateosaurus"),
    (22, "Allosaurus"), (24, "Iguanodon"), (26, "Pachycephalosaurus"), (28, "Carnotaurus"), (33, "Diplodocus"),
]


def build_park_plot(allcfg, plot_index=1, owner="Spieler", sample=SAMPLE_PARK, detail="low"):
    pk = allcfg["park"]
    scene = Scene()
    lay = pk["layout"]
    col = pk["colors"]
    width, depth = pk["plotWidth"], pk["plotDepth"]
    w = pk["world"]
    i = plot_index - 1
    base = CF.new(w["origin"][0] + (i % w["columns"]) * w["pitch"][0], w["origin"][1], w["origin"][2] + (i // w["columns"]) * w["pitch"][1])
    g = "Park"

    def make(name, size, cf, color, collide=True, transparency=0.0, shadow=True):
        p = Part(name=name, cf=cf, size=size, color=color, transparency=transparency, shadow=shadow, group=g)
        scene.parts.append(p)
        return p

    make("Floor", (width, 1, depth), base * CF.new(0, -0.5, 0), col["floor"], shadow=False)
    aisle = lay["frontAisle"]
    gate = lay["entranceWidth"]
    make("Path", (gate, 0.2, aisle), base * CF.new(0, 0.1, depth / 2 - aisle / 2), col["path"], False, shadow=False)
    th, fh = lay["fenceThickness"], lay["fenceHeight"]

    def fence(name, size, lp):
        make(name, size, base * CF.new(lp[0], lp[1] + fh / 2, lp[2]), col["fence"])
        # unsichtbare Sperrwand (Transparency 1) wird nicht gezeichnet

    fence("FenceBack", (width, fh, th), (0, 0, -depth / 2 + th / 2))
    fence("FenceLeft", (th, fh, depth), (-width / 2 + th / 2, 0, 0))
    fence("FenceRight", (th, fh, depth), (width / 2 - th / 2, 0, 0))
    front_w = (width - gate) / 2
    front_x = gate / 2 + front_w / 2
    front_z = depth / 2 - th / 2
    fence("FenceFrontLeft", (front_w, fh, th), (-front_x, 0, front_z))
    fence("FenceFrontRight", (front_w, fh, th), (front_x, 0, front_z))
    pillar_h = 12
    pillar_x = gate / 2 + 1.5
    for side in (-1, 1):
        make("Pillar", (3, pillar_h, 3), base * CF.new(side * pillar_x, pillar_h / 2, front_z), col["pillar"])
    beam = make("GateSign", (gate + 6, 4, 2.5), base * CF.new(0, pillar_h + 2, front_z), col["beam"])
    title = pk["text"]["signTitle"].replace("%s", owner)
    # Schild auf beiden Seiten; die Aussenseite (+Z, "Back") zeigt zum Besucher.
    beam.sign = {"kind": "sign", "pps": 40, "lines": [dict(text=title, color=col["signText"], weight=1, font="GothamBold")],
                 "faces": ("Back", "Front"), "nopad": True}

    # Sockel (Client)
    pad = pk["pad"]
    occupied = {slot: did for slot, did in sample}
    for slot in range(1, pk["slotCount"] + 1):
        ci = (slot - 1) % lay["slotColumns"]
        ri = (slot - 1) // lay["slotColumns"]
        x = (ci - (lay["slotColumns"] - 1) / 2) * lay["cell"]
        front_edge = depth / 2 - lay["frontAisle"]
        z = front_edge - (ri + 0.5) * lay["cell"]
        slot_cf = base * CF.new(x, 0, z)
        did = occupied.get(slot)
        ph = pad["heightOccupied"] if did else pad["heightEmpty"]
        make("p%d" % slot, (pad["size"], ph, pad["size"]), slot_cf * CF.new(0, ph / 2, 0),
             pad["occupiedColor"] if did else pad["emptyColor"])
        if did:
            rid = rarity_of(allcfg, did)
            rdef = rarity_def(allcfg, rid)
            ts = pad["size"] - 2 * pad["trimInset"]
            trim = make("Trim", (ts, pad["trimHeight"], ts), slot_cf * CF.new(0, ph + pad["trimHeight"] / 2, 0), rdef["color"])
            if rdef.get("order", 1) >= pad["trimNeonFromOrder"]:
                trim.material = "Neon"
            data = config.load_model(did) or config.load_model("TyrannosaurusRex")
            nat = natural_scale(allcfg, did, rid)
            disp = pk["display"]
            s = nat * disp["baseScale"]
            sz = data["size"]
            fp = max(sz[0], sz[2])
            if fp > 0:
                s = min(s, disp["maxFootprint"] / fp)
            if sz[1] > 0:
                s = min(s, disp["maxHeight"] / sz[1])
            s = max(s, 0.05)
            dcf = slot_cf * CF.new(0, ph + pad["trimHeight"], 0) * CF.angles(0, disp["facing"], 0)
            build_dino(scene, did, dcf, s, "None", detail, g)
            scene.anchors.setdefault("dinos", []).append((did, rid, dcf.point((0, sz[1] * s, 0)), s))
    scene.anchors["base"] = base
    scene.anchors["size"] = (width, depth)
    return scene


# ---------------------------------------------------------------------------
# Kampf-Arena (BattleUIController/Arena.luau)
# ---------------------------------------------------------------------------

def build_battle_arena(allcfg, arena_type="Land", left=("TyrannosaurusRex", "Secret"), right=("Triceratops", "Epic"), detail="full"):
    A = allcfg["battle"]["arena"]
    style = A["styles"].get(arena_type, A["styles"]["Land"])
    scene = Scene()
    origin = tuple(A["origin"])
    size = tuple(A["platformSize"])
    rng = Rng(20261207)
    g = "Arena"
    mat_map = {"Grass": "Grass", "Sand": "Sand", "Slate": "Slate"}

    def mk(name, sz, cf, color, material="SmoothPlastic", transparency=0.0, reflectance=0.0):
        p = Part(name=name, cf=cf, size=sz, color=color, material=material, transparency=transparency, reflectance=reflectance,
                 shadow=False, group=g)
        scene.parts.append(p)
        return p

    ox, oy, oz = origin
    mk("Ground", size, CF.new(ox, oy - size[1] * 0.5, oz), style["ground"], mat_map.get(style.get("groundMaterial"), "SmoothPlastic"))
    mk("Base", (size[0] - 8, 16, size[2] - 8), CF.new(ox, oy - (size[1] + 8), oz), style["side"], "Slate")
    if arena_type == "Wasser":
        mk("Water", (size[0] * 5, 1, size[2] * 6), CF.new(ox, oy - 2.2, oz), style["water"], transparency=0.2, reflectance=0.15)
    elif arena_type == "Luft":
        for _ in range(16):
            ang = rng.num(0, math.pi * 2)
            rad = rng.num(size[0] * 0.55, size[0] * 1.3)
            center = (ox + math.cos(ang) * rad, oy + rng.num(-40, 6), oz + math.sin(ang) * rad * 0.7)
            for _ in range(rng.int(2, 4)):
                s = (rng.num(8, 20), rng.num(3, 7), rng.num(8, 16))
                c = (center[0] + rng.num(-6, 6), center[1] + rng.num(-2, 2), center[2] + rng.num(-5, 5))
                mk("Cloud", s, CF.new(*c), style["cloud"], transparency=0.08)

    def build_rock(pos):
        s = (rng.num(3, 8), rng.num(2, 6), rng.num(3, 7))
        mk("Rock", s, CF.new(pos[0], pos[1] + s[1] * 0.45, pos[2]) * CF.angles(0, rng.num(0, math.pi), 0), style["rock"], "Slate")

    def build_plant(pos):
        height = rng.num(7, 14)
        if arena_type == "Luft":
            wdt = rng.num(1.5, 3)
            mk("Crystal", (wdt, height, wdt), CF.new(pos[0], pos[1] + height * 0.5, pos[2]) * CF.angles(0, rng.num(0, math.pi), rng.num(-0.15, 0.15)),
               style["plant"], "Glass", transparency=0.2)
            return
        mk("Trunk", (1.6, height, 1.6), CF.new(pos[0], pos[1] + height * 0.5, pos[2]), style["plantTrunk"], "Wood")
        crown = rng.num(5, 9)
        ch = 1.2 if arena_type == "Wasser" else crown * 0.8
        mk("Crown", (crown, ch, crown), CF.new(pos[0], pos[1] + height + ch * 0.4, pos[2]) * CF.angles(0, rng.num(0, math.pi), 0),
           style["plant"], "Grass")

    hx, hz = size[0] * 0.5, size[2] * 0.5
    for _ in range(16):
        pos = (ox + rng.num(-hx + 6, hx - 6), oy, oz + rng.num(-hz + 3, -hz + 24))
        if rng.num() < 0.45:
            build_rock(pos)
        else:
            build_plant(pos)
    for sign_ in (-1, 1):
        for _ in range(4):
            pos = (ox + sign_ * rng.num(hx - 16, hx - 4), oy, oz + rng.num(-hz + 10, hz * 0.2))
            if rng.num() < 0.5:
                build_rock(pos)
            else:
                build_plant(pos)

    actors = []
    for side, (did, rid) in ((1, left), (2, right)):
        data = config.load_model(did) or config.load_model("TyrannosaurusRex")
        nat = natural_scale(allcfg, did, rid)
        s = max(A["scaleMin"], min(A["scaleMax"], nat))
        ext = tuple(x * s for x in data["size"])
        own = side == 1
        d = -1 if own else 1
        x = d * (A["gap"] * 0.5 + ext[2] * 0.5)
        pos = (ox + x, oy, oz)
        cf = CF.look_at(pos, (pos[0] - d, pos[1], pos[2]))
        build_dino(scene, did, cf, s, "None", detail, g)
        actors.append({"id": did, "rarity": rid, "pivot": pos, "size": ext, "scale": s})

    # Arena:_fitCamera
    maxX, maxH, maxZ = 10.0, 6.0, 0.0
    for a in actors:
        px = a["pivot"][0] - ox
        pz = a["pivot"][2] - oz
        maxX = max(maxX, abs(px) + a["size"][2] * 0.5)
        maxH = max(maxH, a["size"][1])
        maxZ = max(maxZ, abs(pz) + a["size"][0] * 0.5)
    scene.anchors["arena"] = {"origin": origin, "maxX": maxX, "maxH": maxH, "maxZ": maxZ, "actors": actors, "style": style}
    return scene


def arena_camera(scene, A, aspect):
    a = scene.anchors["arena"]
    tanv = math.tan(math.radians(A["cameraFov"]) * 0.5)
    half_w = a["maxX"] * A["cameraMargin"]
    half_h = a["maxH"] * 0.8 * A["cameraMargin"]
    dist = max(half_w / (tanv * aspect), half_h / tanv) + a["maxZ"]
    dist = max(A["cameraMinDistance"], min(A["cameraMaxDistance"], dist))
    o = a["origin"]
    focus = (o[0], o[1] + a["maxH"] * A["cameraFocusHeight"], o[2])
    pitch = math.radians(A["cameraPitchDeg"])
    pos = (focus[0], focus[1] + math.sin(pitch) * dist, focus[2] + math.cos(pitch) * dist)
    return pos, focus, A["cameraFov"]
