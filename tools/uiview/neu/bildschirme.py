"""bildschirme.py - Nachbau der Demo-Fenster aus src/client/UIStyle/Demo (gleiche Masse und Reihenfolge).

inventar   Demo/Inventar.luau  (Referenz 04_Inventar.png)
baukasten  Demo/Baukasten.luau + Bestätigungsfenster offen (Baukasten.confirm)
hud        Demo/Hud.luau (HUD-Skizze nach dem Auftrag)
"""
from __future__ import annotations

import assets
import demo_data as D
import theme as TH
from kit import Kit, U, off, sc

T = TH.TH
S = T["sizes"]
C = T["colors"]


def _card_maker(kit, cell, epic_sweep=0.45):
    def make(parent, item, pos):
        return kit.card({"parent": parent, "item": item, "size": cell, "position": pos,
                         "image": assets.dino_image(item["dinoId"]),
                         "sweep": epic_sweep if item["rarity"] == "Epic" else None,
                         "phase": (int(item["uid"]) * 0.37) % 1.3})
    return make


# ---------------------------------------------------------------------------- Inventar
def build_inventar(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    items = D.build(99)
    root = ctx.screen("menus")
    footer = [
        {"text": "Mehr Platz", "icon": "slots", "color": "info", "size": (210, S["buttonHeight"]),
         "pill": {"icon": "currency", "text": TH.integer(250)}},
        {"text": "Beste ausrüsten", "icon": "check", "color": "confirm", "size": (260, S["buttonHeight"]),
         "hover": True, "sweep": 0.5},
        {"text": "Verkaufen", "icon": "sell", "color": "deny", "size": (200, S["buttonHeight"])},
    ]
    p = kit.panel({"root": root, "name": "Inventar", "title": "Inventar", "icon": "inventory",
                   "family": T["menuFamily"]["Inventory"], "size": (820, 540),
                   "info": f"{TH.integer(len(items))}/{TH.integer(D.LIMIT)}", "infoIcon": "inventory",
                   "footer": footer})
    body = p["body"]
    bw, bh = p["body_size"]
    compact = p["compact"]
    bar_h = S["searchHeightCompact"] if compact else S["searchHeight"]
    sort_w = 150 if compact else 180
    kit.search({"parent": body, "height": bar_h, "size": U(1, -sort_w - T["spacing"]["s"], 0, bar_h),
                "placeholder": "Suchen ..."})
    kit.candy({"name": "Sort", "text": "Seltenheit", "icon": "sort", "color": "info",
               "size": (sort_w, bar_h + T["candy"]["lipHeight"]), "anchor": (1, 0), "position": U(1, 0, 0, -2),
               "textSize": T["textSize"]["body"], "parent": body})
    field = kit.new("Frame", {"Name": "Field", "Position": off(0, bar_h + T["spacing"]["s"]),
                              "Size": U(1, 0, 1, -bar_h - T["spacing"]["s"]), "BackgroundColor3": C["field"],
                              "BackgroundTransparency": 0.15, "corner": T["corner"]["field"],
                              "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, body)
    cell = (S["cardWidthCompact"], S["cardHeightCompact"]) if compact else (S["cardWidth"], S["cardHeight"])
    fh = bh - bar_h - T["spacing"]["s"]
    g = kit.grid({"parent": field, "size": U(1, -4, 1, -4), "position": off(2, 2), "cell": cell,
                  "pad": T["spacing"]["s"] + 2, "frame_size": (bw - 4, fh - 4), "items": items,
                  "make": _card_maker(kit, cell)})
    ctx.notes.append(f"Raster: {g['cols']} Spalten, 99 Beispiel-Dinos (Demo/Data), Scroll oben. Standbild: "
                     "Maus über 'Beste ausrüsten' (+4 %, Glanz-Sweep halb durch), Episch-Karten mit Sweep.")


# ---------------------------------------------------------------------------- Baukasten
def _section(kit, lst, order, title, height):
    kit.text({"Name": f"Title{order}", "text": title, "font": "title", "size": T["textSize"]["large"] - 2,
              "align": "Left", "Size": U(1, 0, 0, 28), "LayoutOrder": order * 2 - 1}, lst)
    return kit.new("Frame", {"Name": f"Row{order}", "Size": U(1, 0, 0, height), "AutomaticSize": "Y",
                             "LayoutOrder": order * 2,
                             "list": {"dir": "H", "gap": T["spacing"]["m"], "va": "Center", "wraps": True},
                             "pad": {"l": 14, "r": 6, "t": 8, "b": 10}}, lst)


def build_baukasten(ctx, with_confirm=True):
    kit = Kit(ctx)
    ctx.modal = True
    root = ctx.screen("menus")
    p = kit.panel({"root": root, "name": "Baukasten", "title": "Baukasten", "icon": "\U0001F9F0", "family": "economy",
                   "size": (1040, 640), "info": "Sonniges Urzeittal"})
    lst = kit.scroll_list({"parent": p["body"], "gap": 2, "pad": {"l": 2, "r": 10, "t": 2, "b": 8}, "ha": "Left"})
    h = S["buttonHeight"]
    row = _section(kit, lst, 1, "Buttons", h + 16)
    kit.candy({"parent": row, "layoutOrder": 1, "text": "Kaufen", "icon": "check", "color": "confirm", "size": (170, h)})
    kit.candy({"parent": row, "layoutOrder": 2, "text": "Verkaufen", "icon": "sell", "color": "deny", "size": (190, h),
               "hover": True, "sweep": 0.45})
    kit.candy({"parent": row, "layoutOrder": 3, "text": "Reroll R$40", "icon": "\U0001F3B2", "color": "robux",
               "size": (210, h)})
    kit.candy({"parent": row, "layoutOrder": 4, "text": "Mehr Platz", "icon": "slots", "color": "info", "size": (200, h),
               "pill": {"icon": "currency", "text": "250"}})
    kit.candy({"parent": row, "layoutOrder": 5, "text": "4:59", "icon": "timer", "color": "inactive", "size": (130, h),
               "enabled": False})
    kit.candy({"parent": row, "layoutOrder": 6, "text": "Abgeholt", "icon": "check", "color": "amber", "size": (170, h)})
    kit.round_button({"parent": row, "layoutOrder": 7, "icon": "shop", "label": "Store", "color": T["families"]["economy"],
                      "badge": 3})
    row = _section(kit, lst, 2, "Karten", S["cardHeight"] + 16)
    for i, rid in enumerate(T["rarityOrder"], 1):
        b = next(x for x in D.BASE if x["rarity"] == rid)
        item = dict(b, uid=f"R{i}")
        kit.card({"parent": row, "layoutOrder": i, "item": item, "image": assets.dino_image(item["dinoId"]),
                  "sweep": 0.45 if rid == "Epic" else None, "phase": i * 0.21})
    row = _section(kit, lst, 3, "Bausteine", 110)
    bars = kit.new("Frame", {"Name": "Bars", "Size": off(300, 96), "LayoutOrder": 1}, row)
    kit.progress({"parent": bars, "size": U(1, 0, 0, S["progressHeight"]), "value": 100, "max": 500})
    kit.currency({"parent": bars, "icon": "coins", "value": 1300, "size": (140, 38), "position": off(14, 48)})
    kit.currency({"parent": bars, "icon": "currency", "value": 10000, "size": (130, 38), "position": off(170, 48)})
    kit.slot({"parent": row, "layoutOrder": 2, "size": 90})
    kit.slot({"parent": row, "layoutOrder": 3, "size": 90, "icon": "dino"})
    kit.tabs({"parent": row, "layoutOrder": 4, "vertical": True, "size": (150, 40), "selected": "Epic",
              "items": [{"id": "Common", "text": "Gewöhnlich", "color": "Common"},
                        {"id": "Epic", "text": "Episch", "color": "Epic", "progress": "3/12"},
                        {"id": "Secret", "text": "Secret", "color": "Secret"}]})
    kit.candy({"parent": row, "layoutOrder": 5, "text": "Bist du sicher?", "color": "deny", "size": (220, h)})
    if with_confirm:
        kit.confirm({"title": "BIST DU SICHER?", "text": "Rebirth setzt deinen Fortschritt zurück.",
                     "loses": ["Münzen", "Glück (mit Bonus)", "Zonen (zurück zu Trias I)"],
                     "keeps": ["Dinos und Hybride", "Fossilien", "Traits und Käufe"],
                     "yesText": "Ja, Rebirth", "icon": "rebirth"}, ctx.screen("dialogs"))
        ctx.notes.append("Bestätigungsfenster (Band dialogs, DisplayOrder 19) über dem Baukasten; beide Abdunkelungen "
                         "liegen übereinander.")
    ctx.notes.append("Standbild: Maus über 'Verkaufen' (+4 %, Glanz-Sweep), Legendär/Mythisch Aura im Puls, "
                     "Mythisch Funken, Secret Regenbogen-Rand, Strahlen und Glitzer, Episch Sweep.")


def build_baukasten_offen(ctx):
    build_baukasten(ctx, with_confirm=False)


# ---------------------------------------------------------------------------- HUD
SAMPLE = {
    "luck": 1300, "streak": "×1,5", "coins": 12500, "fossils": 350,
    "boosts": [("potion", "4:32"), ("boost", "12:05"), ("draw", "28:10")],
    "menu": [("Store", "shop", "Store", "economy", 0), ("Inventory", "inventory", "Inventar", "collect", 3),
             ("Index", "lexicon", "Index", "collect", 0), ("Trade", "trade", "Handel", "social", 1),
             ("Rebirth", "rebirth", "Rebirth", "progress", 0), ("Playtime", "gift", "Belohnung", "economy", 2)],
}


def hud_metrics(compact):
    return {"margin": T["device"]["margin"],
            "button": S["hudSideButtonCompact"] if compact else S["hudSideButton"],
            "cols": 3 if compact else 2, "gapX": 16 if compact else 14, "gapY": 20 if compact else 24,
            "currencyW": 128 if compact else 160, "currencyH": 34 if compact else 40,
            "luckW": 210 if compact else 250, "luckH": 52 if compact else 62,
            "fightW": 190 if compact else S["fightButtonWidth"], "fightH": 62 if compact else S["fightButtonHeight"],
            "boostW": 104 if compact else 124, "boostH": 34 if compact else 40}


def build_hud(ctx):
    kit = Kit(ctx)
    root = ctx.screen("hud")
    holder = kit.new("Frame", {"Name": "HudSkizze", "Size": sc(1, 1)}, root)
    m = hud_metrics(TH.is_compact(*ctx.viewport))
    s = SAMPLE
    kit.currency({"parent": holder, "icon": "coins", "value": s["coins"], "size": (m["currencyW"], m["currencyH"]),
                  "anchor": (0, 1), "position": U(0, m["margin"] + m["currencyH"] * 0.3, 1, -m["margin"])})
    kit.currency({"parent": holder, "icon": "currency", "value": s["fossils"], "size": (m["currencyW"], m["currencyH"]),
                  "anchor": (0, 1),
                  "position": U(0, m["margin"] + m["currencyH"] * 0.6 + m["currencyW"] + 8, 1, -m["margin"])})
    luck_y = m["margin"] + m["currencyH"] + 10
    luck = kit.new("Frame", {"Name": "Luck", "AnchorPoint": (0, 1), "Position": U(0, m["margin"] + m["luckH"] * 0.35, 1, -luck_y),
                             "Size": off(m["luckW"], m["luckH"]), "BackgroundColor3": C["white"],
                             "BackgroundTransparency": 0, "corner": 999,
                             "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                             "gradient": {"top": C["panelTop"], "bottom": C["field"]}}, holder)
    kit.icon("luck", int(m["luckH"] * 1.25), luck, {"AnchorPoint": (0.5, 0.5), "Position": U(0, m["luckH"] * 0.3, 0.5, 0),
                                                     "Rotation": -10, "ZIndex": 3})
    kit.text({"Name": "Value", "text": TH.abbreviate(s["luck"]), "font": "title", "size": int(m["luckH"] * 0.62),
              "align": "Left", "TextColor3": C["luck"], "Position": off(m["luckH"] * 0.95, -2), "Size": U(0.5, 0, 1, 0),
              "ZIndex": 3}, luck)
    kit.text({"Name": "Caption", "text": "Glück", "font": "text", "size": T["textSize"]["tiny"], "align": "Left",
              "Position": U(0, m["luckH"] * 0.98, 1, -14), "Size": off(60, 12), "ZIndex": 3}, luck)
    streak = kit.new("Frame", {"Name": "Streak", "AnchorPoint": (1, 0.5), "Position": U(1, -8, 0.5, 0),
                               "Size": off(m["luckH"] * 1.15, m["luckH"] * 0.62), "BackgroundColor3": C["white"],
                               "BackgroundTransparency": 0, "corner": 999, "stroke": {"color": C["outline"], "thickness": 2},
                               "gradient": T["buttons"]["amber"], "ZIndex": 3}, luck)
    kit.text({"Name": "Text", "text": s["streak"], "font": "number", "size": int(m["luckH"] * 0.36), "Size": sc(1, 1),
              "ZIndex": 4}, streak)
    rows = -(-len(s["menu"]) // m["cols"])
    grid_w = m["cols"] * m["button"] + (m["cols"] - 1) * m["gapX"]
    grid_h = rows * m["button"] + (rows - 1) * m["gapY"] + 14
    menu = kit.new("Frame", {"Name": "Menu", "AnchorPoint": (0, 1),
                             "Position": U(0, m["margin"] + 4, 1, -(luck_y + m["luckH"] + 16)),
                             "Size": off(grid_w, grid_h)}, holder)
    for i, (mid, icon, label, fam, badge) in enumerate(s["menu"]):
        col, row = i % m["cols"], i // m["cols"]
        kit.round_button({"parent": menu, "name": mid, "icon": icon, "label": label, "color": T["families"][fam],
                          "size": m["button"], "badge": badge,
                          "position": off(col * (m["button"] + m["gapX"]), row * (m["button"] + m["gapY"]))})
    kit.candy({"parent": holder, "name": "Fight", "text": "KÄMPFEN", "icon": "battle", "color": "deny",
               "size": (m["fightW"], m["fightH"]), "textSize": int(m["fightH"] * 0.46), "anchor": (0.5, 1),
               "position": U(0.5, 0, 1, -m["margin"])})
    boosts = kit.new("Frame", {"Name": "Boosts", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, m["margin"]),
                               "Size": off(len(s["boosts"]) * (m["boostW"] + 10), m["boostH"] + 16),
                               "list": {"dir": "H", "gap": 10, "ha": "Center"}}, holder)
    for i, (icon, txt) in enumerate(s["boosts"], 1):
        pill = kit.new("Frame", {"Name": f"Boost{i}", "Size": off(m["boostW"], m["boostH"]), "LayoutOrder": i,
                                 "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "corner": 999,
                                 "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                                 "gradient": {"top": C["panelTop"], "bottom": C["field"]}}, boosts)
        kit.icon(icon, int(m["boostH"] * 1.05), pill, {"AnchorPoint": (0.5, 0.5), "Position": U(0, m["boostH"] * 0.4, 0.5, 0),
                                                       "ZIndex": 3})
        kit.text({"Name": "Time", "text": txt, "font": "number", "size": int(m["boostH"] * 0.55),
                  "Position": off(m["boostH"] * 0.85, 0), "Size": U(1, -m["boostH"] * 0.9, 1, 0), "ZIndex": 3}, pill)
    ctx.notes.append("HUD-Skizze (Demo/Hud): Glück + Münzen/Fossilien unten links, Menü-Knöpfe links "
                     f"({m['cols']} Spalten), KÄMPFEN unten Mitte, Boosts oben. Altes HUD ausgeblendet.")


SCREENS = {
    "inventar": {"title": "Beispielmenü Inventar (Demo/Inventar)", "build": build_inventar, "ref": "04_Inventar.png"},
    "baukasten": {"title": "Baukasten mit Bestätigungsfenster (Demo/Baukasten)", "build": build_baukasten,
                  "ref": "06_Rebirth.png"},
    "baukasten_offen": {"title": "Baukasten-Tafel (Demo/Baukasten)", "build": build_baukasten_offen,
                        "ref": "07_Index.png"},
    "hud": {"title": "HUD-Skizze (Demo/Hud)", "build": build_hud},
}
