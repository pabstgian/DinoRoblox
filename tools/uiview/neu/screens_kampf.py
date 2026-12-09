"""screens_kampf.py - Nachbau des Kampf-Ablaufs (P2-UI Kampf 09.12.2026) für tools/uiview/neu.

Bildschirme wie src/client/Controllers/BattleUIController (Lobby.luau, Flow.luau, Hud.luau, Portrait.luau,
ComboView.luau, Results.luau). Masse, Farben und Texte kommen aus Settings.luau (Tabellen Settings.kampf,
Settings.texts, Settings.keyHints) und aus UIStyle/Theme.luau (theme.py) - nicht abgeschrieben.
Trainer-Daten aus src/shared/Config/Trainers.luau, Seltenheiten aus src/shared/Data/DinoStats.luau.

Angenähert (im Bild beschriftet): Kampf-Arena als gemaltes Bild (Kamera schräg von hinten oben, eigener Dino vorne
links, Gegner hinten rechts), Dino-Modelle = Forma-Vorschau, Avatare = Klötzchen-Figuren, Lage der Schilder über
den Dinos aus dem gemalten Bild statt Arena:screenPoint, Kombo-Kreise (alter Util-Stil) vereinfacht.
Aufruf über kampf.py.
"""
from __future__ import annotations

import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

from PIL import Image, ImageDraw, ImageFilter  # noqa: E402

import neu  # noqa: E402  (setzt Pfade und Schrift-Ersatz)
import assets  # noqa: E402
import gui as G  # noqa: E402
import theme as TH  # noqa: E402
from kit import Kit, U, off, sc  # noqa: E402

ROOT = TH.ROOT
BATTLE = os.path.join(ROOT, "src", "client", "Controllers", "BattleUIController")
TT = TH.TH
C = TT["colors"]
S = TT["sizes"]
ROUND = 999


# ---------------------------------------------------------------------------- Settings.luau lesen
def _hex(s):
    return TH.hex_rgb(s)


def _value(raw):
    raw = raw.strip().rstrip(",").strip()
    m = re.fullmatch(r'Color3\.fromHex\("(#[0-9A-Fa-f]{6})"\)', raw)
    if m:
        return _hex(m.group(1))
    if raw.startswith("{") and raw.endswith("}"):
        inner = raw[1:-1].strip()
        if not inner:
            return []
        parts = re.findall(r'Color3\.fromHex\("#[0-9A-Fa-f]{6}"\)|"[^"]*"|-?\d+(?:\.\d+)?', inner)
        return [_value(p) for p in parts]
    if re.fullmatch(r"-?\d+(\.\d+)?", raw):
        return float(raw) if "." in raw else int(raw)
    m = re.fullmatch(r'"([^"]*)"', raw)
    if m:
        return m.group(1)
    if raw in ("true", "false"):
        return raw == "true"
    return raw


def load_settings_table(name, path=os.path.join(BATTLE, "Settings.luau")):
    """Settings.<name> = { ... } (verschachtelt, eine Angabe pro Zeile; Listen einzeilig oder Text-Zeilen)."""
    lines = open(path, encoding="utf-8").read().splitlines()
    start = next(i for i, ln in enumerate(lines) if re.match(r"^Settings\." + name + r"\s*=\s*\{", ln))
    stack = [{}]
    lists = [None]
    for ln in lines[start + 1:]:
        row = re.sub(r"\s--.*$", "", ln).strip()
        if row.startswith("--") or not row:
            continue
        if re.match(r"^\}", row):
            done = stack.pop()
            items = lists.pop()
            if not stack:
                return done
            key = done.pop("__key")
            stack[-1][key] = items if items else done
            continue
        m = re.match(r"^(\w+)\s*=\s*\{\s*$", row)
        if m:
            stack.append({"__key": m.group(1)})
            lists.append([])
            continue
        m = re.match(r"^\[?(\w+)\]?\s*=\s*(.+)$", row)
        if m:
            stack[-1][m.group(1)] = _value(m.group(2))
            continue
        if row.startswith('"'):
            lists[-1].append(_value(row))
    return stack[0]


K = load_settings_table("kampf")
KT = K["texts"]
KL = K["lobby"]
KH = K["hud"]
TX = load_settings_table("texts")
KEYS = load_settings_table("keyHints")


def mode_names():
    src = open(os.path.join(ROOT, "src", "shared", "Config", "Battle.luau"), encoding="utf-8").read()
    return dict(re.findall(r'^\s*(\w+) = \{ displayName = "([^"]+)"', src, re.M))


def arena_names():
    src = open(os.path.join(BATTLE, "Settings.luau"), encoding="utf-8").read()
    return dict(re.findall(r'(\w+) = \{\s*displayName = "([^"]+)"', src))


MODES = mode_names()
ARENAS = arena_names()


def rarity_of(dino_id):
    src = open(os.path.join(ROOT, "src", "shared", "Data", "DinoStats.luau"), encoding="utf-8").read()
    i = src.find("\n\t" + dino_id + " = {")
    if i < 0:
        return "Common"
    m = re.search(r'rarity = "(\w+)"', src[i:i + 3000])
    return m.group(1) if m else "Common"


def trainer_fights(age):
    src = open(os.path.join(ROOT, "src", "shared", "Config", "Trainers.luau"), encoding="utf-8").read()
    out = []
    pat = (r'\{ step = (\d), id = "(\w+)", kind = "(\w+)", name = "([^"]+)",\s*team = \{(.*?)\},\s*skill = [\d.]+, '
           r'reward = \{ coins = (\d+), fossils = (\d+) \} \}')
    for m in re.finditer(pat, src, re.S):
        if not m.group(2).startswith(age + "_"):
            continue
        team = [{"dinoId": d, "level": int(lv)} for d, lv in re.findall(r'dinoId = "(\w+)", level = (\d+)', m.group(5))]
        out.append({"step": int(m.group(1)), "id": m.group(2), "kind": m.group(3), "name": m.group(4), "team": team,
                    "reward": {"coins": int(m.group(6)), "fossils": int(m.group(7))}})
    return out


def fmt_time(seconds):
    s = max(0, int(seconds))
    return f"{s // 60}:{s % 60:02d}"


def outfit_of(name):
    """Wie Settings.outfitOf (gleiche Rechnung)."""
    h = 7
    for ch in (name or "Bot").encode("utf-8"):
        h = (h * 31 + ch) % 2147483647
    A = K["avatar"]
    return {"skin": A["skin"][h % len(A["skin"])], "shirt": A["shirts"][(h // 7) % len(A["shirts"])],
            "pants": A["pants"][(h // 53) % len(A["pants"])], "cap": (h // 13) % 3 == 0,
            "capColor": A["shirts"][(h // 101) % len(A["shirts"])]}


def compact_of(ctx):
    return TH.is_compact(*ctx.viewport)


def _pick(ctx):
    c = compact_of(ctx)
    return lambda pc, small: small if c else pc


def demo_team():
    import demo_data as D
    items = D.build(30)
    return items


# ---------------------------------------------------------------------------- Bausteine wie Hud.luau
def bar(kit, parent, o):
    frame = kit.new("Frame", {"Name": o.get("name", "Bar"), "Size": o["size"], "Position": o.get("position", U()),
                              "AnchorPoint": o.get("anchor", (0, 0)), "LayoutOrder": o.get("layoutOrder", 0),
                              "BackgroundColor3": C["field"], "BackgroundTransparency": 0, "ZIndex": o.get("zIndex", 2),
                              "corner": ROUND, "stroke": {"color": C["outline"],
                                                          "thickness": o.get("stroke", TT["stroke"]["field"] + 1)}},
                    parent)
    z = frame["ZIndex"]
    f = max(0.0, min(1.0, o.get("value", 1.0)))
    fill = kit.new("Frame", {"Name": "Fill", "Size": sc(f, 1), "BackgroundColor3": o.get("color", KH["hpHigh"]),
                             "BackgroundTransparency": 0, "ZIndex": z + 1, "corner": ROUND, "Visible": f > 0.002}, frame)
    G.Inst("UIGradient", {"Rotation": 90, "Color": [(0, (255, 255, 255)), (1, (190, 190, 190))]}, fill)
    kit.new("Frame", {"Name": "Gloss", "Position": off(4, 2), "Size": U(1, -8, 0.35, 0), "BackgroundColor3": C["white"],
                      "BackgroundTransparency": TT["candy"]["glossTransparency"], "ZIndex": z + 2, "corner": ROUND}, fill)
    kit.text({"Name": "Text", "text": o.get("text", ""), "font": "number", "size": o.get("textSize", 13),
              "Size": sc(1, 1), "ZIndex": z + 3}, frame)
    return frame


def avatar(kit, parent, unit, size, props=None):
    """Wie Hud.avatar: Kopfbild (hier: Platzhalter-Gesicht) bzw. Klötzchen-Gesicht mit Outfit."""
    outfit = outfit_of(unit["name"])
    p = {"Name": "Avatar", "Size": off(size, size), "BackgroundColor3": outfit["shirt"], "BackgroundTransparency": 0,
         "ZIndex": 3, "corner": ROUND, "stroke": {"color": C["outline"], "thickness": TT["stroke"]["button"]}}
    p.update(props or {})
    frame = kit.new("Frame", p, parent)
    z = frame["ZIndex"]
    face = kit.new("Frame", {"Name": "Face", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.56), "Size": sc(0.56, 0.56),
                             "BackgroundColor3": outfit["skin"], "BackgroundTransparency": 0, "ZIndex": z + 1,
                             "corner": 4, "stroke": {"color": C["outline"], "thickness": 2}}, frame)
    for x in (0.3, 0.7):
        kit.new("Frame", {"Name": "Eye", "AnchorPoint": (0.5, 0.5), "Position": sc(x, 0.45), "Size": sc(0.16, 0.2),
                          "BackgroundColor3": C["outline"], "BackgroundTransparency": 0, "ZIndex": z + 2}, face)
    if unit.get("boss"):
        kit.text({"Name": "Crown", "text": "👑", "size": int(size * 0.36), "AnchorPoint": (0.5, 0.5),
                  "Position": sc(0.5, 0.12), "Size": sc(0.6, 0.36), "ZIndex": z + 3}, frame)
    elif outfit["cap"]:
        kit.new("Frame", {"Name": "Cap", "AnchorPoint": (0.5, 1), "Position": sc(0.5, 0.32), "Size": sc(0.62, 0.14),
                          "BackgroundColor3": outfit["capColor"], "BackgroundTransparency": 0, "ZIndex": z + 2,
                          "corner": 3, "stroke": {"color": C["outline"], "thickness": 2}}, frame)
    return frame


def subtitle_of(state, unit):
    if unit.get("isYou"):
        return KT["youSub"]
    tr = state.get("trainer")
    if unit["side"] != state["yourSide"] and tr:
        if tr["kind"] == "Boss":
            return KT["bossSub"].replace("%s", tr["age"])
        return KT["trainerSub"].replace("%d", str(tr["step"])).replace("%s", tr["age"])
    if unit.get("boss"):
        return KT["boss"]
    return KT["youSub"] if unit["side"] == state["yourSide"] else KT["botSub"]


def portrait(kit, parent, size, dino, props=None, ko=False):
    """Wie Portrait.new + set + setKo."""
    colors = TH.card_colors(dino.get("rarity") or "Common")
    p = {"Name": "Portrait", "Size": off(size, size), "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
         "ZIndex": 2, "corner": TT["corner"]["card"],
         "stroke": {"color": C["outline"], "thickness": TT["stroke"]["card"]}}
    p.update(props or {})
    frame = kit.new("Frame", p, parent)
    z = frame["ZIndex"]
    G.Inst("UIGradient", {"Rotation": 90, "Color": [(0, colors["top"]), (1, colors["bottom"])]}, frame)
    img = assets.dino_image(dino.get("id"))
    kit.new("ImageLabel", {"Name": "Dino", "Size": U(1, -6, 1, -6), "Position": off(3, 3), "ZIndex": z + 1,
                           "Image": "x", "_img": img}, frame)
    kit.text({"Name": "Level", "text": f"Lv. {dino.get('level', 1)}", "size": max(11, int(size * 0.2)), "font": "number",
              "color": C["level"], "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -1), "Size": U(1, 0, 0.3, 0),
              "ZIndex": z + 3}, frame)
    if ko:
        box = kit.new("Frame", {"Name": "KO", "Size": sc(1, 1), "BackgroundColor3": KH["ko"], "BackgroundTransparency": 0.25,
                                "ZIndex": z + 4, "corner": TT["corner"]["card"]}, frame)
        kit.text({"Name": "Cross", "text": "✖", "size": int(size * 0.62), "color": KH["hpLow"], "Size": sc(1, 1),
                  "ZIndex": z + 5}, box)
    return frame


def own_overlay(kit, root, z, dim=True):
    """Eigene Abdunkelung + Halter (wie Lobby/Flow/Results)."""
    ov = kit.new("TextButton", {"Name": "Overlay", "Text": "", "Position": off(-2000, -2000), "Size": U(1, 4000, 1, 4000),
                                "BackgroundColor3": C["dim"],
                                "BackgroundTransparency": TT["anim"]["dimTransparency"] if dim else 1,
                                "ZIndex": z, "textStroke": False}, root)
    holder = kit.new("Frame", {"Name": "Holder", "Position": off(2000, 2000), "Size": U(1, -4000, 1, -4000),
                               "ZIndex": z + 1}, ov)
    return holder


# ---------------------------------------------------------------------------- Lobby
TABS = {"Trainer": (KT["tabTrainer"], "economy", "🏅"), "Ranked1v1": (KT["tabRanked"], "progress", "⚔️"),
        "Friendly": (KT["tabFriendly"], "social", "🤝"), "BossRaid": (KT["tabRaid"], "robux", "👹")}
MODE_ORDER = ["Trainer", "Ranked1v1", "Friendly", "BossRaid"]


def build_lobby(ctx, mode, team, inventory, pick_slot=None, age="Trias", won_steps=0, message="", message_color=None):
    kit = Kit(ctx)
    root = ctx.screen("battle")
    compact = compact_of(ctx)
    pick = _pick(ctx)
    holder = own_overlay(kit, root, 5)
    fights = trainer_fights(age)
    # Fuss-Knopf wie Lobby:_renderMain
    team_ok = len([t for t in team if t]) == 3
    if mode == "Trainer":
        nxt = next((f for f in fights if f["step"] == won_steps + 1), None)
        if nxt:
            main = (KT["trainerFooter"].replace("%s", nxt["name"]), "confirm", team_ok)
        else:
            main = (KT["trainerAllDone"], "inactive", False)
        info = KT["trainerProgress"].replace("%d", str(won_steps), 1)
    else:
        main = (KT["searchButton"], "confirm", team_ok)
        info = ""
    p = kit.panel({"root": holder, "dim": False, "name": "Kampf", "title": KT["title"], "icon": "battle",
                   "family": "progress", "size": (KL["width"], KL["height"]), "info": info,
                   "footer": [{"name": "Main", "text": main[0], "color": main[1], "enabled": main[2],
                               "size": (min(max(len(main[0]) * KL["footerCharWidth"] + 56, KL["footerButtonWidth"]),
                                            KL["footerButtonMaxWidth"]), S["buttonHeight"])}]})
    body = p["body"]
    tw, th = pick(KL["tabWidth"], KL["tabWidthCompact"]), pick(KL["tabHeight"], KL["tabHeightCompact"])
    kit.tabs({"parent": body, "vertical": True, "size": (tw, th), "selected": mode,
              "items": [{"id": k, "text": TABS[k][0], "color": TABS[k][1], "icon": None if compact else TABS[k][2]}
                        for k in MODE_ORDER]})
    tabs_w = tw + 12
    gap = pick(KL["gap"], KL["gapCompact"])
    area = kit.new("Frame", {"Name": "Area", "Position": off(tabs_w + gap, 0), "Size": U(1, -tabs_w - gap, 1, 0),
                             "ZIndex": 5}, body)
    cw, ch = pick(KL["teamCardWidth"], KL["teamCardWidthCompact"]), pick(KL["teamCardHeight"], KL["teamCardHeightCompact"])
    hs = pick(KL["headingSize"], KL["headingSizeCompact"])
    team_w = 3 * cw + 2 * gap
    tframe = kit.new("Frame", {"Name": "Team", "ZIndex": 5,
                               "Size": U(0, team_w, 1, -KL["messageHeight"]) if compact else U(1, 0, 0, hs + 4 + ch)}, area)
    kit.text({"Name": "Heading", "text": KT["team"], "font": "title", "size": hs, "align": "Left",
              "Size": off(team_w, hs + 2), "ZIndex": 6}, tframe)
    slots = kit.new("Frame", {"Name": "Slots", "Position": off(0, hs + 4), "Size": off(team_w, ch), "ZIndex": 6,
                              "list": {"dir": "H", "gap": gap, "va": "Top"}}, tframe)
    for slot in range(1, 4):
        entry = team[slot - 1] if slot - 1 < len(team) else None
        selected = pick_slot == slot
        if entry:
            it = dict(entry)
            it["selected"] = selected
            it.pop("damage", None)
            it.pop("health", None)
            it["equipped"] = False
            kit.card({"parent": slots, "layoutOrder": slot, "size": (cw, ch), "item": it,
                      "image": assets.dino_image(entry["dinoId"])})
        else:
            e = kit.new("TextButton", {"Name": f"Empty{slot}", "Text": "", "Size": off(cw, ch), "LayoutOrder": slot,
                                       "BackgroundColor3": C["field"], "BackgroundTransparency": 0, "ZIndex": 7,
                                       "corner": TT["corner"]["card"],
                                       "stroke": {"color": C["accent"] if selected else C["outline"],
                                                  "thickness": TT["stroke"]["card"]}, "textStroke": False}, slots)
            kit.new("Frame", {"Name": "Inner", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": U(1, -8, 1, -8),
                              "ZIndex": 7, "corner": TT["corner"]["card"] - 3,
                              "stroke": {"color": C["fieldStroke"], "thickness": TT["stroke"]["field"]}}, e)
            kit.text({"text": "+", "font": "title", "size": int(cw * 0.4), "color": C["fieldStroke"], "Size": U(1, 0, 0.7, 0),
                      "ZIndex": 8}, e)
            kit.text({"text": KT["teamEmpty"], "size": 14, "color": C["textDim"], "Position": sc(0, 0.62),
                      "Size": U(1, 0, 0.25, 0), "ZIndex": 8}, e)
    side = kit.new("Frame", {"Name": "Side", "ZIndex": 6,
                             "Position": off(0, hs + 4 + ch + gap) if compact else off(team_w + gap * 2, hs + 4),
                             "Size": off(team_w, 120) if compact else U(1, -team_w - gap * 2, 0, ch),
                             "list": {"dir": "V", "gap": gap, "ha": "Center" if compact else "Left"}}, tframe)
    kit.candy({"name": "Auto", "text": KT["teamAuto"], "icon": "⭐", "color": "amber", "parent": side, "layoutOrder": 1,
               "size": (pick(KL["autoButtonWidth"], KL["autoButtonWidthCompact"]), pick(S["buttonHeightSmall"], 34))})
    if not compact:
        kit.candy({"name": "Victory", "text": "Brüllen mit Schockwelle", "icon": "🎉", "color": "info", "parent": side,
                   "layoutOrder": 2, "size": (KL["autoButtonWidth"] + 60, S["buttonHeightSmall"]), "textSize": 15})
        hint = KT["teamHint"] if pick_slot else (TX["teamReady"] if team_ok else KT["teamHint"])
        kit.text({"Name": "Hint", "text": hint, "size": 14, "align": "Left", "TextWrapped": True,
                  "color": C["accent"] if pick_slot else (C["check"] if team_ok else C["textDim"]),
                  "Size": U(1, 0, 0, 36), "LayoutOrder": 3, "ZIndex": 7}, side)
    content = kit.new("Frame", {"Name": "Content", "ZIndex": 5,
                                "Position": off(team_w + gap + 2, 0) if compact else off(0, hs + 4 + ch + gap),
                                "Size": U(1, -team_w - gap - 2, 1, -KL["messageHeight"]) if compact
                                else U(1, 0, 1, -(hs + 4 + ch + gap) - KL["messageHeight"])}, area)
    kit.text({"Name": "Message", "text": message, "size": pick(15, 12), "color": message_color or C["textDim"],
              "align": "Right", "AnchorPoint": (1, 1), "Position": sc(1, 1), "Size": U(1, 0, 0, KL["messageHeight"]),
              "TextTruncate": "AtEnd", "ZIndex": 6}, area)
    # Inhaltsbreite wie Lobby:_contentWidth
    size = p["size"]
    pad = TT["spacing"]["s"] if compact else TT["spacing"]["m"]
    area_w = size[0] - 2 * pad - 4 - tabs_w - gap
    content_w = area_w - team_w - gap - 2 if compact else area_w
    if mode == "Ranked1v1":
        _lobby_grid(kit, ctx, content, team, inventory)
    elif mode == "Trainer":
        _lobby_trainer(kit, ctx, content, content_w, fights, age, won_steps, team_ok)


def _lobby_grid(kit, ctx, content, team, inventory):
    pick = _pick(ctx)
    hs = pick(KL["headingSize"], KL["headingSizeCompact"])
    kit.text({"Name": "Heading", "text": KT["yourDinos"], "font": "title", "size": hs, "align": "Left",
              "Size": U(1, 0, 0, hs + 2), "ZIndex": 6}, content)
    top = hs + 4
    cw, ch = pick(KL["gridCardWidth"], KL["gridCardWidthCompact"]), pick(KL["gridCardHeight"], KL["gridCardHeightCompact"])
    grid = kit.new("ScrollingFrame", {"Name": "Grid", "Position": off(0, top), "Size": U(1, 0, 1, -top), "ZIndex": 6,
                                      "grid": {"cell": (cw, ch), "gap": pick(KL["gap"], KL["gapCompact"])},
                                      "pad": {"l": 4, "r": 10, "t": 4, "b": 4}}, content)
    in_team = {t["uid"] for t in team if t}
    for i, d in enumerate(inventory, 1):
        it = {k: d[k] for k in ("uid", "dinoId", "name", "rarity", "variant", "level")}
        it["equipped"] = d["uid"] in in_team
        kit.card({"parent": grid, "layoutOrder": i, "size": (cw, ch), "item": it, "image": assets.dino_image(d["dinoId"])})


def _lobby_trainer(kit, ctx, content, content_w, fights, age, won_steps, team_ok):
    pick = _pick(ctx)
    compact = compact_of(ctx)
    chip_h = pick(KL["ageChipHeight"], KL["ageChipHeightCompact"])
    ages = kit.new("Frame", {"Name": "Ages", "Size": U(1, 0, 0, chip_h + 4), "ZIndex": 6,
                             "list": {"dir": "H", "gap": pick(8, 4)}}, content)
    order = ["Trias", "Jura", "Kreide", "Eiszeit"]
    chip_gap = pick(8, 4)
    chip_w = int((content_w + chip_gap) // len(order)) - chip_gap
    for i, a in enumerate(order, 1):
        opened = i == 1
        active = a == age
        kit.candy({"name": "Age_" + a, "text": a if opened else "🔒 " + a,
                   "color": "amber" if active else ("info" if opened else "inactive"), "size": (chip_w, chip_h),
                   "textSize": pick(16, 12), "parent": ages, "layoutOrder": i})
    rows = kit.new("Frame", {"Name": "Rows", "Position": off(0, chip_h + pick(10, 6)), "ZIndex": 6,
                             "Size": U(1, 0, 1, -(chip_h + pick(10, 6))), "list": {"dir": "V", "gap": pick(6, 4)}}, content)
    for f in fights:
        step = f["step"]
        done = won_steps >= step
        is_next = step == won_steps + 1
        boss = f["kind"] == "Boss"
        h = pick(KL["trainerRowHeight"], KL["trainerRowHeightCompact"])
        row = kit.new("Frame", {"Name": f"Fight_{step}", "Size": U(1, -4, 0, h), "LayoutOrder": step,
                                "BackgroundColor3": _hex("#3A1F4F") if boss else C["field"], "BackgroundTransparency": 0,
                                "ZIndex": 6, "corner": TT["corner"]["field"],
                                "stroke": {"color": C["accent"] if is_next else (C["check"] if done else C["outline"]),
                                           "thickness": TT["stroke"]["button"] if is_next else TT["stroke"]["field"]}},
                      rows)
        isz = h - pick(12, 8)
        icon = kit.new("Frame", {"Name": "Icon", "AnchorPoint": (0, 0.5), "Position": U(0, 6, 0.5, 0), "Size": off(isz, isz),
                                 "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 7, "corner": ROUND,
                                 "stroke": {"color": C["outline"], "thickness": 2},
                                 "gradient": TT["buttons"]["robux"] if boss else TT["buttons"]["amber"]}, row)
        kit.text({"text": "👑" if boss else str(step), "font": "title", "size": int(isz * 0.55), "Size": sc(1, 1),
                  "ZIndex": 8}, icon)
        tx = isz + 14
        bw = pick(KL["fightButtonWidth"], KL["fightButtonWidthCompact"])
        label = f"{KT['boss']} · {f['name']}" if boss else f"{KT['trainerStep'].replace('%d', str(step))} · {f['name']}"
        kit.text({"Name": "Title", "text": label, "font": "title", "size": pick(17, 13),
                  "color": C["accent"] if boss else (C["text"] if done or is_next else C["textDim"]), "align": "Left",
                  "Position": off(tx, 0 if compact else 4),
                  "Size": U(1, -tx - bw - 12, 1, 0) if compact else U(1, -tx - bw - 12, 0.5, -4),
                  "TextTruncate": "AtEnd", "ZIndex": 7}, row)
        if not compact:
            parts = [f"{d['dinoId']} {d['level']}" for d in f["team"]]
            reward = ""
            if f["reward"]["coins"] > 0:
                reward += f"🪙 {TH.abbreviate(f['reward']['coins'])}  "
            if f["reward"]["fossils"] > 0:
                reward += f"🦴 {TH.abbreviate(f['reward']['fossils'])}"
            kit.text({"Name": "Team", "text": " · ".join(parts), "size": 13, "color": C["textDim"], "align": "Left",
                      "Position": U(0, tx, 0.5, 0), "Size": U(1, -tx - bw - 140, 0.5, -4), "TextTruncate": "AtEnd",
                      "ZIndex": 7}, row)
            kit.text({"Name": "Reward", "text": reward, "font": "number", "size": 14, "color": C["coins"], "align": "Right",
                      "AnchorPoint": (1, 0), "Position": U(1, -bw - 16, 0.5, 0), "Size": U(0, 130, 0.5, -4),
                      "ZIndex": 7}, row)
        if is_next:
            kit.candy({"name": "Fight", "text": KT["trainerFight"], "color": "confirm" if team_ok else "inactive",
                       "size": (bw, h - pick(12, 6)), "textSize": pick(18, 13), "anchor": (1, 0.5),
                       "position": U(1, -6, 0.5, 0), "parent": row, "zIndex": 8})
        else:
            kit.text({"Name": "State", "text": ("✔ " + TX["trainerDone"]) if done else ("🔒 " + TX["trainerLocked"]),
                      "font": "title", "size": pick(15, 12), "color": C["check"] if done else C["textDim"],
                      "AnchorPoint": (1, 0.5), "Position": U(1, -6, 0.5, 0), "Size": U(0, bw, 1, 0), "ZIndex": 7}, row)


# ---------------------------------------------------------------------------- Suche (Flow.search)
def build_search(ctx, elapsed, wait=25):
    kit = Kit(ctx)
    root = ctx.screen("battle")
    compact = compact_of(ctx)
    Sx = K["search"]
    holder = own_overlay(kit, root, 10)
    p = kit.panel({"root": holder, "dim": False, "name": "Suche", "title": KT["searchTitle"], "icon": "battle",
                   "family": "progress",
                   "size": (Sx["widthCompact"], Sx["heightCompact"]) if compact else (Sx["width"], Sx["height"]),
                   "footer": [{"text": KT["searchCancel"], "color": "deny", "size": (Sx["cancelWidth"], S["buttonHeight"])}]})
    body = p["body"]
    isz = Sx["iconSizeCompact"] if compact else Sx["iconSize"]
    stage = kit.new("Frame", {"Name": "Stage", "Size": U(0, isz + 20, 1, 0), "ZIndex": 5}, body)
    kit.new("Frame", {"Name": "Shadow", "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 0.5, isz * 0.5),
                      "Size": off(isz * 0.8, isz * 0.16), "BackgroundColor3": C["outline"], "BackgroundTransparency": 0.55,
                      "ZIndex": 5, "corner": ROUND}, stage)
    import math
    t = 0.45 * 3.2
    kit.text({"Name": "Dino", "text": "🦖", "size": isz, "AnchorPoint": (0.5, 0.5),
              "Position": U(0.5, 0, 0.5, -abs(math.sin(t)) * isz * 0.22), "Size": off(isz + 10, isz + 10),
              "Rotation": math.sin(t * 0.5) * 8, "ZIndex": 6}, stage)
    tx = isz + 30
    info = kit.new("Frame", {"Name": "Info", "Position": off(tx, 0), "Size": U(1, -tx, 1, 0), "ZIndex": 5,
                             "list": {"dir": "V", "gap": 6 if compact else 10, "va": "Center"}}, body)
    kit.text({"Name": "Time", "text": KT["searchTime"].replace("%s", fmt_time(elapsed)), "font": "title",
              "size": 18 if compact else 24, "align": "Left", "Size": U(1, 0, 0, 22 if compact else 30), "LayoutOrder": 1,
              "ZIndex": 6}, info)
    left = wait - elapsed
    kit.progress({"parent": info, "color": "progress", "value": min(elapsed, wait), "max": wait, "layoutOrder": 2,
                  "text": KT["searchBot"].replace("%s", fmt_time(left)) if left > 0 else KT["searchBotSoon"],
                  "size": U(1, -6, 0, S["progressHeight"])})
    tip = kit.new("Frame", {"Name": "Tip", "Size": U(1, -6, 0, 64 if compact else 96), "LayoutOrder": 3,
                            "BackgroundColor3": C["field"], "BackgroundTransparency": 0, "ZIndex": 6,
                            "corner": TT["corner"]["field"],
                            "stroke": {"color": C["fieldStroke"], "thickness": TT["stroke"]["field"]},
                            "pad": {"l": 10, "r": 10, "t": 6, "b": 6}}, info)
    kit.text({"Name": "Label", "text": "💡 " + KT["tipLabel"], "font": "title", "size": 13 if compact else 16,
              "color": C["accent"], "align": "Left", "Size": U(1, 0, 0, 16 if compact else 20), "ZIndex": 7}, tip)
    tips = K["tips"]
    kit.text({"Name": "Text", "text": tips[int(elapsed // K["search"]["tipSeconds"]) % len(tips)],
              "size": 12 if compact else 15, "align": "Left", "TextYAlignment": "Top", "TextWrapped": True,
              "Position": off(0, 18 if compact else 24), "Size": U(1, 0, 1, -18 if compact else -24), "ZIndex": 7}, tip)


# ---------------------------------------------------------------------------- VS (Flow.vs)
def build_vs(ctx, state, shown="3"):
    kit = Kit(ctx)
    root = ctx.screen("battle")
    compact = compact_of(ctx)
    pick = _pick(ctx)
    V = K["vs"]
    boss = bool(state.get("trainer") and state["trainer"]["kind"] == "Boss")
    vroot = kit.new("Frame", {"Name": "KampfVs", "Size": sc(1, 1), "ZIndex": 15}, root)
    kit.new("Frame", {"Name": "Cover", "Position": off(0, -120), "Size": U(1, 0, 0, 120), "BackgroundColor3": C["dim"],
                      "BackgroundTransparency": 0, "ZIndex": 15}, vroot)
    canvas = kit.new("Frame", {"Name": "Canvas", "Size": sc(1, 1), "ZIndex": 15, "ClipsDescendants": True}, vroot)
    et, eb = (V["boss"], V["bossDark"]) if boss else (V["enemy"], V["enemyDark"])
    for x, dx, top, bottom in ((0, -120, V["ally"], V["allyDark"]), (1, 0, et, eb)):
        kit.new("Frame", {"Name": "SideCover", "Position": U(x, dx, 0, -120), "Size": U(0, 120, 1, 240),
                          "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 15,
                          "gradient": {"top": top, "bottom": bottom}}, vroot)
    for name, x, top, bottom in (("Ally", 0.12, V["ally"], V["allyDark"]), ("Enemy", 0.88, et, eb)):
        kit.new("Frame", {"Name": name, "AnchorPoint": (0.5, 0.5), "Position": sc(x, 0.5), "Size": sc(0.75, 1.8),
                          "Rotation": 10, "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 16,
                          "gradient": {"top": top, "bottom": bottom}}, canvas)
    kit.new("Frame", {"Name": "Seam", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": U(0, 14, 1.8, 0),
                      "Rotation": 10, "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 17,
                      "stroke": {"color": C["outline"], "thickness": 4}}, canvas)
    # Noppen
    vw, vh = ctx.viewport
    box = kit.new("Frame", {"Name": "Studs", "Size": sc(1, 1), "ZIndex": 17}, canvas)
    tile, made = 46, 0
    for r in range(int(-(-vh // tile)) + 1):
        for c in range(int(-(-vw // tile)) + 1):
            if made > 400:
                break
            kit.new("Frame", {"AnchorPoint": (0.5, 0.5), "Position": off(c * tile + tile / 2, r * tile + tile / 2),
                              "Size": off(12, 12), "BackgroundColor3": C["white"], "BackgroundTransparency": 0.9,
                              "ZIndex": 17, "corner": ROUND}, box)
            made += 1
    title = (KT["vsBoss"] if boss else KT["vsTrainer"]) if state.get("trainer") else KT["vsRanked"]
    kit.text({"Name": "Mode", "text": title, "font": "title", "size": pick(40, 26),
              "color": C["accent"] if boss else C["white"], "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, pick(18, 6)),
              "Size": off(700, pick(48, 30)), "ZIndex": 20, "textStroke": 4}, canvas)
    kit.text({"Name": "Arena", "text": "🏟️ " + KT["vsArena"].replace("%s", ARENAS.get(state["arena"], "Arena")),
              "font": "number", "size": pick(20, 14), "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, pick(68, 36)),
              "Size": off(500, pick(26, 18)), "ZIndex": 20}, canvas)
    for unit, mirrored in ((state["units"][0], False), (state["units"][1], True)):
        col = kit.new("Frame", {"Name": "EnemySide" if mirrored else "OwnSide", "AnchorPoint": (0.5, 0.5),
                                "Position": sc(0.75 if mirrored else 0.25, 0.56 if compact else 0.53),
                                "Size": U(0.46, 0, 0, pick(420, 250)), "ZIndex": 20,
                                "list": {"dir": "V", "gap": pick(8, 4), "ha": "Center", "va": "Center"}}, canvas)
        av = avatar(kit, col, unit, pick(V["avatarSize"], V["avatarSizeCompact"]), {"LayoutOrder": 1, "ZIndex": 21})
        ring = av.mod("UIStroke")
        ring.p["Thickness"] = pick(6, 4)
        ring.p["Color"] = C["white"]
        kit.text({"Name": "Name", "text": unit["display"], "font": "title", "size": pick(34, 20),
                  "Size": U(1, 0, 0, pick(40, 22)), "TextTruncate": "AtEnd", "LayoutOrder": 2, "ZIndex": 21,
                  "textStroke": 3}, col)
        kit.text({"Name": "Sub", "text": subtitle_of(state, unit), "font": "number", "size": pick(18, 12),
                  "color": C["accent"] if (mirrored and boss) else C["textDim"], "Size": U(1, 0, 0, pick(22, 14)),
                  "LayoutOrder": 3, "ZIndex": 21}, col)
        team = kit.new("Frame", {"Name": "Team", "Size": U(1, 0, 0, pick(V["cardHeight"], V["cardHeightCompact"]) + 4),
                                 "LayoutOrder": 4, "ZIndex": 21,
                                 "list": {"dir": "H", "gap": pick(10, 5), "ha": "Center", "va": "Center"}}, col)
        for i, d in enumerate(unit["dinos"][:3], 1):
            kit.card({"parent": team, "layoutOrder": i,
                      "size": (pick(V["cardWidth"], V["cardWidthCompact"]), pick(V["cardHeight"], V["cardHeightCompact"])),
                      "item": {"uid": str(i), "dinoId": d["id"], "name": d["name"], "rarity": d["rarity"],
                               "variant": d.get("variant", "None"), "level": d["level"]},
                      "image": assets.dino_image(d["id"])})
    vs = pick(V["vsSize"], V["vsSizeCompact"])
    kit.text({"Name": "VS", "text": KT["vs"], "font": "title", "size": vs, "color": C["accent"], "AnchorPoint": (0.5, 0.5),
              "Position": sc(0.5, 0.48), "Size": off(vs * 2, vs * 1.3), "Rotation": -8, "ZIndex": 25,
              "textStroke": pick(8, 5)}, canvas)
    cd = pick(V["countdownSize"], V["countdownSizeCompact"])
    badge = kit.new("Frame", {"Name": "Countdown", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -pick(18, 8)),
                              "Size": off(cd, cd), "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 25,
                              "corner": ROUND, "stroke": {"color": C["outline"], "thickness": TT["stroke"]["panel"]},
                              "gradient": TT["buttons"]["amber"]}, canvas)
    kit.text({"Name": "Number", "text": shown, "font": "title", "size": int(cd * 0.62), "Size": sc(1, 1), "ZIndex": 26,
              "textStroke": 4}, badge)
    kit.text({"Name": "Ready", "text": KT["vsReady"], "font": "title", "size": pick(20, 14), "AnchorPoint": (0.5, 1),
              "Position": U(0.5, 0, 0, -6), "Size": off(400, pick(24, 16)), "ZIndex": 26}, badge)


# ---------------------------------------------------------------------------- Kampf-HUD (Hud.luau)
def build_hud(ctx, state, world):
    """world = { refs: { ref: (x_anteil, y_anteil) Kopfpunkt im Bild }, numbers: [...], combo: {...} }."""
    kit = Kit(ctx)
    root = ctx.screen("battle")
    pick = _pick(ctx)
    m = KH["margin"]
    hud = kit.new("Frame", {"Name": "KampfHud", "Size": sc(1, 1), "ZIndex": 1}, root)
    own, enemy = state["units"][0], state["units"][1]

    def chip(unit, mirrored, position):
        h, w = pick(KH["chipHeight"], KH["chipHeightCompact"]), pick(KH["chipWidth"], KH["chipWidthCompact"])
        side_color = KH["ally"] if unit["side"] == state["yourSide"] else KH["enemy"]
        f = kit.new("Frame", {"Name": "EnemyChip" if mirrored else "OwnChip", "AnchorPoint": (1 if mirrored else 0, 0),
                              "Position": position, "Size": off(w, h), "BackgroundColor3": C["white"],
                              "BackgroundTransparency": 0, "ZIndex": 2, "corner": ROUND,
                              "stroke": {"color": C["outline"], "thickness": TT["stroke"]["button"]},
                              "gradient": {"top": C["panelTop"], "bottom": C["panelBottom"]}}, hud)
        ringf = kit.new("Frame", {"Name": "SideRing", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                                  "Size": U(1, -6, 1, -6), "ZIndex": 3, "corner": ROUND}, f)
        G.Inst("UIStroke", {"Color": side_color, "Thickness": 2, "Transparency": 0.2}, ringf)
        asz = h + pick(10, 6)
        avatar(kit, f, unit, asz, {"AnchorPoint": (1 if mirrored else 0, 0.5),
                                   "Position": U(1 if mirrored else 0, 6 if mirrored else -6, 0.5, 0), "ZIndex": 4})
        tx = asz - 2
        kit.text({"Name": "Name", "text": unit["display"], "font": "title", "size": pick(18, 14),
                  "align": "Right" if mirrored else "Left", "Position": U(0, 10 if mirrored else tx, 0, 3),
                  "Size": U(1, -tx - 12, 0.52, 0), "TextTruncate": "AtEnd", "ZIndex": 5}, f)
        boss_sub = unit.get("boss") or (not unit.get("isYou") and state.get("trainer") and state["trainer"]["kind"] == "Boss")
        kit.text({"Name": "Sub", "text": subtitle_of(state, unit), "size": pick(13, 11),
                  "color": C["accent"] if boss_sub else C["textDim"], "align": "Right" if mirrored else "Left",
                  "Position": U(0, 10 if mirrored else tx, 0.52, 0), "Size": U(1, -tx - 12, 0.42, 0),
                  "TextTruncate": "AtEnd", "ZIndex": 5}, f)

    chip(own, False, off(m, m))
    col = kit.new("Frame", {"Name": "Reserve", "Position": off(m, m + pick(KH["chipHeight"], KH["chipHeightCompact"]) + 8),
                            "Size": off(pick(KH["reserveSize"], KH["reserveSizeCompact"]) + 8, 300), "ZIndex": 2,
                            "list": {"dir": "V", "gap": 6, "ha": "Left"}}, hud)
    kit.text({"Name": "Label", "text": KT["reserve"], "font": "title", "size": pick(14, 11), "align": "Left",
              "Size": U(1, 0, 0, pick(18, 14)), "LayoutOrder": 0, "ZIndex": 3}, col)
    reserve = [d for i, d in enumerate(own["dinos"], 1) if i != own["active"]]
    for i, d in enumerate(reserve[:2], 1):
        portrait(kit, col, pick(KH["reserveSize"], KH["reserveSizeCompact"]), d, {"LayoutOrder": i, "ZIndex": 3},
                 ko=not d.get("alive", True))
    chip(enemy, True, U(1, -m, 0, m))
    erow = kit.new("Frame", {"Name": "EnemyReserve", "AnchorPoint": (1, 0),
                             "Position": U(1, -m, 0, m + pick(KH["chipHeight"], KH["chipHeightCompact"]) + 8),
                             "Size": off(200, pick(KH["enemyReserveSize"], KH["enemyReserveSizeCompact"])), "ZIndex": 2,
                             "list": {"dir": "H", "gap": 6, "ha": "Right"}}, hud)
    ereserve = [d for i, d in enumerate(enemy["dinos"], 1) if i != enemy["active"]]
    for i, d in enumerate(ereserve[:2], 1):
        portrait(kit, erow, pick(KH["enemyReserveSize"], KH["enemyReserveSizeCompact"]), d,
                 {"LayoutOrder": i, "ZIndex": 3}, ko=not d.get("alive", True))
    # oben Mitte
    top = kit.new("Frame", {"Name": "Top", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, m),
                            "Size": off(KH["timerWidth"], pick(KH["timerHeight"], KH["timerHeightCompact"])),
                            "BackgroundColor3": C["field"], "BackgroundTransparency": 0, "ZIndex": 3, "corner": ROUND,
                            "stroke": {"color": C["outline"], "thickness": TT["stroke"]["button"]}}, hud)
    kit.text({"Name": "Timer", "text": state["timer"], "font": "number", "size": pick(28, 22), "Size": sc(1, 1),
              "ZIndex": 4}, top)
    mode_name = (KT["vsBoss"] if state["trainer"]["kind"] == "Boss" else KT["vsTrainer"]) if state.get("trainer") \
        else MODES.get(state["mode"], state["mode"])
    kit.text({"Name": "Subtitle", "text": f"{mode_name} · {ARENAS.get(state['arena'], 'Arena')}", "size": pick(14, 11),
              "color": C["textDim"], "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 1, 4), "Size": off(300, pick(18, 14)),
              "ZIndex": 4}, top)
    fs = pick(46, 40)
    kit.candy({"name": "Forfeit", "icon": "🏳️", "color": "deny", "size": (fs, fs), "anchor": (0, 0.5),
               "position": U(1, 10, 0.5, 0), "parent": top, "zIndex": 4})
    feed = kit.new("Frame", {"Name": "Feed", "AnchorPoint": (0.5, 0),
                             "Position": U(0.5, 0, 0, m + pick(KH["timerHeight"], KH["timerHeightCompact"]) + pick(26, 20)),
                             "Size": off(420, KH["feedLines"] * pick(20, 16)), "ZIndex": 3,
                             "list": {"dir": "V", "gap": 0, "ha": "Center"}}, hud)
    for i, (text, color) in enumerate(state.get("feed", []), 1):
        kit.text({"text": text, "font": "title", "size": pick(15, 12), "color": color, "Size": U(1, 0, 0, pick(20, 16)),
                  "LayoutOrder": i, "ZIndex": 4}, feed)
    # unten: Fähigkeits-Leiste, SUPER, BLOCK
    bw, bh = pick(KH["barWidth"], KH["barWidthCompact"]), pick(KH["barHeight"], KH["barHeightCompact"])
    ss, bls = pick(KH["superSize"], KH["superSizeCompact"]), pick(KH["blockSize"], KH["blockSizeCompact"])
    ab = kit.new("Frame", {"Name": "AbilityBar", "AnchorPoint": (0.5, 1), "Position": U(0.5, -ss * 0.25, 1, -m),
                           "Size": off(bw, bh), "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 3,
                           "corner": TT["corner"]["panel"], "stroke": {"color": C["outline"], "thickness": TT["stroke"]["panel"]},
                           "gradient": {"top": C["panelTop"], "bottom": C["panelBottom"]}}, hud)
    psz = bh - 14
    active = own["dinos"][own["active"] - 1]
    portrait(kit, ab, psz, active, {"Position": off(8, 7), "ZIndex": 4})
    left, right = psz + 18, ss * 0.62
    kit.text({"Name": "ActiveName", "text": f"{active['name']}  Lv. {active['level']}", "font": "title",
              "size": pick(17, 14), "color": TH.rarity_text_color(active["rarity"]), "align": "Left",
              "Position": off(left, pick(5, 3)), "Size": U(1, -left - right, 0, pick(20, 16)), "TextTruncate": "AtEnd",
              "ZIndex": 4}, ab)
    bhh = pick(20, 16)
    bar(kit, ab, {"name": "Special", "size": U(1, -left - right, 0, bhh), "position": off(left, pick(28, 21)),
                  "color": KH["chargeFull"] if state["charge"] >= 0.999 else KH["charge"], "value": state["charge"],
                  "text": KT["special"], "textSize": pick(13, 11), "zIndex": 4})
    sup = state["super"]
    ready = sup >= 1
    bar(kit, ab, {"name": "Super", "size": U(1, -left - right, 0, bhh), "position": off(left, pick(28, 21) + bhh + pick(6, 4)),
                  "color": KH["superFull"] if ready else KH["super"], "value": sup,
                  "text": KT["superReady"] if ready else f"{KT['super']} {int(sup * 100 + 0.5)}%", "textSize": pick(13, 11),
                  "zIndex": 4})
    sb = kit.candy({"name": "Super", "text": KT["super"], "color": "amber" if ready else "inactive", "round": True,
                    "size": (ss, ss), "anchor": (0.5, 0.5), "position": U(1, -ss * 0.1, 0.5, -bh * 0.12),
                    "textSize": pick(22, 17), "parent": ab, "zIndex": 6})
    if ready:
        G.Inst("UIStroke", {"Name": "Glow", "Color": KH["superFull"], "Thickness": 5, "Transparency": 0.1}, sb["body"])
    kit.text({"Name": "Percent", "text": KT["superReady"] if ready else f"{int(sup * 100 + 0.5)}%", "font": "number",
              "size": pick(14, 11), "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 1, 2), "Size": off(80, 16), "ZIndex": 8},
             sb["button"])
    bhold = kit.new("Frame", {"Name": "BlockHolder", "AnchorPoint": (1, 1), "Position": U(1, -m - 6, 1, -m - 6),
                              "Size": off(bls, bls), "ZIndex": 3}, hud)
    blk = kit.candy({"name": "Block", "text": KT["block"], "color": "info", "round": True, "size": (bls, bls),
                     "textSize": pick(18, 14), "parent": bhold, "zIndex": 4})
    kit.icon("🛡️", int(bls * 0.34), blk["button"], {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.24), "ZIndex": 9})
    if not ctx.touch:
        for parent in (bhold, sb["button"]):
            kit.text({"Name": "KeyHint", "text": KEYS["block"] if parent is bhold else KEYS["super"], "font": "number",
                      "size": 12, "color": C["textDim"], "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 0, -4),
                      "Size": off(120, 14), "ZIndex": 9}, parent)
    if state.get("banner"):
        kit.text({"Name": "SubBanner", "text": state["banner"][0], "font": "title", "size": pick(28, 20),
                  "color": state["banner"][1], "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.47), "Size": off(700, 40),
                  "ZIndex": 20, "textStroke": 3}, hud)
    _world(ctx, kit, state, world)


def _world(ctx, kit, state, world):
    """Welt-Ebene (ScreenGui BattleViewUI, IgnoreGuiInset, echte Pixel): Schilder, Zahlen, Kombo-Kreise."""
    g = G.Inst("ScreenGui", {"Name": "BattleViewUI", "DisplayOrder": 32, "IgnoreGuiInset": True})
    ctx.guis.append(g)
    layer = G.Inst("Frame", {"Name": "Battle", "Size": sc(1, 1), "BackgroundTransparency": 1}, g)
    W, H = ctx.W, ctx.H
    s = ctx.scale
    for unit in state["units"]:
        x, y = world["refs"][unit["ref"]]
        d = unit["dinos"][unit["active"] - 1]
        own = unit["side"] == state["yourSide"]
        f = kit.new("Frame", {"Name": "Plate", "AnchorPoint": (0.5, 1), "Position": off(x * W, y * H - 6 * s),
                              "Size": off(KH["plateWidth"], KH["plateHeight"]), "ZIndex": 5}, layer)
        G.Inst("UIScale", {"Scale": s}, f)
        lv = kit.new("Frame", {"Name": "Level", "Size": off(30, 30), "BackgroundColor3": KH["ally"] if own else KH["enemy"],
                               "BackgroundTransparency": 0, "ZIndex": 7, "corner": ROUND,
                               "stroke": {"color": C["outline"], "thickness": 2.5}}, f)
        kit.text({"text": str(d["level"]), "font": "number", "size": 15, "Size": sc(1, 1), "ZIndex": 8}, lv)
        kit.text({"Name": "Name", "text": d["name"], "font": "title", "size": 17, "color": TH.rarity_text_color(d["rarity"]),
                  "align": "Left", "Position": off(34, 2), "Size": U(1, -34, 0, 24), "TextTruncate": "AtEnd", "ZIndex": 7}, f)
        frac = d["hp"] / d["maxHp"]
        color = KH["hpHigh"] if frac > 0.5 else (KH["hpMid"] if frac > 0.25 else KH["hpLow"])
        bar(kit, f, {"name": "Hp", "size": U(1, 0, 0, KH["plateHpHeight"]), "position": off(0, 30), "zIndex": 6,
                     "value": frac, "color": color, "text": TH.integer(d["hp"]), "textSize": 13, "stroke": 2.5})
        ch = unit.get("charge", 0.3)
        bar(kit, f, {"name": "Charge", "size": U(0.7, 0, 0, 7), "position": U(0.15, 0, 0, 30 + KH["plateHpHeight"] + 3),
                     "zIndex": 6, "value": ch, "color": KH["chargeFull"] if ch >= 0.999 else KH["charge"], "textSize": 1,
                     "stroke": 1.5})
        if unit.get("status"):
            kit.text({"Name": "Status", "text": unit["status"][0], "size": 12, "color": unit["status"][1],
                      "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 0, -2), "Size": U(1, 40, 0, 16), "ZIndex": 7}, f)
    for (x, y, text, color, size) in world.get("numbers", []):
        lab = kit.text({"text": text, "font": "title", "size": size, "color": color, "AnchorPoint": (0.5, 0.5),
                        "Position": off(x * W, y * H), "Size": off(300, size * 2.4), "ZIndex": 31,
                        "textStroke": min(max(size * 0.1, 2.5), 5)}, layer)
        G.Inst("UIScale", {"Scale": s * 1.1}, lab)
    combo = world.get("combo")
    if combo:
        _combo(ctx, kit, layer, combo)


def _combo(ctx, kit, layer, combo):
    """ComboView: Kreise (Seltenheitsfarbe, Rand, Innenring, Zahl, Annäherungs-Ring) und Bewertungs-Blasen."""
    W, H = ctx.W, ctx.H
    rect = K["comboArea"]["touch" if ctx.touch else "pc"]
    areaMin, areaMax = (0.18, 0.24), (0.82, 0.78)  # Config.Battle.combo
    radius = max(int(0.085 * min(W, H)), 22)

    def mp(x, y):
        fx = (x - areaMin[0]) / (areaMax[0] - areaMin[0])
        fy = (y - areaMin[1]) / (areaMax[1] - areaMin[1])
        return rect[0] + fx * (rect[2] - rect[0]), rect[1] + fy * (rect[3] - rect[1])

    color = TH.rarity(combo["rarity"])["color"]
    for i, (x, y, ring) in enumerate(combo["circles"], 1):
        if ring is None:
            continue
        px, py = mp(x, y)
        holder = G.Inst("Frame", {"Name": f"Circle{i}", "BackgroundTransparency": 1, "AnchorPoint": (0.5, 0.5),
                                  "Position": sc(px, py), "Size": off(radius * 2, radius * 2), "ZIndex": 30 + (3 - i) * 3},
                        layer)
        btn = kit.new("Frame", {"Name": "Button", "Size": sc(1, 1), "BackgroundColor3": color, "BackgroundTransparency": 0,
                                "ZIndex": 31, "corner": ROUND, "stroke": {"color": C["outline"], "thickness": 4}}, holder)
        G.Inst("UIGradient", {"Rotation": 90, "Color": [(0, (255, 255, 255)), (1, (200, 200, 200))]}, btn)
        kit.new("Frame", {"Name": "Inner", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(0.8, 0.8),
                          "ZIndex": 32, "corner": ROUND, "stroke": {"color": C["white"], "thickness": 3,
                                                                     "transparency": 0.15}}, btn)
        kit.text({"text": str(i), "font": "number", "size": int(radius * 0.9), "AnchorPoint": (0.5, 0.5),
                  "Position": sc(0.5, 0.5), "Size": sc(0.62, 0.62), "ZIndex": 33, "textStroke": 3.5}, btn)
        if ring > 0:
            r = kit.new("Frame", {"Name": "Ring", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                                  "Size": sc(1 + 1.7 * ring, 1 + 1.7 * ring), "ZIndex": 32, "corner": ROUND}, holder)
            G.Inst("UIStroke", {"Color": combo.get("ringColor", C["white"]), "Thickness": 6}, r)
    k = min(max(min(W, H) / 760, 0.7), 1.6)
    KB = K["bubble"]
    for (i, kind) in combo.get("ratings", []):
        x, y, _ = combo["circles"][i - 1]
        px, py = mp(x, y)
        text, col = {"perfect": (KT["perfect"], KB["perfect"]), "good": (KT["good"], KB["good"]),
                     "missed": (KT["missed"], KB["missed"])}[kind]
        b = kit.new("Frame", {"Name": "Rating", "AnchorPoint": (0.5, 0.5), "Position": sc(px, py - 0.03),
                              "Size": off(KB["width"], KB["height"]), "BackgroundColor3": col, "BackgroundTransparency": 0,
                              "ZIndex": 60, "corner": ROUND, "stroke": {"color": C["outline"], "thickness": 3}}, layer)
        G.Inst("UIGradient", {"Rotation": 90, "Color": [(0, (255, 255, 255)), (1, (200, 200, 200))]}, b)
        kit.new("Frame", {"Name": "Gloss", "Position": off(8, 3), "Size": U(1, -16, 0.38, 0), "BackgroundColor3": C["white"],
                          "BackgroundTransparency": 0.55, "ZIndex": 61, "corner": ROUND}, b)
        kit.text({"text": text, "font": "title", "size": KB["textSize"], "color": C["white"], "Size": sc(1, 1), "ZIndex": 62,
                  "textStroke": 2.5}, b)
        G.Inst("UIScale", {"Scale": (1.2 if kind == "perfect" else 1.05) * k}, b)
    CA = K["comboArea"]
    title_y = min(rect[3] + (CA["titleGapTouch"] if ctx.touch else CA["titleGap"]), 0.87)
    hint_y = min(rect[3] + (CA["hintGapTouch"] if ctx.touch else CA["hintGap"]), 0.925)
    kit.text({"Name": "Title", "text": "✨ " + combo["special"], "font": "title", "size": 30, "color": C["accent"],
              "AnchorPoint": (0.5, 0), "Position": sc(0.5, title_y), "Size": sc(0.6, 0.055), "TextScaled": True,
              "ZIndex": 21, "textStroke": 3.5}, layer)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": 32, "MinTextSize": 6}, layer.children[-1])
    kit.text({"Name": "Hint", "text": TX["comboHint"], "font": "title", "size": 22, "AnchorPoint": (0.5, 0),
              "Position": sc(0.5, hint_y), "Size": sc(0.7, 0.045), "TextScaled": True, "ZIndex": 21,
              "textStroke": 2.5}, layer)
    G.Inst("UITextSizeConstraint", {"MaxTextSize": 20, "MinTextSize": 6}, layer.children[-1])


# ---------------------------------------------------------------------------- Ergebnis (Results.luau)
def build_results(ctx, result):
    kit = Kit(ctx)
    root = ctx.screen("battle")
    compact = compact_of(ctx)
    R = K["results"]
    won, aborted, trainer = result["won"], result.get("aborted", False), result.get("trainer", False)
    holder = own_overlay(kit, root, 50)
    bw = 150 if compact else 180
    p = kit.panel({"root": holder, "dim": False, "name": "Ergebnis",
                   "title": KT["resultAborted"] if aborted else (KT["resultWin"] if won else KT["resultLoss"]),
                   "icon": "⏹️" if aborted else ("🏆" if won else "💀"),
                   "family": "collect" if aborted else ("social" if won else "progress"), "size": (R["width"], R["height"]),
                   "footer": [{"text": KT["next"] if trainer else KT["again"], "color": "confirm",
                               "size": (bw, S["buttonHeight"])},
                              {"text": KT["lobby"], "color": "info", "size": (bw - 20, S["buttonHeight"])}]})
    stack = kit.new("Frame", {"Name": "Stack", "Size": sc(1, 1), "ZIndex": 5,
                              "list": {"dir": "V", "gap": 4 if compact else 10, "ha": "Center", "va": "Center"}},
                     p["body"])
    kit.text({"Name": "Subtitle", "text": f"{result['modeName']} · {result['reason']} · ⏱ {fmt_time(result['duration'])}",
              "size": 13 if compact else 17, "color": C["textDim"], "TextWrapped": True,
              "Size": U(1, 0, 0, 18 if compact else 26), "LayoutOrder": 1, "ZIndex": 6}, stack)
    kit.text({"Name": "RewardsTitle", "text": KT["rewards"], "font": "title", "size": 15 if compact else 22,
              "color": C["accent"], "Size": U(1, 0, 0, 18 if compact else 28), "LayoutOrder": 2, "ZIndex": 6}, stack)
    tw = R["tileWidthCompact"] if compact else R["tileWidth"]
    th = R["tileHeightCompact"] if compact else R["tileHeight"]
    row = kit.new("Frame", {"Name": "Rewards", "Size": U(1, 0, 0, th + 4), "LayoutOrder": 3, "ZIndex": 6,
                            "list": {"dir": "H", "gap": 6 if compact else 10, "ha": "Center", "va": "Center"}}, stack)
    tiles = result["tiles"]
    if not tiles:
        kit.text({"text": TX["rewardNone"], "size": 15 if compact else 19, "color": C["textDim"], "Size": sc(1, 1),
                  "ZIndex": 7}, row)
    for i, (icon, value, label, color, prefix) in enumerate(tiles[: (6 if compact else 5)], 1):
        f = kit.new("Frame", {"Name": "Tile", "Size": off(tw, th), "LayoutOrder": i, "BackgroundColor3": C["field"],
                              "BackgroundTransparency": 0, "ZIndex": 7, "corner": TT["corner"]["card"],
                              "stroke": {"color": C["outline"], "thickness": TT["stroke"]["card"]}}, row)
        kit.icon(icon, int(th * 0.36), f, {"AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, 4), "ZIndex": 8})
        kit.text({"Name": "Value", "text": prefix + TH.abbreviate(value), "font": "number", "size": 18 if compact else 24,
                  "color": color, "Position": sc(0, 0.44), "Size": U(1, 0, 0.3, 0), "ZIndex": 8}, f)
        kit.text({"Name": "Label", "text": label, "size": 10 if compact else 13, "color": C["textDim"],
                  "Position": sc(0, 0.74), "Size": U(1, 0, 0.22, 0), "TextTruncate": "AtEnd", "ZIndex": 8}, f)
    st = result["stats"]
    chips = kit.new("Frame", {"Name": "Stats", "Size": U(1, 0, 0, 26 if compact else 34), "LayoutOrder": 4, "ZIndex": 6,
                              "list": {"dir": "H", "gap": 6, "ha": "Center", "va": "Center"}}, stack)
    KB = K["bubble"]
    entries = [(TX["statPerfect"], str(st["perfect"]), KB["perfect"]), (TX["statGood"], str(st["good"]), KB["good"]),
               (TX["statMissed"], str(st["missed"]), KB["missed"]),
               (TX["statBlocks"], f"{st['blocks']}/{st['specialsTaken']}", C["textDim"]),
               (TX["statDamage"], TH.abbreviate(st["damage"]), C["damage"])]
    for i, (a, b, col) in enumerate(entries, 1):
        chip = kit.new("Frame", {"Size": off(0, 24 if compact else 30), "AutomaticSize": "X", "LayoutOrder": i,
                                 "BackgroundColor3": C["field"], "BackgroundTransparency": 0, "ZIndex": 7, "corner": ROUND,
                                 "stroke": {"color": C["outline"], "thickness": 2}, "pad": {"l": 10, "r": 10}}, chips)
        kit.text({"text": f"{a} {b}", "font": "number", "size": 11 if compact else 14, "color": col, "Size": U(0, 0, 1, 0),
                  "AutomaticSize": "X", "ZIndex": 8}, chip)


# ---------------------------------------------------------------------------- Arena-Hintergrund (gemalt)
ARENA = load_settings_table("arena")


def arena_background(W, H, own_id, enemy_id, own_name="Du", enemy_name="Bot", boss=False):
    """Kamera schräg von hinten oben über der eigenen Seite: eigener Dino vorne links gross, Gegner hinten rechts.
    Senkrecht wie Arena:_fitCamera in den Streifen zwischen cameraTopReserve und cameraBottomReserve gerahmt
    (Handy: ...Compact). Rückgabe (Bild, Kopfpunkte {1: (x, y), 2: (x, y)} als Bild-Anteile)."""
    compact = H < ARENA["cameraCompactHeight"]
    top = ARENA["cameraTopReserveCompact" if compact else "cameraTopReserve"]
    bottom = ARENA["cameraBottomReserveCompact" if compact else "cameraBottomReserve"]
    k = max(1 - top - bottom, 0.4) / (1 - ARENA["cameraTopReserve"] - ARENA["cameraBottomReserve"])

    def Y(f):  # Bild-Anteil (PC-Entwurf) -> Bild-Anteil im Streifen dieses Geräts
        return top + (f - ARENA["cameraTopReserve"]) * k

    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    horizon = int(H * Y(0.30))
    for y in range(horizon):
        t = y / max(horizon, 1)
        d.line([(0, y), (W, y)], fill=TH.lerp((110, 185, 245), (205, 235, 255), t))
    # ferne Hügel und Bäume
    for i in range(9):
        cx = int(W * (i / 8))
        r = int(H * (0.10 + 0.03 * ((i * 37) % 5)))
        d.ellipse((cx - r * 2, horizon - r, cx + r * 2, horizon + r), fill=(96, 160, 90))
    for i in range(22):
        x = int(W * ((i * 0.047 + 0.013 * (i % 3)) % 1.0))
        h = int(H * (0.06 + 0.02 * (i % 4)))
        d.rectangle((x - 3, horizon - h // 3, x + 3, horizon + 4), fill=(110, 80, 50))
        d.ellipse((x - h // 2, horizon - h, x + h // 2, horizon - h // 4), fill=(52, 130, 62))
    # Gras
    for y in range(horizon, H):
        t = (y - horizon) / max(H - horizon, 1)
        d.line([(0, y), (W, y)], fill=TH.lerp((118, 190, 88), (70, 140, 60), t))
    # Sand-Plattform (perspektivisch)
    d.ellipse((int(-0.15 * W), int(Y(0.36) * H), int(1.15 * W), int(Y(1.25) * H)), fill=(214, 182, 120))
    d.ellipse((int(-0.10 * W), int(Y(0.39) * H), int(1.10 * W), int(Y(1.22) * H)), fill=(236, 206, 146))
    # Felsen und Büsche am Rand
    for (fx, fy, s) in ((0.92, 0.47, 0.05), (0.04, 0.55, 0.06), (0.55, 0.40, 0.03), (0.98, 0.70, 0.07)):
        x, y, r = int(fx * W), int(Y(fy) * H), int(s * H * k)
        d.ellipse((x - r, y - r // 2, x + r, y + r // 2), fill=(140, 130, 120))
    img = img.convert("RGBA")

    def put(dino_id, cx, bottom, height, flip):
        di = assets.dino_image(dino_id)
        if di is None:
            return
        f = height / di.height
        di = di.resize((max(1, int(di.width * f)), max(1, int(di.height * f))), Image.LANCZOS)
        if flip:
            di = di.transpose(Image.FLIP_LEFT_RIGHT)
        sh = Image.new("RGBA", (int(di.width * 1.1), int(di.height * 0.22)), (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse((0, 0, sh.width - 1, sh.height - 1), fill=(60, 40, 20, 90))
        img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)), (int(cx - sh.width / 2), int(bottom - sh.height * 0.6)))
        img.alpha_composite(di, (int(cx - di.width / 2), int(bottom - di.height)))
        return int(bottom - di.height)

    def figure(cx, feet, height, name, boss_crown=False):
        o = outfit_of(name)
        u = height / 6.0
        dd = ImageDraw.Draw(img)
        dd.ellipse((cx - 1.6 * u, feet - 0.4 * u, cx + 1.6 * u, feet + 0.3 * u), fill=(60, 40, 20, 90))
        dd.rectangle((cx - 1 * u, feet - 2 * u, cx - 0.05 * u, feet), fill=o["pants"], outline=(20, 20, 31), width=2)
        dd.rectangle((cx + 0.05 * u, feet - 2 * u, cx + 1 * u, feet), fill=o["pants"], outline=(20, 20, 31), width=2)
        dd.rectangle((cx - 1 * u, feet - 4 * u, cx + 1 * u, feet - 2 * u), fill=o["shirt"], outline=(20, 20, 31), width=2)
        dd.rectangle((cx - 2 * u, feet - 4 * u, cx - 1 * u, feet - 2 * u), fill=o["skin"], outline=(20, 20, 31), width=2)
        dd.rectangle((cx + 1 * u, feet - 4 * u, cx + 2 * u, feet - 2 * u), fill=o["skin"], outline=(20, 20, 31), width=2)
        dd.rectangle((cx - 0.6 * u, feet - 5.2 * u, cx + 0.6 * u, feet - 4 * u), fill=o["skin"], outline=(20, 20, 31),
                     width=2)
        if boss_crown:
            dd.polygon([(cx - 0.65 * u, feet - 5.2 * u), (cx + 0.65 * u, feet - 5.2 * u), (cx + 0.65 * u, feet - 5.9 * u),
                        (cx + 0.3 * u, feet - 5.5 * u), (cx, feet - 6.0 * u), (cx - 0.3 * u, feet - 5.5 * u),
                        (cx - 0.65 * u, feet - 5.9 * u)], fill=(255, 210, 63), outline=(20, 20, 31))
        elif o["cap"]:
            dd.rectangle((cx - 0.65 * u, feet - 5.55 * u, cx + 0.65 * u, feet - 5.2 * u), fill=o["capColor"],
                         outline=(20, 20, 31), width=2)

    # hinten: Gegner + sein Avatar, vorne: eigener Dino + Avatar
    figure(W * 0.90, H * Y(0.56), H * 0.12 * k, enemy_name, boss)
    etop = put(enemy_id, W * 0.67, H * Y(0.55), H * 0.26 * k, False) or int(H * Y(0.29))
    figure(W * 0.085, H * Y(0.90), H * 0.24 * k, own_name)
    otop = put(own_id, W * 0.33, H * Y(0.90), H * 0.44 * k, True) or int(H * Y(0.46))
    return img.convert("RGB"), {1: (0.33, otop / H), 2: (0.67, etop / H)}


# ---------------------------------------------------------------------------- Beispiel-Zustände und Aufruf
def _dino(dino_id, level, hp_frac=1.0, alive=True, name=None):
    import demo_data as D
    base = next((b for b in D.BASE if b["dinoId"] == dino_id), None)
    rarity = base["rarity"] if base else rarity_of(dino_id)
    max_hp = (base["health"] if base else 900 * level)
    return {"id": dino_id, "name": name or (base["name"] if base else dino_id), "level": level, "rarity": rarity,
            "variant": base["variant"] if base else "None", "maxHp": max_hp, "hp": int(max_hp * hp_frac), "alive": alive}


def state_ranked():
    return {"mode": "Ranked1v1", "arena": "Land", "yourSide": 1, "trainer": None, "timer": "1:24",
            "units": [{"ref": 1, "side": 1, "isYou": True, "name": "DinoFan", "display": "DinoFan", "active": 1,
                       "charge": 1.0,
                       "dinos": [_dino("TyrannosaurusRex", 25, 0.72), _dino("Spinosaurus", 18), _dino("Mosasaurus", 14)]},
                      {"ref": 2, "side": 2, "name": "Bot Kira", "display": "Bot Kira", "active": 2, "charge": 0.4,
                       "status": ("🔥 Brennt", (255, 138, 0)),
                       "dinos": [_dino("Giganotosaurus", 15, 0, alive=False), _dino("Triceratops", 8, 0.35),
                                 _dino("Velociraptor", 7)]}],
            "charge": 1.0, "super": 0.64,
            "feed": [("Giganotosaurus ist K.O.!", (255, 92, 122)), ("Triceratops kommt herein", (200, 205, 230))]}


def state_boss():
    fights = trainer_fights("Trias")
    boss = next(f for f in fights if f["kind"] == "Boss")
    st = state_ranked()
    st["trainer"] = {"age": "Trias", "step": 4, "id": boss["id"], "kind": "Boss", "name": boss["name"]}
    st["mode"] = "Trainer"
    enemy = st["units"][1]
    enemy.update({"name": boss["name"], "display": boss["name"], "active": 1, "boss": True, "status": None,
                  "dinos": [_dino(d["dinoId"], d["level"]) for d in boss["team"]]})
    enemy["dinos"][0]["hp"] = int(enemy["dinos"][0]["maxHp"] * 0.58)
    st["super"] = 1.0
    st["feed"] = [(f"{boss['name']}: Spezial geblockt!", (91, 224, 91))]
    return st


def team_entries():
    import demo_data as D
    inv = D.build(30)
    team = [dict(d) for d in inv[:3]]
    return team, inv


def _bg_for(ctx, st):
    own = st["units"][0]
    enemy = st["units"][1]
    od = own["dinos"][own["active"] - 1]
    ed = enemy["dinos"][enemy["active"] - 1]
    return arena_background(ctx.W, ctx.H, od["id"], ed["id"], own["name"], enemy["name"], bool(enemy.get("boss")))


def _world_for(ctx, st, refs, combo=True):
    # Kopfpunkte als Anteile des ganzen Bildes (Welt-Ebene BattleViewUI: IgnoreGuiInset, render_kampf)
    ex, ey = refs[2]
    world = {"refs": dict(refs),
             "numbers": [(ex + 0.05, ey + 0.04, "-1.240", TT["colors"].get("damage", (255, 92, 122)), 34)]}
    if combo:
        world["combo"] = {"rarity": st["units"][0]["dinos"][0]["rarity"], "special": "Brüllender Biss",
                          "circles": [(0.5, 0.3, None), (0.36, 0.68, None), (0.62, 0.5, 0.45)],
                          "ratings": [(1, "perfect"), (2, "good")]}
    return world


def screens():
    team, inv = team_entries()
    ranked = state_ranked()
    boss = state_boss()
    res_win = {"won": True, "modeName": MODES.get("Ranked1v1", "1v1"), "reason": TX["reasonKO"], "duration": 104,
               "tiles": [("🪙", 1250, TX["rewardCoinsShort"], C["coins"], "+"),
                         ("🦴", 40, TX["rewardCurrencyShort"], C["fossils"], "+"),
                         ("⭐", 120, TX["rewardXpShort"], C["level"], "+"),
                         ("🎟️", 60, TX["rewardSeasonShort"], C["accent"], "+"),
                         ("🍀", 1, TX["rewardLuckShort"], C["luck"], "+")],
               "stats": {"perfect": 7, "good": 4, "missed": 1, "blocks": 2, "specialsTaken": 3, "damage": 48200}}
    res_boss = {"won": True, "trainer": True, "modeName": KT["vsBoss"], "reason": TX["reasonKO"], "duration": 151,
                "tiles": [("🪙", 15000, KT["trainerBonus"], C["coins"], "+"),
                          ("🦴", 250, KT["trainerBonus"], C["fossils"], "+"),
                          ("⭐", 160, TX["rewardXpShort"], C["level"], "+"),
                          ("🎟️", 80, TX["rewardSeasonShort"], C["accent"], "+")],
                "stats": {"perfect": 9, "good": 5, "missed": 2, "blocks": 3, "specialsTaken": 4, "damage": 61400}}
    res_loss = {"won": False, "modeName": MODES.get("Ranked1v1", "1v1"), "reason": TX["reasonKO"], "duration": 88,
                "tiles": [("🪙", 300, TX["rewardCoinsShort"], C["coins"], "+"),
                          ("⭐", 40, TX["rewardXpShort"], C["level"], "+")],
                "stats": {"perfect": 3, "good": 4, "missed": 5, "blocks": 0, "specialsTaken": 3, "damage": 21800}}
    lobby_bg = lambda ctx: assets.lobby_background(ctx.W, ctx.H)  # noqa: E731
    return {
        "1_lobby_rangkampf": ("Kampf-Fenster, Reiter Rangkampf (Team-Auswahl)", lobby_bg,
                              lambda ctx, bg: build_lobby(ctx, "Ranked1v1", team, inv, pick_slot=2,
                                                          message=TX["teamReady"], message_color=C["check"])),
        "2_lobby_trainer": ("Kampf-Fenster, Reiter Trainer (Trias, Trainer 1-2 besiegt)", lobby_bg,
                            lambda ctx, bg: build_lobby(ctx, "Trainer", team, inv, age="Trias", won_steps=2)),
        "3_suche": ("Ladebildschirm Suche Gegner (Flow.search)", lobby_bg,
                    lambda ctx, bg: build_search(ctx, 12)),
        "4_vs_rangkampf": ("VS-Bildschirm Rangkampf (Countdown 3)", "arena:ranked",
                           lambda ctx, bg: build_vs(ctx, ranked, "3")),
        "5_vs_boss": ("VS-Bildschirm Boss-Kampf (Countdown 1)", "arena:boss",
                      lambda ctx, bg: build_vs(ctx, boss, "1")),
        "6_kampf": ("Kampfansicht mit Kombo und Bewertungs-Blasen", "arena:ranked",
                    lambda ctx, bg: build_hud(ctx, ranked, _world_for(ctx, ranked, bg[1]))),
        "7_kampf_boss": ("Kampfansicht Boss (SUPER bereit)", "arena:boss",
                         lambda ctx, bg: build_hud(ctx, boss, _world_for(ctx, boss, bg[1], combo=False))),
        "8_sieg": ("Ergebnis Sieg (Rangkampf)", "arena:ranked", lambda ctx, bg: build_results(ctx, res_win)),
        "9_sieg_boss": ("Ergebnis Sieg gegen Boss (Trainer-Bonus)", "arena:boss",
                        lambda ctx, bg: build_results(ctx, res_boss)),
        "10_niederlage": ("Ergebnis Niederlage", "arena:ranked", lambda ctx, bg: build_results(ctx, res_loss)),
    }, {"ranked": ranked, "boss": boss}


NOTES = ("Kampf-Arena gemalt (Kamera schräg von hinten oben wie Arena:_fitCamera), Dinos = Forma-Vorschau, Avatare = "
         "Klötzchen-Figuren; Lage der Schilder aus dem gemalten Bild.",)
DEFAULT_OUT = os.path.join(os.environ.get("TEMP", ROOT), "claude", "s", "455814871030", "scratchpad", "p2ui_kampf")


def render_kampf(ctx, background):
    """Wie neu.render, aber ScreenGuis mit IgnoreGuiInset bekommen das ganze Bild (BattleViewUI), die anderen die
    Fläche ohne Roblox-Leiste und Safe-Area."""
    import paint as P
    ss = ctx.ss
    W, H = ctx.W * ss, ctx.H * ss
    bg = background.convert("RGBA")
    if ctx.modal and TT["anim"]["blurSize"] > 0:
        bg = bg.filter(ImageFilter.GaussianBlur(TT["anim"]["blurSize"] * 0.45 * ctx.H / 1080))
    canvas = bg.resize((W, H), Image.LANCZOS)
    painter = P.Painter(W, H)
    for g in sorted(ctx.guis, key=lambda g: (g.get("DisplayOrder") or 0, g.order)):
        if g.get("IgnoreGuiInset"):
            rect = (0, 0, W, H)
        else:
            rect = (ctx.inset_lr * ss, ctx.inset_top * ss, W - 2 * ctx.inset_lr * ss, H - ctx.inset_top * ss)
        g.rect = rect
        g.k = ss
        kids = sorted(g.gui_children(), key=lambda c: (c["ZIndex"], c.order))
        for c in kids:
            G.layout(c, rect[0], rect[1], rect[2], rect[3], ss)
        for c in kids:
            painter.draw_tree(canvas, c, (0, 0, W, H))
    neu._topbar(canvas, ctx)
    return canvas.resize((ctx.W, ctx.H), Image.LANCZOS) if ss != 1 else canvas


def main(argv):
    out, devices, names = DEFAULT_OUT, ["pc", "phone"], []
    it = iter(argv)
    for a in it:
        if a == "--out":
            out = next(it)
        elif a == "--device":
            v = next(it)
            devices = ["pc", "phone"] if v == "both" else [v]
        else:
            names.append(a)
    os.makedirs(out, exist_ok=True)
    table, states = screens()
    for name, (title, bgspec, build) in table.items():
        if names and name not in names:
            continue
        for dev in devices:
            t0 = time.time()
            ctx = neu.Ctx(dev, 2)
            if callable(bgspec):
                bg = (bgspec(ctx), {})
                ctx.modal = True
            else:
                bg = _bg_for(ctx, states[bgspec.split(":")[1]])
            build(ctx, bg)
            img = render_kampf(ctx, bg[0])
            path = os.path.join(out, f"{dev}_{name}.png")
            neu.caption(img, ctx, title, NOTES + tuple(ctx.notes)).convert("RGB").save(path)
            print(f"  -> {path}  ({time.time() - t0:.1f} s)")
            if dev == "pc" and name == "6_kampf":
                cmp_img = neu.compare(img, "08_Kampf-Ansicht.png", title)
                if cmp_img is not None:
                    cmp_img.convert("RGB").save(os.path.join(out, "vergleich_kampf.png"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
