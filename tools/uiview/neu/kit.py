"""kit.py (neu) - Python-Nachbau von src/client/UIStyle/Kit (Base, Button, Panel, Card, Grid, Widgets).

Baut denselben Instanz-Baum wie die Luau-Module (gleiche Namen, Grössen, Farben, Reihenfolge) mit gui.Inst aus
tools/uiview (nur importiert, nicht geändert). Bewegte Effekte erscheinen als Standbild zu einer festen Zeit
`t` (Sweep, Puls, Funken, Strahlen). Ehrlich angenähert: siehe NOTES in neu.py.
"""
from __future__ import annotations

import math

import gui as G
import theme as TH

T = TH.TH
C = T["colors"]
S = T["sizes"]
ROUND = 999


def U(xs=0.0, xo=0.0, ys=0.0, yo=0.0):
    return G.U(xs, xo, ys, yo)


def off(x, y):
    return G.off(x, y)


def sc(x, y):
    return G.sc(x, y)


def gradient_props(spec):
    """Wie Base.gradient: Paar {top,bottom} (senkrecht) | {color, rotation, transparency}."""
    if isinstance(spec, dict) and "top" in spec:
        return {"Color": [(0, spec["top"]), (1, spec["bottom"])], "Rotation": 90}
    p = {"Rotation": spec.get("rotation", 90)}
    if spec.get("color") is not None:
        p["Color"] = spec["color"]
    if spec.get("transparency") is not None:
        p["Transparency"] = spec["transparency"]
    return p


def _load_emoji():
    """Config/UiIcons.luau: Abschnitt UiIcons.emoji (name = "Emoji")."""
    import os
    import re
    path = os.path.join(TH.ROOT, "src", "shared", "Config", "UiIcons.luau")
    src = open(path, encoding="utf-8").read()
    part = src.split("UiIcons.emoji", 1)[1]
    return dict(re.findall(r'^\s*(\w+) = "([^"]*)",', part, re.M))


class Kit:
    """Ein Kit pro Bildschirm (Gerät). ctx: neu.Ctx (touch, viewport, t)."""

    def __init__(self, ctx):
        self.ctx = ctx
        self.t = getattr(ctx, "t", 0.6)  # Zeitpunkt der eingefrorenen Effekte

    # ------------------------------------------------------------------ Base
    def corner(self, inst, radius):
        G.Inst("UICorner", {"CornerRadius": (0.5, 0) if radius >= ROUND else (0, radius)}, inst)

    def stroke(self, inst, spec):
        if isinstance(spec, tuple):
            spec = {"color": spec}
        return G.Inst("UIStroke", {"Name": "Outline", "Color": spec.get("color", C["outline"]),
                                   "Thickness": spec.get("thickness", T["stroke"]["button"]),
                                   "Transparency": spec.get("transparency", 0)}, inst)

    def gradient(self, inst, spec):
        return G.Inst("UIGradient", gradient_props(spec), inst)

    def text_outline(self, inst, thickness=None):
        return G.Inst("UIStroke", {"Name": "TextOutline", "ApplyStrokeMode": "Contextual", "Color": C["outline"],
                                   "Thickness": thickness or TH.text_stroke_for(inst["TextSize"])}, inst)

    def new(self, cls, props=None, parent=None):
        p = dict(props or {})
        special = {k: p.pop(k) for k in ("corner", "stroke", "gradient", "pad", "list", "grid", "textStroke", "scale")
                   if k in p}
        base = {}
        if "BackgroundColor3" not in p and "BackgroundTransparency" not in p:
            base["BackgroundTransparency"] = 1
        is_text = cls in ("TextLabel", "TextButton", "TextBox")
        if is_text:
            base.update({"Font": T["fonts"]["text"], "TextColor3": C["text"], "TextSize": T["textSize"]["body"],
                         "Text": ""})
            if cls == "TextBox":
                base["TextXAlignment"] = "Left"
        base.update(p)
        inst = G.Inst(cls, base, parent)
        if "corner" in special:
            self.corner(inst, special["corner"])
        if "stroke" in special:
            self.stroke(inst, special["stroke"])
        if "gradient" in special:
            self.gradient(inst, special["gradient"])
        if is_text and cls != "TextBox" and special.get("textStroke", None) is not False:
            ts = special.get("textStroke")
            self.text_outline(inst, ts if isinstance(ts, (int, float)) and not isinstance(ts, bool) else None)
        if "pad" in special:
            v = special["pad"]
            if isinstance(v, (int, float)):
                v = {"l": v, "r": v, "t": v, "b": v}
            G.Inst("UIPadding", {"PaddingLeft": (0, v.get("l", 0)), "PaddingRight": (0, v.get("r", 0)),
                                 "PaddingTop": (0, v.get("t", 0)), "PaddingBottom": (0, v.get("b", 0))}, inst)
        if "list" in special:
            sp = special["list"]
            G.Inst("UIListLayout", {"FillDirection": "Horizontal" if sp.get("dir") == "H" else "Vertical",
                                    "Padding": (0, sp.get("gap", 0)), "HorizontalAlignment": sp.get("ha", "Left"),
                                    "VerticalAlignment": sp.get("va", "Top"), "SortOrder": "LayoutOrder",
                                    "Wraps": sp.get("wraps", False)}, inst)
        if "grid" in special:
            sp = special["grid"]
            G.Inst("UIGridLayout", {"CellSize": off(*sp["cell"]), "CellPadding": off(sp.get("gap", 0), sp.get("gap", 0)),
                                    "SortOrder": "LayoutOrder", "HorizontalAlignment": sp.get("ha", "Left")}, inst)
        if "scale" in special:
            G.Inst("UIScale", {"Name": special["scale"], "Scale": 1.0}, inst)
        return inst

    def text(self, opts, parent=None):
        props = {k: v for k, v in opts.items() if k not in ("text", "size", "font", "color", "align")}
        props["Text"] = opts.get("text", "")
        props["TextSize"] = opts.get("size", T["textSize"]["body"])
        props["Font"] = T["fonts"].get(opts.get("font", "text"), T["fonts"]["text"])
        props["TextColor3"] = opts.get("color") or props.get("TextColor3") or C["text"]
        props["TextXAlignment"] = opts.get("align", "Center")
        return self.new("TextLabel", props, parent)

    # ------------------------------------------------------------------ Icons (Config/UiIcons -> Emoji)
    EMOJI = _load_emoji()

    def icon(self, name, size, parent=None, props=None):
        glyph = self.EMOJI.get(name, name)
        p = {"Name": "Icon", "Size": off(size, size), "Text": glyph, "TextSize": int(size * 0.86),
             "Font": T["fonts"]["title"], "TextXAlignment": "Center"}
        p.update(props or {})
        ascii_ = len(glyph) <= 3 and all(32 <= ord(ch) < 127 for ch in glyph)
        p["textStroke"] = None if ascii_ else False
        return self.new("TextLabel", p, parent)

    # ------------------------------------------------------------------ roter Punkt
    def badge(self, parent, count):
        size = S["badge"]
        frame = self.new("Frame", {"Name": "Badge", "AnchorPoint": (0.5, 0.5), "Position": U(1, -size * 0.25, 0, size * 0.25),
                                   "Size": off(size, size), "AutomaticSize": "X", "BackgroundColor3": C["badge"],
                                   "BackgroundTransparency": 0, "ZIndex": 30, "corner": T["corner"]["badge"],
                                   "stroke": {"color": C["outline"], "thickness": T["stroke"]["badge"]},
                                   "pad": {"l": 6, "r": 6}, "Visible": count > 0}, parent)
        self.text({"Name": "Count", "text": "99+" if count > 99 else str(count), "size": T["textSize"]["small"],
                   "font": "number", "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "ZIndex": 31}, frame)
        return frame

    # ------------------------------------------------------------------ Sweep (Standbild)
    def sweep(self, target, radius, z, phase=None):
        """Wie Fx.sweep. phase None = unsichtbar (Offset -1, wird nicht gezeichnet); 0..1 = Lichtstreifen mitten im Lauf."""
        if phase is None:
            return None
        a = T["anim"]
        w = a["sweepWidth"] / 2
        c = 0.5 + (-1 + 2 * phase)
        keys = [(0, 1.0)]
        for t, v in ((c - w, 1.0), (c, a["sweepTransparency"]), (c + w, 1.0)):
            if 0 < t < 1:
                keys.append((t, v))
        keys.append((1, 1.0))
        ov = self.new("Frame", {"Name": "Sweep", "Size": sc(1, 1), "BackgroundColor3": C["white"],
                                "BackgroundTransparency": 0, "ZIndex": z, "corner": radius}, target)
        G.Inst("UIGradient", {"Transparency": keys, "Rotation": a["sweepAngle"]}, ov)
        return ov

    # ------------------------------------------------------------------ Bonbon-Button
    def pair_of(self, color):
        if isinstance(color, dict) and "top" in color:
            return color
        return T["buttons"].get(color or "confirm", T["buttons"]["confirm"])

    def candy(self, o):
        size = o.get("size", (200, S["buttonHeight"]))
        colors = self.pair_of(o.get("color"))
        if o.get("enabled") is False:
            colors = T["buttons"]["inactive"]
        radius = T["corner"]["round"] if o.get("round") else T["corner"]["button"]
        lip = T["candy"]["lipHeight"]
        z = o.get("zIndex") or 1
        props = {"Name": o.get("name", "Candy"), "Text": "", "Size": off(*size), "LayoutOrder": o.get("layoutOrder") or 0,
                 "ZIndex": z, "textStroke": False}
        if o.get("position") is not None:
            props["Position"] = o["position"]
        if o.get("anchor") is not None:
            props["AnchorPoint"] = o["anchor"]
        btn = self.new("TextButton", props, o.get("parent"))
        if o.get("hover"):  # Standbild "Maus darüber": +4 %
            G.Inst("UIScale", {"Name": "Motion", "Scale": T["anim"]["hoverScale"]}, btn)
        self.new("Frame", {"Name": "Lip", "Size": sc(1, 1), "BackgroundColor3": TH.lip_color(colors),
                           "BackgroundTransparency": 0, "ZIndex": z, "corner": radius,
                           "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]}}, btn)
        body = self.new("Frame", {"Name": "Body", "Size": U(1, 0, 1, -lip), "BackgroundColor3": C["white"],
                                  "BackgroundTransparency": 0, "ZIndex": z + 1, "corner": radius, "gradient": colors}, btn)
        inset = T["candy"]["glossInset"]
        gloss = self.new("Frame", {"Name": "Gloss", "Position": off(inset, max(2, inset - 2)),
                                   "Size": U(1, -2 * inset, T["candy"]["glossHeight"], 0), "BackgroundColor3": C["white"],
                                   "BackgroundTransparency": T["candy"]["glossTransparency"], "ZIndex": z + 2,
                                   "corner": T["corner"]["round"] if o.get("round") else max(4, radius - 4)}, body)
        self.gradient(gloss, {"rotation": 90, "transparency": [(0, 0.0), (1, 0.5)]})
        content = self.new("Frame", {"Name": "Content", "Size": sc(1, 1), "ZIndex": z + 3,
                                     "list": {"dir": "H", "gap": T["candy"]["iconGap"], "ha": "Center", "va": "Center"},
                                     "pad": {"l": 8, "r": 8}}, body)
        text_size = o.get("textSize") or int(min(T["textSize"]["button"], (size[1] - lip) * 0.5))
        if o.get("icon"):
            self.icon(o["icon"], int((size[1] - lip) * 0.66), content, {"LayoutOrder": 1, "ZIndex": z + 3})
        label = self.text({"Name": "Label", "text": o.get("text", ""), "size": text_size, "font": "title",
                           "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "LayoutOrder": 2, "ZIndex": z + 3,
                           "Visible": bool(o.get("text"))}, content)
        self.sweep(body, radius, z + 4, o.get("sweep"))
        if o.get("pill"):
            pill = self.new("Frame", {"Name": "Pill", "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 1, 2),
                                      "Size": off(0, 22), "AutomaticSize": "X", "BackgroundColor3": C["field"],
                                      "BackgroundTransparency": 0, "ZIndex": z + 5, "corner": T["corner"]["round"],
                                      "stroke": {"color": C["outline"], "thickness": 2},
                                      "list": {"dir": "H", "gap": 3, "ha": "Center", "va": "Center"},
                                      "pad": {"l": 8, "r": 8}}, btn)
            if o["pill"].get("icon"):
                self.icon(o["pill"]["icon"], 16, pill, {"LayoutOrder": 1, "ZIndex": z + 6})
            self.text({"Name": "Price", "text": o["pill"].get("text", ""), "size": T["textSize"]["small"],
                       "font": "number", "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "LayoutOrder": 2,
                       "ZIndex": z + 6}, pill)
        if o.get("badge"):
            self.badge(btn, o["badge"])
        return {"button": btn, "body": body, "label": label}

    def close_button(self, o):
        s = o.get("size", S["closeButton"])
        return self.candy({"name": "Close", "text": "X", "color": "deny", "size": (s, s), "textSize": int(s * 0.62),
                           "position": o.get("position"), "anchor": o.get("anchor"), "parent": o.get("parent"),
                           "zIndex": o.get("zIndex")})

    def round_button(self, o):
        s = o.get("size", S["hudSideButton"])
        h = self.candy({"name": o.get("name", "RoundButton"), "icon": o.get("icon"), "color": o.get("color", "info"),
                        "size": (s, s), "round": True, "position": o.get("position"), "anchor": o.get("anchor"),
                        "parent": o.get("parent"), "layoutOrder": o.get("layoutOrder"), "zIndex": o.get("zIndex", 1),
                        "badge": o.get("badge"), "sweep": o.get("sweep"), "hover": o.get("hover")})
        if o.get("label"):
            cap = self.text({"Name": "Caption", "text": o["label"], "size": T["textSize"]["small"], "font": "title",
                             "AnchorPoint": (0.5, 0.5), "Position": U(0.5, 0, 1, -2), "Size": U(1, 16, 0, 18),
                             "TextScaled": True, "ZIndex": (o.get("zIndex") or 1) + 6}, h["button"])
            G.Inst("UITextSizeConstraint", {"MaxTextSize": T["textSize"]["small"], "MinTextSize": 8}, cap)
        return h

    # ------------------------------------------------------------------ Tafel
    def studs(self, parent, w, h, transparency, z):
        s = T["studs"]
        box = self.new("Frame", {"Name": "Studs", "Size": sc(1, 1), "ZIndex": z}, parent)
        cols = max(0, int((w - s["size"]) // s["tile"]))
        rows = max(0, int((h - s["size"]) // s["tile"]))
        x0 = (w - cols * s["tile"]) / 2
        y0 = (h - rows * s["tile"]) / 2
        made = 0
        for r in range(rows + 1):
            for c in range(cols + 1):
                if made >= s["fallbackMax"]:
                    return box
                self.new("Frame", {"Name": "Stud", "AnchorPoint": (0.5, 0.5),
                                   "Position": off(x0 + c * s["tile"], y0 + r * s["tile"]),
                                   "Size": off(s["size"], s["size"]), "BackgroundColor3": C["white"],
                                   "BackgroundTransparency": transparency, "ZIndex": z, "corner": ROUND}, box)
                made += 1
        return box

    def fit(self, want, has_footer):
        vw, vh = self.ctx.viewport
        m = T["device"]["margin"]
        top = S["headerIconOverhang"]
        bottom = S["buttonHeight"] * S["footerOverhang"] if has_footer else 0
        max_w = vw - 2 * (m + S["headerIconOverhang"])
        max_h = vh - 2 * m - top - bottom
        return (int(min(want[0], max_w)), int(min(want[1], max_h)))

    def dim(self, root, z=1):
        return self.new("TextButton", {"Name": "Dim", "Text": "", "Position": off(-2000, -2000),
                                       "Size": U(1, 4000, 1, 4000), "BackgroundColor3": C["dim"],
                                       "BackgroundTransparency": T["anim"]["dimTransparency"], "ZIndex": z,
                                       "textStroke": False}, root)

    def panel(self, o):
        """Wie Panel.new + open() (Standbild nach dem Öffnen). Rückgabe dict mit body und body_size."""
        family = T["families"].get(o.get("family", "collect"), T["families"]["collect"])
        want = o.get("size", (760, 480))
        footer_specs = o.get("footer") or []
        has_footer = len(footer_specs) > 0
        root = o["root"]
        compact = TH.is_compact(*self.ctx.viewport)
        size = self.fit(want, has_footer)
        header_h = S["headerHeightCompact"] if compact else S["headerHeight"]
        icon_size = S["headerIconCompact"] if compact else S["headerIcon"]
        if o.get("dim", True):
            self.dim(root, 1)
        holder = self.new("Frame", {"Name": "Panel_" + o.get("name", o.get("title", "Tafel")), "AnchorPoint": (0.5, 0.5),
                                    "Position": sc(0.5, 0.5), "Size": off(*size), "ZIndex": 2}, root)
        shell = self.new("Frame", {"Name": "Shell", "Size": sc(1, 1), "BackgroundColor3": C["white"],
                                   "BackgroundTransparency": 0, "ZIndex": 2, "corner": T["corner"]["panel"],
                                   "stroke": {"color": C["outline"], "thickness": T["stroke"]["panel"]},
                                   "gradient": {"top": C["panelTop"], "bottom": C["panelBottom"]}}, holder)
        header = self.new("Frame", {"Name": "Header", "Size": U(1, 0, 0, header_h), "BackgroundColor3": C["white"],
                                    "BackgroundTransparency": 0, "ZIndex": 3, "corner": T["corner"]["panel"],
                                    "gradient": family}, shell)
        sq_h = T["corner"]["panel"]
        from_t = (header_h - sq_h) / header_h
        self.new("Frame", {"Name": "Square", "AnchorPoint": (0, 1), "Position": sc(0, 1), "Size": U(1, 0, 0, sq_h),
                           "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 3,
                           "gradient": {"top": TH.lerp(family["top"], family["bottom"], from_t),
                                        "bottom": family["bottom"]}}, header)
        self.new("Frame", {"Name": "Divider", "AnchorPoint": (0, 1), "Position": U(0, 0, 1, 2), "Size": U(1, 0, 0, 3),
                           "BackgroundColor3": C["outline"], "BackgroundTransparency": 0, "ZIndex": 5}, header)
        self.studs(header, size[0], header_h, T["studs"]["headerTransparency"], 4)
        self.studs(shell, size[0], size[1], T["studs"]["transparency"], 2)
        icon_holder = self.new("Frame", {"Name": "IconHolder", "ZIndex": 8, "Size": off(icon_size, icon_size),
                                         "Position": off(-S["headerIconOverhang"], -S["headerIconOverhang"])}, holder)
        if o.get("icon"):
            self.icon(o["icon"], icon_size, icon_holder, {"Rotation": S["headerIconTilt"], "ZIndex": 8})
        title_x = icon_size - S["headerIconOverhang"] + T["spacing"]["s"] if o.get("icon") else T["spacing"]["l"]
        self.text({"Name": "Title", "text": o.get("title", ""), "font": "title",
                   "size": T["textSize"]["large"] + 4 if compact else T["textSize"]["title"], "align": "Left",
                   "ZIndex": 6, "Position": off(title_x, 0), "Size": U(0.6, -title_x, 1, -2)}, header)
        right_pad = S["closeButton"] - S["closeOverhang"] + T["spacing"]["m"]
        info_text = o.get("info", "")
        info_size = T["textSize"]["body"] + 2 if compact else T["textSize"]["large"]
        info = self.text({"Name": "Info", "text": info_text, "font": "number", "size": info_size, "align": "Right",
                          "AnchorPoint": (1, 0.5), "ZIndex": 6, "Visible": info_text != "",
                          "Position": U(1, -right_pad, 0.5, 0), "Size": U(0.35, 0, 1, 0)}, header)
        if o.get("infoIcon") and info_text:
            import text as TX
            tw = TX.width(info_text, T["fonts"]["number"], info_size)
            self.icon(o["infoIcon"], 30, header, {"AnchorPoint": (1, 0.5), "ZIndex": 6,
                                                  "Position": U(1, -right_pad - tw - 6, 0.5, 0)})
        self.close_button({"parent": holder, "anchor": (1, 0), "position": U(1, S["closeOverhang"], 0, -S["closeOverhang"]),
                           "zIndex": 9})
        pad = T["spacing"]["s"] if compact else T["spacing"]["m"]
        footer_inside = S["buttonHeight"] * (1 - S["footerOverhang"]) + pad if has_footer else 0
        body = self.new("Frame", {"Name": "Body", "ZIndex": 4, "Position": off(pad + 2, header_h + pad),
                                  "Size": U(1, -2 * pad - 4, 1, -header_h - 2 * pad - footer_inside)}, shell)
        body_size = (size[0] - 2 * pad - 4, size[1] - header_h - 2 * pad - footer_inside)
        buttons = []
        if has_footer:
            f = self.new("Frame", {"Name": "Footer", "AnchorPoint": (0.5, 0.5), "Size": U(1, -40, 0, S["buttonHeight"]),
                                   "ZIndex": 9, "Position": U(0.5, 0, 1, S["buttonHeight"] * (S["footerOverhang"] - 0.5)),
                                   "list": {"dir": "H", "gap": T["spacing"]["m"], "ha": "Center", "va": "Center"}}, holder)
            for i, spec in enumerate(footer_specs):
                sp = dict(spec)
                sp.update({"parent": f, "layoutOrder": i + 1, "zIndex": 9})
                buttons.append(self.candy(sp))
        return {"holder": holder, "shell": shell, "header": header, "body": body, "body_size": body_size,
                "size": size, "compact": compact, "buttons": buttons, "info": info}

    # ------------------------------------------------------------------ Karte
    def rays(self, parent, rainbow, z, now):
        c = T["card"]
        box = self.new("Frame", {"Name": "Rays", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.42),
                                 "Size": sc(0.96, 0.96), "SizeConstraint": "RelativeXX", "ZIndex": z,
                                 "Rotation": (now * c["raysSpeed"]) % 360}, parent)
        for i in range(c["raysCount"]):
            bar = self.new("Frame", {"Name": "Ray", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                                     "Size": sc(0.15, 1), "Rotation": i * 180 / c["raysCount"],
                                     "BackgroundColor3": C["rays"], "BackgroundTransparency": 0, "ZIndex": z}, box)
            self.gradient(bar, {"rotation": 90, "color": TH.rainbow_sequence() if rainbow else None,
                                "transparency": [(0, 1.0), (0.5, c["raysTransparency"]), (1, 1.0)]})
        return box

    def card(self, o):
        """Wie Card.new + set(item). o: parent, size, layoutOrder, position, item, sweep (Phase), images (assets)."""
        item = o["item"]
        size = o.get("size", (S["cardWidth"], S["cardHeight"]))
        c = T["card"]
        radius = T["corner"]["card"]
        now = self.t + o.get("phase", 0)
        props = {"Name": "Card", "Text": "", "Size": off(*size), "LayoutOrder": o.get("layoutOrder") or 0, "ZIndex": 1,
                 "textStroke": False}
        if o.get("position") is not None:
            props["Position"] = o["position"]
        btn = self.new("TextButton", props, o.get("parent"))
        style = TH.rarity(item.get("rarity"))
        sil = bool(item.get("silhouette"))
        effect = "none" if sil else style["effect"]
        aura = effect in ("goldPulse", "redSparks", "rainbow")
        aura_color = C["white"] if effect == "rainbow" else style["color"]

        def pulse(a, b):
            return a + (b - a) * (math.sin((now / c["pulseTime"]) * math.pi) + 1) / 2

        outer = self.new("Frame", {"Name": "AuraOuter", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                                   "Size": U(1, c["auraSize"] * 2, 1, c["auraSize"] * 2), "BackgroundColor3": aura_color,
                                   "BackgroundTransparency": pulse(c["auraMin"] + 0.25, 1), "ZIndex": 1,
                                   "corner": radius + c["auraSize"], "Visible": aura}, btn)
        inner_aura = self.new("Frame", {"Name": "AuraInner", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                                        "Size": U(1, c["auraSize"], 1, c["auraSize"]), "BackgroundColor3": aura_color,
                                        "BackgroundTransparency": pulse(c["auraMin"], c["auraMax"]), "ZIndex": 1,
                                        "corner": radius + c["auraSize"] / 2, "Visible": aura}, btn)
        _ = outer
        colors = {"top": C["fieldStroke"], "bottom": C["field"]} if sil else TH.card_colors(item.get("rarity"))
        face = self.new("Frame", {"Name": "Face", "Size": sc(1, 1), "BackgroundColor3": C["white"],
                                  "BackgroundTransparency": 0, "ZIndex": 2, "corner": radius,
                                  "stroke": {"color": C["outline"], "thickness": T["stroke"]["card"]},
                                  "gradient": colors}, btn)
        inner = self.new("Frame", {"Name": "Inner", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                                   "Size": U(1, -6, 1, -6), "ZIndex": 3, "corner": radius - 3}, face)
        inner_color = C["fieldStroke"] if sil else (C["white"] if item.get("rarity") == "Secret" else style["color"])
        istroke = self.stroke(inner, {"color": inner_color, "thickness": c["innerStroke"], "transparency": 0.15})
        rot = (now * c["rainbowSpeed"] * 360) % 360
        if effect == "rainbow":
            G.Inst("UIGradient", {"Name": "Rainbow", "Color": TH.rainbow_sequence(), "Rotation": rot}, istroke)
            G.Inst("UIGradient", {"Name": "Rainbow", "Color": TH.rainbow_sequence(), "Rotation": rot}, inner_aura)
        gloss_on = effect == "gloss" or aura
        gloss = self.new("Frame", {"Name": "Gloss", "Size": sc(1, 1), "BackgroundColor3": C["white"],
                                   "BackgroundTransparency": 0, "ZIndex": 9, "corner": radius, "Visible": gloss_on}, face)
        self.gradient(gloss, {"rotation": 45, "transparency": [(0, c["glossTransparency"]),
                                                                (0.32, c["glossTransparency"] + 0.12), (0.34, 1.0), (1, 1.0)]})
        area = self.new("Frame", {"Name": "ImageArea", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.1),
                                  "Size": sc(0.86, 0.52), "ZIndex": 4}, face)
        img = o.get("image")
        self.text({"Name": "Placeholder", "text": "\U0001F996", "size": int(size[1] * 0.3), "Size": sc(1, 1), "ZIndex": 5,
                   "textStroke": False, "Visible": img is None,
                   "TextTransparency": 0.6 if sil else 0}, area)
        v = None if sil else TH.variant(item.get("variant"))
        tint = C["silhouette"] if sil else (v["tint"] if v else C["white"])
        if v and v["id"] == "Rainbow":
            import colorsys
            r, g, b = colorsys.hsv_to_rgb((now * c["rainbowSpeed"]) % 1, 0.75, 1)
            tint = (int(r * 255), int(g * 255), int(b * 255))
        vp = self.new("ViewportFrame", {"Name": "Dino", "Size": sc(1, 1), "ZIndex": 6, "ImageColor3": tint}, area)
        if img is not None:
            vp["_img"] = img
        self.text({"Name": "Question", "text": "?", "font": "title", "size": int(size[1] * 0.26), "Size": sc(1, 1),
                   "ZIndex": 7, "Visible": sil}, area)
        if sil or item.get("rays"):
            self.rays(face, False, 3, now)
        if effect == "rainbow":
            self.rays(face, True, 3, now)
        # Level, Variante
        lvl = self.new("Frame", {"Name": "Level", "Position": off(5, 5), "Size": off(0, 20), "AutomaticSize": "X",
                                 "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "ZIndex": 10,
                                 "corner": ROUND, "stroke": {"color": C["outline"], "thickness": 2},
                                 "gradient": T["buttons"]["amber"], "pad": {"l": 6, "r": 6},
                                 "Visible": item.get("level") is not None and not sil}, face)
        self.text({"Name": "Text", "text": f"Lv {item.get('level', 1)}", "font": "number", "size": T["textSize"]["tiny"] + 1,
                   "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "ZIndex": 11}, lvl)
        vb = self.new("Frame", {"Name": "Variant", "AnchorPoint": (1, 0), "Position": U(1, -5, 0, 5), "Size": off(22, 22),
                                "BackgroundColor3": v["color"] if v else C["white"], "BackgroundTransparency": 0,
                                "ZIndex": 10, "corner": ROUND, "stroke": {"color": C["outline"], "thickness": 2},
                                "Visible": v is not None}, face)
        self.text({"Name": "Symbol", "text": v["symbol"] if v else "", "font": "text", "size": 14, "Size": sc(1, 1),
                   "ZIndex": 11}, vb)
        # Werte
        has_stats = (item.get("damage") is not None or item.get("health") is not None) and not sil
        stats = self.new("Frame", {"Name": "Stats", "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.6), "Size": sc(0.92, 0.11),
                                   "ZIndex": 10, "Visible": has_stats,
                                   "list": {"dir": "H", "gap": 8, "ha": "Center", "va": "Center"}}, face)
        for order, (icon, value) in enumerate((("attack", item.get("damage", 0)), ("hp", item.get("health", 0))), 1):
            g = self.new("Frame", {"Name": f"Stat{order}", "Size": sc(0, 1), "AutomaticSize": "X", "LayoutOrder": order,
                                   "ZIndex": 10, "list": {"dir": "H", "gap": 2, "va": "Center"}}, stats)
            self.icon(icon, 13, g, {"LayoutOrder": 1, "ZIndex": 11})
            self.text({"Name": "Value", "text": TH.abbreviate(value or 0), "font": "number", "size": T["textSize"]["tiny"],
                       "Size": U(0, 0, 1, 0), "AutomaticSize": "X", "LayoutOrder": 2, "ZIndex": 11}, g)
        name = self.text({"Name": "DinoName", "text": "???" if sil else (item.get("name") or item.get("dinoId") or "?"),
                          "font": "text", "size": T["textSize"]["small"] + 1, "AnchorPoint": (0.5, 0),
                          "Position": sc(0.5, 0.71), "Size": sc(0.92, 0.13), "TextScaled": True, "ZIndex": 10}, face)
        G.Inst("UITextSizeConstraint", {"MaxTextSize": T["textSize"]["small"] + 2, "MinTextSize": 9}, name)
        rl = self.text({"Name": "Rarity", "text": style["name"], "font": "text", "size": T["textSize"]["tiny"] + 1,
                        "AnchorPoint": (0.5, 0), "Position": sc(0.5, 0.84), "Size": sc(0.92, 0.11), "ZIndex": 10,
                        "TextColor3": TH.rarity_text_color(item.get("rarity"))}, face)
        if effect == "rainbow":
            G.Inst("UIGradient", {"Name": "Rainbow", "Color": TH.rainbow_sequence(), "Rotation": 0}, rl)
        check = self.new("Frame", {"Name": "Check", "AnchorPoint": (0.5, 0.5), "Position": U(1, -4, 1, -4),
                                   "Size": off(26, 26), "BackgroundColor3": C["white"], "BackgroundTransparency": 0,
                                   "ZIndex": 12, "corner": ROUND, "stroke": {"color": C["outline"], "thickness": 2},
                                   "gradient": T["buttons"]["confirm"],
                                   "Visible": bool(item.get("equipped") or item.get("selected"))}, btn)
        self.text({"Name": "Mark", "text": "✔", "font": "text", "size": 16, "Size": sc(1, 1), "ZIndex": 13}, check)
        self.sweep(face, radius, 14, o.get("sweep"))
        layer = self.new("Frame", {"Name": "Effects", "Size": sc(1, 1), "ZIndex": 8}, face)
        if effect == "redSparks":
            n = c["sparks"]
            for i in range(1, n + 1):
                phase = ((now / c["sparkTime"]) + i / n) % 1
                x = 0.12 + ((i * 0.37) % 0.76)
                self.new("Frame", {"Name": "Spark", "AnchorPoint": (0.5, 0.5),
                                   "Position": sc(x + math.sin(now * 2 + i) * 0.03, 0.95 - phase * 0.85),
                                   "Size": off(6, 6), "Rotation": 45, "BackgroundColor3": TH.shade(style["color"], 1.35),
                                   "BackgroundTransparency": phase * phase, "ZIndex": 8}, layer)
        elif effect == "rainbow":
            for i in range(1, c["glitter"] + 1):
                self.text({"Name": "Glitter", "text": "✦", "size": 10 + (i % 3) * 3, "AnchorPoint": (0.5, 0.5),
                           "Position": sc(0.12 + ((i * 0.41) % 0.78), 0.1 + ((i * 0.29) % 0.55)), "Size": off(16, 16),
                           "ZIndex": 8, "textStroke": False,
                           "TextTransparency": 0.5 + 0.5 * math.sin(now * 3.2 + i * 1.7)}, layer)
        return {"button": btn}

    # ------------------------------------------------------------------ Listen
    def grid(self, o):
        """Wie Grid.new + setItems (Scroll-Lage oben). o: parent, size (UDim2), position, frame_size (virtuell w, h),
        cell, gap, pad, items, make(parent, item, position)."""
        cell = o.get("cell", (S["cardWidth"], S["cardHeight"]))
        gap = o.get("gap", S["cardGap"])
        pad = o.get("pad", T["spacing"]["s"])
        items = o["items"]
        scroll = self.new("ScrollingFrame", {"Name": "Grid", "Size": o.get("size", sc(1, 1)),
                                             "Position": o.get("position", U()), "ZIndex": o.get("zIndex", 1)},
                          o["parent"])
        fw, fh = o["frame_size"]
        w = fw
        cols = max(1, int((w - 2 * pad + gap) // (cell[0] + gap)))
        rows = math.ceil(len(items) / cols)
        canvas = 2 * pad + rows * (cell[1] + gap) - gap
        if canvas > fh:  # Scrollleiste sichtbar: Fensterbreite ohne Leiste (VerticalScrollBarInset)
            w = fw - 8
            cols = max(1, int((w - 2 * pad + gap) // (cell[0] + gap)))
            rows = math.ceil(len(items) / cols)
            canvas = 2 * pad + rows * (cell[1] + gap) - gap
            frac = fh / max(canvas, 1)
            self.new("Frame", {"Name": "ScrollBar", "AnchorPoint": (1, 0), "Position": U(1, -1, 0, 2),
                               "Size": U(0, 6, 0, max(24, (fh - 4) * frac)), "BackgroundColor3": C["fieldStroke"],
                               "BackgroundTransparency": 0, "corner": 3, "ZIndex": 20}, scroll)
        row_h = cell[1] + gap
        need = cols * (math.ceil(fh / row_h) + 1)
        x0 = int((w - (cols * (cell[0] + gap) - gap)) // 2)
        for index in range(min(need, len(items))):
            row, col = divmod(index, cols)
            o["make"](scroll, items[index], off(x0 + col * (cell[0] + gap), pad + row * row_h))
        return {"frame": scroll, "cols": cols}

    def scroll_list(self, o):
        return self.new("ScrollingFrame", {"Name": o.get("name", "List"), "Size": o.get("size", sc(1, 1)),
                                           "Position": o.get("position", U()), "ZIndex": o.get("zIndex", 1),
                                           "list": {"dir": "V", "gap": o.get("gap", T["spacing"]["m"]),
                                                    "ha": o.get("ha", "Center")},
                                           "pad": o.get("pad", {"l": 4, "r": 4, "t": 6, "b": 6})}, o["parent"])

    # ------------------------------------------------------------------ Widgets
    def slot(self, o):
        s = o.get("size", S["slot"])
        btn = self.new("TextButton", {"Name": o.get("name", "Slot"), "Text": "", "Size": off(s, s),
                                      "LayoutOrder": o.get("layoutOrder") or 0, "BackgroundColor3": C["field"],
                                      "BackgroundTransparency": 0, "corner": T["corner"]["card"],
                                      "stroke": {"color": C["outline"], "thickness": T["stroke"]["card"]},
                                      "textStroke": False}, o["parent"])
        self.new("Frame", {"Name": "Inner", "AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5), "Size": U(1, -6, 1, -6),
                           "corner": T["corner"]["card"] - 3,
                           "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, btn)
        content = self.new("Frame", {"Name": "Content", "Size": sc(1, 1), "ZIndex": 2}, btn)
        ic = self.icon(o.get("icon") or "+", int(s * 0.5), content, {"AnchorPoint": (0.5, 0.5), "Position": sc(0.5, 0.5),
                                                                     "ZIndex": 2})
        if not o.get("icon"):
            ic["TextColor3"] = C["fieldStroke"]
        return {"button": btn}

    def tab_colors(self, color):
        if isinstance(color, dict) and "top" in color:
            return color
        if color == "Secret":
            return {"top": TH.hex_rgb("#5A5A6E"), "bottom": T["card"]["secretBottom"]}
        r = T["rarities"].get(color)
        if r:
            return {"top": TH.shade(r["color"], 1.25), "bottom": TH.shade(r["color"], 0.78)}
        return T["buttons"].get(color) or T["families"].get(color) or T["buttons"]["info"]

    def tabs(self, o):
        vertical = o.get("vertical", False)
        ts = o.get("size") or ((S["tabWidthVertical"], S["tabHeight"]) if vertical else (140, S["tabHeight"]))
        n = len(o["items"])
        props = {"Name": "Tabs", "LayoutOrder": o.get("layoutOrder") or 0,
                 "Size": off(ts[0] + 12, (ts[1] + 6) * n) if vertical else off((ts[0] + 8) * n, ts[1] + 8),
                 "list": {"dir": "V" if vertical else "H", "gap": 6 if vertical else 8,
                          "ha": "Right" if vertical else "Left"}}
        if o.get("position") is not None:
            props["Position"] = o["position"]
        if o.get("anchor") is not None:
            props["AnchorPoint"] = o["anchor"]
        frame = self.new("Frame", props, o["parent"])
        selected = o.get("selected") or o["items"][0]["id"]
        for i, spec in enumerate(o["items"], 1):
            on = spec["id"] == selected
            colors = self.tab_colors(spec.get("color"))
            if not on:
                colors = {"top": TH.shade(colors["top"], 0.72), "bottom": TH.shade(colors["bottom"], 0.72)}
            grow = 12 if on else 0
            size = (ts[0] - 12 + grow, ts[1]) if vertical else (ts[0], ts[1] - 8 + grow)
            h = self.candy({"name": "Tab_" + spec["id"], "text": spec.get("text", ""), "icon": spec.get("icon"),
                            "color": colors, "size": size, "parent": frame, "layoutOrder": i,
                            "textSize": T["textSize"]["body"] + (3 if vertical else 1)})
            if spec.get("progress"):
                self.text({"Name": "Progress", "text": spec["progress"], "font": "number", "size": T["textSize"]["tiny"],
                           "AnchorPoint": (1, 1), "Position": U(1, -8, 1, -2), "Size": off(60, 14), "align": "Right",
                           "ZIndex": 8}, h["body"])
        return frame

    def progress(self, o):
        colors = self.tab_colors(o.get("color", "confirm"))
        props = {"Name": o.get("name", "Progress"), "Size": o.get("size", U(1, 0, 0, S["progressHeight"])),
                 "LayoutOrder": o.get("layoutOrder") or 0, "BackgroundColor3": C["field"], "BackgroundTransparency": 0,
                 "corner": ROUND, "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]}}
        if o.get("position") is not None:
            props["Position"] = o["position"]
        if o.get("anchor") is not None:
            props["AnchorPoint"] = o["anchor"]
        frame = self.new("Frame", props, o["parent"])
        value, mx = o.get("value", 0), o.get("max", 1)
        f = min(max(value / mx, 0), 1) if mx > 0 else 0
        fill = self.new("Frame", {"Name": "Fill", "Size": sc(f, 1), "BackgroundColor3": C["white"],
                                  "BackgroundTransparency": 0, "corner": ROUND, "gradient": colors, "ZIndex": 2,
                                  "Visible": f > 0.001}, frame)
        self.new("Frame", {"Name": "Gloss", "Position": off(4, 3), "Size": U(1, -8, 0.35, 0), "BackgroundColor3": C["white"],
                           "BackgroundTransparency": T["candy"]["glossTransparency"], "corner": ROUND, "ZIndex": 3}, fill)
        self.text({"Name": "Text", "font": "number", "size": int(S["progressHeight"] * 0.62), "Size": sc(1, 1),
                   "ZIndex": 4, "text": o.get("text") or f"{TH.integer(value)}/{TH.integer(mx)}"}, frame)
        return frame

    def currency(self, o):
        size = o.get("size", (170, 40))
        props = {"Name": o.get("name", "Currency"), "Size": off(*size), "LayoutOrder": o.get("layoutOrder") or 0,
                 "BackgroundColor3": C["white"], "BackgroundTransparency": 0, "corner": ROUND,
                 "stroke": {"color": C["outline"], "thickness": T["stroke"]["button"]},
                 "gradient": {"top": C["panelTop"], "bottom": C["field"]}}
        if o.get("position") is not None:
            props["Position"] = o["position"]
        if o.get("anchor") is not None:
            props["AnchorPoint"] = o["anchor"]
        frame = self.new("Frame", props, o["parent"])
        self.icon(o.get("icon", "coins"), int(size[1] * 1.15), frame, {"AnchorPoint": (0.5, 0.5),
                                                                       "Position": U(0, size[1] * 0.35, 0.5, 0), "ZIndex": 3})
        txt = TH.abbreviate(o.get("value", 0)) + ((" " + o["suffix"]) if o.get("suffix") else "")
        self.text({"Name": "Value", "text": txt, "font": "number", "size": int(size[1] * 0.62), "align": "Left",
                   "Position": off(size[1] * 0.95, 0), "Size": U(1, -size[1] * 1.05, 1, 0),
                   "TextColor3": o.get("color") or C["text"], "ZIndex": 3}, frame)
        return frame

    def search(self, o):
        h = o.get("height", S["searchHeight"])
        frame = self.new("Frame", {"Name": "Search", "Size": o.get("size", U(1, 0, 0, h)), "BackgroundColor3": C["field"],
                                   "BackgroundTransparency": 0, "corner": T["corner"]["field"],
                                   "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]}}, o["parent"])
        # TextBox mit Platzhalter (leer): Platzhalter in textDim
        self.new("TextLabel", {"Name": "Box", "Position": off(12, 0), "Size": U(1, -h - 16, 1, 0),
                               "Text": o.get("placeholder", "Suchen ..."), "TextColor3": C["textDim"],
                               "Font": T["fonts"]["text"], "TextSize": int(h * 0.5), "TextXAlignment": "Left",
                               "ZIndex": 2, "textStroke": False}, frame)
        self.icon("search", int(h * 0.72), frame, {"AnchorPoint": (1, 0.5), "Position": U(1, -6, 0.5, 0), "ZIndex": 2})
        return frame

    def confirm(self, o, root):
        """Wie Widgets.confirm (offen)."""
        has_lists = o.get("loses") is not None or o.get("keeps") is not None
        p = self.panel({"root": root, "name": "Confirm", "title": o.get("title", "BIST DU SICHER?"),
                        "icon": o.get("icon", "⚠️"), "family": o.get("family", "progress"),
                        "size": (560 if has_lists else 480, 330 if has_lists else 230),
                        "footer": [{"text": o.get("yesText", "Ja"), "icon": "check", "color": o.get("yesColor", "confirm"),
                                    "size": (200, S["buttonHeight"])},
                                   {"text": o.get("noText", "Abbrechen"), "color": "deny", "size": (200, S["buttonHeight"])}]})
        body = p["body"]
        self.text({"Name": "Message", "text": o.get("text", ""), "size": T["textSize"]["large"] - 2,
                   "Size": U(1, -16, 0, 40 if has_lists else 70), "Position": off(8, 4), "TextWrapped": True}, body)
        if has_lists:
            for x, title, entries, colors in ((0, "Verlierst du", o.get("loses") or [], T["buttons"]["deny"]),
                                              (0.5, "Behältst du", o.get("keeps") or [], T["buttons"]["confirm"])):
                col = self.new("Frame", {"Name": "Column", "Position": U(x, 6 if x > 0 else 0, 0, 50),
                                         "Size": U(0.5, -6, 1, -54), "BackgroundColor3": C["field"],
                                         "BackgroundTransparency": 0, "corner": T["corner"]["field"],
                                         "stroke": {"color": C["fieldStroke"], "thickness": T["stroke"]["field"]},
                                         "pad": {"l": 10, "r": 10, "t": 6, "b": 6}, "list": {"dir": "V", "gap": 2}}, body)
                self.text({"Name": "Head", "text": title, "font": "title", "size": T["textSize"]["body"] + 1,
                           "align": "Left", "TextColor3": colors["top"], "Size": U(1, 0, 0, 24), "LayoutOrder": 0}, col)
                for i, e in enumerate(entries, 1):
                    self.text({"Name": "Entry", "text": "• " + e, "size": T["textSize"]["body"] - 1, "align": "Left",
                               "Size": U(1, 0, 0, 20), "LayoutOrder": i}, col)
        return p
