"""layout.py - Python-Port von Map.getLayout(), Map.portalZoneName() und Map.stageAt() (src/shared/Config/Map.luau).

Bei Änderungen an getLayout in Map.luau hier nachziehen. `check()` prüft den Grundriss (Anschlüsse, Lücken, freie
Bereiche) und liefert die Masstabelle für docs/systeme/Map.md.
"""
from __future__ import annotations


def rect(x_min, x_max, z_min, z_max):
    return {"xMin": x_min, "xMax": x_max, "zMin": z_min, "zMax": z_max}


def stages_of(worlds: dict, world: str):
    return [st for st in worlds.get("stages") or [] if st.get("world") == world]


def portal_zone_name(mp: dict, worlds: dict, stage_id: str) -> str:
    for st in worlds.get("stages") or []:
        if st["id"] == stage_id and st.get("stage") == 1 and mp["portals"].get("stageOneLegacyName"):
            return "Portal_" + st["world"]
    return "Portal_" + stage_id


def get_layout(mp: dict, worlds: dict) -> dict:
    L = {"levels": [], "zones": [], "walls": [], "regions": {}}
    lobby = mp["lobby"]
    half = lobby["plazaHalf"]
    tc = lobby["terraces"]
    outer = half + tc["count"] * tc["depth"] + lobby["ridge"]["depth"]
    tiers = [{"index": i, "inner": half + (i - 1) * tc["depth"], "top": i * tc["rise"]} for i in range(1, tc["count"] + 1)]
    z = -half
    funnel = []
    for band in lobby["funnel"]["bands"]:
        funnel.append({"zMax": z, "zMin": z - band["depth"], "openHalf": band["openHalf"]})
        z -= band["depth"]
    L["lobby"] = {"plaza": rect(-half, half, -half, half), "outerHalf": outer, "ridgeInner": half + tc["count"] * tc["depth"],
                  "tiers": tiers, "funnel": funnel, "zMin": z, "floorY": 0}
    L["regions"]["Lobby"] = rect(-outer, outer, z, outer)

    c = mp["corridor"]
    L["corridor"] = {"rect": rect(-c["halfWidth"], c["halfWidth"], z - c["length"], z), "floorY": 0}
    cw = max(c["wallOuterHalf"], outer)
    L["regions"]["Corridor"] = rect(-cw, cw, z - c["length"], z)
    z -= c["length"]

    lv = mp["levels"]
    fh = lv["floorHalf"]
    outer_level = fh + lv["sideWallThickness"]
    order = 0
    previous = None
    for index, d in enumerate(lv["list"], start=1):
        level = {"id": d["id"], "world": d["world"], "name": d["name"], "index": index, "floorY": d["floorY"],
                 "wallHeight": d["wallHeight"], "zones": [], "belt": None, "highlights": d.get("highlights", "")}
        stages = stages_of(worlds, d["world"])
        if previous is not None:
            b = lv["belt"]
            belt = {"zMax": z, "rampZMin": z - b["rampDepth"], "zMin": z - b["rampDepth"] - b["platformDepth"],
                    "fromY": previous["floorY"], "toY": d["floorY"], "wallZ": z - b["rampDepth"] - b["platformDepth"] / 2}
            level["belt"] = belt
            if stages:
                first = stages[0]
                L["walls"].append({"id": "Wall_" + first["id"], "kind": "big", "stageId": first["id"], "world": d["world"],
                                   "z": belt["wallZ"], "floorY": d["floorY"], "halfWidth": fh,
                                   "height": mp["luckWalls"]["big"]["height"], "thickness": mp["luckWalls"]["big"]["thickness"]})
            z = belt["zMin"]
        level_top = z
        for si, st in enumerate(stages, start=1):
            if si > 1:
                L["walls"].append({"id": "Wall_" + st["id"], "kind": "small", "stageId": st["id"], "world": d["world"],
                                   "z": z - lv["zoneGap"] / 2, "floorY": d["floorY"], "halfWidth": fh,
                                   "height": mp["luckWalls"]["small"]["height"], "thickness": mp["luckWalls"]["small"]["thickness"]})
                z -= lv["zoneGap"]
            order += 1
            zone = {"stageId": st["id"], "world": d["world"], "stage": st["stage"], "name": st["name"], "order": order,
                    "zoneName": portal_zone_name(mp, worlds, st["id"]), "floorY": d["floorY"],
                    "rect": rect(-fh, fh, z - lv["zoneLength"], z),
                    "portal": {"x": 0, "z": z - lv["zoneLength"] / 2 - mp["portals"]["offset"], "face": mp["portals"]["face"]}}
            level["zones"].append(zone)
            L["zones"].append(zone)
            z -= lv["zoneLength"]
        level["rect"] = rect(-fh, fh, z, level_top)
        L["regions"][d["id"]] = rect(-outer_level, outer_level, z, level_top)
        L["levels"].append(level)
        previous = level

    cap = lv["endCap"]
    last_y = previous["floorY"] if previous else 0
    L["endCap"] = {"rect": rect(-outer_level, outer_level, z - cap["depth"], z), "floorY": last_y, "height": cap["height"]}
    z -= cap["depth"]

    belts = [lvl["belt"] for lvl in L["levels"] if lvl["belt"]]
    if belts:
        L["regions"]["LuckWalls"] = rect(-outer_level, outer_level, min(b["zMin"] for b in belts), max(b["zMax"] for b in belts))

    y_max = max(list(lobby["ridge"]["west"]) + list(lobby["ridge"]["south"]) + list(lobby["ridge"]["east"]) + [last_y + cap["height"]])
    L["bounds"] = {"xMin": -outer, "xMax": outer, "zMin": z, "zMax": outer, "yMin": -lobby["floorThickness"], "yMax": y_max}
    return L


def stage_at(mp: dict, L: dict, x: float, z: float):
    for zone in L["zones"]:
        r = zone["rect"]
        top = r["zMax"]
        if zone["stage"] > 1:
            top += mp["levels"]["zoneGap"] / 2
        elif zone["order"] > 1:
            top += mp["levels"]["belt"]["platformDepth"] / 2
        if r["zMin"] <= z <= top and abs(x) <= r["xMax"]:
            return zone["stageId"]
    return None


def origin(mp: dict, preview: bool):
    o = mp["origin"]
    if preview:
        off = mp["preview"]["offset"]
        return (o[0] + off[0], o[1] + off[1], o[2] + off[2])
    return tuple(o)


def keep_out_conflict(mp: dict, L: dict, org):
    b = L["bounds"]
    mn = (org[0] + b["xMin"], org[1] + b["yMin"], org[2] + b["zMin"])
    mx = (org[0] + b["xMax"], org[1] + b["yMax"], org[2] + b["zMax"])
    for area in mp["keepOut"]:
        a0, a1 = area["min"], area["max"]
        if all(mn[i] < a1[i] and mx[i] > a0[i] for i in range(3)):
            return area["name"]
    return None


def check(mp: dict, worlds: dict, L: dict) -> list[str]:
    """Plausibilität des Grundrisses. Rückgabe: Liste der Befunde (leer = alles gut)."""
    issues = []
    # 12 Etappen, eindeutige Zonen-Namen und Etappen-IDs
    ids = [z["stageId"] for z in L["zones"]]
    names = [z["zoneName"] for z in L["zones"]]
    order = [st["id"] for st in worlds.get("stages") or []]
    if ids != order:
        issues.append(f"Zonen-Reihenfolge {ids} != Worlds.stages {order}")
    if len(set(names)) != len(names):
        issues.append("Zonen-Namen nicht eindeutig")
    lobby_zones = [s["zone"] for s in mp["stations"]]
    if set(lobby_zones) & set(names):
        issues.append("Zonen-Name doppelt (Lobby/Portal)")
    # Anschlüsse ohne Lücke: Lobby-Nord = Gang-Süd, Gang-Nord = Trias-Süd
    if L["corridor"]["rect"]["zMax"] != L["lobby"]["zMin"]:
        issues.append("Gang schliesst nicht an die Lobby an")
    first = L["levels"][0]["rect"]["zMax"]
    if first != L["corridor"]["rect"]["zMin"]:
        issues.append("Erste Ebene schliesst nicht an den Gang an")
    # jede Etappe ausser der Start-Etappe hat genau eine Wand
    walls = {w["stageId"]: w for w in L["walls"]}
    for sid in order[1:]:
        if sid not in walls:
            issues.append(f"Etappe {sid} ohne Glückswand")
    if order and order[0] in walls:
        issues.append("Start-Etappe hat eine Wand")
    # Stationen auf dem Platz bzw. auf Terrasse 1
    half = mp["lobby"]["plazaHalf"]
    for s in mp["stations"]:
        x, z = s["pos"]
        if abs(x) > half + 1 or abs(z) > half + mp["lobby"]["terraces"]["depth"]:
            issues.append(f"Station {s['id']} ausserhalb des Platzes")
    sx, sz = mp["spawn"]["pos"]
    if abs(sx) > half or abs(sz) > half:
        issues.append("Spawn ausserhalb des Platzes")
    # freie Bereiche (live und Vorschau)
    for preview in (False, True):
        c = keep_out_conflict(mp, L, origin(mp, preview))
        if c:
            issues.append(f"Map berührt freien Bereich {c} ({'Vorschau' if preview else 'live'})")
    # stageAt: Portal-Mitte liefert die eigene Etappe
    for zone in L["zones"]:
        got = stage_at(mp, L, zone["portal"]["x"], zone["portal"]["z"])
        if got != zone["stageId"]:
            issues.append(f"stageAt am Portal {zone['stageId']} = {got}")
    return issues
