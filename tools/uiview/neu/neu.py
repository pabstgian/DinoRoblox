"""neu.py - Screenshots des neuen UI (src/client/UIStyle: Theme, Kit, Demo) ohne Roblox Studio.

Aufruf (im Projektordner, Pillow-venv):
    python -I -B tools/uiview/neu/neu.py --out <Ordner>                 # alle Bildschirme, PC und Handy
    python -I -B tools/uiview/neu/neu.py inventar --device phone --out <Ordner>
    python -I -B tools/uiview/neu/neu.py --list

Aufbau: theme.py (liest Theme.luau), kit.py (Nachbau von UIStyle/Kit), demo_data.py (liest Demo/Data.luau),
bildschirme.py (Nachbau von Demo/Inventar, Demo/Baukasten, Demo/Hud). Gezeichnet wird mit gui.py, paint.py,
text.py und assets.py aus tools/uiview (nur importiert, nicht geändert).
Ausgabe: <out>/<gerät>_<name>.png und <out>/vergleich_<name>.png (PC-Bild neben der Referenz).
Geräte: pc 1920×1080 (Maus), phone 844×390 quer (Touch, Safe-Area links/rechts 44 px), Roblox-Leiste oben 58 px.
"""
from __future__ import annotations

import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = os.path.dirname(HERE)
sys.path.insert(0, PARENT)
sys.path.insert(0, HERE)  # neu/theme.py und neu/kit.py vor den alten
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

from PIL import Image, ImageDraw, ImageFilter  # noqa: E402

import assets  # noqa: E402
import gui as G  # noqa: E402
import paint as P  # noqa: E402
import text as TX  # noqa: E402
import theme as TH  # noqa: E402

# Schrift-Ersatz (keine LuckiestGuy/FredokaOne-TTF vorhanden): Showcard Gothic für Titel, Arial Rounded für Text.
TX.FONT_FILES["LuckiestGuy"] = "SHOWG.TTF"
TX.FONT_FILES["FredokaOne"] = "ARLRDBD.TTF"

DEVICES = {
    "pc": {"W": 1920, "H": 1080, "touch": False, "inset_top": 58, "inset_lr": 0},
    "phone": {"W": 844, "H": 390, "touch": True, "inset_top": 58, "inset_lr": 44},
}
ROOT = TH.ROOT
DEFAULT_OUT = os.path.join(ROOT, "build", "uiview_neu")
REF_DIR = os.path.join(ROOT, "referenzen", "Referenzen")
NOTE = ("Nachbau aus dem Code (tools/uiview/neu), kein Studio-Bild. Schrift-Ersatz: Showcard Gothic statt LuckiestGuy, "
        "Arial Rounded statt FredokaOne (keine TTF vorhanden). Emoji = Windows-Emoji. Dino-Bild = Forma-Vorschau statt "
        "ViewportFrame. Bewegung als Standbild. Blur = Weichzeichner auf dem Hintergrund.")


class Ctx:
    def __init__(self, device, ss=2, t=0.6):
        d = DEVICES[device]
        self.device = device
        self.W, self.H = d["W"], d["H"]
        self.touch = d["touch"]
        self.inset_top = d["inset_top"]
        self.inset_lr = d["inset_lr"]
        self.ss = ss
        self.t = t
        self.guis = []
        self.roots = {}
        self.notes = []
        self.modal = False
        sw, sh = self.W - 2 * self.inset_lr, self.H - self.inset_top
        self.scale = TH.compute_scale(sw, sh, self.touch)
        self.viewport = (sw / self.scale, sh / self.scale)

    def screen(self, band):
        """Wie Base.screen: ScreenGui je DisplayOrder-Band mit Root-Frame und UIScale."""
        if band in self.roots:
            return self.roots[band]
        g = G.Inst("ScreenGui", {"Name": "UIStyle_" + band, "DisplayOrder": TH.TH["displayOrder"][band]})
        self.guis.append(g)
        s = self.scale
        root = G.Inst("Frame", {"Name": "Root", "Size": G.sc(1 / s, 1 / s), "BackgroundTransparency": 1}, g)
        G.Inst("UIScale", {"Name": "DeviceScale", "Scale": s}, root)
        self.roots[band] = root
        return root


def render(ctx, background):
    ss = ctx.ss
    W, H = ctx.W * ss, ctx.H * ss
    bg = background.convert("RGBA")
    if ctx.modal and TH.TH["anim"]["blurSize"] > 0:
        # BlurEffect.Size ~ Gauss-Radius in Bildschirm-Pixeln (angenähert)
        bg = bg.filter(ImageFilter.GaussianBlur(TH.TH["anim"]["blurSize"] * 0.45 * ctx.H / 1080))
    canvas = bg.resize((W, H), Image.LANCZOS)
    painter = P.Painter(W, H)
    for g in sorted(ctx.guis, key=lambda g: (g.get("DisplayOrder") or 0, g.order)):
        rect = (ctx.inset_lr * ss, ctx.inset_top * ss, W - 2 * ctx.inset_lr * ss, H - ctx.inset_top * ss)
        g.rect = rect
        g.k = ss
        kids = sorted(g.gui_children(), key=lambda c: (c["ZIndex"], c.order))
        for c in kids:
            G.layout(c, rect[0], rect[1], rect[2], rect[3], ss)
        for c in kids:
            painter.draw_tree(canvas, c, (0, 0, W, H))
    _topbar(canvas, ctx)
    return canvas.resize((ctx.W, ctx.H), Image.LANCZOS) if ss != 1 else canvas


def _topbar(canvas, ctx):
    """Roblox-Leiste oben (angenähert): zwei Knöpfe links."""
    ss = ctx.ss
    d = ImageDraw.Draw(canvas)
    y0, s = 12 * ss, 44 * ss
    x = (ctx.inset_lr + 12) * ss
    for _ in range(2):
        d.rounded_rectangle((x, y0, x + s, y0 + s), radius=12 * ss, fill=(18, 18, 22, 150))
        x += s + 12 * ss


def caption(img, ctx, title, notes):
    size = 13 if ctx.device == "pc" else 10
    lines = [f"{title} · {ctx.device} {ctx.W}×{ctx.H} · UIScale {ctx.scale:.2f}, virtuell "
             f"{ctx.viewport[0]:.0f}×{ctx.viewport[1]:.0f}", NOTE] + list(notes)
    wrapped = []
    for line in lines:
        wrapped.extend(TX.wrap(line, "GothamMedium", size, img.width - 16))
    h = int(len(wrapped) * size * 1.35 + 10)
    out = Image.new("RGBA", (img.width, img.height + h), (16, 18, 28, 255))
    out.paste(img, (0, 0))
    y = img.height + 5 + size / 2
    for line in wrapped:
        TX.draw_line(out, 8, y, line, "GothamMedium", size, (235, 238, 245, 235))
        y += size * 1.35
    return out


def compare(ours, ref_name, title):
    """Eigenes PC-Bild (ohne Beschriftung) neben die Referenz, gleiche Höhe."""
    path = os.path.join(REF_DIR, ref_name)
    if not os.path.exists(path):
        return None
    ref = Image.open(path).convert("RGBA")
    h = 720
    a = ours.resize((int(ours.width * h / ours.height), h), Image.LANCZOS)
    b = ref.resize((int(ref.width * h / ref.height), h), Image.LANCZOS)
    out = Image.new("RGBA", (a.width + b.width + 30, h + 44), (16, 18, 28, 255))
    out.paste(a, (0, 44))
    out.paste(b, (a.width + 30, 44))
    TX.draw_line(out, 10, 22, f"Neu: {title} (Nachbau, PC)", "GothamBold", 20, (255, 255, 255, 255))
    TX.draw_line(out, a.width + 40, 22, f"Referenz: {ref_name} (fremdes Spiel, nur Aufbau)", "GothamBold", 20,
                 (255, 255, 255, 255))
    return out


def run(names, devices, out, ss):
    import bildschirme as B
    os.makedirs(out, exist_ok=True)
    done = []
    for name in names:
        spec = B.SCREENS[name]
        for dev in devices:
            t0 = time.time()
            ctx = Ctx(dev, ss)
            spec["build"](ctx)
            bg = assets.lobby_background(ctx.W, ctx.H)
            img = render(ctx, bg)
            path = os.path.join(out, f"{dev}_{name}.png")
            caption(img, ctx, spec["title"], spec.get("notes", ()) + tuple(ctx.notes)).convert("RGB").save(path)
            done.append(path)
            print(f"  -> {path}  ({time.time() - t0:.1f} s)")
            if dev == "pc" and spec.get("ref"):
                cmp_img = compare(img, spec["ref"], spec["title"])
                if cmp_img is not None:
                    cpath = os.path.join(out, f"vergleich_{name}.png")
                    cmp_img.convert("RGB").save(cpath)
                    done.append(cpath)
                    print(f"  -> {cpath}")
    return done


def main(argv):
    import bildschirme as B
    names, devices, out, ss = [], ["pc", "phone"], DEFAULT_OUT, 2
    it = iter(argv)
    for a in it:
        if a == "--list":
            for n, s in B.SCREENS.items():
                print(f"{n:12s} {s['title']}")
            return 0
        if a == "--out":
            out = next(it)
        elif a == "--ss":
            ss = int(next(it))
        elif a == "--device":
            v = next(it)
            devices = ["pc", "phone"] if v == "both" else [v]
        else:
            names.append(a)
    run(names or list(B.SCREENS), devices, out, ss)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
