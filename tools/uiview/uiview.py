"""uiview.py - zeichnet die Bildschirme (ScreenGuis) des Spiels aus dem Code nach, ohne Roblox Studio.

Aufruf (im Projektordner, Pillow-venv, z. B. "$TEMP/modelgen_tools/venv/Scripts/python.exe"):
    python -I -B tools/uiview/uiview.py --list                 # Bildschirme auflisten
    python -I -B tools/uiview/uiview.py                        # alle Bildschirme, alle Geräte
    python -I -B tools/uiview/uiview.py shop rebirth --device phone --out <Ordner>
    python -I -B tools/uiview/uiview.py --ss 1                 # schneller (ohne Supersampling)
    python -I -B tools/uiview/uiview.py --plain                # einfacher Hintergrund statt Lobby
    python -I -B tools/uiview/uiview.py portal --device phone --force-device  # Gerät ausserhalb von DEVICES

Aufbau: theme.py (Werte aus Theme.luau/Kit.luau/Configs), gui.py (Instanzen + Layout), paint.py (Zeichnen),
text.py (Schrift), kit.py (Kit.luau-Nachbau), assets.py (Lobby-Hintergrund über tools/lobbyview, Dino-Bilder aus
build/preview), screens/*.py (je Bildschirm eine Beschreibung, die den Luau-Aufbau mit kit.py nachbaut).
Ausgabe: <out>/<gerät>_<name>.png (Standard build/uiview/).

Ehrlich angenähert: siehe NOTE und die NOTES jedes Bildschirms (stehen unten im Bild).
Geräte: pc 1920x1080 (Maus), phone 844x390 quer (Touch). Roblox-Leiste oben 58 px (neue TopBar), auf dem
Handy zusätzlich Safe-Area links/rechts 44 px (ScreenInsets CoreUISafeInsets).
"""
from __future__ import annotations

import importlib
import os
import pkgutil
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

from PIL import Image, ImageDraw  # noqa: E402

import assets  # noqa: E402
import gui as G  # noqa: E402
import paint as P  # noqa: E402
import text as T  # noqa: E402
import theme as TH  # noqa: E402
from kit import Kit  # noqa: E402

DEVICES = {
    "pc": {"W": 1920, "H": 1080, "touch": False, "inset_top": 58, "inset_lr": 0},
    "phone": {"W": 844, "H": 390, "touch": True, "inset_top": 58, "inset_lr": 44},
}
DEFAULT_OUT = os.path.join(ROOT, "build", "uiview")
NOTE = ("uiview-Nachbau aus dem Code, kein Studio-Bild. Angenähert: Schrift (Arial Rounded statt FredokaOne, Segoe statt "
        "Gotham), Emoji (Windows), 3D-Vorschau = Forma-Vorschaubild, Animationen als Standbild.")


class Ctx:
    def __init__(self, device, theme_values, ss=2):
        d = DEVICES[device]
        self.device = device
        self.W, self.H = d["W"], d["H"]
        self.touch = d["touch"]
        self.inset_top = d["inset_top"]
        self.inset_left = self.inset_right = d["inset_lr"]
        self.ss = ss
        self.theme = theme_values
        self.guis = []
        self.kit = Kit(self)
        self.th = self.kit.th
        self.notes = []

    def screen_gui(self, name, display_order, ignore_inset=False):
        g = G.Inst("ScreenGui", {"Name": name, "DisplayOrder": display_order, "IgnoreGuiInset": ignore_inset})
        self.guis.append(g)
        return g

    def kit_scale(self):
        return self.kit.compute_scale()

    def scaled_root(self, gui_inst, scale=None):
        """Root-Frame mit UIScale wie Kit (für eigene ScreenGuis, die den Kit-Massstab übernehmen)."""
        s = scale or self.kit_scale()
        root = G.Inst("Frame", {"Name": "Root", "Size": G.sc(1 / s, 1 / s), "BackgroundTransparency": 1}, gui_inst)
        G.Inst("UIScale", {"Scale": s}, root)
        return root


def render(ctx, background):
    ss = ctx.ss
    W, H = ctx.W * ss, ctx.H * ss
    canvas = background.convert("RGBA").resize((W, H), Image.LANCZOS)
    painter = P.Painter(W, H)
    for g in sorted(ctx.guis, key=lambda g: (g.get("DisplayOrder") or 0, g.order)):
        if g.get("IgnoreGuiInset"):
            rect = (0, 0, W, H)
        else:
            rect = (ctx.inset_left * ss, ctx.inset_top * ss, W - (ctx.inset_left + ctx.inset_right) * ss, H - ctx.inset_top * ss)
        if g.get("IgnoreGuiInset") and ctx.inset_left:
            rect = (ctx.inset_left * ss, 0, W - (ctx.inset_left + ctx.inset_right) * ss, H)
        g.rect = rect
        g.k = ss
        kids = sorted(g.gui_children(), key=lambda c: (c["ZIndex"], c.order))
        for c in kids:
            G.layout(c, rect[0], rect[1], rect[2], rect[3], ss)
        for c in kids:
            painter.draw_tree(canvas, c, (0, 0, W, H))
    _topbar(canvas, ctx)  # CoreGui (Roblox-Leiste, Spielerliste) liegt in Roblox über allen ScreenGuis
    img = canvas.resize((ctx.W, ctx.H), Image.LANCZOS) if ss != 1 else canvas
    return img


def _topbar(canvas, ctx):
    """Roblox-Leiste oben (angenähert): Menü- und Chat-Knopf links, am PC die Spielerliste rechts."""
    ss = ctx.ss
    d = ImageDraw.Draw(canvas)
    y0, s = 12 * ss, 44 * ss
    x = (ctx.inset_left + 12) * ss
    for _ in range(2):
        d.rounded_rectangle((x, y0, x + s, y0 + s), radius=12 * ss, fill=(18, 18, 22, 150))
        x += s + 12 * ss
    if not ctx.touch:
        w = 190 * ss
        x1 = canvas.width - 12 * ss
        d.rounded_rectangle((x1 - w, y0, x1, y0 + 72 * ss), radius=8 * ss, fill=(18, 18, 22, 140))
        T.draw_line(canvas, x1 - w + 12 * ss, y0 + 18 * ss, "Spieler", "GothamBold", 15 * ss, (255, 255, 255, 220))
        T.draw_line(canvas, x1 - w + 12 * ss, y0 + 50 * ss, "DinoFan123", "GothamMedium", 15 * ss, (230, 230, 235, 220))


def _caption(img, ctx, title, notes):
    """Beschriftung in einem Streifen UNTER dem Bildschirm (ehrlich: Nachbau, was angenähert ist).
    Der Bildschirm selbst bleibt exakt W×H und wird nicht verdeckt. Gibt das neue Bild zurück."""
    size = 13 if ctx.device == "pc" else 10
    lines = [f"{title} · {ctx.device} {ctx.W}×{ctx.H}", NOTE] + list(notes)
    max_w = img.width - 16
    wrapped = []
    for line in lines:
        wrapped.extend(T.wrap(line, "GothamMedium", size, max_w))
    h = int(len(wrapped) * size * 1.35 + 10)
    out = Image.new("RGBA", (img.width, img.height + h), (16, 18, 28, 255))
    out.paste(img, (0, 0))
    y = img.height + 5 + size / 2
    for line in wrapped:
        T.draw_line(out, 8, y, line, "GothamMedium", size, (235, 238, 245, 235))
        y += size * 1.35
    return out


def load_screens():
    import screens
    mods = {}
    for info in pkgutil.iter_modules(screens.__path__):
        m = importlib.import_module(f"screens.{info.name}")
        if hasattr(m, "build") and hasattr(m, "NAME"):
            mods[m.NAME] = m
    return mods


def run(names, devices, out, ss, plain, force=False):
    theme_values = TH.load()
    mods = load_screens()
    hud = mods.get("hud")
    os.makedirs(out, exist_ok=True)
    done = []
    for name in names:
        m = mods[name]
        for dev in devices:
            if not force and dev not in getattr(m, "DEVICES", ("pc", "phone")):
                continue
            t0 = time.time()
            ctx = Ctx(dev, theme_values, ss)
            if getattr(m, "HUD", True) and hud is not None and m is not hud:
                hud.build(ctx)
            m.build(ctx)
            bg_kind = getattr(m, "BACKGROUND", "lobby")
            if plain or bg_kind == "plain":
                bg = assets.plain_background(ctx.W, ctx.H)
            elif bg_kind == "arena":
                bg = assets.plain_background(ctx.W, ctx.H, (110, 170, 230), (150, 120, 80))
            else:
                bg = assets.lobby_background(ctx.W, ctx.H)
            img = render(ctx, bg)
            notes = list(getattr(m, "NOTES", ())) + ctx.notes
            if getattr(m, "HUD", True) and hud is not None and m is not hud:
                notes += list(getattr(hud, "NOTES", ()))
            img = _caption(img, ctx, getattr(m, "TITLE", name), notes)
            path = os.path.join(out, f"{dev}_{name}.png")
            img.convert("RGB").save(path)
            done.append(path)
            print(f"  -> {path}  ({time.time() - t0:.1f} s)")
    return done


def main(argv):
    names, devices, out, ss, plain, force = [], ["pc", "phone"], DEFAULT_OUT, 2, False, False
    it = iter(argv)
    for a in it:
        if a == "--list":
            for n, m in sorted(load_screens().items()):
                print(f"{n:16s} {getattr(m, 'TITLE', '')}  [{', '.join(getattr(m, 'DEVICES', ('pc', 'phone')))}]")
            return 0
        if a == "--out":
            out = next(it)
        elif a == "--ss":
            ss = int(next(it))
        elif a == "--device":
            v = next(it)
            devices = ["pc", "phone"] if v == "both" else [v]
        elif a == "--plain":
            plain = True
        elif a == "--force-device":  # auch Geräte ausserhalb von DEVICES zeichnen (zum Prüfen)
            force = True
        else:
            names.append(a)
    if not names:
        names = sorted(load_screens())
    run(names, devices, out, ss, plain, force)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
