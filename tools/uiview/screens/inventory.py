"""Inventar mit gewähltem Dino und Detail-Panel (Windows/Inventory.luau + DinoPanel.luau, UI-Stil-Runde 08.12.2026).

Aufbau wie Inventory.luau (PC): Werkzeug-Leiste (Suche, Sortier-Knopf, "Mehrfach" verkaufen, Anzahl), Filter-Chips
(Seltenheiten, Varianten, Hybride, Favoriten), Plätze-Pille in der Titelleiste, links CardGrid (grosse Karten,
24 pro Seite), rechts DinoPanel (330 breit): Vorschau mit Seltenheits-Verlauf, Name, Marken, Level + XP-Balken,
Stat-Marken, Spezial, Texte, Aktions-Knöpfe (2 Spalten, Verkaufen breit).
"""
from gui import U, off, sc

from screens import hud
from screens.lab import stat_chips

NAME = "inventar"
TITLE = "Inventar – Dino gewählt"
DEVICES = ("pc",)
HUD = True
NOTES = ["Inventar: Beispiel-Inventar (42 Dinos, Seite 1 von 2), gewählt Spinosaurus (Mythisch, Gold, Lv 9, im Team); "
         "Werte auf Lv 9 als Beispiel, Verkaufspreis in Münzen aus Config/Economy. Raster und Panel scrollen (Bild = oberste Position)."]

# Wie SETTINGS in Inventory.luau / DinoPanel.luau
SETTINGS = {"detailWidth": 330, "detailWidthMin": 280, "searchWidth": 200, "toolbarRowHeight": 44, "chipRowHeight": 36}
PANEL = {"previewHeight": 190, "previewHeightCompact": 150, "buttonHeight": 44}
NAV_HEIGHT = 44  # CardGrid.luau

RARITIES = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret"]  # Config/Rarities.list
FLAG = {"inTeam": ("Team", (240, 120, 70)), "companion": ("Pet", (110, 210, 140)), "favorite": ("Fav", (255, 210, 90))}

# Beispiel-Inventar, Sortierung "Seltenheit" (dann Level); Flags wie Kit FLAG_PILLS
INVENTORY = [
    ("TyrannosaurusRex", "Tyrannosaurus rex", "Secret", 12, "None", ["favorite"]),
    ("Brachiosaurus", "Brachiosaurus", "Secret", 4, "None", ["inTeam"]),
    ("Raptorex", "Raptorex", "Secret", 3, "None", []),
    ("Spinosaurus", "Spinosaurus", "Mythic", 9, "Gold", ["inTeam"]),
    ("Giganotosaurus", "Giganotosaurus", "Mythic", 7, "None", []),
    ("Stegosaurus", "Stegosaurus", "Mythic", 6, "None", ["companion"]),
    ("Allosaurus", "Allosaurus", "Mythic", 5, "None", []),
    ("Mammoth", "Mammut", "Mythic", 3, "None", []),
    ("Triceratops", "Triceratops", "Epic", 8, "None", []),
    ("Velociraptor", "Velociraptor", "Epic", 7, "None", ["inTeam"]),
    ("Herrerasaurus", "Herrerasaurus", "Epic", 6, "None", []),
    ("Ankylosaurus", "Ankylosaurus", "Epic", 5, "None", ["companion"]),
    ("Dilophosaurus", "Dilophosaurus", "Epic", 4, "None", []),
    ("Pteranodon", "Pteranodon", "Epic", 2, "Diamond", []),
    ("Parasaurolophus", "Parasaurolophus", "Rare", 6, "None", []),
    ("Pachycephalosaurus", "Pachycephalosaurus", "Rare", 5, "None", []),
    ("Carnotaurus", "Carnotaurus", "Rare", 4, "None", []),
    ("Plateosaurus", "Plateosaurus", "Rare", 2, "None", []),
    ("Iguanodon", "Iguanodon", "Uncommon", 5, "None", []),
    ("Coelophysis", "Coelophysis", "Uncommon", 3, "None", []),
    ("Compsognathus", "Compsognathus", "Common", 4, "None", []),
    ("Gallimimus", "Gallimimus", "Common", 2, "None", []),
    ("Eoraptor", "Eoraptor", "Common", 1, "None", []),
    ("Compsognathus", "Compsognathus", "Common", 1, "None", []),
]
SELECTED = 3  # Index in INVENTORY (Spinosaurus)

# DinoPanel-Inhalt für den gewählten Dino (DinoStats Spinosaurus; Werte auf Lv 9 als Beispiel)
DETAIL = {
    "stats": {"hp": 3192, "attack": 273, "defense": 223, "speed": 106},
    "special": ("Flussjäger-Griff", "3.8",
                "Packt den Gegner mit der langen Schnauze und schüttelt ihn zweimal kräftig."),
    "fact": "Spinosaurus hatte ein grosses Segel auf dem Rücken und eine lange, krokodilartige Schnauze. "
            "Er lebte oft am Wasser und frass viele Fische.",
    "xp": (340, 900),
    "sellPrice": "100'000",  # Economy.coins.sellPrice.Mythic 50'000 × Gold 2 (Münzen)
}


def grid_card(kit, th, parent, entry, order, selected):
    dino_id, name, rarity, level, variant, flags = entry
    return kit.dinoCard(parent=parent, dino={"dinoId": dino_id, "name": name, "rarity": rarity, "variant": variant,
                                             "level": level, "flags": [FLAG[f] for f in flags]},
                        layoutOrder=order, name=f"Card_{order}", selected=selected)


def dino_panel(kit, th, parent, entry, position, size, compact):
    """DinoPanel.new + render(dino) für einen gewählten Dino."""
    dino_id, name, rarity, level, variant, flags = entry
    scroll = kit.new("ScrollingFrame", {"Name": "DinoPanel", "Size": size, "Position": position,
                                        "BackgroundColor3": th.colors.panel, "BackgroundTransparency": 0,
                                        "corner": th.corner.m, "stroke": {"color": th.colors.stroke}, "pad": 10,
                                        "list": {"dir": "V", "gap": 8}}, parent)
    content = kit.new("Frame", {"Name": "Content", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y",
                                "list": {"dir": "V", "gap": 8}}, scroll)
    # Vorschau: Seltenheits-Verlauf (Theme.rarityGradient), Rand in Seltenheitsfarbe, Glanz ab Legendär
    base = th.rarityColor(rarity)
    white = (255, 255, 255)
    top = tuple(int(base[i] + (white[i] - base[i]) * 0.15) for i in range(3))
    dark = th.colors.panelDark
    bottom = tuple(int(dark[i] + (base[i] - dark[i]) * 0.3) for i in range(3))
    preview = kit.new("Frame", {"Name": "Preview", "Size": U(1, 0, 0, PANEL["previewHeightCompact"] if compact else PANEL["previewHeight"]),
                                "LayoutOrder": 1, "BackgroundColor3": white, "BackgroundTransparency": 0,
                                "corner": th.corner.m, "ClipsDescendants": True, "gradient": (top, bottom)}, content)
    glow = th.rarityGlow(rarity) and rarity != "Secret"
    stroke = kit.new("UIStroke", {"ApplyStrokeMode": "Border", "Thickness": th.rarityStroke(rarity),
                                  "Color": white if glow else base}, preview)
    if glow:
        kit.shine(stroke, base)
    kit.dinoViewport(parent=preview, dinoId=dino_id, size=sc(0.95, 0.95), position=sc(0.5, 0.5), anchor=(0.5, 0.5), zIndex=2)

    kit.label(parent=content, name="Name", text=name, textSize=th.textSize.header + 2, title=True, align="Center",
              layoutOrder=2)
    pills = kit.new("Frame", {"Name": "Pills", "Size": U(1, 0, 0, 22), "AutomaticSize": "Y", "LayoutOrder": 3,
                              "list": {"dir": "H", "gap": 5, "va": "Center", "ha": "Center", "wrap": True}}, content)
    kit.pill(pills, th.rarityName(rarity), base)
    if variant != "None":
        kit.pill(pills, th.variantName(variant), th.variantColor(variant), th.colors.textDark)
    if "inTeam" in flags:
        kit.pill(pills, f"{th.emoji('team')} Team", th.colors.accent)
    if "companion" in flags:
        kit.pill(pills, f"{th.emoji('coins')} Pet", th.colors.success)
    if "favorite" in flags:
        kit.pill(pills, f"{th.emoji('star')} Favorit", th.colors.currency)

    level_row = kit.new("Frame", {"Name": "LevelRow", "Size": U(1, 0, 0, 32), "LayoutOrder": 4}, content)
    kit.new("TextLabel", {"Name": "Level", "Size": U(0, 78, 1, 0), "Text": f"Lv {level}", "Font": th.font.title,
                          "TextSize": th.textSize.large + 1, "TextColor3": th.colors.text}, level_row)
    xp, need = DETAIL["xp"]
    kit.progress(parent=level_row, size=U(1, -84, 0, 22), position=U(0, 84, 0.5, -11), value=xp / need,
                 color=th.colors.info, text=f"{xp} / {need} XP")

    stats = kit.new("Frame", {"Name": "Stats", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 6,
                              "list": {"dir": "V", "gap": 4}}, content)
    stat_chips(kit, th, stats, DETAIL["stats"], 1)
    sp_name, sp_power, sp_desc = DETAIL["special"]
    kit.label(parent=stats, text=f"✨ {sp_name} · {sp_power}", textSize=th.textSize.body, title=True, align="Center",
              color=th.statColor("special"), layoutOrder=2)

    texts = kit.new("Frame", {"Name": "Texts", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 7,
                              "list": {"dir": "V", "gap": 6}}, content)
    kit.label(parent=texts, text=sp_desc, textSize=th.textSize.small, color=th.colors.text, layoutOrder=1)
    kit.label(parent=texts, text=DETAIL["fact"], textSize=th.textSize.small, font=getattr(th.font, "light", th.font.regular),
              color=th.colors.textDim, layoutOrder=3)

    buttons = kit.new("Frame", {"Name": "Buttons", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 8,
                                "list": {"dir": "H", "gap": 6, "wrap": True}, "pad": {"t": 4, "b": 4}}, content)
    bh = PANEL["buttonHeight"]

    def action(text, icon, style="secondary", order=0, wide=False):
        kit.button(parent=buttons, text=text, icon=icon, style=style, layoutOrder=order,
                   size=U(1, 0, 0, bh + 2) if wide else U(0.5, -3, 0, bh),
                   textSize=th.textSize.body + 1 if wide else th.textSize.small + 2)

    action("Aus Team", "team", order=1)
    action("Pet", "coins", "success", order=2)
    action("Favorit", "star", order=3)
    action("Sperren", "lock", order=4)
    action("Fossil", "currency", "info", order=5)
    # Münzen-Wirtschaft 08.12.2026: Verkaufspreis in Münzen (sellCurrency = "Coins")
    action(f"Verkaufen · {th.emoji('coins')} {DETAIL['sellPrice']}", "sell", "danger", order=100, wide=True)
    return scroll


def build(ctx):
    kit, th = ctx.kit, ctx.th
    compact = kit.isCompact()
    hud.window_open(ctx)
    win = kit.window(title="Inventar", icon="inventory", name="Inventory")
    content = win["content"]
    row_h = SETTINGS["toolbarRowHeight"]
    toolbar_h = row_h + 6 + SETTINGS["chipRowHeight"]

    toolbar = kit.new("Frame", {"Name": "Toolbar", "Size": U(1, 0, 0, toolbar_h), "list": {"dir": "V", "gap": 6}}, content)
    row1 = kit.new("Frame", {"Name": "Row1", "Size": U(1, 0, 0, row_h), "LayoutOrder": 1,
                             "list": {"dir": "H", "gap": 8, "va": "Center"}}, toolbar)
    kit.textBox(parent=row1, placeholder="🔍 Suchen ...", size=off(150 if compact else SETTINGS["searchWidth"], row_h),
                layoutOrder=1)
    kit.button(parent=row1, text="🔃 Seltenheit", width=136 if compact else 160, height=row_h, layoutOrder=2,
               textSize=th.textSize.body)
    kit.button(parent=row1, text="Mehrfach", icon="sell", style="danger", width=130 if compact else 150, height=row_h,
               layoutOrder=3, textSize=th.textSize.body)
    kit.new("TextLabel", {"Name": "Count", "Size": off(110, row_h), "LayoutOrder": 4, "Text": "42 Dinos",
                          "Font": th.font.title, "TextColor3": th.colors.textDim, "TextSize": th.textSize.body}, row1)
    kit.statPill(parent=win["headerRight"], name="Slots", icon="inventory", color=th.colors.info, text="42 / 60",
                 width=120 if compact else 140, height=36)

    chips = kit.new("ScrollingFrame", {"Name": "Chips", "Size": U(1, 0, 0, SETTINGS["chipRowHeight"]), "LayoutOrder": 2,
                                       "list": {"dir": "H", "gap": 6, "va": "Center"}, "pad": {"l": 2, "r": 2}}, toolbar)
    ch = SETTINGS["chipRowHeight"] - 4
    for i, rid in enumerate(RARITIES):
        kit.chip(parent=chips, text=th.rarityName(rid), color=th.rarityColor(rid), height=ch, layoutOrder=i + 1,
                 selected=rid == "Mythic")
    kit.chip(parent=chips, text="✨ Varianten", color=th.colors.warning, height=ch, layoutOrder=20)
    kit.chip(parent=chips, text=f"{th.emoji('dna')} Hybride", color=th.colors.info, height=ch, layoutOrder=21)
    kit.chip(parent=chips, text=f"{th.emoji('star')} Favoriten", color=th.colors.currency, height=ch, layoutOrder=22)

    body = kit.new("Frame", {"Name": "Body", "Position": off(0, toolbar_h + 8), "Size": U(1, 0, 1, -(toolbar_h + 8))}, content)
    vw = kit.viewport()[0]
    detail_w = max(SETTINGS["detailWidthMin"], min(SETTINGS["detailWidth"], int(vw * 0.3)))

    grid = kit.new("Frame", {"Name": "CardGrid", "Size": U(1, -(detail_w + 10), 1, 0)}, body)
    scroll = kit.new("ScrollingFrame", {"Name": "Scroll", "Size": U(1, 0, 1, -NAV_HEIGHT - 4),
                                        "grid": {"cell": (th.sizes.cardWidth, th.sizes.cardHeight), "gap": th.spacing.s},
                                        "pad": {"l": 5, "r": 8, "t": 5, "b": 5}}, grid)
    for i, entry in enumerate(INVENTORY):
        grid_card(kit, th, scroll, entry, i + 1, i == SELECTED)
    nav = kit.new("Frame", {"Name": "Nav", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, NAV_HEIGHT),
                            "list": {"dir": "H", "gap": th.spacing.m, "ha": "Center", "va": "Center"}}, grid)
    kit.button(parent=nav, text="<", width=64, height=40, textSize=th.textSize.large, layoutOrder=1, enabled=False)
    kit.new("TextLabel", {"Name": "PageLabel", "LayoutOrder": 2, "Size": off(90, 40), "Text": "1 / 2",
                          "Font": th.font.title, "TextSize": th.textSize.large, "TextXAlignment": "Center",
                          "textStroke": {"color": th.colors.outline}}, nav)
    kit.button(parent=nav, text=">", width=64, height=40, textSize=th.textSize.large, layoutOrder=3)

    dino_panel(kit, th, body, INVENTORY[SELECTED], U(1, -detail_w, 0, 0), U(0, detail_w, 1, 0), compact)
