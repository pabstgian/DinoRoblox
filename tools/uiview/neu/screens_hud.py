"""screens_hud.py - Nachbau der Phase-2-Teile des Agenten HUD (gleiche Masse, Farben und Texte wie im Luau).

hud        MenuController/Hud.luau + BoostHud.luau (HUD, immer sichtbar). Handy: Joystick-Zone eingezeichnet.
traits     MenuController/TraitPick.luau (Referenz 01_Trait-Auswahl.png)
spielzeit  PlaytimeController/init.luau (Referenz 02_Spielzeit-Belohnungen.png)

Aufruf (Projektordner, Pillow-venv):
    python -I -B tools/uiview/neu/screens_hud.py --out <Ordner> [name ...] [--device pc|phone|both]
Benutzt neu.py (Ctx, render, caption, compare) und kit.py; ändert keine bestehende Datei.
Die Zahlen der Beispiel-Zustände sind erfunden, aber im Format des Servers (State "luck", Playtime.State,
RebirthService.buildState traitOffer/traitReroll). Masse: SETTINGS der Luau-Dateien, von Hand gespiegelt
(bei Änderungen beide anpassen).
"""
from __future__ import annotations

import math
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

import neu  # noqa: E402  (setzt Pfade und Schrift-Ersatz)
import assets  # noqa: E402
import gui as G  # noqa: E402
import theme as TH  # noqa: E402
from kit import Kit, U, off, sc  # noqa: E402

T = TH.TH
S = T["sizes"]
C = T["colors"]
SRC = os.path.join(TH.ROOT, "src")
DEFAULT_OUT = os.path.join(os.environ.get("TEMP", TH.ROOT), "claude", "s", "455814871030", "scratchpad", "p2ui_hud")


def _read(*parts):
    return open(os.path.join(SRC, *parts), encoding="utf-8").read()


def _string(src, key):
    m = re.search(rf'^\s*{key} = "([^"]*)"', src, re.M)
    return m.group(1) if m else key


def _pair(key):
    return T["families"].get(key) or T["buttons"].get(key) or T["buttons"]["info"]


def _text_limit(label, max_size, min_size):
    G.Inst("UITextSizeConstraint", {"MaxTextSize": max_size, "MinTextSize": min_size}, label)


def _badge_text(kit, parent, text):
    """Wie makeBadge in Hud.luau: roter Punkt mit beliebigem Text."""
    size = S["badge"]
    frame = kit.new("Frame", {"Name": "Badge", "AnchorPoint": (0.5, 0.5), "Position": U(1, -size * 0.25, 0, size * 0.25),
                              "Size": off(size, size), "AutomaticSize": "X", "BackgroundColor3": C["badge"],
                              "BackgroundTransparency": 0, "ZIndex": 30, "corner": T["corner"]["badge"],
                              "stroke": {"color": C["outline"], "thickness": T["stroke"]["badge"]},
                              "pad": {"l": 6, "r": 6}, "Visible": bool(text)}, parent)
    kit.text({"Name": "Count", "text": text or "", "size": T["textSize"]["small"], "font": "number",
              "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "ZIndex": 31}, frame)
    return frame


# ============================================================================ HUD (Hud.luau, BoostHud.luau)
HUD = {
    "margin": 12, "sideButton": 66, "sideButtonCompact": 52, "sideColumns": 2, "sideColumnsTouch": 4,
    "sideGapX": 14, "sideGapXCompact": 12, "sideGapY": 24, "sideGapYCompact": 16,
    "currencyWidth": 160, "currencyWidthCompact": 116, "currencyHeight": 40, "currencyHeightCompact": 32,
    "luckWidth": 250, "luckWidthCompact": 190, "luckHeight": 62, "luckHeightCompact": 44,
    "fightWidth": 230, "fightWidthCompact": 190, "fightHeight": 74, "fightHeightCompact": 60,
    "progressWidth": 300, "progressWidthCompact": 240, "progressHeight": 34, "progressHeightCompact": 28,
    "readyWidth": 270, "readyWidthCompact": 220, "readyHeight": 52, "readyHeightCompact": 42,
    "bottomGap": 10, "joystickZone": (250, 165),
}
SIDE_BUTTONS = [
    ("Shop", "Store", "shop", "economy"), ("Inventory", "Inventar", "inventory", "collect"),
    ("Team", "Team", "team", "robux"), ("Lexicon", "Index", "lexicon", "collect"),
    ("Trade", "Handel", "trade", "social"), ("Rebirth", "Rebirth", "rebirth", "progress"),
    ("Playtime", "Belohnung", "gift", "economy"), ("Menu", "Mehr", "menu", "info"),
]
BOOSTS = {"pill": (124, 40), "pillTouch": (92, 34), "gap": 8, "gapTouch": 6, "top": 8, "maxPills": 6,
          "maxPillsTouch": 2, "sessionText": "Sitzung"}
BOOST_LOOKS = {"luckBoost": ("luck", "luck"), "potion": ("potion", "purple"), "maxLuck": ("star", "accent"),
               "server": ("boost", "info"), "pass_TripleOpen": ("pack", "accent"), "pass_AutoOpen": ("draw", "info"),
               "pass_FastOpen": ("speed", "info"), "session": ("pass", "accent")}
COLOR_PAIRS = {"luck": "confirm", "purple": "robux", "accent": "amber", "info": "info"}


def hud_metrics(ctx):
    compact = TH.is_compact(*ctx.viewport)
    touch = ctx.touch
    h = HUD

    def pick(key):
        return h[key + "Compact"] if compact else h[key]
    return {
        "compact": compact, "touch": touch, "margin": h["margin"],
        "button": pick("sideButton"), "cols": h["sideColumnsTouch"] if touch else h["sideColumns"],
        "gapX": pick("sideGapX"), "gapY": pick("sideGapY"),
        "currencyW": pick("currencyWidth"), "currencyH": pick("currencyHeight"),
        "luckW": pick("luckWidth"), "luckH": pick("luckHeight"),
        "fightW": pick("fightWidth"), "fightH": pick("fightHeight"),
        "progressW": pick("progressWidth"), "progressH": pick("progressHeight"),
        "readyW": pick("readyWidth"), "readyH": pick("readyHeight"),
    }


def build_luck(kit, parent, m, anchor, position, value_text, streak):
    h = m["luckH"]
    frame = kit.new("Frame", {"Name": "Luck", "AnchorPoint": anchor, "Position": position, "Size": off(m["luckW"], h),
                              "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 2,
                              "corner": 999, "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                              "gradient": {"top": C["panelTop"], "bottom": C["field"]}}, parent)
    kit.icon("luck", int(h * 1.25), frame, {"AnchorPoint": (0.5, 0.5), "Position": U(0, h * 0.3, 0.5, 0),
                                            "Rotation": -10, "ZIndex": 4})
    kit.text({"Name": "Value", "text": value_text, "font": "title", "size": int(h * 0.58), "align": "Left",
              "color": C["luck"], "Position": off(h * 0.95, -int(h * 0.1)),
              "Size": U(1, -h * 0.95 - h * 1.25, 1, 0), "ZIndex": 4}, frame)
    kit.text({"Name": "Caption", "text": "Glück", "font": "text", "size": T["textSize"]["tiny"], "align": "Left",
              "Position": U(0, h * 0.97, 1, -int(h * 0.3)), "Size": off(60, 12), "ZIndex": 4}, frame)
    st = kit.new("Frame", {"Name": "Streak", "AnchorPoint": (1, 0.5), "Position": U(1, -8, 0.5, 2),
                           "Size": off(int(h * 1.15), int(h * 0.6)), "BackgroundColor3": C["white"],
                           "BackgroundTransparency": 0, "ZIndex": 4, "corner": 999,
                           "stroke": {"color": C["outline"], "thickness": 2},
                           "gradient": T["buttons"]["amber" if streak > 1 else "inactive"]}, parent=frame)
    kit.text({"Name": "Text", "text": "×" + f"{streak:g}".replace(".", ","), "font": "number", "size": int(h * 0.36),
              "Size": sc(1, 1), "ZIndex": 5}, st)
    kit.text({"Name": "Tag", "text": "SERIE", "font": "title", "size": max(9, int(h * 0.2)), "AnchorPoint": (0.5, 0.5),
              "Position": U(0.5, 0, 0, -1), "Size": off(0, 12), "AutomaticSize": "X", "ZIndex": 6}, st)
    return frame


def build_hud_layer(kit, ctx, state):
    m = hud_metrics(ctx)
    margin = m["margin"]
    root = ctx.screen("hud")
    holder = kit.new("Frame", {"Name": "Hud", "Size": sc(1, 1)}, root)
    container = kit.new("Frame", {"Name": "Layout", "Size": sc(1, 1)}, holder)
    n = len(SIDE_BUTTONS)
    rows = math.ceil(n / m["cols"])
    grid_w = m["cols"] * m["button"] + (m["cols"] - 1) * m["gapX"]
    grid_h = rows * m["button"] + (rows - 1) * m["gapY"]
    cur_over = m["currencyH"] * 0.25
    luck_over = m["luckH"] * 0.33
    cw, ch = m["currencyW"], m["currencyH"]
    if m["touch"]:
        build_luck(kit, container, m, (0, 0), off(margin + luck_over, margin), state["luck"], state["streak"])
        x = margin + luck_over + m["luckW"] + 12 + cur_over
        y = margin + m["luckH"] / 2
        coins = kit.currency({"parent": container, "name": "Coins", "icon": "coins", "value": state["coins"],
                              "size": (cw, ch), "anchor": (0, 0.5), "position": off(x, y)})
        x += cw + 12 + cur_over
        kit.currency({"parent": container, "name": "Fossils", "icon": "currency", "value": state["fossils"],
                      "size": (cw, ch), "anchor": (0, 0.5), "position": off(x, y)})["ZIndex"] = 2
    else:
        coins = kit.currency({"parent": container, "name": "Coins", "icon": "coins", "value": state["coins"],
                              "size": (cw, ch), "anchor": (0, 1), "position": U(0, margin + cur_over, 1, -margin)})
        kit.currency({"parent": container, "name": "Fossils", "icon": "currency", "value": state["fossils"],
                      "size": (cw, ch), "anchor": (0, 1),
                      "position": U(0, margin + 2 * cur_over + cw + 12, 1, -margin)})["ZIndex"] = 2
        build_luck(kit, container, m, (0, 1), U(0, margin + luck_over, 1, -(margin + ch + 12)), state["luck"],
                   state["streak"])
    coins["ZIndex"] = 2
    # Pet-Rate "+X/s"
    pr = kit.new("Frame", {"Name": "PetRate", "AnchorPoint": (1, 0.5), "Position": U(1, 6, 0, 0),
                           "Size": off(0, 18 if m["compact"] else 20), "AutomaticSize": "X",
                           "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 6, "corner": 999,
                           "stroke": {"color": C["outline"], "thickness": 2}, "pad": {"l": 6, "r": 6},
                           "gradient": T["buttons"]["confirm"]}, coins)
    kit.text({"Name": "Text", "text": f"+{TH.abbreviate(state['petRate'])}/s", "font": "number",
              "size": 12 if m["compact"] else 14, "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "ZIndex": 7}, pr)

    # Menü-Knöpfe
    if m["touch"]:
        grid = kit.new("Frame", {"Name": "Menu", "Position": off(margin + 2, margin + m["luckH"] + 12),
                                 "Size": off(grid_w, grid_h), "ZIndex": 2}, container)
    else:
        grid = kit.new("Frame", {"Name": "Menu", "AnchorPoint": (0, 0.5), "Position": U(0, margin + 4, 0.5, -24),
                                 "Size": off(grid_w, grid_h), "ZIndex": 2}, container)
    for index, (bid, label, icon, color) in enumerate(SIDE_BUTTONS):
        col, row = index % m["cols"], index // m["cols"]
        h = kit.round_button({"parent": grid, "name": "Side_" + bid, "icon": icon, "label": label, "color": _pair(color),
                              "size": m["button"], "zIndex": 2,
                              "position": off(col * (m["button"] + m["gapX"]), row * (m["button"] + m["gapY"]))})
        _badge_text(kit, h["button"], state["badges"].get(bid))
        if bid == "Playtime":
            cap = h["button"].find("Caption")
            cap["Text"] = state["playtimeCaption"]
            cap["TextColor3"] = C["luck"] if state["playtimeState"] == "ready" else C["text"]

    # Unten Mitte
    fight = kit.candy({"parent": container, "name": "Fight", "text": "KÄMPFEN", "icon": "battle", "color": "deny",
                       "size": (m["fightW"], m["fightH"]), "textSize": int(m["fightH"] * 0.46), "anchor": (0.5, 1),
                       "position": U(0.5, 0, 1, -margin), "zIndex": 2})
    _badge_text(kit, fight["button"], state["badges"].get("Battle"))
    pb = margin + m["fightH"] + HUD["bottomGap"]
    prog = kit.new("TextButton", {"Name": "AgeProgress", "Text": "", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -pb),
                                  "Size": off(m["progressW"], m["progressH"]), "BackgroundColor3": C["white"],
                                  "BackgroundTransparency": 0, "ZIndex": 2, "corner": 999,
                                  "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                                  "gradient": {"top": C["panelTop"], "bottom": C["field"]}, "textStroke": False,
                                  "list": {"dir": "H", "gap": 6, "ha": "Center", "va": "Center"},
                                  "pad": {"l": 10, "r": 10}}, container)
    kit.icon("battle", int(m["progressH"] * 0.8), prog, {"LayoutOrder": 1, "ZIndex": 3})
    kit.text({"Name": "Label", "text": state["ageProgress"], "font": "title", "size": int(m["progressH"] * 0.52),
              "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "LayoutOrder": 2, "ZIndex": 3}, prog)
    if state.get("rebirthReady"):
        kit.candy({"parent": container, "name": "RebirthReady", "text": state["readyLabel"], "icon": "rebirth",
                   "color": "amber", "size": (m["readyW"], m["readyH"]), "textSize": int(m["readyH"] * 0.44),
                   "anchor": (0.5, 1), "position": U(0.5, 0, 1, -(pb + m["progressH"] + HUD["bottomGap"])), "zIndex": 2,
                   "sweep": 0.55})
    return m


def build_boost_bar(kit, ctx, boosts):
    root = ctx.screen("hud")
    holder = kit.new("Frame", {"Name": "ActiveBoosts", "Size": sc(1, 1), "ZIndex": 3, "Visible": len(boosts) > 0}, root)
    touch = ctx.touch
    size = BOOSTS["pillTouch"] if touch else BOOSTS["pill"]
    gap = BOOSTS["gapTouch"] if touch else BOOSTS["gap"]
    margin = T["device"]["margin"]
    over = math.ceil((size[1] + 6) * 0.2)
    bar = kit.new("Frame", {"Name": "Bar", "AnchorPoint": (1, 0) if touch else (0.5, 0),
                            "Position": U(1, -margin, 0, BOOSTS["top"]) if touch else U(0.5, 0, 0, BOOSTS["top"]),
                            "Size": off(0, size[1] + 6), "AutomaticSize": "X", "ZIndex": 3,
                            "pad": {"l": over, "t": 3},
                            "list": {"dir": "H", "gap": gap + over, "ha": "Center", "va": "Center"}}, holder)
    count = BOOSTS["maxPillsTouch"] if touch else BOOSTS["maxPills"]
    h = size[1]
    cs = h + 6
    for index, boost in enumerate(boosts[:count], 1):
        frame = kit.new("TextButton", {"Name": f"Boost{index}", "Text": "", "Size": off(size[0] - cs * 0.2, h),
                                       "LayoutOrder": index, "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
                                       "ZIndex": 3, "corner": 999,
                                       "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                                       "gradient": {"top": C["panelTop"], "bottom": C["field"]}, "textStroke": False}, bar)
        icon, color_key = BOOST_LOOKS.get(boost["id"], ("boost", "info"))
        circle = kit.new("Frame", {"Name": "Circle", "AnchorPoint": (0.5, 0.5), "Position": U(0, cs * 0.3, 0.5, 0),
                                   "Size": off(cs, cs), "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
                                   "ZIndex": 4, "corner": 999,
                                   "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                                   "gradient": T["buttons"][COLOR_PAIRS.get(color_key, "info")]}, frame)
        kit.icon(icon, int(cs * 0.66), circle, {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.45), "ZIndex": 6})
        rem = boost["remaining"]
        tl = kit.text({"Name": "Time", "text": BOOSTS["sessionText"] if rem < 0 else _duration(rem), "font": "number",
                       "size": int(h * 0.5), "AnchorPoint": (0, 0.5), "Position": U(0, cs * 0.8 + 4, 0.5, 0),
                       "Size": U(1, -(cs * 0.8 + 10), 1, 0), "TextScaled": True, "ZIndex": 5}, frame)
        _text_limit(tl, int(h * 0.5), 9)
        mult = kit.new("Frame", {"Name": "Mult", "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 1, -2),
                                 "Size": off(0, int(h * 0.42)), "AutomaticSize": "X", "BackgroundColor3": C["field"],
                                 "BackgroundTransparency": 0, "ZIndex": 7, "corner": 999,
                                 "stroke": {"color": C["outline"], "thickness": 2}, "pad": {"l": 4, "r": 4},
                                 "Visible": bool(boost.get("mult"))}, circle)
        kit.text({"Name": "Text", "text": boost.get("mult", ""), "font": "title", "size": int(h * 0.32),
                  "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "ZIndex": 8}, mult)
    extra = len(boosts) - count
    more = kit.new("Frame", {"Name": "More", "Size": off(0, int(h * 0.7)), "AutomaticSize": "X", "LayoutOrder": count + 1,
                             "BackgroundColor3": C["field"], "BackgroundTransparency": 0.1, "ZIndex": 3, "corner": 999,
                             "stroke": {"color": C["outline"], "thickness": 2}, "pad": {"l": 8, "r": 8},
                             "Visible": extra > 0}, bar)
    kit.text({"Name": "Text", "text": f"+{extra}", "font": "title", "size": int(h * 0.42), "Size": U(0, 0, 1, 0),
              "AutomaticSize": "X", "ZIndex": 4}, more)


def _duration(seconds):
    s = max(0, int(seconds))
    h, m, sec = s // 3600, (s % 3600) // 60, s % 60
    return f"{h}:{m:02d}:{sec:02d}" if h > 0 else f"{m}:{sec:02d}"


def hud_state():
    rebirth = _read("shared", "Config", "Rebirth.luau")
    return {
        "luck": "12,5", "streak": 1.5, "coins": 12500, "fossils": 850, "petRate": 45,
        "badges": {"Inventory": "!", "Trade": "1", "Playtime": "2", "Rebirth": "!", "Menu": "!"},
        "playtimeCaption": "Abholen", "playtimeState": "ready",
        "ageProgress": "Kreide · Trainer 2/3", "rebirthReady": True, "readyLabel": _string(rebirth, "hudReadyLabel"),
    }


def build_hud(ctx):
    kit = Kit(ctx)
    m = build_hud_layer(kit, ctx, hud_state())
    build_boost_bar(kit, ctx, [
        {"id": "luckBoost", "remaining": 272, "mult": "×2"},
        {"id": "potion", "remaining": 725, "mult": "×2"},
        {"id": "pass_TripleOpen", "remaining": 1690},
    ])
    if ctx.touch:
        # Joystick-Zone (nur Anmerkung im Bild, nicht im Spiel)
        top = ctx.screen("toasts")
        zw, zh = HUD["joystickZone"]
        zone = kit.new("Frame", {"Name": "JoystickZone", "AnchorPoint": (0, 1), "Position": U(0, 0, 1, 0),
                                 "Size": off(zw, zh), "BackgroundColor3": (255, 80, 80), "BackgroundTransparency": 0.85,
                                 "stroke": {"color": (255, 120, 120), "thickness": 2}}, top)
        ring = kit.new("Frame", {"Name": "Ring", "AnchorPoint": (0.5, 0.5), "Position": U(0, 72, 1, -108),
                                 "Size": off(100, 100), "BackgroundColor3": C["white"], "BackgroundTransparency": 0.8,
                                 "corner": 999, "stroke": {"color": C["white"], "thickness": 3, "transparency": 0.3}},
                       zone)
        kit.new("Frame", {"Name": "Knob", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": off(42, 42),
                          "BackgroundColor3": C["white"], "BackgroundTransparency": 0.55, "corner": 999}, ring)
        kit.text({"Name": "Note", "text": "Roblox-Joystick: frei", "size": 12, "AnchorPoint": (0, 0),
                  "Position": off(6, 4), "Size": off(160, 14), "align": "Left"}, zone)
        ctx.notes.append(f"Rot: Bereich unten links ({zw}×{zh} virtuell, Hud.luau SETTINGS.joystickZone) bleibt frei "
                         "für den Roblox-Joystick. Glück, Münzen, Fossilien oben links, Menü 4×2 darunter, Boosts oben "
                         "rechts (2 + \"+1\").")
    else:
        ctx.notes.append("PC: Glück über Münzen/Fossilien unten links (Prompt), Menü 2×4 links, KÄMPFEN unten Mitte, "
                         "darüber Zeitalter-Fortschritt und \"Rebirth bereit!\", Boosts oben Mitte.")
    ctx.notes.append(f"Beispiel: Glück 12,5 (Serie ×1,5), 12,5K Münzen (+45/s Pets), 850 Fossilien, 2 Spielzeit-"
                     f"Belohnungen abholbar, Boosts 2× Glück, Glückstrank, Triple Open gratis. Metrik: "
                     f"{'kompakt' if m['compact'] else 'normal'}, {'Touch' if m['touch'] else 'Maus'}.")


# ============================================================================ Trait-Wahl (TraitPick.luau)
TP = {"cardWidth": 330, "cardHeight": 440, "cardGap": 32, "cardGapCompact": 14, "cardRatio": 0.75,
      "titleSize": 54, "titleSizeCompact": 30, "subtitleSize": 19, "subtitleSizeCompact": 13,
      "rerollSize": (300, 58), "rerollSizeCompact": (230, 42), "stars": {"Common": 1, "Rare": 2, "Epic": 3,
                                                                          "Legendary": 3}}
LEVEL_PAIR = {"top": (255, 226, 122), "bottom": (255, 176, 32)}


def _decimal(value, decimals):
    text = f"{value:.{decimals}f}"
    if "." in text:
        text = text.rstrip("0").rstrip(".")
    return text.replace(".", ",")


def _format_value(effect, total):
    if effect in ("comboWindow", "blockWindow"):
        return "+" + _decimal(total, 2) + " s"
    pct = _decimal(total * 100, 1) + " %"
    return pct if effect in ("packDiscount", "fusionDiscount") else "+" + pct


def trait_card(tid, index, stacks=0):
    src = _read("shared", "Config", "Traits.luau")
    block = src.split(f'id = "{tid}"', 1)[1].split("\n\t},", 1)[0]

    def field(k):
        m = re.search(rf'^\s*{k} = "([^"]*)",', block, re.M) or re.search(rf'^\s*{k} = ([^,\n]*),', block, re.M)
        return m.group(1) if m else None
    tier, effect, value = field("tier"), field("effect"), float(field("value"))
    tier_names = dict(re.findall(r'^\s*(\w+) = "([^"]*)",', src.split("Traits.tierNames = {", 1)[1].split("}", 1)[0], re.M))
    text = field("text").replace("{value}", _format_value(effect, value))
    return {"index": index, "id": tid, "name": field("name"), "tier": tier, "tierName": tier_names.get(tier, tier),
            "icon": field("icon"), "text": text, "stacks": stacks, "level": stacks + 1,
            "ownedText": f"Hast du: {_format_value(effect, value * stacks)}" if stacks > 0 else None}


def build_trait_card(kit, parent, card, order, w, h, position):
    style = TH.rarity(card["tier"])
    color = style["color"]
    s = w / TP["cardWidth"]
    compact = w < 220
    pad = max(6, int(10 * s))
    radius = int(16 * s) + 2
    btn = kit.new("TextButton", {"Name": f"Card{order}", "Text": "", "AnchorPoint": (0.5, 0.5), "Position": position,
                                 "Size": off(w, h), "ZIndex": 3, "textStroke": False}, parent)
    if style["effect"] == "goldPulse":
        aura = T["card"]["auraSize"]
        kit.new("Frame", {"Name": "Aura", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                          "Size": U(1, aura * 2, 1, aura * 2), "BackgroundColor3": color,
                          "BackgroundTransparency": (T["card"]["auraMin"] + T["card"]["auraMax"]) / 2, "ZIndex": 2,
                          "corner": radius + aura}, btn)
    face = kit.new("Frame", {"Name": "Face", "Size": sc(1, 1), "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
                             "ZIndex": 3, "corner": radius, "stroke": {"color": C["outline"], "thickness": 4},
                             "gradient": {"top": TH.shade(color, 1.12), "bottom": TH.shade(color, 0.68)}}, btn)
    kit.studs(face, w, h, 0.88, 3)
    kit.new("Frame", {"Name": "Inner", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": U(1, -7, 1, -7),
                      "ZIndex": 4, "corner": radius - 3,
                      "stroke": {"color": C["white"], "thickness": 2, "transparency": 0.55}}, face)
    row_h = max(22, int(40 * s))
    inner_w = w - 2 * pad
    lv = kit.new("Frame", {"Name": "Level", "Position": off(pad, pad), "Size": off(int(inner_w * 0.36), row_h),
                           "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 6, "corner": 999,
                           "stroke": {"color": C["outline"], "thickness": 3}, "gradient": LEVEL_PAIR}, face)
    kit.text({"Name": "Text", "text": f"LV {card['level']}", "font": "title", "size": int(row_h * 0.62),
              "Size": sc(1, 1), "ZIndex": 7}, lv)
    tier = kit.new("Frame", {"Name": "Tier", "AnchorPoint": (1, 0), "Position": U(1, -pad, 0, pad),
                             "Size": off(int(inner_w * 0.58), row_h), "BackgroundColor3": C["white"],
                             "BackgroundTransparency": 0, "ZIndex": 6, "corner": 999,
                             "stroke": {"color": C["outline"], "thickness": 3},
                             "gradient": {"top": TH.shade(color, 0.95), "bottom": TH.shade(color, 0.62)}}, face)
    tt = kit.text({"Name": "Text", "text": card["tierName"], "font": "title", "size": int(row_h * 0.6),
                   "Size": U(1, -8, 1, 0), "Position": off(4, 0), "TextScaled": True, "ZIndex": 7}, tier)
    _text_limit(tt, int(row_h * 0.6), 9)
    image_y = pad + row_h + int(pad * 0.7)
    image_h = int(h * 0.4)
    image = kit.new("Frame", {"Name": "Image", "Position": off(pad, image_y), "Size": off(inner_w, image_h),
                              "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ClipsDescendants": True,
                              "ZIndex": 5, "corner": max(8, radius - 4), "stroke": {"color": C["outline"], "thickness": 3},
                              "gradient": {"top": TH.lerp(color, C["white"], 0.82),
                                           "bottom": TH.lerp(color, C["white"], 0.55)}}, face)
    rays = kit.rays(image, False, 5, kit.t + order * 0.7)
    rays["Position"] = sc(0.5, 0.5)
    vp = kit.new("ViewportFrame", {"Name": "Mascot", "Size": sc(1, 1), "ZIndex": 6}, image)
    img = assets.dino_image("TyrannosaurusRex")
    if img is not None:
        vp["_img"] = img
    prop = int(image_h * 0.42)
    kit.icon(card["icon"] or "star", prop, image, {"Name": "Prop", "AnchorPoint": (0.5, 0.5),
                                                   "Position": U(1, -int(prop * 0.55), 1, -int(prop * 0.5)),
                                                   "Rotation": 14, "ZIndex": 8})
    banner_y = image_y + image_h + int(pad * 0.5)
    banner_h = max(28, int(h * 0.125))
    over = max(4, int(7 * s))
    banner = kit.new("Frame", {"Name": "Banner", "Position": off(-over, banner_y), "Size": U(1, over * 2, 0, banner_h),
                               "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 8,
                               "corner": max(8, radius - 6), "stroke": {"color": C["outline"], "thickness": 3},
                               "gradient": {"top": TH.shade(color, 1.02), "bottom": TH.shade(color, 0.7)}}, face)
    kit.studs(banner, w + over * 2, banner_h, 0.86, 8)
    nl = kit.text({"Name": "Name", "text": card["name"], "font": "title", "size": int(banner_h * 0.6),
                   "Position": off(6, 0), "Size": U(1, -12, 1, 0), "TextScaled": True, "ZIndex": 9}, banner)
    _text_limit(nl, int(banner_h * 0.6), 10)
    box_y = banner_y + banner_h + int(pad * 0.6)
    star = max(18, int(28 * s))
    box_h = h - box_y - int(star * 0.55) - 2
    box = kit.new("Frame", {"Name": "Effect", "Position": off(pad, box_y), "Size": off(inner_w, box_h),
                            "BackgroundColor3": TH.lerp(C["field"], color, 0.2), "BackgroundTransparency": 0,
                            "ZIndex": 5, "corner": max(8, radius - 6), "stroke": {"color": C["outline"], "thickness": 2},
                            "pad": {"l": 6, "r": 6, "t": 4, "b": 4},
                            "list": {"dir": "V", "gap": 2, "ha": "Center", "va": "Center"}}, face)
    owned = bool(card.get("ownedText"))
    es = 13 if compact else int(19 * s)
    kit.text({"Name": "Text", "text": card["text"], "font": "text", "size": es,
              "Size": U(1, 0, 0.66 if owned else 1, 0), "TextWrapped": True, "LayoutOrder": 1, "ZIndex": 6}, box)
    if owned:
        ot = kit.text({"Name": "Owned", "text": card["ownedText"], "font": "text", "size": max(10, es - 4),
                       "color": C["textDim"], "Size": U(1, 0, 0.3, 0), "TextScaled": True, "LayoutOrder": 2,
                       "ZIndex": 6}, box)
        _text_limit(ot, max(10, es - 4), 8)
    filled = TP["stars"].get(card["tier"], 1)
    for i, x in enumerate((0.17, 0.5, 0.83), 1):
        kit.text({"Name": f"Star{i}", "text": "★", "font": "title", "size": star,
                  "color": C["level"] if i <= filled else TH.shade(color, 0.45), "AnchorPoint": (0.5, 0.5),
                  "Position": U(x, 0, 1, -2), "Size": off(star, star), "ZIndex": 10}, face)
    if style["effect"] in ("sweep", "goldPulse"):
        kit.sweep(face, radius, 11, 0.62 if order == 1 else None)
    return btn


def build_traits(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    vp_w, vp_h = ctx.viewport
    compact = TH.is_compact(vp_w, vp_h)
    traits = _read("shared", "Config", "Traits.luau")
    monet = _read("shared", "Config", "Monetization.luau")
    price = int(re.search(r'key = "TraitReroll",.*?priceRobux = (\d+)', monet, re.S).group(1))
    cards = [trait_card("LuckGold", 1), trait_card("PackDiscount", 2), trait_card("HybridPower", 3, stacks=1)]
    root = ctx.screen("menus")
    holder = kit.new("Frame", {"Name": "TraitPick", "Size": sc(1, 1), "ZIndex": 50}, root)
    kit.dim(holder, 1)
    content = kit.new("Frame", {"Name": "Content", "Size": sc(1, 1), "ZIndex": 2}, holder)
    margin = T["device"]["margin"]
    title_size = TP["titleSizeCompact"] if compact else TP["titleSize"]
    sub_size = TP["subtitleSizeCompact"] if compact else TP["subtitleSize"]
    reroll = TP["rerollSizeCompact"] if compact else TP["rerollSize"]
    gap = TP["cardGapCompact"] if compact else TP["cardGap"]
    after_title = 4 if compact else 10
    after_cards = 12 if compact else 30
    fixed = title_size + 2 + sub_size + after_title + after_cards + reroll[1]
    n = len(cards)
    card_h = min(TP["cardHeight"], vp_h - fixed - 2 * (6 if compact else margin))
    card_w = min(TP["cardWidth"], int((vp_w - 2 * margin - (n - 1) * gap) / n))
    card_w = min(card_w, int(card_h * TP["cardRatio"]))
    card_h = min(card_h, int(card_w / TP["cardRatio"]))
    total = fixed + card_h
    top = int(max(4 if compact else margin, (vp_h - total) / 2))
    pick_title = _string(traits, "pickTitle")
    kit.text({"Name": "Title", "text": pick_title + "!", "font": "title", "size": title_size, "color": C["level"],
              "textStroke": max(3, int(title_size * 0.09)), "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, top),
              "Size": U(1, -2 * (S["closeButton"] + margin), 0, title_size + 2), "ZIndex": 3}, content)
    kit.text({"Name": "Subtitle", "text": "Belohnung für Rebirth 3 · gehört dir für immer", "font": "text",
              "size": sub_size, "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, top + title_size + 2),
              "Size": U(1, -2 * (S["closeButton"] + margin), 0, sub_size + 2), "ZIndex": 3}, content)
    kit.close_button({"parent": content, "anchor": (1, 0), "position": U(1, -margin, 0, margin), "zIndex": 20})
    cards_top = top + title_size + 2 + sub_size + after_title
    row_w = n * card_w + (n - 1) * gap
    for index, card in enumerate(cards, 1):
        x = -row_w / 2 + (index - 1) * (card_w + gap) + card_w / 2
        build_trait_card(kit, content, card, index, card_w, card_h, U(0.5, x, 0, cards_top + card_h / 2))
    b = kit.candy({"parent": content, "name": "Reroll", "text": _string(traits, "rerollButton"), "icon": "🎲",
                   "color": "robux", "size": reroll, "anchor": (0.5, 0),
                   "position": U(0.5, 0, 0, cards_top + card_h + after_cards), "textSize": 17 if compact else 24,
                   "zIndex": 6})
    inner = b["body"].find("Content")
    chip = kit.new("Frame", {"Name": "Price", "Size": off(0, reroll[1] - T["candy"]["lipHeight"] - (12 if compact else 18)),
                             "AutomaticSize": "X", "LayoutOrder": 3, "BackgroundColor3": C["field"],
                             "BackgroundTransparency": 0.1, "ZIndex": 10, "corner": 999,
                             "stroke": {"color": C["outline"], "thickness": 2}, "pad": {"l": 8, "r": 8}}, inner)
    kit.text({"Name": "Text", "text": f"R$ {TH.integer(price)}", "font": "number", "size": 14 if compact else 19,
              "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "ZIndex": 11}, chip)
    ctx.notes.append(f"Karten {card_w}×{card_h} virtuell. Beispiel-Angebot aus Config/Traits: Goldgräber (Episch), "
                     "Schnäppchen (Episch), Hybrid-Kraft (Selten, schon 1× gewählt: LV 2, \"Hast du\"). Maskottchen = "
                     "T-Rex-Vorschau statt ViewportFrame, Trait-Icon als Requisit unten rechts. Sweep auf Karte 1 "
                     "als Standbild. X = \"Später\".")


# ============================================================================ Spielzeit (PlaytimeController)
PT = {"panelSize": (1060, 600), "bigWidth": 300, "bigWidthCompact": 196, "gap": 16, "gapCompact": 8,
      "bottomHeight": 44, "bottomHeightCompact": 30, "claimAllWidth": 220, "claimAllWidthCompact": 160,
      "skipWidth": 268, "skipWidthCompact": 206, "skipHeight": 46, "skipHeightCompact": 36,
      "tileColors": ["collect", "progress", "economy", "robux", "social", "diamond"], "tileStudsTransparency": 0.86}
KIND_ICONS = {"Coins": "coins", "Potion": "potion", "Currency": "currency", "Boost": "boost", "SessionPass": "pass"}
PASS_ICONS = {"TripleOpen": "pack", "AutoOpen": "draw", "FastOpen": "speed", "Luck2x": "luck"}


def _tile_pair(index):
    key = PT["tileColors"][(index - 1) % len(PT["tileColors"])]
    pair = T["families"].get(key) or T["buttons"].get(key)
    if pair:
        return pair
    base = TH.variant("Diamond")["color"]
    return {"top": TH.shade(base, 1.15), "bottom": TH.shade(base, 0.6)}


def playtime_rewards():
    src = _read("shared", "Config", "PlaytimeRewards.luau")
    rows = []
    for line in src.split("PlaytimeRewards.rewards", 1)[1].split("\n}", 1)[0].splitlines():
        m = re.search(r"\{ minutes = (\d+), kind = \"(\w+)\"(.*)\}", line)
        if not m:
            continue
        rest = m.group(3)
        r = {"minutes": int(m.group(1)), "kind": m.group(2), "big": "big = true" in rest}
        for key in ("amount", "seconds", "passKey"):
            mm = re.search(rf'{key} = ("?)([^",]+)\1', rest)
            if mm:
                v = mm.group(2).strip()
                # Zahl oder Produkt wie "5 * 60" aus der Config
                r[key] = v if key == "passKey" else math.prod(int(x) for x in v.split("*"))
        rows.append(r)
    tsrc = src.split("PlaytimeRewards.texts = {", 1)[1]
    texts = {k: _string(tsrc, k) for k in ("title", "statusClaimed", "statusReady", "statusLocked", "skipAllLabel",
                                          "claim", "sessionTitle", "potionName")}
    return rows, texts


def reward_texts(r):
    kind = r["kind"]
    if kind == "Coins":
        return "+" + TH.abbreviate(r.get("amount", 0)), "Münzen"
    if kind == "Currency":
        return "+" + TH.abbreviate(r.get("amount", 0)), "Fossilien"
    if kind == "Potion":
        return f"{round(r.get('seconds', 0) / 60)} Min.", "Glückstrank"
    if kind == "Boost":
        return f"{round(r.get('seconds', 0) / 60)} Min.", {"TripleOpen": "Triple Open", "AutoOpen": "Auto Open",
                                                           "FastOpen": "Fast Open"}.get(r.get("passKey"), "Boost")
    if kind == "SessionPass":
        return "Gamepass", "zufällig, bis du gehst"
    return kind, ""


def build_tile(kit, parent, r, pair, w, h, position, big, compact, status):
    radius = T["corner"]["card"] + 2
    frame = kit.new("Frame", {"Name": f"Tile_{r['minutes']}", "Position": position, "Size": off(w, h),
                              "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 5, "corner": radius,
                              "stroke": {"color": C["outline"], "thickness": T["stroke"]["card"]}}, parent)
    if big:
        G.Inst("UIGradient", {"Name": "Rainbow", "Color": TH.rainbow_sequence(), "Rotation": 35}, frame)
        kit.new("Frame", {"Name": "Shade", "Size": sc(1, 1), "BackgroundColor3": C["dim"], "BackgroundTransparency": 0.72,
                          "ZIndex": 5, "corner": radius}, frame)
    else:
        kit.gradient(frame, pair)
    kit.studs(frame, w, h, PT["tileStudsTransparency"], 5)
    kit.new("Frame", {"Name": "Inner", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": U(1, -6, 1, -6),
                      "ZIndex": 6, "corner": radius - 3,
                      "stroke": {"color": C["white"], "thickness": 2, "transparency": 0.6}}, frame)
    time_size = int(min(max(h * 0.14, 13), 30 if big else 24))
    time_top = int(h * 0.04)
    time_bottom = time_top + time_size + 2
    button_h = int(min(max(h * (0.13 if big else 0.24), 24), 50))
    bottom_pad = 5 if compact else 8
    status_top = h - bottom_pad - button_h
    show_name = big or not compact
    name_size = int(min(max(h * (0.05 if big else 0.075), 10), 16))
    name_y = status_top - 3 - (name_size + 2 if show_name else 0)
    amount_size = int(min(max(h * (0.08 if big else 0.12), 12), 30 if big else 22))
    amount_y = name_y - (amount_size + 2)
    kit.text({"Name": "Time", "text": f"{r['minutes']} MIN", "font": "title", "size": time_size,
              "Position": off(0, time_top), "Size": U(1, 0, 0, time_size + 2), "ZIndex": 8}, frame)
    icon_bottom = amount_y + int(amount_size * 0.4)
    want = min(w * 0.62, h * 0.4) if big else h * 0.4
    icon_size = int(max(16, min(want, icon_bottom - time_bottom)))
    icon = KIND_ICONS.get(r["kind"], "gift")
    if r["kind"] == "Boost":
        icon = PASS_ICONS.get(r.get("passKey"), "boost")
    claimed = status[0] == "amber"
    kit.icon(icon, icon_size, frame, {"AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 0, int((time_bottom + icon_bottom) / 2)),
                                      "Rotation": -8, "ZIndex": 8, "TextTransparency": 0.45 if claimed else 0})
    amount, name = reward_texts(r)
    al = kit.text({"Name": "Amount", "text": amount, "font": "title", "size": amount_size, "AnchorPoint": (0.5, 0),
                   "Position": U(0.5, 0, 0, amount_y), "Size": U(1, -10, 0, amount_size + 2), "TextScaled": True,
                   "ZIndex": 8}, frame)
    _text_limit(al, amount_size, 9)
    nl = kit.text({"Name": "ItemName", "text": name, "font": "text", "size": name_size, "AnchorPoint": (0.5, 0),
                   "Position": U(0.5, 0, 0, name_y), "Size": U(1, -10, 0, name_size + 2), "TextScaled": True,
                   "ZIndex": 8, "Visible": show_name}, frame)
    _text_limit(nl, name_size, 8)
    kit.candy({"parent": frame, "name": "Status", "text": status[1], "color": status[0],
               "size": (w - (12 if compact else 18), button_h), "anchor": (0.5, 1), "position": U(0.5, 0, 1, -bottom_pad),
               "textSize": int(min(max(button_h * 0.48, 12), 22)), "zIndex": 9})
    if big:
        op = kit.new("Frame", {"Name": "OP", "AnchorPoint": (0.5, 0.5), "Position": U(1, -16, 0, 14),
                               "Size": off(46 if compact else 62, 26 if compact else 34), "Rotation": 12,
                               "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 12, "corner": 999,
                               "stroke": {"color": C["outline"], "thickness": 3}, "gradient": T["buttons"]["deny"]}, frame)
        kit.text({"Name": "Text", "text": "OP", "font": "title", "size": 18 if compact else 24, "Size": sc(1, 1),
                  "ZIndex": 13}, op)


def build_spielzeit(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    rewards, texts = playtime_rewards()
    monet = _read("shared", "Config", "Monetization.luau")
    price = int(re.search(r'key = "PlaytimeSkipAll",.*?priceRobux = (\d+)', monet, re.S).group(1))
    p = kit.panel({"root": ctx.screen("menus"), "name": "Playtime", "title": texts["title"], "icon": "gift",
                   "family": "economy", "size": PT["panelSize"]})
    compact = p["compact"]
    # "Alle überspringen" in der Kopfleiste
    right_pad = S["closeButton"] - S["closeOverhang"] + T["spacing"]["m"]
    skip_h = PT["skipHeightCompact"] if compact else PT["skipHeight"]
    skip = kit.candy({"parent": p["header"], "name": "SkipAll", "text": texts["skipAllLabel"], "icon": "⏩",
                      "color": "robux", "size": (PT["skipWidthCompact"] if compact else PT["skipWidth"], skip_h),
                      "anchor": (1, 0.5), "position": U(1, -right_pad, 0.5, 0), "textSize": 13 if compact else 17,
                      "zIndex": 7})
    chip = kit.new("Frame", {"Name": "Price", "Size": off(0, skip_h - T["candy"]["lipHeight"] - (10 if compact else 14)),
                             "AutomaticSize": "X", "LayoutOrder": 3, "BackgroundColor3": C["field"],
                             "BackgroundTransparency": 0.1, "ZIndex": 10, "corner": 999,
                             "stroke": {"color": C["outline"], "thickness": 2}, "pad": {"l": 7, "r": 7}},
                   skip["body"].find("Content"))
    kit.text({"Name": "Text", "text": f"R$ {TH.integer(price)}", "font": "number", "size": 13 if compact else 16,
              "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "ZIndex": 11}, chip)
    body = p["body"]
    bw, bh = p["body_size"]
    gap = PT["gapCompact"] if compact else PT["gap"]
    bottom_h = PT["bottomHeightCompact"] if compact else PT["bottomHeight"]
    grid_h = bh - bottom_h - gap
    grid = kit.new("Frame", {"Name": "Grid", "ZIndex": 5, "Size": off(bw, grid_h)}, body)
    small = [r for r in rewards if not r["big"]]
    bigs = [r for r in rewards if r["big"]]
    big_w = (PT["bigWidthCompact"] if compact else PT["bigWidth"]) if bigs else 0
    cols = max(1, math.ceil(len(small) / 2))
    rows = 2 if len(small) > cols else 1
    small_w = int((bw - big_w - (gap if bigs else 0) - (cols - 1) * gap) / cols)
    small_h = int((grid_h - (rows - 1) * gap) / rows)
    # Beispiel: 16:48 Spielzeit, 5 und 10 abgeholt, 15 bereit, 20 läuft (3:12), Rest gesperrt
    played = 16 * 60 + 48
    for index, r in enumerate(small, 1):
        col, row = (index - 1) % cols, (index - 1) // cols
        if r["minutes"] <= 10:
            status = ("amber", texts["statusClaimed"])
        elif r["minutes"] == 15:
            status = ("confirm", texts["statusReady"])
        elif r["minutes"] == 20:
            status = ("inactive", _duration(r["minutes"] * 60 - played))
        else:
            status = ("deny", texts["statusLocked"])
        build_tile(kit, grid, r, _tile_pair(index), small_w, small_h, off(col * (small_w + gap), row * (small_h + gap)),
                   False, compact, status)
    for index, r in enumerate(bigs, 1):
        big_h = int((grid_h - (len(bigs) - 1) * gap) / len(bigs))
        build_tile(kit, grid, r, T["families"]["economy"], big_w, big_h, U(1, -big_w, 0, (index - 1) * (big_h + gap)),
                   True, compact, ("deny", texts["statusLocked"]))
    bottom = kit.new("Frame", {"Name": "Bottom", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, bottom_h),
                               "BackgroundColor3": C["field"], "BackgroundTransparency": 0.2, "ZIndex": 5, "corner": 999,
                               "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, body)
    kit.icon("timer", bottom_h - 8, bottom, {"AnchorPoint": (0, 0.5), "Position": U(0, 8, 0.5, 0), "ZIndex": 6})
    kit.text({"Name": "Status", "text": f"{texts['sessionTitle']}: {_duration(played)}", "font": "number",
              "size": 14 if compact else 19, "align": "Left", "Position": off(bottom_h + 6, 0),
              "Size": U(0.55, -bottom_h, 1, 0), "ZIndex": 6}, bottom)
    claim_w = PT["claimAllWidthCompact"] if compact else PT["claimAllWidth"]
    kit.candy({"parent": bottom, "name": "ClaimAll", "text": texts["claim"], "icon": "gift", "color": "confirm",
               "size": (claim_w, bottom_h + (2 if compact else 4)), "anchor": (1, 0.5), "position": U(1, 2, 0.5, 0),
               "textSize": 14 if compact else 18, "zIndex": 7})
    ctx.notes.append(f"Tafel {p['size'][0]}×{p['size'][1]}, Felder {small_w}×{small_h}, gross {big_w}×{grid_h}. Tabelle aus "
                     "Config/PlaytimeRewards (5/10/15/20/25/30 Min., 60 Min. = zufälliger Gamepass bis Server-Verlassen). "
                     "Beispiel: 16:48 gespielt, 5 und 10 abgeholt, 15 bereit, 20 in 3:12. Regenbogen des 60-Min-Feldes "
                     "dreht sich im Spiel; \"OP\" pulsiert.")


# ============================================================================ Ablauf
SCREENS = {
    "hud": {"title": "HUD (MenuController/Hud.luau + BoostHud.luau)", "build": build_hud},
    "traits": {"title": "Trait-Wahl (MenuController/TraitPick.luau)", "build": build_traits,
               "ref": "01_Trait-Auswahl.png"},
    "spielzeit": {"title": "Spielzeit-Belohnungen (PlaytimeController)", "build": build_spielzeit,
                  "ref": "02_Spielzeit-Belohnungen.png"},
}


def run(names, devices, out, ss):
    os.makedirs(out, exist_ok=True)
    for name in names:
        spec = SCREENS[name]
        for dev in devices:
            t0 = time.time()
            ctx = neu.Ctx(dev, ss)
            spec["build"](ctx)
            img = neu.render(ctx, assets.lobby_background(ctx.W, ctx.H))
            path = os.path.join(out, f"{dev}_{name}.png")
            neu.caption(img, ctx, spec["title"], spec.get("notes", ()) + tuple(ctx.notes)).convert("RGB").save(path)
            print(f"  -> {path}  ({time.time() - t0:.1f} s)")
            if dev == "pc" and spec.get("ref"):
                cmp_img = neu.compare(img, spec["ref"], spec["title"])
                if cmp_img is not None:
                    cpath = os.path.join(out, f"vergleich_{name}.png")
                    cmp_img.convert("RGB").save(cpath)
                    print(f"  -> {cpath}")


def main(argv):
    names, devices, out, ss = [], ["pc", "phone"], DEFAULT_OUT, 2
    it = iter(argv)
    for a in it:
        if a == "--out":
            out = next(it)
        elif a == "--ss":
            ss = int(next(it))
        elif a == "--device":
            v = next(it)
            devices = ["pc", "phone"] if v == "both" else [v]
        elif a == "--list":
            for n, s in SCREENS.items():
                print(f"{n:12s} {s['title']}")
            return 0
        else:
            names.append(a)
    run(names or list(SCREENS), devices, out, ss)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
