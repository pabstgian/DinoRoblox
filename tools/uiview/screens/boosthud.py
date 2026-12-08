"""Boost-HUD (src/client/Controllers/MenuController/BoostHud.luau): eigenes ScreenGui "ActiveBoosts" (DisplayOrder 14),
rechte Spalte unter der Spielzeit-Belohnung. Je Boost eine Pille (Kit.statPill): Icon-Kreis in der Boost-Farbe mit
kleiner Faktor-Marke ("×2") und grosser Restzeit.

Kein eigener Bildschirm (kein NAME): screens/hud.py ruft build_hud(ctx) auf, der Shop nutzt make_pill.
"""
from gui import U, off

TITLE = "Boost-HUD"
DEVICES = ("pc",)
HUD = True
NOTES = ["Boost-HUD: Countdown als Standbild."]

# Wie SETTINGS in BoostHud.luau
SETTINGS = {
    "position": U(1, -12, 0.45, 0),
    "anchor": (1, 0),
    "width": 200,
    "widthCompact": 172,
    "rowHeight": 42,
    "rowHeightCompact": 38,
    "gap": 8,
    "displayOrder": 14,
}

# Wie BoostInfo.look (Icon-Name, Theme.colors-Schlüssel)
LOOKS = {
    "luckBoost": ("luck", "luck"),
    "potion": ("potion", "purple"),
    "maxLuck": ("star", "accent"),
    "server": ("boost", "info"),
}

# Beispiel: 2 aktive Boosts (id, Restzeit, Faktor-Marke)
EXAMPLE = [("luckBoost", "4:32", "×2"), ("potion", "12:05", "×2")]


def make_pill(kit, th, parent, boost_id, time_text, mult_text, width, height, layoutOrder=0, name="Boost"):
    """BoostHud.makePill + entry.set(boost): statPill mit Faktor-Marke unten am Icon-Kreis."""
    icon, color_key = LOOKS.get(boost_id, ("boost", "info"))
    pill = kit.statPill(parent=parent, name=name, icon=icon, text=time_text, color=th.colors[color_key],
                        width=width, height=height, layoutOrder=layoutOrder)
    circle = pill.find("IconCircle")
    if mult_text and circle is not None:
        kit.new("TextLabel", {
            "Name": "Mult", "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 1, -3), "Size": off(0, 17),
            "AutomaticSize": "X", "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0,
            "Text": mult_text, "TextSize": th.textSize.tiny + 1, "Font": th.font.title, "TextColor3": th.colors.text,
            "TextXAlignment": "Center", "ZIndex": 5, "corner": th.corner.round,
            "stroke": {"color": th.colors.outline, "thickness": 1.5}, "pad": {"l": 4, "r": 4},
        }, circle)
    return pill


def build_hud(ctx, boosts=None, capped=False, more=0):
    """BoostHud.new im sichtbaren Zustand: Spalte rechts, Pillen untereinander (rechtsbündig), Fusszeile."""
    kit, th = ctx.kit, ctx.th
    compact = kit.isCompact()
    g = ctx.screen_gui("ActiveBoosts", SETTINGS["displayOrder"])
    root = ctx.scaled_root(g)
    width = SETTINGS["widthCompact"] if compact else SETTINGS["width"]
    row_h = SETTINGS["rowHeightCompact"] if compact else SETTINGS["rowHeight"]
    panel = kit.new("Frame", {
        "Name": "Panel", "AnchorPoint": SETTINGS["anchor"], "Position": SETTINGS["position"], "Size": off(width, 0),
        "AutomaticSize": "Y", "list": {"dir": "V", "gap": SETTINGS["gap"], "ha": "Right"},
    }, root)
    for i, (bid, t, m) in enumerate(boosts or EXAMPLE):
        make_pill(kit, th, panel, bid, t, m, width - 4, row_h, layoutOrder=i + 1, name=f"Boost{i + 1}")
    if capped or more:
        footer = kit.new("Frame", {"Name": "Footer", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 6,
                                   "list": {"dir": "H", "gap": 6, "ha": "Right", "va": "Center"}}, panel)
        if more:
            kit.new("TextLabel", {"Name": "More", "Size": off(0, 22), "AutomaticSize": "X",
                                  "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0.1, "Text": f"+{more}",
                                  "TextSize": th.textSize.small, "Font": th.font.title, "LayoutOrder": 1,
                                  "corner": th.corner.round, "stroke": {"color": th.colors.outline, "thickness": 1.5},
                                  "pad": {"l": 8, "r": 8}}, footer)
        if capped:
            kit.new("TextLabel", {"Name": "Capped", "Size": off(0, 22), "AutomaticSize": "X",
                                  "BackgroundColor3": th.colors.warning, "BackgroundTransparency": 0,
                                  "Text": "⚠ Deckel erreicht", "TextSize": th.textSize.small, "Font": th.font.title,
                                  "TextColor3": th.colors.textDark, "LayoutOrder": 2, "corner": th.corner.round,
                                  "stroke": {"color": th.colors.outline, "thickness": 1.5}, "pad": {"l": 8, "r": 8},
                                  "textStroke": False}, footer)
    return panel
