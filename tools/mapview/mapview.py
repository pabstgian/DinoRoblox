"""mapview.py - Bilder der neuen Map (Stufe B, Ausbau aus MapService) ohne Roblox Studio.

Aufruf (im Projektordner, Pillow-venv):
    "$TEMP/modelgen_tools/venv/Scripts/python.exe" -I -B tools/mapview/mapview.py              # alle Bilder nach build/mapview/
    ... tools/mapview/mapview.py --out <Ordner>      # anderer Ausgabeordner
    ... tools/mapview/mapview.py uebersicht spawn    # nur diese Ansichten
    ... tools/mapview/mapview.py --list              # Ansichten auflisten
    ... tools/mapview/mapview.py --ss 1              # schneller (ohne Kantenglättung)

Quelle: Config/Map.luau (Masse, Texte, Zeitalter, Themes), Config/Leaderboards.luau (Tafel-Namen). Geometrie:
scene.py (Port der MapService-Bauer, ein Zeitalter je Scene), Grundriss und Masse: layout.py.
Renderer (geom.py, render.py, texts.py): Kopie aus tools/lobbyview.
Vergleichsfiguren (Avatar, 5-m-Dino, 25-m-Dino) gibt es nur in den Bildern, nicht im Spiel.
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

import detail_lobby  # noqa: E402
import layout  # noqa: E402
import mapcfg  # noqa: E402
import scene as scene_mod  # noqa: E402
import texts  # noqa: E402
from geom import CF, Part  # noqa: E402
from render import Camera, Renderer  # noqa: E402

DEFAULT_OUT = os.path.join(ROOT, "build", "mapview")
NOTE = ("Stufe B (Ausbau) aus MapService, nachgebaut in Python. Material-Texturen nur als Farbe, Schrift: Segoe UI Black statt "
        "LuckiestGuy, Arial Rounded statt FredokaOne. Licht, Schatten und Dunst angenähert, keine Partikel. Strudel und "
        "Kugeln stehen still (im Spiel drehen und kreisen sie).")
FOG_NEAR = (420.0, 3200.0, 0.38)
FOG_WIDE = (1100.0, 4200.0, 0.32)
INK = (20, 22, 30, 255)
WHITE = (255, 255, 255, 255)
FIG_COLORS = {"avatar": (63, 169, 255), "dino": (91, 224, 91), "giant": (255, 138, 61)}


class Ctx:
    def __init__(self, args):
        self.args = args
        self.ss = args["ss"]
        self.w = args["width"]
        self.data = mapcfg.load_all()
        self._scenes = {}

    @property
    def cfg(self):
        return self.data["map"]

    def scene(self, age_id=None):
        age_id = age_id or self.cfg["ages"][0]["id"]
        if age_id not in self._scenes:
            sc = scene_mod.build(self.data, age_id)
            # Eier-Tribüne: Client-Sperre nachgestellt (Trias offen, Rest gesperrt)
            detail_lobby.set_egg_state(sc.parts, detail_lobby.DEMO_UNLOCKED)
            self._scenes[age_id] = sc
        return self._scenes[age_id]


# ---------------------------------------------------------------------------
# Helfer
# ---------------------------------------------------------------------------

def render_parts(ctx, parts, cam, labels=None, fog=FOG_NEAR, shadows=True, sky=True, ui=None, ingame=True):
    """Bild rendern. ingame=False (Übersichten): Namensschilder immer obenauf, ohne Verdeckung und Sichtweite."""
    r = Renderer(cam, ss=ctx.ss, fog=fog, shadows=shadows, sky=sky)
    for p in parts:
        r.add_part(p)
    r.draw()
    texts.apply_signs(r)
    r.draw_shadows(parts)
    r.draw_transparent()
    img = r.finish()
    if labels:
        texts.draw_billboards(img, r, labels, ui=ui or (cam.w / 1600.0), ingame=ingame, depth=r.small_depth() if ingame else None)
    return img, r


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
        xm, ym = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        if abs(dy) > abs(dx):
            gap = 8 * s
            if side > 0:
                outlined(d, (xm + gap, ym), text, size * s, fill=color, anchor="lm", stroke=max(2, int(3 * s)))
            else:
                outlined(d, (xm - gap, ym), text, size * s, fill=color, anchor="rm", stroke=max(2, int(3 * s)))
            return
        outlined(d, (xm, ym - 13 * s * side), text, size * s, fill=color, stroke=max(2, int(3 * s)))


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


def legend_below(img, lines, title, s, width):
    leg = Image.new("RGB", (width, int(900 * s)), (34, 38, 48))
    lb = texts.legend(leg, lines, title=title, pos="tl", width=width - 28 * s, scale=s * 1.05, alpha=255)
    leg = leg.crop((0, 0, width, int(lb[3] + 14 * s)))
    out = Image.new("RGB", (width, img.height + leg.height), (34, 38, 48))
    out.paste(img, (0, 0))
    out.paste(leg, (0, img.height))
    return out


def num(x, digits=1):
    """Zahl mit Komma (deutsch), ohne unnötige Nullen."""
    t = f"{x:.{digits}f}"
    if "." in t:
        t = t.rstrip("0").rstrip(".")
    return t.replace(".", ",")


def thousands(x):
    """Ganze Zahl mit Apostroph als Tausender-Trenner (113'800)."""
    return f"{x:,.0f}".replace(",", "'")


def tags_on(img, cam, tags, s):
    """Werkzeug-Beschriftung (nicht im Spiel): [(Weltpunkt, Text, Farbe)]."""
    d = ImageDraw.Draw(img, "RGBA")
    for world, text, col in tags:
        pr = cam.project(world)
        if pr is None or not (0 <= pr[0] <= img.width and 0 <= pr[1] <= img.height):
            continue
        outlined(d, (pr[0], pr[1]), text, 15 * s, fill=col, kind="GothamBlack", stroke=max(2, int(3 * s)))


# ---------------------------------------------------------------------------
# Vergleichsfiguren (nur Bild)
# ---------------------------------------------------------------------------

def figure(kind, x, y, z, height, face=0.0):
    """Block-Figur mit Füssen bei (x, y, z). face = Blick in Grad (wie Map: 0 = Norden)."""
    color = FIG_COLORS["avatar" if kind == "avatar" else ("giant" if height > 40 else "dino")]
    frame = CF.new(x, y, z) * CF.angles(0, math.radians(face), 0)
    parts = []

    def add(cx, cy, cz, sx, sy, sz, col=color):
        parts.append(Part(name="Figure", cf=frame * CF.new(cx, cy, cz), size=(sx, sy, sz), color=col, group="Figures"))

    h = height
    if kind == "avatar":
        u = h / 5.0
        add(-0.5 * u, 1 * u, 0, 0.9 * u, 2 * u, 0.9 * u, (40, 60, 120))
        add(0.5 * u, 1 * u, 0, 0.9 * u, 2 * u, 0.9 * u, (40, 60, 120))
        add(0, 3 * u, 0, 2 * u, 2 * u, 1 * u)
        add(-1.5 * u, 3 * u, 0, 0.9 * u, 2 * u, 0.9 * u)
        add(1.5 * u, 3 * u, 0, 0.9 * u, 2 * u, 0.9 * u)
        add(0, 4.5 * u, 0, 1.1 * u, 1 * u, 1.1 * u, (245, 205, 160))
        return parts
    # Dino (Theropode, Blick nach lokal -Z): Beine 40 %, Rumpf, Hals, Kopf bis 100 %, Schwanz
    u = h / 10.0
    dark = tuple(c * 0.75 for c in color)
    add(-1.2 * u, 2 * u, 0.5 * u, 1.3 * u, 4 * u, 1.6 * u, dark)
    add(1.2 * u, 2 * u, 0.5 * u, 1.3 * u, 4 * u, 1.6 * u, dark)
    add(0, 5.6 * u, 0, 3.4 * u, 3.4 * u, 6 * u)
    add(0, 7.6 * u, -3.4 * u, 2 * u, 3 * u, 2 * u)
    add(0, 9 * u, -5.2 * u, 2.2 * u, 2 * u, 3.6 * u)
    add(0, 6.0 * u, 5.5 * u, 2.2 * u, 2 * u, 5 * u)
    add(0, 5.6 * u, 9.5 * u, 1.2 * u, 1.2 * u, 4 * u, dark)
    return parts


def figure_set(sc, with_avatar_at=None):
    """Avatar an der Glaswand (Lobby), 5-m-Dino und 25-m-Dino in der Arena (Kampf-Marker FighterA/B)."""
    m = sc.cfg["scale"]
    spm = m["studsPerMeter"]
    fa, fb = sc.marks["FighterA"], sc.marks["FighterB"]
    y = sc.layout["arena"]["floorY"]
    parts = []
    parts += figure("dino", fa[0], y, fa[2], m["dinoMediumMeters"] * spm, face=-90)
    parts += figure("giant", fb[0], y, fb[2], m["dinoGiantMeters"] * spm, face=90)
    ax, az = with_avatar_at or (-24, sc.layout["glass"]["z"] - 4)
    parts += figure("avatar", ax, 0, az, m["avatarHeight"], face=180)
    tags = [
        ((fa[0], y + m["dinoMediumMeters"] * spm + 8, fa[2]), f"Dino {num(m['dinoMediumMeters'])} m = {num(m['dinoMediumMeters'] * spm)} Studs",
         FIG_COLORS["dino"] + (255,)),
        ((fb[0], y + m["dinoGiantMeters"] * spm + 10, fb[2]), f"Riesen-Dino {num(m['dinoGiantMeters'])} m = {num(m['dinoGiantMeters'] * spm)} Studs",
         FIG_COLORS["giant"] + (255,)),
        ((ax, m["avatarHeight"] + 3, az), f"Avatar {num(m['avatarHeight'])} Studs", FIG_COLORS["avatar"] + (255,)),
    ]
    return parts, tags


# ---------------------------------------------------------------------------
# Ansichten
# ---------------------------------------------------------------------------

def overview(ctx, age_id, fname, title_prefix="Übersicht"):
    """Schräg von oben aus Süden (wie das Referenzbild): Arena vorne, Lobby dahinter, Berge rundherum."""
    sc = ctx.scene(age_id)
    W = ctx.w
    H = W
    s = W / 1600.0
    cam = Camera((0, 1010, 1010), (0, -10, 60), fov=29, width=W, height=H)
    img, r = render_parts(ctx, sc.parts, cam, labels=sc.labels, fog=FOG_WIDE, ingame=False, ui=s * 0.62)
    A = sc.layout["arena"]
    inner = A["inner"]
    tags = [((0, A["floorY"] + 2, A["center"]["z"] + 100),
             f"Arena {inner['xMax'] - inner['xMin']:g} × {inner['zMax'] - inner['zMin']:g} · Mauer {sc.cfg['arena']['wallHeight']:g}",
             (255, 255, 255, 255))]
    tags_on(img, cam, tags, s)
    footer(img, NOTE + f" Namensschilder: alle Stationen obenauf eingeblendet (im Spiel verdeckt, Sichtweite "
                       f"{sc.cfg['labels']['maxDistance']:g} Studs).")
    age = sc.age
    nxt = sc.zones["AgePortal"].get("targetAge") or "keins (letztes Zeitalter)"
    texts.title_bar(img, f"{title_prefix} {age['name']}",
                    f"Lobby + Arena, Theme {age['theme']} · Ursprung {tuple(age['origin'])} · Portal nach: {nxt} · {len(sc.parts)} Teile",
                    scale=s)
    return save(ctx, img, fname)


def view_uebersicht(ctx):
    """01: Übersicht schräg von oben wie das Referenzbild (Heim-Zeitalter Trias)."""
    return overview(ctx, ctx.cfg["ages"][0]["id"], "01_uebersicht.png")


def view_draufsicht(ctx):
    """02: Draufsicht Lobby + Arena mit Massen und Laufzeiten vom Spawn (Norden oben)."""
    sc = ctx.scene()
    cfg = sc.cfg
    L = sc.layout
    A = L["arena"]
    W = ctx.w
    s = W / 1600.0
    x_half = 300
    z_top, z_bot = -250, 500
    scale = W / (2 * x_half)
    H = int((z_bot - z_top) * scale)
    zc = (z_top + z_bot) / 2
    cam = Camera((0, 900, zc), (0, 0, zc), ortho=scale, width=W, height=H, up=(0, 0, -1))
    parts = [p for p in sc.parts if not p.name.startswith(("Mountain", "Snow"))]
    img, r = render_parts(ctx, parts, cam, fog=None, sky=False)
    img = on_background(img, r)
    d = ImageDraw.Draw(img, "RGBA")

    def scr(x, z, y=0.0):
        p = cam.project((x, y, z))
        return (p[0], p[1])

    pl = L["lobby"]["plaza"]
    inner = A["inner"]
    G = L["glass"]
    T = L["lobby"]["tribune"]
    # Masse Platz
    dim_line(d, scr(pl["xMin"], T["zMin"] - 22), scr(pl["xMax"], T["zMin"] - 22), f"Platz {pl['xMax'] - pl['xMin']:g}", s, size=14)
    dim_line(d, scr(pl["xMax"] + 22, pl["zMin"]), scr(pl["xMax"] + 22, pl["zMax"]), f"{pl['zMax'] - pl['zMin']:g}", s, size=14, side=1)
    dim_line(d, scr(T["xMin"], T["zMin"] - 8), scr(T["xMax"], T["zMin"] - 8), f"Eier-Tribüne {num(T['xMax'] - T['xMin'], 0)} × {num(T['zMax'] - T['zMin'], 0)}", s,
             size=12)
    dim_line(d, scr(G["xMin"], G["z"] - 14), scr(G["xMax"], G["z"] - 14), "", s, size=12)
    outlined(d, scr(0, G["z"] - 22), f"Glaswand {G['xMax'] - G['xMin']:g} breit, {G['top']:g} hoch", 12 * s,
             fill=(200, 244, 255, 255))
    # Masse Arena
    dim_line(d, scr(inner["xMin"], inner["zMax"] + 52), scr(inner["xMax"], inner["zMax"] + 52), f"Arena {inner['xMax'] - inner['xMin']:g}",
             s, size=14, side=-1)
    dim_line(d, scr(inner["xMax"] + 58, inner["zMin"]), scr(inner["xMax"] + 58, inner["zMax"]), f"{inner['zMax'] - inner['zMin']:g}", s,
             size=14, side=1)
    a = cfg["arena"]
    outlined(d, scr(0, A["center"]["z"] + 62), f"Sandboden y = {A['floorY']:g}  ·  Mauer {a['wallHeight']:g} hoch "
             f"({num(a['wallHeight'] / cfg['scale']['studsPerMeter'])} m), Krone y = {A['wallTop']:g}", 13 * s)
    outlined(d, scr(0, A["center"]["z"] + 82),
             f"Fläche Arena {thousands(A['area'])} : Platz {thousands(L['lobby']['area'])} = {num(L['ratio'], 2)} ×", 13 * s,
             fill=(255, 214, 120, 255))
    # Laufwege vom Spawn (Luftlinie zum Prompt)
    sp = sc.marks["Spawn"]
    a0 = scr(sp[0], sp[2])
    ws = cfg["scale"]["walkSpeed"]
    for key, z in sc.zones.items():
        anc = z["anchor"]
        b0 = scr(anc[0], anc[2])
        dist = math.hypot(anc[0] - sp[0], anc[2] - sp[2])
        d.line([a0, b0], fill=(20, 22, 30, 200), width=max(3, int(4 * s)))
        d.line([a0, b0], fill=tuple(int(c) for c in z["color"]) + (255,), width=max(1, int(2 * s)))
        rr = 4 * s
        d.ellipse([b0[0] - rr, b0[1] - rr, b0[0] + rr, b0[1] + rr], fill=WHITE, outline=INK)
    # Kästen je Station
    place = {
        "Shop": (-215, -150, "right"), "Leaderboards": (-215, -100, "right"), "Park": (-215, -40, "right"),
        "Trade": (-215, 120, "right"), "AgePortal": (60, 70, "left"), "Lab": (215, -40, "left"),
        "Battle": (140, 118, "left"),
    }
    for key, (bx, bz, align) in place.items():
        z = sc.zones.get(key)
        if not z:
            continue
        anc = z["anchor"]
        dist = math.hypot(anc[0] - sp[0], anc[2] - sp[2])
        sub = f"Zone {key} · {num(dist, 0)} Studs · {num(dist / ws)} s"
        fr = z["frame"].p
        texts.callout(d, scr(fr[0], fr[2]), scr(bx, bz), z["displayName"], sub, z["color"], scale=s * 0.85, align=align,
                      bounds=(8 * s, 8 * s, W - 8 * s, H - 8 * s))
    lk = sc.marks["SpawnLook"]
    tip = scr(sp[0] + lk[0] * 26, sp[2] + lk[2] * 26)
    d.line([a0, tip], fill=INK, width=int(7 * s))
    d.line([a0, tip], fill=WHITE, width=int(3 * s))
    texts.callout(d, a0, scr(175, -135), "Spawn", f"({sp[0]:g}, {sp[2]:g}), Blick nach Süden", (240, 240, 245), scale=s * 0.85,
                  align="left")
    compass(d, W - 50 * s, 60 * s, s, north_angle=0)
    scale_bar(d, 24 * s, H - 24 * s, scale, s, step=50, count=2)
    m = layout.measures(cfg, L)
    lines = [
        (f"Masse in Studs (1 m = {num(m['studsPerMeter'])} Studs). Platz {m['plaza'][0]:g} × {m['plaza'][1]:g} mit abgeschrägten "
         f"Vorder-Ecken ({cfg['lobby']['plaza']['frontChamfer']:g}), Arena {m['arena'][0]:g} × {m['arena'][1]:g} (Achteck), "
         f"Flächen-Verhältnis Arena : Platz {num(m['ratio'], 2)} (nur Anzeige; die Regel \"mindestens 3\" fällt seit "
         f"09.12.2026 weg).", None),
        (f"Arena abgesenkt: Sand y = {m['arenaFloor']:g}, Mauer {m['wall']:g} hoch ({num(m['wallMeters'])} m, Riesen-Dino 25 m = "
         f"{num(25 * m['studsPerMeter'])}), Krone {m['glassTop']:g} über dem Lobby-Boden = Oberkante Glaswand.", cfg["stationColors"]["Battle"]),
        (f"Farbige Linien: Weg vom Spawn zum Prompt jeder Station (Luftlinie, {cfg['scale']['walkSpeed']:g} Studs/s). "
         "Eier-Tribüne: 4 gebogene Stufen (Trias unten bis Eiszeit oben) mit je 7 Eiern, Treppen in 2 Gängen "
         f"(je {cfg['lobby']['tribune']['rise']:g} Stufen à 1). Die VIP-Loge entfällt.", (240, 240, 245)),
        ("Zeitalter-Portal: 3 gebogene Rippen mit schwebender Kugel. Ziel = nächstes Zeitalter, gesperrt bis zur Freigabe "
         "durch die Spiellogik (rote Energie-Hülle, Schild \"Gesperrt\").", cfg["stationColors"]["AgePortal"]),
        ("Lexikon hat keine Station (HUD-Knopf). Berge ausgeblendet (sie stehen 450 bis 800 Studs vom Zentrum).", (200, 196, 190)),
    ]
    out = legend_below(img, lines, "Draufsicht · Legende", s, W)
    texts.title_bar(out, "Draufsicht Lobby + Arena (Trias)", f"Norden oben · Ursprung (0, 0, 0) = Mitte Lobby-Platz · {len(sc.parts)} Teile",
                    scale=s)
    return save(ctx, out, "02_draufsicht.png")


def info_panel(img, lines, s):
    """Werkzeug-Kasten oben rechts (nicht im Spiel): [(Text, Farbe)]."""
    if not lines:
        return
    fs = texts.font("GothamBold", int(15 * s))
    pad, row = 10 * s, 22 * s
    w = max(fs.getlength(text) for text, _ in lines) + 2 * pad + 18 * s
    h = 2 * pad + len(lines) * row
    layer = Image.new("RGBA", (int(w), int(h)), (20, 22, 30, 205))
    d = ImageDraw.Draw(layer)
    for i, (text, col) in enumerate(lines):
        y = pad + i * row
        d.rectangle([pad, y + 4 * s, pad + 10 * s, y + 14 * s], fill=tuple(int(c) for c in col[:3]) + (255,))
        d.text((pad + 18 * s, y), text, font=fs, fill=(255, 255, 255, 255))
    img.paste(layer, (int(img.width - w - 14 * s), int(14 * s)), layer)


def persp(ctx, sc, pos, target, fov, title, sub, fname, extra_parts=(), tags=(), fog=FOG_NEAR, h_ratio=0.5625, panel=None):
    W = ctx.w
    H = int(W * h_ratio)
    s = W / 1600.0
    cam = Camera(pos, target, fov=fov, width=W, height=H)
    img, r = render_parts(ctx, list(sc.parts) + list(extra_parts), cam, labels=sc.labels, fog=fog, ingame=True)
    tags_on(img, cam, tags, s)
    info_panel(img, panel, s)
    footer(img)
    texts.title_bar(img, title, sub, scale=s)
    return save(ctx, img, fname)


def view_spawn(ctx):
    """03: Blick vom Spawn auf Augenhöhe (Avatar 5 Studs): Portal, Glaswand, Arena."""
    sc = ctx.scene()
    sp = sc.marks["Spawn"]
    lk = sc.marks["SpawnLook"]
    eye = sp[1] + 0.3 + 4.5
    pos = (sp[0], eye, sp[2])
    target = (sp[0] + lk[0] * 60, eye + 9, sp[2] + lk[2] * 60)
    return persp(ctx, sc, pos, target, 70, "Blick vom Spawn (Augenhöhe)",
                 f"{sc.marks['SpawnName']} ({sp[0]:g}, {sp[2]:g}), Augen {num(eye)} über dem Boden, Blick nach Süden, FOV 70",
                 "03_spawn.png")


def view_baenke(ctx):
    """04: Von den Bänken durch die Glaswand in die Arena, mit Avatar, 5-m-Dino und 25-m-Dino."""
    sc = ctx.scene()
    b = sc.cfg["lobby"]["benches"]
    G = sc.layout["glass"]
    z = b["rows"][0]
    # Kamera wie im Spiel: knapp hinter und über dem Kopf einer Figur, die auf der hintersten Bank sitzt
    # (zwischen zwei Glas-Pfosten).
    x = -40
    eye = b["height"] + 6.5
    figs, tags = figure_set(sc, with_avatar_at=(-26, G["z"] - 3))
    A = sc.layout["arena"]
    return persp(ctx, sc, (x, eye, z - 2), (-8, A["floorY"] + 14, A["center"]["z"]), 70, "Von den Bänken in die Arena",
                 f"hinterste Bank (z {z:g}), Kamera {num(eye)} über dem Boden · Glaswand {G['top']:g} hoch · "
                 f"Vergleich: Avatar, Dino 5 m, Riesen-Dino 25 m",
                 "04_baenke_arena.png", extra_parts=figs, tags=tags)


def view_zurueck(ctx):
    """05: Aus der Arena (Sandboden, Süden) zurück zur Lobby: Glaswand oben, Mauern, Tribünen."""
    sc = ctx.scene()
    A = sc.layout["arena"]
    figs, tags = figure_set(sc)
    pos = (-30, A["floorY"] + 6, A["inner"]["zMax"] - 25)
    return persp(ctx, sc, pos, (0, 10, sc.layout["glass"]["z"]), 74, "Aus der Arena zurück zur Lobby",
                 f"Kamera auf dem Sand (y {A['floorY'] + 6:g}) vor der Südmauer · Mauer {sc.cfg['arena']['wallHeight']:g} hoch, "
                 f"Lobby {-A['floorY']:g} über dem Sand",
                 "05_arena_zurueck.png", extra_parts=figs, tags=tags, fog=(900.0, 4200.0, 0.3))


def view_portal(ctx):
    """10/11: Zeitalter-Portal nah, schräg vom Spawn aus: gesperrt (Standard) und offen (NextAgeOpen)."""
    sc = ctx.scene()
    st = next(d for d in sc.cfg["stations"] if d["id"] == "AgePortal")
    px, pz = st["pos"]
    sp = sc.marks["Spawn"]
    ring = sc.cfg["ring"]
    # Kamera zwischen Spawn und Portal, seitlich versetzt, leicht erhöht (Avatar auf der Spawn-Seite)
    pos = (px - 34, 14, pz - 62)
    target = (px + 2, ring["sphereY"] + 4, pz)
    W = ctx.w
    H = int(W * 0.5625)
    s = W / 1600.0
    cam = Camera(pos, target, fov=58, width=W, height=H)
    ax, az = px + 13, pz - 30
    figs = figure("avatar", ax, len(ring["base"]) * ring["baseStep"], az, sc.cfg["scale"]["avatarHeight"], face=180)
    paths = []
    for open_ in (False, True):
        parts = []
        for p in sc.parts:
            if open_ and p.extra.get("lock"):
                continue
            if open_ and p.extra.get("dimmed"):
                parts.append(p.__class__(**{**p.__dict__, "extra": {k: v for k, v in p.extra.items() if k != "dimmed"}}))
                continue
            parts.append(p)
        img, _ = render_parts(ctx, parts + figs, cam, labels=sc.labels, fog=FOG_NEAR, ingame=True)
        tags_on(img, cam, [((ax, len(ring["base"]) * ring["baseStep"] + sc.cfg["scale"]["avatarHeight"] + 2.5, az),
                            f"Avatar {num(sc.cfg['scale']['avatarHeight'])} Studs", FIG_COLORS["avatar"] + (255,))], s)
        footer(img, NOTE + (" Portal offen (Spieler-Attribut NextAgeOpen): Sperre ausgeblendet, Kugel voll." if open_ else
                            " Portal gesperrt (Standard): rote Energie-Hülle, Projektor-Strahlen, Schild, Kugel gedimmt."))
        state = "offen" if open_ else "gesperrt"
        texts.title_bar(img, f"Zeitalter-Portal ({state})",
                        f"3 Rippen, Spitze {ring['apex']:g} hoch, Kugel {ring['sphere']:g} (Mitte {ring['sphereY']:g}), Sockel "
                        f"{ring['base'][0]:g} · Blick schräg vom Spawn ({sp[0]:g}, {sp[2]:g})", scale=s)
        paths.append(save(ctx, img, f"{10 + int(open_)}_portal_{state}.png"))
    return paths


def view_eier(ctx):
    """12/13: Eier-Tribüne vom Platz (Trias offen, Rest gesperrt) und nah (Spezial-Ei offen, Nachbar-Ei gesperrt)."""
    sc = ctx.scene()
    cfg = sc.cfg
    T = sc.layout["tribune"]
    eg = cfg["eggs"]
    panel = []
    for k in range(len(T["tiers"]) - 1, -1, -1):
        tier = T["tiers"][k]
        age = cfg["ages"][k]
        panel.append((f"Stufe {k + 1} {age['name']}: Scheibe Ø {num(tier['disc'])} (Spezial {num(tier['disc'] * eg['specialScale'])}), "
                      f"Höhe {num(tier['top'])}", detail_lobby.age_color(sc, age["id"])))
    detail_lobby.set_egg_state(sc.parts, detail_lobby.DEMO_UNLOCKED)
    n_eggs = sum(len(row) for row in T["slots"])
    # Design B: Tribüne liegt weiter nördlich (Vorplatz), Kamera auf dem Platz näher heran
    persp(ctx, sc, (0, 58, -44), (0, 22, -200), 68, "Eier-Tribüne vom Platz",
          f"{len(T['tiers'])} Stufen, {n_eggs} Eier · Trias offen, Jura bis Eiszeit gesperrt (Locked) · Kauf-Punkt je Ei",
          "12_eier_tribuene.png", panel=panel)
    # Nah: Spezial-Ei der Trias offen, Nachbar-Eier rechts gesperrt (Beispiel-Zustand)
    near_open = {"Trias_1", "Trias_2", "Trias_3", "Trias_7"}
    detail_lobby.set_egg_state(sc.parts, near_open)
    s7, s4 = T["slots"][0][7], T["slots"][0][4]
    top = T["tiers"][0]["top"]
    target = ((s7["x"] + s4["x"]) / 2, top + 4.5, (s7["z"] + s4["z"]) / 2)
    # Design B: zwischen Trias_4 und dem Spezial-Ei steht eine Felsrippe mit Treppe, darum von oben über die Rippe
    persp(ctx, sc, (target[0] - 2, top + 24, target[2] + 36), target, 58, "Eier nah: Spezial-Ei und gesperrtes Ei",
          "Trias-Spezial-Ei offen (Goldrahmen, SPECIAL, Aura) · Trias_4 gesperrt (dunkel, Locked) · dahinter Jura gesperrt",
          "13_eier_nah.png")
    detail_lobby.set_egg_state(sc.parts, detail_lobby.DEMO_UNLOCKED)


def berge_view(age_index, fname, eggs_close=False, wide=False):
    """Design B: Tribüne mit dem Bergmassiv dahinter (vom Platz-Süden, erhöht). eggs_close = Blick vom Platz,
    wide = Weitblick aus Platzhöhe (ganze Tribüne, Seiten und Hauptgipfel)."""
    def fn(ctx):
        age = ctx.cfg["ages"][age_index]
        sc = ctx.scene(age["id"])
        detail_lobby.set_egg_state(sc.parts, detail_lobby.DEMO_UNLOCKED)
        T = sc.layout["tribune"]
        m = getattr(sc, "massif", None)
        top = max((p[2] for p in m.cfg["peaks"]), default=0) if m else 0
        if wide:
            pos, target, fov = (0, 44, -40), (0, 104, -420), 78
            title = f"Weitblick aus Platzhöhe ({age['name']})"
        elif eggs_close:
            pos, target, fov = (0, 58, -44), (0, 22, -200), 68
            title = f"Eier-Tribüne vom Platz ({age['name']})"
        else:
            pos, target, fov = (0, 118, 70), (0, 128, -400), 66
            title = f"Eier-Tribüne und Bergmassiv ({age['name']})"
        n_trees = len(getattr(m, "trees_built", []) or []) if m else 0
        sub = (f"Felswand und Massiv als Terrain (Höhenfeld, Gipfel bis {top:g}), {n_trees} Bäume auf Absätzen, "
               f"Fälle: {m.mats.get('fall', '-') if m else '-'} · Lobby {sc.count.get('Lobby', 0)} / Backdrop {sc.count.get('Backdrop', 0)} Teile")
        persp(ctx, sc, pos, target, fov, title, sub, fname, fog=(900.0, 4200.0, 0.3))
    fn.__doc__ = f"{fname[:2]}: Design B, Tribüne {'weit aus Platzhöhe' if wide else 'vom Platz' if eggs_close else 'mit Bergmassiv'} ({['Trias', 'Jura', 'Kreide', 'Eiszeit'][age_index]})"
    return fn


def age_view(index):
    def fn(ctx):
        age = ctx.cfg["ages"][index]
        return overview(ctx, age["id"], f"{6 + index:02d}_uebersicht_{age['id'].lower()}.png", title_prefix="Zeitalter")
    fn.__doc__ = f"{6 + index:02d}: Übersicht Zeitalter {index + 1} (gleicher Blick wie 01, eigenes Theme)"
    return fn


VIEWS = {
    "uebersicht": view_uebersicht,
    "draufsicht": view_draufsicht,
    "spawn": view_spawn,
    "baenke": view_baenke,
    "zurueck": view_zurueck,
    "portal": view_portal,
    "eier": view_eier,
    "berge": berge_view(0, "14_berge_trias.png"),
    "berge_eiszeit": berge_view(3, "15_berge_eiszeit.png"),
    "eier_eiszeit": berge_view(3, "16_eier_eiszeit.png", eggs_close=True),
    "berge_jura": berge_view(1, "17_berge_jura.png"),
    "berge_kreide": berge_view(2, "18_berge_kreide.png"),
    "weit": berge_view(0, "19_weit_platz.png", wide=True),
    "trias": age_view(0),
    "jura": age_view(1),
    "kreide": age_view(2),
    "eiszeit": age_view(3),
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
                print(f"{k:<11} {(fn.__doc__ or '').strip().splitlines()[0]}")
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
    sc = ctx.scene()
    issues = layout.check(ctx.cfg, sc.layout)
    print("Bauplan-Prüfung:", "ok" if not issues else issues)
    m = layout.measures(ctx.cfg, sc.layout)
    print(f"Platz {m['plaza']}, Arena {m['arena']}, Verhältnis {m['ratio']:.2f}, Mauer {m['wall']} ({m['wallMeters']:.1f} m)")
    sp = sc.marks["Spawn"]
    for key, z in sc.zones.items():
        anc = z["anchor"]
        dist = math.hypot(anc[0] - sp[0], anc[2] - sp[2])
        print(f"  Spawn -> {key:<12} {dist:6.1f} Studs  {dist / ctx.cfg['scale']['walkSpeed']:4.1f} s")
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
