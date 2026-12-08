"""Portal-Fenster mit Etappen-Wahl (DrawUIController/PortalWindow.luau, UI-Stil-Runde 08.12.2026).

Beispiel: Jura-Portal, Etappe II gewählt, III gesperrt ("Ab 900 Glück"), Triple Open aktiv, Auto-Ziehen aus,
Schnell ziehen nicht gekauft. Eigenes ScreenGui "DrawPortal" (DisplayOrder 20, IgnoreGuiInset false), Fenster 760 x 560
logisch (+ 66 für die Etappen-Leiste), UIScale = clamp(min((W - 48) / 760, (H - 48) / 626), 0.5, 1.3).

Die Helfer (Gui.label/Gui.button-Nachbau, Farben aus DrawUIController/Settings.luau) nutzt auch screens/reveal.py.
"""
from types import SimpleNamespace

from gui import U, off, sc, Inst

NAME = "portal"
TITLE = "Portal / Etappen-Wahl"
DEVICES = ("pc",)
HUD = True
NOTES = ["Etappen-Reiter, Chancen und Glück mit Beispielwerten; RichText der Zeile \"Siege und Züge\" als zwei Labels.",
         "Spielzeit-Knopf und Boost-HUD sind bei offenem Zieh-Fenster ausgeblendet (shouldHide)."]

WHITE = (255, 255, 255)
BLACK = (0, 0, 0)

# Settings.portalColors (DrawUIController/Settings.luau)
PORTAL_COLORS = {"Trias": (214, 120, 60), "Jura": (70, 170, 95), "Kreide": (80, 130, 220), "Eiszeit": (140, 210, 240)}

# Masse aus PortalWindow.luau
WIN_W, WIN_H = 760, 560
STAGE_BAR_HEIGHT, STAGE_BAR_GAP = 58, 8
STAGE_TAB_WIDTH, STAGE_TAB_GAP, STAGE_TABS_LEFT = 150, 8, 100
INVENTORY_HEIGHT, FEED_HEIGHT = 52, 56


# --------------------------------------------------------------------------- Helfer (DrawUIController/Gui.luau)
def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def lighten(c, amount):
    return lerp(c, WHITE, amount)


def darken(c, amount):
    return lerp(c, BLACK, amount)


def draw_colors(th):
    """Settings.colors der Zieh-UI nach THEME_MAP (Settings.luau) aus Theme."""
    c = th.colors
    return SimpleNamespace(
        background=c.window, panel=c.panel, panelLight=c.panelLight, stroke=c.stroke, text=c.text, muted=c.textDim,
        accent=c.accent, button=c.accent, buttonText=c.textDark, good=c.success, bad=c.danger, locked=c.disabled,
        outline=c.outline, panelDark=c.panelDark, header=c.header, headerDark=c.headerDark, secondary=c.secondary,
        warning=c.warning, info=c.info, purple=c.purple, disabledText=c.disabledText, currency=c.currency, luck=c.luck)


def corner(inst, radius):
    return Inst("UICorner", {"CornerRadius": (0, radius)}, inst)


def round_corner(inst):
    return Inst("UICorner", {"CornerRadius": (1, 0)}, inst)


def stroke(inst, color, thickness, transparency=0):
    return Inst("UIStroke", {"Color": color, "Thickness": thickness, "Transparency": transparency,
                             "ApplyStrokeMode": "Border"}, inst)


def gradient(inst, seq, rotation=90, transparency=None):
    return Inst("UIGradient", {"Color": seq, "Rotation": rotation, "Transparency": transparency}, inst)


def outline(inst, thickness=2.0, color=(12, 16, 38), transparency=0):
    """Gui.outline: UIStroke Contextual "TextOutline"."""
    return Inst("UIStroke", {"Name": "TextOutline", "ApplyStrokeMode": "Contextual", "Color": color,
                             "Thickness": thickness, "Transparency": transparency}, inst)


def text_size(inst, max_size, min_size=8):
    return Inst("UITextSizeConstraint", {"MaxTextSize": max_size, "MinTextSize": min_size}, inst)


def label(C, parent, **props):
    """Gui.label: GothamBold 18 weiss, links, umbrechen, kein Hintergrund."""
    base = {"BackgroundTransparency": 1, "Font": "GothamBold", "TextColor3": C.text, "TextSize": 18, "TextWrapped": True,
            "TextXAlignment": "Left", "TextYAlignment": "Center", "Text": ""}
    base.update(props)
    return Inst("TextLabel", base, parent)


def button(C, th, parent, **props):
    """Gui.button: Ecken 12, Rand "ButtonStroke" 3 dunkel, Verlauf, FredokaOne weiss mit TextStroke."""
    base = {"BackgroundColor3": C.button, "TextColor3": C.text, "Font": "FredokaOne", "TextSize": 20, "TextWrapped": True,
            "Text": ""}
    base.update(props)
    if "TextStrokeTransparency" not in props:
        base["TextStrokeColor3"] = C.outline
        base["TextStrokeTransparency"] = 0.05 if th.luminance(base["TextColor3"]) > 0.55 else 1
    b = Inst("TextButton", base, parent)
    corner(b, 12)
    stroke(b, C.outline, 3)
    gradient(b, th.gradients["button"], 90)
    return b


def framed(C, frame, thickness=2.5):
    """framed() in PortalWindow.luau: dunkler Rand und leichter Verlauf."""
    stroke(frame, C.outline, thickness)
    gradient(frame, [(0, WHITE), (1, (200, 205, 220))], 90)
    return frame


def panel(C, parent, **props):
    base = {"BackgroundColor3": C.panel}
    base.update(props)
    f = Inst("Frame", base, parent)
    corner(f, 12)
    return f


def hide_playtime(ctx):
    """Spielzeit-Knopf und Boost-HUD sind bei offener Zieh-UI verdeckt (PlaytimeController.shouldHide,
    MenuController/BoostHud: controllerOpen("DrawUIController"))."""
    ctx.playtime_done = True
    ctx.guis = [g for g in ctx.guis if g.get("Name") not in ("PlaytimeRewards", "ActiveBoosts")]


# --------------------------------------------------------------------------- Fenster
def window_scale(ctx, height):
    w = ctx.W - ctx.inset_left - ctx.inset_right
    h = ctx.H - ctx.inset_top
    margin = 24
    return max(0.5, min(min((w - margin * 2) / WIN_W, (h - margin * 2) / height), 1.3))


def build_window(ctx, portal="Jura"):
    th = ctx.th
    C = draw_colors(th)
    color = PORTAL_COLORS[portal]
    offset = STAGE_BAR_HEIGHT + STAGE_BAR_GAP
    g = ctx.screen_gui("DrawPortal", 20, ignore_inset=False)
    main = Inst("Frame", {"Name": "Window", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                          "Size": off(WIN_W, WIN_H + offset), "BackgroundColor3": C.background}, g)
    corner(main, 18)
    stroke(main, C.outline, 4)
    gradient(main, [(0, WHITE), (1, (170, 175, 195))], 90)
    Inst("UIScale", {"Scale": window_scale(ctx, WIN_H + offset)}, main)

    # Kopf in Portal-Farbe
    light, dark = lighten(color, 0.12), darken(color, 0.3)
    head = panel(C, main, Name="Head", Size=U(1, 0, 0, 64), BackgroundColor3=WHITE)
    head.mod("UICorner")["CornerRadius"] = (0, 18)
    gradient(head, [(0, light), (1, dark)], 90)
    fill = Inst("Frame", {"Name": "HeaderFill", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0.5, 0),
                          "BackgroundColor3": WHITE}, head)
    gradient(fill, [(0, lerp(light, dark, 0.5)), (1, dark)], 90)
    Inst("Frame", {"Name": "HeaderLine", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, 3),
                   "BackgroundColor3": C.outline, "ZIndex": 2}, head)
    t = label(C, head, Position=off(18, 3), Size=U(1, -260, 0, 38), Text=f"{portal}-Portal", TextSize=32,
              Font="FredokaOne", ZIndex=2)
    outline(t, 3)
    era = label(C, head, Position=off(19, 40), Size=U(1, -260, 0, 18), Text=f"{portal} · vor ca. 201 bis 145 Mio. Jahren",
                TextSize=14, TextScaled=True, TextTransparency=0.1, ZIndex=2)
    text_size(era, 14, 9)
    outline(era, 1.5)
    button(C, th, head, AnchorPoint=(1, 0.5), Position=U(1, -72, 0.5, -1), Size=off(150, 46), Text="📊 Chancen",
           TextSize=20, BackgroundColor3=C.accent, ZIndex=2)
    button(C, th, head, AnchorPoint=(1, 0.5), Position=U(1, -12, 0.5, -1), Size=off(48, 48), Text="X", TextSize=26,
           BackgroundColor3=C.bad, ZIndex=2)

    # Etappen-Leiste: I offen, II gewählt, III gesperrt
    bar = panel(C, main, Name="Stages", Position=off(16, 76), Size=U(1, -32, 0, STAGE_BAR_HEIGHT), BackgroundColor3=C.panelDark)
    framed(C, bar)
    cap = label(C, bar, Position=off(12, 0), Size=off(STAGE_TABS_LEFT - 18, STAGE_BAR_HEIGHT), Text="Etappe wählen",
                TextSize=16, Font="FredokaOne", TextScaled=True)
    text_size(cap, 16, 9)
    outline(cap, 1.5)
    stages = [("I", "Offen", "open"), ("II", "✔ Gewählt", "selected"), ("III", "🔒 Ab 900 Glück", "locked")]
    for i, (roman, sub, state) in enumerate(stages):
        bg = color if state == "selected" else C.locked if state == "locked" else C.panelLight
        tab = button(C, th, bar, Name=f"Stage{i + 1}", Position=off(STAGE_TABS_LEFT + i * (STAGE_TAB_WIDTH + STAGE_TAB_GAP), 5),
                     Size=off(STAGE_TAB_WIDTH, STAGE_BAR_HEIGHT - 10), BackgroundColor3=bg)
        tab.mod("UICorner")["CornerRadius"] = (1, 0)
        if state == "selected":
            tab.mod("UIStroke")["Color"] = C.accent
            tab.mod("UIStroke")["Thickness"] = 4.5
        n = label(C, tab, Position=off(8, 1), Size=U(1, -16, 0, 26), Text=roman, TextSize=26, TextXAlignment="Center",
                  Font="FredokaOne", TextColor3=C.disabledText if state == "locked" else C.text)
        outline(n, 2.5)
        s = label(C, tab, Position=off(10, 26), Size=U(1, -20, 1, -29), Text=sub, TextSize=13, TextScaled=True,
                  TextXAlignment="Center", TextColor3=C.disabledText if state == "locked" else C.text if state == "selected" else C.luck)
        text_size(s, 13, 8)
        outline(s, 1.2)
    bonus_left = STAGE_TABS_LEFT + 3 * (STAGE_TAB_WIDTH + STAGE_TAB_GAP) + 4
    b = label(C, bar, Position=off(bonus_left, 0), Size=U(1, -(bonus_left + 10), 1, 0), Text="Dinos dieser Etappe: +28 % Stärke",
              TextSize=14, TextScaled=True, TextColor3=C.luck)
    text_size(b, 14, 9)
    outline(b, 1.2)

    # Glück (links)
    luck = panel(C, main, Name="Luck", Position=off(16, 76 + offset), Size=off(300, WIN_H - 92))
    framed(C, luck)
    lt = label(C, luck, Position=off(16, 8), Size=U(1, -32, 0, 22), Text="🍀 DEIN GLÜCK", TextSize=18, Font="FredokaOne")
    outline(lt, 2)
    total = label(C, luck, Position=off(16, 30), Size=U(1, -32, 0, 54), Text="34,5", TextSize=50, TextColor3=C.luck,
                  Font="FredokaOne")
    outline(total, 3.5)
    rows = Inst("ScrollingFrame", {"Position": off(16, 88), "Size": U(1, -32, 1, -150), "BackgroundTransparency": 1}, luck)
    Inst("UIListLayout", {"FillDirection": "Vertical", "Padding": (0, 2), "SortOrder": "LayoutOrder"}, rows)
    entries = [
        ("Basis", None, "1", C.text),
        ("Siege und Züge", "12 Siege · 340 Züge", "+8,4", C.good),
        ("Zusammen", None, "9,4", C.text),
        ("Serie: 3 Siege in Folge", None, "×1,5", C.good),
        ("Glück-Pass (Gamepass)", None, "–", C.muted),
        ("Glückstrank (12:30)", None, "×2", C.good),
    ]
    for i, (name, detail, value, vcol) in enumerate(entries):
        row = Inst("Frame", {"LayoutOrder": i, "Size": U(1, 0, 0, 34 if detail else 30), "BackgroundTransparency": 1}, rows)
        label(C, row, Size=U(0.62, 0, 0, 18) if detail else U(0.62, 0, 1, 0), Text=name, TextSize=15, TextColor3=C.muted)
        if detail:
            label(C, row, Position=off(0, 18), Size=U(0.62, 0, 0, 14), Text=detail, TextSize=12, TextColor3=C.muted)
        v = label(C, row, Position=sc(0.62, 0), Size=U(0.38, 0, 1, 0), Text=value, TextSize=19, Font="FredokaOne",
                  TextXAlignment="Right", TextColor3=vcol)
        outline(v, 1.5)
    hint = label(C, rows, LayoutOrder=2000, Size=U(1, 0, 0, 40), Text="Noch 2 Siege in Folge bis ×2. Eine Niederlage setzt die Serie zurück.",
                 TextSize=14, TextColor3=C.luck, TextYAlignment="Top")
    outline(hint, 1.2)
    note = label(C, luck, AnchorPoint=(0, 1), Position=U(0, 16, 1, -10), Size=U(1, -32, 0, 48),
                 Text="Glück wirkt nur auf die Seltenheit. Die Varianten-Chancen sind fest.", TextSize=13, TextColor3=C.muted,
                 TextYAlignment="Bottom")
    outline(note, 1)

    # Rechte Spalte
    right = Inst("Frame", {"Name": "Right", "Position": off(332, 76 + offset), "Size": off(WIN_W - 348, WIN_H - 92),
                           "BackgroundTransparency": 1}, main)
    Inst("UIListLayout", {"FillDirection": "Vertical", "Padding": (0, 8), "SortOrder": "LayoutOrder"}, right)

    odds = panel(C, right, Name="Odds", LayoutOrder=1, Size=U(1, 0, 0, 170))
    framed(C, odds)
    ot = label(C, odds, Position=off(14, 4), Size=U(1, -28, 0, 21), Text=f"🎲 Chancen · {portal} II", TextSize=16, Font="FredokaOne")
    outline(ot, 1.5)
    ol = Inst("Frame", {"Position": off(14, 27), "Size": U(1, -28, 1, -31), "BackgroundTransparency": 1}, odds)
    Inst("UIListLayout", {"FillDirection": "Vertical", "Padding": (0, 0), "SortOrder": "LayoutOrder"}, ol)
    odds_values = [("Common", "1 zu 1,6", "62 %"), ("Uncommon", "1 zu 4,2", "24 %"), ("Rare", "1 zu 12", "8,3 %"),
                   ("Epic", "1 zu 45", "2,2 %"), ("Legendary", "1 zu 260", "0,38 %"), ("Mythic", "1 zu 2'400", "0,042 %"),
                   ("Secret", "1 zu 50'000", "0,002 %")]
    for i, (rid, one_in, pct) in enumerate(odds_values):
        f = Inst("Frame", {"LayoutOrder": i, "Size": U(1, 0, 0, 19), "BackgroundTransparency": 1}, ol)
        n = label(C, f, Size=U(0.36, 0, 1, 0), Text=th.rarityName(rid), TextColor3=th.rarityColor(rid), TextSize=16,
                  Font="FredokaOne")
        outline(n, 1.5)
        v = label(C, f, Position=sc(0.36, 0), Size=U(0.42, 0, 1, 0), Text=one_in, TextSize=17, Font="FredokaOne",
                  TextXAlignment="Right", TextScaled=True)
        text_size(v, 17, 9)
        outline(v, 1.5)
        p = label(C, f, Position=sc(0.79, 0), Size=U(0.21, 0, 1, 0), Text=pct, TextSize=12, TextColor3=C.muted,
                  TextXAlignment="Right", TextScaled=True)
        text_size(p, 12, 8)

    draw = button(C, th, right, Name="Draw", LayoutOrder=2, Size=U(1, 0, 0, 80), BackgroundColor3=C.button,
                  ClipsDescendants=True)
    draw.mod("UICorner")["CornerRadius"] = (0, 18)
    dl = label(C, draw, Position=off(8, 5), Size=U(1, -16, 0, 44), Text="🎲 ZIEHEN", TextSize=38, TextScaled=True,
               TextXAlignment="Center", Font="FredokaOne")
    text_size(dl, 38, 16)
    outline(dl, 3.5)
    ds = label(C, draw, Position=off(8, 50), Size=U(1, -16, 0, 22), Text="3 Karten · gratis · alle 2,0 s", TextSize=15,
               TextScaled=True, TextXAlignment="Center")
    text_size(ds, 15, 9)
    outline(ds, 1.5)

    passes = Inst("Frame", {"Name": "Passes", "LayoutOrder": 3, "Size": U(1, 0, 0, 64), "BackgroundTransparency": 1}, right)
    Inst("UIListLayout", {"FillDirection": "Horizontal", "Padding": (0, 8), "HorizontalAlignment": "Center",
                          "SortOrder": "LayoutOrder"}, passes)
    chips = [("🃏 Triple Open", "✔ 3 Karten pro Zug", C.good, C.text),
             ("⚡ Schnell ziehen", "🛒 249 Robux", C.purple, C.currency),
             ("🔁 Auto-Ziehen", "AUS – tippen zum Starten", C.panelLight, C.text)]
    for i, (title, state, bg, scol) in enumerate(chips):
        chip = button(C, th, passes, LayoutOrder=i + 1, Size=U(0.32, 0, 1, 0), BackgroundColor3=bg)
        tl = label(C, chip, Position=off(6, 5), Size=U(1, -12, 0, 24), Text=title, TextSize=18, TextScaled=True,
                   TextXAlignment="Center", Font="FredokaOne")
        text_size(tl, 18, 10)
        outline(tl, 2)
        sl = label(C, chip, Position=off(6, 30), Size=U(1, -12, 1, -34), Text=state, TextSize=14, TextScaled=True,
                   TextXAlignment="Center", TextColor3=scol)
        text_size(sl, 14, 9)
        outline(sl, 1.2)

    inv = panel(C, right, Name="Inventory", LayoutOrder=4, Size=U(1, 0, 0, INVENTORY_HEIGHT))
    framed(C, inv)
    il = label(C, inv, Position=off(12, 0), Size=U(1, -250, 1, 0), Text="🎒 142 frei von 200", TextSize=15, TextScaled=True)
    text_size(il, 16, 9)
    outline(il, 1.2)
    # "Verkaufen" / "Plätze" erst sichtbar, wenn weniger als 5 Plätze frei sind (setInventory)

    feed = panel(C, right, Name="Feed", LayoutOrder=5, Size=U(1, 0, 0, FEED_HEIGHT))
    framed(C, feed)
    ft = label(C, feed, Position=off(12, 2), Size=U(1, -24, 0, 16), Text="🕘 Letzte Züge", TextSize=13, Font="FredokaOne",
               TextColor3=C.muted)
    outline(ft, 1)
    row = Inst("Frame", {"Position": off(10, 19), "Size": U(1, -20, 1, -24), "BackgroundTransparency": 1}, feed)
    Inst("UIListLayout", {"FillDirection": "Horizontal", "Padding": (0, 5), "SortOrder": "LayoutOrder"}, row)
    cards = [("Raptor", "Rare"), ("Stego", "Common"), ("Allo", "Uncommon"), ("Brachio", "Epic"), ("Ptero", "Common"),
             ("Dilo", "Common"), ("Kentro", "Uncommon"), ("Compso", "Common")]
    for i, (name, rid) in enumerate(cards):
        tile = Inst("Frame", {"LayoutOrder": i, "Size": U(1 / 8, -5, 1, 0), "BackgroundColor3": darken(th.rarityColor(rid), 0.25)}, row)
        corner(tile, 8)
        stroke(tile, C.outline, 2)
        gradient(tile, th.gradients["button"], 90)
        tl = label(C, tile, Position=off(3, 2), Size=U(1, -6, 1, -4), Text=name, TextScaled=True, TextXAlignment="Center",
                   Font="FredokaOne")
        text_size(tl, 13, 6)
        outline(tl, 1.2)
    return g


def build(ctx):
    hide_playtime(ctx)
    build_window(ctx, "Jura")
