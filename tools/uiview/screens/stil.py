"""Stil-Übersicht: die Kit-Bausteine im Roblox-Stil (Knöpfe, Reiter, Karten, Pillen, Schalter, Dialog-Teile)."""
from gui import U, off, sc

NAME = "stil"
TITLE = "Stil-Übersicht (Kit-Bausteine)"
DEVICES = ("pc",)
HUD = False
NOTES = ["Baukasten aus src/client/UI/Kit.luau und Theme.luau, keine echte Spiel-Situation."]


def build(ctx):
    kit, th = ctx.kit, ctx.th
    win = kit.window(title="Stil-Übersicht", icon="star", width=1000, height=640)
    c = win["content"]
    col = kit.new("Frame", {"Size": sc(1, 1), "list": {"dir": "V", "gap": 12}}, c)
    kit.tabs(parent=col, layoutOrder=1, selected="a", items=[{"id": "a", "text": "Pässe", "icon": "pass"},
             {"id": "b", "text": "Glück", "icon": "luck"}, {"id": "c", "text": "Fossilien", "icon": "currency"}],
             badges={"c": "!"})
    row = kit.new("Frame", {"Size": U(1, 0, 0, 56), "LayoutOrder": 2, "list": {"dir": "H", "gap": 12, "va": "Center"}}, col)
    for i, st in enumerate(["primary", "success", "danger", "info", "secondary", "ghost"]):
        kit.button(parent=row, text=st.capitalize(), style=st, width=140, layoutOrder=i)
    kit.button(parent=row, text="Aus", width=100, enabled=False, layoutOrder=9)
    row2 = kit.new("Frame", {"Size": U(1, 0, 0, 170), "LayoutOrder": 3, "list": {"dir": "H", "gap": 12}}, col)
    for i, (dino, r, v) in enumerate([("Velociraptor", "Common", "None"), ("Triceratops", "Rare", "Gold"),
                                       ("Stegosaurus", "Epic", "None"), ("TyrannosaurusRex", "Legendary", "Diamond"),
                                       ("Spinosaurus", "Mythic", "None"), ("Brachiosaurus", "Secret", "Rainbow")]):
        kit.dinoCard(parent=row2, layoutOrder=i, dino={"dinoId": dino, "name": dino[:10], "rarity": r, "variant": v, "level": 5 + i * 7})
    kit.dinoCard(parent=row2, layoutOrder=9, silhouette=True, dino={"dinoId": "Ankylosaurus"})
    row3 = kit.new("Frame", {"Size": U(1, 0, 0, 50), "LayoutOrder": 4, "list": {"dir": "H", "gap": 24, "va": "Center"},
                             "pad": {"l": 50}}, col)
    kit.statPill(parent=row3, icon="currency", text="12.345", plus=True, layoutOrder=1)
    kit.statPill(parent=row3, icon="luck", text="×3,5", color=th.colors.luck, layoutOrder=2)
    kit.iconButton(parent=row3, icon="shop", text="Shop", color=th.colors.accent, layoutOrder=3, badge="!")
    kit.iconButton(parent=row3, icon="gift", color=th.colors.purple, round=True, layoutOrder=4)
    row4 = kit.new("Frame", {"Size": U(1, 0, 0, 66), "LayoutOrder": 5, "list": {"dir": "H", "gap": 12}}, col)
    t = kit.new("Frame", {"Size": off(300, 66), "LayoutOrder": 1}, row4)
    kit.toggle(parent=t, label="Benachrichtigungen", value=True)
    s = kit.new("Frame", {"Size": off(300, 66), "LayoutOrder": 2}, row4)
    kit.slider(parent=s, label="🔊 Musik", value=0.5)
    p = kit.new("Frame", {"Size": off(300, 66), "LayoutOrder": 3, "list": {"dir": "V", "gap": 8}}, row4)
    kit.progress(parent=p, value=0.62, text="620 / 1.000", color=th.colors.luck)
    chips = kit.new("Frame", {"Size": U(1, 0, 0, 36), "LayoutOrder": 2, "list": {"dir": "H", "gap": 6}}, p)
    kit.chip(parent=chips, text="Episch", color=th.rarityColor("Epic"), selected=True, layoutOrder=1)
    kit.chip(parent=chips, text="⭐ Favoriten", layoutOrder=2)
    kit.toast("Glückstrank aktiv: ×2 für 15:00", "success")
