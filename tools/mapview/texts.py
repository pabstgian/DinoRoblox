"""texts.py - Schrift für den Map-Renderer (Kopie aus tools/lobbyview, gekürzt): SurfaceGui-Schilder,
Bestenlisten-Gerüst, BillboardGui-Namen, Kartenbeschriftung.

Roblox-Schriften gibt es unter Windows nicht. Ersatz (Annäherung):
  LuckiestGuy -> Segoe UI Black, FredokaOne -> Arial Rounded MT Bold, Gotham* -> Segoe UI.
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
    "LuckiestGuy": ["seguibl.ttf", "ariblk.ttf", "arialbd.ttf"],
    "FredokaOne": ["ARLRDBD.TTF", "segoeuib.ttf", "arialbd.ttf"],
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
    """Blocks.sign: Zeilen mit Gewicht, UIPadding 8 % oben/unten, 4 % links/rechts, dunkle Kontur, Hintergrund = Teil."""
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
    py0, py1 = h * 0.08, h * 0.92
    if sg.get("nopad"):
        px0, px1, py0, py1 = 0, w, 0, h
    total = sum(max(0.0, ln.get("weight", 1)) for ln in lines) or 1.0
    y = py0
    sw = max(1, int(h * 0.012))
    for ln in lines:
        lh = (py1 - py0) * ln.get("weight", 1) / total
        draw_text_box(draw, (px0, y, px1, y + lh), ln["text"], ln.get("font", "FredokaOne"), _c(ln["color"]),
                      wrap=not sg.get("nopad"), stroke=(20, 20, 31), stroke_w=sw)
        y += lh
    return img


def board_texture(part, w, h):
    """Contracts.board: Gerüst ohne Live-Daten (Titel-Band, Kopf, Zeilen '-', Status 'Lade ...', Fusszeile)."""
    sg = part.sign
    img = Image.new("RGB", (w, h), _c(sg["background"]))
    draw = ImageDraw.Draw(img)
    white = (255, 255, 255)
    muted = (190, 196, 214)
    th = h * 0.105
    draw.rectangle([0, 0, w, th], fill=_c(sg["accent"]))
    draw_text_box(draw, (w * 0.03, th * 0.1, w * 0.97, th * 0.9), sg["title"], "LuckiestGuy", white, stroke=(20, 20, 31), stroke_w=1)
    hy0, hy1 = h * 0.105, h * 0.15
    draw_text_box(draw, (w * 0.03, hy0, w * 0.17, hy1), "#", "FredokaOne", white, align="left")
    draw_text_box(draw, (w * 0.18, hy0, w * 0.68, hy1), "Spieler", "FredokaOne", white, align="left")
    draw_text_box(draw, (w * 0.69, hy0, w * 0.97, hy1), sg.get("unit", ""), "FredokaOne", white, align="right")
    rows = sg["rows"]
    rh = 0.77 / rows
    for i in range(rows):
        y0, y1 = h * (0.15 + i * rh), h * (0.15 + (i + 1) * rh)
        if i % 2 == 0:
            draw.rectangle([0, y0, w, y1], fill=_c(tuple(x * 0.85 + 255 * 0.15 for x in sg["background"])))
        draw_text_box(draw, (w * 0.03, y0, w * 0.17, y1), "-", "FredokaOne", white, align="left")
    draw_text_box(draw, (0, h * 0.92, w, h), sg["note"], "FredokaOne", muted)
    draw_text_box(draw, (w * 0.05, h * 0.4, w * 0.95, h * 0.67), sg["status"], "FredokaOne", white)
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
    """Blocks.billboard: 260 x 64 px, Titel 62 % (LuckiestGuy, Akzentfarbe), Untertitel 38 % (FredokaOne, weiss)."""
    w, h = lab.size_px[0] * ui, lab.size_px[1] * ui
    img = _rgba_text_layer(w, h)
    d = ImageDraw.Draw(img)
    stroke = (20, 20, 31, 255)
    if lab.subtitle:
        draw_text_box(d, (0, 0, w, h * 0.62), lab.title, "LuckiestGuy", _c(lab.color) + (255,), stroke=stroke,
                      stroke_w=max(1, int(2 * ui)))
        draw_text_box(d, (0, h * 0.62, w, h), lab.subtitle, "FredokaOne", (255, 255, 255, 255), stroke=stroke,
                      stroke_w=max(1, int(1.5 * ui)))
    else:
        draw_text_box(d, (0, 0, w, h), lab.title, "LuckiestGuy", _c(lab.color) + (255,), stroke=stroke, stroke_w=max(1, int(2 * ui)))
    return img


def draw_billboards(img, rend, labels, ui=1.0, ingame=True, depth=None):
    """Zeichnet BillboardGuis in das fertige Bild. Verdeckung (AlwaysOnTop = false) über die Tiefe je Pixel.

    ingame=False (Übersichten, Polish 09.12.2026): Schilder dürfen sich nicht gegenseitig überdecken. Nähere Schilder
    behalten ihren Platz, ein weiter entferntes rückt nach oben, bis es frei steht (nur Bild, im Spiel nicht nötig).
    """
    from PIL import ImageMath

    cam = rend.cam0
    items = []
    for lab in labels:
        pr = cam.project(lab.pos)
        if pr is not None:
            items.append((pr, lab))
    if not ingame:
        items.sort(key=lambda it: -it[0][2])  # key: grösser = näher; Nähere zuerst
    placed = []
    for pr, lab in items:
        x, y, key = pr
        dist = ((lab.pos[0] - cam.pos[0]) ** 2 + (lab.pos[1] - cam.pos[1]) ** 2 + (lab.pos[2] - cam.pos[2]) ** 2) ** 0.5
        if ingame and dist > lab.max_distance:
            continue
        layer = zone_billboard_image(lab, ui)
        always_on_top = False
        lw, lh = layer.size
        ox, oy = int(x - lw / 2), int(y - lh / 2)
        if not ingame:
            for _ in range(len(placed) + 1):
                hit = next((b for b in placed if ox < b[2] and ox + lw > b[0] and oy < b[3] and oy + lh > b[1]), None)
                if hit is None:
                    break
                oy = hit[1] - lh - 2
            placed.append((ox, oy, ox + lw, oy + lh))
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
