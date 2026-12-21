"""screens_rebirth.py - Nachbau der Phase-2-Fenster des Agenten REBIRTH (gleiche Masse, Farben und Texte wie im Luau).

rebirth               MenuController/Windows/Rebirth.luau (Referenz 06_Rebirth.png), Glück noch nicht am Deckel
rebirth_bestaetigen   dasselbe Fenster bereit, darüber Kit.confirm "BIST DU SICHER?"
lexikon               MenuController/Windows/Lexicon.luau (Referenz 07_Index.png)
lexikon_detail        Lexikon mit offener Detail-Tafel (UIStyle/Screens/Rebirth/LexiconDetail.luau)
fuser                 MenuController/Windows/Lab.luau (Hybrid-Fuser, Referenz 09_Hybrid-Fuser.png = nur das Gerät)
fuser_partner         Fuser mit erstem Dino, ohne passenden Partner (freundlicher Hinweis)

Aufruf (Projektordner, Pillow-venv):
    python -I -B tools/uiview/neu/screens_rebirth.py --out <Ordner> [name ...] [--device pc|phone|both]
Benutzt neu.py (Ctx, render, caption, compare) und kit.py; ändert keine bestehende Datei.
Beispiel-Zustände (Zahlen) sind erfunden, aber im Format des Servers (RebirthService.buildState, Lexicon-Katalog,
Lab.Preview).
"""
from __future__ import annotations

import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

import neu  # noqa: E402  (setzt Pfade und Schrift-Ersatz)
import assets  # noqa: E402
import theme as TH  # noqa: E402
from kit import Kit, U, off, sc  # noqa: E402

T = TH.TH
S = T["sizes"]
C = T["colors"]
SRC = os.path.join(TH.ROOT, "src")
DEFAULT_OUT = os.path.join(os.environ.get("TEMP", TH.ROOT), "claude", "s", "455814871030", "scratchpad", "p2ui_rebirth")


def _read(*parts):
    return open(os.path.join(SRC, *parts), encoding="utf-8").read()


# ============================================================================ Rebirth
# SETTINGS aus Windows/Rebirth.luau (von Hand gespiegelt, bei Änderungen beide anpassen)
RB = {
    "size": (660, 470),
    "rows": [("factor", "luck", "info"), ("cap", "trophy", "amber"), ("coins", "coins", "amber")],
    "rowHeight": 58, "rowHeightCompact": 42, "rowGap": 12, "rowGapCompact": 4,
    "labelWidth": 150, "labelWidthCompact": 110, "labelSize": 19, "labelSizeCompact": 15,
    "arrowWidth": 64, "arrowWidthCompact": 44, "statusHeight": 26, "statusHeightCompact": 18,
    "progressHeightCompact": 22, "buttonWidth": 230, "buttonWidthCompact": 196, "buttonHeightCompact": 48,
    "buttonGap": 18, "pillSpace": 13,
    "confirmLoses": ["Alle Münzen", "Dino-Level (alle auf Lv 1)", "Erspieltes Glück", "Zeitalter (Start in Trias)"],
    "confirmKeeps": ["Alle Dinos und Hybride", "Fossilien (minus Preis)", "Traits und Lexikon", "Käufe und Trophäen"],
    "readyText": "Rebirth setzt Münzen und Dino-Level zurück",
    "arrowGlyph": ">",
}


def _rebirth_texts():
    src = _read("shared", "Config", "Rebirth.luau")
    labels = dict(re.findall(r'^\s*(\w+) = "([^"]*)",', src.split("preview = {", 1)[1].split("}", 1)[0], re.M))
    msgs = dict(re.findall(r'^\s*(\w+) = "([^"]*)",', src.split("Rebirth.messages = {", 1)[1].split("\n}", 1)[0], re.M))
    texts = {k: re.search(rf'^\s*{k} = "([^"]*)"', src, re.M).group(1)
             for k in ("title", "buttonLabel", "confirmTitle", "confirmYes", "confirmNo", "skipLabel")}
    return labels, msgs, texts


def rebirth_state(ready):
    """Beispiel im Format von RebirthService.buildState (nur die Felder, die das Fenster liest)."""
    labels, msgs, _ = _rebirth_texts()
    earned = 500 if ready else 320
    return {
        "count": 3, "factorText": "×1,5", "nextFactorText": "×2", "enabled": True,
        "canRebirth": ready, "blockedText": None if ready else msgs["capNotReached"], "traitPending": False,
        "priceText": "2'500", "price": 2500,
        "preview": [
            {"id": "factor", "label": labels["factor"], "beforeText": "×1,5", "afterText": "×2", "change": "up"},
            {"id": "cap", "label": labels["cap"], "beforeText": "500", "afterText": "750", "change": "up"},
            {"id": "coins", "label": labels["coins"], "beforeText": "12'500", "afterText": "0", "change": "down"},
        ],
        "progress": {"current": earned, "required": 500, "text": f"Glück {TH.integer(earned)} / 500"},
        "skip": {"enabled": True, "available": not ready, "stored": 0, "price": 49},
    }


def _tile(kit, parent, name, icon, height, text, color, position, size):
    lip = T["candy"]["lipHeight"]
    radius = T["corner"]["button"]
    colors = kit.tab_colors(color)
    frame = kit.new("Frame", {"Name": name, "Position": position, "Size": size,
                              "BackgroundColor3": TH.lip_color(colors), "BackgroundTransparency": 0, "ZIndex": 2,
                              "corner": radius, "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]}},
                    parent)
    body = kit.new("Frame", {"Name": "Body", "Size": U(1, 0, 1, -lip), "BackgroundColor3": C["white"],
                             "BackgroundTransparency": 0, "ZIndex": 3, "corner": radius, "gradient": colors}, frame)
    inset = T["candy"]["glossInset"]
    kit.new("Frame", {"Name": "Gloss", "Position": off(inset, max(2, inset - 2)),
                      "Size": U(1, -2 * inset, T["candy"]["glossHeight"], 0), "BackgroundColor3": C["white"],
                      "BackgroundTransparency": T["candy"]["glossTransparency"], "ZIndex": 4,
                      "corner": max(4, radius - 4), "gradient": {"rotation": 90, "transparency": [(0, 0.0), (1, 0.5)]}},
            body)
    icon_size = int((height - lip) * 0.86)
    kit.icon(icon, icon_size, body, {"AnchorPoint": (0, 0.5), "Position": U(0, 4, 0.5, 0), "Rotation": -10, "ZIndex": 5})
    ts = int((height - lip) * 0.58)
    v = kit.text({"Name": "Value", "text": text, "font": "title", "size": ts, "Position": off(icon_size + 4, 0),
                  "Size": U(1, -(icon_size + 12), 1, 0), "TextScaled": True, "ZIndex": 5}, body)
    neu.G.Inst("UITextSizeConstraint", {"MaxTextSize": ts, "MinTextSize": 10}, v)
    return frame


def _set_pill(candy, text):
    for child in candy["button"].children:
        if child.get("Name") == "Pill":
            for c in child.children:
                if c.get("Name") == "Price":
                    c["Text"] = text


def rebirth_window(kit, root, state):
    _, msgs, texts = _rebirth_texts()
    compact = TH.is_compact(*kit.ctx.viewport)
    p = kit.panel({"root": root, "name": "Rebirth", "title": texts["title"], "icon": "rebirth",
                   "family": T["menuFamily"]["Rebirth"], "size": RB["size"], "info": TH.integer(state["count"]),
                   "infoIcon": "rebirth"})
    body = p["body"]
    rk = (lambda k: RB[k + "Compact"]) if compact else (lambda k: RB[k])
    row_h, row_gap, label_w, arrow_w, status_h = (rk("rowHeight"), rk("rowGap"), rk("labelWidth"), rk("arrowWidth"),
                                                  rk("statusHeight"))
    progress_h = RB["progressHeightCompact"] if compact else S["progressHeight"]
    button_h = RB["buttonHeightCompact"] if compact else S["buttonHeight"]
    button_w = rk("buttonWidth")
    gap = 8 if compact else 12
    buttons_top = RB["pillSpace"] + button_h
    progress_bottom = buttons_top + gap
    status_bottom = progress_bottom + progress_h + (3 if compact else 4)
    rows_bottom = status_bottom + status_h + (4 if compact else 8)

    rows = kit.new("Frame", {"Name": "Rows", "Size": U(1, 0, 1, -rows_bottom),
                             "list": {"dir": "V", "gap": row_gap, "ha": "Center", "va": "Center"}}, body)
    by_id = {r["id"]: r for r in state["preview"]}
    for i, (rid, icon, color) in enumerate(RB["rows"], 1):
        data = by_id.get(rid)
        frame = kit.new("Frame", {"Name": "Row_" + rid, "Size": U(1, 0, 0, row_h), "LayoutOrder": i,
                                  "Visible": data is not None}, rows)
        if data is None:
            continue
        lb = kit.text({"Name": "Label", "text": data["label"], "font": "title", "size": rk("labelSize"), "align": "Left",
                       "Size": U(0, label_w - 8, 1, 0), "TextScaled": True}, frame)
        neu.G.Inst("UITextSizeConstraint", {"MaxTextSize": rk("labelSize"), "MinTextSize": 10}, lb)
        _tile(kit, frame, "Before", icon, row_h, data["beforeText"], color, U(0, label_w, 0, 0),
              U(0.5, -(label_w + arrow_w) / 2, 1, 0))
        kit.text({"Name": "Arrow", "text": RB["arrowGlyph"], "font": "title", "size": int(row_h * 0.72),
                  "Position": U(0.5, (label_w - arrow_w) / 2, 0, 0), "Size": U(0, arrow_w, 1, 0)}, frame)
        after = "deny" if data["change"] == "down" else ("inactive" if data["change"] == "same" else color)
        _tile(kit, frame, "After", icon, row_h, data["afterText"], after, U(0.5, (label_w + arrow_w) / 2, 0, 0),
              U(0.5, -(label_w + arrow_w) / 2, 1, 0))

    if state["enabled"] is False:
        status, ready = msgs["disabled"], False
    elif state["traitPending"]:
        status, ready = msgs["traitPending"], False
    elif state["canRebirth"]:
        status, ready = RB["readyText"], True
    else:
        status, ready = state["blockedText"] or msgs["failed"], False
    st = kit.text({"Name": "Status", "text": status, "font": "title", "size": 15 if compact else 19,
                   "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -status_bottom), "Size": U(1, -16, 0, status_h),
                   "TextScaled": True, "TextColor3": C["text"] if ready else C["accent"]}, body)
    neu.G.Inst("UITextSizeConstraint", {"MaxTextSize": 15 if compact else 19, "MinTextSize": 9}, st)
    pr = state["progress"]
    kit.progress({"name": "LuckBar", "parent": body, "color": "confirm", "anchor": (0.5, 1),
                  "position": U(0.5, 0, 1, -progress_bottom), "size": U(1, -24, 0, progress_h),
                  "value": pr["current"], "max": pr["required"], "text": pr["text"]})
    skip = state["skip"]
    show_skip = skip["enabled"]
    main_color = "confirm" if state["canRebirth"] else "inactive"
    main = kit.candy({"name": "RebirthButton", "text": texts["buttonLabel"], "icon": "rebirth", "color": main_color,
                      "size": (button_w, button_h), "anchor": (1, 1) if show_skip else (0.5, 1),
                      "position": U(0.5, -RB["buttonGap"] / 2 if show_skip else 0, 1, -RB["pillSpace"]),
                      "pill": {"icon": "currency", "text": state["priceText"]}, "parent": body,
                      "hover": ready, "sweep": 0.55 if ready else None})
    _ = main
    if show_skip:
        sb = kit.candy({"name": "SkipButton", "text": texts["skipLabel"], "icon": "boost",
                        "color": "robux" if skip["available"] else "inactive", "size": (button_w, button_h),
                        "anchor": (0, 1), "position": U(0.5, RB["buttonGap"] / 2, 1, -RB["pillSpace"]),
                        "pill": {"text": ""}, "parent": body})
        _set_pill(sb, "Gratis" if skip["stored"] > 0 else f"R$ {TH.integer(skip['price'])}")
    return p


def build_rebirth(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    rebirth_window(kit, ctx.screen("menus"), rebirth_state(False))
    ctx.notes.append("Zustand: Rebirth 3, Glück 320/500 (Deckel nicht erreicht): Rebirth grau mit Grund, "
                     "Überspringen violett. Zahlen erfunden im Format von Rebirth.State.")


def build_rebirth_confirm(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    state = rebirth_state(True)
    rebirth_window(kit, ctx.screen("menus"), state)
    _, _, texts = _rebirth_texts()
    kit.confirm({"title": texts["confirmTitle"], "text": f"Rebirth 4: Glück-Faktor {state['factorText']} → "
                 f"{state['nextFactorText']}", "loses": RB["confirmLoses"], "keeps": RB["confirmKeeps"],
                 "yesText": texts["confirmYes"], "noText": texts["confirmNo"], "yesColor": "confirm",
                 "family": "progress", "icon": "rebirth"}, ctx.screen("dialogs"))
    ctx.notes.append("Zustand: Glück am Deckel, Rebirth bereit (grün), Überspringen grau. Darüber Kit.confirm "
                     "(Band dialogs, 19) nach Druck auf Rebirth.")


# ============================================================================ Lexikon
# SETTINGS aus Windows/Lexicon.luau und Screens/Rebirth/LexiconDetail.luau (von Hand gespiegelt)
LX = {"size": (820, 560), "tabSize": (176, 46), "tabSizeCompact": (160, 32), "cell": (144, 176), "tabGap": 6, "tabTop": 6,
      "progressHeightCompact": 22, "hybridText": "Hybride"}
LD = {"size": (640, 420), "card": (160, 196), "cardCompact": (112, 138), "chip": (76, 30), "chipCompact": (70, 26),
      "chipGap": 6, "statsTitle": "Werte auf Level 1",
      "hiddenText": "Noch nicht entdeckt. Öffne Eier im Shop, erschaffe Hybride im Fuser oder tausche mit anderen "
                    "Spielern.",
      "stats": [("hp", "hp"), ("attack", "attack"), ("defense", "defense"), ("speed", "speed")]}
VARIANTS = ["None", "Gold", "Diamond", "Shadow", "Neon", "Galaxy", "Rainbow"]


def hybrid_colors():
    neon = T["variants"]["Neon"]["color"]
    return {"top": TH.shade(neon, 1.1), "bottom": TH.shade(neon, 0.62)}


def catalog():
    """Katalog wie LexiconService/Catalog (Reihenfolge angenähert: Zeitalter aus Config/Dinos, dann Hybride)."""
    dinos = re.findall(r'\{ id = "(\w+)", displayName = "([^"]*)", portal = "(\w+)"', _read("shared", "Config", "Dinos.luau"))
    stats = dict(re.findall(r'^\t(\w+) = \{\s*\n\s*rarity = "(\w+)"', _read("shared", "Data", "DinoStats.luau"), re.M))
    hstats = dict(re.findall(r'^\t(\w+) = \{\s*\n\s*rarity = "(\w+)"', _read("shared", "Data", "HybridStats.luau"), re.M))
    hybrids = re.findall(r'\{ id = "(\w+)", displayName = "([^"]*)", parents = \{ "(\w+)", "(\w+)" \}',
                         _read("shared", "Config", "Hybrids.luau"))
    names = {i: n for i, n, _ in dinos}
    entries = []
    for era in ("Trias", "Jura", "Kreide", "Eiszeit"):
        for i, n, portal in dinos:
            if portal == era and i in stats:
                entries.append({"id": i, "name": n, "kind": "Dino", "category": era, "rarity": stats[i], "slots": 7})
    for i, n, a, b in hybrids:
        entries.append({"id": i, "name": n, "kind": "Hybrid", "category": "Hybride", "rarity": hstats.get(i, "Secret"),
                        "slots": 1, "parents": [names.get(a, a), names.get(b, b)]})
    for index, e in enumerate(entries, 1):
        e["index"] = index
        # Beispiel-Sammlung (fest, ca. 40 % gefunden); Maske: None immer, dazu einzelne Varianten
        e["found"] = (index * 37) % 100 < 40
        e["mask"] = (1 | (2 if index % 3 == 0 else 0) | (16 if index % 5 == 0 else 0)) if e["found"] else 0
        if e["slots"] == 1:
            e["mask"] &= 1
    return entries


def tab_of(e):
    return "Hybrids" if e["kind"] == "Hybrid" else e["rarity"]


def tab_text(tid):
    return LX["hybridText"] if tid == "Hybrids" else T["rarities"][tid]["name"]


def tab_color(tid):
    return hybrid_colors() if tid == "Hybrids" else tid


def lexikon_window(kit, root, entries, tab):
    compact = TH.is_compact(*kit.ctx.viewport)
    ts = LX["tabSizeCompact"] if compact else LX["tabSize"]
    vw = kit.ctx.viewport[0]
    room = vw - 2 * (T["device"]["margin"] + S["headerIconOverhang"]) - LX["tabGap"] - ts[0]
    want = (min(LX["size"][0], int(room)), LX["size"][1])
    tab_ids = [r for r in T["rarityOrder"] if any(tab_of(e) == r for e in entries)] + ["Hybrids"]
    count = {t: (sum(1 for e in entries if tab_of(e) == t and e["found"]), sum(1 for e in entries if tab_of(e) == t))
             for t in tab_ids}
    found_all = sum(c[0] for c in count.values())
    p = kit.panel({"root": root, "name": "Lexicon", "title": "Lexikon", "icon": "lexicon",
                   "family": T["menuFamily"]["Index"], "size": want,
                   "info": f"{TH.integer(found_all)}/{TH.integer(len(entries))} gefunden"})
    p["holder"]["Position"] = U(0.5, -(LX["tabGap"] + ts[0]) / 2, 0.5, 0)
    header_h = S["headerHeightCompact"] if compact else S["headerHeight"]
    items = [{"id": t, "text": tab_text(t), "color": tab_color(t),
              "progress": None if compact else f"{count[t][0]}/{count[t][1]}"} for t in tab_ids]
    kit.tabs({"parent": p["holder"], "items": items, "vertical": True, "size": ts, "selected": tab,
              "position": U(1, LX["tabGap"] - 12, 0, header_h + LX["tabTop"])})
    body = p["body"]
    bw, bh = p["body_size"]
    bar_h = LX["progressHeightCompact"] if compact else S["progressHeight"]
    f, t = count[tab]
    kit.progress({"name": "TabProgress", "parent": body, "size": U(1, -8, 0, bar_h), "position": off(4, 2),
                  "color": tab_color(tab), "value": f, "max": max(t, 1), "text": f"{tab_text(tab)}: {f}/{t} gefunden"})
    field_top = bar_h + (6 if compact else 10)
    field = kit.new("Frame", {"Name": "Field", "Position": off(0, field_top), "Size": U(1, 0, 1, -field_top),
                              "BackgroundColor3": C["field"], "BackgroundTransparency": 0.15,
                              "corner": T["corner"]["field"],
                              "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, body)
    cell = (S["cardWidthCompact"], S["cardHeightCompact"]) if compact else LX["cell"]
    shown = [e for e in entries if tab_of(e) == tab]

    def make(parent, e, pos):
        item = {"uid": e["id"], "dinoId": e["id"], "name": e["name"] if e["found"] else None, "rarity": e["rarity"],
                "rays": True, "silhouette": not e["found"]}
        return kit.card({"parent": parent, "item": item, "size": cell, "position": pos,
                         "image": assets.dino_image(e["id"]), "phase": (e["index"] * 0.37) % 1.3})
    g = kit.grid({"parent": field, "size": U(1, -4, 1, -4), "position": off(2, 2), "cell": cell,
                  "pad": T["spacing"]["s"] + 2, "frame_size": (bw - 4, bh - field_top - 4), "items": shown,
                  "make": make})
    return p, g, count


def _dino_info(dino_id):
    """Wie DinoInfo.get auf Level 1 (Basiswerte, Spezial, Fakt) aus Data/DinoStats bzw. HybridStats."""
    for f in ("DinoStats.luau", "HybridStats.luau"):
        src = _read("shared", "Data", f)
        m = re.search(rf'^\t{dino_id} = \{{(.*?)^\t\}},', src, re.M | re.S)
        if m:
            block = m.group(1)
            val = lambda k: int(re.search(rf'^\t\t{k} = (\d+)', block, re.M).group(1))  # noqa: E731
            sp = re.search(r'special = \{.*?name = "([^"]*)",\s*description = "([^"]*)"', block, re.S)
            fact = re.search(r'^\t\tfact = "([^"]*)"', block, re.M)
            passive = re.search(r'passive = \{.*?description = "([^"]*)"', block, re.S)
            return {"stats": {k: val(k) for k in ("hp", "attack", "defense", "speed")},
                    "special": {"name": sp.group(1), "description": sp.group(2)} if sp else None,
                    "passive": {"description": passive.group(1)} if passive else None,
                    "fact": fact.group(1) if fact else None}
    return {}


def lexikon_detail(kit, root, e):
    compact = TH.is_compact(*kit.ctx.viewport)
    found = e["found"]
    p = kit.panel({"root": root, "name": "LexiconDetail", "title": e["name"] if found else "???", "icon": "lexicon",
                   "family": T["menuFamily"]["Index"], "size": LD["size"], "info": f"#{e['index']:03d}"})
    body = p["body"]
    card = LD["cardCompact"] if compact else LD["card"]
    chip = LD["chipCompact"] if compact else LD["chip"]
    kit.card({"parent": body, "size": card, "position": off(0, 0), "image": assets.dino_image(e["id"]),
              "item": {"dinoId": e["id"], "name": e["name"], "rarity": e["rarity"], "variant": "None", "rays": True,
                       "silhouette": not found}})
    variants_h = 22 + chip[1] + 8
    right = kit.scroll_list({"parent": body, "name": "Info", "position": off(card[0] + 14, 0),
                             "size": U(1, -(card[0] + 14), 1, -variants_h - 6), "gap": 4 if compact else 6,
                             "pad": {"l": 2, "r": 10, "t": 2, "b": 2}, "ha": "Center"})
    order = [0]

    def line(text, size, color=None, font="text"):
        order[0] += 1
        props = {"Name": f"Line{order[0]}", "text": text, "font": font, "size": size, "align": "Left",
                 "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "TextWrapped": True, "LayoutOrder": order[0]}
        if color is not None:
            props["color"] = color
        return kit.text(props, right)
    if found:
        info = _dino_info(e["id"])
        line(f"{T['rarities'][e['rarity']]['name']} · {e['category']}", 17 if compact else 20,
             TH.rarity_text_color(e["rarity"]), "title")
        line(LD["statsTitle"], T["textSize"]["small"], C["textDim"])
        order[0] += 1
        chips = kit.new("Frame", {"Name": "Stats", "Size": U(1, 0, 0, 28), "LayoutOrder": order[0],
                                  "list": {"dir": "H", "gap": 6, "va": "Center"}}, right)
        for i, (key, icon) in enumerate(LD["stats"], 1):
            c = kit.new("Frame", {"Name": "Stat_" + key, "Size": off(0, 26), "AutomaticSize": "X", "LayoutOrder": i,
                                  "BackgroundColor3": C["field"], "BackgroundTransparency": 0, "corner": 999,
                                  "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]},
                                  "list": {"dir": "H", "gap": 3, "va": "Center"}, "pad": {"l": 6, "r": 8}}, chips)
            kit.icon(icon, 18, c, {"LayoutOrder": 1})
            kit.text({"Name": "Value", "text": TH.abbreviate(info["stats"][key]), "font": "number",
                      "size": T["textSize"]["small"] + 1, "Size": U(0, 0, 1, 0), "AutomaticSize": "X",
                      "LayoutOrder": 2}, c)
        if info.get("special"):
            line(f"✨ {info['special']['name']}: {info['special']['description']}", T["textSize"]["small"] + 1)
        if info.get("passive"):
            line(f"🍀 Passiv: {info['passive']['description']}", T["textSize"]["small"] + 1, C["luck"])
        if e.get("parents"):
            line("🧬 Aus " + " + ".join(e["parents"]), T["textSize"]["small"] + 1)
        if info.get("fact"):
            line(info["fact"], T["textSize"]["small"], C["textDim"])
    else:
        line(e["category"], 17 if compact else 20, C["text"], "title")
        line(LD["hiddenText"], T["textSize"]["small"] + 1, C["textDim"])
    ids = VARIANTS[:1] if e["slots"] == 1 else VARIANTS
    have = [bool(e["mask"] & (1 << k)) for k in range(len(ids))]
    kit.text({"Name": "VariantsTitle", "text": f"Varianten {sum(have)}/{len(ids)}", "font": "title",
              "size": T["textSize"]["body"], "align": "Left", "AnchorPoint": (0, 1),
              "Position": U(0, 0, 1, -(chip[1] + 6)), "Size": U(1, 0, 0, 22)}, body)
    row = kit.new("Frame", {"Name": "Variants", "AnchorPoint": (0, 1), "Position": U(0, 0, 1, -2),
                            "Size": U(1, 0, 0, chip[1]), "list": {"dir": "H", "gap": LD["chipGap"], "va": "Center"}},
                  body)
    for i, (vid, h) in enumerate(zip(ids, have), 1):
        style = TH.variant(vid)
        color = style["color"] if style else C["fieldStroke"]
        b = kit.new("TextButton", {"Name": "Variant_" + vid, "Text": "", "Size": off(*chip), "LayoutOrder": i,
                                   "BackgroundColor3": color if h else C["field"], "BackgroundTransparency": 0,
                                   "corner": 999, "stroke": {"color": C["outline"], "thickness": 2},
                                   "textStroke": False}, row)
        label = (f"{style['symbol']} {style['name']}" if style else "Normal") if h else "?"
        lb = kit.text({"Name": "Label", "text": label, "size": 13, "color": C["text"] if h else C["textDim"],
                       "Size": U(1, -8, 1, 0), "Position": off(4, 0), "TextScaled": True}, b)
        neu.G.Inst("UITextSizeConstraint", {"MaxTextSize": 13, "MinTextSize": 8}, lb)
    return p


def build_lexikon(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    entries = catalog()
    _, g, count = lexikon_window(kit, ctx.screen("menus"), entries, "Epic")
    ctx.notes.append(f"Reiter Episch ({count['Epic'][0]}/{count['Epic'][1]}), {g['cols']} Spalten. Katalog aus Config/Dinos, "
                     "Data/DinoStats und Config/Hybrids; gefunden/nicht gefunden = feste Beispiel-Sammlung (ca. 40 %).")


def build_lexikon_detail(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    entries = catalog()
    lexikon_window(kit, ctx.screen("menus"), entries, "Epic")
    pick = next(e for e in entries if e["rarity"] == "Epic" and e["found"] and e["mask"] & 2)
    lexikon_detail(kit, ctx.screen("dialogs"), pick)
    ctx.notes.append(f"Detail von {pick['name']} (gefunden, Varianten aus der Beispiel-Maske), Band dialogs über dem "
                     "Lexikon.")


# ============================================================================ Hybrid-Fuser
# SETTINGS aus Windows/Lab.luau und Screens/Rebirth/FuseFx.luau (von Hand gespiegelt)
# 16.12.2026: Werte an Studio angeglichen (780×500, Bühne 470, Karten 124×154) + Leiste "Benötigt:"
FU = {"size": (780, 500), "stageWidth": 470, "stageWidthCompact": 352, "card": (124, 154), "cardCompact": (88, 110),
      "glyphWidth": 30, "glyphWidthCompact": 24, "stagePad": 10, "stagePadCompact": 6, "columnGap": 12,
      "columnGapCompact": 8, "listTitleHeight": 26, "listTitleHeightCompact": 20, "buttonSize": (220, 52),
      "buttonSizeCompact": (170, 44), "pillSpace": 13, "hintNames": 4,
      "needHeight": 74, "needHeightCompact": 56, "needCard": (42, 50), "needCardCompact": (30, 36), "needMax": 6,
      "texts": {"title": "Hybrid-Fuser", "buy": "Kaufen", "consumes": "Beide Dinos werden verbraucht",
                "pickFirst": "Wähle deinen ersten Dino", "pickPartner": "Wähle einen Partner",
                "listFirst": "Deine Dinos", "listPartner": "Passt zu %s", "hidden": "???", "have": "Du hast",
                "noPartner": "Kein passender Partner im Inventar. %s passt zu %s, die du noch nicht hast. Öffne Eier "
                             "und sammle weiter!"}}
FX = {"card": (168, 206), "cardCompact": (116, 142), "dimTransparency": 0.2, "newText": "Neu im Lexikon!",
      "firstText": "Neuer Hybrid entdeckt!", "tapText": "Tippen zum Weiter"}
ORDER = {"Common": 1, "Uncommon": 2, "Rare": 3, "Epic": 4, "Legendary": 5, "Mythic": 6, "Secret": 7}


def _species():
    dinos = re.findall(r'\{ id = "(\w+)", displayName = "([^"]*)", portal = "(\w+)"', _read("shared", "Config", "Dinos.luau"))
    stats = dict(re.findall(r'^\t(\w+) = \{\s*\n\s*rarity = "(\w+)"', _read("shared", "Data", "DinoStats.luau"), re.M))
    hstats = dict(re.findall(r'^\t(\w+) = \{\s*\n\s*rarity = "(\w+)"', _read("shared", "Data", "HybridStats.luau"), re.M))
    hybrids = re.findall(r'\{ id = "(\w+)", displayName = "([^"]*)", parents = \{ "(\w+)", "(\w+)" \}',
                         _read("shared", "Config", "Hybrids.luau"))
    return {i: n for i, n, _ in dinos}, stats, hstats, hybrids


def fuser_inventory(with_partner_for_first=True):
    """Beispiel-Inventar: Eltern aus den ersten Rezepten (mal mit, mal ohne Partner), dazu ein paar andere Arten."""
    names, stats, _, hybrids = _species()
    inv, seen = [], set()

    def add(dino_id, level):
        if dino_id in names and dino_id in stats:
            inv.append({"uid": str(len(inv) + 1), "dinoId": dino_id, "name": names[dino_id], "rarity": stats[dino_id],
                        "rarityOrder": ORDER.get(stats[dino_id], 1), "variant": "Gold" if len(inv) % 7 == 3 else "None",
                        "level": level, "isHybrid": False})
    for i, (_, _, a, b) in enumerate(hybrids[:12]):
        if a not in seen:
            add(a, 3 + (i * 7) % 18)
            seen.add(a)
        if (i % 3 != 2) and b not in seen and (with_partner_for_first or i > 0):
            add(b, 2 + (i * 5) % 15)
            seen.add(b)
    for dino_id in list(stats)[::9][:6]:
        if dino_id not in seen:
            add(dino_id, 1 + len(inv) % 9)
            seen.add(dino_id)
    return inv


def _partners():
    _, _, _, hybrids = _species()
    p = {}
    for hid, hname, a, b in hybrids:
        if a != b:
            p.setdefault(a, {})[b] = (hid, hname)
            p.setdefault(b, {})[a] = (hid, hname)
    return p


def partners_of(dino_id):
    return list(_partners().get(dino_id, {}))


def _sort(rows, key):
    return sorted(rows, key=key)  # Python-sort ist stabil wie Util.sortStable


def fuser_list(inv, uid_a, uid_b):
    """Wie listItems() in Lab.luau: (items, hint)."""
    names = _species()[0]
    partners = _partners()
    by_uid = {d["uid"]: d for d in inv}
    a = by_uid.get(uid_a)
    if a is None:
        owned = {d["dinoId"] for d in inv if not d["isHybrid"]}
        rows = [(d, any(o in owned for o in partners[d["dinoId"]])) for d in inv
                if not d["isHybrid"] and d["dinoId"] in partners]
        rows = _sort(rows, lambda r: (not r[1], -r[0]["rarityOrder"], -r[0]["level"]))
        items = [dict(r[0], selected=False) for r in rows]
        return items, None if items else "leer"
    lst = [d for d in inv if d["uid"] != a["uid"] and not d["isHybrid"] and d["dinoId"] in partners.get(a["dinoId"], {})]
    lst = _sort(lst, lambda d: (-d["rarityOrder"], -d["level"]))
    items = [dict(a, selected=True)] + [dict(d, selected=d["uid"] == uid_b) for d in lst]
    if not lst:
        # 16.12.2026: kein Partner -> trotzdem die eigenen Dinos (Leiste "Benötigt:" zeigt die fehlenden Arten)
        others = [d for d in inv if d["uid"] != a["uid"] and not d["isHybrid"]]
        others = _sort(others, lambda d: (-d["rarityOrder"], -d["level"]))
        items += [dict(d, selected=d["uid"] == uid_b) for d in others]
    return items, None


def fuser_window(kit, root, inv, uid_a=None, uid_b=None, preview=None, balance=12500):
    compact = TH.is_compact(*kit.ctx.viewport)
    tx = FU["texts"]
    p = kit.panel({"root": root, "name": "Lab", "title": tx["title"], "icon": "dna",
                   "family": T["menuFamily"]["Fuser"], "size": FU["size"], "info": ""})
    body = p["body"]
    bw, bh = p["body_size"]
    stage_w = FU["stageWidthCompact"] if compact else FU["stageWidth"]
    card = FU["cardCompact"] if compact else FU["card"]
    glyph_w = FU["glyphWidthCompact"] if compact else FU["glyphWidth"]
    pad = FU["stagePadCompact"] if compact else FU["stagePad"]
    gap = FU["columnGapCompact"] if compact else FU["columnGap"]
    bsize = FU["buttonSizeCompact"] if compact else FU["buttonSize"]
    by_uid = {d["uid"]: d for d in inv}
    a, b = by_uid.get(uid_a), by_uid.get(uid_b)

    left = kit.new("Frame", {"Name": "Left", "Size": U(0, stage_w, 1, 0)}, body)
    stage = kit.new("Frame", {"Name": "Stage", "Size": U(1, 0, 0, card[1] + 2 * pad), "BackgroundColor3": C["field"],
                              "BackgroundTransparency": 0.15, "corner": T["corner"]["field"],
                              "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]},
                              "list": {"dir": "H", "gap": 4, "ha": "Center", "va": "Center"}}, left)
    for order, text in ((2, "+"), (4, "=")):
        kit.text({"Name": f"Glyph{order}", "text": text, "font": "title",
                  "size": T["textSize"]["large"] if compact else T["textSize"]["title"], "color": C["accent"],
                  "Size": off(glyph_w, card[1]), "LayoutOrder": order}, stage)
    hybrid = preview.get("hybrid") if preview else None
    discovered = bool(hybrid and hybrid.get("discovered"))
    for index in (1, 2, 3):
        holder = kit.new("Frame", {"Name": f"Place{index}", "Size": off(*card), "LayoutOrder": index * 2 - 1}, stage)
        dino = a if index == 1 else b if index == 2 else None
        if index == 3 and hybrid:
            item = {"dinoId": hybrid["dinoId"], "name": hybrid["name"], "rarity": hybrid["rarity"], "variant": "None",
                    "level": hybrid["level"] if discovered else None, "rays": True, "silhouette": not discovered}
            kit.card({"parent": holder, "size": card, "item": item, "image": assets.dino_image(hybrid["dinoId"])})
        elif dino:
            item = {"dinoId": dino["dinoId"], "name": dino["name"], "rarity": dino["rarity"], "variant": dino["variant"],
                    "level": dino["level"]}
            kit.card({"parent": holder, "size": card, "item": item, "image": assets.dino_image(dino["dinoId"])})
        else:
            s = kit.slot({"name": "Empty", "parent": holder, "size": card[0], "icon": "?" if index == 3 else None})
            s["button"]["Size"] = off(*card)
    text_top = card[1] + 2 * pad + (4 if compact else 10)
    if hybrid:
        title, line, line_color = (hybrid["name"] if discovered else tx["hidden"]), tx["consumes"], C["textDim"]
    else:
        title, line, line_color = (tx["pickFirst"] if a is None else tx["pickPartner"]), "", C["textDim"]
    max_size = T["textSize"]["body"] + 3 if compact else T["textSize"]["large"] + 2
    nl = kit.text({"Name": "HybridName", "text": title, "font": "title", "size": max_size,
                   "Position": off(0, text_top), "Size": U(1, 0, 0, 22 if compact else 32), "TextScaled": True}, left)
    neu.G.Inst("UITextSizeConstraint", {"MaxTextSize": max_size, "MinTextSize": 10}, nl)
    kit.text({"Name": "Line", "text": line, "size": T["textSize"]["small"] if compact else T["textSize"]["body"],
              "color": line_color, "Position": off(0, text_top + (22 if compact else 34)),
              "Size": U(1, 0, 0, 32 if compact else 44), "TextWrapped": True, "TextYAlignment": "Top"}, left)
    y_have = -FU["pillSpace"] - (bsize[1] - 30) / 2
    short = bool(hybrid and preview.get("canAfford") is False)
    kit.text({"Name": "Have", "text": f"{tx['have']} {TH.integer(balance)}", "font": "number",
              "size": T["textSize"]["body"] if compact else T["textSize"]["large"] - 2, "align": "Left",
              "color": kit.tab_colors("deny")["top"] if short else C["text"], "AnchorPoint": (0, 1),
              "Position": U(0, 34, 1, y_have), "Size": U(1, -(bsize[0] + 44), 0, 30)}, left)
    kit.icon("currency", 24 if compact else 28, left, {"Name": "HaveIcon", "AnchorPoint": (0, 1),
                                                      "Position": U(0, 2, 1, y_have)})
    ready = bool(preview and preview.get("canFuse"))
    kit.candy({"name": "BuyButton", "text": tx["buy"], "icon": "dna", "color": "confirm" if ready else "inactive",
               "size": bsize, "anchor": (1, 1), "position": U(1, -4, 1, -FU["pillSpace"]), "parent": left,
               "pill": {"icon": "currency", "text": TH.integer(preview["cost"]) if hybrid else "–"}})

    right = kit.new("Frame", {"Name": "Right", "Position": off(stage_w + gap, 0), "Size": U(1, -(stage_w + gap), 1, 0)},
                    body)
    title_h = FU["listTitleHeightCompact"] if compact else FU["listTitleHeight"]
    kit.text({"Name": "ListTitle", "text": tx["listPartner"] % a["name"] if a else tx["listFirst"], "font": "title",
              "size": T["textSize"]["body"] if compact else T["textSize"]["large"] - 4, "align": "Left",
              "Position": off(4, 0), "Size": U(1, -8, 0, title_h)}, right)
    # 16.12.2026: Leiste "Benötigt:" (kleines Bild + Name je Partner-Art von Dino 1, eigene grün)
    top = title_h + 4
    if a is not None and partners_of(a["dinoId"]):
        names = _species()[0]
        owned = {d["dinoId"] for d in inv if d["uid"] != a["uid"] and not d["isHybrid"]}
        ids = sorted(partners_of(a["dinoId"]), key=lambda i: (i in owned, names.get(i, i)))
        need_h = FU["needHeightCompact"] if compact else FU["needHeight"]
        ncard = FU["needCardCompact"] if compact else FU["needCard"]
        strip = kit.new("Frame", {"Name": "Needed", "Position": off(0, top), "Size": U(1, 0, 0, need_h),
                                  "BackgroundColor3": C["field"], "BackgroundTransparency": 0.15,
                                  "corner": T["corner"]["field"],
                                  "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, right)
        label_w = 62 if compact else 84
        kit.text({"Name": "Label", "text": "Benötigt:", "font": "title",
                  "size": T["textSize"]["small"] if compact else T["textSize"]["body"], "align": "Left",
                  "Position": off(8, 0), "Size": U(0, label_w, 1, 0)}, strip)
        x = label_w + 10
        fs = T["textSize"]["tiny"] if compact else T["textSize"]["small"]
        for idx, did in enumerate(ids):
            if idx >= FU["needMax"]:
                kit.text({"Name": "More", "text": f"+{len(ids) - FU['needMax']}", "font": "title", "size": fs,
                          "Position": off(x, 0), "Size": U(0, 34, 1, 0)}, strip)
                break
            item_w = 54 if compact else 70
            name_h = 12 if compact else 15
            yy = (need_h - (ncard[1] + 2 + name_h)) // 2
            item = {"dinoId": did, "name": "", "rarity": _species()[1].get(did, "Common"), "variant": "None"}
            kit.card({"parent": strip, "size": ncard, "item": item,
                      "position": off(x + (item_w - ncard[0]) // 2, yy), "image": assets.dino_image(did)})
            name = names.get(did, did)
            nl = kit.text({"Name": "Name", "text": name, "font": "title", "size": name_h,
                           "color": (150, 235, 90) if did in owned else C["text"],
                           "Position": off(x, yy + ncard[1] + 2), "Size": U(0, item_w, 0, name_h),
                           "TextScaled": True}, strip)
            neu.G.Inst("UITextSizeConstraint", {"MaxTextSize": name_h, "MinTextSize": 7}, nl)
            x += item_w + 4
        top += need_h + 4
    field = kit.new("Frame", {"Name": "Field", "Position": off(0, top), "Size": U(1, 0, 1, -top),
                              "BackgroundColor3": C["field"], "BackgroundTransparency": 0.15,
                              "corner": T["corner"]["field"],
                              "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, right)
    title_h = top - 4  # für die Feldhöhe unten
    cell = (S["cardWidthCompact"], S["cardHeightCompact"]) if compact else (S["cardWidth"], S["cardHeight"])
    items, hint = fuser_list(inv, uid_a, uid_b)

    def make(parent, d, pos):
        item = {"dinoId": d["dinoId"], "name": d["name"], "rarity": d["rarity"], "variant": d["variant"],
                "level": d["level"], "selected": d["selected"]}
        return kit.card({"parent": parent, "item": item, "size": cell, "position": pos,
                         "image": assets.dino_image(d["dinoId"]), "phase": int(d["uid"]) * 0.37})
    fw, fh = bw - (stage_w + gap), bh - (title_h + 4)
    g = kit.grid({"parent": field, "size": U(1, -4, 1, -4), "position": off(2, 2), "cell": cell,
                  "pad": T["spacing"]["s"], "frame_size": (fw - 4, fh - 4), "items": items, "make": make})
    if hint and len(items) <= 1:
        kit.text({"Name": "Hint", "text": hint, "size": T["textSize"]["body"] if compact else T["textSize"]["large"] - 2,
                  "color": C["textDim"], "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -10),
                  "Size": U(1, -24, 0.5, -10), "TextWrapped": True, "ZIndex": 5}, field)
    return p, g, items


def _preview_for(inv, uid_a, uid_b, discovered=False, balance=12500):
    _, _, hstats, _ = _species()
    by_uid = {d["uid"]: d for d in inv}
    hid, hname = _partners()[by_uid[uid_a]["dinoId"]][by_uid[uid_b]["dinoId"]]
    rarity = hstats.get(hid, "Secret")
    cost = {"Common": 25, "Uncommon": 50, "Rare": 100, "Epic": 200, "Legendary": 400, "Mythic": 1000,
            "Secret": 2500}[rarity]
    return {"hasHybrid": True, "canFuse": balance >= cost, "canAfford": balance >= cost, "cost": cost,
            "hybrid": {"dinoId": hid, "name": hname, "rarity": rarity, "level": 1, "discovered": discovered}}


def _pair(inv):
    """Erstes Paar mit Rezept (für Schritt 2)."""
    partners = _partners()
    for d in inv:
        for e in inv:
            if d["uid"] != e["uid"] and e["dinoId"] in partners.get(d["dinoId"], {}):
                return d["uid"], e["uid"]
    raise RuntimeError("kein Paar im Beispiel-Inventar")


def build_fuser(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    inv = fuser_inventory()
    _, g, items = fuser_window(kit, ctx.screen("menus"), inv)
    ctx.notes.append(f"Schritt 1: {len(items)} Dinos mit Rezept (mit Partner zuerst), {g['cols']} Spalten. "
                     "Inventar = Beispiel aus Config/Hybrids (erste Rezepte).")


def build_fuser_partner(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    inv = fuser_inventory()
    ua, ub = _pair(inv)
    fuser_window(kit, ctx.screen("menus"), inv, ua, ub, _preview_for(inv, ua, ub))
    ctx.notes.append("Schritt 2: Dino 1 und Partner gewählt, Liste nur passende Partner. Hybrid noch nicht entdeckt = "
                     "Silhouette mit ? und ???; Preis aus Economy.fusionCostByRarity, Kaufen grün.")


def build_fuser_no_partner(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    inv = fuser_inventory(with_partner_for_first=False)
    partners = _partners()
    owned = {d["dinoId"] for d in inv}
    lone = next(d for d in inv if d["dinoId"] in partners and not any(o in owned for o in partners[d["dinoId"]]))
    fuser_window(kit, ctx.screen("menus"), inv, lone["uid"])
    ctx.notes.append(f"{lone['name']} gewählt, kein Partner im Inventar: Hinweis mit den fehlenden Arten.")


def build_fuser_fusion(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    inv = fuser_inventory()
    ua, ub = _pair(inv)
    pv = _preview_for(inv, ua, ub)
    p, _, _ = fuser_window(kit, ctx.screen("menus"), inv)
    compact = TH.is_compact(*ctx.viewport)
    card = FX["cardCompact"] if compact else FX["card"]
    layer = kit.new("Frame", {"Name": "FuseFx", "Size": sc(1, 1), "BackgroundColor3": C["dim"],
                              "BackgroundTransparency": FX["dimTransparency"], "ZIndex": 50,
                              "corner": T["corner"]["panel"]}, p["holder"])
    h = pv["hybrid"]
    holder = kit.new("Frame", {"Name": "Result", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.52),
                               "Size": off(*card), "ZIndex": 52}, layer)
    kit.card({"parent": holder, "size": card, "image": assets.dino_image(h["dinoId"]),
              "item": {"dinoId": h["dinoId"], "name": h["name"], "rarity": h["rarity"], "variant": "None", "level": 1,
                       "rays": True}})
    kit.text({"Name": "Name", "text": f"{h['name']}!", "font": "title",
              "size": T["textSize"]["large"] + 4 if compact else T["textSize"]["title"] + 4, "AnchorPoint": (0.5, 1),
              "Position": U(0.5, 0, 0.52, -card[1] / 2 - 6), "Size": U(1, -20, 0, 44), "ZIndex": 53}, layer)
    y = card[1] / 2 + 8
    kit.text({"Name": "Note", "text": FX["newText"], "font": "title",
              "size": T["textSize"]["body"] + 2 if compact else T["textSize"]["large"], "color": C["accent"],
              "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0.52, y), "Size": U(1, -20, 0, 28), "ZIndex": 53}, layer)
    kit.text({"Name": "Tap", "text": FX["tapText"], "size": T["textSize"]["small"], "color": C["textDim"],
              "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0.52, y + 30), "Size": U(1, -20, 0, 18), "ZIndex": 53},
             layer)
    ctx.notes.append("FuseFx.simple am Ende: Tafel abgedunkelt, Hybrid-Karte mit Strahlen, Name, 'Neu im Lexikon!'. "
                     "Flug der Eltern und Blitz davor nur in Studio (Standbild).")


# ============================================================================ Ablauf
SCREENS = {
    "rebirth": {"title": "Rebirth (Windows/Rebirth.luau)", "build": build_rebirth, "ref": "06_Rebirth.png"},
    "rebirth_bestaetigen": {"title": "Rebirth: BIST DU SICHER?", "build": build_rebirth_confirm,
                            "ref": "06_Rebirth.png"},
    "lexikon": {"title": "Lexikon (Windows/Lexicon.luau)", "build": build_lexikon, "ref": "07_Index.png"},
    "lexikon_detail": {"title": "Lexikon: Detail (Screens/Rebirth/LexiconDetail.luau)", "build": build_lexikon_detail,
                       "ref": "07_Index.png"},
    "fuser": {"title": "Hybrid-Fuser (Windows/Lab.luau)", "build": build_fuser, "ref": "09_Hybrid-Fuser.png"},
    "fuser_partner": {"title": "Hybrid-Fuser: Partner gewählt", "build": build_fuser_partner,
                      "ref": "09_Hybrid-Fuser.png"},
    "fuser_kein_partner": {"title": "Hybrid-Fuser: kein Partner", "build": build_fuser_no_partner,
                           "ref": "09_Hybrid-Fuser.png"},
    "fuser_fusion": {"title": "Hybrid-Fuser: Fusion (FuseFx.luau)", "build": build_fuser_fusion,
                     "ref": "09_Hybrid-Fuser.png"},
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
                print(f"{n:22s} {s['title']}")
            return 0
        else:
            names.append(a)
    run(names or list(SCREENS), devices, out, ss)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
