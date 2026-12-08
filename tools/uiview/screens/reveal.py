"""Zieh-Enthüllung Legendär (DrawUIController/Reveal.luau, RarityShow.luau, CardView.luau, Fx.luau; UI-Stil-Runde 08.12.2026).

Endzustand der Legendär-Show: T-Rex-Karte gross in der Mitte, Schriftzug "LEGENDÄR!", Strahlen (Show + Aura), Schein,
Konfetti mit Funkeln (Kit.confetti), Glanz am Kartenrand (Kit.shine), Leiste unten mit Glück-Pille, "Weiter" und
"Nochmal ziehen". ScreenGui "DrawReveal" (DisplayOrder 22, IgnoreGuiInset true, ohne Kit-Massstab). Darunter das
Portal-Fenster (die Show startet aus ihm) und das Lobby-HUD (beide bleiben sichtbar, abgedunkelt).
"""
from gui import U, off, sc, Inst

from screens.portal import (WHITE, build_window, corner, darken, draw_colors, gradient, hide_playtime, label, lighten,
                            outline, round_corner, stroke, text_size, button)

NAME = "reveal"
TITLE = "Zieh-Enthüllung Legendär"
DEVICES = ("pc",)
HUD = True
NOTES = ["Endzustand der Show (Pop-in, Wackeln, Brüll-Zoom fertig); Goldregen-Partikel (Fx.loopEmit) weggelassen,",
         "Konfetti mitten im Fall, Glanz als Standbild. Strahlen ohne Drehung. Lobby-HUD und Portal-Fenster liegen darunter."]

CARD_ASPECT = 0.68          # Settings.cardAspect
BASE_DIM = 0.35             # RarityShow.BASE_DIM; nach der Legendär-Show BASE_DIM - 0.1
STAT_ICONS = {"hp": "❤️", "attack": "⚔️", "defense": "🛡️", "speed": "⚡"}


def rays(parent, color, count, alpha, size, z=1):
    """Fx.rays: quadratischer Halter (Höhe bestimmt), Balken 0.07 breit mit Transparenz-Verlauf, gleich verteilt."""
    holder = Inst("Frame", {"Name": "Rays", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(size, size),
                            "BackgroundTransparency": 1, "ZIndex": z}, parent)
    Inst("UIAspectRatioConstraint", {"AspectRatio": 1, "DominantAxis": "Height"}, holder)
    for i in range(count):
        bar = Inst("Frame", {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(0.07, 1), "BackgroundColor3": color,
                             "BackgroundTransparency": 1 - alpha, "Rotation": 12 + i * 180 / count, "ZIndex": z}, holder)
        gradient(bar, [(0, WHITE), (1, WHITE)], 90, [(0, 1), (0.3, 0.3), (0.5, 1), (0.7, 0.3), (1, 1)])
    return holder


def glow(parent, color, scale):
    """Fx.glow: 4 runde Flächen übereinander (innen dichter)."""
    holder = Inst("Frame", {"Name": "Glow", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(scale, scale),
                            "BackgroundTransparency": 1}, parent)
    for layer in range(1, 5):
        f = 1 - (layer - 1) * 0.17
        fr = Inst("Frame", {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(f, f), "BackgroundColor3": color,
                            "BackgroundTransparency": 0.88 - layer * 0.04}, holder)
        corner(fr, 40)
    return holder


def small(C, parent, max_size, outline_px=None, scale=1.3, **props):
    """CardView.smallLabel: TextScaled, Grenze max_size; Rand wächst mit der Kartenbreite (resizeStrokes, max ×1.3)."""
    base = {"TextScaled": True}
    base.update(props)
    lab = label(C, parent, **base)
    text_size(lab, max_size, 6)
    if outline_px:
        outline(lab, outline_px * scale)
    return lab


def card_front(ctx, C, parent, card, rim_px=7, shine=True):
    """rim_px/shine (Welle C 08.12.2026, reveal_pack): kleine Raster-Karten haben einen dünneren Rand
    (Kartenbreite × 0.018, 2..7) und ohne Glanz die Seltenheitsfarbe."""
    th = ctx.th
    kit = ctx.kit
    color = th.rarityColor(card["rarity"])
    frame = Inst("Frame", {"Name": "Card", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(1, 1),
                           "BackgroundColor3": C.panelDark, "ZIndex": 2}, parent)
    corner(frame, 18)
    # Rahmen: Dicke = Kartenbreite × 0.018 (2..7), Grundfarbe weiss, Kit.shine färbt ihn golden mit hellem Streifen
    rim = stroke(frame, WHITE if shine else color, rim_px)
    if shine:
        kit.shine(rim, color)
    front = Inst("Frame", {"Name": "Front", "Size": sc(1, 1), "BackgroundColor3": lerp_dark(C.panelDark, color, 0.45),
                           "ZIndex": 4}, frame)
    corner(front, 18)
    gradient(front, [(0, WHITE), (1, (150, 150, 165))], 90)
    small(C, front, 40, 2, Name="DinoName", Position=sc(0.05, 0.015), Size=sc(0.9, 0.085), Text=card["name"],
          Font="FredokaOne", TextXAlignment="Center")
    vp = kit.dinoViewport(parent=front, dinoId=card["dinoId"], position=sc(0.04, 0.11), size=sc(0.92, 0.54))
    vp["BackgroundColor3"] = darken(color, 0.62)
    vp["BackgroundTransparency"] = 0
    corner(vp, 12)
    new = small(C, front, 22, None, Name="New", AnchorPoint=(1, 0), Position=sc(0.94, 0.12), Size=sc(0.24, 0.065), Rotation=6,
                Text="NEU!", TextStrokeColor3=C.outline, TextStrokeTransparency=0.1, Font="FredokaOne",
                BackgroundColor3=C.bad, BackgroundTransparency=0, TextXAlignment="Center", ZIndex=3)
    corner(new, 8)
    stroke(new, C.outline, 2)
    size_badge = small(C, front, 18, None, Name="SizeLabel", AnchorPoint=(0.5, 1), Position=sc(0.5, 0.64), Size=sc(0.5, 0.055),
                       Text=card["size"], TextColor3=lighten(color, 0.35), TextStrokeColor3=C.outline, TextStrokeTransparency=0.1,
                       Font="FredokaOne", BackgroundColor3=C.outline, BackgroundTransparency=0.35, TextXAlignment="Center", ZIndex=3)
    round_corner(size_badge)
    grid = Inst("Frame", {"Name": "Stats", "Position": sc(0.04, 0.665), "Size": sc(0.92, 0.155), "BackgroundTransparency": 1}, front)
    Inst("UIGridLayout", {"CellSize": U(0.235, 0, 1, 0), "CellPadding": U(0.02, 0, 0, 0), "HorizontalAlignment": "Center",
                          "SortOrder": "LayoutOrder"}, grid)
    for i, stat in enumerate(("hp", "attack", "defense", "speed")):
        cell = Inst("Frame", {"Name": "Stat_" + stat, "LayoutOrder": i, "BackgroundColor3": C.panelDark,
                              "BackgroundTransparency": 0.15}, grid)
        corner(cell, 8)
        stroke(cell, C.outline, 1.5, 0.2)
        small(C, cell, 22, None, Name="Icon", Position=sc(0.05, 0.05), Size=sc(0.9, 0.38), Text=STAT_ICONS[stat],
              Font="FredokaOne", TextXAlignment="Center")
        small(C, cell, 30, 1.5, Name="Value", Position=sc(0.04, 0.42), Size=sc(0.92, 0.54), Text=card["stats"][stat],
              TextColor3=th.statColor(stat), Font="FredokaOne", TextXAlignment="Center")
    small(C, front, 20, 1.5, Name="Special", Position=sc(0.05, 0.828), Size=sc(0.9, 0.05), Text="✨ " + card["special"],
          TextColor3=lighten(color, 0.45), TextXAlignment="Center")
    band = Inst("Frame", {"Name": "RarityBand", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.935), "Size": sc(0.92, 0.095),
                          "BackgroundColor3": color, "ZIndex": 3}, front)
    corner(band, 12)
    stroke(band, C.outline, 2.5)
    gradient(band, th.gradients["button"], 90)
    small(C, band, 44, 2.5, Name="Rarity", Position=sc(0.04, 0.06), Size=sc(0.92, 0.88), Text=th.rarityName(card["rarity"]).upper(),
          Font="FredokaOne", TextXAlignment="Center")
    return frame


def lerp_dark(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def build(ctx):
    th, kit = ctx.th, ctx.kit
    C = draw_colors(th)
    hide_playtime(ctx)
    build_window(ctx, "Jura")
    card = {"name": "T-Rex", "dinoId": "TyrannosaurusRex", "rarity": "Legendary", "size": "RIESIG",
            "special": "Urzeit-Brüllen", "stats": {"hp": "820", "attack": "145", "defense": "60", "speed": "38"}}
    gold = th.rarityColor("Legendary")

    g = ctx.screen_gui("DrawReveal", 22, ignore_inset=True)
    root = Inst("Frame", {"Name": "Root", "Size": sc(1, 1), "BackgroundTransparency": 1}, g)
    Inst("Frame", {"Name": "Dim", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(1.2, 1.2),
                   "BackgroundColor3": C.outline, "BackgroundTransparency": BASE_DIM - 0.1, "ZIndex": 1}, root)
    fx_back = Inst("Frame", {"Name": "FxBack", "Size": sc(1, 1), "BackgroundTransparency": 1, "ZIndex": 3}, root)
    rays(fx_back, gold, 10, 0.45, 1.4)          # Show-Strahlen (nach dem Brüllen auf 1.4 geschrumpft)

    spot = Inst("Frame", {"Name": "Spotlight", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(1, 0.64),
                          "BackgroundTransparency": 1, "ZIndex": 6}, root)
    Inst("UIAspectRatioConstraint", {"AspectRatio": CARD_ASPECT, "DominantAxis": "Height"}, spot)
    holder = Inst("Frame", {"Name": "Holder", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(1, 1),
                            "BackgroundTransparency": 1}, spot)
    back = Inst("Frame", {"Name": "Back", "Size": sc(1, 1), "BackgroundTransparency": 1, "ZIndex": 1}, holder)
    glow(back, gold, 1.3)                       # RarityShow.aura Legendär: Schein + 9 Strahlen (2× Kartenhöhe)
    rays(back, gold, 9, 0.35, 2)
    front = Inst("Frame", {"Name": "Front", "Size": sc(1, 1), "BackgroundTransparency": 1, "ZIndex": 3}, holder)
    card_front(ctx, C, front, card)

    Inst("Frame", {"Name": "FxFront", "Size": sc(1, 1), "BackgroundTransparency": 1, "ZIndex": 7}, root)
    titles = Inst("Frame", {"Name": "Titles", "Size": sc(1, 1), "BackgroundTransparency": 1, "ZIndex": 8}, root)
    big = label(C, titles, Name="BigText", AnchorPoint=(0.5, 0.5), Position=sc(0.5, 0.09), Size=sc(0.9, 0.13), Text="LEGENDÄR!",
                TextScaled=True, TextColor3=WHITE, TextXAlignment="Center", Font="FredokaOne", Rotation=-3, ZIndex=20)
    text_size(big, 110, 20)
    outline(big, 5, darken(gold, 0.82))
    gradient(big, [(0, lighten(gold, 0.7)), (0.45, lighten(gold, 0.25)), (1, gold)], 90)
    kit.confetti(parent=titles, count=50, stars=10, colors=[gold, lighten(gold, 0.5), WHITE, darken(gold, 0.2)], progress=0.5)

    # Leiste unten (UIScale clamp(min(W / 900, H / 520), 0.6, 1.2))
    bar = Inst("Frame", {"Name": "Bar", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -16), "Size": U(0.96, 0, 0, 64),
                         "BackgroundTransparency": 1, "ZIndex": 10}, root)
    Inst("UISizeConstraint", {"MaxSize": (960, 64)}, bar)
    Inst("UIListLayout", {"FillDirection": "Horizontal", "Padding": (0, 12), "HorizontalAlignment": "Center",
                          "VerticalAlignment": "Center", "SortOrder": "LayoutOrder"}, bar)
    Inst("UIScale", {"Scale": max(0.6, min(min(ctx.W / 900, ctx.H / 520), 1.2))}, bar)
    info = label(C, bar, Name="Info", LayoutOrder=1, Size=off(0, 44), AutomaticSize="X", Text="🍀 34,5", TextSize=20,
                 TextWrapped=False, TextXAlignment="Center", Font="FredokaOne", BackgroundColor3=C.panelDark,
                 BackgroundTransparency=0.15, TextStrokeColor3=C.outline, TextStrokeTransparency=0.1, ZIndex=10)
    round_corner(info)
    stroke(info, C.outline, 3)
    Inst("UIPadding", {"PaddingLeft": (0, 16), "PaddingRight": (0, 16)}, info)
    # "⚡ AN/AUS" nur mit Gamepass Schnell ziehen (hier nicht gekauft), "Überspringen" nur während der Show
    button(C, th, bar, Name="Continue", LayoutOrder=4, Size=off(170, 56), BackgroundColor3=C.info, Text="✔ Weiter",
           TextSize=22, ZIndex=10)
    button(C, th, bar, Name="Again", LayoutOrder=5, Size=off(250, 56), BackgroundColor3=C.button, Text="🎲 Nochmal ziehen",
           TextSize=22, ZIndex=10)
