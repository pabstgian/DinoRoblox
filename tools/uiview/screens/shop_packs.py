"""Shop, Reiter "Packs" (src/client/Controllers/MenuController/Windows/Shop.luau, Welle C 08.12.2026).

Aufbau wie renderPacks/packTile in Shop.luau: Fenster 1000x640, Münzen- und Fossilien-Pille in der Titelleiste,
Reiter (Packs gewählt), Hinweis-Zeile mit dem Glück, Gruppe "Packs gegen Münzen" (Stufe 1-7) als Kachel-Raster.
Pack-Werte aus Config/Economy.packs + Config/Packs (screens/packdata.py, wie Draw.GetPacks).
"""
from gui import U, off, sc, Inst

from screens import hud, packdata
from screens.shop import SETTINGS as SHOP_SETTINGS, TABS

# Eier statt Packs 09.12.2026: VERALTET. Den Pack-Reiter gibt es nicht mehr (Shop-Reiter "Eier", MenuController/EggShop.luau),
# Config/Packs hat die Pack-Texte nicht mehr (packdata.groups bricht ab). Ohne NAME nicht mehr in der Bildschirm-Liste;
# ein Nachbau des Eier-Reiters fehlt noch (offen).
OLD_NAME = "shop_packs"
TITLE = "Shop – Packs (Münzen)"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Packs aus Config/Economy + Config/Packs (wie Draw.GetPacks). Beispiel: 180'000 Münzen, 1'500 Fossilien, "
         "Glück 34,5; Stufe 7 als gesperrt gezeigt (nur mit Packs.requireStageUnlocked = true). Liste oben (ohne Scrollen)."]

# Wie SETTINGS in Shop.luau (Welle C)
SETTINGS = dict(SHOP_SETTINGS)
SETTINGS.update({
    "packTileHeight": 252,
    "packTileHeightCompact": 222,
    "packIcon": 56,
    "packIconCompact": 44,
    "packButtonHeightCompact": 40,
    "stageChipHeight": 36,
    "tierColors": {1: (236, 222, 190), 2: (150, 156, 170), 3: (205, 127, 50), 4: (200, 210, 225), 5: (90, 210, 240),
                   6: (240, 90, 40), 7: (170, 90, 240)},
    "worldColors": {"Trias": (214, 120, 60), "Jura": (70, 170, 95), "Kreide": (80, 130, 220), "Eiszeit": (140, 210, 240)},
    "missingColor": (255, 140, 140),
})

# Beispiel-Spieler
COINS = 180000
FOSSILS = 1500
LUCK = 34.5
OPEN_STAGES = ["Trias_1", "Trias_2", "Trias_3", "Jura_1", "Jura_2"]
STAGE = "Jura_2"
LOCKED = ("CoinPack7",)


def currency_emoji(th, currency):
    return th.emoji("coins") if currency == "Coins" else th.emoji("currency")


def pack_color(th, pack):
    if pack["currency"] == "Coins":
        return SETTINGS["tierColors"].get(pack.get("tier") or 0, th.colors.pink)
    return th.colors.purple


def pack_tile(kit, th, parent, pack, order, compact, stage_name):
    color = pack_color(th, pack)
    icon_size = SETTINGS["packIconCompact"] if compact else SETTINGS["packIcon"]
    tile = kit.new("Frame", {"Name": "Pack_" + pack["id"], "LayoutOrder": order,
                             "BackgroundColor3": th.colors.panelDark if pack["locked"] else th.colors.panel,
                             "BackgroundTransparency": 0, "corner": th.corner.m,
                             "stroke": {"color": th.colors.outline if pack["locked"] else th.colors.stroke,
                                        "thickness": th.strokeWidth.thin},
                             "gradient": th.gradients["panel"]}, parent)
    tag = kit.new("TextLabel", {"Name": "Tier", "Position": off(6, 6), "Size": off(60 if compact else 72, 22),
                                "BackgroundColor3": color, "BackgroundTransparency": 0, "Text": pack.get("tierName") or "Spezial",
                                "Font": th.font.title, "TextScaled": True, "TextXAlignment": "Center", "ZIndex": 3,
                                "corner": th.corner.round, "stroke": {"color": th.colors.outline, "thickness": 2},
                                "gradient": th.gradients["button"], "pad": {"l": 6, "r": 6, "t": 2, "b": 2},
                                "textStroke": {"color": th.colors.outline}}, tile)
    Inst("UITextSizeConstraint", {"MaxTextSize": th.textSize.small, "MinTextSize": 9}, tag)
    circle = kit.new("Frame", {"Name": "IconCircle", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, 8),
                               "Size": off(icon_size, icon_size), "BackgroundColor3": color, "BackgroundTransparency": 0,
                               "corner": th.corner.round, "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.button},
                               "gradient": th.gradients["button"]}, tile)
    kit.icon(parent=circle, name="pack", size=sc(0.66, 0.66), position=sc(0.5, 0.5), anchor=(0.5, 0.5), zIndex=2)
    y = 8 + icon_size + 4
    name_size = th.textSize.body if compact else th.textSize.body + 2
    name = kit.new("TextLabel", {"Name": "Name", "Position": off(8, y), "Size": U(1, -16, 0, 22), "Text": pack["name"],
                                 "Font": th.font.title, "TextSize": name_size, "TextScaled": True, "TextXAlignment": "Center",
                                 "TextTruncate": "AtEnd"}, tile)
    Inst("UITextSizeConstraint", {"MaxTextSize": name_size, "MinTextSize": 12}, name)
    y += 22
    info = kit.new("TextLabel", {"Name": "Info", "Position": off(8, y), "Size": U(1, -16, 0, 20),
                                 "Text": f"{pack['cardCount']} Karten · {th.emoji('luck')} {pack['luckMultiplierText']}",
                                 "Font": th.font.bold, "TextSize": th.textSize.body, "TextScaled": True,
                                 "TextColor3": th.colors.text, "TextXAlignment": "Center",
                                 "textStroke": {"color": th.colors.outline}}, tile)
    Inst("UITextSizeConstraint", {"MaxTextSize": th.textSize.body, "MinTextSize": 11}, info)
    y += 20
    cap_text = f"✨ Höchstwerte {pack['capMultiplierText']}" if pack["capMultiplier"] > 1 else ""
    kit.new("TextLabel", {"Name": "Cap", "Position": off(8, y), "Size": U(1, -16, 0, 16), "Text": cap_text,
                          "Font": th.font.bold, "TextSize": th.textSize.small, "TextColor3": th.colors.warning,
                          "TextXAlignment": "Center", "TextTruncate": "AtEnd"}, tile)
    y += 17
    pool = f"Etappe: {stage_name}" if pack["portalChoice"] else pack["poolText"]
    kit.new("TextLabel", {"Name": "Pool", "Position": off(8, y), "Size": U(1, -16, 0, 34), "Text": pool,
                          "TextColor3": th.colors.textDim, "TextSize": th.textSize.small, "TextWrapped": True,
                          "TextXAlignment": "Center", "TextYAlignment": "Top", "TextTruncate": "AtEnd"}, tile)
    button_h = SETTINGS["packButtonHeightCompact"] if compact else SETTINGS["tileButtonHeight"]
    balance = COINS if pack["currency"] == "Coins" else FOSSILS
    emoji = currency_emoji(th, pack["currency"])
    locked = pack["locked"]
    affordable = not locked and balance >= pack["price"]
    if locked:
        miss_text = f"Erst ab {packdata.stage_name(pack['maxStage'])}" if pack["maxStage"] else (pack["lockedText"] or "Noch gesperrt.")
        miss_color = th.colors.warning
    elif not affordable:
        miss_text, miss_color = f"Dir fehlen {emoji} {packdata.format_large(pack['price'] - balance)}", SETTINGS["missingColor"]
    else:
        miss_text, miss_color = "", th.colors.text
    miss = kit.new("TextLabel", {"Name": "Missing", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -(8 + button_h + 2)),
                                 "Size": U(1, -12, 0, 16), "Text": miss_text, "Font": th.font.bold, "TextSize": th.textSize.small,
                                 "TextScaled": True, "TextColor3": miss_color, "TextXAlignment": "Center"}, tile)
    Inst("UITextSizeConstraint", {"MaxTextSize": th.textSize.small, "MinTextSize": 9}, miss)
    text = f"{th.emoji('lock')} Gesperrt" if locked else f"{emoji} {pack['priceShort']}"
    kit.button(parent=tile, name="Buy", text=text, style="success" if affordable else "secondary", enabled=affordable,
               size=U(1, -16, 0, button_h), position=U(0.5, 0, 1, -8), anchor=(0.5, 1), textSize=th.textSize.body + 1)
    kit.button(parent=tile, name="Odds", text="%", style="info", size=off(40, 40), position=U(1, -6, 0, 6), anchor=(1, 0),
               round=True, textSize=th.textSize.large, zIndex=3)
    return tile


def group_title(kit, th, lst, text, currency, order):
    return kit.label(parent=lst, name="GroupTitle", text=f"{currency_emoji(th, currency)} {text}", title=True,
                     textSize=th.textSize.large, wrap=False, layoutOrder=order)


def stage_chooser(kit, th, lst, order, compact):
    row = kit.new("Frame", {"Name": "StageChoice", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": order,
                            "list": {"dir": "H", "gap": 6, "va": "Center", "wrap": True}, "pad": {"l": 4, "r": 4, "t": 2, "b": 2}},
                  lst)
    kit.label(parent=row, text=packdata.load()["worldTexts"].get("stageChoice", "Etappe wählen"), bold=True,
              textSize=th.textSize.small + 1, color=th.colors.textDim, wrap=False,
              size=off(104 if compact else 120, SETTINGS["stageChipHeight"]))
    for i, sid in enumerate(OPEN_STAGES):
        world = sid.split("_")[0]
        kit.chip(parent=row, text=packdata.stage_name(sid), color=SETTINGS["worldColors"].get(world), selected=sid == STAGE,
                 height=SETTINGS["stageChipHeight"], layoutOrder=i + 1)
    return row


def build_window(ctx):
    kit, th = ctx.kit, ctx.th
    compact = kit.isCompact()
    hud.window_open(ctx)
    win = kit.window(title="Shop", icon="shop", width=SETTINGS["windowWidth"], height=SETTINGS["windowHeight"], name="Shop")
    content = win["content"]
    pill_w = 124 if compact else 150
    kit.statPill(parent=win["headerRight"], name="Coins", icon="coins", color=th.colors.currency,
                 text=packdata.format_large(COINS), width=pill_w, height=36, layoutOrder=1)
    kit.statPill(parent=win["headerRight"], name="Balance", icon="currency", color=th.colors.currency,
                 text=packdata.format_integer(FOSSILS), width=pill_w, height=36, layoutOrder=2)
    kit.tabs(parent=content, items=TABS, selected="packs")
    tab_h = th.sizes.tabHeight
    lst = kit.scrollList(parent=content, position=off(0, tab_h + 8), size=U(1, 0, 1, -(tab_h + 8)), gap=10,
                         pad={"r": 8, "t": 2, "b": 6})
    return kit, th, compact, lst


def render_groups(ctx, lst, compact, start=None, hint=True):
    """renderPacks: Hinweis, je Gruppe Titel, (Etappen-Wahl), Kachel-Raster.
    start = Pack-ID, ab der die Liste beginnt (Bild "gescrollt": alles davor, auch der Gruppen-Titel, fällt weg)."""
    kit, th = ctx.kit, ctx.th
    packs = packdata.get_packs(COINS, FOSSILS, LOCKED)
    if hint:
        kit.label(parent=lst, text=f"{th.emoji('luck')} Dein Glück: {packdata.format_luck(LUCK)}   ·   "
                                   "Packs kosten Münzen oder Fossilien, kein Robux.",
                  textSize=th.textSize.small + 1, bold=True, color=th.colors.textDim, layoutOrder=0)
    order = 1
    skipping = start is not None
    for group in packdata.groups():
        members = [p for p in packs if p["kind"] == group["id"]]
        if skipping:
            ids = [p["id"] for p in members]
            if start not in ids:
                continue
            members = members[ids.index(start):]
        if not members:
            continue
        if not skipping:
            group_title(kit, th, lst, group["title"], group["currency"], order)
        order += 1
        skipping = False
        if any(p["portalChoice"] for p in members):
            stage_chooser(kit, th, lst, order, compact)
            order += 1
        cell = ((SETTINGS["tileWidthCompact"], SETTINGS["packTileHeightCompact"]) if compact
                else (SETTINGS["tileWidth"], SETTINGS["packTileHeight"]))
        grid = kit.new("Frame", {"Name": "Packs_" + group["id"], "Size": U(1, 0, 0, 0), "AutomaticSize": "Y",
                                 "LayoutOrder": order, "grid": {"cell": cell, "gap": SETTINGS["tileGap"], "ha": "Center"},
                                 "pad": {"l": 3, "r": 3, "t": 3, "b": 3}}, lst)
        order += 1
        for i, pack in enumerate(members):
            pack_tile(kit, th, grid, pack, i + 1, compact, packdata.stage_name(STAGE))


def build(ctx):
    kit, th, compact, lst = build_window(ctx)
    render_groups(ctx, lst, compact)
