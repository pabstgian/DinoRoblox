"""Bestenlisten, Allzeit (src/client/Controllers/MenuController/Windows/Leaderboards.luau, Welle C 08.12.2026).

Aufbau wie Leaderboards.luau: Fenster (Standardgrösse), Umschalter "🏆 Allzeit" / "📅 Woche" in der Titelleiste,
Reiter je Liste (9, mit Icon), Kopf-Kasten (Beschreibung bzw. Woche + Countdown, "Dein Wert" + Rang, Stand bzw.
Belohnung), Liste der Plätze (Medaillen 1-3, eigene Zeile hervorgehoben, Wert rechts: `display` oder Zahl + Einheit).
Wochen-Ansicht (leaderboards_week): Plätze 1-3 mit Pokal, darunter "Gewinner der Vorwoche".
"""
import os
import sys

from gui import U, off, sc, Inst

from screens import hud

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(ROOT, "tools", "sim"))
from luau_values import LuauModule  # noqa: E402

NAME = "leaderboards"
TITLE = "Bestenlisten – Allzeit"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Listen und Texte aus Config/Leaderboards; Namen und Werte sind Beispiele. Liste \"Seltenster Dino\": "
         "Werte als `display`-Text (Seltenheit · Variante). Eigene Zeile (DinoFan123) hervorgehoben."]

# Wie SETTINGS/TEXTS in Leaderboards.luau
SETTINGS = {
    "rowHeight": 40,
    "rankColorKeys": ["currency", "textDim", "accentDark"],
    "rankMedals": ["🥇", "🥈", "🥉"],
    "headerHeight": 90,
    "headerHeightCompact": 86,
    "modeChipWidth": 132,
    "modeChipWidthCompact": 112,
    "modeChipHeight": 36,
    "valueWidth": 320,
    "valueWidthCompact": 240,
}
BOARD_ICONS = {"Wins": "trophy", "RarestDino": "💎", "Coins": "coins", "WinRate": "perfect", "Battles": "battle",
               "Packs": "pack", "Collection": "lexicon", "Level": "star", "Rebirths": "rebirth"}
TEXTS = {
    "modeAll": "Allzeit", "modeWeek": "Woche", "endsIn": "endet in {time}", "reward": "Platz 1–{places}: {reward}",
    "yourValue": "Dein Wert: {value}", "yourWeekValue": "Deine Woche: {value}", "rank": "Rang {rank}",
    "notTop": "nicht in den Top {count}", "lastWinners": "Gewinner der Vorwoche",
}
ME = "DinoFan123"


def load_boards():
    m = LuauModule(os.path.join(ROOT, "src", "shared", "Config", "Leaderboards.luau"))
    boards = m.local("list")
    return [{"id": b["id"], "displayName": b["displayName"], "description": b["description"], "unitLabel": b["unitLabel"]}
            for b in boards]


def fmt_int(n):
    s = "%d" % n
    out = ""
    for i, ch in enumerate(s):
        out += ch
        rem = len(s) - i - 1
        if rem > 0 and rem % 3 == 0:
            out += "'"
    return out


def value_text(board, value, display):
    if display:
        return display
    unit = board.get("unitLabel")
    return f"{fmt_int(value)} {unit}" if unit else fmt_int(value)


def build_window(ctx, mode, board_id):
    kit, th = ctx.kit, ctx.th
    compact = kit.isCompact()
    hud.window_open(ctx)
    win = kit.window(title="Bestenlisten", icon="leaderboards", name="Leaderboards")
    content = win["content"]
    boards = load_boards()
    by_id = {b["id"]: b for b in boards}
    tabs_holder = kit.new("Frame", {"Name": "TabsHolder", "Size": U(1, 0, 0, th.sizes.tabHeight),
                                    "list": {"dir": "V", "gap": 0}}, content)
    kit.tabs(parent=tabs_holder, items=[{"id": b["id"], "text": b["displayName"], "icon": BOARD_ICONS.get(b["id"])}
                                        for b in boards], selected=board_id)
    chip_w = SETTINGS["modeChipWidthCompact"] if compact else SETTINGS["modeChipWidth"]
    for i, (mid, text) in enumerate((("all", f"🏆 {TEXTS['modeAll']}"), ("week", f"📅 {TEXTS['modeWeek']}"))):
        kit.chip(parent=win["headerRight"], text=text, selected=mid == mode, width=chip_w, height=SETTINGS["modeChipHeight"],
                 layoutOrder=i + 1)
    top = th.sizes.tabHeight + 6
    header_h = SETTINGS["headerHeightCompact"] if compact else SETTINGS["headerHeight"]
    header = kit.new("Frame", {"Name": "Header", "Position": off(0, top), "Size": U(1, 0, 0, header_h),
                               "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0, "corner": th.corner.m,
                               "pad": {"l": 10, "r": 10, "t": 8, "b": 8}, "list": {"dir": "V", "gap": 3},
                               "ClipsDescendants": True}, content)
    list_top = top + header_h + 6
    lst = kit.scrollList(parent=content, position=off(0, list_top), size=U(1, 0, 1, -list_top), gap=4, pad={"r": 6, "b": 4})
    return kit, th, compact, header, lst, by_id[board_id]


def header_lines(kit, th, header, info, info_color, info_bold, me, status, status_color):
    kit.label(parent=header, text=info, textSize=th.textSize.small + 1, color=info_color, size=U(1, 0, 0, 20),
              truncate=True, layoutOrder=1, bold=info_bold)
    kit.label(parent=header, text=me, bold=True, color=th.colors.accent, wrap=False, truncate=True, layoutOrder=2)
    kit.label(parent=header, text=status, textSize=th.textSize.small, color=status_color, wrap=False, truncate=True,
              bold=True, layoutOrder=3)


def add_row(kit, th, lst, compact, board, entry, index, reward_places=None, order_base=0, prefix="Row_"):
    is_me = entry["name"] == ME
    rank = entry.get("rank", index)
    rewarded = reward_places is not None and rank <= reward_places
    if is_me:
        bg, tr, stroke = th.colors.accentDark, 0.25, {"color": th.colors.accent, "thickness": 1.5}
    elif rewarded:
        bg, tr, stroke = th.colors.currency, 0.72, {"color": th.colors.currency, "thickness": 1.5}
    else:
        bg, tr, stroke = th.colors.panel, (0.35 if index % 2 == 0 else 0.1), None
    row = kit.new("Frame", {"Name": f"{prefix}{rank}", "Size": U(1, 0, 0, SETTINGS["rowHeight"]), "LayoutOrder": order_base + index,
                            "BackgroundColor3": bg, "BackgroundTransparency": tr, "corner": th.corner.s + 2,
                            "stroke": stroke}, lst)
    key = SETTINGS["rankColorKeys"][rank - 1] if rank <= 3 else None
    medal = SETTINGS["rankMedals"][rank - 1] if rank <= 3 else None
    kit.new("TextLabel", {"Name": "Rank", "Position": off(10, 0), "Size": off(58, SETTINGS["rowHeight"]),
                          "Text": f"{medal} {rank}" if medal else f"#{rank}",
                          "TextSize": th.textSize.large if rank <= 3 else th.textSize.body,
                          "Font": th.font.black if rank <= 3 else th.font.bold,
                          "TextColor3": th.colors[key] if key else th.colors.textDim}, row)
    value_w = SETTINGS["valueWidthCompact"] if compact else SETTINGS["valueWidth"]
    trophy_w = 30 if rewarded else 0
    name_x = 72 + (trophy_w + 4 if rewarded else 0)
    kit.new("TextLabel", {"Name": "Name", "Position": off(name_x, 0), "Size": U(1, -(name_x + value_w + 18), 1, 0),
                          "Text": entry["name"], "TextSize": th.textSize.body,
                          "Font": th.font.bold if is_me else th.font.regular, "TextTruncate": "AtEnd"}, row)
    if rewarded:
        kit.new("TextLabel", {"Name": "Trophy", "AnchorPoint": (0, 0.5), "Position": U(0, 72, 0.5, 0),
                              "Size": off(trophy_w, trophy_w), "Text": th.emoji("trophy"), "TextScaled": True,
                              "TextXAlignment": "Center"}, row)
    v = kit.new("TextLabel", {"Name": "Value", "AnchorPoint": (1, 0), "Position": U(1, -12, 0, 0),
                              "Size": off(value_w, SETTINGS["rowHeight"]),
                              "Text": value_text(board, entry["value"], entry.get("display")), "TextSize": th.textSize.large,
                              "TextScaled": True, "Font": th.font.number, "TextColor3": th.colors.currency,
                              "TextXAlignment": "Right", "pad": {"t": 7, "b": 7}}, row)
    Inst("UITextSizeConstraint", {"MaxTextSize": th.textSize.large, "MinTextSize": 12}, v)
    return row


# Beispiel "Seltenster Dino" (Allzeit): Werte als display-Text (Config/Leaderboards.describeRarest)
RAREST = [
    ("SaurierKönigin", "Secret · Rainbow · Hybrid"),
    ("Mega_Raptor", "Secret · Galaxy"),
    ("TriceTom", "Secret · Neon"),
    ("Fossilfinder", "Secret · Gold"),
    ("DinoFan123", "Mythisch · Rainbow"),
    ("Kreidezeit_Kim", "Mythisch · Galaxy · Hybrid"),
    ("BrontoBen", "Mythisch · Shadow"),
    ("Ammonit99", "Mythisch · Diamond"),
    ("Jura_Jana", "Mythisch"),
    ("Pteroflieger", "Legendär · Rainbow"),
]


def build(ctx):
    kit, th, compact, header, lst, board = build_window(ctx, "all", "RarestDino")
    header_lines(kit, th, header, board["description"], th.colors.textDim, False,
                 f"{TEXTS['yourValue'].replace('{value}', 'Mythisch · Rainbow')}   ·   {TEXTS['rank'].replace('{rank}', '5')}",
                 "Stand: vor 2 Min.", th.colors.textDim)
    for i, (name, display) in enumerate(RAREST):
        add_row(kit, th, lst, compact, board, {"rank": i + 1, "name": name, "value": 0, "display": display}, i + 1)
