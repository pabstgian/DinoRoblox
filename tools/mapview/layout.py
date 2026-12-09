"""layout.py - Python-Port von Map.getLayout(), Map.getAgeOrigin() und Map.findKeepOutConflict()
(src/shared/Config/Map.luau).

Bei Änderungen an getLayout in Map.luau hier nachziehen. `check()` prüft den Bauplan gegen den Auftrag (Mauer höher
als ein 25-m-Dino, Stationen auf dem Platz und mit Abstand zueinander, freie Bereiche) und `measures()` liefert die
Masstabelle (auch Laufzeiten) für Bericht und docs/systeme/Map.md.
Polish 09.12.2026 (Entscheid des Nutzers): die Regel "Arena mindestens 3x Platz-Fläche" fällt weg. Das Verhältnis
steht weiter in der Masstabelle, ist aber kein Fehler mehr.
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


def tier_rise(tr: dict, k: int) -> float:
    """Höhe der Stufe k (1..n): lobby.tribune.rise ist eine Zahl (alle gleich) oder eine Liste je Stufe."""
    r = tr["rise"]
    if isinstance(r, (list, tuple)):
        return float(r[k - 1] if k <= len(r) else r[-1])
    return float(r)


def _tribune(mp: dict, hd: float):
    """Eier-Tribüne (Port des Tribünen-Teils von Map.getLayout): Ring-Ausschnitt um tr.center. Winkel ab Norden
    (-Z), positiv nach Osten (+X). Rückgabe: (L.tribune, L.lobby.tribuneOutline)."""
    tr = mp["lobby"]["tribune"]
    eg = mp["eggs"]
    tcx, tcz = tr["center"]
    theta = math.radians(tr["halfAngle"])

    def polar(angle, r):
        return tcx + math.sin(angle) * r, tcz - math.cos(angle) * r

    n_tiers = len(tr["depths"])
    tiers = []
    r0 = tr["front"]
    disc1 = eg["disc"][0]
    y = 0.0
    for k, d in enumerate(tr["depths"], start=1):
        disc = eg["disc"][k - 1] if k <= len(eg["disc"]) else eg["disc"][-1]
        rise = tier_rise(tr, k)
        tiers.append({"index": k, "front": r0, "back": r0 + d, "base": y, "rise": rise, "top": y + rise, "disc": disc,
                      "scale": disc / disc1})
        y += rise
        r0 += d
    r_back = r0
    wall_t = tr["backWall"][0]
    cw = eg["cellWidth"]

    fossil_slots = set(int(x) for x in (eg.get("fossilSlots") or []))

    def cell_units(cell):
        if cell == "aisle":
            return cw["aisle"]
        if cell == "margin":
            return cw["margin"]
        if cell == eg["specialSlot"]:
            return cw["special"]
        if cell in fossil_slots:
            return cw.get("fossil", cw["egg"])
        return cw["egg"]

    units = sum(cell_units(c) for c in eg["cells"])
    unit = 2 * theta / units
    aisles = []
    aisle_half = cw["aisle"] * unit / 2
    slot_angle = {}
    cell_span = {}
    acc = -theta
    for cell in eg["cells"]:
        width = cell_units(cell) * unit
        mid = acc + width / 2
        if cell == "aisle":
            aisles.append(mid)
        elif isinstance(cell, (int, float)) and not isinstance(cell, bool):
            slot_angle[int(cell)] = mid
            cell_span[int(cell)] = (acc, acc + width)
        acc += width
    recess = eg.get("specialRecess") or []
    slots = []
    for k, tier in enumerate(tiers):
        row = {}
        for slot, angle in slot_angle.items():
            special = slot == eg["specialSlot"]
            fossil = slot in fossil_slots
            disc = tier["disc"] * (eg["specialScale"] if special else (eg.get("fossilScale", 1) if fossil else 1))
            footprint = disc + (2 * eg["specialFrame"] if special else 0)
            radius = tier["back"] - eg["back"] - footprint / 2
            if special and k < len(recess):
                radius += recess[k]
            x, z = polar(angle, radius)
            row[slot] = {"x": x, "z": z, "angle": angle, "radius": radius, "face": 180 - math.degrees(angle),
                         "scale": disc / disc1, "disc": disc, "footprint": footprint, "special": special,
                         "fossil": fossil, "span": cell_span[slot]}
        slots.append(row)
    side = tr["side"][0]
    n_wall = int(tr["segments"])

    def side_point(d, r):
        x, z = polar(d * theta, r)
        # aussen = (dir * cos θ, sin θ) für die Seite bei a = dir * θ
        return x + d * math.cos(theta) * side, z + math.sin(theta) * side

    def front_point(d):
        _, zf = side_point(d, 0)
        r = (zf + hd) / math.cos(theta)
        x, z = side_point(d, r)
        return {"x": x, "z": z}

    r_outer = r_back + wall_t
    outline = [front_point(-1)]
    for i in range(n_wall + 1):
        if i in (0, n_wall):
            x, z = side_point(-1 if i == 0 else 1, r_outer)
        else:
            x, z = polar(-theta + i * 2 * theta / n_wall, r_outer / math.cos(theta / n_wall))
        outline.append({"x": x, "z": z})
    outline.append(front_point(1))
    T = {"center": {"x": tcx, "z": tcz}, "halfAngle": theta, "unit": unit, "tiers": tiers, "back": r_back,
         "outer": r_outer, "top": tiers[-1]["top"], "wallTop": tiers[-1]["top"] + tr["backWall"][1],
         "aisles": aisles, "aisleHalf": aisle_half, "slots": slots, "front": tr["front"], "plazaZ": -hd}
    return T, outline


def get_layout(mp: dict) -> dict:
    L = {"stations": {}}
    lc = mp["lobby"]
    pl = lc["plaza"]
    hw, hd, ch = pl["width"] / 2, pl["depth"] / 2, pl["frontChamfer"]
    plaza = rect(-hw, hw, -hd, hd)
    L["tribune"], tribune_outline = _tribune(mp, hd)
    xs = [p["x"] for p in tribune_outline]
    tribune = rect(min(xs), max(xs), min(p["z"] for p in tribune_outline), -hd)
    nk = lc["parkNook"]
    nook = rect(-hw - nk["depth"], -hw, nk["z"][0], nk["z"][1])
    outline = [{"x": -hw, "z": -hd}, {"x": hw, "z": -hd}, {"x": hw, "z": hd - ch}, {"x": hw - ch, "z": hd},
               {"x": -hw + ch, "z": hd}, {"x": -hw, "z": hd - ch}]
    L["lobby"] = {"plaza": plaza, "outline": outline, "front": {"xMin": -hw + ch, "xMax": hw - ch, "z": hd},
                  "tribune": tribune, "tribuneOutline": tribune_outline, "tribuneGap": tribune_outline[-1]["x"],
                  "tribuneTop": L["tribune"]["top"], "nook": nook,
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
    keep = [rect(-hw - nk["depth"] - clear, hw + clear, tribune["zMin"] - clear, hd + clear),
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


# Mindest-Abstand zwischen den Grundflächen zweier Stationen am Boden (Studs, Polish 09.12.2026)
STATION_GAP = 8.0


def station_corners(s):
    """Ecken der Grundfläche (size = Breite x Tiefe im Stations-Rahmen, gedreht um face) in Map-Koordinaten."""
    x, z = s["pos"]
    th = math.radians(s["face"])
    w, d = s["size"][0] / 2, s["size"][1] / 2
    out = []
    for lx, lz in ((-w, -d), (w, -d), (w, d), (-w, d)):
        out.append((x + lx * math.cos(th) + lz * math.sin(th), z - lx * math.sin(th) + lz * math.cos(th)))
    return out


def _seg_point(p, a, b):
    ax, az = b[0] - a[0], b[1] - a[1]
    ln2 = ax * ax + az * az
    t = 0.0 if ln2 < 1e-12 else max(0.0, min(1.0, ((p[0] - a[0]) * ax + (p[1] - a[1]) * az) / ln2))
    return math.hypot(p[0] - (a[0] + ax * t), p[1] - (a[1] + az * t))


def _separated(pa, pb):
    """Trennachsen-Test für zwei konvexe Vielecke: True, wenn sie sich nicht schneiden."""
    for poly in (pa, pb):
        n = len(poly)
        for i in range(n):
            ex, ez = poly[(i + 1) % n][0] - poly[i][0], poly[(i + 1) % n][1] - poly[i][1]
            nx, nz = -ez, ex
            a = [q[0] * nx + q[1] * nz for q in pa]
            b = [q[0] * nx + q[1] * nz for q in pb]
            if max(a) < min(b) or max(b) < min(a):
                return True
    return False


def station_poly(s, L=None):
    """Grundfläche einer Station. Eier-Shop (Art "Shop"): die ganze Eier-Tribüne (tribuneOutline, konvex)."""
    if L is not None and s.get("kind") == "Shop" and L["lobby"].get("tribuneOutline"):
        return [(p["x"], p["z"]) for p in L["lobby"]["tribuneOutline"]]
    return station_corners(s)


def station_gap(sa, sb, L=None) -> float:
    """Kleinster Abstand der Grundflächen (0, wenn sie sich schneiden)."""
    pa, pb = station_poly(sa, L), station_poly(sb, L)
    if not _separated(pa, pb):
        return 0.0
    best = math.inf
    for p1, p2 in ((pa, pb), (pb, pa)):
        n = len(p2)
        for q in p1:
            for i in range(n):
                best = min(best, _seg_point(q, p2[i], p2[(i + 1) % n]))
    return best


# Design B: Mindestbreite der Felsrippe neben jeder Treppe (Studs)
RIB_MIN = 3.0


def check_tribune(mp: dict, L: dict) -> list[str]:
    """Eier-Tribüne: 4 Stufen = Zeitalter, je Stufe alle Plätze, Scheiben passen in ihr Feld (Bogen) und vor die
    nächste Stufe, Treppen passen hinter die Eier-Reihe, Spawn liegt nicht auf der Tribüne."""
    issues = []
    T = L["tribune"]
    tr = mp["lobby"]["tribune"]
    eg = mp["eggs"]
    if len(T["tiers"]) != len(mp["ages"]):
        issues.append(f"Tribüne hat {len(T['tiers'])} Stufen, aber {len(mp['ages'])} Zeitalter")
    slots_needed = sorted(int(c) for c in eg["cells"] if isinstance(c, (int, float)) and not isinstance(c, bool))
    if slots_needed != list(range(1, len(slots_needed) + 1)):
        issues.append(f"Eier-Felder unvollständig: {slots_needed}")
    cw = eg["cellWidth"]
    for k, tier in enumerate(T["tiers"]):
        for slot, s in T["slots"][k].items():
            units = cw["special"] if s["special"] else (cw.get("fossil", cw["egg"]) if s.get("fossil") else cw["egg"])
            cell = 2 * s["radius"] * math.sin(units * T["unit"] / 2)
            if s["footprint"] > cell - 2:
                issues.append(f"Stufe {k + 1} Platz {slot}: Scheibe {s['footprint']:.1f} zu breit für Feld {cell:.1f}")
            if s["radius"] - s["footprint"] / 2 < tier["front"] + 4:
                issues.append(f"Stufe {k + 1} Platz {slot}: kein Laufweg vor der Scheibe")
        steps = tier["rise"] * tr["stepDepth"]
        # Treppe hinauf auf diese Stufe steht auf der Stufe darunter (Stufe 1: auf dem Vorplatz)
        if k > 0:
            below = T["tiers"][k - 1]["back"] - T["tiers"][k - 1]["front"]
        else:
            amax = max(abs(a) for a in T["aisles"])
            below = tier["front"] - (T["center"]["z"] - T["plazaZ"]) / math.cos(amax)
        if steps > below - 4:
            issues.append(f"Treppe auf Stufe {k + 1} ({steps:g}) zu tief für die Stufe darunter")
        # Treppe hinauf auf diese Stufe: steht vor ihrer Vorderkante (Radius front - Treppentiefe .. front)
        aisle_w = 2 * (tier["front"] - steps) * math.sin(cw["aisle"] * T["unit"] / 2)
        # Design B: links und rechts der Treppe bleibt je eine Felsrippe (mindestens RIB_MIN breit)
        if tr["stairWidth"] > aisle_w - 2 * RIB_MIN:
            issues.append(f"Treppe {tr['stairWidth']:g} plus Felsrippen breiter als der Gang ({aisle_w:.1f}) auf Stufe {k + 1}")
    sx, sz = mp["spawn"]["pos"]
    if math.hypot(sx - T["center"]["x"], sz - T["center"]["z"]) > tr["front"] - 8:
        issues.append("Spawn zu nah an der Eier-Tribüne")
    return issues


def check(mp: dict, L: dict) -> list[str]:
    """Plausibilität des Bauplans. Rückgabe: Liste der Befunde (leer = alles gut)."""
    issues = []
    sc = mp["scale"]
    giant = sc["dinoGiantMeters"] * sc["studsPerMeter"]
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
    # Stationen am Boden: Grundflächen mit Abstand (Stationen auf der Tribüne, floorY > 0, zählen nicht)
    ground = [s for s in mp["stations"] if not s.get("floorY")]
    for i in range(len(ground)):
        for j in range(i + 1, len(ground)):
            gap = station_gap(ground[i], ground[j], L)
            if gap < STATION_GAP:
                issues.append(f"Stationen {ground[i]['id']} und {ground[j]['id']} nur {gap:.1f} auseinander "
                              f"(mindestens {STATION_GAP:g})")
    issues += check_tribune(mp, L)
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
