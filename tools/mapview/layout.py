"""layout.py - Python-Port von Map.getLayout(), Map.getAgeOrigin() und Map.findKeepOutConflict()
(src/shared/Config/Map.luau).

Bei Änderungen an getLayout in Map.luau hier nachziehen. `check()` prüft den Bauplan gegen den Auftrag (Arena
mindestens 3x Platz-Fläche, Mauer höher als ein 25-m-Dino, Stationen auf dem Platz, freie Bereiche) und `measures()`
liefert die Masstabelle (auch Laufzeiten) für Bericht und docs/systeme/Map.md.
"""
from __future__ import annotations

import math


def rect(x_min, x_max, z_min, z_max):
    return {"xMin": x_min, "xMax": x_max, "zMin": z_min, "zMax": z_max}


def overlaps(a, b):
    return a["xMin"] < b["xMax"] and a["xMax"] > b["xMin"] and a["zMin"] < b["zMax"] and a["zMax"] > b["zMin"]


def polygon_area(points):
    s = 0.0
    n = len(points)
    for i, p in enumerate(points):
        q = points[(i + 1) % n]
        s += p["x"] * q["z"] - q["x"] * p["z"]
    return abs(s) / 2


def edge(a, b, name):
    dx, dz = b["x"] - a["x"], b["z"] - a["z"]
    length = math.hypot(dx, dz)
    return {"name": name, "a": a, "b": b, "length": length, "dx": dx / length, "dz": dz / length}


def get_layout(mp: dict) -> dict:
    L = {"stations": {}}
    lc = mp["lobby"]
    pl = lc["plaza"]
    hw, hd, ch = pl["width"] / 2, pl["depth"] / 2, pl["frontChamfer"]
    plaza = rect(-hw, hw, -hd, hd)
    tr = lc["tribune"]
    tribune_depth = tr["rows"] * tr["rowDepth"] + tr["topDepth"]
    tribune = rect(-tr["width"] / 2, tr["width"] / 2, -hd - tribune_depth, -hd)
    nk = lc["parkNook"]
    nook = rect(-hw - nk["depth"], -hw, nk["z"][0], nk["z"][1])
    outline = [{"x": -hw, "z": -hd}, {"x": hw, "z": -hd}, {"x": hw, "z": hd - ch}, {"x": hw - ch, "z": hd},
               {"x": -hw + ch, "z": hd}, {"x": -hw, "z": hd - ch}]
    L["lobby"] = {"plaza": plaza, "outline": outline, "front": {"xMin": -hw + ch, "xMax": hw - ch, "z": hd},
                  "tribune": tribune, "tribuneTop": tr["rows"] * tr["rowRise"], "nook": nook,
                  "opening": {"zMin": nk["opening"][0], "zMax": nk["opening"][1]}, "area": polygon_area(outline),
                  "floorY": 0}

    a = mp["arena"]
    front_half = hw - ch
    zN = hd + a["gap"]
    ax, zS = a["width"] / 2, hd + a["gap"] + a["depth"]
    sc = a["southChamfer"]
    poly = [{"x": -front_half, "z": zN}, {"x": front_half, "z": zN}, {"x": ax, "z": zN + a["northChamferZ"]},
            {"x": ax, "z": zS - sc}, {"x": ax - sc, "z": zS}, {"x": -ax + sc, "z": zS}, {"x": -ax, "z": zS - sc},
            {"x": -ax, "z": zN + a["northChamferZ"]}]
    names = ["Glass", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest"]
    edges = [edge(poly[i], poly[(i + 1) % len(poly)], names[i]) for i in range(1, len(poly))]
    wall_top = a["floorY"] + a["wallHeight"]
    L["glass"] = {"xMin": -front_half, "xMax": front_half, "z": hd, "thickness": mp["glass"]["thickness"], "top": wall_top}
    st = a["stands"]
    stand_depth = st["rows"] * st["rowDepth"]
    mast_reach = a["wallThickness"] + a["masts"]["offset"] + a["masts"]["head"][0]
    outer_x = ax + a["wallThickness"] + max(stand_depth, mast_reach)
    outer_z = zS + a["wallThickness"] + max(st["southRows"] * st["rowDepth"], mast_reach)
    L["arena"] = {"inner": rect(-ax, ax, zN, zS), "polygon": poly, "edges": edges,
                  "center": {"x": 0, "y": a["floorY"], "z": (zN + zS) / 2}, "floorY": a["floorY"], "wallTop": wall_top,
                  "area": polygon_area(poly), "standDepth": stand_depth, "outer": rect(-outer_x, outer_x, zN, outer_z)}
    L["ratio"] = L["arena"]["area"] / L["lobby"]["area"]

    for d in mp["stations"]:
        L["stations"][d["id"]] = d
    L["spawn"] = {"x": mp["spawn"]["pos"][0], "z": mp["spawn"]["pos"][1], "face": mp["spawn"]["face"]}

    bd = mp["backdrop"]
    mc = bd["mountains"]
    cx, cz = mc["center"]
    L["mountains"] = []
    y_max = wall_top + a["fenceHeight"]
    for m in mc["list"]:
        ang = math.radians(m[0])
        L["mountains"].append({"x": cx + math.sin(ang) * mc["radiusX"] * m[1], "z": cz - math.cos(ang) * mc["radiusZ"] * m[1],
                               "height": m[2], "width": m[3], "yaw": -m[0]})
        y_max = max(y_max, m[2])

    fo = bd["forest"]
    clear = fo["clear"]
    outer = L["arena"]["outer"]
    keep = [rect(-hw - nk["depth"] - clear, hw + clear, -hd - tribune_depth - clear, hd + clear),
            rect(outer["xMin"] - clear, outer["xMax"] + clear, outer["zMin"] - clear, outer["zMax"] + clear)]
    L["forest"] = []
    k = 0
    for ring in fo["rings"]:
        for i in range(int(ring["count"])):
            ang = (i + ring["phase"]) / ring["count"] * math.pi * 2
            x = cx + math.sin(ang) * ring["radiusX"]
            z = cz - math.cos(ang) * ring["radiusZ"]
            s = ring["size"]
            r = rect(x - s / 2, x + s / 2, z - s / 2, z + s / 2)
            if any(overlaps(r, kr) for kr in keep):
                continue
            k += 1
            L["forest"].append({"x": x, "z": z, "size": s, "height": fo["heights"][(k - 1) % len(fo["heights"])]})

    ge = bd["groundExtent"]
    L["bounds"] = {"xMin": ge[0], "xMax": ge[1], "zMin": ge[2], "zMax": ge[3], "yMin": a["floorY"] - a["floorThickness"],
                   "yMax": max(y_max, a["masts"]["height"])}
    return L


# ---------------------------------------------------------------------------
# Zeitalter
# ---------------------------------------------------------------------------

def get_age(mp: dict, age_id: str):
    for i, age in enumerate(mp["ages"]):
        if age["id"] == age_id or age["world"] == age_id:
            return age, i
    return None, None


def age_origin(mp: dict, age_id: str, preview: bool = False):
    age, _ = get_age(mp, age_id)
    age = age or mp["ages"][0]
    o = age["origin"]
    if preview:
        off = mp["preview"]["offset"]
        return (o[0] + off[0], o[1] + off[1], o[2] + off[2])
    return (o[0], o[1], o[2])


def theme_of(mp: dict, age_id: str):
    age, _ = get_age(mp, age_id)
    key = age["theme"] if age else age_id
    return mp["themes"].get(key) or mp["themes"][mp["ages"][0]["theme"]]


def keep_out_conflict(mp: dict, L: dict, preview: bool = False):
    b = L["bounds"]
    for age in mp["ages"]:
        o = age_origin(mp, age["id"], preview)
        mn = (o[0] + b["xMin"], o[1] + b["yMin"], o[2] + b["zMin"])
        mx = (o[0] + b["xMax"], o[1] + b["yMax"], o[2] + b["zMax"])
        for area in mp["keepOut"]:
            amin, amax = area["min"], area["max"]
            if all(mn[i] < amax[i] and mx[i] > amin[i] for i in range(3)):
                return f"{area['name']} ({age['id']})"
    return None


# ---------------------------------------------------------------------------
# Prüfung und Masse
# ---------------------------------------------------------------------------

def _inside_outline(L, x, z):
    p = L["lobby"]["plaza"]
    if not (p["xMin"] <= x <= p["xMax"] and p["zMin"] <= z <= p["zMax"]):
        return False
    front = L["lobby"]["front"]
    # Abschrägung: |x| - front.xMax <= front.z - z
    return abs(x) - front["xMax"] <= front["z"] - z + 1e-6


def check(mp: dict, L: dict) -> list[str]:
    """Plausibilität des Bauplans. Rückgabe: Liste der Befunde (leer = alles gut)."""
    issues = []
    sc = mp["scale"]
    giant = sc["dinoGiantMeters"] * sc["studsPerMeter"]
    if L["ratio"] < 3:
        issues.append(f"Arena nur {L['ratio']:.2f}x Platz-Fläche (Auftrag: mindestens 3x)")
    if mp["arena"]["wallHeight"] <= giant:
        issues.append(f"Arena-Mauer {mp['arena']['wallHeight']} nicht höher als Riesen-Dino {giant:g}")
    if abs(L["glass"]["top"] - L["arena"]["wallTop"]) > 1e-6:
        issues.append("Glaswand nicht bündig mit der Mauerkrone")
    # Stationen: auf dem Platz, in der Park-Nische oder auf der Tribüne
    nook = L["lobby"]["nook"]
    tri = L["lobby"]["tribune"]
    for s in mp["stations"]:
        x, z = s["pos"]
        on_plaza = _inside_outline(L, x, z)
        in_nook = nook["xMin"] <= x <= nook["xMax"] and nook["zMin"] <= z <= nook["zMax"]
        on_tribune = tri["xMin"] <= x <= tri["xMax"] and tri["zMin"] <= z <= tri["zMax"]
        if not (on_plaza or in_nook or on_tribune):
            issues.append(f"Station {s['id']} ausserhalb von Platz, Nische und Tribüne")
    sx, sz = mp["spawn"]["pos"]
    if not _inside_outline(L, sx, sz):
        issues.append("Spawn ausserhalb des Platzes")
    zones = [s["zone"] for s in mp["stations"]]
    if len(set(zones)) != len(zones):
        issues.append("Zonen-Name doppelt")
    for need in ("Shop", "Leaderboards", "Lab", "Park", "Battle"):
        if need not in zones:
            issues.append(f"Pflicht-Zone {need} fehlt")
    # Kopien dürfen sich nicht berühren
    b = L["bounds"]
    origins = [age_origin(mp, a["id"]) for a in mp["ages"]]
    for i in range(len(origins)):
        for j in range(i + 1, len(origins)):
            oi, oj = origins[i], origins[j]
            ri = rect(oi[0] + b["xMin"], oi[0] + b["xMax"], oi[2] + b["zMin"], oi[2] + b["zMax"])
            rj = rect(oj[0] + b["xMin"], oj[0] + b["xMax"], oj[2] + b["zMin"], oj[2] + b["zMax"])
            if overlaps(ri, rj):
                issues.append(f"Zeitalter {mp['ages'][i]['id']} und {mp['ages'][j]['id']} überlappen")
    for preview in (False, True):
        c = keep_out_conflict(mp, L, preview)
        if c:
            issues.append(f"Map berührt freien Bereich {c} ({'Vorschau' if preview else 'live'})")
    return issues


def measures(mp: dict, L: dict) -> dict:
    """Masse und Laufzeiten (Spawn -> Prompt-Anker der Stationen, Luftlinie, 16 Studs/s)."""
    spm = mp["scale"]["studsPerMeter"]
    ws = mp["scale"]["walkSpeed"]
    pl = L["lobby"]["plaza"]
    inner = L["arena"]["inner"]
    out = {
        "plaza": (pl["xMax"] - pl["xMin"], pl["zMax"] - pl["zMin"]),
        "plazaArea": L["lobby"]["area"],
        "arena": (inner["xMax"] - inner["xMin"], inner["zMax"] - inner["zMin"]),
        "arenaArea": L["arena"]["area"],
        "ratio": L["ratio"],
        "wall": mp["arena"]["wallHeight"],
        "wallMeters": mp["arena"]["wallHeight"] / spm,
        "glassTop": L["glass"]["top"],
        "glassWidth": L["glass"]["xMax"] - L["glass"]["xMin"],
        "arenaFloor": L["arena"]["floorY"],
        "studsPerMeter": spm,
        "walk": {},
    }
    sx, sz = mp["spawn"]["pos"]
    for s in mp["stations"]:
        x, z = s["pos"]
        dist = math.hypot(x - sx, z - sz)
        out["walk"][s["id"]] = (dist, dist / ws)
    return out
