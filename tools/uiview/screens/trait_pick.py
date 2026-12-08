"""Trait-Wahl nach einem Rebirth (src/client/Controllers/MenuController/TraitPick.luau, Welle D 08.12.2026).

Eigenes ScreenGui "TraitPick" (DisplayOrder Traits.ui.displayOrder = 16, IgnoreGuiInset false) mit Kit-Massstab
(Root + UIScale). Abdunkelung über alles, in der Mitte: Titel "Wähle deinen Trait", Untertitel, 3 grosse Karten in der
Farbe ihrer Seltenheit (Band oben mit Seltenheit, Icon, Name, Wirkung, "Hast du: …"), Knopf "Wählen" je Karte und
"Später" darunter. Kompakt (Handy): Kartenbreite aus dem Platz (höchstens 270), Höhe 236.
Beispiel: Gewöhnlich "Flieger", Episch "Goldgräber" (schon 1× gewählt), Legendär "Kombo-Meister".
"""
from gui import U, off, sc, Inst

NAME = "trait_pick"
TITLE = "Trait-Wahl nach dem Rebirth"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Trait-Wahl: Karten aus Config/Traits.luau (Texte wie Traits.describe); Einflug-Animation fertig (Scale 1)."]

# Wie SETTINGS in TraitPick.luau
SETTINGS = {
    "cardWidth": 300, "cardHeight": 340, "cardWidthCompact": 270, "cardHeightCompact": 236, "cardGap": 18,
    "cardGapCompact": 10, "buttonHeight": 48, "buttonHeightCompact": 40, "laterWidth": 200, "dimTransparency": 0.3,
}
DISPLAY_ORDER = 16

# Config/Traits.texts
TEXTS = {
    "pickTitle": "Wähle deinen Trait",
    "pickSubtitle": "Er bleibt für immer, auch nach jedem weiteren Rebirth.",
    "pickButton": "Wählen",
    "laterButton": "Später",
}

# Beispiel-Angebot (state.traitOffer, Felder wie RebirthService traitCard)
CARDS = [
    {"index": 1, "id": "Flyer", "tier": "Common", "tierName": "Gewöhnlich", "icon": "speed", "name": "Flieger",
     "text": "+10 % Tempo für Flieger", "ownedText": None},
    {"index": 2, "id": "LuckGold", "tier": "Epic", "tierName": "Episch", "icon": "luck", "name": "Goldgräber",
     "text": "+8 % Chance auf Gold (relativ)", "ownedText": "Hast du: +8 %"},
    {"index": 3, "id": "ComboWindow", "tier": "Legendary", "tierName": "Legendär", "icon": "perfect",
     "name": "Kombo-Meister", "text": "Kombo-Fenster +0,2 s", "ownedText": None},
]


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def build_card(ctx, parent, card, order, width, height, compact):
    kit, th = ctx.kit, ctx.th
    C = th.colors
    tier_color = th.rarityColor(card["tier"])
    frame = kit.new("Frame", {
        "Name": f"Card{order}", "Size": off(width, height), "LayoutOrder": order,
        "BackgroundColor3": lerp(C.panelDark, tier_color, 0.22), "BackgroundTransparency": 0, "corner": th.corner.l,
        "stroke": {"color": tier_color, "thickness": 5 if card["tier"] in ("Legendary", "Epic") else 4},
        "gradient": th.gradients["panel"],
    }, parent)
    band_h = 26 if compact else 32
    band = kit.new("Frame", {"Name": "Tier", "Size": U(1, 0, 0, band_h), "BackgroundColor3": tier_color,
                             "BackgroundTransparency": 0, "corner": th.corner.l}, frame)
    kit.new("TextLabel", {"Name": "TierName", "Size": sc(1, 1), "Text": card["tierName"], "Font": th.font.title,
                          "TextSize": th.textSize.body if compact else th.textSize.large, "TextColor3": C.text,
                          "TextXAlignment": "Center", "textStroke": {"color": C.outline, "thickness": 2}}, band)
    button_h = SETTINGS["buttonHeightCompact"] if compact else SETTINGS["buttonHeight"]
    top = 28 if compact else 36
    body = kit.new("Frame", {"Name": "Body", "Position": off(0, top), "Size": U(1, 0, 1, -(top + button_h + 14)),
                             "pad": {"l": 10, "r": 10, "t": 2, "b": 2},
                             "list": {"dir": "V", "gap": 2 if compact else 6, "ha": "Center", "va": "Center"}}, frame)
    icon = 40 if compact else 64
    kit.new("TextLabel", {"Name": "Icon", "Size": off(icon, icon), "LayoutOrder": 1, "Text": th.emoji(card["icon"]),
                          "TextSize": 30 if compact else 48, "Font": th.font.title, "TextXAlignment": "Center"}, body)
    kit.label(parent=body, name="Name", text=card["name"], textSize=th.textSize.body + 1 if compact else th.textSize.header,
              title=True, color=C.text, align="Center", outline={"color": C.outline}, layoutOrder=2)
    kit.label(parent=body, name="Effect", text=card["text"],
              textSize=th.textSize.small + 1 if compact else th.textSize.body + 1, bold=True, color=C.text,
              align="Center", layoutOrder=3)
    if card.get("ownedText"):
        kit.label(parent=body, name="Owned", text=card["ownedText"], textSize=th.textSize.small, bold=True,
                  color=C.textDim, align="Center", layoutOrder=4)
    kit.button(parent=frame, name="Choose", text=TEXTS["pickButton"], style="primary", width=width - 24, height=button_h,
               anchor=(0.5, 1), position=U(0.5, 0, 1, -10),
               textSize=th.textSize.large if compact else th.textSize.header)
    return frame


def build(ctx):
    kit, th = ctx.kit, ctx.th
    C = th.colors
    compact = kit.isCompact()
    g = ctx.screen_gui("TraitPick", DISPLAY_ORDER)
    root = ctx.scaled_root(g)
    kit.new("TextButton", {"Name": "Dim", "Size": sc(1, 1), "BackgroundColor3": C.overlay,
                           "BackgroundTransparency": SETTINGS["dimTransparency"], "Text": ""}, root)
    vw, _vh = kit.viewport()
    n = len(CARDS)
    gap = SETTINGS["cardGapCompact"] if compact else SETTINGS["cardGap"]
    width, height = SETTINGS["cardWidth"], SETTINGS["cardHeight"]
    if compact:
        width = min(SETTINGS["cardWidthCompact"], int((vw - 24 - gap * (n - 1)) // n))
        height = SETTINGS["cardHeightCompact"]
    column = kit.new("Frame", {"Name": "Column", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                               "Size": off(max(width * n + gap * (n - 1), 320), 0), "AutomaticSize": "Y",
                               "list": {"dir": "V", "gap": 6 if compact else 12, "ha": "Center"}}, root)
    kit.label(parent=column, name="Title", text=f"{th.emoji('star')} {TEXTS['pickTitle']}",
              textSize=th.textSize.header if compact else th.textSize.title + 4, title=True, color=C.accent,
              align="Center", outline={"color": C.outline}, layoutOrder=1)
    kit.label(parent=column, name="Subtitle", text=TEXTS["pickSubtitle"],
              textSize=th.textSize.small + 1 if compact else th.textSize.body + 1, bold=True, color=C.text,
              align="Center", outline={"color": C.outline}, layoutOrder=2)
    row = kit.new("Frame", {"Name": "Cards", "Size": U(1, 0, 0, height), "LayoutOrder": 3,
                            "list": {"dir": "H", "gap": gap, "ha": "Center", "va": "Center"}}, column)
    for i, card in enumerate(CARDS):
        build_card(ctx, row, card, i + 1, width, height, compact)
    kit.button(parent=column, name="Later", text=TEXTS["laterButton"], style="secondary", width=SETTINGS["laterWidth"],
               height=SETTINGS["buttonHeightCompact"] if compact else SETTINGS["buttonHeight"], layoutOrder=4,
               textSize=th.textSize.large)
