"""Pack-Enthüllung (DrawUIController/Reveal.luau playMulti, Welle C 08.12.2026).

Endzustand nach einem Münzen-Pack (Kristall-Pack, 8 Karten): Draw.Result mit source "Pack" und portal = nil, jede
Karte trägt ihre Welt (cards[i].portal, Rückseite/Rahmen je Welt). Raster wie layoutGrid (höchstens 6 pro Reihe,
gleichmässige Reihen, Feld 0.92 × 0.66 bei y 0.46, Abstand 3 % der Höhe), alle Karten aufgedeckt, Schein hinter Legendär und höher.
Leiste unten: Pill "🎴 Kristall-Pack   🍀 …" (neu: Pack-Name) und "Weiter" ("Nochmal ziehen" nur bei source "Draw").
Darunter der Shop (Reiter Packs), aus dem gekauft wurde.
"""
from gui import U, off, sc, Inst

from screens import shop_packs
from screens.portal import WHITE, darken, draw_colors, label, outline, round_corner, stroke, text_size, button
from screens.reveal import BASE_DIM, CARD_ASPECT, card_front, glow

# Eier statt Packs 09.12.2026: VERALTET. Den Pack-Reiter gibt es nicht mehr (Shop-Reiter "Eier", MenuController/EggShop.luau),
# Config/Packs hat die Pack-Texte nicht mehr (packdata.groups bricht ab). Ohne NAME nicht mehr in der Bildschirm-Liste;
# ein Nachbau des Eier-Reiters fehlt noch (offen).
OLD_NAME = "reveal_pack"
TITLE = "Pack-Enthüllung (Kristall-Pack, portal = nil)"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Endzustand playMulti: alle 8 Karten aufgedeckt (Welten gemischt: Trias, Jura, Kreide, Eiszeit). Schein als "
         "Standbild. Karten-Werte sind Beispiele. Darunter der Shop (abgedunkelt)."]

GRID_MAX_PER_ROW = 6        # Settings.gridMaxPerRow (Welle C: 6)

CARDS = [
    {"name": "Plateosaurus", "dinoId": "Plateosaurus", "rarity": "Common", "size": "GROSS", "special": "Stampfer",
     "stats": {"hp": "310", "attack": "42", "defense": "30", "speed": "18"}},
    {"name": "Säbelzahnkatze", "dinoId": "Sabertooth", "rarity": "Common", "size": "MITTEL", "special": "Biss",
     "stats": {"hp": "260", "attack": "55", "defense": "22", "speed": "34"}},
    {"name": "Stegosaurus", "dinoId": "Stegosaurus", "rarity": "Uncommon", "size": "GROSS", "special": "Stachelschwanz",
     "stats": {"hp": "420", "attack": "48", "defense": "52", "speed": "14"}},
    {"name": "Velociraptor", "dinoId": "Velociraptor", "rarity": "Rare", "size": "KLEIN", "special": "Rudeljagd",
     "stats": {"hp": "240", "attack": "70", "defense": "20", "speed": "52"}},
    {"name": "Triceratops", "dinoId": "Triceratops", "rarity": "Rare", "size": "GROSS", "special": "Hornstoss",
     "stats": {"hp": "520", "attack": "60", "defense": "64", "speed": "20"}},
    {"name": "Diplodocus", "dinoId": "Diplodocus", "rarity": "Epic", "size": "RIESIG", "special": "Peitsche",
     "stats": {"hp": "760", "attack": "58", "defense": "48", "speed": "12"}},
    {"name": "Megalodon", "dinoId": "Megalodon", "rarity": "Legendary", "size": "RIESIG", "special": "Tiefenbiss",
     "stats": {"hp": "880", "attack": "150", "defense": "55", "speed": "40"}},
    {"name": "T-Rex", "dinoId": "TyrannosaurusRex", "rarity": "Mythic", "size": "RIESIG", "special": "Urzeit-Brüllen",
     "stats": {"hp": "1'020", "attack": "182", "defense": "70", "speed": "38"}},
]


def build(ctx):
    th = ctx.th
    C = draw_colors(th)
    # Shop darunter (der Kauf kam aus dem Reiter Packs)
    kit, _, compact, lst = shop_packs.build_window(ctx)
    shop_packs.render_groups(ctx, lst, compact)

    g = ctx.screen_gui("DrawReveal", 22, ignore_inset=True)
    root = Inst("Frame", {"Name": "Root", "Size": sc(1, 1), "BackgroundTransparency": 1}, g)
    Inst("Frame", {"Name": "Dim", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(1.2, 1.2),
                   "BackgroundColor3": C.outline, "BackgroundTransparency": BASE_DIM - 0.1, "ZIndex": 1}, root)
    grid = Inst("Frame", {"Name": "Grid", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.46), "Size": sc(0.92, 0.66),
                          "BackgroundTransparency": 1, "ZIndex": 4}, root)
    # layoutGrid (Welle C): Spaltenzahl mit den grössten Karten, bei Gleichstand die kleinere; FillDirectionMaxCells
    count = len(CARDS)
    abs_w, abs_h = ctx.W * 0.92, ctx.H * 0.66
    gap = max(6, min(abs_h * 0.03, 18))
    best = (1, 10, 10)
    for cols in range(1, min(count, GRID_MAX_PER_ROW) + 1):
        rows = -(-count // cols)
        cell_h = (abs_h - gap * (rows - 1)) / rows
        cell_w = cell_h * CARD_ASPECT
        if cell_w * cols + gap * (cols - 1) > abs_w:
            cell_w = (abs_w - gap * (cols - 1)) / cols
            cell_h = cell_w / CARD_ASPECT
        if cell_h > best[2] + 0.5:
            best = (cols, cell_w, cell_h)
    cols, cell_w, cell_h = best
    Inst("UIGridLayout", {"CellSize": off(max(cell_w, 10), max(cell_h, 10)), "CellPadding": off(gap, gap),
                          "FillDirectionMaxCells": cols, "HorizontalAlignment": "Center", "VerticalAlignment": "Center",
                          "SortOrder": "LayoutOrder"}, grid)
    rim = max(2, min(cell_w * 0.018, 7))
    for i, card in enumerate(CARDS):
        cell = Inst("Frame", {"Name": f"Cell{i + 1}", "LayoutOrder": i + 1, "BackgroundTransparency": 1}, grid)
        holder = Inst("Frame", {"Name": "Holder", "Size": sc(1, 1), "BackgroundTransparency": 1}, cell)
        order = th.rarityOrder(card["rarity"])
        if order >= 5:
            back = Inst("Frame", {"Name": "Back", "Size": sc(1, 1), "BackgroundTransparency": 1, "ZIndex": 1}, holder)
            glow(back, th.rarityColor(card["rarity"]), 1.25)
        front = Inst("Frame", {"Name": "Front", "Size": sc(1, 1), "BackgroundTransparency": 1, "ZIndex": 3}, holder)
        card_front(ctx, C, front, card, rim_px=rim, shine=order >= 5)

    # Leiste unten (UIScale clamp(min(W / 900, H / 520), 0.6, 1.2)); Pack: nur "Weiter"
    bar = Inst("Frame", {"Name": "Bar", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -16), "Size": U(0.96, 0, 0, 64),
                         "BackgroundTransparency": 1, "ZIndex": 10}, root)
    Inst("UISizeConstraint", {"MaxSize": (960, 64)}, bar)
    Inst("UIListLayout", {"FillDirection": "Horizontal", "Padding": (0, 12), "HorizontalAlignment": "Center",
                          "VerticalAlignment": "Center", "SortOrder": "LayoutOrder"}, bar)
    Inst("UIScale", {"Scale": max(0.6, min(min(ctx.W / 900, ctx.H / 520), 1.2))}, bar)
    info = label(C, bar, Name="Info", LayoutOrder=1, Size=off(0, 44), AutomaticSize="X",
                 Text=f"{th.emoji('pack')} Kristall-Pack   {th.emoji('luck')} 690", TextSize=20, TextWrapped=False,
                 TextXAlignment="Center", Font="FredokaOne", BackgroundColor3=C.panelDark, BackgroundTransparency=0.15,
                 TextStrokeColor3=C.outline, TextStrokeTransparency=0.1, ZIndex=10)
    round_corner(info)
    stroke(info, C.outline, 3)
    Inst("UIPadding", {"PaddingLeft": (0, 16), "PaddingRight": (0, 16)}, info)
    button(C, th, bar, Name="Continue", LayoutOrder=4, Size=off(170, 56), BackgroundColor3=C.info, Text="✔ Weiter",
           TextSize=22, ZIndex=10)
