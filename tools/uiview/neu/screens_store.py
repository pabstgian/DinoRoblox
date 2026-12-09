"""screens_store.py - Bilder der Store-Fenster (Agent STORE, Neubau Phase 2) ohne Roblox Studio.

Nachbau (gleiche Masse, Farben, Texte, Reihenfolge) von:
  vorschau_<Ei>  src/client/Controllers/EggPreviewController.luau (Eier-Vorschau in der Welt)
  store          MenuController/Windows/Shop.luau (Reiter "Angebote", Banner)
  eier           MenuController/Windows/Shop.luau + MenuController/EggShop.luau (Reiter "Eier")
  ei_fenster     EggShop-Ei-Fenster (Chancen, Inhalt, Kaufen)
  saisonpass     MenuController/Windows/SeasonPass.luau

Aufruf (im Projektordner, Pillow-venv):
    python -I -B tools/uiview/neu/screens_store.py --out <Ordner>
    python -I -B tools/uiview/neu/screens_store.py vorschau_Kreide_2 --device phone --out <Ordner>
    python -I -B tools/uiview/neu/screens_store.py --list

Daten: Config/Eggs.luau, Data/DinoStats.luau, Config/Dinos.luau, Config/Monetization.luau über
tools/sim/luau_values.py (nur gelesen). Beispiel-Zustände (Kontostand, Besitz) stehen unten in DEMO.
"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

import neu  # noqa: E402  (setzt sys.path, Schriften, Ctx, render)
import assets  # noqa: E402
import theme as TH  # noqa: E402
from kit import Kit, U, off, sc  # noqa: E402

sys.path.insert(0, os.path.join(TH.ROOT, "tools", "sim"))
from luau_values import LuauModule  # noqa: E402

T = TH.TH
S = T["sizes"]
C = T["colors"]
CFG = os.path.join(TH.ROOT, "src", "shared", "Config")
DATA = os.path.join(TH.ROOT, "src", "shared", "Data")


# ---------------------------------------------------------------------------- Daten (Config, nur gelesen)
_cache = {}


def _eggs_module():
    if "eggs" not in _cache:
        _cache["eggs"] = LuauModule(os.path.join(CFG, "Eggs.luau"))
    return _cache["eggs"]


def eggs():
    """Nachbau der Schleife in Config/Eggs.luau: id -> Info (wie EggInfo)."""
    if "egglist" in _cache:
        return _cache["egglist"]
    m = _eggs_module()
    order = m.field("Eggs", "ageOrder")
    kinds = m.field("Eggs", "kindsPerTier")
    names = m.field("Eggs", "names")
    prices = m.field("Eggs", "prices")
    steps = m.field("Eggs", "unlockStepBySlot")
    luck = m.field("Eggs", "luckMultiplierBySlot")
    caps = m.field("Eggs", "capMultiplierBySlot")
    pools = m.local("pools")
    palette = m.local("palette")
    out = {}
    for age in order:
        for slot, kind in enumerate(kinds, start=1):
            cols = palette[age][slot - 1]
            out[f"{age}_{slot}"] = {
                "id": f"{age}_{slot}", "age": age, "slot": slot, "kind": kind, "displayName": names[age][slot - 1],
                "color": TH.hex_rgb(cols[0]), "accent": TH.hex_rgb(cols[1]),
                "currency": "Coins" if kind == "Coins" else "Fossils", "price": prices[age][slot - 1],
                "pool": list(pools[age][slot - 1]), "unlockStep": steps[slot - 1], "luckMultiplier": luck[slot - 1],
                "capMultiplier": caps[slot - 1], "allowSecret": kind == "Special",
            }
    _cache["egglist"] = out
    return out


def rarity_plan():
    return _eggs_module().field("Eggs", "rarityPlan")


def dino_stats():
    if "stats" not in _cache:
        try:
            _cache["stats"] = LuauModule(os.path.join(DATA, "DinoStats.luau")).local("DinoStats")
        except Exception:  # Ersatz: Eggs.rarityPlan (DinoStats hat laut audit dieselben Seltenheiten)
            _cache["stats"] = {}
    return _cache["stats"]


def dino_names():
    if "names" not in _cache:
        lst = LuauModule(os.path.join(CFG, "Dinos.luau")).local("list")
        _cache["names"] = {d["id"]: d["displayName"] for d in lst}
    return _cache["names"]


def rarity_of(dino_id):
    st = dino_stats().get(dino_id)
    if isinstance(st, dict) and st.get("rarity") in T["rarities"]:
        return st["rarity"]
    return rarity_plan().get(dino_id, "Common")


def species_of(egg_id):
    """EggPreviewController.speciesOf: Gewöhnlich -> Secret, gleich: Name. Secret nur im Spezial-Ei."""
    info = eggs()[egg_id]
    allowed = info["kind"] == "Special" or info["allowSecret"]
    out = []
    for did in info["pool"]:
        r = rarity_of(did)
        if r != "Secret" or allowed:
            out.append({"dinoId": did, "name": dino_names().get(did, did), "rarity": r})
    out.sort(key=lambda s: (TH.rarity(s["rarity"])["order"], s["name"]))
    return out


# ---------------------------------------------------------------------------- Eier-Vorschau
PV = {  # EggPreviewController SETTINGS
    "card": (100, 124), "cardCompact": (62, 76), "columns": 3, "columnsCompact": 6, "columnsMinCompact": 4, "gap": 8,
    "gapCompact": 4,
    "header": 54, "headerCompact": 40, "icon": 70, "iconCompact": 50, "iconOverhang": 14, "iconOverhangCompact": 10,
    "priceReserve": 104, "priceReserveCompact": 84, "pad": 10, "padCompact": 6, "lockHeight": 44,
    "lockHeightCompact": 26, "marginRight": 16, "marginRightCompact": 8, "marginTop": 70, "marginTopCompact": 2,
    "bottomReserve": 70, "bottomReserveCompact": 96, "chancePlaceholder": "?%",
    "kindRibbon": {"Coins": "MÜNZEN-EI", "Fossils": "FOSSIL-EI", "Special": "SPEZIAL-EI"}, "lockedTitle": "Gesperrt",
}

# WorldLock-Texte (src/client/UI/WorldLock.luau texts), für den Sperr-Streifen
WL = {"eggTrainer": "Besiege Trainer {step} in {age}", "eggBoss": "Besiege den Boss von {age}",
      "eggAge": "Erst nach dem {prev}-Boss"}


def egg_lock_text(info):
    if info["unlockStep"] >= 4:
        return WL["eggBoss"].format(age=info["age"])
    return WL["eggTrainer"].format(step=info["unlockStep"], age=info["age"])


def build_preview(ctx, egg_id, locked):
    kit = Kit(ctx)
    info = eggs()[egg_id]
    lst = species_of(egg_id)
    vw, vh = ctx.viewport
    c = TH.is_compact(vw, vh)
    special = info["kind"] == "Special"
    # eigenes ScreenGui "EggPreview" (DisplayOrder hud + 1), gleiche Skalierung wie Kit.screen
    import gui as G
    g = G.Inst("ScreenGui", {"Name": "EggPreview", "DisplayOrder": T["displayOrder"]["hud"] + 1})
    ctx.guis.append(g)
    s = ctx.scale
    root = G.Inst("Frame", {"Name": "Root", "Size": sc(1 / s, 1 / s), "BackgroundTransparency": 1}, g)
    G.Inst("UIScale", {"Name": "DeviceScale", "Scale": s}, root)

    card = PV["cardCompact"] if c else PV["card"]
    min_cols = PV["columnsMinCompact"] if c else PV["columns"]
    max_cols = min(max(len(lst), min_cols), PV["columnsCompact"] if c else PV["columns"])
    gap = PV["gapCompact"] if c else PV["gap"]
    pad = PV["padCompact"] if c else PV["pad"]
    header_h = PV["headerCompact"] if c else PV["header"]
    icon_size = PV["iconCompact"] if c else PV["icon"]
    overhang = PV["iconOverhangCompact"] if c else PV["iconOverhang"]
    lock_h = ((PV["lockHeightCompact"] if c else PV["lockHeight"]) + pad) if locked else 0
    rows = max(1, -(-len(lst) // max_cols))
    grid_w = max_cols * card[0] + (max_cols - 1) * gap
    grid_h = rows * card[1] + (rows - 1) * gap + 8
    width = grid_w + 2 * pad + 6
    want_h = header_h + pad + lock_h + grid_h + pad
    margin_right = PV["marginRightCompact"] if c else PV["marginRight"]
    top = (PV["marginTopCompact"] if c else PV["marginTop"]) + overhang
    bottom = PV["bottomReserveCompact"] if c else PV["bottomReserve"]
    max_h = max(header_h + pad + lock_h + card[1] + pad, vh - top - bottom)
    height = min(want_h, max_h)

    if c:
        holder = kit.new("Frame", {"Name": "Preview", "AnchorPoint": (1, 0), "Position": U(1, -margin_right, 0, top),
                                   "Size": off(width, height), "ZIndex": 2}, root)
    else:
        centre = top + (vh - top - bottom) / 2
        holder = kit.new("Frame", {"Name": "Preview", "AnchorPoint": (1, 0.5),
                                   "Position": U(1, -margin_right, 0, max(top + height / 2, centre)),
                                   "Size": off(width, height), "ZIndex": 2}, root)
    shell = kit.new("Frame", {"Name": "Shell", "Size": sc(1, 1), "BackgroundColor3": C["white"],
                              "BackgroundTransparency": 0, "ZIndex": 2, "corner": T["corner"]["panel"],
                              "stroke": {"color": C["outline"], "thickness": T["stroke"]["panel"]},
                              "gradient": {"top": C["panelTop"], "bottom": C["panelBottom"]}}, holder)
    if special:  # zweiter Rand mit Regenbogen (Fx.rainbow, Standbild)
        st = G.Inst("UIStroke", {"Name": "Special", "Color": C["white"], "Thickness": 3}, shell)
        G.Inst("UIGradient", {"Name": "Rainbow", "Color": TH.rainbow_sequence(), "Rotation": 35}, st)
    fam = T["families"]["progress"] if special else T["families"]["economy"]
    header = kit.new("Frame", {"Name": "Header", "Size": U(1, 0, 0, header_h), "BackgroundColor3": C["white"],
                               "BackgroundTransparency": 0, "ZIndex": 3, "corner": T["corner"]["panel"],
                               "gradient": fam}, shell)
    kit.new("Frame", {"Name": "Square", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, T["corner"]["panel"]),
                      "BackgroundColor3": fam["bottom"], "BackgroundTransparency": 0, "ZIndex": 3}, header)
    kit.new("Frame", {"Name": "Divider", "AnchorPoint": (0, 1), "Position": U(0, 0, 1, 2), "Size": U(1, 0, 0, 3),
                      "BackgroundColor3": C["outline"], "BackgroundTransparency": 0, "ZIndex": 5}, header)
    kit.studs(shell, width, height, T["studs"]["transparency"], 2)
    kit.studs(header, width, header_h, T["studs"]["headerTransparency"], 4)
    title_x = icon_size - overhang + (6 if c else 10)
    price_w = PV["priceReserveCompact"] if c else PV["priceReserve"]
    t = kit.text({"Name": "Title", "text": info["displayName"], "font": "title",
                  "size": T["textSize"]["large"] + 2, "align": "Left", "TextScaled": True, "ZIndex": 6,
                  "Position": off(title_x, 0), "Size": U(1, -title_x - price_w - pad - 6, 1, -2)}, header)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": T["textSize"]["body"] + 3 if c else T["textSize"]["large"] + 2,
                                    "MinTextSize": 11}, t)
    price = kit.new("Frame", {"Name": "Price", "AnchorPoint": (1, 0.5), "Position": U(1, -pad, 0.5, 0),
                              "Size": off(0, 28 if c else 34), "AutomaticSize": "X", "BackgroundColor3": C["white"],
                              "BackgroundTransparency": 0, "ZIndex": 6, "corner": 999,
                              "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                              "gradient": {"top": C["panelTop"], "bottom": C["field"]},
                              "list": {"dir": "H", "gap": 4, "va": "Center"}, "pad": {"l": 6, "r": 10}}, header)
    kit.icon("coins" if info["currency"] == "Coins" else "currency", 22 if c else 26, price,
             {"Name": "CurrencyIcon", "LayoutOrder": 1, "ZIndex": 7})
    kit.text({"Name": "Value", "text": TH.abbreviate(info["price"]), "font": "number",
              "size": T["textSize"]["body"] if c else T["textSize"]["body"] + 3, "Size": U(0, 0, 1, 0),
              "AutomaticSize": "X", "LayoutOrder": 2, "ZIndex": 7}, price)
    # Ei-Icon (schräg) mit Band
    ih = kit.new("Frame", {"Name": "IconHolder", "ZIndex": 8, "Size": off(icon_size, icon_size),
                           "Position": off(-overhang, -overhang)}, holder)
    circle = kit.new("Frame", {"Name": "Egg", "Size": sc(1, 1), "Rotation": S["headerIconTilt"],
                               "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 8, "corner": 999,
                               "stroke": {"color": C["level"] if special else C["outline"],
                                          "thickness": T["stroke"]["panel"] if special else T["stroke"]["button"]},
                               "gradient": {"top": TH.lerp(C["white"], info["color"], 0.45), "bottom": info["accent"]}},
                     ih)
    kit.icon("\U0001F95A", 40, circle, {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.48), "Size": sc(0.72, 0.72),
                                       "ZIndex": 9})
    rib_pair = T["buttons"]["amber"] if special else (T["buttons"]["confirm"] if info["currency"] == "Coins"
                                                       else T["buttons"]["info"])
    rib = kit.new("Frame", {"Name": "Ribbon", "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 1, -2),
                            "Size": U(1, 14 if c else 22, 0, 16 if c else 20), "BackgroundColor3": C["white"],
                            "BackgroundTransparency": 0, "ZIndex": 10, "corner": 999,
                            "stroke": {"color": C["outline"], "thickness": 2}, "gradient": rib_pair}, ih)
    rt = kit.text({"Name": "Text", "text": PV["kindRibbon"][info["kind"]], "font": "title", "size": T["textSize"]["tiny"],
                   "Size": U(1, -6, 1, 0), "Position": off(3, 0), "TextScaled": True, "ZIndex": 11}, rib)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": T["textSize"]["small"], "MinTextSize": 7}, rt)

    y = header_h + pad
    if locked:
        h = PV["lockHeightCompact"] if c else PV["lockHeight"]
        lock = kit.new("Frame", {"Name": "Lock", "Position": off(pad, y), "Size": U(1, -2 * pad, 0, h),
                                 "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 4,
                                 "corner": T["corner"]["field"],
                                 "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                                 "gradient": T["buttons"]["deny"]}, shell)
        kit.icon("lock", 26, lock, {"AnchorPoint": (0, 0.5), "Position": U(0, 6, 0.5, 0), "ZIndex": 5})
        lt = kit.text({"Name": "Text", "text": f"{PV['lockedTitle']}: {egg_lock_text(info)}",
                       "size": T["textSize"]["small"] + 1, "align": "Left", "Position": off(36, 2),
                       "Size": U(1, -42, 1, -4), "TextWrapped": True, "TextScaled": True, "ZIndex": 5}, lock)
        G.Inst("UITextSizeConstraint", {"MaxTextSize": T["textSize"]["small"] + 1, "MinTextSize": 9}, lt)
        y += h + pad
    grid = kit.new("ScrollingFrame", {"Name": "Dinos", "Position": off(pad, y - 4),
                                      "Size": U(1, -2 * pad, 1, -(y - 4) - pad + 4), "ZIndex": 4,
                                      "ClipsDescendants": True}, shell)
    # UIGridLayout (zentriert, LayoutOrder) als feste Positionen, Padding oben 4
    gw = width - 2 * pad
    gh = height - (y - 4) - pad + 4
    need = rows * card[1] + (rows - 1) * gap + 8
    if need > gh:  # Scrollleiste (VerticalScrollBarInset): Breite ohne Leiste
        gw -= 6
        G.Inst("Frame", {"Name": "ScrollBar", "AnchorPoint": (1, 0), "Position": U(1, -1, 0, 2),
                         "Size": U(0, 6, 0, max(24, (gh - 4) * gh / need)), "BackgroundColor3": C["fieldStroke"],
                         "BackgroundTransparency": 0, "ZIndex": 20}, grid)
    cols = max(1, int((gw + gap) // (card[0] + gap)))
    x0 = (gw - (cols * (card[0] + gap) - gap)) / 2
    for i, sp in enumerate(lst):
        r, col = divmod(i, cols)
        item = {"uid": f"{egg_id}_{sp['dinoId']}", "dinoId": sp["dinoId"], "name": sp["name"], "rarity": sp["rarity"]}
        h = kit.card({"parent": grid, "item": item, "size": card, "layoutOrder": i + 1,
                      "position": off(x0 + col * (card[0] + gap), 4 + r * (card[1] + gap)),
                      "image": assets.dino_image(sp["dinoId"]), "phase": (i * 0.37) % 1.3})
        rl = h["button"].find("Face").find("Rarity")
        rl["TextScaled"] = True
        G.Inst("UITextSizeConstraint", {"MaxTextSize": T["textSize"]["tiny"] + 1, "MinTextSize": 7}, rl)
        pill = kit.new("Frame", {"Name": "Chance", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.655),
                                 "Size": sc(0.64, 0.115), "BackgroundColor3": C["field"], "BackgroundTransparency": 0.1,
                                 "ZIndex": 12, "corner": 999, "stroke": {"color": C["outline"], "thickness": 2}},
                       h["button"])
        pt = kit.text({"Name": "Value", "text": PV["chancePlaceholder"], "font": "number", "size": T["textSize"]["small"],
                       "Size": sc(1, 1), "TextScaled": True, "ZIndex": 13}, pill)
        G.Inst("UITextSizeConstraint", {"MaxTextSize": T["textSize"]["small"], "MinTextSize": 8}, pt)
    ctx.notes.append(f"Ei {egg_id} ({info['displayName']}, {info['kind']}, {len(lst)} Arten, "
                     f"{'gesperrt' if locked else 'offen'}). Zieh-Chancen absichtlich leer ('?%', "
                     "EggPreviewController.chanceOf liefert später die Werte). Hintergrund: Lobby vom Spawn "
                     "(die Eier-Tribüne ist im Bild nicht nachgebaut).")


def _preview_spec(egg_id, locked):
    def build(ctx):
        build_preview(ctx, egg_id, locked)
    info = eggs()[egg_id]
    return {"title": f"Eier-Vorschau {info['displayName']} (EggPreviewController)", "build": build}


# ---------------------------------------------------------------------------- Formate (Config/Luck, alter Kit.fmt)
def fmt_dec(n, d=2):
    s = f"{n:.{d}f}"
    if "." in s:
        s = s.rstrip("0").rstrip(".")
    return s.replace(".", ",")


def fmt_mult(n):
    return "×" + fmt_dec(n)


def fmt_duration(s):
    s = max(0, int(s))
    h, m, sec = s // 3600, (s % 3600) // 60, s % 60
    return f"{h}:{m:02d}:{sec:02d}" if h > 0 else f"{m}:{sec:02d}"


def fmt_long(s):
    s = max(0, int(s))
    d, h, m = s // 86400, (s % 86400) // 3600, (s % 3600) // 60
    if d > 0:
        return f"{d} T {h} Std"
    if h > 0:
        return f"{h} Std {m} Min"
    return f"{max(m, 1)} Min"


def fmt_int(n):
    return TH.integer(n)


def fmt_percent(p):
    import math
    p = min(max(p, 0), 1) * 100
    if p == 0:
        return "0 %"
    if p >= 1:
        return fmt_dec(p, 1) + " %"
    return fmt_dec(p, min(max(math.ceil(-math.log10(p)) + 1, 2), 12)) + " %"


def fmt_large(n):
    for size, name in ((1e12, "Bio."), (1e9, "Mrd."), (1e6, "Mio.")):
        if n >= size * 0.9995:
            return fmt_dec(n / size, 2) + " " + name
    return fmt_int(round(n)) if n >= 1000 else fmt_dec(n, 2)


def fmt_one_in(p):
    if p <= 0:
        return "nie"
    if p >= 1:
        return "immer"
    return "1 zu " + fmt_large(1 / p)


# ---------------------------------------------------------------------------- Store-Bausteine (Parts.luau)
PARTS = {  # UIStyle/Screens/Store/Parts.luau SETTINGS
    "bannerHeight": 124, "bannerHeightCompact": 96, "bannerCorner": 16, "bannerStudsTransparency": 0.9,
    "bannerGlossTransparency": 0.82, "buyWidth": 168, "buyWidthCompact": 128, "buyHeight": 58, "buyHeightCompact": 46,
    "infoSize": 44, "infoSizeCompact": 38, "titleSize": 28, "titleSizeCompact": 21, "effectSize": 26,
    "effectSizeCompact": 19, "subtitleSize": 15, "subtitleSizeCompact": 12, "signText": "OP-WERT!",
    "ownedText": "Besitzt du", "sectionHeight": 34, "sectionHeightCompact": 28, "pillHeight": 36, "pillHeightCompact": 30,
}
TS = T["textSize"]


def robux(price):
    return "?" if not price or price <= 0 else TH.integer(price)


def p_pill(kit, c, o):
    """Parts.pill"""
    import gui as G
    h = o.get("height") or (PARTS["pillHeightCompact"] if c else PARTS["pillHeight"])
    z = o.get("zIndex", 2)
    w = o.get("width")
    props = {"Name": o.get("name", "Pill"), "Size": off(w or 0, h), "AutomaticSize": "None" if w else "X",
             "LayoutOrder": o.get("layoutOrder", 0), "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
             "ZIndex": z, "corner": 999, "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
             "list": {"dir": "H", "gap": 4, "ha": "Center" if w else "Left", "va": "Center"}, "pad": {"l": 6, "r": 12},
             "Visible": o.get("visible", True)}
    for k in ("position", "anchor"):
        if o.get(k) is not None:
            props["Position" if k == "position" else "AnchorPoint"] = o[k]
    frame = kit.new("Frame", props, o["parent"])
    G.Inst("UIGradient", {"Rotation": 90, "Color": [(0, (o.get("color") or {"top": C["panelTop"]})["top"]),
                                                     (1, (o.get("color") or {"bottom": C["field"]})["bottom"])]}, frame)
    if o.get("icon"):
        kit.icon(o["icon"], int(h * 0.78), frame, {"LayoutOrder": 1, "ZIndex": z + 1})
    kit.text({"Name": "Text", "text": o.get("text", ""), "font": "number", "size": int(h * 0.5), "Size": U(0, 0, 1, 0),
              "AutomaticSize": "X", "LayoutOrder": 2, "ZIndex": z + 1, "TextColor3": o.get("textColor") or C["text"]},
             frame)
    return frame


def p_section(kit, c, parent, sid, icon, title, order):
    h = PARTS["sectionHeightCompact"] if c else PARTS["sectionHeight"]
    frame = kit.new("Frame", {"Name": "Section_" + sid, "Size": U(1, -8, 0, h), "LayoutOrder": order,
                              "list": {"dir": "H", "gap": 6, "va": "Center"}, "pad": {"l": 6}}, parent)
    if icon:
        kit.icon(icon, h, frame, {"LayoutOrder": 1})
    kit.text({"Name": "Title", "text": title, "font": "title", "size": int(h * 0.78), "align": "Left",
              "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "LayoutOrder": 2}, frame)
    return frame


def p_strip(kit, parent, name, order):
    return kit.new("Frame", {"Name": name, "Size": U(1, -8, 0, 0), "AutomaticSize": "Y", "LayoutOrder": order,
                             "BackgroundColor3": C["field"], "BackgroundTransparency": 0.1, "corner": T["corner"]["field"],
                             "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]},
                             "pad": {"l": 10, "r": 10, "t": 8, "b": 8},
                             "list": {"dir": "H", "gap": 10, "va": "Center", "wraps": True}}, parent)


def p_line(kit, parent, text, order, o=None):
    o = o or {}
    return kit.text({"Name": f"Line{order}", "text": text, "font": "title" if o.get("title") else "text",
                     "size": o.get("size", TS["body"]), "align": o.get("align", "Left"), "color": o.get("color"),
                     "Size": U(1, -4, 0, 0), "AutomaticSize": "Y", "TextWrapped": True, "LayoutOrder": order}, parent)


def _item_box(kit, parent, size, spec, order, z):
    box = kit.new("Frame", {"Name": f"Item{order}", "Size": off(size, size), "LayoutOrder": order,
                            "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": z,
                            "corner": T["corner"]["card"] + 2,
                            "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                            "gradient": {"top": C["white"], "bottom": TH.shade(spec.get("boxColor") or C["accent"], 1.45)}},
                  parent)
    has_amount = bool(spec.get("amount"))
    kit.icon(spec.get("icon") or "gift", int(size * (0.58 if has_amount else 0.72)), box,
             {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.4 if has_amount else 0.5), "ZIndex": z + 1})
    if has_amount:
        kit.text({"Name": "Amount", "text": spec["amount"], "font": "title", "size": int(size * 0.24),
                  "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -2), "Size": U(1, -6, 0, int(size * 0.3)),
                  "TextScaled": True, "ZIndex": z + 2}, box)
    return box


def p_banner(kit, c, o):
    """Parts.banner + setState(o['state'])."""
    import gui as G
    h = PARTS["bannerHeightCompact"] if c else PARTS["bannerHeight"]
    width = o.get("width", 760)
    z = 2
    frame = kit.new("Frame", {"Name": o.get("name", "Banner"), "Size": U(1, -8, 0, h), "LayoutOrder": o.get("layoutOrder", 0),
                              "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": z,
                              "corner": PARTS["bannerCorner"],
                              "stroke": {"color": C["outline"], "thickness": T["stroke"]["panel"]}}, o["parent"])
    if o.get("rainbow"):
        G.Inst("UIGradient", {"Name": "Fill", "Color": TH.rainbow_sequence(), "Rotation": 0}, frame)
    else:
        col = o.get("color") or T["buttons"]["info"]
        G.Inst("UIGradient", {"Name": "Fill", "Color": [(0, col["top"]), (1, col["bottom"])], "Rotation": 90}, frame)
    kit.studs(frame, width - 8, h, PARTS["bannerStudsTransparency"], z)
    gloss = kit.new("Frame", {"Name": "Gloss", "Position": off(6, 4), "Size": U(1, -12, 0.38, 0), "BackgroundColor3": C["white"],
                              "BackgroundTransparency": PARTS["bannerGlossTransparency"], "ZIndex": z,
                              "corner": PARTS["bannerCorner"] - 4}, frame)
    G.Inst("UIGradient", {"Rotation": 90, "Transparency": [(0, 0.0), (1, 1.0)]}, gloss)
    box = h - 28
    items = o.get("items") or [{"icon": "gift"}]
    row = kit.new("Frame", {"Name": "Items", "AnchorPoint": (0, 0.5), "Position": U(0, 14, 0.5, 0), "Size": off(0, box),
                            "AutomaticSize": "X", "ZIndex": z + 1, "list": {"dir": "H", "gap": 4, "va": "Center"}}, frame)
    for i, spec in enumerate(items, 1):
        if i > 1:
            kit.text({"Name": f"Plus{i}", "text": "+", "font": "title", "size": int(box * 0.42),
                      "Size": off(int(box * 0.3), box), "LayoutOrder": i * 2 - 1, "ZIndex": z + 2}, row)
        _item_box(kit, row, box, spec, i * 2, z + 2)
    items_w = len(items) * box + (len(items) - 1) * (int(box * 0.3) + 8)
    buy_w = PARTS["buyWidthCompact"] if c else PARTS["buyWidth"]
    buy_h = PARTS["buyHeightCompact"] if c else PARTS["buyHeight"]
    mode, mode_text = o.get("state", ("buy", None))
    owned_visible = mode in ("owned", "free")
    buy_text = o.get("buyText") or robux(o.get("price"))
    enabled = True
    if mode == "buy":
        buy_text = mode_text or buy_text
    elif not owned_visible:
        buy_text, enabled = mode_text or "–", False
    buy = kit.candy({"name": "Buy", "text": buy_text, "icon": "robux" if not o.get("buyText") else o.get("buyIcon"),
                     "color": "confirm", "size": (buy_w, buy_h), "anchor": (1, 0.5), "position": U(1, -14, 0.5, 0),
                     "parent": frame, "zIndex": z + 3, "enabled": enabled})
    buy["button"]["Visible"] = not owned_visible
    right = buy_w + 14
    if o.get("info"):
        s = PARTS["infoSizeCompact"] if c else PARTS["infoSize"]
        kit.candy({"name": "Odds", "text": "%", "color": "info", "round": True, "size": (s, s), "anchor": (1, 0.5),
                   "position": U(1, -(right + 8), 0.5, 0), "parent": frame, "zIndex": z + 3})
        right += s + 8
    owned = kit.new("Frame", {"Name": "Owned", "AnchorPoint": (1, 0.5), "Position": U(1, -14, 0.5, 0),
                              "Size": off(buy_w, buy_h - 6), "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
                              "ZIndex": z + 3, "Visible": owned_visible, "corner": 999,
                              "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                              "gradient": {"top": C["panelTop"], "bottom": C["field"]},
                              "list": {"dir": "H", "gap": 4, "ha": "Center", "va": "Center"}}, frame)
    kit.icon("check", int((buy_h - 6) * 0.6), owned, {"LayoutOrder": 1, "ZIndex": z + 4})
    kit.text({"Name": "Text", "text": (mode_text or ("Freigeschaltet" if mode == "free" else PARTS["ownedText"])),
              "font": "title", "size": TS["body"] if c else TS["body"] + 3, "Size": U(0, 0, 1, 0), "AutomaticSize": "X",
              "LayoutOrder": 2, "ZIndex": z + 4, "TextColor3": C["check"]}, owned)
    text_x = 14 + items_w + 14
    tsz = PARTS["titleSizeCompact"] if c else PARTS["titleSize"]
    esz = PARTS["effectSizeCompact"] if c else PARTS["effectSize"]
    ssz = PARTS["subtitleSizeCompact"] if c else PARTS["subtitleSize"]
    col = kit.new("Frame", {"Name": "Text", "Position": off(text_x, 8), "Size": U(1, -(text_x + right + 10), 1, -16),
                            "ZIndex": z + 1, "list": {"dir": "V", "gap": 0, "va": "Center"}}, frame)
    t = kit.text({"Name": "Title", "text": o.get("title", ""), "font": "title", "size": tsz, "align": "Left",
                  "Size": U(1, 0, 0, tsz + 4), "TextScaled": True, "LayoutOrder": 1, "ZIndex": z + 2}, col)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": tsz, "MinTextSize": 12}, t)
    effect = o.get("effect") or ""
    kit.text({"Name": "Effect", "text": effect, "font": "title", "size": esz, "align": "Left", "Size": U(1, 0, 0, esz + 4),
              "LayoutOrder": 2, "ZIndex": z + 2, "TextColor3": o.get("effectColor") or C["text"],
              "Visible": effect != ""}, col)
    sub = o.get("subtitle") or ""
    st = kit.text({"Name": "Subtitle", "text": sub, "size": ssz, "align": "Left", "Size": U(1, 0, 0, ssz * 2 + 4),
                   "TextWrapped": True, "TextScaled": True, "TextYAlignment": "Top", "LayoutOrder": 3, "ZIndex": z + 2,
                   "Visible": sub != ""}, col)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": ssz, "MinTextSize": 9}, st)
    if o.get("sign"):
        sign = kit.new("Frame", {"Name": "Sign", "AnchorPoint": (0.5, 0.5), "Position": U(0, text_x + 60, 0, 4),
                                 "Size": off(96, 24) if c else off(120, 30), "Rotation": -6, "BackgroundColor3": C["white"],
                                 "BackgroundTransparency": 0, "ZIndex": z + 5, "corner": 999,
                                 "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                                 "gradient": T["buttons"]["deny"]}, frame)
        kit.text({"Name": "Text", "text": o["sign"], "font": "title", "size": TS["body"] if c else TS["large"] - 4,
                  "Size": sc(1, 1), "ZIndex": z + 6}, sign)
    return frame


def p_sheet(kit, ctx, o):
    """Parts.sheet: Tafel im Band "dialogs" mit Scroll-Liste (offen)."""
    import gui as G
    p = kit.panel({"root": ctx.screen("dialogs"), "name": o.get("name", "Sheet"), "title": o.get("title", ""),
                   "icon": o.get("icon"), "family": o.get("family", "economy"), "size": o.get("size", (560, 420)),
                   "footer": o.get("footer")})
    lst = kit.scroll_list({"parent": p["body"], "gap": 4, "pad": {"l": 6, "r": 10, "t": 6, "b": 6}, "ha": "Left"})
    lst["BackgroundColor3"] = C["field"]
    lst["BackgroundTransparency"] = 0.15
    lst["ClipsDescendants"] = True
    G.Inst("UICorner", {"CornerRadius": (0, T["corner"]["field"])}, lst)
    G.Inst("UIStroke", {"Color": C["fieldStroke"], "Thickness": T["stroke"]["field"]}, lst)
    p["list"] = lst
    return p


def p_odds_table(kit, parent, rows, columns, order):
    import gui as G
    name_w = 0.38
    col_w = (1 - name_w) / max(1, len(columns))
    head = kit.new("Frame", {"Name": f"OddsHead{order}", "Size": U(1, -4, 0, 22), "LayoutOrder": order}, parent)
    kit.text({"Name": "Rarity", "text": "Seltenheit", "size": TS["small"], "align": "Left", "color": C["textDim"],
              "Position": off(8, 0), "Size": U(name_w, -8, 1, 0)}, head)
    for i, title in enumerate(columns, 1):
        kit.text({"Name": f"Col{i}", "text": title, "size": TS["small"], "align": "Right", "color": C["textDim"],
                  "Position": U(name_w + (i - 1) * col_w, 0, 0, 0), "Size": U(col_w, -8, 1, 0)}, head)
    for index, row in enumerate(rows, 1):
        strip = kit.new("Frame", {"Name": "Odds_" + row["id"], "Size": U(1, -4, 0, 30), "LayoutOrder": order + index,
                                  "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "corner": T["corner"]["field"],
                                  "stroke": {"color": C["outline"], "thickness": 2}}, parent)
        pair = TH.card_colors(row["id"])
        G.Inst("UIGradient", {"Rotation": 0, "Color": [(0, pair["top"]), (1, C["field"])]}, strip)
        nl = kit.text({"Name": "Name", "text": row.get("name") or TH.rarity(row["id"])["name"], "font": "title",
                       "size": TS["body"] + 1, "align": "Left", "color": TH.rarity_text_color(row["id"]),
                       "Position": off(10, 0), "Size": U(name_w, -10, 1, 0), "ZIndex": 2}, strip)
        if row["id"] == "Secret":
            G.Inst("UIGradient", {"Name": "Rainbow", "Color": TH.rainbow_sequence()}, nl)
        for i, value in enumerate(row.get("values", []), 1):
            kit.text({"Name": f"Value{i}", "text": str(value), "font": "number", "size": TS["body"], "align": "Right",
                      "color": C["accent"] if row.get("highlight") == i else C["text"],
                      "Position": U(name_w + (i - 1) * col_w, 0, 0, 0), "Size": U(col_w, -8, 1, 0), "ZIndex": 2}, strip)
    return order + len(rows) + 1


def p_fit_rarity(card, max_size=13):
    import gui as G
    rl = card["button"].find("Face").find("Rarity")
    rl["TextScaled"] = True
    G.Inst("UITextSizeConstraint", {"MaxTextSize": max_size, "MinTextSize": 7}, rl)


# ---------------------------------------------------------------------------- Store (Windows/Shop.luau)
def _mon():
    if "mon" not in _cache:
        _cache["mon"] = LuauModule(os.path.join(CFG, "Monetization.luau"))
    return _cache["mon"]


SHOP = {"windowWidth": 1040, "windowHeight": 660, "columnWidth": 180, "columnWidthCompact": 140, "columnGap": 10,
        "boostPills": 4, "defaultOrder": 1000}
SECTIONS = [
    {"id": "starter", "title": "Starter-Pack", "icon": "gift"},
    {"id": "server", "title": "Server-Glück", "icon": "boost", "color": "info"},
    {"id": "boosts", "title": "Glück & Boosts", "icon": "luck", "color": "robux"},
    {"id": "currency", "title": "Fossilien", "icon": "currency", "color": "amber"},
    {"id": "passes", "title": "Gamepässe", "icon": "pass", "color": "progress"},
    {"id": "seasonPass", "title": "Saison-Pass", "icon": "season", "color": "amber"},
]
SECTION_BY_ID = {s["id"]: s for s in SECTIONS}
TAB_ITEMS = [{"id": "offers", "text": "Angebote", "icon": "shop", "color": "amber"},
             {"id": "packs", "text": "Eier", "icon": "\U0001F95A", "color": "confirm"}]

# Beispiel-Zustand (wie ein Spieler mitten im Spiel)
DEMO = {"coins": 12500, "fossils": 3400, "luckText": "3,5", "owned": {"Luck2x", "TripleOpen"}, "potionStock": 2,
        "rebirthSkips": 1, "boosts": [("potion", "×2 · 12:30")], "serverLuck": (2, 492), "meteorReadyIn": 0,
        "companionSlots": 3, "ageStep": {"Trias": 4, "Jura": 4, "Kreide": 2}, "age": "Kreide"}
STARTER_DEMO = {"key": "StarterPack", "kind": "product", "displayName": "Starter-Pack",
                "description": "Einmal pro Spieler: Glückstrank, Fossilien und ein Spezial-Ei zum Start.",
                "priceRobux": 99, "tab": "starter", "order": 1, "showsOdds": True,
                "items": [{"icon": "potion", "amount": "×2"}, {"icon": "currency", "amount": "+2K"},
                          {"icon": "\U0001F95A", "amount": "1×"}]}


def pair_of(name):
    if name is None:
        return T["buttons"]["info"]
    return T["buttons"].get(name) or T["families"].get(name) or T["buttons"]["info"]


def collect_offers(starter):
    m = _mon()
    luck = LuauModule(os.path.join(CFG, "Luck.luau"))
    potions = {p["id"]: p["multiplier"] for p in luck.field("Luck", "potionTiers")}
    server_tiers = m.field("Monetization", "serverLuck")["tiers"]
    nuke = m.field("Monetization", "meteorNuke")
    odds = m.field("Monetization", "oddsEffects")
    out = []
    for p in m.local("gamepasses"):
        out.append({"key": p["key"], "kind": "gamepass", "displayName": p["displayName"], "description": p.get("description"),
                    "priceRobux": p.get("priceRobux"), "owned": p["key"] in DEMO["owned"], "available": True,
                    "showsOdds": p["key"] in odds, "tab": p.get("tab"), "order": p.get("order")})
    for p in m.local("products"):
        grant = p.get("grant") or {}
        kind = grant.get("kind")
        mult = secs = None
        if kind == "potion":
            mult, secs = potions.get(grant.get("potionId"), 1), grant.get("seconds")
        elif kind == "maxLuck":
            mult, secs = luck.field("Luck", "maxLuck")["multiplier"], grant.get("seconds")
        elif kind == "serverLuck":
            tier = server_tiers.get(grant.get("tier"), {})
            mult, secs = tier.get("multiplier"), tier.get("seconds")
        elif kind == "meteorNuke":
            mult, secs = nuke["afterglow"]["multiplier"], nuke["afterglow"]["seconds"]
        out.append({"key": p["key"], "kind": "product", "displayName": p["displayName"], "description": p.get("description"),
                    "priceRobux": p.get("priceRobux"), "currencyAmount": p.get("currencyAmount"), "available": True,
                    "showsOdds": p["key"] in odds, "owned": False if p["key"] == "SeasonPassPremium" else None,
                    "tab": p.get("tab"), "order": p.get("order"), "grantKind": kind, "multiplier": mult, "seconds": secs})
    if starter:
        out.append(dict(STARTER_DEMO))
    return out


def section_of(offer):
    key = str(offer["key"])
    if key.startswith("Starter"):
        return "starter"
    tab = offer.get("tab")
    if isinstance(tab, str):
        tab = {"slots": "passes", "luck": "boosts"}.get(tab, tab)
        return tab if tab in SECTION_BY_ID else None
    return "passes" if offer["kind"] == "gamepass" else None


def items_of(offer, sid):
    sec = SECTION_BY_ID.get(sid)
    if offer.get("items"):
        return [{"icon": e.get("icon", "gift"), "amount": e.get("amount"), "boxColor": pair_of(sec and sec.get("color"))["top"]}
                for e in offer["items"]]
    key = offer["key"].lower()
    rules = (("rebirth", "rebirth"), ("fossil", "currency"), ("potion", "potion"), ("maxluck", "star"),
             ("serverluck", "boost"), ("meteor", "meteor"), ("nuke", "meteor"), ("luck", "luck"), ("companion", "slots"),
             ("inventory", "inventory"), ("vip", "star"), ("open", "draw"), ("xp", "star"), ("playtime", "timer"),
             ("season", "season"))
    icon = next((ic for word, ic in rules if word in key), sec["icon"] if sec else "gift")
    amount = None
    if offer.get("currencyAmount"):
        amount = "+" + TH.abbreviate(offer["currencyAmount"])
    elif offer.get("seconds"):
        amount = fmt_long(offer["seconds"])
    else:
        import re
        mm = re.search(r"slots(\d+)$", key)
        if mm:
            amount = "+" + mm.group(1)
    return [{"icon": icon, "amount": amount, "boxColor": pair_of(sec and sec.get("color"))["top"]}]


def effect_of(offer, sid):
    mult = offer.get("multiplier")
    if offer.get("grantKind") == "serverLuck" and mult:
        now_m, left = DEMO["serverLuck"]
        now = max(1, now_m) if left > 0 else 1
        if now < mult:
            return f"{fmt_mult(now)} → {fmt_mult(mult)} für alle", C["luck"]
        secs = offer.get("seconds")
        return f"{fmt_mult(mult)} für alle" + (f" +{fmt_long(secs)}" if secs else ""), C["luck"]
    if offer.get("grantKind") == "meteorNuke" and mult:
        return f"Danach {fmt_mult(mult)} für alle", C["luck"]
    if offer.get("grantKind") == "potion" and mult:
        return f"{fmt_mult(mult)} Glück", C["luck"]
    if offer.get("grantKind") == "maxLuck":
        return "Höchstes Glück", C["luck"]
    if sid == "currency" and offer.get("currencyAmount"):
        return f"{fmt_int(offer['currencyAmount'])} Fossilien", C["fossils"]
    return None, None


def build_store_panel(ctx, tab, starter=False):
    """Windows/Shop.luau (offen, Reiter `tab`). Rückgabe: (kit, c, list, list_width)."""
    kit = Kit(ctx)
    ctx.modal = True
    c = TH.is_compact(*ctx.viewport)
    p = kit.panel({"root": ctx.screen("menus"), "name": "Store", "title": "Store", "icon": "shop", "family": "economy",
                   "size": (SHOP["windowWidth"], SHOP["windowHeight"])})
    body = p["body"]
    bw, _ = p["body_size"]
    col_w = SHOP["columnWidthCompact"] if c else SHOP["columnWidth"]
    column = kit.new("Frame", {"Name": "Column", "ZIndex": 4, "Size": U(0, col_w, 1, 0)}, body)
    kit.tabs({"parent": column, "items": TAB_ITEMS, "vertical": True, "selected": tab, "position": off(-12, 0),
              "size": (col_w, S["buttonHeightSmall"] if c else S["tabHeight"])})
    wallet = kit.new("Frame", {"Name": "Wallet", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, 0),
                               "AutomaticSize": "Y", "ZIndex": 4,
                               "list": {"dir": "V", "gap": 6, "ha": "Center", "va": "Bottom"}}, column)
    for i, (name, icon, text) in enumerate((("Luck", "luck", DEMO["luckText"]), ("Coins", "coins", TH.abbreviate(DEMO["coins"])),
                                            ("Fossils", "currency", TH.abbreviate(DEMO["fossils"]))), 1):
        p_pill(kit, c, {"parent": wallet, "name": name, "icon": icon, "text": text, "width": col_w - 8, "layoutOrder": i})
    lst = kit.scroll_list({"parent": body, "gap": 12, "pad": {"l": 4, "r": 10, "t": 14, "b": 14}, "zIndex": 4,
                           "position": off(col_w + SHOP["columnGap"], 0), "size": U(1, -(col_w + SHOP["columnGap"]), 1, 0)})
    lst["ClipsDescendants"] = True
    return kit, c, lst, bw - col_w - SHOP["columnGap"] - 14


def luck_strip(kit, c, lst, order):
    strip = p_strip(kit, lst, "LuckInfo", order)
    for index in range(1, SHOP["boostPills"] + 1):
        b = DEMO["boosts"][index - 1] if index <= len(DEMO["boosts"]) else None
        p_pill(kit, c, {"parent": strip, "name": f"Boost{index}", "icon": b[0] if b else "luck", "text": b[1] if b else "",
                        "layoutOrder": index, "visible": b is not None})
    kit.text({"Name": "None", "text": "Kein Boost aktiv", "size": TS["body"], "color": C["textDim"], "Size": off(150, 32),
              "LayoutOrder": 9, "Visible": not DEMO["boosts"]}, strip)
    p_pill(kit, c, {"parent": strip, "name": "PotionStock", "icon": "potion", "text": f"{fmt_int(DEMO['potionStock'])} im Vorrat",
                    "layoutOrder": 20})
    kit.candy({"name": "Drink", "text": "Trinken", "icon": "potion", "color": "confirm", "size": (150, 40), "parent": strip,
               "layoutOrder": 21, "enabled": DEMO["potionStock"] > 0})
    p_pill(kit, c, {"parent": strip, "name": "RebirthSkips", "icon": "rebirth", "text": f"{DEMO['rebirthSkips']} Skips",
                    "layoutOrder": 22})


def server_strip(kit, c, lst, order):
    strip = p_strip(kit, lst, "ServerInfo", order)
    mult, left = DEMO["serverLuck"]
    if mult > 1 and left > 0:
        p_pill(kit, c, {"parent": strip, "name": "ServerLuck", "icon": "boost", "text": f"{fmt_mult(mult)} · {fmt_duration(left)}",
                        "layoutOrder": 1, "color": T["buttons"]["info"]})
    else:
        p_pill(kit, c, {"parent": strip, "name": "ServerLuck", "icon": "boost", "text": "Server-Glück: ×1", "layoutOrder": 1})
    ready = DEMO["meteorReadyIn"]
    p_pill(kit, c, {"parent": strip, "name": "Meteor", "icon": "meteor",
                    "text": f"Meteor in {fmt_duration(ready)}" if ready > 0 else "Meteor bereit!", "layoutOrder": 2,
                    "color": None if ready > 0 else T["buttons"]["amber"]})
    kit.text({"Name": "Note", "text": _mon().field("Monetization", "texts").get("serverEndsNote", ""),
              "size": TS["small"], "align": "Left", "color": C["textDim"], "Size": U(1, 0, 0, 18), "LayoutOrder": 4}, strip)


def render_offers(kit, c, lst, width, starter):
    by = {}
    for offer in collect_offers(starter):
        sid = section_of(offer)
        if sid:
            by.setdefault(sid, []).append(offer)
    order = 0
    for sec in SECTIONS:
        offers = by.get(sec["id"], [])
        if not offers and sec["id"] not in ("server", "boosts"):
            continue
        order += 10
        p_section(kit, c, lst, sec["id"], sec["icon"], sec["title"], order)
        if sec["id"] == "server":
            order += 1
            server_strip(kit, c, lst, order)
        elif sec["id"] == "boosts":
            order += 1
            luck_strip(kit, c, lst, order)
        elif sec["id"] == "passes":
            order += 1
            p_line(kit, lst, f"Pet-Plätze: {DEMO['companionSlots']} (es zählt die höchste gekaufte Stufe)", order,
                   {"color": C["textDim"], "size": TS["small"] + 1})
        offers.sort(key=lambda o: (o.get("order") or SHOP["defaultOrder"], 0 if o["kind"] == "gamepass" else 1, o["key"]))
        for offer in offers:
            order += 1
            starter_b = sec["id"] == "starter"
            effect, ecol = effect_of(offer, sec["id"])
            color = T["buttons"]["deny"] if offer.get("grantKind") == "meteorNuke" else pair_of(sec.get("color"))
            state = ("owned", None) if offer.get("owned") else ("buy", None)
            p_banner(kit, c, {"parent": lst, "name": "Offer_" + offer["key"], "layoutOrder": order, "width": width,
                              "color": color, "rainbow": starter_b, "sign": PARTS["signText"] if starter_b else None,
                              "items": items_of(offer, sec["id"]), "title": offer["displayName"],
                              "subtitle": "" if starter_b else (offer.get("description") or ""), "effect": effect,
                              "effectColor": ecol,
                              "price": offer.get("priceRobux"), "info": offer.get("showsOdds"), "state": state})


def build_store(ctx, starter=False):
    kit, c, lst, width = build_store_panel(ctx, "offers", starter)
    render_offers(kit, c, lst, width, starter)
    ctx.notes.append("Reiter Angebote, Banner-Reihenfolge nach dem Prompt. Beispiel-Zustand: 2× Glück und Triple Open "
                     "im Besitz, Server-Glück ×2 läuft, Trank ×2 aktiv. Gamepass-/Produkt-IDs fehlen noch (id = 0): "
                     "hier wie mit IDs gezeigt (available = true)."
                     + (" Starter-Pack = DEMO-Angebot (fehlt in Config/Monetization)." if starter else
                        " Kein Starter-Pack: fehlt in Config/Monetization (Abschnitt erscheint erst mit Angebot 'Starter…')."))


# ---------------------------------------------------------------------------- Eier-Reiter (EggShop.luau)
EGG = {"tileWidth": 188, "tileHeight": 252, "tileWidthCompact": 172, "tileHeightCompact": 214, "tileGap": 12, "egg": 76,
       "eggCompact": 56, "buttonHeight": 48, "buttonHeightCompact": 42, "ageButton": (130, 42), "ageButtonCompact": (104, 36),
       "ageColors": {"Trias": "amber", "Jura": "confirm", "Kreide": "info", "Eiszeit": "robux"},
       "dialogWidth": 680, "dialogHeight": 540, "contentCard": (96, 118), "contentCardCompact": (76, 94),
       "kindTags": {"Coins": "MÜNZEN", "Fossils": "FOSSIL", "Special": "SPECIAL"},
       "kindColors": {"Coins": "confirm", "Fossils": "info", "Special": "amber"},
       "kindNames": {"Coins": "Münzen-Ei", "Fossils": "Fossil-Ei", "Special": "Spezial-Ei"}}
AGES = None


def ages():
    return _eggs_module().field("Eggs", "ageOrder")


def age_open(age):
    order = ages()
    i = order.index(age)
    return i == 0 or DEMO["ageStep"].get(order[i - 1], 0) >= 4


def egg_unlocked(info):
    return age_open(info["age"]) and DEMO["ageStep"].get(info["age"], 0) >= info["unlockStep"]


def egg_lock_short(info):
    if not age_open(info["age"]):
        return ages()[ages().index(info["age"]) - 1] + "-Boss"
    return "Boss" if info["unlockStep"] >= 4 else f"Trainer {info['unlockStep']}"


def egg_lock_long(info):
    if not age_open(info["age"]):
        return WL["eggAge"].format(prev=ages()[ages().index(info["age"]) - 1])
    return egg_lock_text(info)


def progress_text(age):
    if not age_open(age):
        return f"{age} · gesperrt"
    step = DEMO["ageStep"].get(age, 0)
    if step >= 4:
        return f"{age} · Boss besiegt"
    if step >= 3:
        return f"{age} · Boss offen"
    return f"{age} · Trainer {step}/3"


def balance(currency):
    return DEMO["coins"] if currency == "Coins" else DEMO["fossils"]


def egg_tile(kit, c, parent, info, order):
    import gui as G
    special = info["kind"] == "Special"
    w = EGG["tileWidthCompact"] if c else EGG["tileWidth"]
    h = EGG["tileHeightCompact"] if c else EGG["tileHeight"]
    es = EGG["eggCompact"] if c else EGG["egg"]
    frame = kit.new("Frame", {"Name": "Egg_" + info["id"], "LayoutOrder": order, "BackgroundColor3": C["white"],
                              "BackgroundTransparency": 0, "ZIndex": 2, "corner": T["corner"]["card"] + 2,
                              "stroke": {"color": C["level"] if special else C["outline"],
                                         "thickness": T["stroke"]["panel"] if special else T["stroke"]["card"]},
                              "gradient": {"top": C["panelTop"], "bottom": C["panelBottom"]}}, parent)
    kit.studs(frame, w, h, T["studs"]["transparency"], 2)
    tag = kit.new("Frame", {"Name": "Kind", "Position": off(8, 8), "Size": off(66 if c else 78, 22), "BackgroundColor3": C["white"],
                            "BackgroundTransparency": 0, "ZIndex": 5, "corner": 999,
                            "stroke": {"color": C["outline"], "thickness": 2},
                            "gradient": T["buttons"][EGG["kindColors"][info["kind"]]]}, frame)
    tt = kit.text({"Name": "Text", "text": EGG["kindTags"][info["kind"]], "font": "title", "size": TS["small"],
                   "Size": U(1, -8, 1, 0), "Position": off(4, 0), "TextScaled": True, "ZIndex": 6}, tag)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": TS["small"], "MinTextSize": 8}, tt)
    kit.candy({"name": "Odds", "text": "%", "color": "info", "round": True, "size": (36, 36) if c else (40, 40),
               "anchor": (1, 0), "position": U(1, -6, 0, 6), "parent": frame, "zIndex": 6})
    top = 14 if c else 18
    circle = kit.new("Frame", {"Name": "EggCircle", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, top), "Size": off(es, es),
                               "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 3, "corner": 999,
                               "stroke": {"color": C["level"] if special else C["outline"], "thickness": T["stroke"]["button"]},
                               "gradient": {"top": TH.lerp(C["white"], info["color"], 0.45), "bottom": info["accent"]}}, frame)
    kit.icon("\U0001F95A", int(es * 0.7), circle, {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "ZIndex": 4})
    y = top + es + 4
    nsz = TS["body"] if c else TS["body"] + 3
    nl = kit.text({"Name": "Name", "text": info["displayName"], "font": "title", "size": nsz, "Position": off(8, y),
                   "Size": U(1, -16, 0, 24), "TextScaled": True, "ZIndex": 4,
                   "TextColor3": C["level"] if special else C["text"]}, frame)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": nsz, "MinTextSize": 10}, nl)
    y += 24
    kit.text({"Name": "Info", "text": f"\U0001F340 {fmt_mult(info['luckMultiplier'])} · {len(info['pool'])} Arten",
              "size": TS["small"] + 1, "Position": off(8, y), "Size": U(1, -16, 0, 18), "ZIndex": 4}, frame)
    y += 18
    cap = info["capMultiplier"] or 1
    kit.text({"Name": "Cap", "text": "✨ Secret möglich" if special else (f"✨ Höchstwerte {fmt_mult(cap)}" if cap > 1 else ""),
              "size": TS["small"], "color": C["accent"], "Position": off(8, y), "Size": U(1, -16, 0, 16), "ZIndex": 4}, frame)
    bh = EGG["buttonHeightCompact"] if c else EGG["buttonHeight"]
    unlocked = egg_unlocked(info)
    afford = unlocked and balance(info["currency"]) >= info["price"]
    if not unlocked:
        missing, mcol = egg_lock_long(info), T["buttons"]["deny"]["top"]
    elif not afford:
        emoji = "\U0001FA99" if info["currency"] == "Coins" else "\U0001F9B4"
        missing, mcol = f"Dir fehlen {emoji} {fmt_large(info['price'] - balance(info['currency']))}", T["buttons"]["deny"]["top"]
    else:
        missing, mcol = "", C["text"]
    ml = kit.text({"Name": "Missing", "text": missing, "size": TS["small"], "AnchorPoint": (0.5, 1),
                   "Position": U(0.5, 0, 1, -(10 + bh)), "Size": U(1, -12, 0, 28), "TextWrapped": True, "TextScaled": True,
                   "TextYAlignment": "Bottom", "ZIndex": 4, "TextColor3": mcol}, frame)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": TS["small"], "MinTextSize": 8}, ml)
    kit.candy({"name": "Buy", "text": TH.abbreviate(info["price"]) if unlocked else "\U0001F512 " + egg_lock_short(info),
               "icon": "coins" if info["currency"] == "Coins" else "currency",
               "color": "confirm" if afford else "inactive", "size": (w - 20, bh), "anchor": (0.5, 1),
               "position": U(0.5, 0, 1, -8), "parent": frame, "zIndex": 6})
    kit.new("Frame", {"Name": "Locked", "Size": sc(1, 1), "BackgroundColor3": C["dim"], "BackgroundTransparency": 0.45,
                      "ZIndex": 5, "Visible": not unlocked, "corner": T["corner"]["card"] + 2}, frame)


def render_eggs(kit, c, lst):
    import gui as G
    age = DEMO["age"]
    strip = p_strip(kit, lst, "Ages", 0)
    size = EGG["ageButtonCompact"] if c else EGG["ageButton"]
    for index, a in enumerate(ages(), 1):
        open_ = age_open(a)
        col = T["buttons"][EGG["ageColors"].get(a, "info")]
        sel = a == age
        kit.candy({"name": "Age_" + a, "text": a if open_ else a + " \U0001F512",
                   "color": col if sel else {"top": TH.shade(col["top"], 0.6), "bottom": TH.shade(col["bottom"], 0.6)},
                   "size": (size[0], size[1] + 6 if sel else size[1]), "parent": strip, "layoutOrder": index,
                   "textSize": TS["body"] - 1 if c else TS["body"] + 1})
    psz = TS["body"] if c else TS["body"] + 3
    pt = kit.text({"Name": "Progress", "text": "⚔ " + progress_text(age), "font": "title", "size": psz, "align": "Left",
                   "Size": off(200 if c else 260, size[1]), "TextScaled": True, "LayoutOrder": 10}, strip)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": psz, "MinTextSize": 10}, pt)
    kit.candy({"name": "Trainer", "text": "Trainer & Boss", "icon": "battle", "color": "deny",
               "size": (170 if c else 210, size[1]), "parent": strip, "layoutOrder": 11,
               "textSize": TS["body"] - 1 if c else TS["body"] + 1})
    p_line(kit, lst, f"\U0001F340 Dein Glück: {DEMO['luckText']}   ·   1 Ei = 1 Dino. Eier kosten Münzen oder Fossilien, kein Robux.",
           1, {"color": C["textDim"], "size": TS["small"] + 1})
    cell = (EGG["tileWidthCompact"], EGG["tileHeightCompact"]) if c else (EGG["tileWidth"], EGG["tileHeight"])
    grid = kit.new("Frame", {"Name": "Eggs_" + age, "Size": U(1, -8, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 3,
                             "grid": {"cell": cell, "gap": EGG["tileGap"], "ha": "Center"}, "pad": {"t": 4, "b": 4}}, lst)
    infos = sorted((e for e in eggs().values() if e["age"] == age), key=lambda e: e["slot"])
    for i, info in enumerate(infos, 1):
        egg_tile(kit, c, grid, info, i)


def build_eggs(ctx):
    kit, c, lst, _ = build_store_panel(ctx, "packs")
    render_eggs(kit, c, lst)
    ctx.notes.append("Reiter Eier: Kreide (Trainer 2 von 3 besiegt), 12'500 Münzen, 3'400 Fossilien. Ei-Kreis = Platzhalter "
                     "bis echte Ei-Bilder da sind.")


def build_egg_dialog(ctx, egg_id):
    """EggShop-Ei-Fenster (Parts.sheet) über dem Eier-Reiter. Chancen = Beispielwerte (vom Server, Draw.GetPacks)."""
    kit, c, lst, _ = build_store_panel(ctx, "packs")
    render_eggs(kit, c, lst)
    info = eggs()[egg_id]
    cur_icon = "coins" if info["currency"] == "Coins" else "currency"
    bh = S["buttonHeight"]
    footer = [{"name": "Open", "text": "Öffnen " + TH.abbreviate(info["price"]), "icon": cur_icon, "color": "confirm",
               "size": (170 if c else 210, bh)},
              {"name": "Triple", "text": "×3 " + TH.abbreviate(info["price"] * 3), "color": "confirm",
               "size": (130 if c else 170, bh)},
              {"name": "Auto", "text": "Auto \U0001F512", "icon": "rebirth", "color": "robux", "size": (120 if c else 150, bh)}]
    sh = p_sheet(kit, ctx, {"name": "Egg", "title": info["displayName"], "icon": "\U0001F95A",
                            "family": "progress" if info["kind"] == "Special" else "economy",
                            "size": (EGG["dialogWidth"], EGG["dialogHeight"]), "footer": footer})
    L = sh["list"]
    emoji = "\U0001FA99" if info["currency"] == "Coins" else "\U0001F9B4"
    order = 1
    p_line(kit, L, f"{info['age']} · {EGG['kindNames'][info['kind']]} · 1 Dino pro Ei", order, {"color": C["textDim"]})
    order += 1
    cname = "Münzen" if info["currency"] == "Coins" else "Fossilien"
    p_line(kit, L, f"Preis: {emoji} {fmt_int(info['price'])} {cname}  ·  Du hast {fmt_large(balance(info['currency']))}", order,
           {"size": TS["body"] + 1})
    order += 1
    p_line(kit, L, f"\U0001F340 Dein Glück: {DEMO['luckText']}  ·  Ei {fmt_mult(info['luckMultiplier'])}", order,
           {"color": C["luck"], "title": True, "size": 20})
    order += 1
    p_line(kit, L, "Chance pro Ei (mit deinem Glück)", order, {"color": C["accent"], "title": True, "size": 22})
    order += 1
    # Beispiel-Chancen je Seltenheit des Inhalts (der Server liefert die echten Werte)
    sample = {"Common": 0.62, "Uncommon": 0.25, "Rare": 0.09, "Epic": 0.03, "Legendary": 0.008, "Mythic": 0.0018,
              "Secret": 0.0002}
    present = sorted({s["rarity"] for s in species_of(egg_id)}, key=lambda r: TH.rarity(r)["order"])
    rows = [{"id": r, "name": TH.rarity(r)["name"], "values": [fmt_percent(sample[r]), fmt_one_in(sample[r])]} for r in present]
    order = p_odds_table(kit, L, rows, ["Chance", "1 zu …"], order)
    lst_species = species_of(egg_id)
    p_line(kit, L, f"Inhalt ({len(lst_species)} Arten)", order, {"color": C["accent"], "title": True, "size": 22})
    order += 1
    cs = EGG["contentCardCompact"] if c else EGG["contentCard"]
    grid = kit.new("Frame", {"Name": "Contents", "Size": U(1, -4, 0, 0), "AutomaticSize": "Y", "LayoutOrder": order,
                             "grid": {"cell": cs, "gap": 8, "ha": "Center"}, "pad": {"t": 10, "b": 10}}, L)
    for i, sp in enumerate(lst_species, 1):
        card = kit.card({"parent": grid, "size": cs, "layoutOrder": i, "image": assets.dino_image(sp["dinoId"]),
                         "item": {"uid": f"{egg_id}_{sp['dinoId']}", "dinoId": sp["dinoId"], "name": sp["name"],
                                  "rarity": sp["rarity"]}, "phase": (i * 0.37) % 1.3})
        p_fit_rarity(card)
    ctx.notes.append(f"Ei-Fenster {info['displayName']} über dem Store (Band dialogs, DisplayOrder 19). Chancen hier "
                     "BEISPIELWERTE; im Spiel kommen sie vom Server (Draw.GetPacks/GetOdds) mit dem eigenen Glück.")


# ---------------------------------------------------------------------------- Saison-Pass (Windows/SeasonPass.luau)
SP = {"windowWidth": 1040, "windowHeight": 600, "columnWidth": 124, "columnWidthCompact": 104, "columnGap": 10,
      "headerHeight": 112, "headerHeightCompact": 78}
REWARD_LOOKS = {"Currency": ("currency", "fossils"), "LuckPotion": ("potion", "luck"), "Pack": ("\U0001F95A", "accent"),
                "Trophy": ("trophy", "level"), "InventorySlots": ("inventory", "text")}


def season_demo():
    m = LuauModule(os.path.join(CFG, "SeasonPass.luau"))
    free = m.field("SeasonPass", "free")
    prem = m.field("SeasonPass", "premium")
    count = m.field("SeasonPass", "tierCount")
    tier = 12

    def text(r):
        if r is None:
            return None
        t = r["type"]
        if t == "Currency":
            return {"type": t, "text": f"{fmt_int(r['amount'])} Fossilien"}
        if t == "LuckPotion":
            return {"type": t, "text": f"{r['count']}× Glückstrank"}
        if t == "Pack":
            slot = {"SmallPack": 5, "BigPack": 6, "MegaPack": 7}.get(r.get("packId"), 5)
            e = eggs()[f"{DEMO['age']}_{slot}"]
            return {"type": t, "text": f"{r['count']}× {EGG['kindNames'][e['kind']]}: {e['displayName']}"}
        if t == "Trophy":
            return {"type": t, "text": "Saison-Trophäe"}
        return {"type": t, "text": f"+{r.get('slots', 0)} Inventarplätze"}

    def reward(track, t):
        ov = (track.get("overrides") or {})
        r = ov.get(t) or ov.get(str(t)) or track.get("default")
        return text(r)

    tiers = [{"tier": t, "free": reward(free, t), "premium": reward(prem, t)} for t in range(1, count + 1)]
    return {"season": {"displayName": "Saison 1", "endsIn": 12 * 86400 + 5 * 3600}, "tier": tier, "tierCount": count,
            "xpIntoTier": 90, "xpForNextTier": 100 + 4 * tier, "xpPerWin": m.field("SeasonPass", "xpPerWin"),
            "premium": False, "claimedFree": {5}, "claimedPremium": set(), "tiers": tiers,
            "claimable": {"free": 1, "premium": 0}}


def sp_cell(kit, c, parent, season, td, track):
    import gui as G
    reward = td[track]
    prem = track == "premium"
    reached = td["tier"] <= season["tier"]
    claimed = td["tier"] in (season["claimedPremium"] if prem else season["claimedFree"])
    locked = prem and not season["premium"]
    ready = reached and not claimed and reward is not None and not locked
    cell = kit.new("Frame", {"Name": "Premium" if prem else "Free", "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
                             "ZIndex": 5, "corner": T["corner"]["card"],
                             "stroke": {"color": C["level"] if prem else (C["check"] if ready else C["outline"]),
                                        "thickness": T["stroke"]["card"] if (ready or prem) else T["stroke"]["field"]},
                             "gradient": {"top": TH.shade(T["families"]["economy"]["bottom"], 0.55), "bottom": C["field"]}
                             if prem else {"top": C["panelTop"], "bottom": C["field"]}}, parent)
    kit.text({"Name": "Track", "text": "PREMIUM" if prem else "GRATIS", "font": "title", "size": TS["tiny"],
              "color": C["level"] if prem else C["textDim"], "Position": off(0, 3), "Size": U(1, 0, 0, 14), "ZIndex": 6}, cell)
    if reward is None:
        kit.text({"Name": "Empty", "text": "–", "color": C["textDim"], "Size": sc(1, 1), "ZIndex": 6}, cell)
        return cell
    icon, color = REWARD_LOOKS.get(reward["type"], ("gift", "text"))
    isz = 0 if c else 34
    if not c:
        kit.icon(icon, isz, cell, {"AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, 17), "ZIndex": 6})
    msz = TS["tiny"] if c else TS["small"]
    rt = kit.text({"Name": "Reward", "text": reward["text"], "font": "title", "size": msz, "color": C.get(color, C["text"]),
                   "Position": off(5, 17 + isz), "Size": U(1, -10, 1, -(17 + isz + (28 if c else 40))), "TextWrapped": True,
                   "TextScaled": True, "ZIndex": 6}, cell)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": msz, "MinTextSize": 8}, rt)

    def state(text, col):
        sl = kit.text({"Name": "State", "text": text, "font": "title", "size": TS["tiny"] if c else TS["small"], "color": col,
                       "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -6), "Size": U(1, -10, 0, 16 if c else 22),
                       "TextScaled": True, "ZIndex": 6}, cell)
        G.Inst("UITextSizeConstraint", {"MaxTextSize": TS["tiny"] if c else TS["small"], "MinTextSize": 8}, sl)
    if claimed:
        state("✔ Abgeholt", C["check"])
    elif locked:
        state("\U0001F512 Premium", C["textDim"])
    elif reached:
        cw = SP["columnWidthCompact"] if c else SP["columnWidth"]
        kit.candy({"name": "Claim", "text": "Abholen", "color": "confirm", "size": (cw - 14, 26 if c else 36),
                   "anchor": (0.5, 1), "position": U(0.5, 0, 1, -4), "parent": cell, "zIndex": 7})
    else:
        state("Noch nicht erreicht", C["textDim"])
    return cell


def build_season(ctx):
    import gui as G
    kit = Kit(ctx)
    ctx.modal = True
    c = TH.is_compact(*ctx.viewport)
    season = season_demo()
    p = kit.panel({"root": ctx.screen("menus"), "name": "SeasonPass", "title": "Saison-Pass", "icon": "season",
                   "family": "economy", "size": (SP["windowWidth"], SP["windowHeight"])})
    body = p["body"]
    hh = SP["headerHeightCompact"] if c else SP["headerHeight"]
    head = kit.new("Frame", {"Name": "SeasonHeader", "Size": U(1, 0, 0, hh), "BackgroundColor3": C["field"],
                             "BackgroundTransparency": 0.1, "ZIndex": 4, "corner": T["corner"]["field"],
                             "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, body)
    scroll = kit.new("ScrollingFrame", {"Name": "Tiers", "Position": off(0, hh + 8), "Size": U(1, 0, 1, -(hh + 8)), "ZIndex": 4,
                                        "ClipsDescendants": True, "list": {"dir": "H", "gap": SP["columnGap"], "va": "Top"},
                                        "pad": {"l": 4, "r": 4, "t": 4, "b": 4}}, body)
    left = -200 if c else -280
    tsz = TS["body"] + 1 if c else TS["large"]
    t = kit.text({"Name": "Title", "text": f"{season['season']['displayName']}  ·  Stufe {season['tier']} / {season['tierCount']}",
                  "font": "title", "size": tsz, "align": "Left", "Position": off(12, 4 if c else 8),
                  "Size": U(1, left, 0, 22 if c else 30), "TextScaled": True, "ZIndex": 6}, head)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": tsz, "MinTextSize": 10}, t)
    into, need = season["xpIntoTier"], season["xpForNextTier"]
    kit.progress({"parent": head, "position": off(12, 30 if c else 44), "size": U(1, left, 0, 20 if c else 26), "color": "info",
                  "value": into, "max": need, "text": f"{fmt_int(into)} / {fmt_int(need)} XP"})
    kit.text({"Name": "Ends", "text": f"⏱ Saison endet in {fmt_long(season['season']['endsIn'])}   ·   "
                                      f"{season['xpPerWin']} XP pro Sieg",
              "size": TS["tiny"] if c else TS["small"] + 1, "color": C["textDim"], "align": "Left",
              "Position": off(12, 54 if c else 78), "Size": U(1, left, 0, 16 if c else 22), "ZIndex": 6}, head)
    bw = 180 if c else 250
    bh = 32 if c else S["buttonHeightSmall"]
    right = kit.new("Frame", {"Name": "Actions", "AnchorPoint": (1, 0.5), "Position": U(1, -10, 0.5, 0),
                              "Size": off(bw, bh * 2 + 6), "ZIndex": 6,
                              "list": {"dir": "V", "gap": 6, "ha": "Right", "va": "Center"}}, head)
    price = next(p_["priceRobux"] for p_ in _mon().local("products") if p_["key"] == "SeasonPassPremium")
    kit.candy({"name": "Premium", "text": f"Premium {robux(price)}", "icon": "robux", "color": "robux", "size": (bw, bh),
               "parent": right, "layoutOrder": 1, "zIndex": 7, "textSize": TS["small"] if c else TS["body"] + 1})
    count = season["claimable"]["free"]
    kit.candy({"name": "ClaimAll", "text": "Alle abholen", "icon": "gift", "color": "confirm", "size": (bw, bh),
               "parent": right, "layoutOrder": 2, "zIndex": 7, "textSize": TS["small"] if c else TS["body"] + 1,
               "enabled": count > 0, "badge": count})
    cw = SP["columnWidthCompact"] if c else SP["columnWidth"]
    lh = 18 if c else 24
    # Scroll-Lage wie render(true): ab der Stufe (tier - 1) * (Breite + Abstand) - 130 -> erste sichtbare Spalte
    first = max(0, int(((season["tier"] - 1) * (cw + SP["columnGap"]) - 130) // (cw + SP["columnGap"])))
    for index, td in enumerate(season["tiers"][first:first + 12], 1):
        reached = td["tier"] <= season["tier"]
        current = td["tier"] == season["tier"]
        col = kit.new("Frame", {"Name": f"Tier{td['tier']}", "Size": U(0, cw, 1, -6), "LayoutOrder": index, "ZIndex": 5}, scroll)
        kit.text({"Name": "Label", "text": f"Stufe {td['tier']}", "font": "title", "size": TS["small"] if c else TS["body"] + 1,
                  "color": C["accent"] if current else (C["level"] if reached else C["textDim"]), "Size": U(1, 0, 0, lh),
                  "ZIndex": 6}, col)
        f = sp_cell(kit, c, col, season, td, "free")
        f["Position"] = off(0, lh + 2)
        f["Size"] = U(1, 0, 0.5, -(lh + 2) / 2 - 3)
        pr = sp_cell(kit, c, col, season, td, "premium")
        pr["AnchorPoint"] = (0, 1)
        pr["Position"] = sc(0, 1)
        pr["Size"] = U(1, 0, 0.5, -(lh + 2) / 2 - 3)
    ctx.notes.append(f"Beispiel: Stufe {season['tier']}, ohne Premium, Belohnungen aus Config/SeasonPass. Scroll-Lage wie "
                     f"beim Öffnen (ab Stufe {first + 1}; ScrollingFrame im Nachbau ohne CanvasPosition, darum ab dieser "
                     "Spalte gezeichnet).")


def _spec(title, build, ref=None):
    s = {"title": title, "build": build}
    if ref:
        s["ref"] = ref
    return s


SCREENS = {
    "vorschau_Kreide_2": _preview_spec("Kreide_2", False),
    "vorschau_Kreide_7": _preview_spec("Kreide_7", True),
    "store": _spec("Store, Reiter Angebote (Windows/Shop.luau)", lambda ctx: build_store(ctx, False)),
    "store_starter": _spec("Store mit Starter-Pack (Demo-Angebot)", lambda ctx: build_store(ctx, True), "03_Store.png"),
    "eier": _spec("Store, Reiter Eier (EggShop.luau)", build_eggs),
    "ei_fenster": _spec("Ei-Fenster Kreide_5 (EggShop.luau)", lambda ctx: build_egg_dialog(ctx, "Kreide_5")),
    "saisonpass": _spec("Saison-Pass (Windows/SeasonPass.luau)", build_season),
}


def run(names, devices, out, ss):
    import time
    os.makedirs(out, exist_ok=True)
    done = []
    for name in names:
        spec = SCREENS[name]
        for dev in devices:
            t0 = time.time()
            ctx = neu.Ctx(dev, ss)
            spec["build"](ctx)
            bg = assets.lobby_background(ctx.W, ctx.H)
            img = neu.render(ctx, bg)
            path = os.path.join(out, f"{dev}_{name}.png")
            neu.caption(img, ctx, spec["title"], spec.get("notes", ()) + tuple(ctx.notes)).convert("RGB").save(path)
            done.append(path)
            print(f"  -> {path}  ({time.time() - t0:.1f} s)")
            if dev == "pc" and spec.get("ref"):
                cmp_img = neu.compare(img, spec["ref"], spec["title"])
                if cmp_img is not None:
                    cpath = os.path.join(out, f"vergleich_{name}.png")
                    cmp_img.convert("RGB").save(cpath)
                    done.append(cpath)
                    print(f"  -> {cpath}")
    return done


def main(argv):
    names, devices, out, ss = [], ["pc", "phone"], os.path.join(TH.ROOT, "build", "uiview_store"), 2
    it = iter(argv)
    for a in it:
        if a == "--list":
            for n, s in SCREENS.items():
                print(f"{n:22s} {s['title']}")
            return 0
        if a == "--out":
            out = next(it)
        elif a == "--ss":
            ss = int(next(it))
        elif a == "--device":
            v = next(it)
            devices = ["pc", "phone"] if v == "both" else [v]
        else:
            names.append(a)
    run(names or list(SCREENS), devices, out, ss)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
