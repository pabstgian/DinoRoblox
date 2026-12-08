"""Shop, Reiter "Tränke & Boosts" (src/client/Controllers/MenuController/Windows/Shop.luau, UI-Stil-Runde 08.12.2026).

Aufbau wie Shop.luau: Fenster 1000x640 mit Kontostand-Pille in der Titelleiste, Reiter mit Icons, Liste mit
Kopf-Kasten (Glück, aktive Boosts, Trank-Vorrat, Trinken, Rebirth-Skips) und Kachel-Raster der Angebote
(Config/Monetization, tab = "boosts", sortiert nach order).
"""
import re

from gui import U, off, sc, Inst

from screens import boosthud, hud

NAME = "shop"
TITLE = "Shop – Tränke & Boosts"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Shop: Angebote und Preise aus Config/Monetization (tab \"boosts\"), Vorrat/Boosts als Beispielwerte. "
         "Liste scrollt (Bild = oberste Position); Beschreibungen auf 2 Zeilen gekürzt, voller Text im Tooltip."]

# Wie SETTINGS in Shop.luau
SETTINGS = {
    "windowWidth": 1000,
    "windowHeight": 640,
    "tileWidth": 220,
    "tileHeight": 200,
    "tileWidthCompact": 184,
    "tileHeightCompact": 188,
    "tileGap": 10,
    "tileIcon": 64,
    "tileIconCompact": 52,
    "tileButtonHeight": 44,
}

TABS = [
    {"id": "passes", "text": "Gamepässe", "icon": "pass"},
    {"id": "boosts", "text": "Tränke & Boosts", "icon": "potion"},
    {"id": "currency", "text": "Fossilien", "icon": "currency"},
    {"id": "server", "text": "Server", "icon": "boost"},
    {"id": "packs", "text": "Packs", "icon": "pack"},
]

# offerLook: Icon-Name -> Theme.colors-Schlüssel (ICON_COLORS)
ICON_COLORS = {"luck": "luck", "potion": "purple", "star": "accent", "boost": "info", "currency": "currency",
               "rebirth": "rebirth", "slots": "info", "draw": "pink", "timer": "warning", "pass": "accent", "pack": "pink"}

# Config/Monetization, tab = "boosts" (order 10, 11, 12, 13, 20, 40)
OFFERS = [
    ("potion", "Glückstrank ×2 (30 Min.)", "Doppeltes Glück für 30 Minuten.", 49),
    ("potion", "Glückstrank ×2 (15 Min.)", "Doppeltes Glück für 15 Minuten.", 25),
    ("potion", "Glückstrank ×5 (15 Min.)", "Fünffaches Glück für 15 Minuten.", 99),
    ("potion", "Glückstrank ×10 (15 Min.)", "Zehnfaches Glück für 15 Minuten.", 249),
    ("star", "Max-Glück (10 Min.)", "10 Minuten lang zählt dein Glück aus Siegen als voll (Deckel deiner Stufe), dazu ×2.", 399),
    ("rebirth", "Rebirth ohne Fossilien", "Dein nächster Rebirth kostet keine Fossilien. Die Bedingungen bleiben (Eiszeit offen, Glück-Deckel).", 299),
]


def tile_shell(kit, th, parent, name, order, icon_name, color_key, compact):
    """tileShell: Fläche mit Rand, Icon-Kreis oben, Name, Info-Zeile."""
    tile = kit.new("Frame", {"Name": name, "LayoutOrder": order, "BackgroundColor3": th.colors.panel,
                             "BackgroundTransparency": 0, "corner": th.corner.m,
                             "stroke": {"color": th.colors.stroke, "thickness": th.strokeWidth.thin},
                             "gradient": th.gradients["panel"]}, parent)
    icon_size = SETTINGS["tileIconCompact"] if compact else SETTINGS["tileIcon"]
    circle = kit.new("Frame", {"Name": "IconCircle", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, 10),
                               "Size": off(icon_size, icon_size), "BackgroundColor3": th.colors[color_key],
                               "BackgroundTransparency": 0, "corner": th.corner.round,
                               "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.button},
                               "gradient": th.gradients["button"]}, tile)
    kw = {"name": icon_name} if icon_name.isascii() and icon_name.isalpha() else {"emoji": icon_name}
    kit.icon(parent=circle, size=sc(0.68, 0.68), position=sc(0.5, 0.5), anchor=(0.5, 0.5), zIndex=2, **kw)
    name_y = 10 + icon_size + 6
    name_size = th.textSize.body if compact else th.textSize.body + 2
    name_label = kit.new("TextLabel", {"Name": "Name", "Position": off(8, name_y), "Size": U(1, -16, 0, 22), "Text": " ",
                                       "Font": th.font.title, "TextSize": name_size, "TextScaled": True,
                                       "TextXAlignment": "Center", "TextTruncate": "AtEnd"}, tile)
    Inst("UITextSizeConstraint", {"MaxTextSize": name_size, "MinTextSize": 12}, name_label)
    info = kit.new("TextLabel", {"Name": "Info", "Position": off(8, name_y + 24), "Size": U(1, -16, 0, 36), "Text": "",
                                 "TextColor3": th.colors.textDim, "TextSize": th.textSize.small, "TextWrapped": True,
                                 "TextXAlignment": "Center", "TextYAlignment": "Top", "TextTruncate": "AtEnd"}, tile)
    return tile, name_label, info


def short_description(th, text, compact):
    """shortDescription aus Shop.luau: auf etwa 2 Zeilen kürzen (Wortgrenze, "…"), voller Text im Tooltip."""
    char_width = th.textSize.small * 0.6
    width = (SETTINGS["tileWidthCompact"] if compact else SETTINGS["tileWidth"]) - 16
    max_chars = max(12, int(width // char_width) * 2 - 4)
    if len(text) <= max_chars:
        return text
    cut = text[:max_chars]
    m = re.match(r"^(.*)\s", cut, re.S)
    trimmed = m.group(1) if m else cut
    if re.search(r"[.!]$", trimmed):
        return trimmed
    return re.sub(r"[\s,;:(\-]+$", "", trimmed) + "…"


def tile_button(kit, th, tile, text, style="primary", enabled=True):
    return kit.button(parent=tile, name="Buy", text=text, style=style, size=U(1, -16, 0, SETTINGS["tileButtonHeight"]),
                      position=U(0.5, 0, 1, -8), anchor=(0.5, 1), enabled=enabled, textSize=th.textSize.body + 1)


def build(ctx):
    kit, th = ctx.kit, ctx.th
    compact = kit.isCompact()
    hud.window_open(ctx)
    win = kit.window(title="Shop", icon="shop", width=SETTINGS["windowWidth"], height=SETTINGS["windowHeight"], name="Shop")
    content = win["content"]
    kit.statPill(parent=win["headerRight"], name="Balance", icon="currency", color=th.colors.currency, text="12'345",
                 width=120 if compact else 150, height=36)
    kit.tabs(parent=content, items=TABS, selected="boosts")
    tab_h = th.sizes.tabHeight
    lst = kit.scrollList(parent=content, position=off(0, tab_h + 8), size=U(1, 0, 1, -(tab_h + 8)), gap=10,
                         pad={"r": 8, "t": 2, "b": 6})

    # Kopf-Kasten "Tränke & Boosts" (renderLuckHeader)
    box = kit.new("Frame", {"Name": "LuckInfo", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 0,
                            "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0, "corner": th.corner.m,
                            "stroke": {"color": th.colors.stroke}, "pad": 10, "list": {"dir": "V", "gap": 8}}, lst)

    def pill_row(name, order):
        return kit.new("Frame", {"Name": name, "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": order,
                                 "list": {"dir": "H", "gap": 14, "va": "Center", "wrap": True},
                                 "pad": {"l": 6, "t": 2, "b": 2}}, box)

    top = pill_row("Top", 1)
    kit.statPill(parent=top, name="Luck", icon="luck", color=th.colors.luck, text="×3,5", width=150 if compact else 180,
                 height=48, layoutOrder=1)
    for i, (bid, t, m) in enumerate(boosthud.EXAMPLE):
        boosthud.make_pill(kit, th, top, bid, t, m, 124 if compact else 140, 40, layoutOrder=11 + i, name=f"Boost{i + 1}")
    potion = pill_row("Potion", 3)
    kit.statPill(parent=potion, name="PotionStock", icon="potion", color=th.colors.purple, text="3", width=110, height=44,
                 layoutOrder=1)
    kit.new("TextLabel", {"Name": "PotionInfo", "Size": off(96 if compact else 130, 44), "Text": "×2 · 15 Min",
                          "TextColor3": th.colors.textDim, "TextSize": th.textSize.small + 1, "Font": th.font.bold,
                          "TextWrapped": True, "LayoutOrder": 2}, potion)
    kit.button(parent=potion, text="Trinken", icon="potion", style="success", width=140 if compact else 160, height=44,
               layoutOrder=3)
    kit.statPill(parent=potion, name="RebirthSkips", icon="rebirth", color=th.colors.rebirth, text="1", width=100,
                 height=44, layoutOrder=4)

    # Kachel-Raster (tileGrid + offerTile)
    cell = (SETTINGS["tileWidthCompact"], SETTINGS["tileHeightCompact"]) if compact else (SETTINGS["tileWidth"], SETTINGS["tileHeight"])
    grid = kit.new("Frame", {"Name": "Tiles", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 2,
                             "grid": {"cell": cell, "gap": SETTINGS["tileGap"], "ha": "Center"},
                             "pad": {"l": 3, "r": 3, "t": 3, "b": 3}}, lst)
    for i, (icon, name, desc, price) in enumerate(OFFERS):
        tile, name_label, info = tile_shell(kit, th, grid, f"Offer_{i}", i + 1, icon, ICON_COLORS.get(icon, "info"), compact)
        name_label["Text"] = name
        info["Text"] = short_description(th, desc, compact)
        tile_button(kit, th, tile, f"R$ {price}")
