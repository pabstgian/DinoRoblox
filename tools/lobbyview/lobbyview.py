"""lobbyview.py - rendert die Lobby/Welt aus dem Code als Bilder (kein Roblox Studio nötig).

Aufruf (im Projektordner, Pillow-venv):
    python tools/lobbyview/lobbyview.py                    # alle Bilder nach build/lobbyview/
    python tools/lobbyview/lobbyview.py --out <Ordner>     # anderer Ausgabeordner
    python tools/lobbyview/lobbyview.py top portals lab    # nur diese Ansichten
    python tools/lobbyview/lobbyview.py --list             # Ansichten auflisten
    python tools/lobbyview/lobbyview.py --ss 1             # schneller (ohne Kantenglättung)
    python tools/lobbyview/lobbyview.py --width 1600       # Bildbreite

Quellen (nur gelesen): src/shared/Config/{Lobby,Portals,Worlds,Park,Rarities,ModelSizes,Leaderboards}.luau,
src/server/Services/LobbyService/*, src/server/Services/ParkService/PlotBuilder.luau,
src/client/Controllers/LobbyController/PortalLocks.luau, src/client/Controllers/ParkController (Sockel),
src/client/Controllers/BattleUIController/{Arena,Settings}.luau, src/shared/ModelData/** (Dino-Teile).
Die Bau-Logik ist in lobby.py / extras.py nach Python übertragen (bei Änderungen an den Luau-Bauplänen
dort nachziehen; Werte aus den Configs werden bei jedem Lauf frisch gelesen).
"""
from __future__ import annotations

import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

from PIL import Image, ImageDraw, ImageFilter  # noqa: E402

import config  # noqa: E402
import extras  # noqa: E402
import lobby  # noqa: E402
import texts  # noqa: E402
from geom import CF, v_add  # noqa: E402
from render import Camera, Renderer  # noqa: E402

DEFAULT_OUT = os.path.join(ROOT, "build", "lobbyview")

NOTE_SHORT = ("Nachbau aus dem Code. Angenähert: Deko-/Gras-/Felswand-Zufall, Licht & Schatten, Materialien ohne Textur, "
              "Schrift (Segoe statt Gotham), Portal-Kugeln eingefroren (t = 0).")


def stage_thresholds_text(worlds, world_id):
    """Welle C 08.12.2026: Schwellen der Etappen einer Welt, z. B. '300 / 420 / 540' (0 = offen ab Start)."""
    thr = worlds.get("thresholds") or {}
    ids = [st["id"] for st in worlds.get("stages") or [] if st.get("world") == world_id]
    return " / ".join(lobby.format_integer(thr.get(i, 0)) for i in ids)


#: Welle C 08.12.2026: höchste offene Etappe im Beispiel "alle Welten offen" (Bilder 10, 12, Spawn).
SAMPLE_BEST_STAGE = "Eiszeit_1"


class Ctx:
    def __init__(self, args):
        self.args = args
        self.cfg = config.load_all()
        self.w = args["width"]
        self.ss = args["ss"]
        self._lobby = None
        self._lobby_locked = None

    def open_stages(self, upto):
        """Welle C 08.12.2026: offene Etappen bis einschliesslich `upto` (Freischalt-Reihenfolge = Worlds.stages)."""
        out = []
        for st in (self.cfg["worlds"] or {}).get("stages") or []:
            out.append(st["id"])
            if st["id"] == upto:
                break
        return out

    def lobby(self, locked=False):
        w = self.cfg["worlds"]
        if not locked:
            if self._lobby is None:
                self._lobby = lobby.build_lobby(self.cfg, extras.dino_builder_for_lobby)
                # Welle C: Beispiel "alle Welten offen" = Etappen bis Eiszeit I (II, III noch gesperrt)
                lobby.portal_stage_strips(self._lobby, w, self.open_stages(SAMPLE_BEST_STAGE))
            return self._lobby
        if self._lobby_locked is None:
            sc = lobby.build_lobby(self.cfg, extras.dino_builder_for_lobby)
            start = w.get("startWorld", "Trias") if w else "Trias"
            lobby.portal_lock_veils(sc, w, unlocked=(start,), luck_text="1")
            lobby.portal_stage_strips(sc, w, self.open_stages(w.get("startStage", "Trias_1") if w else "Trias_1"))
            self._lobby_locked = sc
        return self._lobby_locked


# ---------------------------------------------------------------------------
# Hilfen
# ---------------------------------------------------------------------------

def render_parts(ctx, parts, cam, labels=None, ingame=True, cull_roof_groups=(), fog=(160.0, 1100.0, 0.42), shadows=True,
                 smoke=None, sky=True, ui=None):
    r = Renderer(cam, ss=ctx.ss, fog=fog, shadows=shadows, sky=sky)
    for p in parts:
        r.add_part(p, cull_roof=p.group in cull_roof_groups)
    r.draw()
    texts.apply_signs(r)
    r.draw_shadows(parts)
    r.draw_transparent()
    img = r.finish()
    if smoke is not None:
        draw_smoke(img, cam, smoke, r.small_depth())
    if labels:
        texts.draw_billboards(img, r, labels, ui=ui or (cam.w / 1600.0), ingame=ingame, depth=r.small_depth())
    return img, r


def draw_smoke(img, cam, base, depth=None):
    """ParticleEmitter des Vulkans (Annäherung): Wolken steigen ~6-10 Studs/s, 7-10 s, Grösse 8 -> 34, Transparenz 0.45 -> 1."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    puffs = [(0.0, 0, 0), (0.12, 2, 1), (0.25, -3, 2), (0.38, 4, -2), (0.5, -2, 3), (0.62, 5, 1), (0.75, -4, -3), (0.88, 3, 4)]
    for t, dx, dz in puffs:
        y = base[1] + t * 75
        p = (base[0] + dx * t * 3, y, base[2] + dz * t * 3)
        pr = cam.project(p)
        if pr is None:
            continue
        size = 8 + (34 - 8) * t
        rad = size * 0.5 * cam.px_per_stud(p)
        a = int(255 * (1 - (0.45 + 0.55 * t)) * 0.9)
        d.ellipse([pr[0] - rad, pr[1] - rad, pr[0] + rad, pr[1] + rad], fill=(104, 92, 92, a))
    layer = layer.filter(ImageFilter.GaussianBlur(max(2, img.width // 300)))
    img.paste(layer, (0, 0), layer)


def footer(img, text=NOTE_SHORT, scale=None):
    scale = scale or img.width / 1600.0
    f = texts.font("GothamMedium", int(13 * scale))
    pad = 6 * scale
    lines = texts._wrap(text, f, img.width - 40 * scale)
    h = int(len(lines) * 17 * scale + pad * 2)
    layer = Image.new("RGBA", (img.width, h), (16, 18, 26, 170))
    d = ImageDraw.Draw(layer)
    y = pad
    for ln in lines:
        d.text((14 * scale, y), ln, font=f, fill=(235, 236, 242, 255))
        y += 17 * scale
    img.paste(layer, (0, img.height - h), layer)


def zone_tags(img, cam, scene, depth=None, only=None, scale=None, dy=8.0, show_sub=False):
    """Werkzeug-Beschriftung (nicht im Spiel): Namensschild über jeder Zone."""
    scale = scale or img.width / 1600.0
    d = ImageDraw.Draw(img, "RGBA")
    for key, z in scene.anchors.items():
        if not key.startswith("Zone:"):
            continue
        zd = z["def"]
        if only and zd["zone"] not in only:
            continue
        p = z["origin"].point((0, zd["labelHeight"] + dy, 0))
        pr = cam.project(p)
        if pr is None or not (0 <= pr[0] <= img.width and 0 <= pr[1] <= img.height):
            continue
        ft = texts.font("GothamBlack", int(17 * scale))
        fs = texts.font("GothamMedium", int(12.5 * scale))
        title = z["display"]
        sub = z["subtitle"] if show_sub else None
        tw = max(ft.getlength(title), fs.getlength(sub) if sub else 0)
        w = tw + 22 * scale
        h = (24 + (16 if sub else 0)) * scale
        x0, y0 = pr[0] - w / 2, pr[1] - h
        d.rounded_rectangle([x0, y0, x0 + w, y0 + h], radius=6 * scale, fill=(250, 250, 248, 235), outline=(30, 32, 42, 255),
                            width=max(1, int(1.5 * scale)))
        d.rounded_rectangle([x0, y0, x0 + 6 * scale, y0 + h], radius=3 * scale, fill=tuple(int(c) for c in z["color"]) + (255,))
        d.text((x0 + 12 * scale, y0 + 2 * scale), title, font=ft, fill=(24, 26, 34, 255))
        if sub:
            d.text((x0 + 12 * scale, y0 + 22 * scale), sub, font=fs, fill=(80, 84, 96, 255))
        d.polygon([(pr[0] - 6 * scale, y0 + h), (pr[0] + 6 * scale, y0 + h), (pr[0], y0 + h + 8 * scale)], fill=(30, 32, 42, 255))


def save(ctx, img, name):
    os.makedirs(ctx.args["out"], exist_ok=True)
    path = os.path.join(ctx.args["out"], name)
    img.save(path, optimize=True)
    print(f"  -> {path}  ({img.width}x{img.height})")
    return path


def zone(scene, name):
    return scene.anchors["Zone:" + name]


def local_cam(z, pos_local, target_local, fov, w, h):
    o = z["origin"]
    return Camera(o.point(pos_local), o.point(target_local), fov=fov, width=w, height=h)


def all_parts(scene, exclude_groups=()):
    return [p for p in scene.parts if p.group not in exclude_groups]


# ---------------------------------------------------------------------------
# Ansichten
# ---------------------------------------------------------------------------

def view_top(ctx):
    """Draufsicht (orthografisch, Norden oben) mit beschrifteten Zonen und Legende."""
    sc = ctx.lobby()
    L = ctx.cfg["lobby"]
    W = ctx.w
    map_h = W
    extent = L["world"]["playableHalf"] + L["rim"]["depth"] + 22
    scale = W / (extent * 2)
    cam = Camera((0, 800, 0), (0, 0, 0), ortho=scale, width=W, height=map_h, up=(0, 0, -1))
    img, r = render_parts(ctx, sc.parts, cam, labels=None, fog=None, sky=False)
    # Hintergrund ausserhalb der Welt: neutral (im Spiel: Himmel/Leere)
    bg = Image.new("RGB", img.size, (46, 52, 64))
    from PIL import ImageMath
    hit = ImageMath.lambda_eval(lambda a: a["convert"]((a["z"] > -1e29) * 255, "L"), z=r.small_depth())
    img = Image.composite(img, bg, hit)
    s = W / 1600.0
    d = ImageDraw.Draw(img, "RGBA")

    def scr(x, z):
        p = cam.project((x, 0, z))
        return (p[0], p[1])

    # Zonen-Beschriftung (Werkzeug): Kästen neben die Stationen, Linie zur Mitte der Station
    place = {
        "Portal_Trias": (-150, -120, "right"), "Portal_Jura": (-60, -165, "right"), "Portal_Kreide": (60, -165, "left"),
        "Portal_Eiszeit": (150, -120, "left"), "Battle": (140, -55, "left"), "Leaderboards": (145, 48, "left"),
        "Lab": (112, 128, "left"), "Park": (40, 160, "left"), "Trade": (-40, 160, "right"), "Shop": (-112, 128, "right"),
        "Lexicon": (-145, 48, "right"), "VipLounge": (-140, -55, "right"),
    }
    for key, z in sc.anchors.items():
        if not key.startswith("Zone:"):
            continue
        zd = z["def"]
        o = z["origin"].p
        a = math.radians(zd["angle"])
        bx, bz, align = place.get(zd["zone"], (math.sin(a) * 168, -math.cos(a) * 168, "center"))
        note = None
        if zd["kind"] == "Leaderboards":
            note = "Tafeln: nur Gerüst (Daten live)"
        if zd["kind"] == "Vip":
            note = "geschlossen, Gold-Rex innen"
        if zd["kind"] == "Portal" and ctx.cfg["worlds"]:
            note = "Etappen I / II / III ab " + stage_thresholds_text(ctx.cfg["worlds"], zd["portalId"]) + " Glück"
        sub = z["subtitle"]
        texts.callout(d, scr(o[0], o[2]), scr(bx, bz), z["display"], f"Zone {zd['zone']}  ·  {sub}", z["color"], scale=s, note=note,
                      align=align, bounds=(8 * s, 8 * s, W - 8 * s, map_h - 8 * s))
    sp = sc.anchors["Spawn"]
    texts.callout(d, scr(sp[0], sp[2]), scr(0, 58), "Spawn / Platz", "LobbySpawn, 4 Zeitalter-Felder, Obelisken", (235, 235, 240), scale=s)
    vt = sc.anchors["VolcanoTop"]
    texts.callout(d, scr(vt[0] - 8, vt[2] + 8), scr(-60, -205), "Vulkan", "Lava (Neon), Rauch", (255, 112, 30), scale=s, align="right")
    texts.callout(d, scr(226, 150), scr(178, 214), "Felswand", "Höhen zufällig (angenähert)", (138, 138, 148), scale=s)
    texts.callout(d, scr(-185, 175), scr(-150, 214), "Deko", "Bäume/Felsen/Farne: Lage angenähert", (62, 140, 70), scale=s)

    # Kompass und Massstab
    cx, cy = W - 70 * s, 70 * s
    d.ellipse([cx - 38 * s, cy - 38 * s, cx + 38 * s, cy + 38 * s], fill=(250, 250, 248, 230), outline=(30, 32, 42, 255), width=2)
    d.polygon([(cx, cy - 30 * s), (cx - 10 * s, cy + 4 * s), (cx + 10 * s, cy + 4 * s)], fill=(210, 50, 40, 255))
    d.polygon([(cx, cy + 30 * s), (cx - 10 * s, cy - 4 * s), (cx + 10 * s, cy - 4 * s)], fill=(60, 64, 76, 255))
    f = texts.font("GothamBlack", int(16 * s))
    d.text((cx - 6 * s, cy - 58 * s), "N", font=f, fill=(255, 255, 255, 255), stroke_width=2, stroke_fill=(20, 20, 28, 255))
    x0, y0 = 30 * s, map_h - 34 * s
    seg = 50 * scale
    fsb = texts.font("GothamBold", int(13 * s))
    for i in range(2):
        d.rectangle([x0 + i * seg, y0, x0 + (i + 1) * seg, y0 + 8 * s], fill=(255, 255, 255, 255) if i % 2 == 0 else (30, 30, 40, 255),
                    outline=(20, 20, 28, 255))
    for i, t in enumerate(("0", "50", "100 Studs")):
        d.text((x0 + i * seg - 4 * s, y0 - 20 * s), t, font=fsb, fill=(255, 255, 255, 255), stroke_width=2, stroke_fill=(20, 20, 28, 255))

    # Legende unter der Karte
    worlds = ctx.cfg["worlds"]
    order_text = ""
    if worlds:
        order_text = "  ·  ".join(f"{pid} I/II/III: {stage_thresholds_text(worlds, pid)}" for pid in worlds["order"])
        order_text += " Glück (Worlds.getThreshold bei 0 Rebirths)"
    lines = [
        ("Originalgetreu aus dem Code: Lage, Grösse, Farbe, Material und Drehung aller Teile (LobbyService/*.luau, "
         "Config/Lobby.luau), Schildtexte (Config/Lobby.luau, Config/Portals.luau). Mitte = (0, 0, 0), Ring-Radius ~100 Studs, "
         "Boden 460 x 460 Studs.", None),
        ("Angenähert: Verteilung von Bäumen, Felsen, Farnen, Gras-Flecken und die Felswand-Höhen. Gleiche Regeln (Mengen, "
         "Abstände, Grössen), aber Python-Zufall statt Roblox Random -> im Spiel an anderen Stellen.", (62, 140, 70)),
        ("Angenähert: Licht (Sonne fix aus Südwest), nur Bodenschatten, Materialien ohne Textur, Schrift Segoe statt Gotham.", (200, 196, 190)),
        ("Welten-Sperre (Config/Worlds.luau): " + (order_text or "aus") + ". Gesperrte Portale sieht der Spieler nur lokal "
         "verhüllt (siehe Bild 11).", (232, 112, 48)),
        ("Nicht in der Lobby: Park-Parzellen liegen bei X = 6000 (eigene Inseln, Bild 41), die Kampf-Arena baut jeder Client "
         "bei (0, 900, 9000) (Bild 31). Spieler, Begleiter, Prompts und Rauch fehlen in dieser Karte.", (90, 200, 100)),
    ]
    leg = Image.new("RGB", (W, int(600 * s)), (34, 38, 48))
    lb = texts.legend(leg, lines, title="Lobby von oben  ·  Legende", pos="tl", width=W - 28 * s, scale=s * 1.05, alpha=255)
    leg = leg.crop((0, 0, W, int(lb[3] + 14 * s)))
    out = Image.new("RGB", (W, map_h + leg.height), (34, 38, 48))
    out.paste(img, (0, 0))
    out.paste(leg, (0, map_h))
    texts.title_bar(out, "Dino-Lobby – Draufsicht", f"{len(sc.parts)} Teile nachgebaut · Norden oben · Spawn schaut nach Norden", scale=s)
    return save(ctx, out, "01_draufsicht.png")


def _iso(ctx, name, pos, target, fov, title, sub, locked=False):
    sc = ctx.lobby(locked)
    W = ctx.w
    H = int(W * 0.625)
    cam = Camera(pos, target, fov=fov, width=W, height=H)
    img, r = render_parts(ctx, sc.parts, cam, labels=None, smoke=sc.anchors["VolcanoSmoke"])
    zone_tags(img, cam, sc, depth=r.small_depth())
    texts.title_bar(img, title, sub, scale=W / 1600.0)
    footer(img, NOTE_SHORT + " Beschriftung = Werkzeug (im Spiel: schwebende Namen bis 160 Studs Abstand).")
    return save(ctx, img, name)


def view_iso_se(ctx):
    return _iso(ctx, "02_iso_suedost.png", (250, 215, 315), (0, 0, -25), 40, "Lobby – Schrägansicht von Südosten",
                "Vorne: Labor, Park, Handel · hinten: Portale und Vulkan")


def view_iso_nw(ctx):
    return _iso(ctx, "03_iso_nordwest.png", (-285, 235, -345), (0, 0, 15), 40, "Lobby – Schrägansicht von Nordwesten",
                "Über den Vulkan · vorne: Trias-Portal, VIP-Lounge · hinten: Shop, Handel, Park")


def view_iso_sw(ctx):
    return _iso(ctx, "04_iso_suedwest.png", (-330, 175, 245), (0, 0, -10), 40, "Lobby – Schrägansicht von Südwesten",
                "Vorne: VIP-Lounge, Lexikon, Shop · rechts: Handel, Park, Labor · hinten: Portale, Arena")


def view_spawn(ctx):
    """Blick beim Spawn (Roblox-Standard-Kamera hinter der Figur, FOV 70), Namen wie im Spiel."""
    sc = ctx.lobby()
    W = ctx.w
    H = int(W * 0.5625)
    sp = sc.anchors["Spawn"]
    cam = Camera((sp[0], sp[1] + 9.5, sp[2] + 13), (sp[0], sp[1] + 6.5, sp[2] - 30), fov=70, width=W, height=H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, ingame=True, smoke=sc.anchors["VolcanoSmoke"])
    texts.title_bar(img, "Blick vom Spawn nach Norden", "Kamera hinter der Spielfigur (FOV 70) · schwebende Namen wie im Spiel",
                    scale=W / 1600.0)
    footer(img)
    return save(ctx, img, "05_spawn_blick.png")


def view_portals(ctx, locked=False):
    sc = ctx.lobby(locked)
    W = ctx.w
    H = int(W * 0.625)
    cam = Camera((0, 46, 60), (0, 7, -80), fov=55, width=W, height=H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, ingame=True, smoke=sc.anchors["VolcanoSmoke"])
    s = W / 1600.0
    if locked:
        w = ctx.cfg["worlds"]
        texts.title_bar(img, "Portale – Sicht eines neuen Spielers",
                        f"Nur {w.get('startWorld', 'Trias')} I offen · Schleier, Schild und Etappen-Leiste lokal (PortalLocks.luau) · Welten-Glück 1", scale=s)
        footer(img, NOTE_SHORT + " Schild 'Ab X Glück' aus Config/Worlds.luau; 'Dein Welten-Glück: 1' = Startwert eines neuen Spielers.")
        return save(ctx, img, "11_portale_gesperrt.png")
    texts.title_bar(img, "Die vier Zeitportale", "Trias · Jura · Kreide · Eiszeit – alle Welten offen, Etappen bis Eiszeit I (Leiste I / II / III unten am Portal)", scale=s)
    footer(img, NOTE_SHORT + " Etappen-Leiste sichtbar bis 160 Studs (Jura/Kreide hier 163 Studs entfernt, vom Spawn 99).")
    return save(ctx, img, "10_portale.png")


def view_portals_locked(ctx):
    return view_portals(ctx, locked=True)


def view_portals_each(ctx):
    sc = ctx.lobby()
    W = ctx.w
    tw, th = W // 2, int(W * 0.3125)
    out = Image.new("RGB", (W, th * 2), (20, 20, 26))
    for i, pid in enumerate(("Trias", "Jura", "Kreide", "Eiszeit")):
        z = zone(sc, "Portal_" + pid)
        cam = local_cam(z, (-9, 10, -40), (0, 10, 0), 48, tw, th)
        img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, ingame=True)
        texts.title_bar(img, z["display"], z["subtitle"], scale=tw / 1600.0 * 1.4)
        out.paste(img, ((i % 2) * tw, (i // 2) * th))
    footer(out)
    return save(ctx, out, "12_portale_einzeln.png")


def view_lab(ctx):
    sc = ctx.lobby()
    W = ctx.w
    H = int(W * 0.625)
    z = zone(sc, "Lab")
    cam = local_cam(z, (-13, 13, -40), (0, 5.5, 0), 52, W, H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, ingame=True)
    texts.title_bar(img, "DNA-Labor", "Glaswände, Doppelhelix in der Röhre, Tische mit Kolben, Bildschirme", scale=W / 1600.0)
    footer(img)
    return save(ctx, img, "20_labor.png")


def view_battle_gate(ctx):
    sc = ctx.lobby()
    W = ctx.w
    H = int(W * 0.625)
    z = zone(sc, "Battle")
    cam = local_cam(z, (-24, 30, -50), (0, 7, 5), 50, W, H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, ingame=True)
    texts.title_bar(img, "Kampf-Arena (Eingang in der Lobby)", "Tor mit Türmen, Bannern, Gitter, Sand-Ring und Feuerschalen", scale=W / 1600.0)
    footer(img)
    return save(ctx, img, "30_kampfarena_lobby.png")


def view_battle_arena(ctx):
    W = ctx.w
    H = int(W * 0.5625)
    A = ctx.cfg["battle"]["arena"]
    sc = extras.build_battle_arena(ctx.cfg, "Land")
    pos, focus, fov = extras.arena_camera(sc, A, W / H)
    cam = Camera(pos, focus, fov=fov, width=W, height=H)
    img, r = render_parts(ctx, sc.parts, cam, fog=(400, 2000, 0.3))
    acts = sc.anchors["arena"]["actors"]
    s = W / 1600.0
    texts.title_bar(img, "Kampf-Ansicht (Land-Arena, nur Client)",
                    f"Bei (0, 900, 9000) · Kamera wie Arena:_fitCamera (FOV {A['cameraFov']}, Neigung {A['cameraPitchDeg']}°) · "
                    f"{acts[0]['id']} ({acts[0]['rarity']}, x{acts[0]['scale']:.2f}) gegen {acts[1]['id']} ({acts[1]['rarity']}, x{acts[1]['scale']:.2f})",
                    scale=s)
    footer(img, "Echte Dino-Modelle aus src/shared/ModelData (detail full, Ruhepose). Ohne Kampf-HUD, Kombo-Kreise und Namensschilder. "
                "Deko-Zufall angenähert. Beispiel-Paarung gewählt (nicht aus dem Spiel).")
    # kleine Einblendungen Wasser/Luft
    for k, at in enumerate(("Wasser", "Luft")):
        sc2 = extras.build_battle_arena(ctx.cfg, at)
        tw, th = int(W * 0.24), int(W * 0.24 * 0.5625)
        pos2, focus2, fov2 = extras.arena_camera(sc2, A, tw / th)
        cam2 = Camera(pos2, focus2, fov=fov2, width=tw, height=th)
        im2, _ = render_parts(ctx, sc2.parts, cam2, fog=(400, 2000, 0.3))
        dd = ImageDraw.Draw(im2)
        dd.rectangle([0, 0, tw - 1, th - 1], outline=(255, 255, 255), width=2)
        dd.text((8, 4), at + "-Arena", font=texts.font("GothamBlack", int(16 * s)), fill=(255, 255, 255), stroke_width=2,
                stroke_fill=(20, 20, 28))
        img.paste(im2, (W - tw - 14 - k * (tw + 10), int(110 * s)))
    return save(ctx, img, "31_kampf_arena.png")


def view_park_gate(ctx):
    sc = ctx.lobby()
    W = ctx.w
    H = int(W * 0.625)
    z = zone(sc, "Park")
    cam = local_cam(z, (16, 14, -42), (0, 9, 3), 54, W, H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, ingame=True)
    texts.title_bar(img, "Dino-Park (Tor in der Lobby)", "Leuchtfläche teleportiert in den eigenen Park (eigene Insel bei X = 6000)",
                    scale=W / 1600.0)
    footer(img)
    return save(ctx, img, "40_park_tor.png")


def view_park_plot(ctx):
    W = ctx.w
    H = int(W * 0.625)
    sc = extras.build_park_plot(ctx.cfg, 1, "Spieler")
    base = sc.anchors["base"]
    width, depth = sc.anchors["size"]
    cam = Camera(base.point((-70, 95, depth / 2 + 95)), base.point((0, 0, -8)), fov=50, width=W, height=H)
    img, r = render_parts(ctx, sc.parts, cam, fog=(400, 2000, 0.3))
    s = W / 1600.0
    texts.title_bar(img, "Dino-Park: eine Parzelle (Server-Hülle + Client-Sockel)",
                    f"{width} x {depth} Studs, 60 Plätze (10 x 6), Parzelle 1 bei X = 6000 · schwebt frei (darunter nichts)", scale=s)
    footer(img, "Hülle (Boden, Zaun, Tor, Schild) aus PlotBuilder.luau; Sockel, Farbstreifen und Dinos baut der Client (ParkController). "
                "Belegung erfunden (20 Beispiel-Dinos aus ModelData, Grösse nach Park.getDisplayScale, detail low). "
                "Unsichtbare Sperrwand und Schilder über den Dinos nicht gezeichnet.")
    return save(ctx, img, "41_park_parzelle.png")


def view_vip(ctx):
    sc = ctx.lobby()
    W = ctx.w
    H = int(W * 0.625)
    z = zone(sc, "VipLounge")
    cam = local_cam(z, (-22, 32, -36), (0, 2, 3), 50, W, H)
    img, r = render_parts(ctx, sc.parts, cam, labels=None, cull_roof_groups=("VipLounge",))
    texts.title_bar(img, "VIP-Lounge (Dach ausgeblendet)", "Gold-Rex-Statue (echtes Modell, Variante Gold, Massstab 0.9), Sofas, Säulen, Kronleuchter",
                    scale=W / 1600.0)
    footer(img, NOTE_SHORT + " Dach für den Einblick weggelassen.")
    return save(ctx, img, "50_vip_innen.png")


SAMPLE_NAMES = ("RexRider", "xX_TriceratopsFan_Xx", "Mia2015", "Du", "Kreidezeit", "DinoKing", "Fossilia", "Ben", "Stego_Steve",
                "MammutMax")
SAMPLE_RARITY = ("Secret · Rainbow", "Secret · Gold", "Mythisch · Rainbow", "Mythisch · Gold", "Mythisch", "Legendär · Gold",
                 "Legendär", "Legendär", "Episch · Gold", "Episch")


def fill_board_rows(ctx, sc):
    """Welle C 08.12.2026: Beispiel-Zeilen wie LobbyController/Boards.luau (Rang-Farben, eigene Zeile grün, Fusszeile
    'Du: Platz 4 · Wert Einheit', `display` für Seltenster Dino und Siegquote). Nur Bild, keine echten Daten."""
    text = ctx.cfg["lobby"]["text"]
    for p in sc.parts:
        sg = getattr(p, "sign", None)
        if not sg or sg.get("kind") != "board":
            continue
        bd = sg["board"]
        fmt = bd.get("format", "number")
        entries = []
        for i, name in enumerate(SAMPLE_NAMES):
            if fmt == "rarity":
                value = SAMPLE_RARITY[i]
            elif fmt == "permille":
                value = ("%.1f %%" % (96.4 - i * 3.7)).replace(".", ",")
            elif bd["id"] == "Coins":
                value = lobby.format_integer(round(48_500_000 * 0.62 ** i, -3))
            else:
                value = lobby.format_integer(round(4812 * 0.8 ** i))
            entries.append({"name": name, "value": value, "self": name == "Du"})
        mine = entries[3]["value"]
        if fmt not in ("rarity", "permille") and bd.get("unitLabel"):
            mine = f"{mine} {bd['unitLabel']}"
        sg["rows"] = {"entries": entries, "footer": text.get("boardsYouRank", "Du: Platz %d · %s") % (4, mine)}


def view_boards(ctx):
    sc = ctx.lobby()
    fill_board_rows(ctx, sc)
    W = ctx.w
    H = int(W * 0.625)
    z = zone(sc, "Leaderboards")
    cam = local_cam(z, (6, 15, -48), (0, 13, 3), 54, W, H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, ingame=True)
    names = ", ".join(b.get("unitLabel") or b["id"] for b in ctx.cfg["boards"])
    texts.title_bar(img, "Bestenlisten-Halle", f"{len(ctx.cfg['boards'])} Tafeln in zwei Reihen ({names}) · Beispiel-Zeilen, im Spiel füllt sie der Client",
                    scale=W / 1600.0)
    footer(img)
    return save(ctx, img, "51_bestenlisten.png")


def view_south(ctx):
    sc = ctx.lobby()
    W = ctx.w
    H = int(W * 0.625)
    cam = Camera((40, 34, 8), (-48, 2, 88), fov=58, width=W, height=H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, ingame=True)
    texts.title_bar(img, "Süd-Westseite: Park-Tor, Handelsplatz, Shop, Lexikon", "Blick vom Platz", scale=W / 1600.0)
    footer(img)
    return save(ctx, img, "52_handel_shop_lexikon.png")


VIEWS = {
    "top": view_top,
    "iso_se": view_iso_se,
    "iso_nw": view_iso_nw,
    "iso_sw": view_iso_sw,
    "spawn": view_spawn,
    "portals": view_portals,
    "portals_locked": view_portals_locked,
    "portals_each": view_portals_each,
    "lab": view_lab,
    "battle_gate": view_battle_gate,
    "battle_arena": view_battle_arena,
    "park_gate": view_park_gate,
    "park_plot": view_park_plot,
    "vip": view_vip,
    "boards": view_boards,
    "south": view_south,
}


def main(argv):
    args = {"out": DEFAULT_OUT, "ss": 2, "width": 1600}
    names = []
    it = iter(argv)
    for a in it:
        if a == "--out":
            args["out"] = next(it)
        elif a == "--ss":
            args["ss"] = int(next(it))
        elif a == "--width":
            args["width"] = int(next(it))
        elif a == "--list":
            for k, fn in VIEWS.items():
                print(f"{k:<16} {(fn.__doc__ or '').strip().splitlines()[0] if fn.__doc__ else ''}")
            return 0
        elif a.startswith("-"):
            print(__doc__)
            return 2
        else:
            names.append(a)
    for n in names:
        if n not in VIEWS:
            print("Unbekannte Ansicht:", n, "| bekannt:", ", ".join(VIEWS))
            return 2
    ctx = Ctx(args)
    t0 = time.time()
    for n in names or list(VIEWS):
        t = time.time()
        print(f"[{n}]")
        VIEWS[n](ctx)
        print(f"  {time.time() - t:.1f}s")
    sc = ctx.lobby()
    if sc.notes:
        print("Hinweise:", *sc.notes, sep="\n  ")
    print(f"fertig in {time.time() - t0:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
