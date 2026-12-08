"""kit.py - Nachbau von src/client/UI/Kit.luau und Theme-Hilfen in Python (gleiche Namen und Optionen).

Ein Bildschirm (screens/*.py) baut seinen GUI-Baum mit diesen Funktionen so, wie der Luau-Code ihn baut.
Werte (Farben, Grössen, Schrift, Kit.Settings) kommen bei jedem Lauf frisch aus Theme.luau / Kit.luau.
Angenähert: Animationen als Standbild (Pop-in fertig, Glanz bei fester Drehung, Konfetti mitten im Fall),
3D-Vorschau = Vorschaubild aus build/preview (Forma-Render) statt ViewportFrame.
"""
from __future__ import annotations

import random

import gui as G
from gui import Inst, U, off, sc

WHITE = (255, 255, 255)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


class Th:
    """Theme.luau-Funktionen (rarityColor, variantColor, ...)."""

    def __init__(self, t):
        self.t = t
        self.colors = t.colors
        self.font = t.font
        self.textSize = t.textSize
        self.spacing = t.spacing
        self.corner = t.corner
        self.sizes = t.sizes
        self.strokeWidth = t.strokeWidth
        self.gradients = t.gradients

    def rarityColor(self, rid):
        r = self.t.rarities.get(rid)
        return r["color"] if r else self.colors.textDim

    def rarityName(self, rid):
        r = self.t.rarities.get(rid)
        return r["name"] if r else "?"

    def rarityOrder(self, rid):
        r = self.t.rarities.get(rid)
        return r["order"] if r else 0

    def rarityDark(self, rid, amount=0.42):
        return lerp(self.colors.panelDark, self.rarityColor(rid), amount)

    def rarityStroke(self, rid):
        o = self.rarityOrder(rid)
        return 4.5 if o >= 6 else 3.5 if o >= 4 else 3

    def rarityGlow(self, rid):
        return self.rarityOrder(rid) >= 5

    def variantColor(self, vid):
        v = self.t.variants.get(vid)
        return v["color"] if v else WHITE

    def variantName(self, vid):
        v = self.t.variants.get(vid)
        return v["name"] if v else "Normal"

    def variantTextColor(self, vid):
        if vid == "Shadow":
            return (190, 160, 240)
        if vid == "Galaxy":
            return (180, 150, 255)
        return self.variantColor(vid)

    def statColor(self, stat):
        c = self.colors
        return {"hp": c.statHp, "attack": c.statAttack, "defense": c.statDefense, "speed": c.statSpeed}.get(stat, c.statSpecial)

    def kindColor(self, kind):
        c = self.colors
        # Welle C 08.12.2026: "champion" = Gold (Wochen-Champion), wie Theme.kindColor
        return {"success": c.success, "error": c.danger, "danger": c.danger, "warning": c.warning,
                "champion": c.currency}.get(kind, c.info)

    def emoji(self, name):
        return self.t.emoji.get(name, "")

    def icon_text(self, icon):
        """Icon-Name ("shop") -> Emoji, sonst der Text selbst (Luau: string.match(icon, "^%a+$"))."""
        if icon and icon.isascii() and icon.isalpha():
            return self.t.emoji.get(icon, "•")
        return icon

    @staticmethod
    def luminance(c):
        return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255

    @staticmethod
    def sequence(top, bottom):
        return [(0.0, top), (1.0, bottom)]


HEAVY = {"GothamBold", "GothamBlack", "FredokaOne", "SourceSansBold", "Bangers", "LuckiestGuy"}


class Kit:
    def __init__(self, ctx):
        self.ctx = ctx
        self.th = Th(ctx.theme)
        self.S = ctx.theme.settings
        self._gui = None
        self.layers = {}
        self.rng = random.Random(7)

    # ------------------------------------------------------------------ Grundlagen
    def compute_scale(self):
        s = self.S
        touch = self.ctx.touch
        target = s.targetHeightTouch if touch else s.targetHeightPc
        mn = s.minScaleTouch if touch else s.minScalePc
        h = self.ctx.H - self.ctx.inset_top
        return max(mn, min(h / target, s.maxScale))

    def viewport(self):
        """Virtuelle Grösse des Menü-Bereichs (wie Kit.getViewport)."""
        s = self.compute_scale()
        return ((self.ctx.W - self.ctx.inset_left - self.ctx.inset_right) / s, (self.ctx.H - self.ctx.inset_top) / s)

    def isCompact(self):
        w, h = self.viewport()
        return w < self.S.compactWidth or h < self.S.compactHeight

    def isMobile(self):
        return self.ctx.touch

    def getGui(self):
        if self._gui is None:
            s = self.compute_scale()
            g = self.ctx.screen_gui("DinoMenus", self.ctx.theme.displayOrder)
            root = Inst("Frame", {"Name": "Root", "Size": sc(1 / s, 1 / s), "BackgroundTransparency": 1}, g)
            Inst("UIScale", {"Scale": s}, root)
            tg = self.ctx.screen_gui("DinoToasts", self.ctx.theme.toastDisplayOrder)
            troot = Inst("Frame", {"Name": "Root", "Size": sc(1 / s, 1 / s), "BackgroundTransparency": 1}, tg)
            Inst("UIScale", {"Scale": s}, troot)
            for name, z in self.ctx.theme.layers.items():
                self.layers[name] = Inst("Frame", {"Name": name, "Size": sc(1, 1), "BackgroundTransparency": 1, "ZIndex": z},
                                         troot if name == "toasts" else root)
            self._gui = g
        return self._gui

    def getLayer(self, name):
        self.getGui()
        return self.layers[name]

    def new(self, cls, props=None, parent=None):
        p = dict(props or {})
        special = {k: p.pop(k) for k in ("corner", "stroke", "pad", "list", "grid", "gradient", "textStroke", "onClick") if k in p}
        inst = Inst(cls, {}, None)
        if cls not in G.MODIFIERS and cls != "ScreenGui":
            if "BackgroundTransparency" not in p and "BackgroundColor3" not in p:
                inst["BackgroundTransparency"] = 1
        if cls in G.TEXT_CLASSES:
            inst["Font"] = self.th.font.regular
            inst["TextColor3"] = self.th.colors.text
            inst["TextSize"] = self.th.textSize.body
            inst["Text"] = ""
            inst["TextXAlignment"] = "Left" if cls in ("TextLabel", "TextBox") else "Center"
        for key, v in p.items():
            if v is not None:
                inst[key] = v
        if special.get("corner") is not None:
            Inst("UICorner", {"CornerRadius": (0, special["corner"])}, inst)
        if special.get("stroke") is not None:
            self._stroke(inst, special["stroke"])
        if special.get("pad") is not None:
            self._pad(inst, special["pad"])
        if special.get("list") is not None:
            self._list(inst, special["list"])
        if special.get("grid") is not None:
            g = special["grid"]
            cell = g.get("cell") or (self.th.sizes.cardWidth, self.th.sizes.cardHeight)
            gap = g.get("gap", self.th.spacing.s)
            Inst("UIGridLayout", {"CellSize": off(*cell), "CellPadding": off(gap, gap),
                                  "HorizontalAlignment": g.get("ha", "Left")}, inst)
        if special.get("gradient") is not None and special["gradient"] is not False:
            self.gradient(inst, special["gradient"])
        if cls in ("TextLabel", "TextButton"):
            spec = special.get("textStroke")
            if spec is None and self._auto_outline(inst):
                spec = True
            if spec is not None and spec is not False:
                self._outline(inst, spec, special.get("stroke") is not None)
        if parent is not None:
            parent.add(inst)
        return inst

    def _stroke(self, inst, spec):
        if isinstance(spec, tuple):
            d = {"Color": spec, "Thickness": self.th.strokeWidth.thin}
        elif isinstance(spec, dict):
            d = {"Color": spec.get("color", self.th.colors.outline), "Thickness": spec.get("thickness", self.th.strokeWidth.thin),
                 "Transparency": spec.get("transparency", 0)}
        else:
            d = {"Color": self.th.colors.outline, "Thickness": self.th.strokeWidth.thin}
        d["ApplyStrokeMode"] = "Border"
        return Inst("UIStroke", d, inst)

    def _pad(self, inst, spec):
        if isinstance(spec, (int, float)):
            l = r = t = b = spec
        else:
            l = spec.get("l", spec.get("x", 0))
            r = spec.get("r", spec.get("x", 0))
            t = spec.get("t", spec.get("y", 0))
            b = spec.get("b", spec.get("y", 0))
        Inst("UIPadding", {"PaddingLeft": (0, l), "PaddingRight": (0, r), "PaddingTop": (0, t), "PaddingBottom": (0, b)}, inst)

    def _list(self, inst, s):
        Inst("UIListLayout", {"FillDirection": "Horizontal" if s.get("dir") == "H" else "Vertical",
                              "Padding": (0, s.get("gap", 0)), "HorizontalAlignment": s.get("ha", "Left"),
                              "VerticalAlignment": s.get("va", "Top"), "Wraps": bool(s.get("wrap"))}, inst)

    def gradient(self, inst, spec=True):
        rot = 90
        transp = None
        if spec is True:
            seq = self.th.gradients["button"]
        elif isinstance(spec, list):
            seq = spec
        elif isinstance(spec, tuple) and len(spec) == 2 and isinstance(spec[0], tuple):
            seq = [(0.0, spec[0]), (1.0, spec[1])]
        elif isinstance(spec, dict):
            seq = spec.get("color") or self.th.gradients["button"]
            rot = spec.get("rotation", 90)
            transp = spec.get("transparency")
        else:
            seq = self.th.gradients["button"]
        return Inst("UIGradient", {"Color": seq, "Rotation": rot, "Transparency": transp}, inst)

    def _auto_outline(self, inst):
        if not self.S.textOutline or inst["Font"] not in HEAVY:
            return False
        if not inst["TextScaled"] and inst["TextSize"] < self.ctx.theme.textStroke.minSize:
            return False
        if (inst["TextTransparency"] or 0) > 0.5:
            return False
        return self.th.luminance(inst["TextColor3"]) > 0.55

    def _outline(self, inst, spec, has_border):
        ts = self.ctx.theme.textStroke
        color, thick, transp = ts.color, None, ts.transparency
        if isinstance(spec, tuple):
            color = spec
        elif isinstance(spec, dict):
            color = spec.get("color", color)
            thick = spec.get("thickness")
            transp = spec.get("transparency", transp)
        if has_border:
            inst["TextStrokeColor3"] = color
            inst["TextStrokeTransparency"] = max(transp, 0.1)
            return
        if thick is None:
            thick = max(ts.min, min(inst["TextSize"] * ts.factor, ts.max))
        Inst("UIStroke", {"Name": "TextOutline", "ApplyStrokeMode": "Contextual", "Color": color, "Thickness": thick,
                          "Transparency": transp}, inst)

    def outline(self, inst, spec=True):
        has_border = any(c.cls == "UIStroke" and c.get("ApplyStrokeMode") == "Border" for c in inst.children)
        self._outline(inst, spec, has_border)

    # ------------------------------------------------------------------ Knöpfe und kleine Bausteine
    def buttonStyle(self, name):
        c = self.th.colors
        return {"primary": (c.accent, 0), "success": (c.success, 0), "danger": (c.danger, 0), "info": (c.info, 0),
                "ghost": (c.panelLight, 0.35)}.get(name, (c.secondary, 0))

    def button(self, parent=None, text="", style="secondary", width=120, height=None, size=None, textSize=None,
               layoutOrder=0, position=None, anchor=None, name="Button", enabled=True, bold=True, font=None, icon=None,
               round=False, zIndex=1, hover=False):
        th = self.th
        bg, tr = self.buttonStyle(style)
        if icon:
            pre = th.icon_text(icon)
            text = f"{pre} {text}" if text else pre
        if not enabled:
            bg, tr = th.colors.disabled, 0
        if hover:
            bg = lerp(bg, WHITE, 0.14)
        b = self.new("TextButton", {
            "Name": name, "Size": size or off(width, height or th.sizes.buttonHeight), "Position": position,
            "AnchorPoint": anchor, "LayoutOrder": layoutOrder, "BackgroundColor3": bg, "BackgroundTransparency": tr,
            "Text": text, "TextColor3": th.colors.disabledText if not enabled else th.colors.text,
            "TextSize": textSize or th.textSize.body + 1,
            "Font": font or (th.font.regular if bold is False else th.font.title), "TextWrapped": True, "ZIndex": zIndex,
            "corner": th.corner.round if round else th.corner.m,
            "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.button},
            "gradient": th.gradients["button"], "textStroke": {"color": th.colors.outline},
        }, parent)
        if hover:
            Inst("UIScale", {"Name": "PressScale", "Scale": self.ctx.theme.anim.hoverScale}, b)
        return b

    def label(self, parent=None, text="", textSize=None, color=None, bold=False, align="Left", valign="Center", wrap=True,
              size=None, position=None, layoutOrder=0, name="Label", rich=False, anchor=None, zIndex=1, title=False,
              font=None, outline=None, truncate=False):
        th = self.th
        ts = textSize or th.textSize.body
        return self.new("TextLabel", {
            "Name": name, "Text": text, "TextSize": ts, "TextColor3": color or th.colors.text,
            "Font": font or (th.font.title if title else th.font.bold if bold else th.font.regular),
            "TextWrapped": wrap, "TextXAlignment": align, "TextYAlignment": valign,
            "Size": size or (U(1, 0, 0, 0) if wrap else U(1, 0, 0, ts + 6)),
            "AutomaticSize": "Y" if size is None and wrap else "None", "Position": position, "AnchorPoint": anchor,
            "LayoutOrder": layoutOrder, "ZIndex": zIndex, "TextTruncate": "AtEnd" if truncate else "None",
            "textStroke": outline,
        }, parent)

    def pill(self, parent, text, color=None, textColor=None):
        th = self.th
        f = self.new("Frame", {"Name": "Pill", "AutomaticSize": "XY", "Size": off(0, 0),
                               "BackgroundColor3": color or th.colors.panelLight, "corner": th.corner.round,
                               "stroke": {"color": th.colors.outline, "thickness": 1.5},
                               "pad": {"l": 7, "r": 7, "t": 2, "b": 2}}, parent)
        self.new("TextLabel", {"Name": "Text", "AutomaticSize": "XY", "Size": off(0, 0), "Text": text,
                               "TextSize": th.textSize.tiny, "Font": th.font.title,
                               "TextColor3": textColor or th.colors.textDark}, f)
        return f

    def header(self, parent, text, layoutOrder=0):
        return self.label(parent=parent, name="Header", text=text, textSize=self.th.textSize.large, title=True,
                          layoutOrder=layoutOrder)

    def statRow(self, parent, labelText, valueText, valueColor=None, layoutOrder=0):
        th = self.th
        row = self.new("Frame", {"Name": "StatRow", "Size": U(1, 0, 0, 24), "LayoutOrder": layoutOrder}, parent)
        self.new("TextLabel", {"Name": "Name", "Size": U(0.55, 0, 1, 0), "Text": labelText,
                               "TextColor3": th.colors.textDim, "TextSize": th.textSize.small + 1}, row)
        self.new("TextLabel", {"Name": "Value", "AnchorPoint": (1, 0), "Position": sc(1, 0), "Size": U(0.45, 0, 1, 0),
                               "Text": valueText, "TextColor3": valueColor or th.colors.text,
                               "TextSize": th.textSize.small + 1, "Font": th.font.bold, "TextXAlignment": "Right"}, row)
        return row

    def scrollList(self, parent=None, size=None, position=None, gap=None, pad=None, name="List", layoutOrder=0, color=None):
        th = self.th
        return self.new("ScrollingFrame", {
            "Name": name, "Size": size or sc(1, 1), "Position": position, "LayoutOrder": layoutOrder,
            "BackgroundColor3": color, "BackgroundTransparency": 0 if color else 1,
            "list": {"dir": "V", "gap": th.spacing.s if gap is None else gap}, "pad": pad,
            "corner": th.corner.m if color else None,
            "stroke": {"color": th.colors.stroke, "thickness": th.strokeWidth.thin} if color else None,
        }, parent)

    def scrollGrid(self, parent=None, size=None, position=None, cell=None, gap=None, pad=None, name="Grid", ha="Left", layoutOrder=0):
        return self.new("ScrollingFrame", {
            "Name": name, "Size": size or sc(1, 1), "Position": position, "LayoutOrder": layoutOrder,
            "grid": {"cell": cell, "gap": self.th.spacing.s if gap is None else gap, "ha": ha}, "pad": pad,
        }, parent)

    def progress(self, parent=None, size=None, position=None, value=0, color=None, text="", layoutOrder=0, height=20):
        th = self.th
        track = self.new("Frame", {"Name": "Progress", "Size": size or U(1, 0, 0, height), "Position": position,
                                   "LayoutOrder": layoutOrder, "BackgroundColor3": th.colors.panelDark,
                                   "BackgroundTransparency": 0, "corner": th.corner.round,
                                   "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.thin},
                                   "ClipsDescendants": True}, parent)
        self.new("Frame", {"Name": "Fill", "Size": sc(max(0, min(1, value)), 1), "BackgroundColor3": color or th.colors.success,
                           "BackgroundTransparency": 0, "corner": th.corner.round, "gradient": th.gradients["button"]}, track)
        self.new("TextLabel", {"Name": "Text", "Size": sc(1, 1), "Text": text, "TextSize": th.textSize.small,
                               "Font": th.font.title, "TextXAlignment": "Center", "ZIndex": 2,
                               "textStroke": {"thickness": 1.5}}, track)
        return track

    def textBox(self, parent=None, placeholder="", size=None, position=None, layoutOrder=0, text=""):
        th = self.th
        f = self.new("Frame", {"Name": "TextBox", "Size": size or U(1, 0, 0, th.sizes.buttonHeightSmall), "Position": position,
                               "LayoutOrder": layoutOrder, "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0,
                               "corner": th.corner.m, "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.thin}}, parent)
        self.new("TextBox", {"Name": "Input", "Size": U(1, -16, 1, 0), "Position": off(8, 0), "Text": text or placeholder,
                             "TextColor3": th.colors.text if text else th.colors.textDim, "TextXAlignment": "Left"}, f)
        return f

    def chip(self, parent=None, text="", color=None, selected=False, layoutOrder=0, width=None, height=34):
        th = self.th
        acc = color or th.colors.accent
        return self.new("TextButton", {
            "Name": "Chip", "AutomaticSize": "None" if width else "X", "Size": off(width or 0, height),
            "LayoutOrder": layoutOrder, "BackgroundColor3": acc if selected else th.colors.panelLight,
            "BackgroundTransparency": 0 if selected else 0.25, "Text": text, "TextSize": th.textSize.small,
            "Font": th.font.title, "TextColor3": th.colors.text, "corner": th.corner.round,
            "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.thin}, "gradient": th.gradients["button"],
            "textStroke": {"color": th.colors.outline}, "pad": {"l": 12, "r": 12},
        }, parent)

    def tabs(self, parent=None, items=(), selected=None, size=None, position=None, layoutOrder=0, height=None, badges=None):
        th = self.th
        h = height or th.sizes.tabHeight
        frame = self.new("ScrollingFrame", {"Name": "Tabs", "Size": size or U(1, 0, 0, h), "Position": position,
                                            "LayoutOrder": layoutOrder, "ScrollBarThickness": 0,
                                            "list": {"dir": "H", "gap": th.spacing.s, "va": "Center"},
                                            "pad": {"l": 4, "r": 4}}, parent)
        for i, item in enumerate(items):
            text = item["text"]
            if item.get("icon"):
                text = f"{th.icon_text(item['icon'])} {text}"
            active = item["id"] == selected
            b = self.new("TextButton", {
                "Name": "Tab_" + item["id"], "AutomaticSize": "X", "Size": off(0, h - 6), "LayoutOrder": i + 1,
                "BackgroundColor3": th.colors.accent if active else th.colors.panelLight,
                "BackgroundTransparency": 0 if active else 0.2, "Text": text, "TextSize": th.textSize.body,
                "Font": th.font.title, "TextColor3": th.colors.text, "corner": th.corner.m,
                "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.thin}, "gradient": th.gradients["button"],
                "textStroke": {"color": th.colors.outline}, "pad": {"l": 14, "r": 14},
            }, frame)
            if badges and item["id"] in badges:
                self.new("TextLabel", {"Name": "Badge", "AnchorPoint": (1, 0), "Position": U(1, 2, 0, -2), "Size": off(20, 20),
                                       "BackgroundColor3": th.colors.danger, "BackgroundTransparency": 0,
                                       "Text": badges[item["id"]], "TextSize": th.textSize.tiny + 1, "Font": th.font.title,
                                       "TextXAlignment": "Center", "ZIndex": 3, "corner": th.corner.round,
                                       "stroke": {"color": th.colors.outline, "thickness": 2}}, b)
        return frame

    def toggle(self, parent=None, label="", value=False, layoutOrder=0, description=None):
        th = self.th
        row = self.new("Frame", {"Name": "Toggle", "Size": U(1, 0, 0, 58 if description else th.sizes.rowHeight),
                                 "LayoutOrder": layoutOrder, "BackgroundColor3": th.colors.panel, "BackgroundTransparency": 0,
                                 "corner": th.corner.m, "stroke": {"color": th.colors.stroke, "thickness": th.strokeWidth.thin}}, parent)
        self.new("TextLabel", {"Name": "Label", "Position": off(12, 6 if description else 0),
                               "Size": U(1, -90, 0, 22 if description else th.sizes.rowHeight), "Text": label,
                               "TextSize": th.textSize.body, "Font": th.font.bold}, row)
        if description:
            self.new("TextLabel", {"Name": "Description", "Position": off(12, 28), "Size": U(1, -90, 0, 22),
                                   "Text": description, "TextSize": th.textSize.small, "TextColor3": th.colors.textDim,
                                   "TextTruncate": "AtEnd"}, row)
        sw = self.new("TextButton", {"Name": "Switch", "AnchorPoint": (1, 0.5), "Position": U(1, -12, 0.5, 0), "Size": off(62, 34),
                                     "BackgroundColor3": th.colors.success if value else th.colors.disabled,
                                     "BackgroundTransparency": 0, "Text": "", "corner": th.corner.round,
                                     "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.thin},
                                     "gradient": th.gradients["button"]}, row)
        self.new("Frame", {"Name": "Knob", "AnchorPoint": (0, 0.5), "Position": U(1, -29, 0.5, 0) if value else U(0, 3, 0.5, 0),
                           "Size": off(26, 26), "BackgroundColor3": WHITE, "BackgroundTransparency": 0, "corner": th.corner.round,
                           "stroke": {"color": th.colors.outline, "thickness": 2}}, sw)
        return row

    def slider(self, parent=None, label="", value=0.5, valueText=None, layoutOrder=0):
        th = self.th
        row = self.new("Frame", {"Name": "Slider", "Size": U(1, 0, 0, 66), "LayoutOrder": layoutOrder,
                                 "BackgroundColor3": th.colors.panel, "BackgroundTransparency": 0, "corner": th.corner.m,
                                 "stroke": {"color": th.colors.stroke, "thickness": th.strokeWidth.thin}}, parent)
        self.new("TextLabel", {"Position": off(12, 6), "Size": U(0.6, 0, 0, 22), "Text": label, "Font": th.font.title}, row)
        self.new("TextLabel", {"AnchorPoint": (1, 0), "Position": U(1, -12, 0, 6), "Size": U(0.35, 0, 0, 22),
                               "Text": valueText or f"{round(value * 100)} %", "TextXAlignment": "Right",
                               "TextColor3": th.colors.textDim}, row)
        bar = self.new("TextButton", {"Name": "Bar", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, -10), "Size": U(1, -28, 0, 16),
                                      "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0, "Text": "",
                                      "corner": th.corner.round, "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.thin}}, row)
        self.new("Frame", {"Size": sc(value, 1), "BackgroundColor3": th.colors.accent, "BackgroundTransparency": 0,
                           "corner": th.corner.round, "gradient": th.gradients["button"]}, bar)
        self.new("Frame", {"AnchorPoint": (0.5, 0.5), "Position": U(value, 0, 0.5, 0), "Size": off(28, 28), "BackgroundColor3": WHITE,
                           "BackgroundTransparency": 0, "corner": th.corner.round, "ZIndex": 2,
                           "stroke": {"color": th.colors.outline, "thickness": 2}}, bar)
        return row

    # ------------------------------------------------------------------ Fenster, Dialog, Meldung
    def window(self, title="", width=None, height=None, icon=None, color=None, layer="windows", name=None, dim=True):
        """Offenes Fenster (Endzustand nach dem Pop-in). Rückgabe: dict frame, content, headerRight, header, dim."""
        th = self.th
        maxw = width or th.sizes.windowMaxWidth
        maxh = height or th.sizes.windowMaxHeight
        d = self.new("TextButton", {"Name": (name or title) + "Dim", "Size": sc(1, 1), "BackgroundColor3": th.colors.overlay,
                                    "BackgroundTransparency": 0.45 if dim else 1, "Text": ""}, self.getLayer(layer))
        frame = self.new("Frame", {"Name": "Window", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": U(0.95, 0, 0.94, 0),
                                   "BackgroundColor3": th.colors.window, "BackgroundTransparency": 0, "ClipsDescendants": True,
                                   "corner": th.corner.l, "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.window},
                                   "gradient": th.sequence(WHITE, (170, 175, 195))}, d)
        Inst("UISizeConstraint", {"MaxSize": (maxw, maxh)}, frame)
        band = color or th.colors.header
        hh = th.sizes.headerHeight
        header = self.new("Frame", {"Name": "Header", "Size": U(1, 0, 0, hh), "BackgroundColor3": band, "BackgroundTransparency": 0,
                                    "corner": th.corner.l, "gradient": th.sequence(WHITE, (200, 200, 210))}, frame)
        self.new("Frame", {"Name": "HeaderFill", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0.5, 0),
                           "BackgroundColor3": band, "BackgroundTransparency": 0,
                           "gradient": th.sequence((228, 228, 233), (200, 200, 210))}, header)
        self.new("Frame", {"Name": "HeaderLine", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, 3),
                           "BackgroundColor3": th.colors.outline, "BackgroundTransparency": 0, "ZIndex": 2}, header)
        prefix = (th.icon_text(icon) + " ") if icon else ""
        self.new("TextLabel", {"Name": "Title", "Position": off(18, 0), "Size": U(1, -150, 1, -3), "Text": prefix + title,
                               "TextSize": th.textSize.title, "Font": th.font.title, "TextTruncate": "AtEnd", "ZIndex": 2,
                               "textStroke": {"color": th.colors.outline, "thickness": 3}}, header)
        right = self.new("Frame", {"Name": "HeaderRight", "AnchorPoint": (1, 0.5), "Position": U(1, -(th.sizes.closeButton + 16), 0.5, -1),
                                   "Size": off(0, 40), "AutomaticSize": "X", "ZIndex": 2,
                                   "list": {"dir": "H", "gap": 6, "ha": "Right", "va": "Center"}}, header)
        cs = th.sizes.closeButton - 8
        self.new("TextButton", {"Name": "Close", "AnchorPoint": (1, 0.5), "Position": U(1, -8, 0.5, -1), "Size": off(cs, cs),
                                "BackgroundColor3": th.colors.danger, "BackgroundTransparency": 0, "Text": "X",
                                "TextSize": th.textSize.header + 2, "Font": th.font.title, "corner": th.corner.m,
                                "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.button},
                                "gradient": th.gradients["button"], "textStroke": {"color": th.colors.outline}, "ZIndex": 3}, header)
        content = self.new("Frame", {"Name": "Content", "Position": off(0, hh), "Size": U(1, 0, 1, -hh), "pad": th.spacing.m}, frame)
        return {"frame": frame, "content": content, "headerRight": right, "header": header, "dim": d}

    def confirm(self, title="Bestätigen", message=None, lines=None, confirmText="OK", cancelText="Abbrechen", kind="primary",
                width=460, build=None, alert=False):
        th = self.th
        d = self.new("TextButton", {"Name": "ConfirmDim", "Size": sc(1, 1), "BackgroundColor3": th.colors.overlay,
                                    "BackgroundTransparency": 0.35, "Text": ""}, self.getLayer("overlay"))
        frame = self.new("Frame", {"Name": "Confirm", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": U(0.92, 0, 0, 0),
                                   "AutomaticSize": "Y", "BackgroundColor3": th.colors.window, "BackgroundTransparency": 0,
                                   "corner": th.corner.l, "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.window},
                                   "gradient": th.sequence(WHITE, (170, 175, 195)), "pad": th.spacing.l,
                                   "list": {"dir": "V", "gap": th.spacing.m}}, d)
        Inst("UISizeConstraint", {"MaxSize": (width, 4000)}, frame)
        self.label(parent=frame, name="Title", text=title, textSize=th.textSize.header + 2, title=True, align="Center",
                   color=lerp(th.colors.danger, WHITE, 0.35) if kind == "danger" else th.colors.text,
                   outline={"color": th.colors.outline, "thickness": 3}, layoutOrder=1)
        msg = "\n".join(lines) if lines else message
        if msg:
            self.label(parent=frame, name="Message", text=msg, color=th.colors.textDim, align="Left" if lines else "Center", layoutOrder=2)
        custom = self.new("Frame", {"Name": "Custom", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "LayoutOrder": 3,
                                    "list": {"dir": "V", "gap": th.spacing.s}}, frame)
        if build:
            build(custom)
        row = self.new("Frame", {"Name": "Buttons", "Size": U(1, 0, 0, th.sizes.buttonHeight + 4), "LayoutOrder": 4,
                                 "list": {"dir": "H", "gap": th.spacing.m, "ha": "Center"}}, frame)
        has_cancel = cancelText and not alert
        bw = U(0.5, -6, 1, 0) if has_cancel else U(0.6, 0, 1, 0)
        if has_cancel:
            self.button(parent=row, text=cancelText, style="secondary", size=bw, layoutOrder=1)
        self.button(parent=row, text=confirmText, style=kind, size=bw, layoutOrder=2)
        return {"frame": frame, "content": custom}

    def toast(self, text, kind="info", index=0):
        th = self.th
        lay = self.getLayer("toasts")
        cont = lay.find("ToastContainer")
        if cont is None:
            cont = self.new("Frame", {"Name": "ToastContainer", "AnchorPoint": (0.5, 0), "Position": U(0.5, 0, 0, self.S.toastTop),
                                      "Size": off(380, 0), "AutomaticSize": "Y", "list": {"dir": "V", "gap": 6, "ha": "Center"}}, lay)
        col = th.kindColor(kind)
        t = self.new("CanvasGroup", {"Name": "Toast", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y",
                                     "BackgroundColor3": lerp(th.colors.panelDark, col, 0.25), "BackgroundTransparency": 0.02,
                                     "corner": th.corner.l, "stroke": {"color": col, "thickness": 3}, "LayoutOrder": index}, cont)
        self.new("TextLabel", {"Name": "Text", "Size": U(1, 0, 0, 0), "AutomaticSize": "Y", "Text": text, "TextWrapped": True,
                               "Font": th.font.bold, "TextXAlignment": "Center", "textStroke": {"color": th.colors.outline},
                               "pad": {"l": 16, "r": 16, "t": 10, "b": 10}}, t)
        return t

    # ------------------------------------------------------------------ Dino-Vorschau und Karte
    def dinoViewport(self, parent=None, dinoId=None, silhouette=False, size=None, position=None, anchor=None, zIndex=1, layoutOrder=0):
        import assets
        img = assets.dino_image(dinoId, silhouette, self.th.colors.silhouette) if dinoId else None
        vp = self.new("ViewportFrame", {"Name": "DinoViewport", "Size": size or sc(1, 1), "Position": position, "AnchorPoint": anchor,
                                        "ZIndex": zIndex, "LayoutOrder": layoutOrder, "BackgroundTransparency": 1}, parent)
        vp.p["_img"] = img
        if img is None and dinoId:
            self.new("TextLabel", {"Size": sc(1, 1), "Text": "?" if silhouette else dinoId[:1], "TextSize": self.th.textSize.huge,
                                   "Font": self.th.font.title, "TextXAlignment": "Center", "ZIndex": zIndex + 1}, vp)
        return vp

    def shine(self, target, color, rotation=35):
        """Kit.shine als Standbild: Verlauf (Farbe, weisser Streifen, Farbe) bei fester Drehung."""
        return Inst("UIGradient", {"Name": "Shine", "Rotation": rotation,
                                   "Color": [(0, color), (0.42, color), (0.5, WHITE), (0.58, color), (1, color)]}, target)

    def dinoCard(self, parent=None, dino=None, small=False, silhouette=False, hiddenName=None, subtitle=None, showFlags=True,
                 layoutOrder=0, name="DinoCard", width=None, height=None, selected=False, dimmed=False):
        th = self.th
        dino = dino or {}
        w = width or (th.sizes.cardWidthSmall if small else th.sizes.cardWidth)
        h = height or (th.sizes.cardHeightSmall if small else th.sizes.cardHeight)
        vh = int(h * 0.6)
        r = dino.get("rarity", "Common")
        card = self.new("TextButton", {"Name": name, "Size": off(w, h), "LayoutOrder": layoutOrder,
                                       "BackgroundColor3": th.colors.silhouetteBg if silhouette else th.rarityDark(r),
                                       "BackgroundTransparency": 0, "Text": "", "ClipsDescendants": True, "corner": th.corner.m,
                                       "gradient": th.sequence(WHITE, (150, 150, 165))}, parent)
        glow = not selected and not silhouette and th.rarityGlow(r) and r != "Secret"
        st = Inst("UIStroke", {"ApplyStrokeMode": "Border", "Thickness": 4 if selected else (2 if silhouette else th.rarityStroke(r)),
                               "Color": WHITE if (selected or glow) else (th.colors.stroke if silhouette else th.rarityColor(r))}, card)
        if r == "Secret" and not silhouette and not selected:
            Inst("UIGradient", {"Rotation": 30, "Color": [(0, (255, 90, 90)), (0.25, (255, 220, 60)), (0.5, (80, 230, 120)),
                                                         (0.75, (80, 160, 255)), (1, (220, 100, 255))]}, st)
        if glow:
            self.shine(st, th.rarityColor(r))
        area = self.new("Frame", {"Name": "ModelArea", "Position": off(3, 3), "Size": U(1, -6, 0, vh),
                                  "BackgroundColor3": th.colors.silhouetteBg if silhouette else th.colors.panelDark,
                                  "BackgroundTransparency": 0.2 if silhouette else 0.6, "corner": th.corner.s, "ClipsDescendants": True}, card)
        if dino.get("dinoId"):
            self.dinoViewport(parent=area, dinoId=dino["dinoId"], silhouette=silhouette, zIndex=2)
        if not silhouette:
            if dino.get("level") is not None:
                self.new("TextLabel", {"Name": "Level", "Position": off(6, 5), "Size": off(60, 16), "Text": f"Lv {dino['level']}",
                                       "TextSize": th.textSize.small, "Font": th.font.title, "ZIndex": 4, "textStroke": {"thickness": 1.5}}, card)
            v = dino.get("variant", "None")
            if v != "None":
                vl = self.new("TextLabel", {"Name": "Variant", "AnchorPoint": (1, 0), "Position": U(1, -6, 0, 5),
                                            "Size": off(max(20, w - 56), 16), "Text": th.variantName(v),
                                            "TextSize": th.textSize.small, "TextScaled": True, "Font": th.font.title,
                                            "TextColor3": th.variantTextColor(v), "TextXAlignment": "Right", "ZIndex": 4,
                                            "textStroke": {"thickness": 1.5}}, card)
                Inst("UITextSizeConstraint", {"MaxTextSize": th.textSize.small, "MinTextSize": 9}, vl)
            if showFlags and dino.get("flags"):
                fl = self.new("Frame", {"Name": "Flags", "AnchorPoint": (0, 1), "Position": U(0, 6, 0, vh - 2), "Size": U(1, -12, 0, 14),
                                        "ZIndex": 4, "list": {"dir": "H", "gap": 3, "va": "Bottom"}}, card)
                for text, col in dino["flags"][:2]:
                    self.pill(fl, text, col)
        nm = hiddenName or ("???" if silhouette else dino.get("name", dino.get("dinoId", "")))
        self.new("TextLabel", {"Name": "Name", "Position": off(6, vh + 5), "Size": U(1, -12, 0, 18), "Text": nm,
                               "TextSize": th.textSize.small if small else th.textSize.body - 1, "Font": th.font.bold,
                               "TextColor3": th.colors.textDim if silhouette else th.colors.text, "TextXAlignment": "Center",
                               "TextTruncate": "AtEnd", "ZIndex": 4, "textStroke": {"thickness": 1.5}}, card)
        self.new("TextLabel", {"Name": "Rarity", "Position": off(6, vh + 22), "Size": U(1, -12, 0, 16),
                               "Text": subtitle if subtitle is not None else ("" if silhouette else th.rarityName(r)),
                               "TextSize": th.textSize.small - 1, "Font": th.font.title,
                               "TextColor3": th.colors.textDim if silhouette else th.rarityColor(r), "TextXAlignment": "Center",
                               "TextTruncate": "AtEnd", "ZIndex": 4, "textStroke": {"thickness": 1.5}}, card)
        if selected:
            self.new("Frame", {"Name": "Selected", "Size": sc(1, 1), "BackgroundColor3": WHITE, "BackgroundTransparency": 0.82,
                               "ZIndex": 8, "corner": th.corner.m}, card)
        if dimmed:
            self.new("Frame", {"Name": "Dim", "Size": sc(1, 1), "BackgroundColor3": (0, 0, 0), "BackgroundTransparency": 0.55, "ZIndex": 9}, card)
        return card

    def pagedGrid(self, parent=None, size=None, position=None, cell=None, gap=None, items=(), build=None, page=1, pages=1, layoutOrder=0):
        """Kit.pagedGrid: Raster + Seiten-Leiste (nur wenn pages > 1). build(container, item, index) baut eine Zelle."""
        th = self.th
        frame = self.new("Frame", {"Name": "PagedGrid", "Size": size or sc(1, 1), "Position": position, "LayoutOrder": layoutOrder}, parent)
        nav_h = 40
        scroll = self.new("ScrollingFrame", {"Name": "Scroll", "Size": U(1, 0, 1, -nav_h - 4) if pages > 1 else sc(1, 1),
                                             "grid": {"cell": cell, "gap": th.spacing.s if gap is None else gap},
                                             "pad": {"l": 2, "r": 8, "t": 2, "b": 4}}, frame)
        for i, it in enumerate(items):
            build(scroll, it, i + 1)
        if pages > 1:
            nav = self.new("Frame", {"Name": "Nav", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, nav_h),
                                     "list": {"dir": "H", "gap": th.spacing.m, "ha": "Center", "va": "Center"}}, frame)
            self.button(parent=nav, text="<", width=56, height=36, layoutOrder=1, enabled=page > 1)
            self.new("TextLabel", {"Name": "PageLabel", "LayoutOrder": 2, "Size": off(120, 36), "Text": f"Seite {page} / {pages}",
                                   "TextXAlignment": "Center", "Font": th.font.bold, "TextColor3": th.colors.textDim}, nav)
            self.button(parent=nav, text=">", width=56, height=36, layoutOrder=3, enabled=page < pages)
        return frame

    # ------------------------------------------------------------------ Roblox-Stil: Icons, Knöpfe, Pillen, Konfetti
    def icon(self, parent=None, name=None, emoji=None, size=32, position=None, anchor=None, zIndex=1, layoutOrder=0, textSize=None):
        text = self.th.emoji(name) if name else (emoji or "•")
        sz = size if isinstance(size, tuple) else off(size, size)
        return self.new("TextLabel", {"Name": "Icon", "Text": text, "Size": sz, "Position": position, "AnchorPoint": anchor,
                                      "ZIndex": zIndex, "LayoutOrder": layoutOrder, "TextScaled": textSize is None,
                                      "TextSize": textSize or 24, "Font": self.th.font.title, "TextXAlignment": "Center",
                                      "textStroke": False}, parent)

    def _icon_kw(self, icon):
        if icon and icon.isascii() and icon.isalpha():
            return {"name": icon}
        return {"emoji": icon}

    def iconButton(self, parent=None, icon="star", text=None, color=None, size=None, layoutOrder=0, position=None, anchor=None,
                   name="IconButton", zIndex=1, round=False, badge=None):
        th = self.th
        s = size or th.sizes.hudSideButton
        b = self.new("TextButton", {"Name": name, "Size": off(s, s), "Position": position, "AnchorPoint": anchor,
                                    "LayoutOrder": layoutOrder, "BackgroundColor3": color or th.colors.info,
                                    "BackgroundTransparency": 0, "Text": "", "ZIndex": zIndex,
                                    "corner": th.corner.round if round else th.corner.l,
                                    "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.button},
                                    "gradient": th.gradients["button"]}, parent)
        self.icon(parent=b, size=sc(0.62, 0.62), position=sc(0.5, 0.42 if text else 0.5), anchor=(0.5, 0.5), zIndex=zIndex + 1,
                  **self._icon_kw(icon))
        if text:
            self.new("TextLabel", {"Name": "Caption", "AnchorPoint": (0.5, 1), "Position": U(0.5, 0, 1, 6), "Size": U(1, 14, 0, 18),
                                   "Text": text, "TextSize": th.textSize.small, "Font": th.font.title, "TextXAlignment": "Center",
                                   "ZIndex": zIndex + 2, "textStroke": {"thickness": 2}}, b)
        if badge is not None:
            self.new("TextLabel", {"Name": "Badge", "AnchorPoint": (1, 0), "Position": U(1, 6, 0, -6), "Size": off(22, 22),
                                   "AutomaticSize": "X", "BackgroundColor3": th.colors.danger, "BackgroundTransparency": 0,
                                   "Text": badge, "TextSize": th.textSize.small, "Font": th.font.title, "TextXAlignment": "Center",
                                   "ZIndex": zIndex + 3, "corner": th.corner.round, "stroke": {"color": th.colors.outline, "thickness": 2},
                                   "pad": {"l": 4, "r": 4}}, b)
        return b

    def statPill(self, parent=None, icon="currency", text="", color=None, width=160, height=None, plus=False, layoutOrder=0,
                 position=None, anchor=None, name="StatPill", textColor=None):
        th = self.th
        h = height or th.sizes.hudPillHeight
        f = self.new("TextButton", {"Name": name, "Size": off(width, h), "Position": position, "AnchorPoint": anchor,
                                    "LayoutOrder": layoutOrder, "BackgroundColor3": th.colors.panelDark, "BackgroundTransparency": 0.1,
                                    "Text": "", "corner": th.corner.round,
                                    "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.button},
                                    "pad": {"l": h + 4, "r": h + 2 if plus else 14}}, parent)
        circ = self.new("Frame", {"Name": "IconCircle", "AnchorPoint": (0, 0.5), "Position": U(0, -h - 8, 0.5, 0), "Size": off(h + 4, h + 4),
                                  "BackgroundColor3": color or th.colors.currency, "BackgroundTransparency": 0, "corner": th.corner.round,
                                  "stroke": {"color": th.colors.outline, "thickness": th.strokeWidth.button},
                                  "gradient": th.gradients["button"], "ZIndex": 2}, f)
        self.icon(parent=circ, size=sc(0.7, 0.7), position=sc(0.5, 0.5), anchor=(0.5, 0.5), zIndex=3, **self._icon_kw(icon))
        self.new("TextLabel", {"Name": "Value", "Size": sc(1, 1), "Text": text, "TextSize": int(h * 0.55), "Font": th.font.title,
                               "TextColor3": textColor or th.colors.text, "TextXAlignment": "Center", "ZIndex": 2,
                               "textStroke": {"thickness": 2}}, f)
        if plus:
            self.new("TextButton", {"Name": "Plus", "AnchorPoint": (1, 0.5), "Position": U(1, h - 2, 0.5, 0), "Size": off(h - 6, h - 6),
                                    "BackgroundColor3": th.colors.success, "BackgroundTransparency": 0, "Text": "+",
                                    "TextSize": int(h * 0.7), "Font": th.font.title, "ZIndex": 3, "corner": th.corner.round,
                                    "stroke": {"color": th.colors.outline, "thickness": 2}, "gradient": th.gradients["button"],
                                    "textStroke": {"color": th.colors.outline}}, f)
        return f

    def confetti(self, parent=None, count=None, stars=10, colors=None, seed=3, progress=0.45):
        """Kit.confetti als Standbild: Stücke mitten im Fall (progress 0..1), Funkel-Sterne."""
        rng = random.Random(seed)
        cols = colors or [(255, 80, 80), (255, 200, 40), (80, 220, 100), (60, 170, 255), (190, 110, 255), (255, 120, 210)]
        holder = self.new("Frame", {"Name": "Confetti", "Size": sc(1, 1), "ZIndex": 50, "ClipsDescendants": True},
                          parent or self.getLayer("toasts"))
        n = count or self.S.confettiCount
        for i in range(n):
            x0 = rng.uniform(0, 1)
            y0 = rng.uniform(-0.15, -0.02)
            t = min(1.0, progress * rng.uniform(0.8, 1.3))
            x = x0 + rng.uniform(-0.18, 0.18) * t
            y = y0 + (1.12 - y0) * t * t
            self.new("Frame", {"Name": "Piece", "AnchorPoint": (0.5, 0.5), "Position": sc(x, y), "Size": off(rng.randint(7, 11), rng.randint(12, 18)),
                               "BackgroundColor3": cols[i % len(cols)], "BackgroundTransparency": 0, "Rotation": rng.uniform(0, 360),
                               "ZIndex": 51, "corner": 2}, holder)
        for _ in range(stars):
            self.new("TextLabel", {"Name": "Sparkle", "AnchorPoint": (0.5, 0.5), "Position": sc(rng.uniform(0.2, 0.8), rng.uniform(0.2, 0.7)),
                                   "Size": off(40, 40), "Text": "✦", "TextSize": rng.randint(22, 40), "Font": self.th.font.title,
                                   "TextColor3": (255, 250, 210), "TextXAlignment": "Center", "ZIndex": 52, "Rotation": 45 * rng.random(),
                                   "textStroke": False}, holder)
        return holder
