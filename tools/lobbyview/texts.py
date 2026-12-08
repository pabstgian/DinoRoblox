"""texts.py - Schrift: SurfaceGui-Schilder, Bestenlisten-Tafeln, BillboardGui-Namen, Kartenbeschriftung.

Roblox-Schriften (Gotham) gibt es unter Windows nicht: Ersatz Segoe UI Black/Bold/Semibold (Annäherung).
TextScaled wird nachgebaut: grösste Schrift, die (mit Zeilenumbruch) in das Feld passt, höchstens 100 px.
"""
from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

from render import perspective_coeffs

FONT_DIR = os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts")
FONT_FILES = {
    "GothamBlack": ["seguibl.ttf", "ariblk.ttf", "arialbd.ttf"],
    "GothamBold": ["segoeuib.ttf", "arialbd.ttf"],
    "GothamMedium": ["seguisb.ttf", "segoeui.ttf", "arial.ttf"],
    "Regular": ["segoeui.ttf", "arial.ttf"],
}
_font_cache: dict = {}


def font(kind: str, size: int):
    size = max(4, int(size))
    key = (kind, size)
    if key in _font_cache:
        return _font_cache[key]
    f = None
    for fn in FONT_FILES.get(kind, FONT_FILES["GothamBold"]):
        p = os.path.join(FONT_DIR, fn)
        if os.path.exists(p):
            f = ImageFont.truetype(p, size)
            break
    if f is None:
        f = ImageFont.load_default()
    _font_cache[key] = f
    return f


def _wrap(text, fnt, width):
    words = text.split(" ")
    lines = []
    cur = ""
    for w in words:
        t = (cur + " " + w).strip()
        if fnt.getlength(t) <= width or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def fit_text(text, kind, w, h, max_size=100, wrap=True):
    """TextScaled: (Schriftgrösse, Zeilen)."""
    lo, hi = 4, max(4, min(max_size, int(h)))
    best = (lo, [text])
    while lo <= hi:
        mid = (lo + hi) // 2
        f = font(kind, mid)
        lines = _wrap(text, f, w) if wrap else [text]
        lh = mid * 1.18
        ok = all(f.getlength(ln) <= w for ln in lines) and lh * len(lines) <= h + 1
        if ok:
            best = (mid, lines)
            lo = mid + 1
        else:
            hi = mid - 1
    return best


def draw_text_box(draw, box, text, kind, color, align="center", valign="center", stroke=None, stroke_w=0, max_size=100,
                  wrap=True, size=None):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    if size is None:
        size, lines = fit_text(text, kind, w, h, max_size, wrap)
    else:
        lines = [text]
    f = font(kind, size)
    lh = size * 1.18
    total = lh * len(lines)
    if valign == "center":
        y = y0 + (h - total) / 2
    elif valign == "top":
        y = y0
    else:
        y = y1 - total
    for ln in lines:
        tw = f.getlength(ln)
        if align == "center":
            x = x0 + (w - tw) / 2
        elif align == "left":
            x = x0
        else:
            x = x1 - tw
        kw = {}
        if stroke is not None and stroke_w > 0:
            kw = {"stroke_width": stroke_w, "stroke_fill": stroke}
        draw.text((x, y + (lh - size) * 0.35 - size * 0.12), ln, font=f, fill=color, **kw)
        y += lh
    return size


def _c(col):
    return tuple(int(round(x)) for x in col)


# ---------------------------------------------------------------------------
# SurfaceGui-Texturen
# ---------------------------------------------------------------------------

def sign_texture(part, face_color):
    """Build.sign: Zeilen mit Gewicht, UIPadding 6 % oben/unten, 4 % links/rechts, Hintergrund = Teil."""
    sg = part.sign
    pps = sg.get("pps", 30)
    w = max(8, int(part.size[0] * pps))
    h = max(8, int(part.size[1] * pps))
    img = Image.new("RGB", (w, h), _c(face_color))
    draw = ImageDraw.Draw(img)
    if sg["kind"] == "board":
        return board_texture(part, w, h)
    lines = sg["lines"]
    px0, px1 = w * 0.04, w * 0.96
    py0, py1 = h * 0.06, h * 0.94
    if sg.get("nopad"):
        px0, px1, py0, py1 = 0, w, 0, h
    total = sum(max(0.0, ln.get("weight", 1)) for ln in lines) or 1.0
    y = py0
    for ln in lines:
        lh = (py1 - py0) * ln.get("weight", 1) / total
        draw_text_box(draw, (px0, y, px1, y + lh), ln["text"], ln.get("font", "GothamBold"), _c(ln["color"]), wrap=not sg.get("nopad"))
        y += lh
    return img


WIDE_VALUE_FORMATS = ("rarity",)


def truncate(text, kind, size, width):
    """TextTruncate.AtEnd: so viele Zeichen wie passen, dann '…'."""
    f = font(kind, size)
    if f.getlength(text) <= width:
        return text
    while text and f.getlength(text + "…") > width:
        text = text[:-1]
    return text + "…"


def board_texture(part, w, h):
    """BoardHall.buildBoardGui: Gerüst ohne Live-Daten (Status 'Lade Bestenliste ...')."""
    sg = part.sign
    b = sg["cfg"]
    bd = sg["board"]
    img = Image.new("RGB", (w, h), _c(b["background"]))
    draw = ImageDraw.Draw(img)
    muted = _c(b["mutedColor"])
    text = _c(b["textColor"])
    th = h * 0.105
    draw.rectangle([0, 0, w, th], fill=_c(sg["accent"]))
    draw_text_box(draw, (0, th * 0.12, w, th * 0.88), bd["displayName"], "GothamBlack", (255, 255, 255))
    hy0, hy1 = h * 0.105, h * 0.15
    f18 = 18
    draw_text_box(draw, (w * 0.03, hy0, w * 0.17, hy1), "#", "GothamBold", muted, align="left", size=f18)
    # Welle C 08.12.2026: Text-Werte (format rarity) mit breiterer Wert-Spalte wie LobbyController/Boards.widenValueColumn
    if bd.get("format") in WIDE_VALUE_FORMATS:
        name_x1, val_x0 = 0.18 + 0.38, 0.57
    else:
        name_x1, val_x0 = 0.68, 0.69
    draw_text_box(draw, (w * 0.18, hy0, w * name_x1, hy1), "Spieler", "GothamBold", muted, align="left", size=f18)
    draw_text_box(draw, (w * val_x0, hy0, w * 0.97, hy1), bd.get("unitLabel", ""), "GothamBold", muted, align="right", size=f18)
    rows = b["rows"]
    rh = 0.77 / rows
    data = sg.get("rows")  # Welle C 08.12.2026: Beispiel-Zeilen wie LobbyController/Boards.luau (sonst nur Gerüst)
    entries = (data or {}).get("entries") or []
    rank_colors = b.get("rankColors") or []
    for i in range(rows):
        y0 = h * (0.15 + i * rh)
        y1 = h * (0.15 + (i + 1) * rh)
        draw.rectangle([0, y0, w, y1], fill=_c(b["rowA"] if i % 2 == 0 else b["rowB"]))
        if i < len(entries):
            e = entries[i]
            col = _c(b.get("selfColor", text)) if e.get("self") else text
            rc = _c(rank_colors[i]) if i < len(rank_colors) else muted
            draw_text_box(draw, (w * 0.03, y0, w * 0.17, y1), f"#{i + 1}", "GothamBlack", rc, align="left", size=28)
            # Name: TextSize 26, TextTruncate AtEnd; Wert: TextScaled 12..26 (BoardHall.luau)
            draw_text_box(draw, (w * 0.18, y0, w * name_x1, y1), truncate(e["name"], "GothamBold", 26, w * (name_x1 - 0.18)),
                          "GothamBold", col, align="left", size=26)
            vs, _ = fit_text(e["value"], "GothamBold", w * (0.97 - val_x0), y1 - y0, 26, False)
            draw_text_box(draw, (w * val_x0, y0, w * 0.97, y1), e["value"], "GothamBold", col, align="right", size=max(12, vs))
        else:
            draw_text_box(draw, (w * 0.03, y0, w * 0.17, y1), "-", "GothamBlack", muted, align="left", size=28)
    if data:
        draw_text_box(draw, (0, h * 0.92, w, h), data.get("footer") or sg["note"], "GothamBold", muted, size=20)
        return img
    draw_text_box(draw, (0, h * 0.92, w, h), sg["note"], "GothamBold", muted, size=20)
    draw_text_box(draw, (w * 0.05, h * 0.15, w * 0.95, h * 0.92), sg["status"], "GothamBold", text, size=30)
    return img


def apply_signs(rend, cache=None):
    """SurfaceGui-Texturen auf die sichtbaren Vorderseiten (Face 'Front') legen."""
    from PIL import ImageMath

    cam = rend.cam
    for fid, f in rend.signs:
        part = f.part
        sx, sy, sz = part.size
        if f.fname == "Back":
            corners_local = [(-sx / 2, sy / 2, sz / 2), (sx / 2, sy / 2, sz / 2), (sx / 2, -sy / 2, sz / 2), (-sx / 2, -sy / 2, sz / 2)]
        else:
            corners_local = [(sx / 2, sy / 2, -sz / 2), (-sx / 2, sy / 2, -sz / 2), (-sx / 2, -sy / 2, -sz / 2), (sx / 2, -sy / 2, -sz / 2)]
        scr = []
        ok = True
        for c in corners_local:
            pr = cam.project(part.cf.point(c))
            if pr is None:
                ok = False
                break
            scr.append(pr)
        if not ok:
            continue
        x0, y0, x1, y1 = f.bbox
        tex = sign_texture(part, f.color)
        tw, th = tex.size
        src = [(p[0] - x0, p[1] - y0) for p in scr]
        coeffs = perspective_coeffs(src, [(0, 0), (tw, 0), (tw, th), (0, th)])
        if coeffs is None:
            continue
        warped = tex.transform((x1 - x0, y1 - y0), Image.PERSPECTIVE, coeffs, Image.BICUBIC)
        idc = rend.ids.crop(f.bbox)
        m = ImageMath.lambda_eval(lambda a: a["convert"](a["equal"](a["i"], fid) * 255, "L"), i=idc)
        rend.color.paste(warped, (x0, y0), m)


# ---------------------------------------------------------------------------
# BillboardGui (nach dem Verkleinern, in Bild-Pixeln)
# ---------------------------------------------------------------------------

def _rgba_text_layer(w, h):
    return Image.new("RGBA", (int(w), int(h)), (0, 0, 0, 0))


def zone_billboard_image(lab, ui):
    """Build.billboard: 260 x 64 px, Titel 62 % (GothamBlack, Zonenfarbe), Untertitel 38 % (weiss), dunkle Kontur."""
    w, h = lab.size_px[0] * ui, lab.size_px[1] * ui
    img = _rgba_text_layer(w, h)
    d = ImageDraw.Draw(img)
    stroke = (20, 20, 28, 230)
    if lab.subtitle:
        draw_text_box(d, (0, 0, w, h * 0.62), lab.title, "GothamBlack", _c(lab.color) + (255,), stroke=stroke,
                      stroke_w=max(1, int(2 * ui)))
        draw_text_box(d, (0, h * 0.62, w, h), lab.subtitle, "GothamBold", (240, 242, 250, 255), stroke=stroke,
                      stroke_w=max(1, int(1.5 * ui)))
    else:
        draw_text_box(d, (0, 0, w, h), lab.title, "GothamBlack", _c(lab.color) + (255,), stroke=stroke, stroke_w=max(1, int(2 * ui)))
    return img


def lock_billboard_image(lab, w, h):
    """PortalLocks.buildBillboard: Schloss, GESPERRT, 'Ab X Glück', eigenes Welten-Glück (Grösse in Studs)."""
    w, h = max(20, int(w)), max(12, int(h))
    img = _rgba_text_layer(w, h)
    d = ImageDraw.Draw(img)
    gold = (255, 214, 120, 255)
    stroke = (12, 12, 20, 230)
    # Schloss: 22 % x 36 %, Seitenverhältnis 0.85
    lh = h * 0.36
    lw = min(w * 0.22, lh * 0.85)
    lx = w / 2 - lw / 2
    ring = lw * 0.62
    d.ellipse([w / 2 - ring / 2, 0, w / 2 + ring / 2, ring], outline=gold, width=max(2, int(lw * 0.09)))
    d.rounded_rectangle([lx, lh * 0.4, lx + lw, lh], radius=lw * 0.18, fill=gold)
    kh = lh * 0.6 * 0.36
    d.rounded_rectangle([w / 2 - lw * 0.08, lh * 0.4 + lh * 0.6 * 0.48 - kh / 2, w / 2 + lw * 0.08, lh * 0.4 + lh * 0.6 * 0.48 + kh / 2],
                        radius=lw * 0.08, fill=(60, 44, 20, 255))
    sw = max(1, int(h * 0.012))
    draw_text_box(d, (0, h * 0.38, w, h * 0.55), "GESPERRT", "GothamBlack", (245, 245, 250, 255), stroke=stroke, stroke_w=sw)
    draw_text_box(d, (0, h * 0.56, w, h * 0.78), lab.subtitle or "", "GothamBlack", gold, stroke=stroke, stroke_w=sw)
    draw_text_box(d, (0, h * 0.8, w, h * 0.94), lab.extra.get("have", ""), "GothamBold", (190, 196, 214, 255), stroke=stroke, stroke_w=sw)
    return img


def _small_lock(d, cx, cy, size, color):
    """Kleines Schloss statt Emoji 🔒 (Segoe-Ersatzschrift hat kein Farb-Emoji)."""
    bw, bh = size * 0.78, size * 0.55
    ring = size * 0.5
    d.ellipse([cx - ring / 2, cy - size / 2, cx + ring / 2, cy - size / 2 + ring], outline=color, width=max(2, int(size * 0.12)))
    d.rounded_rectangle([cx - bw / 2, cy + size / 2 - bh, cx + bw / 2, cy + size / 2], radius=size * 0.12, fill=color)


def stage_strip_image(lab, w, h):
    """Welle C 08.12.2026, PortalLocks.buildStrip/paintStrip: drei Pillen (0.3 x 0.86, Abstand 0.03, mittig), offen grün
    mit 'II', gesperrt grau mit Schloss + 'III', höchste offene Etappe mit gelbem Rand (4 statt 3 px)."""
    w, h = max(30, int(w)), max(8, int(h))
    img = _rgba_text_layer(w, h)
    d = ImageDraw.Draw(img)
    pills = lab.extra.get("pills") or []
    n = len(pills)
    if n == 0:
        return img
    pw, ph = w * 0.3, h * 0.86
    gap = w * 0.03
    total = n * pw + (n - 1) * gap
    x = (w - total) / 2
    y0 = (h - ph) / 2
    open_c, locked_c = (70, 208, 84, 255), (112, 120, 146, 255)
    outline, best_c = (12, 16, 38, 255), (255, 188, 30, 255)
    for roman, locked, best in pills:
        sw = 4 if best else 3
        d.rounded_rectangle([x, y0, x + pw, y0 + ph], radius=ph / 2, fill=locked_c if locked else open_c,
                            outline=best_c if best else outline, width=sw)
        tcol = (206, 210, 222, 255) if locked else (255, 255, 255, 255)
        tb = (x + pw * 0.07, y0 + ph * 0.12, x + pw * 0.93, y0 + ph * 0.88)
        if locked:
            ls = (tb[3] - tb[1]) * 0.8
            f_size, _ = fit_text(roman, "GothamBlack", (tb[2] - tb[0]) * 0.6, tb[3] - tb[1], 100, False)
            tw = font("GothamBlack", f_size).getlength(roman)
            gx = (tb[0] + tb[2]) / 2 - (ls + ls * 0.25 + tw) / 2
            _small_lock(d, gx + ls / 2, (tb[1] + tb[3]) / 2, ls, tcol)
            draw_text_box(d, (gx + ls * 1.25, tb[1], gx + ls * 1.25 + tw + 1, tb[3]), roman, "GothamBlack", tcol,
                          align="left", size=f_size, stroke=outline, stroke_w=max(1, int(h * 0.02)))
        else:
            draw_text_box(d, tb, roman, "GothamBlack", tcol, wrap=False, stroke=outline, stroke_w=max(1, int(h * 0.02)))
        x += pw + gap
    return img


def draw_billboards(img, rend, labels, ui=1.0, ingame=True, depth=None):
    """Zeichnet BillboardGuis in das fertige Bild. Verdeckung (AlwaysOnTop = false) über die Tiefe je Pixel."""
    from PIL import ImageMath

    cam = rend.cam0
    for lab in labels:
        pr = cam.project(lab.pos)
        if pr is None:
            continue
        x, y, key = pr
        dist = ((lab.pos[0] - cam.pos[0]) ** 2 + (lab.pos[1] - cam.pos[1]) ** 2 + (lab.pos[2] - cam.pos[2]) ** 2) ** 0.5
        if ingame and dist > lab.max_distance:
            continue
        if lab.kind == "lock":
            pps = cam.px_per_stud(lab.pos)
            layer = lock_billboard_image(lab, lab.studs[0] * pps, lab.studs[1] * pps)
            always_on_top = True
        elif lab.kind == "stages":  # Welle C 08.12.2026: Etappen-Leiste (PortalLocks.buildStrip, AlwaysOnTop)
            pps = cam.px_per_stud(lab.pos)
            layer = stage_strip_image(lab, lab.studs[0] * pps, lab.studs[1] * pps)
            always_on_top = True
        else:
            layer = zone_billboard_image(lab, ui)
            always_on_top = False
        lw, lh = layer.size
        ox, oy = int(x - lw / 2), int(y - lh / 2)
        if ox > img.width or oy > img.height or ox + lw < 0 or oy + lh < 0:
            continue
        if not always_on_top and depth is not None:
            k = key
            bx0, by0 = max(0, ox), max(0, oy)
            bx1, by1 = min(img.width, ox + lw), min(img.height, oy + lh)
            if bx1 <= bx0 or by1 <= by0:
                continue
            zc = depth.crop((bx0, by0, bx1, by1))
            vis = ImageMath.lambda_eval(lambda a: a["convert"]((a["z"] < k) * 255, "L"), z=zc)
            alpha = layer.getchannel("A").crop((bx0 - ox, by0 - oy, bx1 - ox, by1 - oy))
            from PIL import ImageChops
            alpha = ImageChops.multiply(alpha, vis)
            sub = layer.crop((bx0 - ox, by0 - oy, bx1 - ox, by1 - oy))
            img.paste(sub.convert("RGB"), (bx0, by0), alpha)
        else:
            img.paste(layer, (ox, oy), layer)


# ---------------------------------------------------------------------------
# Kartenbeschriftung (vom Werkzeug, nicht im Spiel)
# ---------------------------------------------------------------------------

def callout(draw, anchor, box_pos, title, sub, color, scale=1.0, note=None, align="center", bounds=None):
    """Weisser Kasten mit Farbstreifen und Linie zum Ziel."""
    ax, ay = anchor
    bx, by = box_pos
    ft = font("GothamBlack", int(20 * scale))
    fs = font("GothamMedium", int(14 * scale))
    tw = max(ft.getlength(title), fs.getlength(sub or ""), fs.getlength(note or ""))
    pad = 8 * scale
    w = tw + pad * 2 + 8 * scale
    h = (26 + (18 if sub else 0) + (18 if note else 0)) * scale + pad
    if align == "left":
        x0, y0 = bx, by - h / 2
    elif align == "right":
        x0, y0 = bx - w, by - h / 2
    else:
        x0, y0 = bx - w / 2, by - h / 2
    if bounds is not None:
        bx0, by0, bx1, by1 = bounds
        x0 = max(bx0, min(x0, bx1 - w))
        y0 = max(by0, min(y0, by1 - h))
    cx = min(max(ax, x0), x0 + w)
    cy = min(max(ay, y0), y0 + h)
    draw.line([(ax, ay), (cx, cy)], fill=(20, 22, 30), width=max(2, int(3 * scale)))
    draw.line([(ax, ay), (cx, cy)], fill=(255, 255, 255), width=max(1, int(1.4 * scale)))
    r = 5 * scale
    draw.ellipse([ax - r, ay - r, ax + r, ay + r], fill=_c(color), outline=(20, 22, 30), width=max(1, int(2 * scale)))
    draw.rounded_rectangle([x0 + 2 * scale, y0 + 3 * scale, x0 + w + 2 * scale, y0 + h + 3 * scale], radius=7 * scale, fill=(0, 0, 0, 90))
    draw.rounded_rectangle([x0, y0, x0 + w, y0 + h], radius=7 * scale, fill=(252, 252, 250), outline=(30, 32, 40), width=max(1, int(1.5 * scale)))
    draw.rounded_rectangle([x0, y0, x0 + 7 * scale, y0 + h], radius=4 * scale, fill=_c(color))
    tx = x0 + pad + 6 * scale
    draw.text((tx, y0 + pad * 0.6), title, font=ft, fill=(24, 26, 34))
    yy = y0 + pad * 0.6 + 26 * scale
    if sub:
        draw.text((tx, yy), sub, font=fs, fill=(70, 74, 88))
        yy += 18 * scale
    if note:
        draw.text((tx, yy), note, font=fs, fill=(190, 70, 40))


def legend(img, lines, title="Legende", pos="br", width=None, scale=1.0, alpha=232):
    """Halbtransparenter Kasten mit Zeilen: (Text, Farbe oder None, Stil)."""
    from PIL import Image as _I

    ft = font("GothamBlack", int(17 * scale))
    fs = font("GothamMedium", int(13.5 * scale))
    pad = 12 * scale
    lh = 19 * scale
    wrapped = []
    maxw = width or 470 * scale
    for text, col in lines:
        parts = _wrap(text, fs, maxw - pad * 2 - (18 * scale if col else 0))
        for i, p in enumerate(parts):
            wrapped.append((p, col if i == 0 else None, i > 0 and col is not None))
    h = pad * 2 + 26 * scale + lh * len(wrapped)
    w = maxw
    layer = _I.new("RGBA", (int(w), int(h)), (250, 250, 247, alpha))
    d = ImageDraw.Draw(layer)
    d.rectangle([0, 0, w - 1, h - 1], outline=(40, 42, 52, 255), width=max(1, int(1.5 * scale)))
    d.text((pad, pad - 2 * scale), title, font=ft, fill=(24, 26, 34, 255))
    y = pad + 26 * scale
    for text, col, indent in wrapped:
        x = pad
        if col:
            d.rectangle([x, y + 4 * scale, x + 12 * scale, y + 16 * scale], fill=_c(col) + (255,), outline=(30, 30, 40, 255))
            x += 18 * scale
        elif indent:
            x += 18 * scale
        d.text((x, y), text, font=fs, fill=(36, 38, 48, 255))
        y += lh
    m = int(14 * scale)
    if pos == "br":
        xy = (img.width - layer.width - m, img.height - layer.height - m)
    elif pos == "bl":
        xy = (m, img.height - layer.height - m)
    elif pos == "tr":
        xy = (img.width - layer.width - m, m)
    else:
        xy = (m, m)
    img.paste(layer, xy, layer)
    return (xy[0], xy[1], xy[0] + layer.width, xy[1] + layer.height)


def title_bar(img, title, sub=None, scale=1.0):
    from PIL import Image as _I

    ft = font("GothamBlack", int(26 * scale))
    fs = font("GothamMedium", int(15 * scale))
    pad = 12 * scale
    w = max(ft.getlength(title), fs.getlength(sub or "")) + pad * 2
    h = pad * 2 + 30 * scale + (20 * scale if sub else 0)
    layer = _I.new("RGBA", (int(w), int(h)), (20, 22, 30, 205))
    d = ImageDraw.Draw(layer)
    d.text((pad, pad - 4 * scale), title, font=ft, fill=(255, 255, 255, 255))
    if sub:
        d.text((pad, pad + 30 * scale), sub, font=fs, fill=(210, 214, 226, 255))
    img.paste(layer, (int(14 * scale), int(14 * scale)), layer)
