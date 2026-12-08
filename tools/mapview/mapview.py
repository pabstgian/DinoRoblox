"""mapview.py - Bilder der neuen Map (Grau-Klötze aus MapService) ohne Roblox Studio.

Aufruf (im Projektordner, Pillow-venv):
    "$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/mapview.py              # alle Bilder nach build/mapview/
    ... tools/mapview/mapview.py --out <Ordner>      # anderer Ausgabeordner
    ... tools/mapview/mapview.py karte spawn         # nur diese Ansichten
    ... tools/mapview/mapview.py --list              # Ansichten auflisten
    ... tools/mapview/mapview.py --ss 1              # schneller (ohne Kantenglättung)

Quelle: Config/Map.luau (Masse, Texte), Config/Worlds.luau + Luck.luau (Schwellen bei 0 Rebirths),
Config/Leaderboards.luau (Tafel-Namen). Geometrie: scene.py (Port der MapService-Bauer), Grundriss: layout.py.
Renderer (geom.py, render.py, texts.py): Kopie aus tools/lobbyview.
"""
from __future__ import annotations

import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

from PIL import Image, ImageDraw, ImageMath  # noqa: E402

import layout  # noqa: E402
import mapcfg  # noqa: E402
import scene as scene_mod  # noqa: E402
import texts  # noqa: E402
from render import Camera, Renderer  # noqa: E402

DEFAULT_OUT = os.path.join(ROOT, "build", "mapview")
NOTE = ("Grau-Klötze (Phase 1) aus MapService, nachgebaut in Python. Schrift: Segoe UI Black statt LuckiestGuy, "
        "Arial Rounded statt FredokaOne. Licht, Schatten und Dunst angenähert. Glück-Schwellen bei 0 Rebirths.")
FOG_FAR = (420.0, 3200.0, 0.38)
INK = (20, 22, 30, 255)
WHITE = (255, 255, 255, 255)


class Ctx:
    def __init__(self, args):
        self.args = args
        self.ss = args["ss"]
        self.w = args["width"]
        self._scene = None

    @property
    def scene(self):
        if self._scene is None:
            self._scene = scene_mod.build()
        return self._scene


# ---------------------------------------------------------------------------
# Helfer
# ---------------------------------------------------------------------------

def render_parts(ctx, parts, cam, labels=None, fog=FOG_FAR, shadows=True, sky=True, ui=None):
    r = Renderer(cam, ss=ctx.ss, fog=fog, shadows=shadows, sky=sky)
    for p in parts:
        r.add_part(p)
    r.draw()
    texts.apply_signs(r)
    r.draw_shadows(parts)
    r.draw_transparent()
    img = r.finish()
    if labels:
        texts.draw_billboards(img, r, labels, ui=ui or (cam.w / 1600.0), ingame=True, depth=r.small_depth())
    return img, r


def height_tint(parts, y_ref=150.0):
    """Nur Draufsicht: hohe Teile heller, tiefe dunkler (sonst sehen alle Terrassen von oben gleich aus)."""
    from dataclasses import replace

    from geom import part_corners

    out = []
    for p in parts:
        if p.material == "Neon" or p.sign is not None:
            out.append(p)
            continue
        top = max(c[1] for c in part_corners(p))
        f = max(0.0, min(1.0, top / y_ref))
        base = tuple(x * 0.82 for x in p.color)
        out.append(replace(p, color=tuple(base[i] + (255 - base[i]) * f * 0.55 for i in range(3))))
    return out


def on_background(img, r, color=(46, 52, 64)):
    """Orthografisch: Pixel ohne Treffer neutral färben."""
    hit = ImageMath.lambda_eval(lambda a: a["convert"]((a["z"] > -1e29) * 255, "L"), z=r.small_depth())
    return Image.composite(img, Image.new("RGB", img.size, color), hit)


def save(ctx, img, name):
    os.makedirs(ctx.args["out"], exist_ok=True)
    path = os.path.join(ctx.args["out"], name)
    img.save(path, optimize=True)
    print(f"  -> {path}  ({img.width}x{img.height})")
    return path


def footer(img, text=NOTE, scale=None):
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


def outlined(d, xy, text, size, fill=WHITE, kind="GothamBold", anchor="mm", stroke=2):
    d.text(xy, text, font=texts.font(kind, int(size)), fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=INK)


def dim_line(d, a, b, text, s, offset=0.0, color=(255, 255, 255, 255), size=13, side=1):
    """Masslinie zwischen zwei Bildpunkten mit Endstrichen. `offset` verschiebt senkrecht zur Linie (Pixel)."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / ln, dx / ln
    a = (a[0] + nx * offset, a[1] + ny * offset)
    b = (b[0] + nx * offset, b[1] + ny * offset)
    t = 6 * s
    d.line([a, b], fill=INK, width=max(3, int(4 * s)))
    d.line([a, b], fill=color, width=max(1, int(2 * s)))
    for p in (a, b):
        d.line([(p[0] - nx * t, p[1] - ny * t), (p[0] + nx * t, p[1] + ny * t)], fill=color, width=max(1, int(2 * s)))
    if text:
        f = texts.font("GothamBold", int(size * s))
        tw = f.getlength(text)
        if abs(dy) > abs(dx):
            # senkrechte Linie: Text daneben (links oder rechts), nicht darüber
            gap = 8 * s
            xm = (a[0] + b[0]) / 2
            ym = (a[1] + b[1]) / 2
            if side > 0:
                outlined(d, (xm + gap, ym), text, size * s, fill=color, anchor="lm", stroke=max(2, int(3 * s)))
            else:
                outlined(d, (xm - gap, ym), text, size * s, fill=color, anchor="rm", stroke=max(2, int(3 * s)))
            return
        mid = ((a[0] + b[0]) / 2 + nx * 12 * s * side, (a[1] + b[1]) / 2 + ny * 12 * s * side)
        if tw > ln * 0.95:
            mid = (mid[0], mid[1] + ny * 14 * s * side)
        outlined(d, mid, text, size * s, fill=color, stroke=max(2, int(3 * s)))


def compass(d, cx, cy, s, north_angle=0.0):
    """Kompass: north_angle = Richtung Norden im Bild (0 = oben, 90 = rechts)."""
    d.ellipse([cx - 34 * s, cy - 34 * s, cx + 34 * s, cy + 34 * s], fill=(250, 250, 248, 230), outline=INK, width=2)
    a = math.radians(north_angle)
    ux, uy = math.sin(a), -math.cos(a)
    px, py = -uy, ux
    tip = (cx + ux * 27 * s, cy + uy * 27 * s)
    tail = (cx - ux * 27 * s, cy - uy * 27 * s)
    d.polygon([tip, (cx + px * 9 * s, cy + py * 9 * s), (cx - px * 9 * s, cy - py * 9 * s)], fill=(210, 50, 40, 255))
    d.polygon([tail, (cx + px * 9 * s, cy + py * 9 * s), (cx - px * 9 * s, cy - py * 9 * s)], fill=(60, 64, 76, 255))
    outlined(d, (cx + ux * 50 * s, cy + uy * 50 * s), "N", 17 * s, kind="GothamBlack")


def scale_bar(d, x0, y0, px_per_stud, s, step=50, count=2):
    seg = step * px_per_stud
    for i in range(count):
        d.rectangle([x0 + i * seg, y0, x0 + (i + 1) * seg, y0 + 8 * s], fill=WHITE if i % 2 == 0 else INK, outline=INK)
    for i in range(count + 1):
        label = f"{i * step}" + (" Studs" if i == count else "")
        outlined(d, (x0 + i * seg, y0 - 12 * s), label, 13 * s, anchor="mm")


def thr(sc, stage_id):
    return mapcfg.format_integer(sc.data["thresholds"].get(stage_id, 0))


def legend_below(img, lines, title, s, width):
    leg = Image.new("RGB", (width, int(900 * s)), (34, 38, 48))
    lb = texts.legend(leg, lines, title=title, pos="tl", width=width - 28 * s, scale=s * 1.05, alpha=255)
    leg = leg.crop((0, 0, width, int(lb[3] + 14 * s)))
    out = Image.new("RGB", (width, img.height + leg.height), (34, 38, 48))
    out.paste(img, (0, 0))
    out.paste(leg, (0, img.height))
    return out


# ---------------------------------------------------------------------------
# Ansichten
# ---------------------------------------------------------------------------

def view_karte(ctx):
    """Draufsicht der ganzen Map (Norden rechts) mit Bereichen, Glückswänden und Massen."""
    sc = ctx.scene
    L = sc.layout
    b = L["bounds"]
    W = int(ctx.w * 2)
    s = W / 2133.0
    zlen = b["zMax"] - b["zMin"]
    scale = W / (zlen + 220)
    margin = 190 * s
    H = int((b["xMax"] - b["xMin"]) * scale + 2 * margin)
    zc = (b["zMax"] + b["zMin"]) / 2 + 40
    cam = Camera((0, 900, zc), (0, 0, zc), ortho=scale, width=W, height=H, up=(-1, 0, 0))
    img, r = render_parts(ctx, sc.parts, cam, fog=None, sky=False)
    img = on_background(img, r)
    d = ImageDraw.Draw(img, "RGBA")

    def scr(x, z, y=0.0):
        p = cam.project((x, y, z))
        return (p[0], p[1])

    # Bereiche: Lobby, Gang, Zonen (Name, Portal-Zone, Schwelle, Boden-Höhe)
    lob = L["lobby"]
    outlined(d, scr(-196, 60, 60), "LOBBY-SCHLUCHT", 22 * s, kind="GothamBlack", stroke=max(2, int(4 * s)))
    cr = L["corridor"]["rect"]
    outlined(d, scr(-200, (cr["zMin"] + cr["zMax"]) / 2, 50), "GANG", 18 * s, kind="GothamBlack", stroke=max(2, int(4 * s)))
    for zn in L["zones"]:
        rr = zn["rect"]
        zm = (rr["zMin"] + rr["zMax"]) / 2
        outlined(d, scr(-60, zm, zn["floorY"]), zn["name"], 16 * s, kind="GothamBlack", stroke=max(2, int(4 * s)))
        outlined(d, scr(-36, zm, zn["floorY"]), zn["zoneName"], 10 * s)
        outlined(d, scr(48, zm, zn["floorY"]), f"ab {thr(sc, zn['stageId'])} Glück", 12 * s, fill=(255, 214, 120, 255))
        outlined(d, scr(70, zm, zn["floorY"]), f"Boden y = {zn['floorY']:g}", 10 * s, fill=(210, 214, 226, 255))
    for lvl in L["levels"]:
        rr = lvl["rect"]
        outlined(d, scr(-118, (rr["zMin"] + rr["zMax"]) / 2, 90), lvl["name"].upper(), 20 * s, kind="GothamBlack",
                 fill=(255, 182, 39, 255), stroke=max(2, int(4 * s)))

    # Glückswände: grosse mit Hinweis unter der Karte, kleine als Marke an der Wand
    for w in L["walls"]:
        top = scr(b["xMax"] + 6, w["z"])
        if w["kind"] == "big":
            texts.callout(d, scr(L["levels"][0]["zones"][0]["rect"]["xMax"], w["z"]), (top[0], top[1] + 70 * s),
                          f"Grosse Glückswand {mapcfg.stage_name(sc.worlds, w['stageId'])}", f"ab {thr(sc, w['stageId'])} Glück, "
                          f"{w['height']:g} hoch", (255, 92, 122), scale=s * 0.9)
        else:
            p = scr(100, w["z"])
            outlined(d, (p[0], p[1] + 16 * s), f"Wand {thr(sc, w['stageId'])}", 11 * s, fill=(255, 140, 160, 255))

    # Masskette (Westseite, oben): Längen der Abschnitte
    y_dim = b["xMin"] - 40
    chain = [("Lobby", lob["zMin"] + 0.0, b["zMax"]), ("Gang", cr["zMin"], cr["zMax"])]
    for lvl in L["levels"]:
        if lvl["belt"]:
            chain.append(("", lvl["belt"]["zMin"], lvl["belt"]["zMax"]))
        chain.append((lvl["name"], lvl["rect"]["zMin"], lvl["rect"]["zMax"]))
    cap = L["endCap"]["rect"]
    chain.append(("", cap["zMin"], cap["zMax"]))
    for name, z0, z1 in chain:
        length = z1 - z0
        label = f"{name} {length:g}" if name else f"{length:g}"
        dim_line(d, scr(y_dim, z1), scr(y_dim, z0), label, s, size=12, side=-1)
    dim_line(d, scr(b["xMin"] - 95, b["zMax"]), scr(b["xMin"] - 95, b["zMin"]),
             f"gesamt {zlen:g} Studs (z {b['zMax']:g} bis {b['zMin']:g})", s, size=14, side=-1)
    # Breiten: Lobby 2 x outerHalf, Ebene Boden + Seitenwände
    oh = lob["outerHalf"]
    dim_line(d, scr(-oh, b["zMax"] + 30), scr(oh, b["zMax"] + 30), f"{2 * oh:g}", s, size=13, side=1)
    lv = sc.cfg["levels"]
    zt = L["levels"][0]["zones"][0]["rect"]["zMax"] - 6
    dim_line(d, scr(-lv["floorHalf"], zt), scr(lv["floorHalf"], zt), f"Boden {2 * lv['floorHalf']:g}", s, size=12, side=1)
    zt2 = L["levels"][-1]["zones"][-1]["rect"]["zMin"] + 6
    dim_line(d, scr(lv["floorHalf"], zt2), scr(lv["floorHalf"] + lv["sideWallThickness"], zt2), f"Wand {lv['sideWallThickness']:g}", s, size=11)
    z1 = L["levels"][0]["zones"][0]["rect"]
    dim_line(d, scr(lv["floorHalf"] - 12, z1["zMax"]), scr(lv["floorHalf"] - 12, z1["zMin"]), f"Zone {lv['zoneLength']:g}", s, size=11, side=1)

    # Spawn mit Blickrichtung
    sp = sc.marks["LobbySpawn"]
    lk = sc.marks["LobbySpawnLook"]
    a = scr(sp[0], sp[2])
    tip = scr(sp[0] + lk[0] * 40, sp[2] + lk[2] * 40)
    d.line([a, tip], fill=INK, width=int(6 * s))
    d.line([a, tip], fill=WHITE, width=int(3 * s))
    d.ellipse([a[0] - 6 * s, a[1] - 6 * s, a[0] + 6 * s, a[1] + 6 * s], fill=WHITE, outline=INK, width=2)
    outlined(d, (a[0] + 10 * s, a[1] + 14 * s), "Spawn", 12 * s, anchor="lm")

    compass(d, W - 60 * s, 60 * s, s, north_angle=90)
    scale_bar(d, 30 * s, H - 30 * s, scale, s, step=100, count=2)

    lines = [
        ("Grundriss aus Config/Map.luau (Map.getLayout, Python-Port layout.py), Teile aus MapService/Regions/* "
         "(Port scene.py). Norden rechts, Westen oben. Ursprung (0, 0, 0) = Mitte Lobby-Platz.", None),
        ("Glückswände (rot, Neon, halbtransparent): gross zwischen den Zeitaltern (vor Stufe I), klein zwischen den Zonen. "
         "Phase 1 nur Platzhalter, CanCollide = false. Schwellen aus Worlds.getThreshold bei 0 Rebirths.", (255, 92, 122)),
        ("Ein Zeitportal je Zone (12): PortalId = Etappen-ID, Zonen-Name Portal_<Welt> für Stufe I, sonst Portal_<Etappe>.",
         (255, 182, 39)),
        ("Zwischen den Zeitaltern: Gürtel 40 Studs (Rampe 16 + Plattform 24), jede Ebene 6 Studs höher. "
         "Masse ohne Einheit = Studs.", (125, 132, 148)),
        ("Frei bleiben: Park (6000, 0, 0) und Kampf-Arena (0, 900, 9000). Die Map reicht nur bis x ±256, z +256 bis -1834.",
         (90, 200, 100)),
        ("Schrift-Ersatz (keine TTF vorhanden): Segoe UI Black statt LuckiestGuy, Arial Rounded statt FredokaOne.", (200, 196, 190)),
    ]
    out = legend_below(img, lines, "Neue Map – Draufsicht  ·  Legende", s, W)
    texts.title_bar(out, "Neue Map – Draufsicht", f"{len(sc.parts)} Teile · Lobby, Gang, 4 Zeitalter × 3 Zonen", scale=s)
    return save(ctx, out, "01_karte.png")



def view_lobby(ctx):
    """Lobby-Schlucht von oben (Norden oben): Stationen, Spawn, Terrassen, Trichter, Masse."""
    sc = ctx.scene
    L = sc.layout
    lob = L["lobby"]
    cfg = sc.cfg
    W = ctx.w
    s = W / 1600.0
    oh = lob["outerHalf"]
    z_top = L["corridor"]["rect"]["zMin"] - 20
    z_bot = oh + 14
    scale = W / (2 * oh + 40)
    H = int((z_bot - z_top) * scale)
    zc = (z_top + z_bot) / 2
    cam = Camera((0, 900, zc), (0, 0, zc), ortho=scale, width=W, height=H, up=(0, 0, -1))
    parts = [p for p in sc.parts if p.group in ("Lobby", "Fuser", "Corridor")]
    img, r = render_parts(ctx, height_tint(parts), cam, fog=None, sky=False)
    img = on_background(img, r)
    d = ImageDraw.Draw(img, "RGBA")

    def scr(x, z, y=0.0):
        p = cam.project((x, y, z))
        return (p[0], p[1])

    accent = cfg["blockout"]["accent"]
    place = {
        "Lab": (-150, 72, "right"), "Battle": (0, 200, "center"), "Leaderboards": (-150, -40, "right"),
        "Shop": (-150, -112, "right"), "Trade": (150, -112, "left"), "Park": (150, 40, "left"),
        "VipLounge": (-150, 170, "right"),
    }
    notes = {"Lab": "Mitte des Platzes", "Leaderboards": "9 Tafeln (Config/Leaderboards)", "VipLounge": "Haus auf Terrasse 1, Tür unten",
             "Battle": "Südseite, vor der Tribüne", "Park": "Ostseite"}
    for key, (bx, bz, align) in place.items():
        z = sc.zones.get(key)
        if not z:
            continue
        fr = z["frame"].p
        ax, az = (fr[0], fr[2]) if key != "VipLounge" else (sc.marks["VipOutside"][0], sc.marks["VipOutside"][2])
        texts.callout(d, scr(ax, az), scr(bx, bz), z["displayName"], f"Zone {key} · {z['action']}", accent, scale=s,
                      note=notes.get(key), align=align, bounds=(8 * s, 8 * s, W - 8 * s, H - 8 * s))
    sp = sc.marks["LobbySpawn"]
    lk = sc.marks["LobbySpawnLook"]
    a = scr(sp[0], sp[2])
    tip = scr(sp[0] + lk[0] * 26, sp[2] + lk[2] * 26)
    d.line([a, tip], fill=INK, width=int(7 * s))
    d.line([a, tip], fill=WHITE, width=int(3 * s))
    texts.callout(d, a, scr(150, 118), "Spawn (LobbySpawn)", f"({sp[0]:g}, {sp[2]:g}), Blick {cfg['spawn']['face']:g}° = zum Fuser und Gang",
                  (240, 240, 245), scale=s, align="left")
    cr = L["corridor"]["rect"]
    texts.callout(d, scr(0, (cr["zMin"] + cr["zMax"]) / 2), scr(130, (cr["zMin"] + cr["zMax"]) / 2), "Gang zu den Zeitaltern",
                  f"{cr['xMax'] - cr['xMin']:g} breit, {cr['zMax'] - cr['zMin']:g} lang, Schild \"{cfg['text']['corridorSign']}\"",
                  (125, 132, 148), scale=s, align="left")

    # Masse: Platz, Terrassen, Kamm, Trichter, Gang-Breite
    half = cfg["lobby"]["plazaHalf"]
    tc = cfg["lobby"]["terraces"]
    dim_line(d, scr(-half, half + 6), scr(half, half + 6), f"Platz {2 * half:g} × {2 * half:g}", s, size=14, side=-1)
    zt = -half + 30
    dim_line(d, scr(half, zt), scr(lob["ridgeInner"], zt), f"{tc['count']} Terrassen × {tc['depth']:g}", s, size=12, side=-1)
    dim_line(d, scr(lob["ridgeInner"], zt), scr(oh, zt), f"Kamm {cfg['lobby']['ridge']['depth']:g}", s, size=12, side=-1)
    for t in lob["tiers"]:
        p = scr(t["inner"] + tc["depth"] / 2, -half + 60, t["top"])
        outlined(d, p, f"+{t['top']:g}", 12 * s, fill=(230, 232, 240, 255))
    for band in lob["funnel"]:
        dim_line(d, scr(-band["openHalf"], band["zMax"] - 4), scr(band["openHalf"], band["zMax"] - 4),
                 f"Trichter {2 * band['openHalf']:g}", s, size=11)
    dim_line(d, scr(-oh - 12, oh), scr(-oh - 12, lob["zMin"]), f"{oh - lob['zMin']:g}", s, size=12, side=1)
    rd = cfg["lobby"]["ridge"]
    outlined(d, scr(-oh + 30, oh - 30), f"Kamm {min(rd['south']):g}–{max(rd['south']):g} hoch", 12 * s)

    compass(d, W - 50 * s, H - 60 * s, s, north_angle=0)
    scale_bar(d, 24 * s, H - 24 * s, scale, s, step=50, count=2)
    lines = [
        ("Lobby als quadratischer Platz am Grund einer Schlucht: Berge mit 4 Terrassen auf West, Süd und Ost, die Nordseite "
         "ist offen (Trichter zum Gang). In der Süd-Mitte eine Tribüne mit feinen Stufen (2 hoch, 4 tief).", None),
        ("Bernstein = Akzent (Neon): Station-Kanten, Tür der VIP-Lounge, Portal-Flächen. Die Stationen sind Platzhalter mit vollem "
         "Vertrag (Zone, Prompt, Name, Tags, Marker).", tuple(accent)),
        ("Spawn steht schräg vor dem Fuser, damit der Blick auf Fuser und Gang frei ist. Lexikon fehlt (HUD-Index, offener Punkt).",
         (240, 240, 245)),
        ("Schrift-Ersatz (keine TTF vorhanden): Segoe UI Black statt LuckiestGuy, Arial Rounded statt FredokaOne.", (200, 196, 190)),
    ]
    out = legend_below(img, lines, "Lobby-Schlucht  ·  Legende", s, W)
    texts.title_bar(out, "Lobby-Schlucht – Draufsicht", f"Platz {2 * half:g} × {2 * half:g}, aussen {2 * oh:g} × {oh - lob['zMin']:g} Studs · Norden oben",
                    scale=s)
    return save(ctx, out, "02_lobby_oben.png")



def _persp(ctx, pos, target, fov, title, sub, fname, fog=FOG_FAR, h_ratio=0.5625, tags=None):
    """Perspektive mit BillboardGui-Namen (wie im Spiel, MaxDistance) und optionalen Werkzeug-Schildern."""
    sc = ctx.scene
    W = ctx.w
    H = int(W * h_ratio)
    cam = Camera(pos, target, fov=fov, width=W, height=H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, fog=fog)
    s = W / 1600.0
    if tags:
        d = ImageDraw.Draw(img, "RGBA")
        for world, text, col in tags:
            pr = cam.project(world)
            if pr is None or not (0 <= pr[0] <= W and 0 <= pr[1] <= H):
                continue
            outlined(d, (pr[0], pr[1]), text, 15 * s, fill=col, kind="GothamBlack", stroke=max(2, int(3 * s)))
    footer(img)
    texts.title_bar(img, title, sub, scale=s)
    return save(ctx, img, fname)


def view_spawn(ctx):
    """Blick vom Spawn (Kamera hinter der Figur): Fuser in der Mitte, offener Gang dahinter."""
    sc = ctx.scene
    sp = sc.marks["LobbySpawn"]
    lk = sc.marks["LobbySpawnLook"]
    pos = (sp[0] - lk[0] * 13, sp[1] + 9.5, sp[2] - lk[2] * 13)
    target = (sp[0] + lk[0] * 40, sp[1] + 6.5, sp[2] + lk[2] * 40)
    cr = sc.layout["corridor"]["rect"]
    tags = [((0, 30, (cr["zMin"] + cr["zMax"]) / 2), "Gang", (230, 232, 240, 255))]
    return _persp(ctx, pos, target, 70, "Blick vom Spawn",
                  f"LobbySpawn ({sp[0]:g}, {sp[2]:g}), Blick {sc.cfg['spawn']['face']:g}° · Kamera 13 hinter / 9.5 über der Figur, FOV 70",
                  "03_spawn.png", tags=tags)


def view_gang(ctx):
    """Blick vom Nordrand des Platzes durch den Trichter in den Gang und auf Trias I."""
    sc = ctx.scene
    half = sc.cfg["lobby"]["plazaHalf"]
    cr = sc.layout["corridor"]["rect"]
    return _persp(ctx, (0, 9, -half + 25), (0, 10, cr["zMin"] - 120), 62, "Blick in den Gang",
                  f"vom Platz-Nordrand · Trichter → Gang ({cr['zMax'] - cr['zMin']:g} lang) → Trias I",
                  "04_gang.png")


def view_ebene(ctx):
    """Trias von nah (schräg von oben): 3 Zonen, 3 Portale, kleine Glückswände, grosse Wand zu Jura."""
    sc = ctx.scene
    lvl = sc.layout["levels"][0]
    rr = lvl["rect"]
    tags = []
    for w in sc.layout["walls"]:
        if w["world"] == lvl["world"] or w["stageId"] == sc.layout["levels"][1]["zones"][0]["stageId"]:
            tags.append(((70, w["floorY"] + (20 if w["kind"] == "small" else 52), w["z"]),
                         f"Wand {thr(sc, w['stageId'])}", (255, 140, 160, 255)))
    return _persp(ctx, (92, 58, rr["zMax"] - 10), (-12, 0, rr["zMin"] + 150), 62,
                  f"Ebene {lvl['name']} von nah",
                  f"Zonen I/II/III je {sc.cfg['levels']['zoneLength']:g} × {2 * sc.cfg['levels']['floorHalf']:g}, Portal je Zone, Glückswände rot",
                  "05_ebene_trias.png", tags=tags)


def view_wand(ctx):
    """Grosse Glückswand zwischen Trias und Jura von nah (Schild nach Süden, Rampe, Plattform)."""
    sc = ctx.scene
    w = next(x for x in sc.layout["walls"] if x["kind"] == "big")
    return _persp(ctx, (40, w["floorY"] + 10, w["z"] + 125), (0, w["floorY"] + 22, w["z"]), 58,
                  f"Grosse Glückswand {mapcfg.stage_name(sc.worlds, w['stageId'])}",
                  f"Gürtel: Rampe {sc.cfg['levels']['belt']['rampDepth']:g} + Plattform {sc.cfg['levels']['belt']['platformDepth']:g}, "
                  f"Wand {w['height']:g} hoch, Schwelle {thr(sc, w['stageId'])} Glück (0 Rebirths)",
                  "06_glueckswand.png", fog=(260.0, 2400.0, 0.36))


def view_vogel(ctx):
    """Vogelschau über die ganze Map (Südosten, hoch)."""
    sc = ctx.scene
    b = sc.layout["bounds"]
    tags = [((0, 160, 60), "Lobby", (255, 255, 255, 255)), ((0, 70, (sc.layout["corridor"]["rect"]["zMin"] + sc.layout["corridor"]["rect"]["zMax"]) / 2), "Gang", (255, 255, 255, 255))]
    for lvl in sc.layout["levels"]:
        rr = lvl["rect"]
        tags.append(((0, lvl["floorY"] + 55, (rr["zMin"] + rr["zMax"]) / 2), lvl["name"], (255, 182, 39, 255)))
    return _persp(ctx, (700, 760, 760), (-60, 0, (b["zMin"] + b["zMax"]) / 2 + 140), 40, "Vogelschau",
                  "ganze Map von Südosten · Lobby vorne, Zeitalter nach Norden", "07_vogelschau.png",
                  fog=(600.0, 5200.0, 0.3), tags=tags)


VIEWS = {
    "karte": view_karte,
    "lobby": view_lobby,
    "spawn": view_spawn,
    "gang": view_gang,
    "ebene": view_ebene,
    "wand": view_wand,
    "vogel": view_vogel,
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
                print(f"{k:<10} {(fn.__doc__ or '').strip().splitlines()[0]}")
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
    issues = layout.check(ctx.scene.cfg, ctx.scene.worlds, ctx.scene.layout)
    print("Grundriss-Prüfung:", "ok" if not issues else issues)
    t0 = time.time()
    for n in names or list(VIEWS):
        t = time.time()
        print(f"[{n}]")
        VIEWS[n](ctx)
        print(f"  {time.time() - t:.1f}s")
    print(f"fertig in {time.time() - t0:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
