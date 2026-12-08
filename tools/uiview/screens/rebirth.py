"""Rebirth-Fenster (src/client/Controllers/MenuController/Windows/Rebirth.luau, UI-Stil-Runde 08.12.2026, Runde 2).

Aufbau wie Rebirth.luau: Fenster 1000x640 (Farbe rebirth), Liste mit Übersicht (grosse Zahlen: Rebirths, Faktor jetzt
-> danach, Deckel danach; Glück-Balken; Siege/Züge), zwei Spalten (Handy: untereinander, Verlust zuerst):
links Bedingungen (Haken + Balken, Preis) und Welten (4 Welten x 3 Etappen), rechts Verlust (rot), Briefkasten,
"Das bleibt", "Das bekommst du". Unten feste Leiste mit Status und grossem Rebirth-Knopf.
Beispiel: 2 Rebirths, Preis erfüllt, Welt und Deckel noch offen -> Knopf gesperrt.
"""
from gui import U, off, sc

from screens import hud

NAME = "rebirth"
TITLE = "Rebirth – 2 Rebirths, Bedingungen teils erfüllt"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Rebirth: Zahlen aus Config/Rebirth, Luck, Worlds für 2 Rebirths gerechnet (Faktor ×1,56 -> ×1,95, Deckel 2'160 -> "
         "2'592, Preis 280, Schwellen gerundet); Texte aus Config/Rebirth.texts. Liste scrollt (Bild = oberste Position)."]

# Wie SETTINGS in Rebirth.luau
SETTINGS = {
    "width": 1000, "height": 640, "columnGap": 12, "barHeight": 72, "barHeightCompact": 62,
    "buttonWidth": 300, "buttonWidthCompact": 270, "stageRowHeight": 44, "worldNameWidth": 84, "stageGap": 6,
}

# Config/Rebirth.texts
TEXTS = {
    "confirmWarning": "ALLE deine Dinos sind danach weg. Das kann nicht rückgängig gemacht werden.",
    "loses": ["ALLE Dinos: Inventar, Team, Pets und Park", "Auch gekaufte, Secret- und geschützte Dinos",
              "Alle Level deiner Dinos", "Alle Münzen (Fossilien bleiben)", "Erspieltes Glück aus Siegen und Zügen",
              "Deine Siegesserie", "Die Welten: du startest wieder in Trias I"],
    "keeps": ["Lexikon (alle gefundenen Dinos und Varianten)", "Deine Traits (Rebirth-Boni, für immer)",
              "Fossilien (minus Preis)", "Trophäen und Fossil-Trophäen",
              "Gamepässe, Tränke und Saison-Pass", "Auto-Ziehen aus der Spielzeit (einmal freigeschaltet)",
              "Statistiken und Bestenlisten", "Inventar- und Pet-Plätze (ab Rebirth 10: 1 Pet-Platz mehr)",
              "Briefkasten: Dinos darin holst du nach dem Rebirth ab",
              "Gratis-Dinos aus der Spielzeit, die du noch hast: kommen einmal zurück (Briefkasten)"],
    "gains": ["Rebirth-Faktor ×1,95 auf dein ganzes Glück, für immer", "Höherer Glück-Deckel: 2'592",
              "Trophäe und Platz in der Bestenliste \"Rebirths\"", "1 Trait aus 3 zur Wahl, bleibt für immer"],
    "mailboxHint": "Dinos im Briefkasten bleiben erhalten. Hol sie nach dem Rebirth ab.",
}
# Welle D 08.12.2026: Config/Traits.texts
TRAIT_TEXTS = {
    "pendingHint": "Du hast einen Trait zur Wahl offen. Erst danach geht der nächste Rebirth.",
    "pendingButton": "Trait wählen",
    "ownedTitle": "Deine Traits",
    "ownedEmpty": "Noch keine Traits. Beim nächsten Rebirth wählst du deinen ersten.",
    "cappedText": "(Höchstwert)",
}

# Beispiel-Zustand (State "rebirth")
STATE = {
    "count": 2, "factorText": "×1,56", "nextFactorText": "×1,95", "nextCapText": "2'592",
    "earned": 1640, "cap": 2160, "earnedText": "1'640", "capText": "2'160", "luckWins": 1, "luckDraws": 64,
    "conditions": [
        {"id": "world", "label": "Eiszeit III offen", "text": "2'564 / 3'210 Glück", "met": False, "progress": 0.80},
        {"id": "cap", "label": "Glück-Deckel erreicht", "text": "1'640 / 2'160 Glück (aus Siegen und Zügen)", "met": False,
         "progress": 0.76},
        {"id": "price", "label": "280 Fossilien", "text": "280 / 12'345", "met": True, "progress": 1.0},
    ],
    "priceText": "280", "currencyText": "12'345",
    "worldLuckText": "2'564",
    # Schwellen = share × capFor(2) × Faktor(2) = share × 3'375 (gerundet)
    "worlds": {
        "Trias": [(True, 0), (True, 200), (True, 410)],
        "Jura": [(True, 680), (True, 950), (True, 1220)],
        "Kreide": [(True, 1520), (True, 1860), (True, 2190)],
        "Eiszeit": [(False, 2570), (False, 2900), (False, 3210)],
    },
    "nextWorld": ("Eiszeit", 1),
    "nextWorldText": "Nächste Etappe: Eiszeit I ab 2'570 Glück",
    "dinoCount": 42, "coins": 2480, "coinsText": "2'480", "mailboxDinos": 2,
    "giftHint": "1 Gratis-Dino(s) aus der Spielzeit gehen zurück in den Briefkasten.",
    "buttonLabel": "Rebirth jetzt (×1,95)", "canRebirth": False,
    # Welle D 08.12.2026: Traits (seltenste zuerst) und offenes Angebot
    "traitPending": True,
    "traitTotal": 2,
    "traits": [
        {"id": "LuckGold", "tier": "Epic", "tierName": "Episch", "name": "Goldgräber", "stacks": 1,
         "text": "+8 % Chance auf Gold (relativ)", "capped": False},
        {"id": "Species_Triceratops", "tier": "Common", "tierName": "Gewöhnlich", "name": "Dino-Bonus: Triceratops",
         "stacks": 1, "text": "+12 % HP für Triceratops", "capped": False},
    ],
}
WORLD_ORDER = ["Trias", "Jura", "Kreide", "Eiszeit"]
ROMAN = ["I", "II", "III"]


def fmt_int(n):
    return f"{int(n):,}".replace(",", "'")


def build(ctx):
    kit, th = ctx.kit, ctx.th
    C = th.colors
    compact = kit.isCompact()
    hud.window_open(ctx)
    st = STATE
    win = kit.window(title="Rebirth", icon="rebirth", color=C.rebirth, name="Rebirth", width=SETTINGS["width"],
                     height=SETTINGS["height"])
    bar_h = SETTINGS["barHeightCompact"] if compact else SETTINGS["barHeight"]
    scroll = kit.scrollList(parent=win["content"], name="Body", size=U(1, 0, 1, -(bar_h + 8)), gap=10,
                            pad={"r": 10, "b": 6})

    def panel(parent, order, name, color=None, stroke=None, thickness=1.5, gap=6):
        return kit.new("Frame", {"Name": name, "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": order,
                                 "BackgroundColor3": color or C.panel, "BackgroundTransparency": 0, "corner": th.corner.m,
                                 "stroke": {"color": stroke, "thickness": thickness} if stroke else None,
                                 "pad": th.spacing.m, "list": {"dir": "V", "gap": gap}}, parent)

    def title(parent, text, order, color=None):
        return kit.label(parent=parent, text=text, textSize=th.textSize.large, title=True, color=color or C.text,
                         layoutOrder=order)

    def line(parent, text, order, color=None, bold=False, size=None):
        return kit.label(parent=parent, text=text, textSize=size or th.textSize.body - 1, bold=bold, color=color or C.text,
                         layoutOrder=order)

    def big_number(parent, order, value, caption, color):
        font = getattr(th.font, "number", th.font.title)
        size = th.textSize.title + 4 if compact else th.textSize.huge
        box = kit.new("Frame", {"Name": f"Big{order}", "Size": off(0, 0), "AutomaticSize": "XY", "LayoutOrder": order,
                                "list": {"dir": "V", "gap": 0, "ha": "Center"}}, parent)
        kit.new("TextLabel", {"Name": "Value", "Size": off(0, 40 if compact else 50), "AutomaticSize": "X", "LayoutOrder": 1,
                              "Text": value, "Font": font, "TextSize": size, "TextColor3": color,
                              "textStroke": {"color": C.outline, "thickness": 2.5}}, box)
        kit.new("TextLabel", {"Name": "Caption", "Size": off(0, 18), "AutomaticSize": "X", "LayoutOrder": 2, "Text": caption,
                              "Font": th.font.bold, "TextSize": th.textSize.small, "TextColor3": C.textDim}, box)

    # ---- 1. Übersicht
    summary = panel(scroll, 1, "Summary", C.panelDark, C.rebirth, th.strokeWidth.card, gap=8)
    big_row = kit.new("Frame", {"Name": "BigNumbers", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 1,
                                "list": {"dir": "H", "gap": 14 if compact else 28, "ha": "Center", "va": "Center",
                                         "wrap": True}}, summary)
    big_number(big_row, 1, f"{th.emoji('rebirth')} {st['count']}", "Rebirths", C.rebirth)
    big_number(big_row, 2, st["factorText"], "Faktor jetzt", C.text)
    kit.new("TextLabel", {"Name": "Arrow", "Size": off(36, 40 if compact else 50), "LayoutOrder": 3, "Text": "→",
                          "Font": th.font.title, "TextSize": th.textSize.title, "TextColor3": C.accent,
                          "TextXAlignment": "Center"}, big_row)
    big_number(big_row, 4, st["nextFactorText"], "danach", C.success)
    big_number(big_row, 5, f"{th.emoji('luck')} {st['nextCapText']}", "Deckel danach", C.luck)
    kit.progress(parent=summary, layoutOrder=4, height=26, value=st["earned"] / st["cap"], color=C.luck,
                 text=f"{th.emoji('luck')} {st['earnedText']} / {st['capText']}")
    kit.label(parent=summary, text=f"{th.emoji('battle')} {st['luckWins']}  ·  {th.emoji('draw')} {st['luckDraws']}",
              textSize=th.textSize.small + 1, bold=True, color=C.textDim, align="Center", layoutOrder=5)

    # ---- Welle D: offenes Trait-Angebot
    if st.get("traitPending"):
        pending = panel(scroll, 2, "TraitPending", C.panelDark, C.accent, th.strokeWidth.card, gap=6)
        prow = kit.new("Frame", {"Name": "Row", "Size": U(1, 0, 0, 44 if compact else 50), "LayoutOrder": 1}, pending)
        pick_w = 190 if compact else 230
        hint = kit.new("TextLabel", {"Name": "Hint", "Size": U(1, -(pick_w + 12), 1, 0),
                                     "Text": f"{th.emoji('star')} {TRAIT_TEXTS['pendingHint']}", "Font": th.font.bold,
                                     "TextSize": th.textSize.body, "TextScaled": True, "TextWrapped": True,
                                     "TextColor3": C.accent}, prow)
        kit.new("UITextSizeConstraint", {"MaxTextSize": th.textSize.body, "MinTextSize": 10}, hint)
        kit.button(parent=prow, name="PickTrait", text=f"{th.emoji('star')} {TRAIT_TEXTS['pendingButton']}", style="primary",
                   width=pick_w, height=42 if compact else 48, anchor=(1, 0.5), position=U(1, 0, 0.5, 0),
                   textSize=th.textSize.body + 1 if compact else th.textSize.large)

    # ---- 2. Spalten
    gap = SETTINGS["columnGap"]
    columns = kit.new("Frame", {"Name": "Columns", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 3,
                                "list": {"dir": "V" if compact else "H", "gap": gap}}, scroll)
    col_size = U(1, 0, 0, 0) if compact else U(0.5, -gap / 2, 0, 0)
    left = kit.new("Frame", {"Name": "Left", "Size": col_size, "AutomaticSize": "Y", "LayoutOrder": 2 if compact else 1,
                             "list": {"dir": "V", "gap": 10}}, columns)
    right = kit.new("Frame", {"Name": "Right", "Size": col_size, "AutomaticSize": "Y", "LayoutOrder": 1 if compact else 2,
                              "list": {"dir": "V", "gap": 10}}, columns)

    # Links: Bedingungen
    cond_panel = panel(left, 1, "Conditions", gap=8)
    title(cond_panel, f"{th.emoji('check')} Bedingungen", 1)
    for i, cond in enumerate(st["conditions"]):
        met = cond["met"]
        row = kit.new("Frame", {"Name": "Condition_" + cond["id"], "Size": U(1, 0, 0, 0), "AutomaticSize": "Y",
                                "LayoutOrder": i + 2, "list": {"dir": "V", "gap": 4}}, cond_panel)
        top = kit.new("Frame", {"Size": U(1, 0, 0, 28), "LayoutOrder": 1}, row)
        kit.new("TextLabel", {"Name": "Check", "Size": off(28, 28), "BackgroundColor3": C.success if met else C.panelDark,
                              "BackgroundTransparency": 0, "Text": th.emoji("check") if met else "", "Font": th.font.title,
                              "TextSize": th.textSize.body, "TextXAlignment": "Center", "corner": th.corner.round,
                              "stroke": {"color": C.outline, "thickness": th.strokeWidth.thin}}, top)
        kit.new("TextLabel", {"Position": off(36, 0), "Size": U(0.55, -36, 1, 0), "Text": cond["label"], "Font": th.font.bold,
                              "TextSize": th.textSize.body, "TextColor3": C.text if met else C.textDim,
                              "TextTruncate": "AtEnd"}, top)
        val = kit.new("TextLabel", {"AnchorPoint": (1, 0), "Position": sc(1, 0), "Size": U(0.45, 0, 1, 0), "Text": cond["text"],
                                    "TextSize": th.textSize.small + 1, "TextScaled": True, "Font": th.font.title,
                                    "TextColor3": C.success if met else C.text, "TextXAlignment": "Right"}, top)
        kit.new("UITextSizeConstraint", {"MaxTextSize": th.textSize.small + 1, "MinTextSize": 9}, val)
        kit.progress(parent=row, height=14, layoutOrder=2, value=cond["progress"], color=C.success if met else C.info)
    line(cond_panel, f"{th.emoji('currency')} Preis {st['priceText']}  ·  Du hast {st['currencyText']}", 50, C.currency, True,
         th.textSize.small + 1)

    # Links: Welten
    worlds = panel(left, 2, "Worlds", gap=4)
    title(worlds, "🌍 Welten", 1)
    line(worlds, f"{th.emoji('luck')} Welten-Glück: {st['worldLuckText']}", 2, C.luck, True)
    sg = SETTINGS["stageGap"]
    for wi, world in enumerate(WORLD_ORDER):
        stages = st["worlds"][world]
        any_open = any(u for u, _ in stages)
        row = kit.new("Frame", {"Name": "World_" + world, "Size": U(1, 0, 0, SETTINGS["stageRowHeight"]),
                                "LayoutOrder": wi + 3}, worlds)
        kit.new("TextLabel", {"Size": U(0, SETTINGS["worldNameWidth"] - 6, 1, 0), "Text": world, "Font": th.font.title,
                              "TextSize": th.textSize.body, "TextColor3": C.text if any_open else C.textDim,
                              "TextTruncate": "AtEnd"}, row)
        cells = kit.new("Frame", {"Name": "Stages", "Position": off(SETTINGS["worldNameWidth"], 0),
                                  "Size": U(1, -SETTINGS["worldNameWidth"], 1, 0), "list": {"dir": "H", "gap": sg}}, row)
        for si, (unlocked, threshold) in enumerate(stages):
            is_next = st["nextWorld"] == (world, si + 1)
            stroke = ({"color": C.luck, "thickness": th.strokeWidth.button} if is_next else
                      {"color": C.success, "thickness": th.strokeWidth.thin} if unlocked else {"color": C.stroke, "thickness": 1.5})
            cell = kit.new("Frame", {"Name": f"Stage_{world}_{si + 1}", "Size": U(1 / 3, -sg * 2 / 3, 1, 0), "LayoutOrder": si + 1,
                                     "BackgroundColor3": C.panelLight if unlocked else C.slotEmpty, "BackgroundTransparency": 0,
                                     "corner": th.corner.s, "stroke": stroke}, cells)
            kit.new("TextLabel", {"Name": "Roman", "Position": off(0, 2), "Size": U(1, 0, 0, 18), "Text": ROMAN[si],
                                  "Font": th.font.title, "TextSize": th.textSize.body,
                                  "TextColor3": C.text if unlocked else C.textDim, "TextXAlignment": "Center"}, cell)
            status = kit.new("TextLabel", {"Name": "Status", "Position": off(3, 20), "Size": U(1, -6, 1, -22),
                                           "Text": f"{th.emoji('check')} Offen" if unlocked else f"{th.emoji('lock')} {fmt_int(threshold)}",
                                           "Font": th.font.bold, "TextSize": th.textSize.tiny + 1, "TextScaled": True,
                                           "TextColor3": C.text if unlocked else (C.luck if is_next else C.textDim),
                                           "TextXAlignment": "Center"}, cell)
            kit.new("UITextSizeConstraint", {"MaxTextSize": th.textSize.tiny + 1, "MinTextSize": 8}, status)
    line(worlds, st["nextWorldText"], 40, C.textDim, False, th.textSize.small + 1)

    # Links: Deine Traits (Welle D)
    owned = st.get("traits") or []
    tp = panel(left, 3, "Traits", C.panel, C.rebirth, th.strokeWidth.thin, gap=5)
    title(tp, f"{th.emoji('star')} {TRAIT_TEXTS['ownedTitle']} ({st.get('traitTotal', len(owned))})", 1, C.rebirth)
    if not owned:
        line(tp, TRAIT_TEXTS["ownedEmpty"], 2, C.textDim, False, th.textSize.small + 1)
    chip_w = 94 if compact else 106
    for i, entry in enumerate(owned):
        row = kit.new("Frame", {"Name": "Trait_" + entry["id"], "Size": U(1, 0, 0, 0), "AutomaticSize": "Y",
                                "LayoutOrder": i + 2, "list": {"dir": "H", "gap": 8, "va": "Center"}}, tp)
        kit.new("TextLabel", {"Name": "Tier", "Size": off(chip_w, 22), "LayoutOrder": 1,
                              "BackgroundColor3": th.rarityColor(entry["tier"]), "BackgroundTransparency": 0,
                              "Text": entry["tierName"], "Font": th.font.title, "TextSize": th.textSize.small,
                              "TextColor3": C.text, "TextXAlignment": "Center", "corner": th.corner.round,
                              "stroke": {"color": C.outline, "thickness": 1.5},
                              "textStroke": {"color": C.outline, "thickness": 1.5}}, row)
        capped = f" {TRAIT_TEXTS['cappedText']}" if entry.get("capped") else ""
        lab = kit.label(parent=row, name="Text", text=f"{entry['name']} ×{entry['stacks']}{capped}: {entry['text']}",
                        textSize=th.textSize.small + 1, bold=True, color=C.text, size=U(1, -(chip_w + 8), 0, 0),
                        layoutOrder=2)
        lab["AutomaticSize"] = "Y"

    # Rechts: Verlust (rot)
    lose = panel(right, 1, "Loses", C.panelDark, C.danger, th.strokeWidth.card, gap=5)
    title(lose, "⚠ Das verlierst du", 1, C.danger)
    line(lose, TEXTS["confirmWarning"], 2, C.danger, True)
    kit.label(parent=lose, text=f"🦖 {st['dinoCount']} Dinos weg", textSize=th.textSize.header, title=True, color=C.danger,
              outline={"color": C.outline}, layoutOrder=3)
    # Münzen-Wirtschaft 08.12.2026: state.coins / coinsText (nur wenn > 0)
    kit.label(parent=lose, text=f"{th.emoji('coins')} {st['coinsText']} Münzen weg", textSize=th.textSize.header, title=True,
              color=C.danger, outline={"color": C.outline}, layoutOrder=4)
    for i, text in enumerate(TEXTS["loses"]):
        line(lose, f"{th.emoji('close')} {text}", i + 5, C.text, False, th.textSize.small + 1)

    # Briefkasten
    mail = panel(right, 2, "Mailbox", C.panel, C.info, gap=4)
    line(mail, f"📬 Briefkasten: {st['mailboxDinos']} Dinos", 1, C.text, True)
    line(mail, TEXTS["mailboxHint"], 2, C.textDim, False, th.textSize.small + 1)
    info = C.info
    gift_color = tuple(int(info[i] + (C.text[i] - info[i]) * 0.4) for i in range(3))
    line(mail, f"{th.emoji('gift')} {st['giftHint']}", 3, gift_color, True, th.textSize.small + 1)

    # Was bleibt / was man bekommt
    keep = panel(right, 3, "Keeps", C.panel, C.stroke, gap=4)
    title(keep, f"{th.emoji('check')} Das bleibt", 1)
    for i, text in enumerate(TEXTS["keeps"]):
        line(keep, f"· {text}", i + 2, C.textDim, False, th.textSize.small + 1)
    gain = panel(right, 4, "Gains", C.panel, C.success, th.strokeWidth.thin, gap=4)
    title(gain, f"{th.emoji('gift')} Das bekommst du", 1, C.success)
    for i, text in enumerate(TEXTS["gains"]):
        line(gain, f"+ {text}", i + 2, C.text, True)

    # ---- Leiste unten
    bar = kit.new("Frame", {"Name": "Bar", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, bar_h),
                            "BackgroundColor3": C.panelDark, "BackgroundTransparency": 0, "corner": th.corner.m,
                            "stroke": {"color": C.danger, "thickness": th.strokeWidth.button}}, win["content"])
    bw = SETTINGS["buttonWidthCompact"] if compact else SETTINGS["buttonWidth"]
    status = kit.new("TextLabel", {"Name": "Status", "Position": off(12, 4), "Size": U(1, -(bw + 36), 0.5, -2),
                                   "Text": "Erfülle alle 3 Bedingungen.", "TextSize": th.textSize.small + 1,
                                   "Font": th.font.bold, "TextWrapped": True, "TextScaled": True, "TextColor3": C.textDim}, bar)
    kit.new("UITextSizeConstraint", {"MaxTextSize": th.textSize.small + 1, "MinTextSize": 9}, status)
    kit.button(parent=bar, name="RebirthButton", text=f"{th.emoji('rebirth')} {st['buttonLabel']}", style="danger",
               width=bw, height=bar_h - 12, anchor=(1, 0.5), position=U(1, -8, 0.5, 0),
               textSize=th.textSize.large if compact else th.textSize.header, enabled=st["canRebirth"])
