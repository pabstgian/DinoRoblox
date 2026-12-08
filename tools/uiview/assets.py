"""assets.py - Hintergrund (Lobby vom Spawn, über tools/lobbyview, nur gelesen) und Dino-Bilder für uiview.

- Hintergrund: Kamera wie lobbyview "spawn" (hinter der Figur, FOV 70), ohne Titel und Fusszeile, in der
  Bildgrösse des Geräts. Zwischenspeicher: build/uiview/cache/ (git-ignoriert).
- Dino-Bild: ISO-Ansicht aus build/preview/<DinoId>.png (Forma-Vorschau), Hintergrund freigestellt.
  Ersatz für den ViewportFrame (echtes 3D-Bild in Roblox sieht anders aus: Licht, Kamera Kit.Settings.camera*).
"""
from __future__ import annotations

import os
import sys

from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
CACHE = os.path.join(ROOT, "build", "uiview", "cache")
PREVIEW = os.path.join(ROOT, "build", "preview")

_dino_cache = {}


def dino_image(dino_id, silhouette=False, silhouette_color=(10, 12, 18)):
    key = (dino_id, silhouette)
    if key in _dino_cache:
        return _dino_cache[key]
    path = os.path.join(PREVIEW, f"{dino_id}.png")
    if not os.path.exists(path):
        _dino_cache[key] = None
        return None
    src = Image.open(path).convert("RGB")
    w, h = src.size
    quad = src.crop((int(w * 0.503), int(h * 0.53), int(w * 0.997), int(h * 0.997)))
    work = quad.copy()
    magic = (255, 0, 255)
    qw, qh = work.size
    for seed in [(1, 1), (qw - 2, 1), (1, qh - 2), (qw - 2, qh - 2), (qw // 2, 1), (qw // 2, qh - 2), (1, qh // 2), (qw - 2, qh // 2)]:
        if work.getpixel(seed) != magic:
            ImageDraw.floodfill(work, seed, magic, thresh=26)
    rgba = quad.convert("RGBA")
    px_w, px_rgba = work.load(), rgba.load()
    for y in range(qh):
        for x in range(qw):
            if px_w[x, y] == magic:
                px_rgba[x, y] = (0, 0, 0, 0)
    alpha = rgba.getchannel("A").filter(ImageFilter.MinFilter(3))
    rgba.putalpha(alpha)
    box = alpha.getbbox()
    if box:
        rgba = rgba.crop(box)
    if silhouette:
        sil = Image.new("RGBA", rgba.size, silhouette_color + (255,))
        sil.putalpha(rgba.getchannel("A"))
        rgba = sil
    _dino_cache[key] = rgba
    return rgba


def lobby_background(W, H, ss=1):
    """Lobby vom Spawn (lobbyview-Bausteine, nur importiert). Ergebnis wird zwischengespeichert."""
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, f"lobby_spawn_{W}x{H}.png")
    if os.path.exists(path):
        return Image.open(path).convert("RGBA")
    lv_dir = os.path.join(ROOT, "tools", "lobbyview")
    if lv_dir not in sys.path:
        sys.path.insert(0, lv_dir)
    import lobbyview as LV  # noqa: E402

    lctx = LV.Ctx({"width": W, "ss": ss, "out": CACHE})
    scene = lctx.lobby()
    sp = scene.anchors["Spawn"]
    cam = LV.Camera((sp[0], sp[1] + 9.5, sp[2] + 13), (sp[0], sp[1] + 6.5, sp[2] - 30), fov=70, width=W, height=H)
    img, _ = LV.render_parts(lctx, scene.parts, cam, labels=scene.labels, ingame=True, smoke=scene.anchors.get("VolcanoSmoke"))
    img = img.convert("RGBA")
    if img.size != (W, H):
        img = img.resize((W, H), Image.LANCZOS)
    img.save(path)
    return img


def plain_background(W, H, top=(120, 180, 240), bottom=(70, 120, 80)):
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / max(1, H - 1)
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
    return img
