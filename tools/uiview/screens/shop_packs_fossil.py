"""Shop, Reiter "Packs", heruntergescrollt (Shop.luau, Welle C 08.12.2026).

Wie shop_packs, aber die Liste beginnt bei der zweiten Reihe der Münzen-Packs (Stufe 5-7, Stufe 7 gesperrt), darunter
die Gruppe "Spezial-Packs gegen Fossilien" (Etappen-Wahl mit Chips je offener Etappe, 3 Kacheln). uiview kann nicht
scrollen: der obere Teil der Liste wird weggelassen.
"""
from screens import shop_packs

# Eier statt Packs 09.12.2026: VERALTET. Den Pack-Reiter gibt es nicht mehr (Shop-Reiter "Eier", MenuController/EggShop.luau),
# Config/Packs hat die Pack-Texte nicht mehr (packdata.groups bricht ab). Ohne NAME nicht mehr in der Bildschirm-Liste;
# ein Nachbau des Eier-Reiters fehlt noch (offen).
OLD_NAME = "shop_packs_fossil"
TITLE = "Shop – Packs (Fossilien, gescrollt)"
DEVICES = ("pc", "phone")
HUD = True
NOTES = ["Liste ab Stufe 5 (gescrollt; uiview lässt den oberen Teil weg). Stufe 7 gesperrt (nur mit "
         "Packs.requireStageUnlocked = true). Offene Etappen Trias I bis Jura II, gewählt Jura II; 1'500 Fossilien."]


def build(ctx):
    kit, th, compact, lst = shop_packs.build_window(ctx)
    shop_packs.render_groups(ctx, lst, compact, start="CoinPack5", hint=False)
