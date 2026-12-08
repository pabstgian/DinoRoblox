"""paint.py - zeichnet den GUI-Baum (gui.Inst) mit Pillow.

Unterstützt: Hintergrund mit UICorner, UIGradient (Farbe/Transparenz, Rotation), UIStroke (Border aussen, Contextual
um Text, Verlauf auf dem Rand), alter TextStroke, Text (Umbruch, TextScaled, Ausrichtung, Abschneiden), Bilder
(Platzhalter oder mitgegebenes PIL-Bild in p["_img"]), ClipsDescendants (rechteckig wie in Roblox), ZIndex
(Sibling), Rotation, GroupTransparency (CanvasGroup).
Angenähert: Kantenglättung über Supersampling, Schrift-Ersatz (text.py), Verläufe linear ohne Offset,
UIStroke-Ecken rund (LineJoinMode Round), Emoji ohne Rand.
"""
from __future__ import annotations

import math

from PIL import Image, ImageChops, ImageDraw

import gui as G
import text as T


def _lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def _seq_at(seq, t):
    """seq = [(t, value)], value Farbe (Tupel) oder Zahl."""
    if not seq:
        return None
    if t <= seq[0][0]:
        return seq[0][1]
    for (t0, v0), (t1, v1) in zip(seq, seq[1:]):
        if t <= t1:
            f = 0 if t1 == t0 else (t - t0) / (t1 - t0)
            if isinstance(v0, tuple):
                return _lerp(v0, v1, f)
            return v0 + (v1 - v0) * f
    return seq[-1][1]


def gradient_image(w, h, grad, base=(255, 255, 255), base_alpha=1.0):
    """RGBA-Bild w*h: Grundfarbe * Verlauf (UIGradient: Rotation 0 = links->rechts, 90 = oben->unten)."""
    w, h = max(1, int(w)), max(1, int(h))
    colors = grad.get("Color") or [(0, (255, 255, 255)), (1, (255, 255, 255))]
    alphas = grad.get("Transparency")
    rot = math.radians(grad.get("Rotation") or 0)
    dx, dy = math.cos(rot), math.sin(rot)
    n = 64
    lut_c, lut_a = [], []
    for i in range(n + 1):
        t = i / n
        c = _seq_at(colors, t)
        lut_c.append(tuple(int(base[j] * c[j] / 255) for j in range(3)))
        a = 1 - (_seq_at(alphas, t) if alphas else 0)
        lut_a.append(int(255 * base_alpha * a))
    # Projektion auf die Verlaufsachse, normiert über die Ecken
    corners = [(-w / 2) * dx + (-h / 2) * dy, (w / 2) * dx + (-h / 2) * dy, (-w / 2) * dx + (h / 2) * dy, (w / 2) * dx + (h / 2) * dy]
    lo, hi = min(corners), max(corners)
    span = max(hi - lo, 1e-6)
    small_w, small_h = min(w, 96), min(h, 96)
    img = Image.new("RGBA", (small_w, small_h))
    px = img.load()
    for yy in range(small_h):
        for xx in range(small_w):
            X = (xx + 0.5) / small_w * w - w / 2
            Y = (yy + 0.5) / small_h * h - h / 2
            t = ((X * dx + Y * dy) - lo) / span
            i = max(0, min(n, int(round(t * n))))
            px[xx, yy] = lut_c[i] + (lut_a[i],)
    return img.resize((w, h), Image.BILINEAR)


def _radius(inst, w, h, k):
    c = inst.mod("UICorner")
    if c is None:
        return 0
    u = c.get("CornerRadius") or (0, 8)
    return max(0, min(u[0] * min(w, h) + u[1] * k, min(w, h) / 2))


def _mask(size, box, r):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle(box, radius=max(0, r), fill=255)
    return m


class Painter:
    def __init__(self, W, H):
        self.W, self.H = W, H

    def composite(self, canvas, img, x, y, clip):
        """img (RGBA) bei (x, y) auf canvas legen, beschnitten auf clip = (x0, y0, x1, y1)."""
        x, y = int(round(x)), int(round(y))
        cx0, cy0, cx1, cy1 = [int(round(v)) for v in clip]
        ix0, iy0 = max(x, cx0, 0), max(y, cy0, 0)
        ix1, iy1 = min(x + img.width, cx1, canvas.width), min(y + img.height, cy1, canvas.height)
        if ix1 <= ix0 or iy1 <= iy0:
            return
        part = img.crop((ix0 - x, iy0 - y, ix1 - x, iy1 - y))
        canvas.alpha_composite(part, (ix0, iy0))

    # ---------------------------------------------------------------- Element
    def draw_element(self, canvas, inst, clip, alpha=1.0):
        x, y, w, h = inst.rect
        if w <= 0.5 or h <= 0.5:
            return
        k = inst.k
        r = _radius(inst, w, h, k)
        grad = inst.mod("UIGradient")
        border = None
        contextual = None
        for s in inst.mods("UIStroke"):
            if s.get("Enabled") is False:
                continue
            if s.get("ApplyStrokeMode") == "Contextual" and inst.cls in G.TEXT_CLASSES:
                contextual = s
            else:
                border = s
        bt = inst["BackgroundTransparency"]
        is_text = inst.cls in G.TEXT_CLASSES
        is_frame_like = inst.cls not in ("ImageLabel", "ImageButton", "ViewportFrame") or bt < 1
        # Rand aussen
        if border is not None:
            t = (border.get("Thickness") or 1) * k
            ta = 1 - (border.get("Transparency") or 0)
            col = border.get("Color") or (0, 0, 0)
            ox0, oy0 = x - t, y - t
            size = (int(math.ceil(w + 2 * t)) + 2, int(math.ceil(h + 2 * t)) + 2)
            outer = _mask(size, (0, 0, w + 2 * t, h + 2 * t), r + t if r > 0 else t * 0.5)
            inner = _mask(size, (t, t, t + w, t + h), r)
            ring = ImageChops.subtract(outer, inner)
            sg = border.mod("UIGradient")
            if sg is not None:
                fill = gradient_image(size[0], size[1], sg.p, col, ta * alpha)
            else:
                fill = Image.new("RGBA", size, col + (int(255 * ta * alpha),))
            fa = fill.getchannel("A")
            fill.putalpha(ImageChops.multiply(fa, ring))
            self.composite(canvas, fill, ox0, oy0, clip)
        # Fläche
        if bt < 1 and is_frame_like:
            size = (int(math.ceil(w)) + 1, int(math.ceil(h)) + 1)
            col = inst["BackgroundColor3"]
            a = (1 - bt) * alpha
            if grad is not None:
                fill = gradient_image(size[0], size[1], grad.p, col, a)
            else:
                fill = Image.new("RGBA", size, col + (int(255 * a),))
            m = _mask(size, (0, 0, w, h), r)
            fill.putalpha(ImageChops.multiply(fill.getchannel("A"), m))
            self.composite(canvas, fill, x, y, clip)
        # Bild
        if inst.cls in ("ImageLabel", "ImageButton", "ViewportFrame"):
            self._image(canvas, inst, clip, alpha, r)
        # Text
        if is_text and inst["Text"]:
            self._text(canvas, inst, clip, alpha, contextual, grad)

    def _image(self, canvas, inst, clip, alpha, r):
        x, y, w, h = inst.rect
        src = inst.p.get("_img")
        if src is None:
            if inst.cls == "ViewportFrame" or not inst["Image"]:
                return
            ph = Image.new("RGBA", (int(w) + 1, int(h) + 1), (255, 255, 255, 60))
            ImageDraw.Draw(ph).rectangle((0, 0, w - 1, h - 1), outline=(255, 255, 255, 160), width=max(1, int(inst.k)))
            self.composite(canvas, ph, x, y, clip)
            return
        sw, sh = src.size
        f = min(w / sw, h / sh)
        nw, nh = max(1, int(sw * f)), max(1, int(sh * f))
        img = src.resize((nw, nh), Image.LANCZOS).convert("RGBA")
        tint = inst["ImageColor3"]
        if tint != (255, 255, 255):
            solid = Image.new("RGBA", img.size, tint + (255,))
            img = ImageChops.multiply(img, solid)
        a = (1 - (inst["ImageTransparency"] or 0)) * alpha
        if a < 1:
            img.putalpha(img.getchannel("A").point(lambda v: int(v * a)))
        self.composite(canvas, img, x + (w - nw) / 2, y + (h - nh) / 2, clip)

    def _text(self, canvas, inst, clip, alpha, contextual, grad):
        x, y, w, h = inst.rect
        k = inst.k
        pl, pr, pt, pb = G._padding(inst, w, h, k)
        bx, by, bw, bh = x + pl, y + pt, max(1, w - pl - pr), max(1, h - pt - pb)
        fname = inst["Font"]
        txt = T.strip_rich(str(inst["Text"]))
        wrap = bool(inst["TextWrapped"]) or bool(inst["TextScaled"])
        if inst["TextScaled"]:
            mx = 100
            tc = inst.mod("UITextSizeConstraint")
            if tc is not None:
                mx = tc.get("MaxTextSize") or 100
            px = T.fit_size(txt, fname, mx * k, bw, bh, wrap)
        else:
            px = inst["TextSize"] * k
        lines = T.wrap(txt, fname, px, bw, wrap)
        if inst["TextTruncate"] == "AtEnd":
            # Roblox kürzt auch umbrochenen Text an der Box: überzählige Zeilen weg, letzte Zeile mit "…"
            max_lines = max(1, int((bh - px) / max(1e-6, px * T.LINE)) + 1)
            if len(lines) > max_lines:
                lines = lines[:max_lines]
                lines[-1] = lines[-1].rstrip() + "…"
            out = []
            for line in lines:
                while line and T.width(line, fname, px) > bw:
                    line = line[:-2] + "…" if len(line) > 2 else ""
                out.append(line)
            lines = out
        line_h = px * T.LINE
        total = px + line_h * (len(lines) - 1)
        ya = inst["TextYAlignment"]
        top = by + {"Top": 0, "Center": (bh - total) / 2, "Bottom": bh - total}.get(ya, (bh - total) / 2)
        ta = (1 - inst["TextTransparency"]) * alpha
        if ta <= 0.01:
            return
        stroke, scol = 0, (0, 0, 0, 255)
        if contextual is not None:
            stroke = (contextual.get("Thickness") or 1) * k
            sa = (1 - (contextual.get("Transparency") or 0)) * ta
            scol = tuple(contextual.get("Color") or (0, 0, 0)) + (int(255 * sa),)
        elif (inst["TextStrokeTransparency"] or 1) < 1:
            stroke = max(1.0, 1.0 * k)
            scol = tuple(inst["TextStrokeColor3"]) + (int(255 * (1 - inst["TextStrokeTransparency"]) * ta),)
        pad = int(stroke + px) + 4
        layer = Image.new("RGBA", (int(w + 2 * pad), int(h + 2 * pad)), (0, 0, 0, 0))
        col = tuple(inst["TextColor3"]) + (int(255 * ta),)
        xa = inst["TextXAlignment"]
        for i, line in enumerate(lines):
            lw = T.width(line, fname, px)
            lx = bx + {"Left": 0, "Center": (bw - lw) / 2, "Right": bw - lw}.get(xa, (bw - lw) / 2)
            cy = top + i * line_h + px / 2
            T.draw_line(layer, lx - x + pad, cy - y + pad, line, fname, px, col, stroke, scol)
        if grad is not None:
            gimg = gradient_image(layer.width, layer.height, grad.p)
            layer = ImageChops.multiply(layer, _rgb_only(gimg))
        self.composite(canvas, layer, x - pad, y - pad, clip)

    # ---------------------------------------------------------------- Baum
    def draw_tree(self, canvas, inst, clip, alpha=1.0):
        if inst["Visible"] is False:
            return
        rot = inst["Rotation"] or 0
        group = inst.cls == "CanvasGroup"
        if (rot and abs(rot) > 0.01) or (group and (inst["GroupTransparency"] or 0) > 0):
            # Nur den Ausschnitt des Teilbaums zeichnen und drehen (vorher: bildschirmgrosse Ebene je Element).
            x0, y0, x1, y1 = _subtree_bbox(inst)
            x, y, w, h = inst.rect
            pad = 6 + 0.08 * max(w, h, 1) + 12 * inst.k
            if rot and abs(rot) > 0.01:
                # Ebene symmetrisch um den Drehpunkt; gedreht wird mit expand (nur so gross wie nötig).
                cx, cy = x + w / 2, y + h / 2
                ex = max(cx - x0, x1 - cx) + pad
                ey = max(cy - y0, y1 - cy) + pad
                lx, ly, lw, lh = cx - ex, cy - ey, 2 * ex, 2 * ey
            else:
                lx, ly, lw, lh = x0 - pad, y0 - pad, (x1 - x0) + 2 * pad, (y1 - y0) + 2 * pad
            lx, ly = math.floor(lx), math.floor(ly)
            lw, lh = max(1, math.ceil(lw)), max(1, math.ceil(lh))
            layer = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
            G._shift(inst, -lx, -ly)
            try:
                self._draw_tree_inner(layer, inst, (0, 0, lw, lh), alpha)
            finally:
                G._shift(inst, lx, ly)
            if group and inst["GroupTransparency"]:
                a = 1 - inst["GroupTransparency"]
                layer.putalpha(layer.getchannel("A").point(lambda v: int(v * a)))
            if rot and abs(rot) > 0.01:
                cx, cy = x + w / 2, y + h / 2
                # Drehpunkt = Bildmitte (bis auf Rundung), expand=True vergrössert die Ebene passend.
                layer = layer.rotate(-rot, resample=Image.BICUBIC, expand=True)
                lx, ly = cx - layer.width / 2, cy - layer.height / 2
            self.composite(canvas, layer, lx, ly, clip)
            return
        self._draw_tree_inner(canvas, inst, clip, alpha)

    def _draw_tree_inner(self, canvas, inst, clip, alpha):
        self.draw_element(canvas, inst, clip, alpha)
        sub = clip
        if inst["ClipsDescendants"] or inst.cls == "ScrollingFrame":
            x, y, w, h = inst.rect
            sub = (max(clip[0], x), max(clip[1], y), min(clip[2], x + w), min(clip[3], y + h))
            if sub[2] <= sub[0] or sub[3] <= sub[1]:
                return
        kids = [c for c in inst.gui_children()]
        kids.sort(key=lambda c: (c["ZIndex"], c.order))
        for c in kids:
            self.draw_tree(canvas, c, sub, alpha)


def _rgb_only(img):
    """Verlauf nur als Farbe (Alpha 255), damit multiply die Text-Deckkraft behält."""
    return img.convert("RGB").convert("RGBA")


def _subtree_bbox(inst):
    """Umriss (x0, y0, x1, y1) des sichtbaren Teilbaums (für gedrehte Elemente und CanvasGroups)."""
    x, y, w, h = inst.rect
    x0, y0, x1, y1 = x, y, x + w, y + h
    for c in inst.gui_children():
        if c["Visible"] is False:
            continue
        a, b, cc, d = _subtree_bbox(c)
        x0, y0, x1, y1 = min(x0, a), min(y0, b), max(x1, cc), max(y1, d)
    return x0, y0, x1, y1
