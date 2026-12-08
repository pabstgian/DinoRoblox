"""Wochen-Champion im Abhol-Fach (PlaytimeController/init.luau toastAll, Welle C 08.12.2026).

Der Preis liegt im Abhol-Fach (Spielzeit-Fenster: "Abhol-Fach: 1", Knopf "Abholen (2)"). Meldungen, die mit
Config/Leaderboards weekly.texts.label ("Wochen-Champion") beginnen, erscheinen gold (Kit.toast-Art "champion",
Theme.kindColor = currency), mit 🏆 davor und 9 s lang. Oben: Meldung bei der Lieferung (weekly.texts.won), darunter
die Meldung nach dem Abholen (PlaytimeRewards gotDinoNew mit Label "Wochen-Champion").
"""
from screens import playtime

NAME = "champion"
TITLE = "Wochen-Champion (Abhol-Fach und Meldungen)"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Beide Meldungen gleichzeitig nur fürs Bild (im Spiel: erst Lieferung, nach \"Abholen\" die zweite). "
         "Text der Lieferung wörtlich aus Config/Leaderboards weekly.texts.won (Server, \"ein Legendär Dino\")."]


def build(ctx):
    kit, th = ctx.kit, ctx.th
    playtime.build(ctx, mailbox=1)
    trophy = th.emoji("trophy") or "🏆"
    kit.toast(f"{trophy} Wochen-Champion! Platz 1 in \"Meiste Siege\" (Woche vom 30.11.2026). Dein Preis liegt im "
              "Abhol-Fach: ein Legendär Dino in Gold.", "champion", index=1)
    kit.toast(f"{trophy} Wochen-Champion: T-Rex (Legendär, Gold) – neu im Lexikon!", "champion", index=2)
