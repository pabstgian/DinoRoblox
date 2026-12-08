"""Spielzeit-Belohnungen (PlaytimeController/init.luau, UI-Stil-Runde 08.12.2026).

Eigenes ScreenGui "PlaytimeRewards" (DisplayOrder 13, IgnoreGuiInset false) mit Kit-Massstab (Root + UIScale).
Rechte Spalte (LAYOUT): Anker (1, 1) bei (1, -12, 0.42, 0), 200 breit; runder Geschenk-Knopf 76 (Handy 64) mit
Timer-Pille 96 x 30 darunter. Abholbar: Knopf grün mit Leuchtkreis (pulsiert), Abzeichen mit Zahl, Pille "Abholen".
Tippen öffnet das Belohnungs-Fenster (Mitte, 390 breit): Fortschritt "2 / 7", Balken, Kacheln 84 x 100, "Abholen (N)".

build_button(ctx) baut nur den Knopf (nicht abholbar, "2:15") für das Lobby-HUD (screens/hud.py).
Beispiel in build(ctx): 8:00 gespielt; 3 Min abgeholt, 5 Min bereit, 10 Min als nächste (2:00), Rest später.
"""
from gui import U, off, sc, Inst

NAME = "playtime"
TITLE = "Spielzeit-Belohnungen"
DEVICES = ("pc",)
HUD = True
NOTES = ["Knopf abholbar (Pulsieren und Leuchtkreis als Standbild bei Faktor 1,05 / 1,35), Fenster offen, Pop-in fertig.",
         "Beispiel: 8:00 gespielt, Belohnungen aus Config/PlaytimeRewards.luau (3 bis 30 Min)."]

# Client-Konstanten LAYOUT (PlaytimeController/init.luau), Vorrang vor Config/PlaytimeRewards.ui
LAYOUT = {"anchor": (1, 1), "position": U(1, -12, 0.42, 0), "width": 200, "button": 76, "buttonCompact": 64,
          "pillWidth": 96, "pillHeight": 30, "columns": 4, "tileWidth": 84, "tileHeight": 100, "tileGap": 8,
          "windowPad": 14, "headerHeight": 52}
DISPLAY_ORDER = 13

KIND_ICONS = {"Dino": "🦖", "Potion": "potion", "Currency": "currency", "Boost": "boost"}

# Config/PlaytimeRewards.luau (rewards)
REWARDS = [
    {"minutes": 3, "kind": "Dino", "rarity": "Rare", "label": "Seltener Dino"},
    {"minutes": 5, "kind": "Potion", "label": "Glückstrank (30 Min.)"},
    {"minutes": 10, "kind": "Dino", "rarity": "Epic", "label": "Epischer Dino"},
    {"minutes": 15, "kind": "Currency", "label": "100 Fossilien"},
    {"minutes": 20, "kind": "Boost", "label": "2× Glück gratis (15 Min.)"},
    {"minutes": 25, "kind": "Currency", "label": "300 Fossilien"},
    {"minutes": 30, "kind": "Dino", "rarity": "Legendary", "label": "Legendärer Dino"},
]

TEXTS = {"title": "Spielzeit-Belohnungen", "claim": "Abholen", "claimCount": "Abholen ({count})"}


def _duration(seconds):
    """Kit.fmt.duration: 75 -> "1:15"."""
    s = max(0, int(seconds))
    h, m, sec = s // 3600, (s % 3600) // 60, s % 60
    return f"{h}:{m:02d}:{sec:02d}" if h > 0 else f"{m}:{sec:02d}"


def _button(ctx, root, claimable, count, pill_text):
    """Rechte Spalte: Geschenk-Knopf + Timer-Pille (build() in PlaytimeController/init.luau, Zustand aus render())."""
    kit, th = ctx.kit, ctx.th
    c = th.colors
    size = LAYOUT["buttonCompact"] if kit.isCompact() else LAYOUT["button"]
    column = kit.new("Frame", {"Name": "Column", "AnchorPoint": LAYOUT["anchor"], "Position": LAYOUT["position"],
                               "Size": off(LAYOUT["width"], size + LAYOUT["pillHeight"] / 2 + 2)}, root)
    holder = kit.new("Frame", {"Name": "Gift", "AnchorPoint": (0.5, 0), "Position": U(1, -LAYOUT["pillWidth"] / 2, 0, 0),
                               "Size": off(size, size), "ZIndex": 1}, column)
    # Pulsieren (UIScale 1 -> 1.1) und Leuchtkreis (1.2 -> 1.5, Transparenz 0.7 -> 0.3) als Standbild in der Mitte
    Inst("UIScale", {"Name": "Pulse", "Scale": 1.05 if claimable else 1}, holder)
    if claimable:
        kit.new("Frame", {"Name": "Glow", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(1.35, 1.35),
                          "BackgroundColor3": c.success, "BackgroundTransparency": 0.5, "ZIndex": 1,
                          "corner": th.corner.round}, holder)
    kit.iconButton(parent=holder, name="GiftButton", icon="gift", color=c.success if claimable else c.purple, size=size,
                   zIndex=2, round=True, badge=str(count) if claimable else None)
    pill = kit.new("TextButton", {"Name": "Timer", "AnchorPoint": (0.5, 0.5), "Position": U(1, -LAYOUT["pillWidth"] / 2, 0, size),
                                  "Size": off(LAYOUT["pillWidth"], LAYOUT["pillHeight"]),
                                  "BackgroundColor3": c.success if claimable else c.panelDark, "BackgroundTransparency": 0,
                                  "Text": "", "ZIndex": 3, "corner": th.corner.round,
                                  "stroke": {"color": c.outline, "thickness": th.strokeWidth.button},
                                  "gradient": th.gradients["button"], "textStroke": False}, column)
    time = kit.new("TextLabel", {"Name": "Time", "Size": sc(1, 1), "Text": pill_text, "TextScaled": True,
                                 "Font": th.font.number, "TextXAlignment": "Center", "ZIndex": 4,
                                 "pad": {"l": 6, "r": 6, "t": 2, "b": 2},
                                 "textStroke": {"color": c.outline, "thickness": 2}}, pill)
    Inst("UITextSizeConstraint", {"MaxTextSize": 19, "MinTextSize": 10}, time)
    return column


def _gui(ctx):
    g = ctx.screen_gui("PlaytimeRewards", DISPLAY_ORDER, ignore_inset=False)
    return ctx.scaled_root(g)


def build_button(ctx):
    """Nur der Spielzeit-Knopf (nicht abholbar, "2:15") für jedes Lobby-Bild; nichts, wenn build() ihn schon baut."""
    if getattr(ctx, "playtime_done", False):
        return None
    ctx.playtime_done = True
    root = _gui(ctx)
    return _button(ctx, root, False, 0, "2:15")


def _tile(ctx, grid, index, reward, state, value_text):
    kit, th = ctx.kit, ctx.th
    c = th.colors
    kind = reward["kind"]
    if kind == "Dino" and reward.get("rarity"):
        circle_color = th.rarityColor(reward["rarity"])
    else:
        circle_color = {"Potion": c.luck, "Currency": c.currency, "Boost": c.purple}.get(kind, c.info)
    faded = state == "claimed"
    bg = c.panelDark if state == "claimed" else c.success if state == "ready" else c.panel
    frame = kit.new("Frame", {"Name": f"Tile{index}", "LayoutOrder": index, "BackgroundColor3": bg,
                              "BackgroundTransparency": 0.35 if faded else 0, "corner": th.corner.m,
                              "gradient": th.gradients["panel"]}, grid)
    Inst("UIStroke", {"ApplyStrokeMode": "Border", "Color": c.accent if state == "next" else c.outline,
                      "Thickness": th.strokeWidth.button}, frame)
    circle = kit.new("Frame", {"Name": "IconCircle", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, 7), "Size": off(44, 44),
                               "BackgroundColor3": circle_color, "BackgroundTransparency": 0.55 if faded else 0,
                               "corner": th.corner.round, "stroke": {"color": c.outline, "thickness": 2},
                               "gradient": th.gradients["button"]}, frame)
    icon = KIND_ICONS.get(kind, "gift")
    ic = kit.icon(parent=circle, size=sc(0.7, 0.7), position=sc(0.5, 0.5), anchor=(0.5, 0.5), zIndex=2, **kit._icon_kw(icon))
    if faded:
        ic["TextTransparency"] = 0.5
    value_color = {"claimed": c.success, "ready": c.text, "next": c.currency}.get(state, c.text)
    v = kit.new("TextLabel", {"Name": "Value", "Position": off(4, 54), "Size": U(1, -8, 0, 24), "Text": value_text,
                              "TextScaled": True, "Font": th.font.title, "TextXAlignment": "Center", "TextColor3": value_color,
                              "textStroke": {"color": c.outline, "thickness": 2}}, frame)
    Inst("UITextSizeConstraint", {"MaxTextSize": 22, "MinTextSize": 10}, v)
    cap = kit.new("TextLabel", {"Name": "Caption", "Position": off(4, 78), "Size": U(1, -8, 0, 19), "Text": reward["label"],
                                "TextScaled": True, "TextWrapped": True, "Font": th.font.bold, "TextColor3": c.textDim,
                                "TextXAlignment": "Center", "TextTransparency": 0.4 if faded else 0, "textStroke": False}, frame)
    Inst("UITextSizeConstraint", {"MaxTextSize": 11, "MinTextSize": 7}, cap)


def build(ctx, mailbox=0):
    """mailbox (Welle C 08.12.2026, screens/champion.py): Einträge im Abhol-Fach (Zeile "Abhol-Fach: N")."""
    kit, th = ctx.kit, ctx.th
    c = th.colors
    # hud.py hat den Knopf (nicht abholbar) schon gebaut: ersetzen
    ctx.guis = [g for g in ctx.guis if g.get("Name") != "PlaytimeRewards"]
    ctx.playtime_done = True
    root = _gui(ctx)
    seconds = 8 * 60
    states = []
    for r in REWARDS:
        m = r["minutes"]
        if m == 3:
            states.append(("claimed", "✔"))
        elif m == 5:
            states.append(("ready", TEXTS["claim"]))
        elif m == 10:
            states.append(("next", _duration(m * 60 - seconds)))
        else:
            states.append(("later", f"{m} Min"))
    count = 1 + mailbox
    _button(ctx, root, True, count, TEXTS["claim"])

    # Belohnungs-Fenster (modal, Mitte)
    grid_w = LAYOUT["columns"] * LAYOUT["tileWidth"] + (LAYOUT["columns"] - 1) * LAYOUT["tileGap"] + 2
    win_w = grid_w + 2 * LAYOUT["windowPad"]
    dim = kit.new("TextButton", {"Name": "Dim", "Size": sc(1, 1), "BackgroundColor3": c.overlay, "BackgroundTransparency": 0.45,
                                 "Text": "", "ZIndex": 10, "textStroke": False}, root)
    window = kit.new("Frame", {"Name": "Window", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": off(win_w, 0),
                               "AutomaticSize": "Y", "BackgroundColor3": c.window, "BackgroundTransparency": 0,
                               "corner": th.corner.l, "stroke": {"color": c.outline, "thickness": th.strokeWidth.window},
                               "gradient": th.sequence((255, 255, 255), (170, 175, 195)),
                               "list": {"dir": "V", "gap": 0, "ha": "Center"}}, dim)
    header = kit.new("Frame", {"Name": "Header", "LayoutOrder": 1, "Size": U(1, 0, 0, LAYOUT["headerHeight"]),
                               "BackgroundColor3": c.header, "BackgroundTransparency": 0, "corner": th.corner.l,
                               "gradient": th.sequence((255, 255, 255), (200, 200, 210))}, window)
    kit.new("Frame", {"Name": "HeaderFill", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0.5, 0),
                      "BackgroundColor3": c.header, "BackgroundTransparency": 0,
                      "gradient": th.sequence((228, 228, 233), (200, 200, 210))}, header)
    kit.new("Frame", {"Name": "HeaderLine", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, 3),
                      "BackgroundColor3": c.outline, "BackgroundTransparency": 0, "ZIndex": 2}, header)
    title = kit.new("TextLabel", {"Name": "Title", "Position": off(14, 4), "Size": U(1, -128, 1, -10),
                                  "Text": th.emoji("gift") + " " + TEXTS["title"], "TextScaled": True, "Font": th.font.title,
                                  "ZIndex": 2, "textStroke": {"color": c.outline, "thickness": 2.5}}, header)
    Inst("UITextSizeConstraint", {"MaxTextSize": 26, "MinTextSize": 12}, title)
    # Gamepass-Pille "×2" nur mit Gamepass (hier ohne)
    kit.button(parent=header, name="Close", text="X", style="danger", width=42, height=42, textSize=th.textSize.header,
               anchor=(1, 0.5), position=U(1, -8, 0.5, -1), zIndex=3)

    body = kit.new("Frame", {"Name": "Body", "LayoutOrder": 2, "Size": U(1, 0, 0, 0), "AutomaticSize": "Y",
                             "pad": {"l": LAYOUT["windowPad"], "r": LAYOUT["windowPad"], "t": 12, "b": LAYOUT["windowPad"]},
                             "list": {"dir": "V", "gap": 10, "ha": "Center"}}, window)
    row = kit.new("Frame", {"Name": "ProgressRow", "LayoutOrder": 1, "Size": U(1, 0, 0, 36)}, body)
    kit.new("TextLabel", {"Name": "Count", "Size": U(0, 96, 1, 0), "Text": "2 / 7", "TextSize": 30, "Font": th.font.number,
                          "TextXAlignment": "Left", "textStroke": {"color": c.outline, "thickness": 2.5}}, row)
    kit.progress(parent=row, size=U(1, -104, 0, 20), position=U(0, 104, 0.5, -10), value=seconds / (30 * 60),
                 color=c.accent, text="")
    rows = -(-len(REWARDS) // LAYOUT["columns"])
    grid = kit.new("Frame", {"Name": "Grid", "LayoutOrder": 3,
                             "Size": off(grid_w, rows * LAYOUT["tileHeight"] + (rows - 1) * LAYOUT["tileGap"])}, body)
    Inst("UIGridLayout", {"CellSize": off(LAYOUT["tileWidth"], LAYOUT["tileHeight"]),
                          "CellPadding": off(LAYOUT["tileGap"], LAYOUT["tileGap"]), "FillDirectionMaxCells": LAYOUT["columns"],
                          "HorizontalAlignment": "Center", "SortOrder": "LayoutOrder"}, grid)
    for i, (reward, (state, text)) in enumerate(zip(REWARDS, states), start=1):
        _tile(ctx, grid, i, reward, state, text)
    # Abhol-Fach leer -> Zeile unsichtbar; Status nur bei Pause/aus/alles abgeholt
    if mailbox > 0:
        kit.label(parent=body, name="Mailbox", text=f"{th.emoji('slots')} Abhol-Fach: {mailbox}",
                  textSize=th.textSize.body - 1, color=c.currency, bold=True, align="Center", wrap=False, layoutOrder=4)
    kit.button(parent=body, name="Claim", text=th.emoji("gift") + " " + TEXTS["claimCount"].format(count=count), style="success",
               size=U(1, 0, 0, th.sizes.buttonHeight + 2), textSize=th.textSize.large + 1, layoutOrder=5)
