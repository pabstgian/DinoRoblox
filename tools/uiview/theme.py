"""theme.py - liest Theme.luau, Kit.Settings und Configs (Seltenheit, Variante, Icons) für uiview.

Quellen (nur gelesen): src/client/UI/Theme.luau, src/client/UI/Kit.luau, src/shared/Config/{Rarities,Variants,UiIcons}.luau.
Der Luau-Parser kommt aus tools/sim/luau_values.py (nur importiert, nicht geändert).
"""
from __future__ import annotations

import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools", "sim"))

from luau_values import LuauModule, Raw  # noqa: E402

_NUM = r"-?\d+(?:\.\d+)?"


def _nums(text):
    """Zahlen in der ersten Klammer (nicht die 3 aus "Color3")."""
    inner = text[text.find("(") + 1: text.rfind(")")] if "(" in text else text
    return [float(x) for x in re.findall(_NUM, inner)]


def conv(v):
    """Raw-Ausdrücke in Python-Werte: Color3 -> (r,g,b) 0..255, Enum.Font.X -> "X", Vector2 -> (x,y)."""
    if isinstance(v, Raw):
        t = v.text.strip()
        if t.startswith("Color3.fromRGB"):
            n = _nums(t)
            return (int(n[0]), int(n[1]), int(n[2]))
        if t.startswith("Color3.new"):
            n = _nums(t)
            return tuple(int(round(x * 255)) for x in n[:3])
        if t.startswith("Enum."):
            return t.split(".")[-1]
        if t.startswith("Vector2.new"):
            n = _nums(t)
            return (n[0], n[1])
        if t.startswith("UDim2"):
            return t
        return t
    if isinstance(v, dict):
        return {k: conv(x) for k, x in v.items()}
    if isinstance(v, list):
        return [conv(x) for x in v]
    return v


class Obj(dict):
    """dict mit Punkt-Zugriff (theme.colors.window)."""

    def __getattr__(self, k):
        try:
            return self[k]
        except KeyError as e:
            raise AttributeError(k) from e


def _obj(d):
    if isinstance(d, dict):
        return Obj({k: _obj(v) for k, v in d.items()})
    return d


def _rarities():
    """Seltenheiten aus Config/Rarities.luau (id, displayName, color, order) per Regex über die Einträge."""
    path = os.path.join(ROOT, "src", "shared", "Config", "Rarities.luau")
    text = open(path, encoding="utf-8").read()
    out = {}
    for m in re.finditer(r'id\s*=\s*"(\w+)"(.*?)(?=\n\t\{|\n\}|\nid\s*=)', text, re.S):
        rid, body = m.group(1), m.group(2)
        c = re.search(r"color\s*=\s*Color3\.fromRGB\(([^)]*)\)", body)
        name = re.search(r'displayName\s*=\s*"([^"]*)"', body)
        order = re.search(r"order\s*=\s*(\d+)", body)
        if c:
            r, g, b = (int(float(x)) for x in c.group(1).split(","))
            out[rid] = {"color": (r, g, b), "name": name.group(1) if name else rid,
                        "order": int(order.group(1)) if order else 0}
    return out


def _variants():
    path = os.path.join(ROOT, "src", "shared", "Config", "Variants.luau")
    text = open(path, encoding="utf-8").read()
    out = {}
    for m in re.finditer(r'id\s*=\s*"(\w+)"(.*?)(?=\n\t\{|\n\})', text, re.S):
        vid, body = m.group(1), m.group(2)
        c = re.search(r"color\s*=\s*Color3\.fromRGB\(([^)]*)\)", body)
        name = re.search(r'displayName\s*=\s*"([^"]*)"', body)
        if c:
            r, g, b = (int(float(x)) for x in c.group(1).split(","))
            out[vid] = {"color": (r, g, b), "name": name.group(1) if name else vid}
    return out


def parse_sequence(text: str):
    """ColorSequence.new({ColorSequenceKeypoint.new(t, Color3...), ...}) oder ColorSequence.new(c1, c2) -> [(t, rgb)]."""
    kps = re.findall(r"ColorSequenceKeypoint\.new\(\s*([\d.]+)\s*,\s*(Color3\.\w+\([^)]*\))\s*\)", text)
    if kps:
        return [(float(t), conv(Raw(c))) for t, c in kps]
    cols = re.findall(r"Color3\.\w+\([^)]*\)", text)
    if len(cols) >= 2:
        return [(0.0, conv(Raw(cols[0]))), (1.0, conv(Raw(cols[1])))]
    return [(0.0, (255, 255, 255)), (1.0, (255, 255, 255))]


def load():
    """Alle Stil-Werte als Obj: colors, font, textSize, textStroke, spacing, corner, strokeWidth, sizes, anim,
    layers, displayOrder, toastDisplayOrder, settings (Kit.Settings), rarities, variants, emoji, assetIds."""
    tm = LuauModule(os.path.join(ROOT, "src", "client", "UI", "Theme.luau"))
    km = LuauModule(os.path.join(ROOT, "src", "client", "UI", "Kit.luau"))
    im = LuauModule(os.path.join(ROOT, "src", "shared", "Config", "UiIcons.luau"))
    t = {}
    for key in ("colors", "font", "textSize", "textStroke", "spacing", "corner", "strokeWidth", "sizes", "anim",
                "layers", "displayOrder", "toastDisplayOrder"):
        t[key] = conv(tm.field("Theme", key))
    t["settings"] = conv(km.field("Kit", "Settings"))
    t["gradients"] = {k: parse_sequence(v.text if isinstance(v, Raw) else str(v))
                      for k, v in tm.field("Theme", "gradients").items()}
    t["emoji"] = conv(im.field("UiIcons", "emoji"))
    t["assetIds"] = conv(im.field("UiIcons", "assetIds"))
    t["rarities"] = _rarities()
    t["variants"] = _variants()
    return _obj(t)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    th = load()
    print("window", th.colors.window, "font", th.font.title, "header", th.sizes.headerHeight)
    print("rarities", {k: v["color"] for k, v in th.rarities.items()})
    print("variants", list(th.variants))
    print("emoji", len(th.emoji), th.emoji.get("shop"))
