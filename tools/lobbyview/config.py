"""config.py - liest die Luau-Configs (Lobby, Portale, Welten, Park, Arena, Bestenlisten, Modelle).

Nutzt tools/sim/luau_values.py (Luau-Tabellen-Parser). Ausdrücke wie rgb(...), Color3.fromRGB(...),
Vector3.new(...) und Verweise wie `Lobby.portalLook.Trias.color` werden hier aufgelöst.
"""
from __future__ import annotations

import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools", "sim"))

from luau_values import LuauModule, Raw  # noqa: E402

CFG = os.path.join(ROOT, "src", "shared", "Config")

_CALL = re.compile(r"^([A-Za-z_][\w.]*)\s*\((.*)\)$", re.S)


def _nums(args: str):
    out = []
    for a in args.split(","):
        a = a.strip()
        if not a:
            continue
        out.append(float(eval(a, {"__builtins__": {}}, {"math": __import__("math")})))  # nur Zahlen/Rechnungen
    return tuple(out)


def resolve(v, root_name: str | None = None, root: dict | None = None, _depth: int = 0):
    if isinstance(v, dict):
        return {k: resolve(x, root_name, root, _depth) for k, x in v.items()}
    if isinstance(v, list):
        return [resolve(x, root_name, root, _depth) for x in v]
    if isinstance(v, Raw):
        text = v.text.strip()
        m = _CALL.match(text)
        if m:
            fn, args = m.group(1), m.group(2)
            if fn in ("rgb", "Color3.fromRGB"):
                return _nums(args)
            if fn == "Color3.new":
                return tuple(x * 255 for x in _nums(args))
            if fn in ("Vector3.new", "Vector2.new"):
                return _nums(args)
            if fn == "Color3.fromHSV":
                import colorsys
                h, s, val = _nums(args)
                r, g, b = colorsys.hsv_to_rgb(h, s, val)
                return (r * 255, g * 255, b * 255)
        if text.startswith("Enum."):
            return text.split(".")[-1]
        if re.fullmatch(r"[\d.\s()+\-*/]*math\.pi[\d.\s()+\-*/]*|[\d.\s()+\-*/]*math\.pi[\d.\s()+\-*/]*(?:math\.pi[\d.\s()+\-*/]*)*", text):
            import math
            return float(eval(text, {"__builtins__": {}}, {"math": math}))
        if root_name and root is not None and text.startswith(root_name + ".") and _depth < 8:
            cur = root
            for key in text[len(root_name) + 1:].split("."):
                if isinstance(cur, dict) and key in cur:
                    cur = cur[key]
                else:
                    return text
            return resolve(cur, root_name, root, _depth + 1)
        return text
    return v


def load_module_fields(path: str, module_name: str) -> dict:
    """Alle Zuweisungen `Module.name = ...` auf oberster Ebene."""
    mod = LuauModule(path)
    names = []
    for m in re.finditer(r"^" + re.escape(module_name) + r"\.(\w+)\s*=(?!=)", mod.text, re.M):
        if m.group(1) not in names:
            names.append(m.group(1))
    raw = {}
    for n in names:
        try:
            raw[n] = mod.field(module_name, n)
        except Exception:  # pragma: no cover - unparsbare Zuweisung (Funktion o. ä.)
            pass
    return resolve(raw, module_name, raw)


def load_return_table(path: str):
    mod = LuauModule(path)
    m = re.search(r"^return\s*\{", mod.text, re.M)
    if not m:
        raise ValueError(f"kein 'return {{' in {path}")
    return resolve(mod._parse_at(m.end() - 1))


def round_threshold(value: float) -> float:
    """Wie Worlds.roundThreshold: auf 2 gültige Stellen (135 -> 140, 1'234 -> 1'200)."""
    if value <= 0:
        return 0
    digits = int(math.floor(math.log10(value) + 1e-9))
    step = 10 ** max(digits - 1, 0)
    return math.floor(value / step + 0.5) * step


def stage_thresholds(worlds: dict) -> dict:
    """Welle C 08.12.2026: Worlds.thresholds gibt es nicht mehr. Schwelle wie Worlds.getThreshold(id, 0) =
    share × Luck.capFor(0) × F(0) (F(0) = 1), gerundet; je Etappen-ID und je Welt-ID (= ihre Etappe I)."""
    try:
        cap = float(load_module_fields(os.path.join(CFG, "Luck.luau"), "Luck").get("maxEarnedLuck", 0))
    except Exception:  # pragma: no cover - Luck.luau nicht lesbar
        cap = 0.0
    start = worlds.get("startStage")
    out = {}
    for st in worlds.get("stages") or []:
        share = float(st.get("share", 0) or 0)
        thr = 0 if st.get("id") == start or share <= 0 else round_threshold(share * cap)
        out[st["id"]] = thr
        if st.get("stage") == 1:
            out[st["world"]] = thr
    return out


def load_all() -> dict:
    lobby = load_module_fields(os.path.join(CFG, "Lobby.luau"), "Lobby")
    portals_mod = LuauModule(os.path.join(CFG, "Portals.luau"))
    portals = {p["id"]: p for p in resolve(portals_mod.local("list"))}

    worlds = None
    wpath = os.path.join(CFG, "Worlds.luau")
    if os.path.exists(wpath):
        worlds = load_module_fields(wpath, "Worlds")
        worlds["thresholds"] = stage_thresholds(worlds)

    lb_mod = LuauModule(os.path.join(CFG, "Leaderboards.luau"))
    boards = resolve(lb_mod.local("list"))

    park = load_module_fields(os.path.join(CFG, "Park.luau"), "Park")
    lay = park["layout"]
    park["plotWidth"] = lay["slotColumns"] * lay["cell"] + 2 * lay["sideMargin"]
    park["plotDepth"] = lay["slotRows"] * lay["cell"] + lay["backMargin"] + lay["frontAisle"]
    park["slotCount"] = lay["slotColumns"] * lay["slotRows"]

    rar_mod = LuauModule(os.path.join(CFG, "Rarities.luau"))
    rarities = resolve(rar_mod.local("list"))

    sizes = load_module_fields(os.path.join(CFG, "ModelSizes.luau"), "ModelSizes")

    bset = load_module_fields(os.path.join(ROOT, "src", "client", "Controllers", "BattleUIController", "Settings.luau"),
                              "Settings")

    stats_mod = LuauModule(os.path.join(ROOT, "src", "shared", "Data", "DinoStats.luau"))
    try:
        stats = resolve(stats_mod.local("DinoStats"))
    except Exception:
        stats = {}

    return {
        "lobby": lobby,
        "portals": portals,
        "worlds": worlds,
        "boards": boards,
        "park": park,
        "rarities": rarities,
        "modelSizes": sizes,
        "battle": bset,
        "dinoStats": stats,
    }


_model_cache: dict = {}


def load_model(model_id: str):
    """ModelData/Dinos/<Id>.luau oder Hybrids/<Id>.luau (None, falls nicht vorhanden)."""
    if model_id in _model_cache:
        return _model_cache[model_id]
    result = None
    for folder in ("Dinos", "Hybrids", "Fantasy"):
        p = os.path.join(ROOT, "src", "shared", "ModelData", folder, model_id + ".luau")
        if os.path.exists(p):
            result = _parse_model(p)
            break
    _model_cache[model_id] = result
    return result


def _parse_model(path: str):
    """Schneller Zeilen-Parser für das Modell-Format (docs/modelle.md)."""
    text = open(path, encoding="utf-8").read()
    pal = {}
    joints = []
    parts = []
    size = None
    m = re.search(r"size\s*=\s*\{\s*([-\d.e]+),\s*([-\d.e]+),\s*([-\d.e]+)\s*\}", text)
    if m:
        size = tuple(float(m.group(i)) for i in (1, 2, 3))
    pm = re.search(r"palette\s*=\s*\{(.*?)\n\t\},", text, re.S)
    if pm:
        for role, a, b, c in re.findall(r"(\w+)\s*=\s*\{\s*([-\d.e]+),\s*([-\d.e]+),\s*([-\d.e]+)\s*\}", pm.group(1)):
            pal[role] = (float(a) * 255, float(b) * 255, float(c) * 255)
    for name, parent, x, y, z in re.findall(
            r'\{\s*"(\w+)",\s*"(\w*)",\s*([-\d.e]+),\s*([-\d.e]+),\s*([-\d.e]+)\s*\},', text):
        joints.append((name, parent, float(x), float(y), float(z)))
    part_re = re.compile(
        r'\{\s*"([^"]+)",\s*"(\w+)",\s*"(\w+)",\s*"([BWP])",\s*(\d+),\s*'
        r'\{\s*([-\d.e]+),\s*([-\d.e]+),\s*([-\d.e]+)\s*\},\s*'
        r'\{\s*([-\d.e]+),\s*([-\d.e]+),\s*([-\d.e]+)\s*\}'
        r'(?:,\s*\{\s*([-\d.e]+),\s*([-\d.e]+),\s*([-\d.e]+),\s*([-\d.e]+)\s*\})?'
        r'(?:,\s*mat\s*=\s*"(\w+)")?\s*\},')
    for g in part_re.findall(text):
        quat = None
        if g[11] != "":
            quat = (float(g[11]), float(g[12]), float(g[13]), float(g[14]))
        parts.append(dict(name=g[0], joint=g[1], role=g[2], shape=g[3], lod=int(g[4]),
                          size=(float(g[5]), float(g[6]), float(g[7])),
                          pos=(float(g[8]), float(g[9]), float(g[10])), quat=quat, mat=g[15] or None))
    return dict(size=size, palette=pal, joints=joints, parts=parts)
