"""Bestenlisten, Woche (Leaderboards.luau, Welle C 08.12.2026).

Umschalter auf "📅 Woche": Kopf mit Wochen-Name und Countdown bis `weekly.endsAt`, "Deine Woche" + Rang, Belohnung
"Platz 1–3: Wochen-Champion: Dino (Legendär, Gold)". Plätze 1-3 gold mit Pokal, eigene Zeile hervorgehoben, darunter
"🏆 Gewinner der Vorwoche · Woche vom …".
"""
from screens import leaderboards as LB

NAME = "leaderboards_week"
TITLE = "Bestenlisten – Woche"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Wochen-Liste \"Meiste Siege\" (Beispiel: erst 6 Einträge diese Woche; voll sind es 10). Countdown als Standbild "
         "(läuft jede Sekunde). \"Gewinner der Vorwoche\" steht unter der Liste (am Handy erst nach Scrollen sichtbar)."]

WEEK = [("Mega_Raptor", 412), ("SaurierKönigin", 388), ("TriceTom", 351), ("DinoFan123", 297), ("BrontoBen", 260),
        ("Fossilfinder", 244)]
LAST = [("Kreidezeit_Kim", 455), ("Mega_Raptor", 430), ("Ammonit99", 402)]


def build(ctx):
    kit, th, compact, header, lst, board = LB.build_window(ctx, "week", "Wins")
    LB.header_lines(kit, th, header, "📅 Woche vom 07.12.2026 · endet in 4 T 7 Std", th.colors.text, True,
                    f"{LB.TEXTS['yourWeekValue'].replace('{value}', '297 Siege')}   ·   {LB.TEXTS['rank'].replace('{rank}', '4')}",
                    f"{th.emoji('trophy')} Platz 1–3: Wochen-Champion: Dino (Legendär, Gold)", th.colors.currency)
    for i, (name, value) in enumerate(WEEK):
        LB.add_row(kit, th, lst, compact, board, {"rank": i + 1, "name": name, "value": value}, i + 1, reward_places=3)
    title = kit.label(parent=lst, text=f"{th.emoji('trophy')} {LB.TEXTS['lastWinners']} · Woche vom 30.11.2026", title=True,
                      textSize=th.textSize.body + 1, color=th.colors.currency, wrap=False, layoutOrder=1000)
    title["Size"] = LB.U(1, 0, 0, 30)
    for i, (name, value) in enumerate(LAST):
        LB.add_row(kit, th, lst, compact, board, {"rank": i + 1, "name": name, "value": value}, i + 1, order_base=1000,
                   prefix="Winner_")
