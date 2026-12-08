"""DNA-Labor mit Fusions-Vorschau (src/client/Controllers/MenuController/Windows/Lab.luau, UI-Stil-Runde 08.12.2026).

Aufbau wie Lab.luau: links Suchzeile + CardGrid (kleine Karten, 24 pro Seite, Seiten-Leiste), rechts die
"Bühne" (Eltern A + B, Pfeil, Ergebnis-Karte, Stat-Marken, Stärke, Spezial, Vergleich, Verbrauch) und die feste
Leiste unten (Kosten-Pille, Guthaben, Knopf "Fusion!"). Beispiel: Tyrannosaurus rex + Triceratops -> Rexatops.
"""
from gui import U, off, sc

from screens import hud

NAME = "labor"
TITLE = "DNA-Labor – Fusions-Vorschau"
DEVICES = ("pc",)
HUD = True
NOTES = ["Labor: Rexatops-Werte aus Data/HybridStats (Secret, Lv 1), Kosten 2'500 = Economy.fusionCostByRarity.Secret; "
         "Vergleich/Kampfwert und Inventar als Beispielwerte. Rechte Spalte scrollt (Bild = oberste Position)."]

# Wie SETTINGS in Lab.luau
SETTINGS = {
    "searchWidth": 190,
    "leftWidthCompact": 0.46,
    "leftWidth": 0.5,
    "parentCard": (132, 168),
    "parentCardCompact": (96, 122),
    "resultCard": (148, 188),
    "resultCardCompact": (104, 132),
    "footerHeight": 68,
    "footerHeightCompact": 58,
}
# CardGrid.luau
NAV_HEIGHT = 44
# DinoPanel.luau SETTINGS.chipHeight, DinoInfo.statOrder / statIcons
CHIP_HEIGHT = 30
STAT_ORDER = ("hp", "attack", "defense", "speed")
STAT_ICONS = {"hp": "❤️", "attack": "⚔️", "defense": "🛡️", "speed": "💨"}

TEAM_FLAG = ("Team", (240, 120, 70))

# Beispiel-Inventar, sortiert wie handle.refreshList (Hybride zuletzt, dann Seltenheit, dann Level)
INVENTORY = [
    {"dinoId": "TyrannosaurusRex", "name": "Tyrannosaurus rex", "rarity": "Secret", "level": 12, "selected": True},
    {"dinoId": "Brachiosaurus", "name": "Brachiosaurus", "rarity": "Secret", "level": 4, "flags": [TEAM_FLAG]},
    {"dinoId": "Spinosaurus", "name": "Spinosaurus", "rarity": "Mythic", "level": 9, "variant": "Gold"},
    {"dinoId": "Stegosaurus", "name": "Stegosaurus", "rarity": "Mythic", "level": 6},
    {"dinoId": "Mammoth", "name": "Mammut", "rarity": "Mythic", "level": 3},
    {"dinoId": "Triceratops", "name": "Triceratops", "rarity": "Epic", "level": 8, "selected": True},
    {"dinoId": "Velociraptor", "name": "Velociraptor", "rarity": "Epic", "level": 7, "flags": [TEAM_FLAG]},
    {"dinoId": "Ankylosaurus", "name": "Ankylosaurus", "rarity": "Epic", "level": 5},
    {"dinoId": "Pteranodon", "name": "Pteranodon", "rarity": "Epic", "level": 2, "variant": "Diamond"},
    {"dinoId": "Parasaurolophus", "name": "Parasaurolophus", "rarity": "Rare", "level": 6},
    {"dinoId": "Carnotaurus", "name": "Carnotaurus", "rarity": "Rare", "level": 4},
    {"dinoId": "Iguanodon", "name": "Iguanodon", "rarity": "Uncommon", "level": 5},
    {"dinoId": "Coelophysis", "name": "Coelophysis", "rarity": "Uncommon", "level": 3},
    {"dinoId": "Compsognathus", "name": "Compsognathus", "rarity": "Common", "level": 4},
    {"dinoId": "Gallimimus", "name": "Gallimimus", "rarity": "Common", "level": 2},
    {"dinoId": "Eoraptor", "name": "Eoraptor", "rarity": "Common", "level": 1},
    {"dinoId": "Raptorex", "name": "Raptorex", "rarity": "Secret", "level": 3, "dimmed": True},  # Hybrid: abgedunkelt
]
PAGES = 2

# Vorschau (Lab.Preview), Werte aus Data/HybridStats und Config/Hybrids
PREVIEW = {
    "parents": ("TyrannosaurusRex", "Triceratops"),
    "hybrid": {"dinoId": "Rexatops", "name": "Rexatops", "rarity": "Secret", "level": 1},
    "stats": {"hp": 3660, "attack": 225, "defense": 210, "speed": 107},
    "strength": "erster Angriff doppelt, starker Biss",
    "special": ("Hornbiss-Ansturm", "Stürmt mit den Hörnern voran und beisst dann mit voller Kraft zu."),
    "comparison": "Der Hybrid ist ×1,4 so stark wie Tyrannosaurus rex.",
    "rating": "Kampfwert: Tyrannosaurus rex (Lv 12) 14'820 · Triceratops (Lv 8) 6'310  ->  Rexatops (Lv 1) 20'992",
    "consumes": "Verbraucht werden Tyrannosaurus rex und Triceratops sowie 2'500 Fossilien.",
    "warning": "Tyrannosaurus rex (Secret) wird verbraucht und ist danach weg.",
    "cost": "2'500",
    "balance": "12'345",
}


def stat_chips(kit, th, parent, stats, order):
    """DinoPanel.statChips: Reihe runder Marken (Icon + Zahl in Stat-Farbe), zentriert."""
    row = kit.new("Frame", {"Name": "StatChips", "Size": U(1, 0, 0, CHIP_HEIGHT), "AutomaticSize": "Y", "LayoutOrder": order,
                            "list": {"dir": "H", "gap": 6, "wrap": True, "ha": "Center"}}, parent)
    for i, stat in enumerate(STAT_ORDER):
        chip = kit.new("Frame", {"Name": "Stat_" + stat, "Size": off(0, CHIP_HEIGHT), "AutomaticSize": "X", "LayoutOrder": i + 1,
                                 "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0,
                                 "corner": th.corner.round, "stroke": {"color": th.colors.outline, "thickness": 1.5},
                                 "pad": {"l": 6, "r": 10}, "list": {"dir": "H", "gap": 4, "va": "Center"}}, row)
        kit.icon(parent=chip, emoji=STAT_ICONS[stat], size=CHIP_HEIGHT - 8, layoutOrder=1)
        kit.new("TextLabel", {"Name": "Value", "Size": off(0, CHIP_HEIGHT), "AutomaticSize": "X", "LayoutOrder": 2,
                              "Text": f"{stats[stat]:,}".replace(",", "'"), "Font": th.font.title,
                              "TextSize": th.textSize.body + 1, "TextColor3": th.statColor(stat)}, chip)
    return row


def build(ctx):
    kit, th = ctx.kit, ctx.th
    compact = kit.isCompact()
    hud.window_open(ctx)
    win = kit.window(title="DNA-Labor", icon="lab", name="Lab")
    content = win["content"]
    left_width = SETTINGS["leftWidthCompact"] if compact else SETTINGS["leftWidth"]
    search_w = 130 if compact else SETTINGS["searchWidth"]

    # ---- links: Suchzeile + CardGrid
    search_row = kit.new("Frame", {"Name": "SearchRow", "Size": U(left_width, -6, 0, 40),
                                   "list": {"dir": "H", "gap": 8, "va": "Center"}}, content)
    kit.textBox(parent=search_row, placeholder="🔍 Suchen ...", size=off(search_w, 40))
    kit.label(parent=search_row, text=f"{th.emoji('dna')} 2 Dinos wählen", textSize=th.textSize.small + 1, bold=True,
              color=th.colors.textDim, wrap=False, truncate=True, layoutOrder=2, size=U(1, -(search_w + 8), 0, 40))

    grid = kit.new("Frame", {"Name": "CardGrid", "Position": off(0, 46), "Size": U(left_width, -6, 1, -46)}, content)
    scroll = kit.new("ScrollingFrame", {"Name": "Scroll", "Size": U(1, 0, 1, -NAV_HEIGHT - 4),
                                        "grid": {"cell": (th.sizes.cardWidthSmall, th.sizes.cardHeightSmall),
                                                 "gap": th.spacing.s},
                                        "pad": {"l": 5, "r": 8, "t": 5, "b": 5}}, grid)
    for i, d in enumerate(INVENTORY):
        kit.dinoCard(parent=scroll, dino={"dinoId": d["dinoId"], "name": d["name"], "rarity": d["rarity"],
                                          "variant": d.get("variant", "None"), "level": d["level"],
                                          "flags": d.get("flags")},
                     small=True, layoutOrder=i + 1, name="Card_" + d["dinoId"], selected=d.get("selected", False),
                     dimmed=d.get("dimmed", False))
    nav = kit.new("Frame", {"Name": "Nav", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, NAV_HEIGHT),
                            "list": {"dir": "H", "gap": th.spacing.m, "ha": "Center", "va": "Center"}}, grid)
    kit.button(parent=nav, text="<", width=64, height=40, textSize=th.textSize.large, layoutOrder=1, enabled=False)
    kit.new("TextLabel", {"Name": "PageLabel", "LayoutOrder": 2, "Size": off(90, 40), "Text": f"1 / {PAGES}",
                          "Font": th.font.title, "TextSize": th.textSize.large, "TextXAlignment": "Center",
                          "textStroke": {"color": th.colors.outline}}, nav)
    kit.button(parent=nav, text=">", width=64, height=40, textSize=th.textSize.large, layoutOrder=3)

    # ---- rechts: Bühne
    footer_h = SETTINGS["footerHeightCompact"] if compact else SETTINGS["footerHeight"]
    stage = kit.new("Frame", {"Name": "Stage", "AnchorPoint": (1, 0), "Position": sc(1, 0), "Size": U(1 - left_width, -6, 1, 0),
                              "BackgroundColor3": th.colors.panel, "BackgroundTransparency": 0, "corner": th.corner.m,
                              "stroke": {"color": th.colors.stroke}}, content)
    right = kit.new("ScrollingFrame", {"Name": "Right", "Size": U(1, 0, 1, -footer_h),
                                       "pad": {"l": 10, "r": 10, "t": 12, "b": 10},
                                       "list": {"dir": "V", "gap": 8, "ha": "Center"}}, stage)
    pw, ph = SETTINGS["parentCardCompact"] if compact else SETTINGS["parentCard"]
    rw, rh = SETTINGS["resultCardCompact"] if compact else SETTINGS["resultCard"]
    order = [0]

    def next_order():
        order[0] += 1
        return order[0]

    parents = kit.new("Frame", {"Name": "Parents", "Size": U(1, 0, 0, ph + 10), "LayoutOrder": next_order(),
                                "list": {"dir": "H", "gap": 10, "ha": "Center", "va": "Center"}}, right)
    by_id = {d["dinoId"]: d for d in INVENTORY}

    def parent_slot(index, lo):
        d = by_id[PREVIEW["parents"][index - 1]]
        holder = kit.new("Frame", {"Name": f"Parent{index}", "Size": off(pw, ph), "LayoutOrder": lo}, parents)
        kit.dinoCard(parent=holder, dino={"dinoId": d["dinoId"], "name": d["name"], "rarity": d["rarity"],
                                          "variant": d.get("variant", "None"), "level": d["level"]},
                     small=compact, width=pw, height=ph, showFlags=False)
        kit.new("TextLabel", {"Name": "Remove", "AnchorPoint": (1, 0), "Position": U(1, 6, 0, -6), "Size": off(26, 26),
                              "BackgroundColor3": th.colors.danger, "BackgroundTransparency": 0, "Text": "X",
                              "TextSize": th.textSize.body, "Font": th.font.title, "TextXAlignment": "Center",
                              "ZIndex": 12, "corner": th.corner.round,
                              "stroke": {"color": th.colors.outline, "thickness": 2}}, holder)

    parent_slot(1, 1)
    kit.new("TextLabel", {"Name": "Plus", "LayoutOrder": 2, "Size": off(40, ph), "Text": "+", "Font": th.font.title,
                          "TextSize": th.textSize.huge + 6, "TextColor3": th.colors.accent, "TextXAlignment": "Center"}, parents)
    parent_slot(2, 3)

    kit.new("TextLabel", {"Name": "Arrow", "LayoutOrder": next_order(), "Size": U(1, 0, 0, 20 if compact else 28), "Text": "▼",
                          "Font": th.font.title, "TextSize": th.textSize.large if compact else th.textSize.title,
                          "TextColor3": th.colors.accent, "TextXAlignment": "Center"}, right)
    result_row = kit.new("Frame", {"Name": "ResultRow", "Size": U(1, 0, 0, rh + 10), "LayoutOrder": next_order(),
                                   "list": {"dir": "H", "ha": "Center", "va": "Center"}}, right)
    holder = kit.new("Frame", {"Name": "Result", "Size": off(rw, rh), "LayoutOrder": 1}, result_row)
    hy = PREVIEW["hybrid"]
    kit.dinoCard(parent=holder, dino={"dinoId": hy["dinoId"], "name": hy["name"], "rarity": hy["rarity"],
                                      "variant": "None", "level": hy["level"]},
                 small=compact, width=rw, height=rh, showFlags=False)
    # hybrid.firstTime: "NEU!"-Pille oben mittig
    badge = kit.pill(holder, "NEU!", th.colors.luck)
    badge["AnchorPoint"] = (0.5, 0.5)
    badge["Position"] = U(0.5, 0, 0, 0)
    badge["ZIndex"] = 12

    stat_chips(kit, th, right, PREVIEW["stats"], next_order())
    kit.label(parent=right, text=PREVIEW["strength"], textSize=th.textSize.small + 1, bold=True, align="Center",
              color=th.colors.text, layoutOrder=next_order())
    name, desc = PREVIEW["special"]
    kit.label(parent=right, text=f"✨ {name}: {desc}", textSize=th.textSize.small, color=th.statColor("special"),
              layoutOrder=next_order())
    kit.label(parent=right, text=PREVIEW["comparison"], textSize=th.textSize.small + 1, color=th.colors.success, bold=True,
              align="Center", layoutOrder=next_order())
    kit.label(parent=right, text=PREVIEW["rating"], textSize=th.textSize.small, color=th.colors.textDim,
              layoutOrder=next_order())
    kit.label(parent=right, text=PREVIEW["consumes"], textSize=th.textSize.small, color=th.colors.textDim, align="Center",
              layoutOrder=next_order())
    kit.label(parent=right, text="⚠ " + PREVIEW["warning"], textSize=th.textSize.small + 1, color=th.colors.danger, bold=True,
              layoutOrder=next_order())

    # ---- feste Leiste unten
    footer = kit.new("Frame", {"Name": "Footer", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, footer_h),
                               "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0, "corner": th.corner.m,
                               "stroke": {"color": th.colors.stroke},
                               "list": {"dir": "H", "gap": 10, "ha": "Center", "va": "Center"},
                               "pad": {"l": 12, "r": 10}}, stage)
    kit.statPill(parent=footer, name="Cost", icon="currency", color=th.colors.currency, text=PREVIEW["cost"],
                 width=124 if compact else 150, height=42 if compact else 48, layoutOrder=1)
    kit.new("TextLabel", {"Name": "Have", "Size": off(80 if compact else 96, 44), "LayoutOrder": 2,
                          "Text": f"Du hast\n{th.emoji('currency')} {PREVIEW['balance']}", "TextSize": th.textSize.small,
                          "Font": th.font.bold, "TextColor3": th.colors.textDim, "TextWrapped": True,
                          "TextXAlignment": "Center"}, footer)
    kit.button(parent=footer, name="Fuse", text=f"{th.emoji('dna')} Fusion!", style="primary",
               width=140 if compact else 170, height=46 if compact else 52,
               textSize=th.textSize.large if compact else th.textSize.header, layoutOrder=3)
