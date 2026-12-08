"""theme.py (neu) - liest src/client/UIStyle/Theme.luau per Regex und bildet die Helfer nach.

Gelesen werden die Tabellen `Theme.<name> = { ... }` mit Werten der Form hex("#RRGGBB"), pair("#a", "#b"),
rarity(...), variant(...), Zahlen, Texte, Enum.Font.X und einfache Listen. Die Funktionen unten (computeScale,
shade, cardColors, abbreviate ...) sind 1:1 aus Theme.luau übertragen.
"""
from __future__ import annotations

import colorsys
import math
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
THEME_PATH = os.path.join(ROOT, "src", "client", "UIStyle", "Theme.luau")


def hex_rgb(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


_STR = r'"([^"]*)"'


def _value(raw):
    raw = raw.strip().rstrip(",").strip()
    raw = re.sub(r"\s*::.*$", "", raw)
    m = re.fullmatch(r'hex\("(#[0-9A-Fa-f]{6})"\)', raw)
    if m:
        return hex_rgb(m.group(1))
    m = re.fullmatch(r'pair\("(#[0-9A-Fa-f]{6})",\s*"(#[0-9A-Fa-f]{6})"\)', raw)
    if m:
        return {"top": hex_rgb(m.group(1)), "bottom": hex_rgb(m.group(2))}
    m = re.fullmatch(r'rarity\(' + _STR + r',\s*' + _STR + r',\s*(\d+),\s*"(#[0-9A-Fa-f]{6})",\s*' + _STR + r'\)', raw)
    if m:
        return {"id": m.group(1), "name": m.group(2), "order": int(m.group(3)), "color": hex_rgb(m.group(4)),
                "effect": m.group(5)}
    m = re.fullmatch(r'variant\(' + _STR + r',\s*' + _STR + r',\s*"(#[0-9A-Fa-f]{6})",\s*"(#[0-9A-Fa-f]{6})",\s*'
                     + _STR + r'\)', raw)
    if m:
        return {"id": m.group(1), "name": m.group(2), "color": hex_rgb(m.group(3)), "tint": hex_rgb(m.group(4)),
                "symbol": m.group(5)}
    m = re.fullmatch(r"Enum\.Font\.(\w+)", raw)
    if m:
        return m.group(1)
    m = re.fullmatch(r"-?\d+(\.\d+)?", raw)
    if m:
        return float(raw) if "." in raw else int(raw)
    m = re.fullmatch(_STR, raw)
    if m:
        return m.group(1)
    if raw in ("true", "false"):
        return raw == "true"
    return raw


def load(path=THEME_PATH):
    src = open(path, encoding="utf-8").read()
    # Kommentare am Zeilenende weg (nicht in Texten: Texte enthalten hier kein "--")
    lines = [re.sub(r"\s--.*$", "", ln) for ln in src.splitlines()]
    th = {}
    i = 0
    while i < len(lines):
        ln = lines[i]
        m = re.match(r"^Theme\.(\w+)\s*=\s*\{(.*)$", ln)
        if not m:
            i += 1
            continue
        name, rest = m.group(1), m.group(2)
        # einzeilige Liste: Theme.x = { "a", "b" }
        if "}" in rest and "=" not in rest:
            th[name] = [x.strip().strip('"') for x in rest.split("}")[0].split(",") if x.strip()]
            i += 1
            continue
        table = {}
        items = []
        i += 1
        while i < len(lines) and not re.match(r"^\}", lines[i]):
            row = lines[i].strip()
            i += 1
            if not row:
                continue
            km = re.match(r"^(\w+)\s*=\s*(.+)$", row)
            if km:
                table[km.group(1)] = _value(km.group(2))
            elif row.startswith('"'):
                items.append(row.rstrip(",").strip('"'))
        th[name] = items if items and not table else table
        i += 1
    return th


TH = load()


# ---------------------------------------------------------------------------- Helfer wie in Theme.luau
def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def shade(c, f):
    if f <= 1:
        return tuple(int(round(v * f)) for v in c)
    return lerp(c, (255, 255, 255), min(max(f - 1, 0), 1))


def lip_color(p):
    return shade(p["bottom"], TH["candy"]["lipFactor"])


def compute_scale(screen_w, screen_h, touch):
    d = TH["device"]
    if screen_h < 1:
        return 1.0
    if touch:
        return min(max(screen_h / d["touchTargetHeight"], d["touchMinScale"]), d["touchMaxScale"])
    return min(max(screen_h / d["pcTargetHeight"], d["pcMinScale"]), d["pcMaxScale"])


def is_compact(vw, vh):
    d = TH["device"]
    return vw < d["compactWidth"] or vh < d["compactHeight"]


def rarity(rid):
    return TH["rarities"].get(rid) or TH["rarities"]["Common"]


def rarity_text_color(rid):
    if rid == "Secret":
        return TH["colors"]["white"]
    return lerp(rarity(rid)["color"], TH["colors"]["white"], TH["card"]["rarityTextLighten"])


def card_colors(rid):
    c = TH["card"]
    if rid == "Secret":
        return {"top": c["secretTop"], "bottom": c["secretBottom"]}
    base = rarity(rid)["color"]
    pb = TH["colors"]["panelBottom"]
    return {"top": lerp(base, pb, c["bgTopMix"]), "bottom": lerp(base, pb, c["bgBottomMix"])}


def variant(vid):
    if vid is None or vid == "None":
        return None
    return TH["variants"].get(vid)


def rainbow_sequence():
    out = []
    for i in range(7):
        r, g, b = colorsys.hsv_to_rgb(i / 6 % 1.0, 0.75, 1.0)
        out.append((i / 6, (int(r * 255), int(g * 255), int(b * 255))))
    return out


def text_stroke_for(size):
    s = TH["textStroke"]
    return min(max(size * s["factor"], s["min"]), s["max"])


def abbreviate(value):
    n = float(value or 0)
    if math.isnan(n) or math.isinf(n):
        return "0"
    sign = "-" if n < 0 else ""
    n = abs(n)
    if n < 1000:
        return sign + str(int(math.floor(n)))
    suffixes = TH["numberSuffixes"]
    idx = 0
    while n >= 1000 and idx < len(suffixes):
        n /= 1000
        idx += 1
    if n < 10:
        tenths = int(math.floor(n * 10 + 1e-9))
        text = str(tenths // 10) if tenths % 10 == 0 else f"{tenths // 10},{tenths % 10}"
    else:
        text = str(int(math.floor(n + 1e-9)))
    return sign + text + suffixes[idx - 1]


def integer(value):
    n = int(math.floor(abs(value or 0)))
    s = f"{n:,}".replace(",", "'")
    return ("-" if (value or 0) < 0 else "") + s


if __name__ == "__main__":
    import json
    print(json.dumps({k: (v if not isinstance(v, dict) else list(v)[:6]) for k, v in TH.items()}, ensure_ascii=False,
                     indent=1)[:3000])
    for v in (999, 1300, 1999, 10000, 12500, 5100000, 250000, 1000):
        print(v, abbreviate(v))
