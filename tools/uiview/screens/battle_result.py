"""Kampf-Ergebnis (Sieg): Nachbau von Results.luau (BattleUIController) für uiview.

Results.new hängt das Ergebnis in die Kampf-Ebene von BattleViewUI (DisplayOrder 32, IgnoreGuiInset); darunter
bleibt die HUD im Endzustand (Hud:setEnded: Block, Super und "Aufgeben" ausgeblendet). Bausteine und HUD kommen
aus battle_hud.py. Endzustand der Animationen: Fenster aufgesprungen, Titel gerade (Drehung -4 -> 0),
Zahlen fertig hochgezählt, Konfetti mitten im Fall.
"""
from __future__ import annotations

from gui import Inst, U, sc
from screens.battle_hud import ST, TS, BattleUtil, arena_standins, build_hud, example_state, fmt, make_guis

NAME = "battle_result"
TITLE = "Kampf-Ergebnis (Sieg)"
DEVICES = ("pc",)
HUD = False
BACKGROUND = "arena"
NOTES = [
    "Ergebnis 1v1 (Results.luau): Sieg, 5 Belohnungs-Kacheln (Münzen, Fossilien, XP, Pass-XP, Glück) fertig hochgezählt, "
    "Siegesserie 3, Kampfwerte, Konfetti "
    "(kit.confetti als Standbild). Darunter die Kampf-HUD im Endzustand (Hud:setEnded).",
    "Dino: Forma-Vorschaubild statt Siegesanimation in der 3D-Arena.",
]

TEXTS = {
    "victory": "SIEG!", "reasonKO": "Alle Dinos K.O.", "rewardPlus": "+%s", "rewardCurrencyShort": "Fossilien",
    "rewardCoinsShort": "Münzen",
    "rewardXpShort": "XP / Dino", "rewardSeasonShort": "Pass-XP", "rewardLuckShort": "Glück", "rewardStreakShort": "Serie %d",
    "statPerfect": "Perfekt", "statGood": "Gut", "statMissed": "Verpasst", "statBlocks": "Geblockt", "statDamage": "Schaden",
    "again": "Nochmal", "toLobby": "Kampf-Lobby", "close": "Schliessen",
}


def _reward_tile(B, parent, order, icon, amount, value_text, caption, color, size):
    """Results.luau rewardTile (nach popIn und countUp)."""
    C = B.C
    tile = B.panel({"Name": f"Reward{order}", "Size": size, "LayoutOrder": order, "ZIndex": 93},
                   color=C.panelDark, corner=ST["corner"]["l"], stroke=ST["stroke"]["card"], parent=parent)
    B.label(icon, {"Name": "Icon", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.05), "Size": sc(0.8, 0.38), "ZIndex": 94},
            44, outline=False, parent=tile)
    text = TEXTS["rewardPlus"] % fmt(amount) if amount is not None else value_text
    B.label(text, {"Name": "Value", "Font": B.F.number, "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.43),
                   "Size": sc(0.92, 0.32), "TextColor3": color, "ZIndex": 94}, TS["rewardNumber"], outline=3, parent=tile)
    B.label(caption, {"Name": "Caption", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.76), "Size": sc(0.92, 0.18),
                      "TextColor3": C.textDim, "ZIndex": 94}, TS["small"], outline=1.5, parent=tile)
    return tile


def _stat_chip(B, parent, order, icon, value, caption, color):
    C = B.C
    chip = B.panel({"Name": f"Stat{order}", "Size": U(0.18, 0, 1, 0), "LayoutOrder": order, "ZIndex": 93},
                   color=C.panel, corner=ST["corner"]["m"], stroke=ST["stroke"]["thin"], parent=parent)
    B.label(f"{icon} {value}", {"Name": "Value", "Font": B.F.number, "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.06),
                                "Size": sc(0.92, 0.56), "TextColor3": color, "ZIndex": 94}, TS["normal"] + 2, outline=2,
            parent=chip)
    B.label(caption, {"Name": "Caption", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.62), "Size": sc(0.92, 0.32),
                      "TextColor3": C.textDim, "ZIndex": 94}, 12, parent=chip)


def build_results(ctx, B, parent, R):
    """Results:show(result) für einen Sieg (R = Beispiel-Ergebnis)."""
    C = B.C
    overlay = Inst("TextButton", {"Name": "Results", "Text": "", "BackgroundColor3": C.overlay, "BackgroundTransparency": 0.35,
                                  "Size": sc(1, 1), "ZIndex": 90}, parent)
    window = B.panel({"Name": "Window", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.54), "Size": sc(0.62, 0.8),
                      "ZIndex": 91}, color=C.window, corner=ST["corner"]["xl"], stroke=ST["stroke"]["window"], parent=overlay)
    B.size_limit(window, (300, 330), (580, 500))

    # Grosser Titel, ragt oben aus dem Fenster
    B.label(TEXTS["victory"], {"Name": "Title", "Font": B.F.title, "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 0, 6),
                               "Size": sc(1, 0.24), "TextColor3": C.accent, "ZIndex": 95},
            TS["resultTitle"], outline=ST["bigTextStroke"] + 0.5, parent=window)
    B.label(f"{R['mode']} · {TEXTS['reasonKO']} · {B.icon('timer')} {R['duration']}",
            {"Name": "Subtitle", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.13), "Size": sc(0.9, 0.07),
             "TextColor3": C.textDim, "ZIndex": 92}, TS["small"] + 2, outline=1.5, parent=window)

    # Belohnungen
    rewards = B.frame(window, {"Name": "Rewards", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.22), "Size": sc(0.92, 0.34),
                               "ZIndex": 92})
    gap = 8
    B.list(rewards, "H", gap, "Center")
    rw = R["rewards"]
    counts_luck = rw.get("countsForLuck") is True
    luck = (rw.get("luck") or 0) if counts_luck else 0
    kinds = (("coins", "coins", "rewardCoinsShort", C.accent), ("currency", "currency", "rewardCurrencyShort", C.currency),
             ("xpPerDino", "xp", "rewardXpShort", C.warn), ("seasonXp", "season", "rewardSeasonShort", C.purple))
    # Kachel-Breite: bis 4 Kacheln 0.23, bei 5 gleich breit über die ganze Zeile
    n = sum(1 for k, *_ in kinds if (rw.get(k) or 0) > 0) + (1 if counts_luck else 0)
    share = 1 / max(n, 1)
    size = U(share, -gap * (n - 1) / n, 1, 0) if share < 0.23 else U(0.23, 0, 1, 0)
    order = 0
    for key, icon, caption, color in kinds:
        if (rw.get(key) or 0) > 0:
            order += 1
            _reward_tile(B, rewards, order, B.icon(icon), rw[key], None, TEXTS[caption], color, size)
    if counts_luck:
        order += 1
        _reward_tile(B, rewards, order, B.icon("luck"), luck if luck > 0 else None, B.icon("check"),
                     TEXTS["rewardLuckShort"], C.luck, size)

    # Siegesserie
    if rw.get("winStreak", 0) > 1:
        streak = B.panel({"Name": "Streak", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.575), "Size": sc(0.34, 0.07),
                          "ZIndex": 93}, color=C.accentDark, corner="round", stroke=ST["stroke"]["thin"], parent=window)
        B.label(f"{B.icon('streak')} {TEXTS['rewardStreakShort'] % rw['winStreak']}",
                {"Font": B.F.title, "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(0.9, 0.86), "ZIndex": 94},
                TS["normal"], outline=2, parent=streak)

    # Kampfwerte
    stats = B.frame(window, {"Name": "Stats", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.665), "Size": sc(0.92, 0.14),
                             "ZIndex": 92})
    B.list(stats, "H", 6, "Center")
    s = R["stats"]
    _stat_chip(B, stats, 1, B.icon("perfect"), str(s["perfect"]), TEXTS["statPerfect"], C.ratingPerfect)
    _stat_chip(B, stats, 2, B.icon("good"), str(s["good"]), TEXTS["statGood"], C.ratingGood)
    _stat_chip(B, stats, 3, B.icon("missed"), str(s["missed"]), TEXTS["statMissed"], C.ratingMissed)
    _stat_chip(B, stats, 4, B.icon("block"), f"{s['blocks']}/{s['specialsTaken']}", TEXTS["statBlocks"], C.text)
    _stat_chip(B, stats, 5, B.icon("damage"), fmt(s["damage"]), TEXTS["statDamage"], C.text)

    # Knöpfe
    buttons = B.frame(window, {"Name": "Buttons", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -12),
                               "Size": sc(0.92, 0.14), "ZIndex": 92})
    B.list(buttons, "H", 8, "Center")
    count = 3
    B.button(TEXTS["again"], {"BackgroundColor3": C.buttonGood, "Size": U(1 / count, -6, 1, 0), "LayoutOrder": 1, "ZIndex": 93},
             parent=buttons)
    B.button(TEXTS["toLobby"], {"BackgroundColor3": C.button, "Size": U(1 / count, -6, 1, 0), "LayoutOrder": 2, "ZIndex": 93},
             parent=buttons)
    B.button(TEXTS["close"], {"BackgroundColor3": C.buttonNeutral, "Size": U(1 / count, -6, 1, 0), "LayoutOrder": 3,
                              "ZIndex": 93}, parent=buttons)

    # Konfetti ganz vorn (Util.confetti -> Kit.confetti { parent, count = 70, stars = 12 })
    layer = B.frame(overlay, {"Name": "ConfettiLayer", "Size": sc(1, 1), "ZIndex": 99})
    ctx.kit.confetti(parent=layer, count=70, stars=12)
    return overlay


def build(ctx):
    B = BattleUtil(ctx)
    arena_standins(ctx, "TyrannosaurusRex", None, ally_x=0.17)
    root, _popup = make_guis(ctx, B)

    # HUD im Endzustand: Gegner besiegt, Zeit steht, keine Knöpfe, keine Warnung
    S = example_state(B, ended=True)
    S.update({"time": "1:23", "warning": None, "subBanner": None, "damage": [],
              "feed": [("Triceratops (DinoRivale) ist K.O.!", B.C.enemy), ("Spinosaurus (DinoRivale) ist K.O.!", B.C.enemy)]})
    S["you"].update({"charge": 0.4, "super": 0.85})
    S["you"]["dinos"][0]["hp"] = 820
    enemy = S["enemy"]
    enemy.update({"defeated": True, "active": 3, "super": 0.45, "statuses": [], "trail": None})
    for d in enemy["dinos"]:
        d["alive"] = False
        d["hp"] = 0
    build_hud(ctx, B, root, S)

    build_results(ctx, B, root, {
        "mode": "1v1", "duration": "1:23",
        "rewards": {"coins": 120, "currency": 250, "xpPerDino": 40, "seasonXp": 15, "countsForLuck": True, "luck": 250,
                    "winStreak": 3},
        "stats": {"perfect": 7, "good": 4, "missed": 2, "blocks": 3, "specialsTaken": 4, "damage": 2456},
    })
