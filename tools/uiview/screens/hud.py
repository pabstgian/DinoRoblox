"""Lobby-HUD (src/client/Controllers/MenuController/Hud.luau) im DinoMenus-Gui (Kit-Ebene "hud"), dazu rechts das
Boost-HUD (screens/boosthud.py) und der Spielzeit-Knopf (screens/playtime.py, falls vorhanden).

Aufbau wie Hud.luau (UI-Stil-Runde 08.12.2026, Runde 2):
  oben Mitte   Pillen (Kit.statPill): Fossilien (+), Münzen, Glück, Rebirth, Plätze, Trank
  links Mitte  Menü-Knöpfe (Kit.iconButton), 2 Spalten
  unten Mitte  "Rebirth bereit!" (leuchtet) über den grossen Knöpfen Ziehen / Kampf
Wird von jedem Lobby-Bild aufgerufen (HUD = True), darum nur das HUD, keine Fenster.
"""
from gui import U, off, sc, Inst

NAME = "hud"
TITLE = "Lobby-HUD"
DEVICES = ("pc", "phone")
HUD = False
NOTES = ["HUD: Pulsieren und Glanz von \"Rebirth bereit!\" als Standbild (Rand hell, Glanz bei fester Drehung). "
         "Münzen: Marke \"+X/s\" = Pets; die schwebende Zahl \"+N\" bei Gutschriften (coinsDelta) ist nicht im Bild."]

# Wie SETTINGS in Hud.luau
SETTINGS = {
    "topY": 6,
    "bottomMargin": 10,
    "pillHeight": 40,
    "pillHeightCompact": 32,
    "pillGap": 14,
    "pillWidths": {"currency": 170, "coins": 150, "luck": 140, "rebirth": 170, "slots": 140, "potion": 130},
    "pillWidthsCompact": {"currency": 150, "coins": 120, "luck": 112, "rebirth": 140, "slots": 112, "potion": 104},
    "sideButton": 64,
    "sideButtonCompact": 54,
    "sideColumns": 2,
    "sideGap": 14,
    "sideLeft": 12,
    "mainWidth": 180,
    "mainWidthCompact": 150,
    "mainHeight": 64,
    "mainHeightCompact": 54,
    "mainGap": 14,
    "readyWidth": 260,
    "readyWidthCompact": 220,
    "readyHeight": 52,
    "readyHeightCompact": 44,
    "readyStrokeMid": 4,  # Standbild mitten im Pulsieren (readyStrokeThin 3 .. readyStrokeThick 5)
}

# Wie SIDE_BUTTONS / MAIN_BUTTONS in Hud.luau
SIDE_BUTTONS = [
    ("Inventory", "Inventar", "inventory", "info"),
    ("Team", "Team", "team", "danger"),
    ("Shop", "Shop", "shop", "accent"),
    ("Lab", "Labor", "lab", "success"),
    ("Lexicon", "Lexikon", "lexicon", "purple"),
    ("Rebirth", "Rebirth", "rebirth", "rebirth"),
    ("Settings", "Optionen", "settings", "secondary"),
    ("Menu", "Mehr", "menu", "secondary"),
]
MAIN_BUTTONS = [("Draw", "Ziehen", "draw", "primary"), ("Battle", "Kampf", "battle", "info")]

# Beispielwerte (Format wie im Spiel: Config/Luck.formatInteger mit Apostroph)
EXAMPLE = {
    "currency": "12'345",
    "coins": "2'480",
    "petRate": "+12/s",  # Münzen der Pets pro Sekunde (Attribut PetCoinsPerSecond); None = ausgeblendet
    "petPaused": False,  # earning == false (AFK) -> graue Marke
    "luck": "×3,5",
    "rebirth": "2 · ×1,56",
    "slots": "42/60",
    "potion": "12:05",
    "badges": {"Menu": "!"},  # z. B. Handelsanfrage -> Punkt am Knopf "Mehr"
    "ready": True,
}


def build_lobby_hud(ctx, values=None):
    kit, th = ctx.kit, ctx.th
    v = dict(EXAMPLE)
    v.update(values or {})
    compact = kit.isCompact()
    layer = kit.getLayer("hud")

    # ---- oben: Pillen
    ph = SETTINGS["pillHeightCompact"] if compact else SETTINGS["pillHeight"]
    widths = SETTINGS["pillWidthsCompact"] if compact else SETTINGS["pillWidths"]
    top = kit.new("Frame", {"Name": "TopBar", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, SETTINGS["topY"]),
                            "Size": off(0, ph + 4), "AutomaticSize": "X",
                            "list": {"dir": "H", "gap": SETTINGS["pillGap"], "va": "Center", "ha": "Center"},
                            "pad": {"l": 6}}, layer)
    pills = [
        ("Currency", "currency", "currency", th.colors.currency, True),
        ("Coins", "coins", "coins", th.colors.accent, False),
        ("Luck", "luck", "luck", th.colors.luck, False),
        ("Rebirth", "rebirth", "rebirth", th.colors.rebirth, False),
        ("Slots", "slots", "slots", th.colors.info, False),
        ("Potion", "potion", "potion", th.colors.purple, False),
    ]
    for i, (name, icon, key, color, plus) in enumerate(pills):
        if not v.get(key):
            continue
        pill = kit.statPill(parent=top, name=name, icon=icon, text=v[key], color=color, width=widths[key], height=ph,
                            plus=plus, layoutOrder=i + 1)
        if name == "Coins" and v.get("petRate"):
            # Marke "+X/s" oben rechts an der Münzen-Pille (Hud.luau rateBadge); Pille hat rechts 14 px Innenabstand
            paused = v.get("petPaused")
            kit.new("TextLabel", {"Name": "PetRate", "AnchorPoint": (1, 0.5), "Position": U(1, 10, 0, 0),
                                  "Size": off(0, 18 if compact else 20), "AutomaticSize": "X",
                                  "BackgroundColor3": th.colors.disabled if paused else th.colors.success,
                                  "BackgroundTransparency": 0, "Text": v["petRate"],
                                  "TextColor3": th.colors.disabledText if paused else th.colors.text,
                                  "TextSize": th.textSize.small - 1 if compact else th.textSize.small,
                                  "Font": th.font.title, "ZIndex": 4, "corner": th.corner.round,
                                  "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.thin},
                                  "pad": {"l": 6, "r": 6}, "textStroke": {"thickness": 1.5}}, pill)

    # ---- links: Menü-Knöpfe, 2 Spalten, mittig vertikal
    size = SETTINGS["sideButtonCompact"] if compact else SETTINGS["sideButton"]
    cols = SETTINGS["sideColumns"]
    rows = (len(SIDE_BUTTONS) + cols - 1) // cols
    gap = SETTINGS["sideGap"]
    side = kit.new("Frame", {"Name": "SideBar", "AnchorPoint": (0, 0.5), "Position": U(0, SETTINGS["sideLeft"], 0.5, 0),
                             "Size": off(cols * size + (cols - 1) * gap, rows * size + (rows - 1) * gap), "ZIndex": 2,
                             "grid": {"cell": (size, size), "gap": gap}}, layer)
    for i, (bid, text, icon, color) in enumerate(SIDE_BUTTONS):
        kit.iconButton(parent=side, name="Side_" + bid, icon=icon, text=text, color=th.colors[color], size=size,
                       layoutOrder=i + 1, zIndex=2, badge=v["badges"].get(bid))

    # ---- unten Mitte: "Rebirth bereit!" über Ziehen / Kampf
    area = kit.new("Frame", {"Name": "BottomArea", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -SETTINGS["bottomMargin"]),
                             "Size": off(0, 0), "AutomaticSize": "XY", "ZIndex": 2,
                             "list": {"dir": "V", "gap": 12, "ha": "Center", "va": "Bottom"}}, layer)
    if v.get("ready"):
        rw = SETTINGS["readyWidthCompact"] if compact else SETTINGS["readyWidth"]
        rh = SETTINGS["readyHeightCompact"] if compact else SETTINGS["readyHeight"]
        ready = kit.new("TextButton", {
            "Name": "RebirthReady", "Size": off(rw, rh), "LayoutOrder": 1, "BackgroundColor3": th.colors.rebirth,
            "BackgroundTransparency": 0, "Text": f"{th.emoji('rebirth')} Rebirth bereit!", "Font": th.font.title,
            "TextSize": th.textSize.large if compact else th.textSize.header, "TextColor3": th.colors.text,
            "TextXAlignment": "Center", "ZIndex": 2, "corner": th.corner.round,
            "stroke": {"color": th.colors.text, "thickness": SETTINGS["readyStrokeMid"]},
            "gradient": th.gradients["button"],
        }, area)
        stroke = next((c for c in ready.children if c.cls == "UIStroke" and c.get("ApplyStrokeMode") == "Border"), None)
        if stroke is not None:
            # Kit.shine(readyStroke, rebirth hell)
            kit.shine(stroke, tuple(int(a + (b - a) * 0.35) for a, b in zip(th.colors.rebirth, th.colors.text)))
    mh = SETTINGS["mainHeightCompact"] if compact else SETTINGS["mainHeight"]
    mw = SETTINGS["mainWidthCompact"] if compact else SETTINGS["mainWidth"]
    bar = kit.new("Frame", {"Name": "BottomBar", "Size": off(0, mh), "AutomaticSize": "X", "LayoutOrder": 2, "ZIndex": 2,
                            "list": {"dir": "H", "gap": SETTINGS["mainGap"], "va": "Center", "ha": "Center"}}, area)
    for i, (bid, text, icon, style) in enumerate(MAIN_BUTTONS):
        kit.button(parent=bar, name="Bar_" + bid, text=text, icon=icon, style=style, width=mw, height=mh,
                   textSize=th.textSize.large if compact else th.textSize.header, layoutOrder=i + 1, zIndex=2)
    return layer


def window_open(ctx):
    """Ein Menü-Fenster ist offen: Boost-HUD (BoostHud.luau, hideWhenWindowOpen) und Spielzeit-Leiste
    (PlaytimeController, ui.hideWhenWindowOpen) blenden sich aus. Für Fenster-Bildschirme mit HUD = True."""
    ctx.guis[:] = [g for g in ctx.guis if g.get("Name") not in ("ActiveBoosts", "PlaytimeRewards")]


def build(ctx):
    build_lobby_hud(ctx)
    # rechts: Boost-HUD (ab 0.45 der Höhe) und Spielzeit-Knopf (bis 0.42)
    from screens import boosthud
    boosthud.build_hud(ctx)
    try:
        from screens import playtime
        playtime.build_button(ctx)
    except Exception:
        pass
