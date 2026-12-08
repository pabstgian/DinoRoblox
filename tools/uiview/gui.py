"""gui.py - Roblox-GUI-Baum für uiview: Instanzen, UDim2, Layout (UIListLayout, UIGridLayout, UIPadding, UIScale,
UISizeConstraint, UIAspectRatioConstraint, AutomaticSize, AnchorPoint).

Angenähert: AutomaticSize misst Text und Kinder einmal nach (keine Rückkopplung über mehrere Ebenen),
UIScale skaliert um den Ankerpunkt, ScrollingFrame steht immer oben (CanvasPosition 0), UIGridLayout zentriert
den ganzen Block, Rotation nur beim Zeichnen.
"""
from __future__ import annotations

import itertools

import text as T

_counter = itertools.count()

MODIFIERS = {"UICorner", "UIStroke", "UIGradient", "UIPadding", "UIListLayout", "UIGridLayout", "UIScale",
             "UISizeConstraint", "UIAspectRatioConstraint", "UITextSizeConstraint"}
TEXT_CLASSES = {"TextLabel", "TextButton", "TextBox"}


def U(xs=0.0, xo=0.0, ys=0.0, yo=0.0):
    return (float(xs), float(xo), float(ys), float(yo))


def off(x, y):
    return U(0, x, 0, y)


def sc(x, y):
    return U(x, 0, y, 0)


DEFAULTS = {
    "Size": U(0, 100, 0, 100), "Position": U(), "AnchorPoint": (0, 0), "Visible": True, "ZIndex": 1,
    "LayoutOrder": 0, "BackgroundColor3": (163, 162, 165), "BackgroundTransparency": 0, "Rotation": 0,
    "ClipsDescendants": False, "AutomaticSize": "None", "Text": "", "TextColor3": (27, 42, 53), "TextSize": 14,
    "Font": "SourceSans", "TextXAlignment": "Center", "TextYAlignment": "Center", "TextWrapped": False,
    "TextScaled": False, "TextTransparency": 0, "TextStrokeTransparency": 1, "TextStrokeColor3": (0, 0, 0),
    "TextTruncate": "None", "Image": "", "ImageColor3": (255, 255, 255), "ImageTransparency": 0,
    "GroupTransparency": 0,
}


class Inst:
    def __init__(self, cls, props=None, parent=None):
        self.cls = cls
        self.p = dict(props or {})
        self.children = []
        self.parent = None
        self.order = next(_counter)
        self.rect = (0, 0, 0, 0)
        self.k = 1.0
        self.draw_order = 0
        if parent is not None:
            parent.add(self)

    def add(self, child):
        child.parent = self
        self.children.append(child)
        return child

    def get(self, key):
        if key in self.p:
            return self.p[key]
        return DEFAULTS.get(key)

    def __getitem__(self, key):
        return self.get(key)

    def __setitem__(self, key, value):
        self.p[key] = value

    def mod(self, cls):
        for c in self.children:
            if c.cls == cls:
                return c
        return None

    def mods(self, cls):
        return [c for c in self.children if c.cls == cls]

    def gui_children(self):
        return [c for c in self.children if c.cls not in MODIFIERS and c.cls != "ScreenGui"]

    def find(self, name):
        for c in self.children:
            if c.p.get("Name") == name:
                return c
        return None

    @property
    def is_gui(self):
        return self.cls not in MODIFIERS


def _udim(u, total, k):
    """UDim (scale, offset) -> px."""
    return u[0] * total + u[1] * k


def _padding(inst, w, h, k):
    p = inst.mod("UIPadding")
    if p is None:
        return 0, 0, 0, 0
    g = lambda key: p.get(key) or (0, 0)  # noqa: E731
    return (_udim(g("PaddingLeft"), w, k), _udim(g("PaddingRight"), w, k),
            _udim(g("PaddingTop"), h, k), _udim(g("PaddingBottom"), h, k))


def _shift(inst, dx, dy):
    x, y, w, h = inst.rect
    inst.rect = (x + dx, y + dy, w, h)
    for c in inst.gui_children():
        _shift(c, dx, dy)


def _text_size(inst, k):
    return inst["TextSize"] * k


def _base_size(inst, pw, ph, k):
    s = inst["Size"]
    # SizeConstraint (Eigenschaft): RelativeYY = beide Scale-Anteile von der Höhe, RelativeXX = von der Breite
    sc_mode = inst["SizeConstraint"] or "RelativeXY"
    sw = ph if sc_mode == "RelativeYY" else pw
    sh = pw if sc_mode == "RelativeXX" else ph
    w = s[0] * sw + s[1] * k
    h = s[2] * sh + s[3] * k
    con = inst.mod("UISizeConstraint")
    if con is not None:
        mx = con.get("MaxSize") or (1e9, 1e9)
        mn = con.get("MinSize") or (0, 0)
        w = max(mn[0] * k, min(w, mx[0] * k))
        h = max(mn[1] * k, min(h, mx[1] * k))
    ar = inst.mod("UIAspectRatioConstraint")
    if ar is not None:
        ratio = ar.get("AspectRatio") or 1
        if ar.get("DominantAxis") == "Height":
            w = h * ratio
        elif w / max(h, 1e-6) > ratio:
            w = h * ratio
        else:
            h = w / ratio
    return w, h


def layout(inst, cx, cy, cw, ch, k, placed=None):
    """Legt `inst` im Inhaltsbereich des Eltern-Objekts (cx, cy, cw, ch) an. `placed` = linke obere Ecke
    (von einem UIListLayout/UIGridLayout gesetzt, Position wird dann ignoriert)."""
    w, h = _base_size(inst, cw, ch, k)
    scale_obj = inst.mod("UIScale")
    s = scale_obj.get("Scale") if scale_obj is not None else 1.0
    kc = k * s
    auto = inst["AutomaticSize"]
    # vorläufige Lage (ohne UIScale), Kinder anlegen
    _place(inst, cx, cy, cw, ch, k, w, h, s, placed)
    _layout_children(inst, kc)
    if auto and auto != "None":
        nw, nh = _auto_size(inst, w * s, h * s, kc)
        nw, nh = nw / s, nh / s
        if (nw, nh) != (w, h):
            w, h = max(w, nw) if "X" in auto else w, max(h, nh) if "Y" in auto else h
            _place(inst, cx, cy, cw, ch, k, w, h, s, placed)
            _layout_children(inst, kc)
    return inst.rect


def _place(inst, cx, cy, cw, ch, k, w, h, s, placed):
    ax, ay = inst["AnchorPoint"]
    if placed is not None:
        x0, y0 = placed
        px, py = x0 + ax * w, y0 + ay * h  # Ankerpunkt in Listen
    else:
        pos = inst["Position"]
        px = cx + pos[0] * cw + pos[1] * k
        py = cy + pos[2] * ch + pos[3] * k
    fw, fh = w * s, h * s
    inst.rect = (px - ax * fw, py - ay * fh, fw, fh)
    inst.base_wh = (w, h)


def _content(inst, kc):
    x, y, w, h = inst.rect
    pl, pr, pt, pb = _padding(inst, w, h, kc)
    return x + pl, y + pt, max(0, w - pl - pr), max(0, h - pt - pb)


def _layout_children(inst, kc):
    inst.k = kc
    cx, cy, cw, ch = _content(inst, kc)
    kids = [c for c in inst.gui_children() if c["Visible"] is not False]
    lst = inst.mod("UIListLayout")
    grid = inst.mod("UIGridLayout")
    if lst is not None:
        _list(inst, lst, kids, cx, cy, cw, ch, kc)
    elif grid is not None:
        _grid(grid, kids, cx, cy, cw, ch, kc)
    else:
        for c in kids:
            layout(c, cx, cy, cw, ch, kc)


def _sorted(kids, layout_obj):
    if (layout_obj.get("SortOrder") or "LayoutOrder") == "LayoutOrder":
        return sorted(kids, key=lambda c: (c["LayoutOrder"], c.order))
    return sorted(kids, key=lambda c: c.order)


def _list(inst, lst, kids, cx, cy, cw, ch, kc):
    horiz = lst.get("FillDirection") == "Horizontal"
    pad = lst.get("Padding") or (0, 0)
    gap = _udim(pad, cw if horiz else ch, kc)
    ha = lst.get("HorizontalAlignment") or "Left"
    va = lst.get("VerticalAlignment") or "Top"
    wraps = bool(lst.get("Wraps"))
    kids = _sorted(kids, lst)
    # Grössen messen (vorläufig bei 0,0)
    for c in kids:
        layout(c, cx, cy, cw, ch, kc, placed=(0, 0))
    lines, cur, run = [], [], 0.0
    for c in kids:
        size = c.rect[2] if horiz else c.rect[3]
        limit = cw if horiz else ch
        if wraps and cur and run + gap + size > limit + 0.5:
            lines.append(cur)
            cur, run = [], 0.0
        run = size if not cur else run + gap + size
        cur.append(c)
    if cur:
        lines.append(cur)
    cross = 0.0
    for line in lines:
        main_total = sum((c.rect[2] if horiz else c.rect[3]) for c in line) + gap * (len(line) - 1)
        cross_size = max((c.rect[3] if horiz else c.rect[2]) for c in line)
        if horiz:
            start = cx + {"Left": 0, "Center": (cw - main_total) / 2, "Right": cw - main_total}[ha]
        else:
            start = cy + {"Top": 0, "Center": (ch - main_total) / 2, "Bottom": ch - main_total}[va]
        pos = start
        for c in line:
            x, y, w, h = c.rect
            if horiz:
                ty = cy + cross + {"Top": 0, "Center": (cross_size - h) / 2, "Bottom": cross_size - h}[va] \
                    if len(lines) > 1 else cy + {"Top": 0, "Center": (ch - h) / 2, "Bottom": ch - h}[va]
                _shift(c, pos - x, ty - y)
                pos += w + gap
            else:
                tx = cx + {"Left": 0, "Center": (cw - w) / 2, "Right": cw - w}[ha]
                _shift(c, tx - x, pos - y)
                pos += h + gap
        cross += cross_size + gap


def _grid(grid, kids, cx, cy, cw, ch, kc):
    cell = grid.get("CellSize") or off(100, 100)
    padu = grid.get("CellPadding") or off(5, 5)
    cwid, chei = cell[0] * cw + cell[1] * kc, cell[2] * ch + cell[3] * kc
    gx, gy = padu[0] * cw + padu[1] * kc, padu[2] * ch + padu[3] * kc
    cols = max(1, int((cw + gx + 0.5) // (cwid + gx)))
    if grid.get("FillDirectionMaxCells"):
        cols = min(cols, int(grid.get("FillDirectionMaxCells")))
    used = min(cols, len(kids)) * (cwid + gx) - gx if kids else 0
    ha = grid.get("HorizontalAlignment") or "Left"
    x0 = cx + {"Left": 0, "Center": (cw - used) / 2, "Right": cw - used}[ha]
    # Welle C 08.12.2026: VerticalAlignment (Reveal-Raster ist senkrecht zentriert)
    rows = -(-len(kids) // cols) if kids else 0
    used_h = rows * (chei + gy) - gy if rows else 0
    va = grid.get("VerticalAlignment") or "Top"
    y0 = cy + {"Top": 0, "Center": (ch - used_h) / 2, "Bottom": ch - used_h}.get(va, 0)
    for i, c in enumerate(_sorted(kids, grid)):
        r, col = divmod(i, cols)
        c.p.setdefault("Size", off(cwid / kc, chei / kc))
        c.p["Size"] = off(cwid / kc, chei / kc)
        layout(c, cx, cy, cw, ch, kc, placed=(x0 + col * (cwid + gx), y0 + r * (chei + gy)))


def _auto_size(inst, w, h, kc):
    """Grösse aus Text und Kindern (AutomaticSize)."""
    x, y = inst.rect[0], inst.rect[1]
    pl, pr, pt, pb = _padding(inst, w, h, kc)
    need_w, need_h = 0.0, 0.0
    if inst.cls in TEXT_CLASSES and inst["Text"]:
        auto = inst["AutomaticSize"]
        maxw = (w - pl - pr) if ("X" not in auto and inst["TextWrapped"]) else 0
        tw, th = T.measure(inst["Text"], inst["Font"], _text_size(inst, kc), maxw, bool(maxw))
        need_w, need_h = tw + pl + pr + 1, th + pt + pb
    lst = inst.mod("UIListLayout")
    # Umriss der Kinder. Zentrierte Listen legen zu breite Kinder auch links über den Rand hinaus:
    # dann zählt die ganze Ausdehnung (vorher wurde dort nur die rechte Hälfte gezählt).
    max_r = max_b = None
    min_l, min_t = x + pl, y + pt
    for c in inst.gui_children():
        if c["Visible"] is False:
            continue
        # Kinder mit Scale-Grösse zählen nicht (Roblox ignoriert sie bei AutomaticSize weitgehend)
        if c["Size"][0] == 0 or lst is not None:
            min_l = min(min_l, c.rect[0])
            max_r = c.rect[0] + c.rect[2] if max_r is None else max(max_r, c.rect[0] + c.rect[2])
        if c["Size"][2] == 0 or lst is not None:
            min_t = min(min_t, c.rect[1])
            max_b = c.rect[1] + c.rect[3] if max_b is None else max(max_b, c.rect[1] + c.rect[3])
    if max_r is not None:
        need_w = max(need_w, max_r - min_l + pl + pr)
    if max_b is not None:
        need_h = max(need_h, max_b - min_t + pt + pb)
    return max(w, need_w), max(h, need_h)
