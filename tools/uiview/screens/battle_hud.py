"""Kampf-HUD: Nachbau von src/client/Controllers/BattleUIController (init.luau makeGui, Hud.luau, ComboView.luau,
Util.luau, Settings.luau) für uiview.

Die Kampf-ScreenGuis haben IgnoreGuiInset = true und arbeiten mit Bildschirm-Anteilen plus Pixel-Grenzen
(UISizeConstraint), ohne Kit-UIScale. Die Bausteine unten (BattleUtil) bauen Util.label/button/panel/bar nach;
battle_result.py benutzt sie mit.

Beispiel: 1v1 in der Land-Arena, Tyrannosaurus rex (Legendär, Lv. 12) gegen Triceratops (Episch, Lv. 11),
Block-Vorwarnung vor dem Block-Fenster, Kombo-Kreis 2 offen (Kreis 1 schon "Perfekt!"), Super 57 %.
"""
from __future__ import annotations

from types import SimpleNamespace

from gui import Inst, U, off, sc

NAME = "battle_hud"
TITLE = "Kampf-HUD"
DEVICES = ("pc",)
HUD = False
BACKGROUND = "arena"
NOTES = [
    "Kampf-HUD 1v1 (Hud.luau, ComboView.luau): Block-Vorwarnung vor dem Block-Fenster (Puls-Mitte), Kombo-Kreis 2 offen, "
    "Kreis 1 als 'Perfekt!' (mitten in der Animation), Schadenszahl über dem Gegner.",
    "Dinos in der Mitte: Forma-Vorschaubilder (kit.dinoViewport) statt der 3D-Arena (Arena.luau); Lage und Grösse geschätzt, "
    "Gegner nicht gespiegelt. Hintergrund = einfacher Verlauf statt Arena.",
    "SizeConstraint RelativeYY (Block, Super, Team-Punkte) als Pixel nachgerechnet; GetGuiInset = 58 (neue Roblox-Leiste).",
]

WHITE = (255, 255, 255)
HEAVY = {"GothamBold", "GothamBlack", "FredokaOne", "SourceSansBold", "LuckiestGuy"}
# Util.luau FALLBACK_GRADIENTS.bar (Leisten-Füllung, nicht aus Theme)
BAR_GRADIENT = [(0.0, WHITE), (0.45, (236, 236, 236)), (1.0, (160, 160, 160))]

# Settings.luau (BattleUIController): Ersatz-Farben + kampf-eigene Farben
OWN_COLORS = {
    "overlay": (8, 12, 30), "window": (46, 92, 196), "windowDark": (30, 62, 150), "header": (60, 160, 255),
    "headerDark": (34, 112, 230), "panel": (36, 72, 162), "panelLight": (74, 126, 226), "panelDark": (22, 46, 112),
    "stroke": (18, 30, 72), "outline": (12, 16, 38), "text": WHITE, "textDim": (196, 214, 248), "textDark": (16, 20, 36),
    "accent": (255, 188, 30), "accentDark": (232, 128, 14), "disabled": (112, 120, 146), "disabledText": (206, 210, 222),
    "good": (70, 208, 84), "bad": (240, 62, 62), "warn": (255, 208, 40), "button": (40, 156, 255),
    "buttonGood": (70, 208, 84), "buttonBad": (240, 62, 62), "buttonNeutral": (92, 110, 186), "tabActive": (255, 188, 30),
    "currency": (255, 214, 72), "luck": (96, 240, 120), "purple": (164, 88, 255), "pink": (255, 96, 196),
    "hpHigh": (64, 226, 88), "hpMid": (255, 200, 30), "hpLow": (245, 50, 50), "hpTrail": (255, 244, 196),
    "barBack": (16, 22, 52), "charge": (30, 170, 255), "chargeFull": (120, 230, 255), "super": (226, 56, 236),
    "superFull": (255, 130, 255), "block": (245, 46, 46), "blockWindow": (60, 235, 96), "ally": (50, 160, 255),
    "enemy": (255, 76, 64), "ratingPerfect": (255, 214, 30), "ratingGood": (80, 235, 100), "ratingMissed": (240, 70, 70),
    "damageNormal": WHITE, "damageSpecial": (255, 160, 30), "damageSuper": (255, 90, 245), "damageDot": (180, 100, 255),
    "damageReflect": (200, 205, 220), "heal": (80, 245, 110), "statusBad": (235, 70, 60), "statusGood": (50, 190, 100),
}
# Settings.luau THEME_MAP: eigener Schlüssel -> Theme.colors
THEME_MAP = {
    "overlay": "overlay", "window": "window", "windowDark": "windowDark", "header": "header", "headerDark": "headerDark",
    "panel": "panel", "panelLight": "panelLight", "panelDark": "panelDark", "stroke": "stroke", "outline": "outline",
    "text": "text", "textDim": "textDim", "textDark": "textDark", "accent": "accent", "accentDark": "accentDark",
    "disabled": "disabled", "disabledText": "disabledText", "good": "success", "bad": "danger", "warn": "warning",
    "button": "info", "buttonGood": "success", "buttonBad": "danger", "buttonNeutral": "secondary", "tabActive": "accent",
    "currency": "currency", "luck": "luck", "purple": "purple", "pink": "pink",
}
ICONS = {
    "luck": "🍀", "currency": "🦴", "coins": "🪙", "xp": "⭐", "season": "🎟️", "trophy": "🏆", "timer": "⏱️", "battle": "🥊", "streak": "🔥",
    "block": "🛡️", "super": "⚡", "special": "✨", "forfeit": "🏳️", "perfect": "🎯", "good": "👍", "missed": "❌",
    "damage": "💥", "ko": "💀", "check": "✔", "friend": "🤝", "raid": "🦖", "team": "⚔️", "victory": "🎉",
}
ICON_MAP = {"luck": "luck", "currency": "currency", "coins": "coins", "xp": "star", "season": "season", "trophy": "trophy", "timer": "timer",
            "battle": "battle", "super": "boost", "check": "check", "friend": "trade", "team": "team"}

TS = {"title": 36, "heading": 26, "normal": 18, "small": 14, "button": 24, "big": 110, "banner": 72, "damage": 40,
      "damageBig": 54, "rating": 46, "resultTitle": 76, "rewardNumber": 40}
ST = {"corner": {"s": 8, "m": 12, "l": 18, "xl": 24}, "stroke": {"thin": 2, "button": 3, "window": 4, "card": 3, "bar": 3},
      "textStroke": {"minSize": 15, "factor": 0.09, "min": 1.5, "max": 3.5}, "bigTextStroke": 4.5, "circleStroke": 4,
      "topMargin": 6}
BLOCK = {"buttonScale": 0.22, "buttonMinPx": 84, "buttonMaxPx": 168, "ringScale": 2.1, "edgeThickness": 26}
SUPER = {"scale": 0.19, "minPx": 74, "maxPx": 148}
COMBO = {"approachRingScale": 2.7, "ringThickness": 6, "areaMin": (0.18, 0.24), "areaMax": (0.82, 0.78), "circleRadius": 0.085}
MAX_STATUS_CHIPS = 4
FEED_LINES = 4

TEXTS = {
    "you": "Du", "special": "Spezial", "super": "Super", "superReady": "SUPER BEREIT!", "superBanner": "SUPER!",
    "block": "BLOCK", "forfeit": "Aufgeben", "ko": "K.O.", "level": "Lv. %d", "blockWarning": "BLOCKEN!",
    "comboHint": "Tippe 1, 2, 3 … wenn der Ring den Kreis berührt!", "koFeed": "%s (%s) ist K.O.!",
    "noDinoLeft": "Kein Dino mehr",
}


def _is_num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def _lum(c):
    return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def fmt(n):
    """Util.formatNumber: 1234 -> 1'234."""
    s = f"{int(round(abs(n))):,}".replace(",", "'")
    return ("-" if n < 0 else "") + s


class BattleUtil:
    """Util.luau (BattleUIController) mit gui.Inst: label, button, panel, bar, stroke, outline, gradient, list ..."""

    def __init__(self, ctx):
        self.ctx = ctx
        self.th = ctx.th
        tc = ctx.th.colors
        cols = dict(OWN_COLORS)
        for own, key in THEME_MAP.items():
            if key in tc:
                cols[own] = tuple(tc[key])
        self.C = SimpleNamespace(**cols)
        f = ctx.th.font
        self.F = SimpleNamespace(title=f.get("title", "FredokaOne"), body=f.get("bold", "GothamBold"),
                                 number=f.get("number", "FredokaOne"))
        emoji = ctx.th.t.emoji
        self.icons = {k: (emoji.get(ICON_MAP[k]) or v) if k in ICON_MAP else v for k, v in ICONS.items()}

    # ---------------------------------------------------------------- kleine Helfer
    def icon(self, key):
        return self.icons.get(key, "")

    def top_inset(self):
        """Util.topInset: GuiService:GetGuiInset().Y + topMargin."""
        return self.ctx.inset_top + ST["topMargin"]

    @staticmethod
    def stroke_thickness(size):
        s = ST["textStroke"]
        return max(s["min"], min(size * s["factor"], s["max"]))

    @staticmethod
    def frame(parent, props):
        p = {"BackgroundTransparency": 1}
        p.update(props)
        return Inst("Frame", p, parent)

    @staticmethod
    def corner(parent, radius=10):
        return Inst("UICorner", {"CornerRadius": (0, radius)}, parent)

    @staticmethod
    def round(parent):
        return Inst("UICorner", {"CornerRadius": (0.5, 0)}, parent)

    @staticmethod
    def stroke(parent, color, thickness=2, transparency=0):
        return Inst("UIStroke", {"Color": color, "Thickness": thickness, "Transparency": transparency,
                                 "ApplyStrokeMode": "Border", "LineJoinMode": "Round"}, parent)

    def gradient(self, parent, kind="button"):
        if isinstance(kind, list):
            seq = kind
        elif kind == "bar":
            seq = BAR_GRADIENT
        else:
            seq = self.th.gradients.get(kind) or self.th.gradients["button"]
        return Inst("UIGradient", {"Name": "Shade", "Color": seq, "Rotation": 90}, parent)

    @staticmethod
    def list(parent, direction, gap=0, ha="Left", va="Top"):
        return Inst("UIListLayout", {"FillDirection": "Horizontal" if direction == "H" else "Vertical", "Padding": (0, gap),
                                     "HorizontalAlignment": ha, "VerticalAlignment": va, "SortOrder": "LayoutOrder"}, parent)

    @staticmethod
    def padding(parent, top, bottom=None, left=None, right=None):
        b = top if bottom is None else bottom
        l_ = top if left is None else left
        r = top if right is None else right
        return Inst("UIPadding", {"PaddingTop": (0, top), "PaddingBottom": (0, b), "PaddingLeft": (0, l_),
                                  "PaddingRight": (0, r)}, parent)

    @staticmethod
    def size_limit(parent, mn, mx):
        return Inst("UISizeConstraint", {"MinSize": mn, "MaxSize": mx}, parent)

    # ---------------------------------------------------------------- Text
    def outline(self, obj, thickness=None, color=None):
        """Util.outline: mit Border-Rand alter TextStroke, sonst UIStroke "TextOutline" (Contextual)."""
        col = color or self.C.outline
        has_border = any(c.cls == "UIStroke" and c.get("Name") != "TextOutline" and c.get("ApplyStrokeMode") == "Border"
                         for c in obj.children)
        if has_border:
            obj["TextStrokeColor3"] = col
            obj["TextStrokeTransparency"] = 0
            return None
        s = Inst("UIStroke", {"Name": "TextOutline", "ApplyStrokeMode": "Contextual", "LineJoinMode": "Round", "Color": col,
                              "Thickness": thickness or self.stroke_thickness(obj["TextSize"]), "Transparency": 0}, obj)
        obj["TextStrokeTransparency"] = 1
        return s

    def label(self, text, props=None, max_text=None, outline=None, parent=None):
        """Util.label: TextScaled mit Höchstgrösse; fette helle Schrift ab 15 px bekommt den dunklen Rand."""
        C = self.C
        p = {"BackgroundTransparency": 1, "Font": self.F.body, "TextColor3": C.text, "TextStrokeColor3": C.outline,
             "TextScaled": True, "TextWrapped": True, "Text": text, "Size": sc(1, 1)}
        p.update(props or {})
        lab = Inst("TextLabel", p)
        size = max_text or TS["normal"]
        Inst("UITextSizeConstraint", {"MaxTextSize": size, "MinTextSize": 6}, lab)
        if outline is not False:
            wanted = outline is not None or (p["Font"] in HEAVY and size >= ST["textStroke"]["minSize"]
                                             and (p.get("TextTransparency") or 0) < 0.5 and _lum(p["TextColor3"]) > 0.5)
            if wanted:
                self.outline(lab, outline if _is_num(outline) else self.stroke_thickness(size))
        if parent is not None:
            parent.add(lab)
        return lab

    def button(self, text, props=None, max_text=None, parent=None):
        """Util.button: Ecken 12, Rand 3, Verlauf, FredokaOne mit altem TextStroke, Innenabstand 10/5."""
        C = self.C
        b = Inst("TextButton", {"BackgroundColor3": C.button, "Font": self.F.title, "TextColor3": C.text,
                                "TextStrokeColor3": C.outline, "TextStrokeTransparency": 0, "TextScaled": True,
                                "Text": text, "Size": U(1, 0, 0, 48)})
        self.corner(b, ST["corner"]["m"])
        self.stroke(b, C.outline, ST["stroke"]["button"])
        self.gradient(b, "button")
        Inst("UITextSizeConstraint", {"MaxTextSize": max_text or TS["button"], "MinTextSize": 8}, b)
        Inst("UIPadding", {"PaddingLeft": (0, 10), "PaddingRight": (0, 10), "PaddingTop": (0, 5), "PaddingBottom": (0, 5)}, b)
        for k, v in (props or {}).items():
            b[k] = v
        if parent is not None:
            parent.add(b)
        return b

    def panel(self, props, color=None, transparency=0, corner=None, stroke=None, strokeColor=None, gradient=True, parent=None):
        """Util.panel: Fläche mit Ecken, dunklem Rand und leichtem Verlauf."""
        C = self.C
        p = {"BackgroundColor3": color or C.panelDark, "BackgroundTransparency": transparency}
        p.update(props)
        f = Inst("Frame", p)
        if corner == "round":
            self.round(f)
        else:
            self.corner(f, corner if _is_num(corner) else ST["corner"]["m"])
        thick = stroke if _is_num(stroke) else ST["stroke"]["card"]
        if thick > 0:
            self.stroke(f, strokeColor or C.outline, thick)
        if gradient is not False:
            self.gradient(f, "panel")
        if parent is not None:
            parent.add(f)
        return f

    def bar(self, value, color, text=None, size=None, position=None, anchor=None, layoutOrder=0, corner=None, stroke=None,
            gloss=False, reverse=False, maxText=None, outline=None, trail=None, trailValue=None, back=None, parent=None):
        """Util.bar nach set(): Füllung (Verlauf "bar"), Nachlauf, Glanz, Beschriftung; reverse füllt von rechts."""
        C = self.C
        fr = Inst("Frame", {"BackgroundColor3": back or C.barBack, "BackgroundTransparency": 0, "Size": size or sc(1, 1),
                            "Position": position or U(), "AnchorPoint": anchor or (0, 0), "LayoutOrder": layoutOrder})

        def shape(t):
            if corner == "round":
                self.round(t)
            else:
                self.corner(t, corner if _is_num(corner) else 6)

        shape(fr)
        if _is_num(stroke) and stroke > 0:
            self.stroke(fr, C.outline, stroke)
        fa = (1, 0) if reverse else (0, 0)
        fp = sc(1, 0) if reverse else U()
        if trail is not None:
            tv = value if trailValue is None else trailValue
            t = Inst("Frame", {"BackgroundColor3": trail, "BackgroundTransparency": 0, "AnchorPoint": fa, "Position": fp,
                               "Size": sc(tv, 1), "Visible": tv > 0.001}, fr)
            shape(t)
        fill = Inst("Frame", {"Name": "Fill", "BackgroundColor3": color, "BackgroundTransparency": 0, "AnchorPoint": fa,
                              "Position": fp, "Size": sc(value, 1), "Visible": value > 0.001}, fr)
        shape(fill)
        self.gradient(fill, "bar")
        if gloss:
            g = Inst("Frame", {"Name": "Gloss", "BackgroundColor3": C.text, "BackgroundTransparency": 0.72,
                               "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.12), "Size": sc(0.94, 0.3), "ZIndex": 2}, fill)
            self.round(g)
        lab = None
        if text is not None:
            lab = self.label(text, {"Font": self.F.number, "TextStrokeTransparency": 0.3, "ZIndex": 3},
                             maxText or TS["small"], outline=outline, parent=fr)
        if parent is not None:
            parent.add(fr)
        return {"frame": fr, "fill": fill, "label": lab}


# ---------------------------------------------------------------------------------------------- ScreenGuis
def make_guis(ctx, B):
    """init.luau makeGui: BattleViewUI (32) mit der Kampf-Ebene "Battle<id>", BattlePopupUI (35) mit Toasts/Einladung."""
    view = ctx.screen_gui("BattleViewUI", 32, ignore_inset=True)
    root = B.frame(view, {"Name": "Battle1", "Size": sc(1, 1)})
    popup = ctx.screen_gui("BattlePopupUI", 35, ignore_inset=True)
    toasts = B.frame(popup, {"Name": "Toasts", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.13), "Size": sc(0.5, 0.4)})
    B.size_limit(toasts, (260, 0), (560, 1e9))
    B.list(toasts, "V", 6, "Center")
    return root, popup


def arena_standins(ctx, ally, enemy, ally_x=0.3, enemy_x=0.7):
    """Arena.luau zeigt 3D-Modelle in der Welt; hier Forma-Vorschaubilder unter allen Kampf-ScreenGuis."""
    g = ctx.screen_gui("Arena3D-Ersatz", -5, ignore_inset=True)
    kit = ctx.kit
    side = int(ctx.H * 0.42)
    if ally:
        kit.dinoViewport(parent=g, dinoId=ally, size=off(side, side), position=sc(ally_x, 0.6), anchor=(0.5, 0.5))
    if enemy:
        kit.dinoViewport(parent=g, dinoId=enemy, size=off(side, side), position=sc(enemy_x, 0.6), anchor=(0.5, 0.5))
    return g


# ---------------------------------------------------------------------------------------------- HUD (Hud.luau)
def _pill(B, parent, props, color, max_text, text):
    """Hud.luau pill: runde Marke mit FredokaOne-Text (Rand 2)."""
    f = B.panel(props, color=color, corner="round", stroke=ST["stroke"]["thin"], parent=parent)
    B.label(text, {"Font": B.F.title, "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": U(1, -10, 0.86, 0)},
            max_text, outline=2, parent=f)
    return f


def _key_badge(B, parent, text, position):
    badge = B.panel({"Name": "KeyHint", "AnchorPoint": (0.5, 0.5), "Position": position, "Size": off(34, 24), "ZIndex": 55},
                    color=B.C.panelDark, corner="round", stroke=ST["stroke"]["thin"], parent=parent)
    B.label(text, {"Font": B.F.title, "Size": sc(1, 1), "ZIndex": 56}, 15, outline=1.5, parent=badge)


def big_panel(ctx, B, unit, parent, order, mirrored):
    """Hud:_bigPanel + refreshUnit + _refreshSuper + _refreshStatuses (Endzustand der Werte aus `unit`)."""
    C, th = B.C, ctx.th
    side_color = C.enemy if mirrored else C.ally
    near = "Right" if mirrored else "Left"
    far = "Left" if mirrored else "Right"
    near_a, near_p = ((1, 0), sc(1, 0)) if mirrored else ((0, 0), U())
    far_a, far_p = ((0, 0), U()) if mirrored else ((1, 0), sc(1, 0))
    dino = unit["dinos"][unit["active"] - 1]
    rcol = th.rarityColor(dino["rarity"])

    frame = B.panel({"Name": "Unit", "BackgroundTransparency": 0.12, "Size": sc(1, 0.5), "LayoutOrder": order},
                    color=C.panelDark, corner=ST["corner"]["l"], stroke=ST["stroke"]["card"], parent=parent)
    B.size_limit(frame, (220, 104), (420, 168))
    B.padding(frame, 6, 6, 8, 8)
    B.list(frame, "V", 2)

    def row(h, o):
        return B.frame(frame, {"Size": sc(1, h), "LayoutOrder": o})

    # Kopf: Besitzer-Marke und Seltenheit/Variante
    header = row(0.16, 1)
    _pill(B, header, {"Name": "Owner", "AnchorPoint": near_a, "Position": near_p, "Size": sc(0.42, 1)}, side_color,
          TS["small"], unit["owner"][:16])
    variant = dino.get("variant")
    tag_text = f"{th.variantName(variant)} · {th.rarityName(dino['rarity'])}" if variant else th.rarityName(dino["rarity"])
    B.label(tag_text, {"AnchorPoint": far_a, "Position": far_p, "Size": sc(0.56, 1), "TextXAlignment": far,
                       "TextColor3": th.variantColor(variant) if variant else rcol}, TS["small"], outline=1.5, parent=header)

    # Name (Seltenheitsfarbe) und Level
    dino_row = row(0.2, 2)
    name = TEXTS["noDinoLeft"] if unit.get("defeated") else dino["name"]
    B.label(name, {"Font": B.F.title, "AnchorPoint": near_a, "Position": near_p, "Size": sc(0.72, 1), "TextXAlignment": near,
                   "TextColor3": rcol}, TS["heading"], outline=2.5, parent=dino_row)
    _pill(B, dino_row, {"Name": "Level", "AnchorPoint": far_a, "Position": far_p, "Size": sc(0.25, 0.94)}, C.accent,
          TS["normal"], TEXTS["level"] % dino["level"])

    # HP
    hp_row = row(0.28, 3)
    hp = 0 if unit.get("defeated") else dino["hp"]
    frac = hp / max(dino["maxHp"], 1)
    hp_color = C.hpHigh if frac > 0.5 else C.hpMid if frac > 0.22 else C.hpLow
    hp_text = TEXTS["ko"] if unit.get("defeated") else f"{fmt(hp)} / {fmt(dino['maxHp'])}"
    B.bar(frac, hp_color, text=hp_text, trail=C.hpTrail, trailValue=unit.get("trail"), size=sc(1, 1), corner="round",
          stroke=ST["stroke"]["bar"], gloss=True, reverse=mirrored, maxText=TS["normal"], outline=2, parent=hp_row)

    # Spezial (Ladung) und Super
    bars_row = row(0.13, 4)
    charge = 0 if unit.get("defeated") else unit["charge"]
    B.bar(charge, C.chargeFull if charge >= 0.999 else C.charge, text=f"{B.icon('special')} {TEXTS['special']}",
          size=U(0.5, -3, 1, 0), anchor=near_a, position=near_p, corner="round", stroke=ST["stroke"]["thin"],
          reverse=mirrored, maxText=12, outline=1.5, parent=bars_row)
    sup = unit["super"]
    ready = sup >= 0.999
    B.bar(sup, C.superFull if ready else C.super, text=TEXTS["superReady"] if ready else f"{B.icon('super')} {TEXTS['super']}",
          size=U(0.5, -3, 1, 0), anchor=far_a, position=far_p, corner="round", stroke=ST["stroke"]["thin"],
          reverse=mirrored, maxText=12, outline=1.5, parent=bars_row)

    # Team-Punkte und Zustände
    bottom = row(0.13, 5)
    pip_row = B.frame(bottom, {"Name": "Pips", "AnchorPoint": near_a, "Position": near_p, "Size": sc(0.36, 1)})
    B.list(pip_row, "H", 4, "Right" if mirrored else "Left")
    # RelativeYY: Kantenlänge = Zeilenhöhe (Panel-Höhe wie UISizeConstraint, minus Innenabstand 12)
    panel_h = max(104, min(0.6 * ctx.H * 0.5, 168))
    pip_px = 0.13 * (panel_h - 12)
    for i, d in enumerate(unit["dinos"], start=1):
        active = i == unit["active"] and not unit.get("defeated")
        alive = d.get("alive", True)
        if not alive:
            bg, tcol, txt, scol, str_t, thick = C.panelDark, C.bad, B.icon("ko"), C.outline, 0.3, 1.5
        else:
            ecol = th.rarityColor(d["rarity"])
            bg = ecol if active else C.panel
            tcol = C.text if active else C.textDim
            txt, scol = str(i), (C.outline if active else ecol)
            str_t, thick = (0, 2.5) if active else (0.3, 1.5)
        pip = B.panel({"Name": f"Pip{i}", "Size": off(pip_px, pip_px), "LayoutOrder": -i if mirrored else i}, color=bg,
                      corner="round", stroke=thick, strokeColor=scol, parent=pip_row)
        pip.mod("UIStroke")["Transparency"] = str_t
        B.label(txt, {"Font": B.F.title, "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(0.8, 0.8),
                      "TextColor3": tcol}, 14, outline=1.5, parent=pip)
    st_row = B.frame(bottom, {"Name": "Statuses", "AnchorPoint": far_a, "Position": far_p, "Size": sc(0.62, 1)})
    B.list(st_row, "H", 3, "Right" if mirrored else "Left")
    for o, (text, good) in enumerate(unit.get("statuses", [])[:MAX_STATUS_CHIPS], start=1):
        chip = B.panel({"Size": U(1 / MAX_STATUS_CHIPS, -3, 1, 0), "LayoutOrder": -o if mirrored else o},
                       color=C.statusGood if good else C.statusBad, corner="round", stroke=1.5, parent=st_row)
        B.label(text, {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(0.9, 0.86),
                       "TextStrokeTransparency": 0.4}, 11, parent=chip)
    return frame


def build_hud(ctx, B, parent, S):
    """Hud.new + _buildButtons (+ setEnded, wenn S["ended"]). S = Beispiel-Zustand."""
    C = B.C
    root = B.frame(parent, {"Name": "Hud", "Size": sc(1, 1), "ZIndex": 10})
    warn = S.get("warning")

    # Roter Bildschirmrand (Block-Vorwarnung)
    edge_t = BLOCK["edgeThickness"]
    edge = B.frame(root, {"Name": "WarningEdge", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                          "Size": U(1, -2 * edge_t, 1, -2 * edge_t), "Visible": warn is not None, "ZIndex": 1})
    B.stroke(edge, C.block, edge_t, 0.15 + 0.5 * (warn or {}).get("pulse", 0.5))["LineJoinMode"] = "Miter"

    # Spalten unter der Roblox-Leiste
    top = B.top_inset()
    left = B.frame(root, {"Name": "Left", "Position": U(0, 10, 0, top), "Size": sc(0.37, 0.6), "ZIndex": 2})
    B.list(left, "V", 6)
    right = B.frame(root, {"Name": "Right", "AnchorPoint": (1, 0), "Position": U(1, -10, 0, top), "Size": sc(0.37, 0.6),
                           "ZIndex": 2})
    B.list(right, "V", 6, "Right")
    big_panel(ctx, B, S["you"], left, 1, mirrored=False)
    big_panel(ctx, B, S["enemy"], right, 1, mirrored=True)

    # Mitte oben: Zeit, Modus, Aufgeben, K.O.-Liste
    center = B.frame(root, {"Name": "Center", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, ST["topMargin"] + 2),
                            "Size": sc(0.2, 0.36), "ZIndex": 2})
    B.list(center, "V", 4, "Center")
    pill = B.panel({"Name": "TimerPill", "BackgroundTransparency": 0.1, "Size": sc(0.72, 0.2), "LayoutOrder": 1},
                   color=C.panelDark, corner="round", stroke=ST["stroke"]["button"], parent=center)
    B.size_limit(pill, (104, 40), (176, 58))
    B.label(B.icon("timer"), {"Name": "Icon", "AnchorPoint": (0, 0.5), "Position": sc(0.06, 0.5), "Size": sc(0.26, 0.7)},
            26, outline=False, parent=pill)
    B.label(S["time"], {"Font": B.F.number, "AnchorPoint": (1, 0.5), "Position": sc(0.94, 0.5), "Size": sc(0.64, 0.86),
                        "TextColor3": C.bad if S.get("enrage") else C.text}, TS["heading"] + 8, outline=2.5, parent=pill)
    B.label(f"{S['mode']} · {S['arena']}", {"Size": sc(1, 0.09), "TextColor3": C.textDim, "LayoutOrder": 2},
            TS["small"], outline=1.5, parent=center)
    ff = B.button(f"{B.icon('forfeit')} {TEXTS['forfeit']}", {"BackgroundColor3": C.buttonBad, "Size": sc(0.64, 0.13),
                                                              "LayoutOrder": 3, "Visible": not S.get("ended")},
                  TS["small"] + 2, parent=center)
    B.size_limit(ff, (120, 40), (180, 46))
    feed = B.frame(center, {"Name": "Feed", "Size": sc(1.6, 0.44), "LayoutOrder": 4})
    B.list(feed, "V", 1, "Center")
    for i, (text, col) in enumerate(S.get("feed", [])[-FEED_LINES:], start=1):
        B.label(text, {"Font": B.F.title, "Size": sc(1, 1 / FEED_LINES), "TextColor3": col, "LayoutOrder": i},
                TS["small"] + 1, outline=1.5, parent=feed)

    # Banner, Unter-Banner, Countdown
    banner = S.get("banner")
    B.label(banner[0] if banner else "", {"Name": "Banner", "Font": B.F.title, "AnchorPoint": (0.5, 0.5),
                                          "Position": sc(0.5, 0.38), "Size": sc(0.8, 0.15), "Visible": banner is not None,
                                          "ZIndex": 40, "TextColor3": banner[1] if banner else C.text},
            TS["banner"], outline=ST["bigTextStroke"], parent=root)
    sub = S.get("subBanner")
    B.label(sub[0] if sub else "", {"Name": "SubBanner", "Font": B.F.title, "AnchorPoint": (0.5, 0),
                                    "Position": sc(0.5, 0.47), "Size": sc(0.7, 0.07), "Visible": sub is not None,
                                    "ZIndex": 40, "TextColor3": sub[1] if sub else C.text},
            TS["heading"], outline=3, parent=root)

    # Schadenszahlen (Hud:_floatText, Endgrösse nach dem Aufspringen, halb aufgestiegen)
    numbers = B.frame(root, {"Name": "Numbers", "Size": sc(1, 1), "ZIndex": 30})
    for (x, y), text, col, size in S.get("damage", []):
        B.label(text, {"Font": B.F.number, "AnchorPoint": (0.5, 0.5), "Position": U(0, x * ctx.W, 0, y * ctx.H),
                       "Size": off(280, size * 2.2), "TextColor3": col, "ZIndex": 31},
                size, outline=max(2, min(size * 0.09, ST["bigTextStroke"])), parent=numbers)

    if not S.get("ended"):
        _buttons(ctx, B, root, S)
    return root


def _buttons(ctx, B, root, S):
    """Hud:_buildButtons + setBlockWarning/update (Farben im Endzustand) + _setSuperFill."""
    C = B.C
    H = ctx.H
    warn = S.get("warning")

    # BLOCK unten rechts
    block_bg, block_stroke, ring_col = C.buttonNeutral, C.outline, C.block
    if warn is not None:
        if warn.get("phase") == "window":
            block_bg = block_stroke = ring_col = C.blockWindow
        elif warn.get("phase") == "late":
            ring_col = C.textDim
        else:
            block_bg = lerp(C.block, C.buttonNeutral, warn.get("pulse", 0.5) * 0.6)
            block_stroke = ring_col = C.block
    block = Inst("TextButton", {"Name": "Block", "BackgroundColor3": block_bg, "BackgroundTransparency": 0,
                                "AnchorPoint": (1, 1), "Position": U(1, -18, 1, -18),
                                "Size": U(0, BLOCK["buttonScale"] * H, BLOCK["buttonScale"], 0), "Text": "", "ZIndex": 50},
                 root)
    B.round(block)
    B.stroke(block, block_stroke, ST["circleStroke"])
    B.gradient(block, "button")
    B.size_limit(block, (BLOCK["buttonMinPx"],) * 2, (BLOCK["buttonMaxPx"],) * 2)
    B.label(B.icon("block"), {"Name": "Icon", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.4), "Size": sc(0.5, 0.42),
                              "ZIndex": 51}, 64, outline=False, parent=block)
    B.label(TEXTS["block"], {"Name": "Caption", "Font": B.F.title, "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.75),
                             "Size": sc(0.8, 0.24), "ZIndex": 52}, 30, outline=2.5, parent=block)
    if warn is not None:
        k = warn.get("k", 0.5)
        rs = 1 + (BLOCK["ringScale"] - 1) * k
        ring = B.frame(block, {"Name": "TimingRing", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                               "Size": sc(rs, rs), "ZIndex": 53})
        B.round(ring)
        B.stroke(ring, ring_col, 6)
    if not ctx.touch:
        _key_badge(B, block, "Q", sc(0.86, 0.14))

    # SUPER unten links: weisse Fläche, Füllung als Verlauf von unten (Rotation 270)
    f = max(0.0, min(S["you"]["super"], 1.0))
    ready = f >= 0.999 and not S["you"].get("defeated")
    filled = C.superFull if ready else C.super
    empty = C.panelDark
    if f <= 0.001:
        seq = [(0.0, empty), (1.0, empty)]
    elif f >= 0.999:
        seq = [(0.0, filled), (1.0, filled)]
    else:
        seq = [(0.0, filled), (max(f - 0.001, 0.0005), filled), (f, empty), (1.0, empty)]
    sup = Inst("TextButton", {"Name": "Super", "BackgroundColor3": C.text, "BackgroundTransparency": 0, "AnchorPoint": (0, 1),
                              "Position": U(0, 18, 1, -18), "Size": U(0, SUPER["scale"] * H, SUPER["scale"], 0), "Text": "",
                              "ZIndex": 50}, root)
    B.round(sup)
    B.stroke(sup, C.superFull if ready else C.outline, ST["circleStroke"] + (2 if ready else 0))
    B.size_limit(sup, (SUPER["minPx"],) * 2, (SUPER["maxPx"],) * 2)
    Inst("UIGradient", {"Color": seq, "Rotation": 270}, sup)
    B.label(B.icon("super"), {"Name": "Icon", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.38), "Size": sc(0.48, 0.4),
                              "ZIndex": 51}, 56, outline=False, parent=sup)
    B.label(TEXTS["superBanner"] if ready else f"{int(f * 100 + 0.5)}%",
            {"Name": "Caption", "Font": B.F.number, "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.74),
             "Size": sc(0.78, 0.26), "ZIndex": 52}, 28, outline=2.5, parent=sup)
    if not ctx.touch:
        _key_badge(B, sup, "R", sc(0.14, 0.14))


# ---------------------------------------------------------------------------------------------- Kombo (ComboView.luau)
def build_combo(ctx, B, parent, combo):
    """ComboView.new + start + update + showRating (Standbild). combo = {color, specialName, hint, circles, ratings}."""
    C = B.C
    root = B.frame(parent, {"Name": "Combo", "Size": sc(1, 1), "ZIndex": 20})
    amax = COMBO["areaMax"]
    # Überschrift und Hinweis unter dem Kreis-Bereich (oben Mitte liegt die HUD-Spalte mit "Aufgeben")
    B.label(f"{B.icon('special')} {combo['specialName']}",
            {"Name": "Title", "Font": B.F.title, "TextColor3": C.accent, "AnchorPoint": (0.5, 0),
             "Position": sc(0.5, min(amax[1] + 0.09, 0.87)), "Size": sc(0.6, 0.055), "ZIndex": 21},
            TS["heading"] + 6, outline=3.5, parent=root)
    if combo.get("hint"):
        B.label(TEXTS["comboHint"], {"Name": "Hint", "Font": B.F.title, "TextColor3": C.text, "AnchorPoint": (0.5, 0),
                                     "Position": sc(0.5, min(amax[1] + 0.145, 0.925)), "Size": sc(0.7, 0.045),
                                     "ZIndex": 21},
                TS["normal"] + 2, outline=2.5, parent=root)
    radius = max(int(COMBO["circleRadius"] * min(ctx.W, ctx.H)), 22)
    circles = combo["circles"]
    count = len(circles)
    for index, c in enumerate(circles, start=1):
        if c["state"] != "active":
            continue  # wartend oder schon getroffen: unsichtbar
        z = 30 + (count - index) * 3
        holder = B.frame(root, {"Name": f"Circle{index}", "AnchorPoint": (0.5, 0.5), "Position": sc(c["x"], c["y"]),
                                "Size": off(radius * 2, radius * 2), "ZIndex": z})
        btn = Inst("TextButton", {"Name": "Button", "BackgroundColor3": combo["color"], "BackgroundTransparency": 0,
                                  "Size": sc(1, 1), "Text": "", "ZIndex": z + 1}, holder)
        B.round(btn)
        B.stroke(btn, C.outline, ST["circleStroke"])
        B.gradient(btn, "button")
        inner = B.frame(btn, {"Name": "Inner", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(0.8, 0.8),
                              "ZIndex": z + 2})
        B.round(inner)
        B.stroke(inner, C.text, 3, 0.15)
        B.label(str(index), {"Name": "Number", "Font": B.F.number, "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                             "Size": sc(0.62, 0.62), "ZIndex": z + 3}, 60, outline=3.5, parent=btn)
        k = c.get("k", 0.5)
        size = 1 + (COMBO["approachRingScale"] - 1) * k
        ring = B.frame(holder, {"Name": "Ring", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": sc(size, size),
                                "ZIndex": z + 2})
        B.round(ring)
        B.stroke(ring, c.get("ringColor", C.text), COMBO["ringThickness"])
    for r in combo.get("ratings", []):
        lab = B.label(r["text"], {"Name": "Rating", "Font": B.F.title, "TextColor3": r["color"], "AnchorPoint": (0.5, 0.5),
                                  "Position": sc(r["x"], r["y"]), "Size": sc(0.24, 0.09), "ZIndex": 60},
                      TS["rating"], outline=ST["bigTextStroke"] - 0.5, parent=root)
        Inst("UIScale", {"Scale": r.get("scale", 1.0)}, lab)
    return root


# ---------------------------------------------------------------------------------------------- Beispiel
def example_state(B, ended=False):
    C = B.C
    you = {
        "owner": TEXTS["you"], "active": 1, "charge": 0.72, "super": 0.57,
        "dinos": [
            {"name": "Tyrannosaurus rex", "rarity": "Legendary", "level": 12, "hp": 1234, "maxHp": 2000},
            {"name": "Velociraptor", "rarity": "Rare", "level": 10, "hp": 900, "maxHp": 900},
            {"name": "Stegosaurus", "rarity": "Uncommon", "level": 9, "hp": 1100, "maxHp": 1100},
        ],
        "statuses": [("Angriff +", True)],
    }
    enemy = {
        "owner": "DinoRivale", "active": 2, "charge": 0.38, "super": 0.3, "trail": (640 + 412) / 1800,
        "dinos": [
            {"name": "Ankylosaurus", "rarity": "Rare", "level": 11, "hp": 0, "maxHp": 1500, "alive": False},
            {"name": "Triceratops", "rarity": "Epic", "level": 11, "hp": 640, "maxHp": 1800},
            {"name": "Spinosaurus", "rarity": "Legendary", "level": 11, "hp": 1900, "maxHp": 1900},
        ],
        "statuses": [("Langsam", False), ("Abwehr −", False)],
    }
    return {
        "mode": "1v1", "arena": "Land-Arena", "time": "1:07", "ended": ended, "you": you, "enemy": enemy,
        "feed": [(TEXTS["koFeed"] % ("Ankylosaurus", "DinoRivale"), C.enemy)],
        "warning": {"phase": "before", "pulse": 0.5, "k": 0.5},
        "subBanner": (TEXTS["blockWarning"], C.block),
        "damage": [((0.68, 0.33), fmt(412), C.damageNormal, TS["damage"])],
    }


def build(ctx):
    B = BattleUtil(ctx)
    th = ctx.th
    arena_standins(ctx, "TyrannosaurusRex", "Triceratops")
    root, _popup = make_guis(ctx, B)
    S = example_state(B)
    build_hud(ctx, B, root, S)
    build_combo(ctx, B, root, {
        "color": th.rarityColor("Legendary"), "specialName": "Königsbiss", "hint": True,
        "circles": [
            {"x": 0.36, "y": 0.42, "state": "gone"},
            {"x": 0.55, "y": 0.33, "state": "active", "k": 0.45},
            {"x": 0.66, "y": 0.58, "state": "waiting"},
        ],
        "ratings": [{"text": "Perfekt!", "color": B.C.ratingPerfect, "x": 0.36, "y": 0.39, "scale": 1.25}],
    })
