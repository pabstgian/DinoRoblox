"""text.py - Schrift für uiview: Roblox-Fonts -> Windows-Fonts, Emoji farbig, Umbruch, Messen, Zeichnen mit Rand.

Angenähert (ehrlich): FredokaOne -> Arial Rounded MT Bold, GothamBold -> Segoe UI Bold, GothamBlack -> Segoe UI
Black, GothamMedium -> Segoe UI Semibold; Emoji -> Segoe UI Emoji (Roblox nimmt die Emoji-Schrift des Geräts);
Zeichen wie ✦ -> Segoe UI Symbol. RichText-Tags werden entfernt. Zeilenhöhe = TextSize * 1.15.
"""
from __future__ import annotations

import os
import re
from functools import lru_cache

from PIL import Image, ImageDraw, ImageFont

FONT_DIR = os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts")

FONT_FILES = {
    "FredokaOne": "ARLRDBD.TTF",
    "Fredoka": "ARLRDBD.TTF",
    "GothamBlack": "seguibl.ttf",
    "GothamBold": "segoeuib.ttf",
    "GothamMedium": "seguisb.ttf",
    "Gotham": "segoeui.ttf",
    "SourceSans": "segoeui.ttf",
    "SourceSansBold": "segoeuib.ttf",
    "Bangers": "impact.ttf",
    "LuckiestGuy": "ARLRDBD.TTF",
    "Arcade": "segoeuib.ttf",
}
EMOJI_FILE = "seguiemj.ttf"
SYMBOL_FILE = "seguisym.ttf"
LINE = 1.15
_DROP = {0xFE0F, 0xFE0E, 0x200D}


@lru_cache(maxsize=512)
def font(name: str, px: int):
    file = FONT_FILES.get(name, "segoeuib.ttf")
    return ImageFont.truetype(os.path.join(FONT_DIR, file), max(1, int(px)))


@lru_cache(maxsize=256)
def _special(kind: str, px: int):
    file = EMOJI_FILE if kind == "emoji" else SYMBOL_FILE
    # Segoe UI Emoji rendert farbig nur in bestimmten Grössen sauber; jede Grösse geht mit FreeType 2.10+.
    return ImageFont.truetype(os.path.join(FONT_DIR, file), max(1, int(px)))


@lru_cache(maxsize=4096)
def _has_glyph(file_kind: str, fname: str, ch: str) -> bool:
    """Glyphe vorhanden? Vergleich mit dem Bild eines sicher fehlenden Zeichens (Private Use U+E000)."""
    f = _special(file_kind, 32) if file_kind != "font" else font(fname, 32)
    try:
        a = f.getmask(ch).getbbox()
        b = f.getmask("\ue000").getbbox()
        if a is None:
            return False
        return bytes(f.getmask(ch)) != bytes(f.getmask("\ue000")) or a != b
    except Exception:
        return False


def _is_emojiish(o: int) -> bool:
    return o >= 0x1F000 or 0x2300 <= o <= 0x23FF or 0x2600 <= o <= 0x27BF or 0x2B00 <= o <= 0x2BFF or o in (0x2122, 0x2139)


def runs(text: str, fname: str):
    """Zerlegt Text in (art, text): art = "font" | "emoji" | "symbol"."""
    out = []
    for ch in text:
        o = ord(ch)
        if o in _DROP:
            continue
        kind = "font"
        if o >= 0x2000 or (o >= 0x80 and not _has_glyph("font", fname, ch)):
            if _is_emojiish(o) and _has_glyph("emoji", "", ch):
                kind = "emoji"
            elif _has_glyph("font", fname, ch):
                kind = "font"
            elif _has_glyph("emoji", "", ch):
                kind = "emoji"
            else:
                kind = "symbol"
        if out and out[-1][0] == kind:
            out[-1] = (kind, out[-1][1] + ch)
        else:
            out.append((kind, ch))
    return out


def strip_rich(text: str) -> str:
    return re.sub(r"<[^>]+>", "", text or "")


def _run_font(kind, fname, px):
    if kind == "font":
        return font(fname, px)
    return _special(kind, int(px * 0.92))


def width(text: str, fname: str, px: float) -> float:
    px = max(1, int(round(px)))
    w = 0.0
    for kind, t in runs(text, fname):
        w += _run_font(kind, fname, px).getlength(t)
    return w


def wrap(text: str, fname: str, px: float, max_w: float, do_wrap: bool = True):
    """Zeilen nach Wörtern umbrechen (auch an \\n)."""
    lines = []
    for para in strip_rich(text).split("\n"):
        if not do_wrap or max_w <= 0:
            lines.append(para)
            continue
        words = para.split(" ")
        cur = ""
        for word in words:
            cand = word if cur == "" else cur + " " + word
            if width(cand, fname, px) <= max_w + 0.5 or cur == "":
                cur = cand
            else:
                lines.append(cur)
                cur = word
        lines.append(cur)
    return lines


def measure(text: str, fname: str, px: float, max_w: float = 0, do_wrap: bool = False):
    """(Breite, Höhe) des Textblocks."""
    lines = wrap(text, fname, px, max_w, do_wrap)
    w = max((width(line, fname, px) for line in lines), default=0)
    h = px if len(lines) <= 1 else px * LINE * (len(lines) - 1) + px
    return w, h


def fit_size(text, fname, max_px, box_w, box_h, do_wrap):
    """Grösste Schrift (TextScaled), die in die Box passt, höchstens max_px."""
    px = int(max_px)
    while px > 4:
        w, h = measure(text, fname, px, box_w, do_wrap)
        if w <= box_w + 0.5 and h <= box_h + 0.5:
            return px
        px -= 1
    return 4


def draw_line(layer: Image.Image, x: float, cy: float, line: str, fname: str, px: float, color, stroke=0, stroke_color=(0, 0, 0, 255)):
    """Eine Zeile mit linker Kante x und vertikaler Mitte cy auf ein RGBA-Bild zeichnen."""
    d = ImageDraw.Draw(layer)
    pxi = max(1, int(round(px)))
    for kind, t in runs(line, fname):
        f = _run_font(kind, fname, pxi)
        if kind == "emoji":
            d.text((x, cy), t, font=f, anchor="lm", embedded_color=True)
        else:
            d.text((x, cy), t, font=f, anchor="lm", fill=color,
                   stroke_width=int(round(stroke)), stroke_fill=stroke_color if stroke else None)
        x += f.getlength(t)
    return x
