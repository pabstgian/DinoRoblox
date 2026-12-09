"""screens_inventar.py - Bilder der Fenster Inventar, Team und Handel (Agent INVENTAR, Neubau Phase 2) ohne Studio.

Nachbau (gleiche Masse, Farben, Texte, Reihenfolge) von:
  inventar, inventar_300, inventar_filter   MenuController/Windows/Inventory.luau
  dino_detail                               UIStyle/Screens/Inventar/DinoDetail.luau (über dem Inventar)
  verkaufen                                 Inventory.luau openBulkSell + UIStyle/Screens/Inventar/Dialog.luau
  team, pets                                MenuController/Windows/Team.luau
  handel_lobby, handel, handel_pruefen      MenuController/Windows/Trade.luau
Karten: UIStyle/Screens/Inventar/DinoCards.luau (Karte in Grundgrösse, UIScale "Fit"), Raster: DinoGrid.luau
(gleiche Formel für Spalten und Zellbreite; gezeichnet werden nur die Zellen, die das Luau-Raster auch baut).

Aufruf (im Projektordner, Pillow-venv):
    python -I -B tools/uiview/neu/screens_inventar.py --out <Ordner>
    python -I -B tools/uiview/neu/screens_inventar.py handel --device phone --out <Ordner>
    python -I -B tools/uiview/neu/screens_inventar.py --list

Daten: Beispiel-Dinos aus UIStyle/Demo/Data.luau (demo_data.py), Spieler und Zustände unten (Beispiele).
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
sys.path.insert(0, HERE)

import neu  # noqa: E402  (setzt sys.path, Schriften, Ctx, render)
import assets  # noqa: E402
import demo_data as D  # noqa: E402
import gui as G  # noqa: E402
import theme as TH  # noqa: E402
from kit import Kit, U, off, sc  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

T = TH.TH
S = T["sizes"]
C = T["colors"]
SP = T["spacing"]
TS = T["textSize"]
LIP = T["candy"]["lipHeight"]
OFF = {"top": C["fieldStroke"], "bottom": C["field"]}


def compact_of(ctx):
    return TH.is_compact(*ctx.viewport)


# ---------------------------------------------------------------------------- Beispiel-Daten
def demo_dinos(n):
    """Demo/Data.build(n) als Inventar-Einträge (wie State.getDinos) mit ein paar Marken."""
    out = []
    for it in D.build(n):
        u = int(it["uid"])
        out.append({"uid": it["uid"], "dinoId": it["dinoId"], "name": it["name"], "rarity": it["rarity"],
                    "rarityOrder": D.ORDER[it["rarity"]], "variant": it["variant"], "era": it["era"],
                    "level": it["level"], "damage": it["damage"], "health": it["health"],
                    "companion": bool(it["equipped"]), "inTeam": u in (2, 9, 14), "favorite": u % 11 == 4,
                    "locked": u % 13 == 6, "fossilized": u % 17 == 8, "obtainedAt": u})
    return out


def variant_rank(d):
    return 1 if (d.get("variant") or "None") != "None" else 0


def sort_rarity(lst):
    """Inventory.luau buildList, Sortierung "rarity"."""
    lst.sort(key=lambda d: (-d["rarityOrder"], -variant_rank(d), -d["level"], str(d["uid"])))
    return lst


def avatar_image(seed):
    """Platzhalter für das Roblox-Kopfbild (rbxthumb AvatarHeadShot): einfacher Klotz-Kopf."""
    size = 96
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    shirts = [(74, 144, 226), (226, 88, 74), (90, 190, 110), (170, 110, 220), (240, 170, 60)]
    d.rectangle((14, 70, 82, 96), fill=shirts[seed % len(shirts)] + (255,))
    d.rounded_rectangle((22, 14, 74, 70), radius=12, fill=(245, 205, 70, 255), outline=(20, 20, 31, 255), width=3)
    d.ellipse((34, 32, 42, 42), fill=(20, 20, 31, 255))
    d.ellipse((54, 32, 62, 42), fill=(20, 20, 31, 255))
    d.arc((36, 40, 60, 60), 20, 160, fill=(20, 20, 31, 255), width=3)
    return img


# ---------------------------------------------------------------------------- DinoCards.cell
DC = {"selectedTransparency": 0.5, "selectedStroke": 4, "dimTransparency": 0.35, "flagSize": 17, "flagTop": 28}
BASE = (S["cardWidth"], S["cardHeight"])
ASPECT = S["cardHeight"] / S["cardWidth"]


def dino_cell(kit, parent, dino, width, position=None, state=None, show_equipped=True, flags=True, z=1):
    """Wie DinoCards.cell + set(dino): Hülle in Grundgrösse mit UIScale "Fit", Kit.card, Marken, Schleier."""
    props = {"Name": "Cell", "Size": off(*BASE), "ZIndex": z}
    if position is not None:
        props["Position"] = position
    cont = kit.new("Frame", props, parent)
    G.Inst("UIScale", {"Name": "Fit", "Scale": max(0.2, width / BASE[0])}, cont)
    st = state(dino) if state else {}
    equipped = show_equipped and bool(dino.get("companion"))
    item = {"uid": dino["uid"], "dinoId": dino["dinoId"], "name": dino["name"], "rarity": dino["rarity"],
            "variant": dino.get("variant", "None"), "level": dino.get("level", 1), "damage": dino.get("damage"),
            "health": dino.get("health"), "equipped": bool(st.get("selected") or equipped)}
    card = kit.card({"parent": cont, "item": item, "image": assets.dino_image(dino["dinoId"]),
                     "sweep": 0.45 if dino["rarity"] == "Epic" else None,
                     "phase": (int(dino["uid"]) * 0.37) % 1.3 if str(dino["uid"]).isdigit() else 0})
    btn = card["button"]
    fl = kit.new("Frame", {"Name": "Flags", "Position": off(5, DC["flagTop"]),
                           "Size": off(DC["flagSize"] + 2, (DC["flagSize"] + 2) * 4), "ZIndex": 11,
                           "list": {"dir": "V", "gap": 2}}, btn)
    for i, (name, key) in enumerate((("team", "inTeam"), ("star", "favorite"), ("lock", "locked"),
                                     ("currency", "fossilized")), 1):
        kit.icon(name, DC["flagSize"], fl, {"LayoutOrder": i, "ZIndex": 11,
                                            "Visible": bool(flags and dino.get(key))})
    kit.new("Frame", {"Name": "Selected", "Size": sc(1, 1), "BackgroundColor3": C["check"],
                      "BackgroundTransparency": DC["selectedTransparency"], "ZIndex": 10, "corner": T["corner"]["card"],
                      "stroke": {"color": C["check"], "thickness": DC["selectedStroke"]},
                      "Visible": bool(st.get("selected"))}, btn)
    dim = kit.new("Frame", {"Name": "Dimmed", "Size": sc(1, 1), "BackgroundColor3": C["dim"],
                            "BackgroundTransparency": DC["dimTransparency"], "ZIndex": 14,
                            "corner": T["corner"]["card"], "Visible": bool(st.get("dimmed"))}, btn)
    kit.text({"Name": "Reason", "text": kit.EMOJI.get(st.get("dimIcon") or "lock", st.get("dimIcon") or "lock"),
              "size": 30, "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.38), "Size": off(40, 40), "ZIndex": 15,
              "textStroke": False}, dim)
    return cont


# ---------------------------------------------------------------------------- DinoGrid
SCROLLBAR = 10


def grid_metrics(w, target, gap, pad, min_c=None, max_c=None):
    """DinoGrid.metrics."""
    inner = w - SCROLLBAR - 2 * pad
    cols = math.floor((inner + gap) / (target + gap) + 0.5)
    cols = max(min_c or 1, min(max_c or 99, cols))
    cols = max(1, cols)
    cell_w = math.floor((inner - (cols - 1) * gap) / cols)
    return cols, cell_w


def dino_grid(kit, parent, frame_size, items, target, make, position=None, size=None, gap=None, pad=None,
              empty_text="Hier ist noch nichts.", name="DinoGrid"):
    """Wie DinoGrid.new + setItems (Scroll-Lage oben). make(parent, item, width, position)."""
    gap = S["cardGap"] if gap is None else gap
    pad = SP["s"] if pad is None else pad
    w, h = frame_size
    scroll = kit.new("ScrollingFrame", {"Name": name, "Size": size or sc(1, 1), "Position": position or U()}, parent)
    cols, cell_w = grid_metrics(w, target, gap, pad)
    cell_h = math.floor(cell_w * ASPECT)
    row_h = cell_h + gap
    rows = math.ceil(len(items) / cols)
    canvas = max(0, 2 * pad + rows * row_h - gap)
    kit.text({"Name": "Empty", "text": empty_text, "size": TS["body"] + 1, "color": C["textDim"],
              "Position": off(10, 16), "Size": U(1, -20, 0, 60), "TextWrapped": True, "Visible": len(items) == 0,
              "ZIndex": 2}, scroll)
    if canvas > h:  # Scrollleiste (ScrollBarThickness 8, Farbe fieldStroke)
        kit.new("Frame", {"Name": "ScrollBar", "AnchorPoint": (1, 0), "Position": U(1, 0, 0, 0),
                          "Size": off(8, max(24, h * h / canvas)), "BackgroundColor3": C["fieldStroke"],
                          "BackgroundTransparency": 0, "corner": 4, "ZIndex": 20}, scroll)
    need = cols * (math.ceil(h / row_h) + 1)
    inner = w - SCROLLBAR - 2 * pad
    x0 = pad + math.floor((inner - (cols * (cell_w + gap) - gap)) / 2)
    for index in range(min(need, len(items))):
        row, col = divmod(index, cols)
        make(scroll, items[index], cell_w, off(x0 + col * (cell_w + gap), pad + row * row_h))
    return {"frame": scroll, "cols": cols, "cell": (cell_w, cell_h), "need": need, "rows": rows}


def field_frame(kit, parent, position, size, name="Field"):
    return kit.new("Frame", {"Name": name, "Position": position, "Size": size, "BackgroundColor3": C["field"],
                             "BackgroundTransparency": 0.15, "corner": T["corner"]["field"],
                             "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, parent)


# ---------------------------------------------------------------------------- Dialog.luau
DLG = {"width": 520, "buttonWidth": 200, "charWidth": 0.5, "lineGap": 4, "minContentHeight": 50}


def dlg_lines_height(lines, body_w, text_size):
    if not lines:
        return 0
    per_row = max(8, math.floor((body_w - 24) / (text_size * DLG["charWidth"])))
    rows = 0
    for line in lines:
        text = str(line.get("text", "")) if isinstance(line, dict) else str(line)
        rows += max(1, math.ceil(len(text) / per_row))
    return math.ceil(rows * (text_size + 6) + (len(lines) - 1) * DLG["lineGap"] + 8)


def dlg_panel_height(content_h, has_footer, compact):
    header_h = S["headerHeightCompact"] if compact else S["headerHeight"]
    pad = SP["s"] if compact else SP["m"]
    footer_inside = S["buttonHeight"] * (1 - S["footerOverhang"]) + pad if has_footer else 0
    return math.ceil(header_h + 2 * pad + footer_inside + content_h)


def dialog(kit, ctx, o):
    """Wie Dialog.open (offen). Rückgabe: (panel, area, area_size)."""
    compact = compact_of(ctx)
    width = o.get("width", DLG["width"])
    pad = SP["s"] if compact else SP["m"]
    header_h = S["headerHeightCompact"] if compact else S["headerHeight"]
    has_footer = o.get("yes") is not None or o.get("no") is not None
    footer_inside = S["buttonHeight"] * (1 - S["footerOverhang"]) + pad if has_footer else 0
    text_size = o.get("textSize", TS["body"] + 1)
    lines = o.get("lines") or ([o["text"]] if o.get("text") else [])
    body_w = width - 2 * pad - 4
    lines_h = dlg_lines_height(lines, body_w, text_size)
    extra_h = o.get("height", 0)
    gap_h = SP["s"] if lines_h > 0 and extra_h > 0 else 0
    content_h = max(lines_h + gap_h + extra_h, DLG["minContentHeight"])
    want = (width, dlg_panel_height(content_h, has_footer, compact))
    footer = []
    if o.get("yes"):
        y = o["yes"]
        footer.append({"text": y.get("text", "Ja"), "icon": None if y.get("icon") is False else y.get("icon", "check"),
                       "color": y.get("color", "confirm"), "size": (y.get("width", DLG["buttonWidth"]), S["buttonHeight"]),
                       "enabled": y.get("enabled", True)})
    if o.get("no"):
        n = o["no"]
        footer.append({"text": n.get("text", "Abbrechen"), "icon": n.get("icon") or None, "color": n.get("color", "deny"),
                       "size": (n.get("width", DLG["buttonWidth"]), S["buttonHeight"])})
    root = ctx.screen("dialogs")
    p = kit.panel({"root": root, "name": o.get("name", "Dialog"), "title": o.get("title", ""), "icon": o.get("icon"),
                   "family": o.get("family", "collect"), "size": want, "footer": footer or None})
    body = p["body"]
    bw, bh = p["body_size"]
    lines_frame_h = 0
    if lines:
        h = max(36, min(lines_h, bh - extra_h - gap_h)) if extra_h > 0 else bh
        lst = kit.scroll_list({"parent": body, "name": "Lines", "size": U(1, 0, 0, h), "gap": DLG["lineGap"],
                               "pad": {"l": 6, "r": 10, "t": 2, "b": 2}})
        for i, line in enumerate(lines, 1):
            spec = line if isinstance(line, dict) else {"text": line}
            kit.text({"Name": "Line", "text": str(spec.get("text", "")), "size": spec.get("size", text_size),
                      "font": spec.get("font", "text"), "color": spec.get("color"),
                      "align": spec.get("align", o.get("align", "Center")), "Size": U(1, 0, 0, 0),
                      "AutomaticSize": "Y", "TextWrapped": True, "LayoutOrder": i}, lst)
        lines_frame_h = h
    area, area_size = None, None
    if o.get("build"):
        y = lines_frame_h + gap_h if lines else 0
        area = kit.new("Frame", {"Name": "Content", "Position": off(0, y), "Size": U(1, 0, 1, -y)}, body)
        area_size = (bw, bh - y)
        o["build"](area, area_size)
    return p, area, area_size


# ---------------------------------------------------------------------------- Inventory.luau
INV = {"panelSize": (1000, 640), "cardWidth": 172, "cardWidthCompact": 100, "sortWidth": 176, "filterWidth": 132,
       "iconButton": 40, "footerWidths": {"slots": 220, "best": 270, "sell": 210},
       "footerWidthsCompact": {"slots": 184, "best": 226, "sell": 176}, "footerTextCompact": 19,
       "chip": (128, 34), "chipCompact": (116, 32), "bulkChip": (136, 34), "bulkChipCompact": (128, 30)}
SORTS = ["Seltenheit", "Level", "Zeitalter", "Neueste"]


def build_inventory(ctx, dinos, slots, filters=None, popover=False):
    """Inventar-Tafel. filters: {"rarity": set(...)} (nur für das Filter-Bild). Rückgabe: Infos für Notizen."""
    kit = Kit(ctx)
    ctx.modal = True
    compact = compact_of(ctx)
    root = ctx.screen("menus")
    widths = INV["footerWidthsCompact"] if compact else INV["footerWidths"]
    ft = INV["footerTextCompact"] if compact else None
    footer = [
        {"name": "MoreSpace", "text": "Mehr Platz", "icon": "slots", "color": "info",
         "size": (widths["slots"], S["buttonHeight"]), "textSize": ft, "pill": {"icon": "currency", "text": "250"}},
        {"name": "EquipBest", "text": "Beste ausrüsten", "icon": "check", "color": "confirm",
         "size": (widths["best"], S["buttonHeight"]), "textSize": ft},
        {"name": "Sell", "text": "Verkaufen", "icon": "sell", "color": "deny",
         "size": (widths["sell"], S["buttonHeight"]), "textSize": ft},
    ]
    p = kit.panel({"root": root, "name": "Inventory", "title": "Inventar", "icon": "inventory",
                   "family": T["menuFamily"]["Inventory"], "size": INV["panelSize"],
                   "info": f"{TH.integer(len(dinos))}/{TH.integer(slots)}", "infoIcon": "inventory", "footer": footer})
    body, header = p["body"], p["header"]
    bw, bh = p["body_size"]
    bar_h = S["searchHeightCompact"] if compact else S["searchHeight"]
    gap_s = SP["s"]
    active = len(filters.get("rarity", ())) if filters else 0
    if compact:
        bar = kit.new("Frame", {"Name": "Toolbar", "AnchorPoint": (0, 0.5), "Position": U(0, 196, 0.5, 0),
                                "Size": U(1, -196 - 168, 0, INV["iconButton"]), "ZIndex": 7}, header)
        w = INV["iconButton"]
        s = kit.search({"parent": bar, "height": bar_h, "size": U(1, -2 * (w + 6), 0, bar_h),
                        "placeholder": "Suchen ..."})
        s["Position"] = U(0, 0, 0.5, -bar_h / 2)
        kit.candy({"parent": bar, "name": "Sort", "icon": "sort", "color": "info", "size": (w, w), "anchor": (1, 0.5),
                   "position": U(1, -(w + 6), 0.5, 0)})
        kit.candy({"parent": bar, "name": "Filter", "icon": "🔽", "color": "amber", "size": (w, w), "anchor": (1, 0.5),
                   "position": U(1, 0, 0.5, 0), "badge": active})
    else:
        kit.search({"parent": body, "height": bar_h,
                    "size": U(1, -(INV["sortWidth"] + INV["filterWidth"] + 2 * gap_s), 0, bar_h),
                    "placeholder": "Suchen ..."})
        kit.candy({"parent": body, "name": "Sort", "text": SORTS[0], "icon": "sort", "color": "info",
                   "size": (INV["sortWidth"], bar_h + LIP), "anchor": (1, 0),
                   "position": U(1, -(INV["filterWidth"] + gap_s), 0, -2), "textSize": TS["body"]})
        kit.candy({"parent": body, "name": "Filter", "text": "Filter", "icon": "🔽", "color": "amber",
                   "size": (INV["filterWidth"], bar_h + LIP), "anchor": (1, 0), "position": U(1, 0, 0, -2),
                   "textSize": TS["body"], "badge": active})
    field_top = 0 if compact else bar_h + gap_s
    field = field_frame(kit, body, off(0, field_top), U(1, 0, 1, -field_top))
    items = list(dinos)
    if filters and filters.get("rarity"):
        items = [d for d in items if d["rarity"] in filters["rarity"]]
    sort_rarity(items)
    target = INV["cardWidthCompact"] if compact else INV["cardWidth"]

    def make(parent, d, width, pos):
        dino_cell(kit, parent, d, width, pos)

    g = dino_grid(kit, field, (bw - 4, bh - field_top - 4), items, target, make, position=off(2, 2),
                  size=U(1, -4, 1, -4), pad=gap_s + 2, empty_text="Keine Dinos gefunden.")
    if popover:
        _filter_popover(kit, p, compact, bar_h, filters or {})
    return {"panel": p, "grid": g, "kit": kit, "items": items}


def _filter_popover(kit, p, compact, bar_h, filters):
    chip = INV["chipCompact"] if compact else INV["chip"]
    pop_w = 24 + 4 * chip[0] + 3 * 6
    pop_top = S["headerHeightCompact"] + 4 if compact else S["headerHeight"] + SP["m"] + bar_h + 6
    pop_h = min(250, p["size"][1] - pop_top - 12 - S["buttonHeight"] * (1 - S["footerOverhang"]))
    shell = p["shell"]
    kit.new("TextButton", {"Name": "PopoverCatcher", "Text": "", "Size": sc(1, 1), "ZIndex": 19, "textStroke": False},
            shell)
    pop = kit.new("ScrollingFrame", {"Name": "FilterPopover", "AnchorPoint": (1, 0), "Position": U(1, -14, 0, pop_top),
                                     "Size": off(pop_w, pop_h), "BackgroundColor3": C["panelBottom"],
                                     "BackgroundTransparency": 0, "ZIndex": 20, "corner": T["corner"]["field"],
                                     "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                                     "list": {"dir": "V", "gap": 6}, "pad": {"l": 12, "r": 12, "t": 10, "b": 12}}, shell)

    def section(text, order):
        kit.text({"Name": "Section", "text": text, "font": "title", "size": TS["small"] + 1, "color": C["textDim"],
                  "align": "Left", "Size": U(1, 0, 0, 18), "LayoutOrder": order, "ZIndex": 21}, pop)

    def row(order):
        return kit.new("Frame", {"Name": "Row", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": order,
                                 "ZIndex": 21, "grid": {"cell": chip, "gap": 6}}, pop)

    def chip_btn(parent, text, color_on, order, on):
        kit.candy({"parent": parent, "text": text, "color": color_on if on else OFF, "size": chip,
                   "textSize": TS["small"] + 1, "layoutOrder": order, "zIndex": 22})

    section("Seltenheit", 1)
    r = row(2)
    for i, rid in enumerate(T["rarityOrder"], 1):
        chip_btn(r, TH.rarity(rid)["name"], kit.tab_colors(rid), i, rid in filters.get("rarity", ()))
    section("Zeitalter", 3)
    r = row(4)
    for i, era in enumerate(("Trias", "Jura", "Kreide", "Eiszeit"), 1):
        chip_btn(r, era, T["buttons"]["amber"], i, False)
    section("Nur", 5)
    r = row(6)
    chip_btn(r, "✨ Varianten", T["buttons"]["robux"], 1, False)
    chip_btn(r, "🧬 Hybride", T["buttons"]["info"], 2, False)
    chip_btn(r, "⭐ Favoriten", T["buttons"]["amber"], 3, False)
    kit.candy({"parent": r, "text": "Alle", "icon": "close", "color": "deny", "size": chip, "textSize": TS["small"] + 1,
               "layoutOrder": 4, "zIndex": 22})


def build_inventar(ctx):
    info = build_inventory(ctx, demo_dinos(99), 100)
    g = info["grid"]
    ctx.notes.append(f"99 Beispiel-Dinos (Demo/Data), Raster {g['cols']} Spalten, Karte {g['cell'][0]}×{g['cell'][1]} "
                     f"(Wunsch {INV['cardWidthCompact'] if compact_of(ctx) else INV['cardWidth']}), gebaut: "
                     f"{min(g['need'], len(info['items']))} Karten. Marken links: ⚔ Team, ⭐ Favorit, 🔒 Schutz, "
                     "🦴 Fossil; grüner Haken = Pet.")


def build_inventar_300(ctx):
    info = build_inventory(ctx, demo_dinos(300), 350)
    g = info["grid"]
    ctx.notes.append(f"300 Dinos: Raster {g['cols']} Spalten × {g['rows']} Reihen, aber nur {g['need']} Karten gebaut "
                     "(Ring-Puffer, DinoGrid). Auf schwachen Handys ohne 3D (DinoCards.measure).")


def build_inventar_filter(ctx):
    build_inventory(ctx, demo_dinos(99), 100, filters={"rarity": {"Legendary", "Mythic", "Secret"}}, popover=True)
    ctx.notes.append("Filter offen: Legendär, Mythisch, Secret gewählt (roter Punkt = 3 aktive Filter).")


# ---------------------------------------------------------------------------- DinoDetail.luau
DD = {"size": (720, 470), "cardWidth": 220, "cardWidthCompact": 150, "buttonSize": (150, 44),
      "buttonSizeCompact": (124, 38), "pillHeight": 26, "chipHeight": 34}
STAT_COLORS = {"hp": C["health"], "attack": C["damage"], "defense": TH.hex_rgb("#7FB2FF"), "speed": TH.hex_rgb("#7CF2D0")}


def build_dino_detail(ctx):
    info = build_inventory(ctx, demo_dinos(99), 100)
    kit = info["kit"]
    compact = compact_of(ctx)
    dino = next(d for d in info["items"] if d["rarity"] == "Legendary")
    dino = dict(dino, inTeam=True, favorite=True, level=12)
    root = ctx.screen("dialogs")
    p = kit.panel({"root": root, "name": "DinoDetail", "title": dino["name"], "icon": "dino", "family": "collect",
                   "size": DD["size"]})
    body = p["body"]
    card_w = DD["cardWidthCompact"] if compact else DD["cardWidth"]
    dino_cell(kit, body, dino, card_w, off(0, 0))
    right = kit.scroll_list({"parent": body, "name": "Info", "position": off(card_w + SP["l"], 0),
                             "size": U(1, -(card_w + SP["l"]), 1, 0), "gap": SP["s"], "ha": "Left",
                             "pad": {"l": 2, "r": 10, "t": 2, "b": 6}})
    pills = kit.new("Frame", {"Name": "Pills", "Size": U(1, 0, 0, DD["pillHeight"]), "AutomaticSize": "Y",
                              "LayoutOrder": 1, "list": {"dir": "H", "gap": 6, "va": "Center", "wraps": True}}, right)

    def pill(text, color, order):
        f = kit.new("Frame", {"Name": "Pill", "Size": off(0, DD["pillHeight"]), "AutomaticSize": "X", "LayoutOrder": order,
                              "BackgroundColor3": color, "BackgroundTransparency": 0, "corner": T["corner"]["round"],
                              "stroke": {"color": C["outline"], "thickness": 2}, "pad": {"l": 10, "r": 10}}, pills)
        kit.text({"Name": "Text", "text": text, "size": TS["small"] + 1, "Size": U(0, 0, 1, 0), "AutomaticSize": "X"}, f)

    r = TH.rarity(dino["rarity"])
    pill(r["name"], TH.shade(r["color"], 0.8), 1)
    v = TH.variant(dino.get("variant"))
    if v:
        pill(f"{v['symbol']} {v['name']}", TH.shade(v["color"], 0.75), 2)
    extras = [(dino.get("fossilized"), "🦴 Fossil", "#9C7A4A"), (dino.get("isHybrid"), "🧬 Hybrid", "#2E8FD8"),
              (dino.get("inTeam"), "⚔️ Team", "#C8452F"), (dino.get("companion"), "🪙 Pet", "#2FA52F"),
              (dino.get("inPark"), "🌴 Park", "#2E9C6A"), (dino.get("inTrade"), "🤝 Handel", "#C98A12"),
              (dino.get("locked"), "🔒 Schutz", "#5A6075"), (dino.get("favorite"), "⭐ Favorit", "#C99A12")]
    for i, (on, text, col) in enumerate(extras, 1):
        if on:
            pill(text, TH.hex_rgb(col), 2 + i)
    lv = kit.new("Frame", {"Name": "Level", "Size": U(1, 0, 0, 32), "LayoutOrder": 2}, right)
    kit.text({"Name": "Lv", "text": f"Lv {dino['level']}", "font": "title", "size": TS["large"], "align": "Left",
              "Size": U(0, 84, 1, 0)}, lv)
    kit.progress({"parent": lv, "position": U(0, 88, 0.5, 0), "anchor": (0, 0.5), "size": U(1, -92, 0, S["progressHeight"]),
                  "color": "info", "value": 340, "max": 600, "text": "340/600 XP"})
    stats = kit.new("Frame", {"Name": "Stats", "Size": U(1, 0, 0, DD["chipHeight"]), "LayoutOrder": 3,
                              "list": {"dir": "H", "gap": 6, "va": "Center"}}, right)
    values = {"hp": dino["health"], "attack": dino["damage"], "defense": 140, "speed": 95}
    for i, stat in enumerate(("hp", "attack", "defense", "speed"), 1):
        chip = kit.new("Frame", {"Name": "Stat_" + stat, "Size": off(0, DD["chipHeight"]), "AutomaticSize": "X",
                                 "LayoutOrder": i, "BackgroundColor3": C["field"], "BackgroundTransparency": 0,
                                 "corner": T["corner"]["round"], "stroke": {"color": C["outline"], "thickness": 2},
                                 "pad": {"l": 6, "r": 10}, "list": {"dir": "H", "gap": 4, "va": "Center"}}, stats)
        kit.icon(stat, DD["chipHeight"] - 10, chip, {"LayoutOrder": 1})
        kit.text({"Name": "Value", "text": TH.abbreviate(values[stat]), "font": "number", "size": TS["body"] + 1,
                  "color": STAT_COLORS[stat], "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "LayoutOrder": 2}, chip)
    kit.text({"Name": "Special", "text": "✨ Urschrei: Der erste Angriff macht doppelten Schaden.",
              "size": TS["small"] + 1, "color": C["textDim"], "align": "Left", "Size": U(1, 0, 0, 0),
              "AutomaticSize": "Y", "TextWrapped": True, "LayoutOrder": 4}, right)
    size = DD["buttonSizeCompact"] if compact else DD["buttonSize"]
    btns = kit.new("Frame", {"Name": "Buttons", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 5,
                             "grid": {"cell": size, "gap": SP["s"]}}, right)
    specs = [("Team", "Aus Team", "team", "amber", True), ("Pet", "Pet", "coins", "confirm", True),
             ("Favorite", "Kein Fav", "star", "amber", True), ("Lock", "Schutz", "lock", "info", True),
             ("Fossil", "Fossil", "currency", "amber", False), ("Sell", "Verkaufen", "sell", "deny", True)]
    for i, (name, text, icon, color, allowed) in enumerate(specs, 1):
        kit.candy({"parent": btns, "name": name, "text": text, "icon": icon, "color": color if allowed else "inactive",
                   "size": size, "textSize": TS["small"] + 1 if compact else TS["body"], "layoutOrder": i})
    ctx.notes.append("Karte antippen öffnet die Detail-Tafel (Band dialogs). Fossil grau: erst ab Fossil-Level. "
                     "Werte und Spezial-Text sind Beispiele (im Spiel aus DinoInfo/Leveling).")


# ---------------------------------------------------------------------------- Mehrfach verkaufen
def build_verkaufen(ctx):
    info = build_inventory(ctx, demo_dinos(99), 100)
    kit = info["kit"]
    compact = compact_of(ctx)
    bulk = INV["bulkChipCompact"] if compact else INV["bulkChip"]
    rows_h = 2 * bulk[1] + 6
    keep_gap = 6 if compact else 8
    keep_h = 36 if compact else 40
    preview_h = 26 if compact else 30
    chosen = {"Common", "Uncommon"}
    if compact:
        lines = [{"text": "Sicher: Varianten, Hybride, Fossile, Team, Pets, Park, Favoriten, Gesperrte.",
                  "color": C["textDim"]}]
    else:
        lines = ["Wähle die Seltenheiten, die weg dürfen.",
                 {"text": "Sicher bleiben: Varianten, Hybride, Fossile, Team, Pets, Park, Favoriten, Gesperrte.",
                  "color": C["textDim"], "size": TS["small"] + 1}]

    def build(area, area_size):
        rows = kit.new("Frame", {"Name": "Rarities", "Size": U(1, 0, 0, rows_h),
                                 "grid": {"cell": bulk, "gap": 6, "ha": "Center"}}, area)
        for i, rid in enumerate(T["rarityOrder"], 1):
            kit.candy({"parent": rows, "text": TH.rarity(rid)["name"],
                       "color": kit.tab_colors(rid) if rid in chosen else OFF, "size": bulk,
                       "textSize": TS["small"] - 1 if compact else TS["small"], "layoutOrder": i})
        kit.candy({"parent": area, "name": "KeepBest", "text": "✔ Je Art den besten behalten", "color": "confirm",
                   "size": (300 if compact else 340, keep_h), "textSize": TS["small"] + 2, "anchor": (0.5, 0),
                   "position": U(0.5, 0, 0, rows_h + keep_gap)})
        kit.text({"Name": "Preview", "text": f"48 Dinos  →  🪙 +{TH.integer(1250)}", "font": "title",
                  "size": TS["body"] + 1 if compact else TS["large"] - 2, "color": C["coins"], "AnchorPoint": (0.5, 1),
                  "Position": U(0.5, 0, 1, 0), "Size": U(1, 0, 0, preview_h)}, area)

    opts = {"name": "BulkSell", "title": "VERKAUFEN", "icon": "sell", "family": "progress", "width": 600,
            "lines": lines, "height": rows_h + keep_gap + keep_h + (4 if compact else 8) + preview_h,
            "yes": {"text": "Verkaufen", "color": "deny", "icon": "sell"},
            "no": {"text": "Abbrechen", "color": "info"}, "build": build}
    if compact:
        opts["textSize"] = TS["small"]
    dialog(kit, ctx, opts)
    ctx.notes.append("Ersatz für keepLeveled: Seltenheiten wählen, 'Je Art den besten behalten' (Standard an). Vorschau "
                     "vom Server (PreviewSell 'uids'), Verkauf mit Inventory.Sell(uids). Zahlen = Beispiel.")


# ---------------------------------------------------------------------------- Team.luau
TEAM = {"teamSize": 3, "panelSize": (1000, 640), "leftWidth": 232, "statusHeight": 40, "statusHeightCompact": 18,
        "slotButton": 44, "slotButtonCompact": 30, "cardWidth": 150, "cardWidthCompact": 92, "tab": (176, 44),
        "tabCompact": (136, 38), "suggestWidth": 230, "bestWidth": 260, "moreWidth": 220, "sortWidth": 170,
        "infoPillWidth": 190, "infoPillHeight": 38}


def _team_panel(ctx, kit, tab):
    compact = compact_of(ctx)
    root = ctx.screen("menus")
    footer = [
        {"name": "Suggest", "text": "Vorschlag", "icon": "star", "color": "confirm",
         "size": (TEAM["suggestWidth"], S["buttonHeight"])},
        {"name": "EquipBest", "text": "Beste ausrüsten", "icon": "check", "color": "confirm",
         "size": (TEAM["bestWidth"], S["buttonHeight"]), "textSize": 19 if compact else None},
        {"name": "MorePets", "text": "Mehr Plätze", "icon": "slots", "color": "info",
         "size": (TEAM["moreWidth"], S["buttonHeight"])},
    ]
    p = kit.panel({"root": root, "name": "Team", "title": "Team", "icon": "team", "family": T["menuFamily"]["Inventory"],
                   "size": TEAM["panelSize"], "footer": footer})
    b = p["buttons"]
    b[0]["button"]["Visible"] = tab == "team"
    b[1]["button"]["Visible"] = tab == "companions"
    b[2]["button"]["Visible"] = tab == "companions"
    tabs = kit.tabs({"parent": p["header"], "items": [
        {"id": "team", "text": "Kampf-Team", "icon": "battle", "color": "progress"},
        {"id": "companions", "text": "Pets", "icon": "coins", "color": "economy"}],
        "size": TEAM["tabCompact"] if compact else TEAM["tab"], "anchor": (1, 0.5),
        "position": U(1, -(S["closeButton"] - S["closeOverhang"] + SP["m"]), 0.5, 4), "selected": tab})
    tabs["ZIndex"] = 7
    return p


def _team_toolbar(kit, parent, x):
    h = S["searchHeight"]
    bar = kit.new("Frame", {"Name": "Toolbar", "Position": off(x, 0), "Size": U(1, -x, 0, h)}, parent)
    kit.search({"parent": bar, "height": h, "size": U(1, -(TEAM["sortWidth"] + SP["s"]), 0, h),
                "placeholder": "Suchen ..."})
    kit.candy({"parent": bar, "name": "Sort", "text": "Seltenheit", "icon": "sort", "color": "info",
               "size": (TEAM["sortWidth"], h + LIP), "anchor": (1, 0), "position": U(1, 0, 0, -2),
               "textSize": TS["body"]})


def build_team(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    compact = compact_of(ctx)
    dinos = sort_rarity(demo_dinos(60))
    team = [dinos[0], dinos[2], dinos[5]]
    team_uids = {d["uid"] for d in team}
    p = _team_panel(ctx, kit, "team")
    body = p["body"]
    bw, bh = p["body_size"]
    frame = kit.new("Frame", {"Name": "TeamTab", "Size": sc(1, 1)}, body)
    status_h = TEAM["statusHeightCompact"] if compact else TEAM["statusHeight"]
    slot_btn = TEAM["slotButtonCompact"] if compact else TEAM["slotButton"]
    slot_gap = 6 if compact else SP["s"]
    n = TEAM["teamSize"]
    if compact:
        card_h = math.floor(bh - status_h - 4 - slot_btn - 6)
        card_w = math.floor(card_h / ASPECT)
        left_w = n * card_w + (n - 1) * slot_gap
    else:
        row_h = math.floor((bh - status_h - SP["s"] - (n - 1) * slot_gap) / n)
        card_h = row_h - 4
        card_w = math.floor(card_h / ASPECT)
        left_w = TEAM["leftWidth"]
    kit.text({"Name": "Status", "text": "✔ Team komplett! Platz 1 kämpft zuerst.",
              "size": TS["small"] if compact else TS["small"] + 2, "align": "Left", "Size": off(left_w, status_h),
              "TextWrapped": True, "TextColor3": C["check"], "color": C["check"]}, frame)
    for index in range(1, n + 1):
        if compact:
            x, y = (index - 1) * (card_w + slot_gap), status_h + 4
            fsize = off(card_w, card_h + 6 + slot_btn)
        else:
            x, y = 0, status_h + SP["s"] + (index - 1) * (card_h + 4 + slot_gap)
            fsize = off(left_w, card_h + 4)
        f = kit.new("Frame", {"Name": f"Slot{index}", "Position": off(x, y), "Size": fsize}, frame)
        card_x = 0 if compact else 14
        dino_cell(kit, f, team[index - 1], card_w, off(card_x, 0), flags=False, show_equipped=False)
        kit.text({"Name": "Number", "text": str(index), "font": "title", "size": TS["body"] + 1,
                  "AnchorPoint": (0.5, 0.5), "Position": off(card_x + 8, card_h - 8), "Size": off(30, 30),
                  "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "corner": T["corner"]["round"],
                  "stroke": {"color": C["outline"], "thickness": T["stroke"]["badge"] + 1},
                  "gradient": T["buttons"]["info"], "ZIndex": 20}, f)
        icons = (("⬅️", -1), ("X", 0), ("➡️", 1)) if compact else (("⬆️", -1), ("X", 0), ("⬇️", 1))
        for i, (ic, delta) in enumerate(icons, 1):
            if compact:
                bwid = math.floor((card_w - 2 * 4) / 3)
                bx, by, size = (i - 1) * (bwid + 4), card_h + 6, (bwid, slot_btn)
            else:
                total = 3 * slot_btn + 2 * 6
                bx = card_x + card_w + 10
                by = math.floor((card_h - total) / 2) + (i - 1) * (slot_btn + 6)
                size = (slot_btn, slot_btn)
            remove = delta == 0
            enabled = True if remove else (index > 1 if delta < 0 else index < n)
            kit.candy({"parent": f, "name": "Remove" if remove else "Move", "text": "X" if remove else "",
                       "icon": None if remove else ic, "color": "deny" if remove else "info", "size": size,
                       "position": off(bx, by), "textSize": math.floor(slot_btn * 0.5) if remove else None,
                       "enabled": enabled})
    grid_x = left_w + SP["m"]
    grid_top = 0
    if not compact:
        _team_toolbar(kit, frame, grid_x)
        grid_top = S["searchHeight"] + SP["s"]
    field = field_frame(kit, frame, off(grid_x, grid_top), U(1, -grid_x, 1, -grid_top))

    def make(parent, d, width, pos):
        dino_cell(kit, parent, d, width, pos, show_equipped=False,
                  state=lambda dd: {"selected": dd["uid"] in team_uids})

    g = dino_grid(kit, field, (bw - grid_x - 4, bh - grid_top - 4), dinos,
                  TEAM["cardWidthCompact"] if compact else TEAM["cardWidth"], make, position=off(2, 2),
                  size=U(1, -4, 1, -4), pad=SP["s"] + 2, empty_text="Keine Dinos gefunden.")
    ctx.notes.append(f"Platz-Karte {card_w}×{card_h}, Raster {g['cols']} Spalten. Im Team = grün mit Haken. "
                     "Tippen auf einen Platz wählt ihn (gelber Rand), dann Dino antippen.")


def build_pets(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    compact = compact_of(ctx)
    dinos = demo_dinos(60)
    dinos.sort(key=lambda d: (0 if d["companion"] else 1, -d["rarityOrder"], -d["level"], str(d["uid"])))
    p = _team_panel(ctx, kit, "companions")
    body = p["body"]
    bw, bh = p["body_size"]
    frame = kit.new("Frame", {"Name": "PetTab", "Size": sc(1, 1)}, body)
    pill_h = 32 if compact else TEAM["infoPillHeight"]
    pill_w = 150 if compact else TEAM["infoPillWidth"]

    def info_pill(icon, x, width, text, color=None):
        f = kit.new("Frame", {"Name": "Pill", "Position": off(x + pill_h * 0.4, 0), "Size": off(width, pill_h),
                              "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "corner": T["corner"]["round"],
                              "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                              "gradient": {"top": C["panelTop"], "bottom": C["field"]}}, frame)
        kit.icon(icon, math.floor(pill_h * 1.1), f, {"AnchorPoint": (0.5, 0.5), "Position": U(0, 0, 0.5, 0), "ZIndex": 3})
        kit.text({"Name": "Value", "text": text, "font": "number", "size": math.floor(pill_h * 0.52), "align": "Left",
                  "Position": off(pill_h * 0.7, 0), "Size": U(1, -pill_h * 0.8, 1, 0), "ZIndex": 3,
                  "color": color}, f)

    pets = sum(1 for d in dinos if d["companion"])
    info_pill("slots", 0, pill_w, f"{pets}/5 Pets")
    info_pill("coins", pill_w + pill_h * 0.4 + SP["l"], pill_w + 30, f"+{TH.abbreviate(1240)}/s", C["coins"])
    pet_top = pill_h + SP["s"]
    if not compact:
        x = 2 * pill_w + 30 + 2 * SP["l"] + pill_h
        _team_toolbar(kit, frame, x)
        pet_top = S["searchHeight"] + SP["s"]
    field = field_frame(kit, frame, off(0, pet_top), U(1, 0, 1, -pet_top))

    def make(parent, d, width, pos):
        dino_cell(kit, parent, d, width, pos, show_equipped=False, state=lambda dd: {"selected": dd["companion"]})

    g = dino_grid(kit, field, (bw - 4, bh - pet_top - 4), dinos,
                  TEAM["cardWidthCompact"] if compact else TEAM["cardWidth"], make, position=off(2, 2),
                  size=U(1, -4, 1, -4), pad=SP["s"] + 2, empty_text="Keine Dinos gefunden.")
    ctx.notes.append(f"Reiter Pets: ausgerüstete zuerst (grün mit Haken), Raster {g['cols']} Spalten. "
                     "Tippen rüstet aus oder legt ab. Münzen/s = Beispiel.")


# ---------------------------------------------------------------------------- Trade.luau
TR = {"panelSize": (1240, 660), "middleGap": 56, "middleGapCompact": 40, "sideHead": 56, "sideHeadCompact": 38,
      "fieldLabel": 30, "cardWidth": 124, "cardWidthCompact": 76, "swapSize": 58, "swapSizeCompact": 44,
      "statusPill": (170, 34), "statusPillCompact": (112, 26), "footerWidth": 240, "footerWidthCompact": 200,
      "lobbySplit": 0.55, "lobbyTitle": 30, "lobbyTitleCompact": 24, "rowHeight": 64, "rowHeightCompact": 50,
      "rowButton": (170, 44), "rowButtonCompact": (124, 36), "lobbyBottom": 52, "lobbyBottomCompact": 40,
      "toggleWidth": 250, "toggleWidthCompact": 180, "historyWidth": 170, "historyWidthCompact": 124,
      "confirmWidth": 940, "confirmContent": 400, "confirmCard": 150, "confirmCardCompact": 84}
PLAYERS = [("Kiara", "kiara_dino", 1), ("Maxi", "maxirex", 2), ("Lena", "lenasaurus", 3), ("Tim", "timtheraptor", 4),
           ("Noah", "noah_fossil", 5)]


def _avatar(kit, parent, seed, size, position, anchor=(0, 0)):
    a = kit.new("ImageLabel", {"Name": "Avatar", "Size": off(size, size), "Position": position, "AnchorPoint": anchor,
                               "BackgroundColor3": C["fieldStroke"], "BackgroundTransparency": 0,
                               "corner": T["corner"]["round"],
                               "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]}}, parent)
    a["_img"] = avatar_image(seed)
    return a


def _name_block(kit, parent, x, right_pad, display, user, big, compact):
    kit.text({"Name": "DisplayName", "text": display, "font": "title",
              "size": (18 if compact else 24) if big else (16 if compact else 20), "align": "Left",
              "Position": U(0, x, 0, 0), "Size": U(1, -(x + right_pad), 0.58, 0), "TextYAlignment": "Bottom"}, parent)
    kit.text({"Name": "UserName", "text": "@" + user, "size": 13 if compact else 15, "color": C["textDim"],
              "align": "Left", "Position": U(0, x, 0.58, 0), "Size": U(1, -(x + right_pad), 0.42, 0),
              "TextYAlignment": "Top"}, parent)


def _trade_panel(ctx, kit, in_session, accept=("Annehmen", "confirm"), info=""):
    compact = compact_of(ctx)
    fw = TR["footerWidthCompact"] if compact else TR["footerWidth"]
    footer = [{"name": "Accept", "text": accept[0], "icon": "check", "color": accept[1], "size": (fw, S["buttonHeight"])},
              {"name": "Decline", "text": "Ablehnen", "icon": "close", "color": "deny", "size": (fw, S["buttonHeight"])}]
    p = kit.panel({"root": ctx.screen("menus"), "name": "Trade", "title": "Handel", "icon": "trade",
                   "family": T["menuFamily"]["Trade"], "size": TR["panelSize"], "footer": footer, "info": info})
    for b in p["buttons"]:
        b["button"]["Visible"] = in_session
    return p


def build_handel_lobby(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    compact = compact_of(ctx)
    p = _trade_panel(ctx, kit, False)
    body = p["body"]
    footer_inside = S["buttonHeight"] * (1 - S["footerOverhang"]) + (SP["s"] if compact else SP["m"])
    lobby = kit.new("Frame", {"Name": "Lobby", "Size": U(1, 0, 1, footer_inside)}, body)
    title_h = TR["lobbyTitleCompact"] if compact else TR["lobbyTitle"]
    row_h = TR["rowHeightCompact"] if compact else TR["rowHeight"]
    row_btn = TR["rowButtonCompact"] if compact else TR["rowButton"]
    bottom_h = TR["lobbyBottomCompact"] if compact else TR["lobbyBottom"]
    gap_m = SP["m"]

    def col_title(parent, text):
        kit.text({"Name": "Title", "text": text, "font": "title", "size": 18 if compact else 22, "align": "Left",
                  "Position": off(4, 0), "Size": U(1, -4, 0, title_h)}, parent)

    left = kit.new("Frame", {"Name": "Players", "Size": U(TR["lobbySplit"], -gap_m / 2, 1, 0)}, lobby)
    col_title(left, "Spieler im Server")
    lf = field_frame(kit, left, off(0, title_h + 4), U(1, 0, 1, -(title_h + 4)))
    plist = kit.scroll_list({"parent": lf, "name": "List", "size": sc(1, 1), "gap": SP["s"],
                             "pad": {"l": 8, "r": 12, "t": 8, "b": 8}})
    right = kit.new("Frame", {"Name": "Requests", "AnchorPoint": (1, 0), "Position": sc(1, 0),
                              "Size": U(1 - TR["lobbySplit"], -gap_m / 2, 1, 0)}, lobby)
    col_title(right, "Anfragen")
    rf = field_frame(kit, right, off(0, title_h + 4), U(1, 0, 1, -(title_h + 4 + bottom_h + SP["s"])))
    rlist = kit.scroll_list({"parent": rf, "name": "List", "size": sc(1, 1), "gap": SP["s"],
                             "pad": {"l": 8, "r": 12, "t": 8, "b": 8}})
    kit.candy({"parent": right, "name": "RequestsToggle", "text": "✔ Anfragen an", "color": "confirm",
               "size": (TR["toggleWidthCompact"] if compact else TR["toggleWidth"], bottom_h), "anchor": (0, 1),
               "position": U(0, 0, 1, 0), "textSize": 16 if compact else 19})
    kit.candy({"parent": right, "name": "History", "text": "Verlauf", "icon": "timer", "color": "info",
               "size": (TR["historyWidthCompact"] if compact else TR["historyWidth"], bottom_h), "anchor": (1, 1),
               "position": U(1, 0, 1, 0), "textSize": 16 if compact else 19})

    def row(parent, order, seed, display, user, right_w):
        f = kit.new("Frame", {"Name": "Row", "Size": U(1, 0, 0, row_h), "LayoutOrder": order,
                              "BackgroundColor3": C["panelTop"], "BackgroundTransparency": 0,
                              "corner": T["corner"]["field"],
                              "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, parent)
        size = row_h - 12
        _avatar(kit, f, seed, size, U(0, 8, 0.5, 0), (0, 0.5))
        block = kit.new("Frame", {"Name": "Names", "Position": off(size + 18, 4), "Size": U(1, -(size + 18), 1, -8)}, f)
        _name_block(kit, block, 0, right_w + 12, display, user, False, compact)
        return f

    for i, (disp, user, seed) in enumerate(sorted(PLAYERS[1:], key=lambda e: e[0].lower()), 1):
        f = row(plist, i, seed, disp, user, row_btn[0])
        kit.candy({"parent": f, "name": "Request", "text": "Anfragen", "icon": "trade", "color": "confirm",
                   "size": row_btn, "anchor": (1, 0.5), "position": U(1, -10, 0.5, -2),
                   "textSize": 15 if compact else 18})
    small = row_btn[1]
    for i, (disp, user, seed) in enumerate((PLAYERS[1], PLAYERS[3]), 1):
        f = row(rlist, i, seed, disp, f"{user} · möchte handeln", 2 * small + 8)
        kit.candy({"parent": f, "name": "Accept", "icon": "check", "color": "confirm", "size": (small, small),
                   "anchor": (1, 0.5), "position": U(1, -(10 + small + 8), 0.5, -2)})
        kit.candy({"parent": f, "name": "Decline", "text": "X", "color": "deny", "size": (small, small),
                   "anchor": (1, 0.5), "position": U(1, -10, 0.5, -2), "textSize": math.floor(small * 0.5)})
    ctx.notes.append("Lobby: Spieler (Avatar, Anzeigename, @Name, Anfragen), eingehende Anfragen mit Haken / X. "
                     "Avatar = Platzhalter (im Spiel rbxthumb-Kopfbild). Fuss-Knöpfe nur im Handel.")


def _trade_sides(ctx, kit, body, body_size, you, partner):
    """Beide Hälften. you/partner: {display, user, seed, ready, offered:[dino], all:[dino], dim: fn}."""
    compact = compact_of(ctx)
    bw, bh = body_size
    head_h = TR["sideHeadCompact"] if compact else TR["sideHead"]
    gap = TR["middleGapCompact"] if compact else TR["middleGap"]
    pill = TR["statusPillCompact"] if compact else TR["statusPill"]
    card_w = TR["cardWidthCompact"] if compact else TR["cardWidth"]
    session = kit.new("Frame", {"Name": "Session", "Size": sc(1, 1)}, body)
    side_w = bw / 2 - gap / 2
    out = {}
    for is_you, side in ((True, you), (False, partner)):
        f = kit.new("Frame", {"Name": "You" if is_you else "Partner", "AnchorPoint": (0 if is_you else 1, 0),
                              "Position": sc(0 if is_you else 1, 0), "Size": U(0.5, -gap / 2, 1, 0)}, session)
        _avatar(kit, f, side["seed"], head_h - 4, off(0, 2))
        head = kit.new("Frame", {"Name": "Head", "Position": off(head_h + 6, 0), "Size": U(1, -(head_h + 6), 0, head_h)}, f)
        _name_block(kit, head, 0, pill[0] + 8, side["display"], side["user"], True, compact)
        count = len(side["offered"])
        ready = side.get("ready")
        st = kit.new("Frame", {"Name": "Status", "AnchorPoint": (1, 0.5), "Position": U(1, 0, 0, head_h / 2),
                               "Size": off(*pill), "BackgroundColor3": C["check"] if ready else C["panelTop"],
                               "BackgroundTransparency": 0, "corner": T["corner"]["round"],
                               "stroke": {"color": C["outline"], "thickness": T["stroke"]["badge"]}}, f)
        kit.text({"Name": "Text", "text": f"✔ Bereit · {count}/12" if ready else f"{count}/12", "font": "title",
                  "size": 14 if compact else 18, "Size": sc(1, 1)}, st)
        field = field_frame(kit, f, off(0, head_h + 4), U(1, 0, 1, -(head_h + 4)))
        grid_top = 2
        if not compact:
            kit.text({"Name": "Label", "text": "Inventar", "font": "title", "size": 20, "align": "Left",
                      "Position": off(12, 4), "Size": U(1, -24, 0, TR["fieldLabel"] - 4)}, field)
            grid_top = TR["fieldLabel"]
        offered = {d["uid"] for d in side["offered"]}
        rest = [d for d in side["all"] if d["uid"] not in offered]
        sort_rarity(rest)
        items = list(side["offered"]) + rest

        def make(parent, d, width, pos, offered=offered, dimf=side.get("dim")):
            def state(dd):
                if dimf:
                    reason = None if dd["uid"] in offered else dimf(dd)
                    return {"selected": dd["uid"] in offered, "dimmed": reason is not None, "dimIcon": reason}
                return {"selected": dd["uid"] in offered}
            dino_cell(kit, parent, d, width, pos, show_equipped=False, state=state)

        g = dino_grid(kit, field, (side_w - 4, bh - head_h - 4 - grid_top - 2), items, card_w, make,
                      position=off(2, grid_top), size=U(1, -4, 1, -(grid_top + 2)), pad=SP["s"],
                      empty_text="Keine Dinos.")
        out["you" if is_you else "partner"] = g
    swap = TR["swapSizeCompact"] if compact else TR["swapSize"]
    sw = kit.new("Frame", {"Name": "Swap", "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 0.5, head_h / 2),
                           "Size": off(swap, swap), "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
                           "ZIndex": 5, "corner": T["corner"]["round"],
                           "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                           "gradient": T["families"]["social"]}, session)
    kit.text({"Name": "Arrows", "text": "⇄", "font": "title", "size": math.floor(swap * 0.62), "Size": sc(1, 1),
              "ZIndex": 6}, sw)
    return out


def _trade_data():
    mine = sort_rarity(demo_dinos(40))
    theirs = sort_rarity(demo_dinos(64))[18:]
    for d in theirs:
        d["companion"] = False
        d["locked"] = False
    you = {"display": "Kiara", "user": "kiara_dino", "seed": 1, "ready": False,
           "offered": [mine[3], mine[7]], "all": mine,
           "dim": lambda d: "lock" if d.get("locked") else ("coins" if d.get("companion") else None)}
    partner = {"display": "Maxi", "user": "maxirex", "seed": 2, "ready": True, "offered": [theirs[0], theirs[4]],
               "all": theirs}
    return you, partner


def build_handel(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    p = _trade_panel(ctx, kit, True)
    you, partner = _trade_data()
    g = _trade_sides(ctx, kit, p["body"], p["body_size"], you, partner)
    ctx.notes.append(f"Handel (Editing): je Seite {g['you']['cols']} Spalten, angebotene Dinos vorne, grün mit Haken. "
                     "Links eigenes Inventar (Schloss/Pet abgedunkelt), rechts Partner (Trade.GetPartnerDinos). "
                     "Partner ist bereit; 'Annehmen' = SetReady.")


def build_handel_pruefen(ctx):
    kit = Kit(ctx)
    ctx.modal = True
    compact = compact_of(ctx)
    you, partner = _trade_data()
    you["ready"] = True
    p = _trade_panel(ctx, kit, True, accept=("Prüfen", "confirm"), info="Bestätigen: noch 8 s")
    p["info"]["TextColor3"] = C["accent"]
    _trade_sides(ctx, kit, p["body"], p["body_size"], you, partner)
    big = TR["confirmCardCompact"] if compact else TR["confirmCard"]
    gap = TR["middleGapCompact"] if compact else TR["middleGap"]
    swap = TR["swapSizeCompact"] if compact else TR["swapSize"]

    def build(area, area_size):
        aw, ah = area_size
        top_h = 22 if compact else 30
        kit.text({"Name": "Countdown", "text": "Bestätigen: noch 8 s", "font": "title", "size": 18 if compact else 24,
                  "color": C["accent"], "Size": U(1, 0, 0, top_h)}, area)
        kit.text({"Name": "Warning", "text": "Danach kann nichts mehr geändert werden.", "size": 13 if compact else 16,
                  "color": C["textDim"], "Position": off(0, top_h), "Size": U(1, 0, 0, top_h - 6)}, area)
        top = 2 * top_h
        half = gap / 2
        for is_give, entries in ((True, you["offered"]), (False, partner["offered"])):
            colors = T["buttons"]["deny"] if is_give else T["buttons"]["confirm"]
            col = kit.new("Frame", {"Name": "Give" if is_give else "Get", "AnchorPoint": (0 if is_give else 1, 0),
                                    "Position": U(0 if is_give else 1, 0, 0, top), "Size": U(0.5, -half, 1, -top),
                                    "BackgroundColor3": C["field"], "BackgroundTransparency": 0.15,
                                    "corner": T["corner"]["field"],
                                    "stroke": {"color": colors["bottom"], "thickness": 3}}, area)
            label_h = 22 if compact else 30
            kit.text({"Name": "Label", "text": "Du gibst" if is_give else "Du bekommst", "font": "title",
                      "size": 16 if compact else 20, "color": colors["top"], "align": "Left", "Position": off(12, 2),
                      "Size": U(1, -24, 0, label_h - 2)}, col)

            def make(parent, d, width, pos):
                dino_cell(kit, parent, d, width, pos, show_equipped=False, flags=False)

            dino_grid(kit, col, (aw / 2 - half - 4, ah - top - label_h - 2), entries, big, make,
                      position=off(2, label_h), size=U(1, -4, 1, -(label_h + 2)), pad=SP["s"], empty_text="Nichts")
        mid = kit.new("Frame", {"Name": "Swap", "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 0.5, top / 2),
                                "Size": off(swap, swap), "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
                                "ZIndex": 5, "corner": T["corner"]["round"],
                                "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                                "gradient": T["families"]["social"]}, area)
        kit.text({"Name": "Arrows", "text": "⇄", "font": "title", "size": math.floor(swap * 0.62), "Size": sc(1, 1),
                  "ZIndex": 6}, mid)

    dialog(kit, ctx, {"name": "TradeConfirm", "title": "HANDEL PRÜFEN", "icon": "trade", "family": "social",
                      "width": TR["confirmWidth"], "height": TR["confirmContent"],
                      "yes": {"text": "Bestätigen", "color": "confirm", "icon": "check", "width": 240},
                      "no": {"text": "Zurück", "color": "info", "icon": False, "width": 200}, "build": build})
    ctx.notes.append("Beide bereit: Server sperrt (Locked, Countdown), danach Confirming. Prüf-Fenster zeigt beide "
                     "Seiten gross; 'Bestätigen' erst nach der Sperrzeit (Confirm mit revision), 'Zurück' = SetReady(false).")


SCREENS = {
    "inventar": {"title": "Inventar (99 Dinos)", "build": build_inventar, "ref": "04_Inventar.png"},
    "inventar_300": {"title": "Inventar (300 Dinos)", "build": build_inventar_300, "ref": "04_Inventar.png"},
    "inventar_filter": {"title": "Inventar mit Filter", "build": build_inventar_filter},
    "dino_detail": {"title": "Dino-Details", "build": build_dino_detail},
    "verkaufen": {"title": "Mehrfach verkaufen", "build": build_verkaufen},
    "team": {"title": "Team (Kampf-Team)", "build": build_team},
    "pets": {"title": "Team (Pets)", "build": build_pets},
    "handel_lobby": {"title": "Handel (Lobby)", "build": build_handel_lobby},
    "handel": {"title": "Handel", "build": build_handel, "ref": "05_Handel.png"},
    "handel_pruefen": {"title": "Handel prüfen", "build": build_handel_pruefen},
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
    names, devices, out, ss = [], ["pc", "phone"], os.path.join(TH.ROOT, "build", "uiview_inventar"), 2
    it = iter(argv)
    for a in it:
        if a == "--list":
            for n, s in SCREENS.items():
                print(f"{n:18s} {s['title']}")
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
