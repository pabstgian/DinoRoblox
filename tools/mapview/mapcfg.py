"""mapcfg.py - liest Config/Map.luau (und Leaderboards) für den Map-Renderer.

Nutzt den Luau-Tabellen-Parser aus tools/sim/luau_values.py (nur gelesen). Ausdrücke wie hex("#RRGGBB"),
rgb(...), Color3.fromRGB(...) und Vector3.new(...) werden hier aufgelöst. Funktionen in Map.luau werden nicht
gelesen; ihr Python-Port steht in layout.py.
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
        if a:
            out.append(float(eval(a, {"__builtins__": {}}, {"math": math})))  # nur Zahlen/Rechnungen
    return tuple(out)


def _hex(text: str):
    t = text.strip().strip('"').strip("'").lstrip("#")
    return (int(t[0:2], 16), int(t[2:4], 16), int(t[4:6], 16))


def resolve(v):
    if isinstance(v, dict):
        return {k: resolve(x) for k, x in v.items()}
    if isinstance(v, list):
        return [resolve(x) for x in v]
    if isinstance(v, Raw):
        text = v.text.strip()
        m = _CALL.match(text)
        if m:
            fn, args = m.group(1), m.group(2)
            if fn in ("hex", "Color3.fromHex"):
                return _hex(args)
            if fn in ("rgb", "Color3.fromRGB"):
                return _nums(args)
            if fn == "Color3.new":
                return tuple(x * 255 for x in _nums(args))
            if fn in ("Vector3.new", "Vector2.new"):
                return _nums(args)
        if text.startswith("Enum."):
            return text.split(".")[-1]
        return text
    return v


def load_fields(path: str, module_name: str) -> dict:
    """Alle Zuweisungen `Module.name = ...` auf oberster Ebene (Funktionen werden übersprungen)."""
    mod = LuauModule(path)
    out = {}
    for m in re.finditer(r"^" + re.escape(module_name) + r"\.(\w+)\s*=(?!=)", mod.text, re.M):
        name = m.group(1)
        if name in out:
            continue
        try:
            out[name] = resolve(mod.field(module_name, name))
        except Exception:  # pragma: no cover - Funktion o. ä.
            pass
    return out


def load_all() -> dict:
    mp = load_fields(os.path.join(CFG, "Map.luau"), "Map")
    lb = LuauModule(os.path.join(CFG, "Leaderboards.luau"))
    boards = resolve(lb.local("list")) if hasattr(lb, "local") else []
    return {"map": mp, "boards": boards}


def fill(template: str, values: dict) -> str:
    return re.sub(r"\{(\w+)\}", lambda m: str(values.get(m.group(1), "{" + m.group(1) + "}")), template)
