"""render.py - kleiner Software-Renderer nur mit Pillow (kein numpy im venv).

Verfahren:
  - Jede sichtbare Fläche (Rückseiten weg) wird in Bildschirm-Koordinaten projiziert (perspektivisch oder
    orthografisch), am Nahbereich geschnitten und als Polygon-Maske gezeichnet.
  - Z-Buffer als 'F'-Bild: Tiefe je Pixel = Ebene a*x + b*y + c (1/z ist bei Perspektive linear im Bild),
    Vergleich und Schreiben mit ImageMath/paste nur im Umriss-Rechteck der Fläche (schnell, in C).
  - Flächen-ID-Puffer ('I') für Schild-Texturen (SurfaceGui) und Schatten-Empfänger.
  - Licht: Sonne + Himmel (flach je Fläche), einfache Bodenschatten (Projektion der schattenwerfenden Teile
    auf Y=0), Neon leuchtet (Glow/Bloom), Transparenz (Glas, Neon-Flächen) in zweitem Durchgang.
  - 2x Überabtastung gegen Treppenkanten.

Stufe B (LAND): Licht und Stimmung je Zeitalter. Ein unsichtbares Teil mit extra["look"] (detail_land.build, Werte
aus Config/MapLook/Land.luau atmosphere) stellt Sonne (aus ClockTime), Himmel, Dunst, Wolken, Glanz und
Farbkorrektur ein; ohne dieses Teil gelten die alten Werte. Terrain kommt als Teil mit shape "Mesh" und
extra["faces"] = [(Normale, [Welt-Punkte], Farbe, Material)]. Kugeln ("Ball") werden je nach Bildgrösse gröber.
Alles Annäherung: Roblox rechnet Himmel, Dunst und Terrain-Texturen anders.
"""
from __future__ import annotations

import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageMath

import geom
from geom import CF, part_corners, part_faces, v_dot, v_sub, v_unit

NEAR = 0.3
SKY_TOP = (110, 160, 222)
SKY_HORIZON = (206, 210, 212)
HAZE = (200, 196, 190)
SUN = v_unit((-0.48, 0.80, 0.36))  # Nachmittag (ClockTime 14.5), Sonne im Südwesten; Annäherung
AMB_TINT = (0.95, 0.98, 1.04)
SUN_TINT = (1.0, 0.965, 0.9)

DEFAULT_LOOK = {
    "sky_top": SKY_TOP, "sky_horizon": SKY_HORIZON, "haze": HAZE, "sun": SUN, "sun_tint": SUN_TINT, "amb_tint": AMB_TINT,
    "amb": 0.62, "diff": 0.45, "fog": 1.0, "clouds": None, "sat": 0.12, "contrast": 0.06, "bright": 0.0,
    "tint": (1.0, 1.0, 1.0), "glare": 0.0, "sun_color": (255, 246, 228),
}


def sun_direction(clock: float, latitude: float = 41.7, declination: float = 23.44):
    """Sonnenrichtung wie Lighting:GetSunDirection (Annäherung): +X Osten, -Z Norden, Sommer-Deklination."""
    h = math.radians((clock - 12.0) * 15.0)
    d = math.radians(declination)
    p = math.radians(latitude)
    east = -math.cos(d) * math.sin(h)
    north = math.sin(d) * math.cos(p) - math.cos(d) * math.sin(p) * math.cos(h)
    up = math.sin(p) * math.sin(d) + math.cos(p) * math.cos(d) * math.cos(h)
    return v_unit((east, max(0.05, up), -north))


def _mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def look_from(raw: dict) -> dict:
    """Land.atmosphere.ages[Zeitalter] -> Werte für den Renderer."""
    lk = dict(DEFAULT_LOOK)
    li = raw.get("lighting") or {}
    at = raw.get("atmosphere") or {}
    lk["sun"] = sun_direction(li.get("clockTime", 14.5), li.get("latitude", 41.7))
    top = li.get("colorShiftTop") or (255, 246, 228)
    st = tuple(0.55 + 0.45 * c / 255.0 for c in top)
    m = max(st)
    lk["sun_tint"] = tuple(c / m for c in st)
    lk["sun_color"] = tuple(min(255, 150 + c * 0.45) for c in top)
    oa = li.get("outdoorAmbient") or (150, 156, 168)
    mean = sum(oa) / 3.0 or 1.0
    lk["amb_tint"] = tuple(0.45 + 0.55 * c / mean for c in oa)
    lk["amb"] = 0.62 * (mean / 150.0) ** 0.35
    expo = 2.0 ** li.get("exposure", 0.0)
    lk["diff"] = 0.45 * (li.get("brightness", 3.0) / 3.0) ** 0.6 * expo
    lk["amb"] *= expo ** 0.5
    ac = at.get("color") or HAZE
    dc = at.get("decay") or (110, 160, 222)
    lk["haze"] = _mix(ac, (230, 232, 236), 0.12)
    lk["sky_horizon"] = _mix(ac, (240, 244, 248), 0.3)
    lk["sky_top"] = _mix((78, 140, 224), dc, 0.24)
    lk["fog"] = max(0.4, at.get("density", 0.3) / 0.3) * (0.85 + 0.08 * at.get("haze", 1.0))
    cl = raw.get("clouds")
    if cl:
        lk["clouds"] = {"cover": cl.get("cover", 0.5), "density": cl.get("density", 0.5), "color": cl.get("color", (255, 255, 255))}
    cc = raw.get("color") or {}
    lk["sat"] = 0.04 + cc.get("saturation", 0.08)
    lk["contrast"] = cc.get("contrast", 0.06) * 0.8
    lk["bright"] = cc.get("brightness", 0.0)
    tint = cc.get("tint") or (255, 255, 255)
    lk["tint"] = tuple(c / 255.0 for c in tint)
    sr = raw.get("sunRays") or {}
    lk["glare"] = at.get("glare", 0.0) * 0.5 + sr.get("intensity", 0.0) * 3.0
    # Wetter (Land.atmosphere.ages[...].weather): im Spiel Partikel um die Kamera, hier Flocken im Bild
    lk["weather"] = list(raw.get("weather") or [])
    return lk


class Camera:
    def __init__(self, pos, target, fov=50.0, width=1600, height=1000, ortho=None, up=(0.0, 1.0, 0.0)):
        """ortho = Pixel pro Stud (orthografisch) oder None (perspektivisch, fov = vertikal in Grad)."""
        self.pos = tuple(float(x) for x in pos)
        self.target = tuple(float(x) for x in target)
        self.cf = CF.look_at(self.pos, self.target, up)
        self.right = self.cf.right
        self.upv = self.cf.up
        self.fwd = self.cf.look
        self.fov = fov
        self.ortho = ortho
        self.set_size(width, height)

    def set_size(self, width, height):
        self.w, self.h = width, height
        self.cx, self.cy = width / 2.0, height / 2.0
        self.f = (height / 2.0) / math.tan(math.radians(self.fov) / 2.0)

    def scaled(self, k):
        c = Camera(self.pos, self.target, self.fov, int(self.w * k), int(self.h * k),
                   None if self.ortho is None else self.ortho * k, self.upv)
        c.cf = self.cf
        c.right, c.upv, c.fwd = self.right, self.upv, self.fwd
        return c

    def view(self, p):
        d = (p[0] - self.pos[0], p[1] - self.pos[1], p[2] - self.pos[2])
        return (v_dot(d, self.right), v_dot(d, self.upv), v_dot(d, self.fwd))

    def proj_view(self, v):
        """Ansichts-Koordinaten -> (x, y, key). key: grösser = näher."""
        if self.ortho is not None:
            return (self.cx + v[0] * self.ortho, self.cy - v[1] * self.ortho, -v[2])
        d = v[2]
        return (self.cx + self.f * v[0] / d, self.cy - self.f * v[1] / d, 1.0 / d)

    def project(self, p):
        v = self.view(p)
        if self.ortho is None and v[2] < NEAR:
            return None
        return self.proj_view(v)

    def px_per_stud(self, p):
        if self.ortho is not None:
            return self.ortho
        v = self.view(p)
        return self.f / max(v[2], NEAR)


def _clip_near(vs, near):
    out = []
    n = len(vs)
    for i in range(n):
        a, b = vs[i], vs[(i + 1) % n]
        ina, inb = a[2] >= near, b[2] >= near
        if ina:
            out.append(a)
        if ina != inb:
            t = (near - a[2]) / (b[2] - a[2])
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, near))
    return out


def _plane(pts):
    """key = A*x + B*y + C aus den Bildpunkten (grösstes Dreieck für Stabilität)."""
    n = len(pts)
    best = None
    best_area = 0.0
    p0 = pts[0]
    for i in range(1, n - 1):
        for j in range(i + 1, n):
            a, b = pts[i], pts[j]
            area = abs((a[0] - p0[0]) * (b[1] - p0[1]) - (b[0] - p0[0]) * (a[1] - p0[1]))
            if area > best_area:
                best_area, best = area, (p0, a, b)
    if best is None or best_area < 1e-6:
        return None
    (x0, y0, k0), (x1, y1, k1), (x2, y2, k2) = best
    det = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if abs(det) < 1e-9:
        return None
    A = ((k1 - k0) * (y2 - y0) - (k2 - k0) * (y1 - y0)) / det
    B = ((x1 - x0) * (k2 - k0) - (x2 - x0) * (k1 - k0)) / det
    C = k0 - A * x0 - B * y0
    return A, B, C


def _clip_rect(pts, x0, y0, x1, y1):
    def clip(poly, inside, inter):
        out = []
        n = len(poly)
        for i in range(n):
            a, b = poly[i], poly[(i + 1) % n]
            ia, ib = inside(a), inside(b)
            if ia:
                out.append(a)
            if ia != ib:
                out.append(inter(a, b))
        return out

    def ix(xv):
        return lambda a, b: (xv, a[1] + (b[1] - a[1]) * (xv - a[0]) / (b[0] - a[0]))

    def iy(yv):
        return lambda a, b: (a[0] + (b[0] - a[0]) * (yv - a[1]) / (b[1] - a[1]), yv)

    poly = [(p[0], p[1]) for p in pts]
    for inside, inter in ((lambda p: p[0] >= x0, ix(x0)), (lambda p: p[0] <= x1, ix(x1)),
                          (lambda p: p[1] >= y0, iy(y0)), (lambda p: p[1] <= y1, iy(y1))):
        if not poly:
            return poly
        poly = clip(poly, inside, inter)
    return poly


def shade_color(base, normal, material, reflectance, look=None):
    if material == "Neon":
        c = tuple(min(255.0, x * 1.08 + 22) for x in base)
        return c
    lk = look or DEFAULT_LOOK
    n = normal
    ndl = max(0.0, v_dot(n, lk["sun"]))
    amb = lk["amb"] + 0.10 * n[1]
    diff = lk["diff"] * ndl
    out = []
    at, sut = lk["amb_tint"], lk["sun_tint"]
    for i in range(3):
        k = amb * at[i] + diff * sut[i]
        out.append(base[i] * k)
    if material in ("Metal", "DiamondPlate", "Foil") or reflectance > 0:
        r = max(reflectance, 0.2 if material == "Metal" else 0.0)
        hl = 60 * (ndl ** 3) * r * 3
        sky = (190, 205, 230)
        out = [out[i] * (1 - r * 0.35) + sky[i] * r * 0.35 + hl for i in range(3)]
    if material == "Ice":
        out = [x * 0.85 + 255 * 0.15 for x in out]
    return tuple(max(0.0, min(255.0, x)) for x in out)


class Face:
    __slots__ = ("pts", "plane", "bbox", "color", "alpha", "neon", "recv", "pid", "fname", "depth", "part")


class Renderer:
    def __init__(self, cam: Camera, ss=2, sky=True, fog=(160.0, 1100.0, 0.42), shadows=True, bloom=True):
        self.cam0 = cam
        self.ss = ss
        self.cam = cam.scaled(ss) if ss != 1 else cam
        self.W, self.H = self.cam.w, self.cam.h
        self.fog = fog
        self.shadows = shadows
        self.bloom = bloom
        self.sky = sky
        self.look = dict(DEFAULT_LOOK)
        W, H = self.W, self.H
        self.color = Image.new("RGB", (W, H), SKY_HORIZON)
        if sky:
            self._paint_sky()
        self.z = Image.new("F", (W, H), -1e30)
        self.ids = Image.new("I", (W, H), 0)
        self.neon = Image.new("L", (W, H), 0)
        self.recv = Image.new("L", (W, H), 0)
        xs = Image.new("F", (W, 1))
        xs.putdata([float(i) + 0.5 for i in range(W)])
        self.X = xs.resize((W, H), Image.NEAREST)
        ys = Image.new("F", (1, H))
        ys.putdata([float(i) + 0.5 for i in range(H)])
        self.Y = ys.resize((W, H), Image.NEAREST)
        self.faces: list[Face] = []
        self.trans: list[Face] = []
        self.parts = []
        self.signs = []  # (Face-ID, Part, Face)
        self.stats = {"faces": 0, "drawn": 0}

    # ------------------------------------------------------------------ Himmel
    def set_look(self, raw):
        """Licht und Stimmung aus Land.atmosphere (vor dem Zeichnen, Himmel wird neu gemalt)."""
        self.look = look_from(raw)
        if self.sky:
            self._paint_sky()

    def _paint_sky(self):
        cam = self.cam
        lk = self.look
        SKY_TOP, SKY_HORIZON = lk["sky_top"], lk["sky_horizon"]  # noqa: N806 - gleiche Namen wie oben
        self.color = Image.new("RGB", (self.W, self.H), tuple(int(c) for c in SKY_HORIZON))
        draw = ImageDraw.Draw(self.color)
        for y in range(self.H):
            if cam.ortho is not None:
                t = 0.6
            else:
                vy = -(y + 0.5 - cam.cy) / cam.f
                d = (cam.fwd[0] + cam.upv[0] * vy, cam.fwd[1] + cam.upv[1] * vy, cam.fwd[2] + cam.upv[2] * vy)
                ln = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2)
                el = math.asin(max(-1.0, min(1.0, d[1] / ln)))
                t = max(0.0, min(1.0, el / math.radians(40)))
                t = t ** 0.7
            if cam.ortho is None and t <= 0:
                vy = -(y + 0.5 - cam.cy) / cam.f
                d1 = cam.fwd[1] + cam.upv[1] * vy
                below = max(0.0, min(1.0, -d1 * 3))
                c = tuple(int(SKY_HORIZON[i] * (1 - below * 0.25) + 150 * below * 0.25) for i in range(3))
            else:
                c = tuple(int(SKY_HORIZON[i] + (SKY_TOP[i] - SKY_HORIZON[i]) * t) for i in range(3))
            draw.line([(0, y), (self.W, y)], fill=c)
        if cam.ortho is None and lk is not DEFAULT_LOOK and lk.get("clouds"):
            self._paint_clouds(lk["clouds"])
        if cam.ortho is None and lk.get("glare", 0) > 0:
            self._paint_sun()

    def _paint_clouds(self, cl):
        """Wolken als weiche Ellipsen-Gruppen in 1100..1600 Studs Höhe (Annäherung an Clouds.Cover/Density)."""
        cam = self.cam
        rng = random.Random(4242)
        layer = Image.new("L", (self.W, self.H), 0)
        d = ImageDraw.Draw(layer)
        cover = max(0.0, min(1.0, cl["cover"]))
        span = 9000
        cx, cz = cam.pos[0], cam.pos[2]
        n = int(30 + 160 * cover)
        for _ in range(n):
            x = cx + rng.uniform(-span, span)
            z = cz + rng.uniform(-span, span)
            y = rng.uniform(1100, 1600)
            r = rng.uniform(220, 520) * (0.7 + 0.6 * cover)
            for _k in range(4):
                px = x + rng.uniform(-r, r) * 0.9
                pz = z + rng.uniform(-r, r) * 0.5
                pr = r * rng.uniform(0.45, 0.8)
                p = cam.project((px, y, pz))
                if p is None:
                    continue
                v = cam.view((px, y, pz))
                rad = pr * cam.f / max(v[2], 1.0)
                if rad < 1 or not (-rad < p[0] < self.W + rad and -rad < p[1] < self.H + rad):
                    continue
                a = int(150 + 90 * cl["density"])
                d.ellipse([p[0] - rad, p[1] - rad * 0.42, p[0] + rad, p[1] + rad * 0.42], fill=a)
        layer = layer.filter(ImageFilter.GaussianBlur(max(2, self.W // 260)))
        col = tuple(int(c) for c in cl["color"])
        self.color = Image.composite(Image.new("RGB", self.color.size, col), self.color, layer)

    def _paint_sun(self):
        """Sonnenschein am Himmel (Atmosphere.Glare + SunRays), nur wenn die Sonne im Bild ist."""
        cam = self.cam
        s = self.look["sun"]
        p = cam.project((cam.pos[0] + s[0] * 1e5, cam.pos[1] + s[1] * 1e5, cam.pos[2] + s[2] * 1e5))
        if p is None:
            return
        g = min(1.0, self.look["glare"])
        rad = self.H * 0.35
        if not (-rad < p[0] < self.W + rad and -rad < p[1] < self.H + rad):
            return
        layer = Image.new("L", (self.W, self.H), 0)
        d = ImageDraw.Draw(layer)
        for i in range(12, 0, -1):
            rr = rad * i / 12
            d.ellipse([p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr], fill=int(255 * g * (1 - i / 12) ** 1.6))
        rr = self.H * 0.012
        d.ellipse([p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr], fill=255)
        layer = layer.filter(ImageFilter.GaussianBlur(max(2, self.W // 300)))
        col = tuple(int(c) for c in self.look["sun_color"])
        self.color = Image.composite(Image.new("RGB", self.color.size, col), self.color, layer)

    # ------------------------------------------------------------------ Geometrie
    def project_poly(self, world_pts):
        cam = self.cam
        vs = [cam.view(p) for p in world_pts]
        if cam.ortho is None:
            if all(v[2] < NEAR for v in vs):
                return None
            if any(v[2] < NEAR for v in vs):
                vs = _clip_near(vs, NEAR)
                if len(vs) < 3:
                    return None
        return [cam.proj_view(v) for v in vs], vs

    def _faces(self, part):
        """Flächen eines Teils: (Name, Normale, Punkte, Farbe, Material). Mesh (Terrain) und Kugeln mit Detail-Stufe."""
        if part.shape == "Mesh":
            return [("Mesh", f[0], f[1], f[2], f[3] if len(f) > 3 else part.material) for f in part.extra.get("faces", ())]
        if part.shape == "Ball" and hasattr(geom, "_ball_faces"):
            px = self.cam.px_per_stud(part.cf.p) * max(part.size)
            segs, rings = (6, 4) if px < 28 else ((8, 5) if px < 90 else (12, 7))
            cf = part.cf
            return [(nm, cf.vector(n), [cf.point(p) for p in pts], part.color, part.material)
                    for nm, n, pts in geom._ball_faces(*part.size, segs=segs, rings=rings)]
        return [(nm, n, pts, part.color, part.material) for nm, n, pts in part_faces(part)]

    def add_part(self, part, cull_roof=False, hide_groups=None):
        if part.extra.get("look") is not None:
            self.set_look(part.extra["look"])
            return
        if part.transparency >= 0.999 or part.extra.get("hidden"):
            return
        if cull_roof and part.extra.get("roof"):
            return
        cam = self.cam
        self.parts.append(part)
        pid = len(self.parts)
        for fname, n, pts, fcolor, fmat in self._faces(part):
            self.stats["faces"] += 1
            if cam.ortho is not None:
                if v_dot(n, cam.fwd) >= -1e-6:
                    continue
            else:
                if v_dot(n, v_sub(pts[0], cam.pos)) >= -1e-6:
                    continue
            pr = self.project_poly(pts)
            if pr is None:
                continue
            spts, vs = pr
            xs = [p[0] for p in spts]
            ys = [p[1] for p in spts]
            x0, x1 = max(0, int(math.floor(min(xs)))), min(self.W, int(math.ceil(max(xs))) + 1)
            y0, y1 = max(0, int(math.floor(min(ys)))), min(self.H, int(math.ceil(max(ys))) + 1)
            if x1 <= x0 or y1 <= y0:
                continue
            pl = _plane(spts)
            if pl is None:
                continue
            f = Face()
            if min(xs) < -50 or max(xs) > self.W + 50 or min(ys) < -50 or max(ys) > self.H + 50:
                f.pts = _clip_rect(spts, -50, -50, self.W + 50, self.H + 50)
                if len(f.pts) < 3:
                    continue
            else:
                f.pts = [(p[0], p[1]) for p in spts]
            f.plane = pl
            f.bbox = (x0, y0, x1, y1)
            f.color = shade_color(fcolor, n, fmat, part.reflectance, self.look)
            if part.extra.get("dimmed") and part.material == "Neon":
                f.color = tuple(x * 0.55 for x in f.color)
            f.alpha = 1.0 - part.transparency
            f.neon = 0
            if part.material == "Neon" and not part.extra.get("dimmed"):
                f.neon = 255
            f.recv = 255 if (n[1] > 0.9 and sum(p[1] for p in pts) / len(pts) <= 1.3 and part.size[0] * part.size[2] > 4) else 0
            f.pid = pid
            f.fname = fname
            f.part = part
            f.depth = sum(v[2] for v in vs) / len(vs)
            if part.transparency > 0.02:
                self.trans.append(f)
            else:
                self.faces.append(f)

    def _mask(self, f):
        x0, y0, x1, y1 = f.bbox
        m = Image.new("L", (x1 - x0, y1 - y0), 0)
        ImageDraw.Draw(m).polygon([(p[0] - x0, p[1] - y0) for p in f.pts], fill=255)
        return m

    def _depth_img(self, f):
        x0, y0, x1, y1 = f.bbox
        A, B, C = f.plane
        xc = self.X.crop(f.bbox)
        yc = self.Y.crop(f.bbox)
        return ImageMath.lambda_eval(lambda a: a["x"] * A + a["y"] * B + C, x=xc, y=yc)

    def draw(self):
        fid = 0
        for f in self.faces:
            fid += 1
            poly = self._mask(f)
            d = self._depth_img(f)
            zc = self.z.crop(f.bbox)
            m = ImageMath.lambda_eval(lambda a: a["convert"](a["min"](a["p"], (a["d"] > a["z"]) * 255), "L"), p=poly, d=d, z=zc)
            if m.getbbox() is None:
                continue
            self.stats["drawn"] += 1
            box = f.bbox[:2]
            self.z.paste(d, box, m)
            self.color.paste(tuple(int(c) for c in f.color), f.bbox, m)
            self.ids.paste(fid, f.bbox, m)
            self.neon.paste(f.neon, f.bbox, m)
            self.recv.paste(f.recv, f.bbox, m)
            if f.part.sign is not None and f.fname in f.part.sign.get("faces", ("Front",)):
                self.signs.append((fid, f))
        self.face_count = fid

    def draw_transparent(self):
        self.trans.sort(key=lambda f: -f.depth)
        for f in self.trans:
            poly = self._mask(f)
            d = self._depth_img(f)
            zc = self.z.crop(f.bbox)
            alpha = f.alpha
            m = ImageMath.lambda_eval(lambda a: a["convert"](a["min"](a["p"], (a["d"] > a["z"]) * 255), "L"), p=poly, d=d, z=zc)
            if m.getbbox() is None:
                continue
            ma = m.point(lambda v: int(v * alpha))
            self.color.paste(tuple(int(c) for c in f.color), f.bbox, ma)
            if f.neon:
                self.neon.paste(255, f.bbox, ma)

    # ------------------------------------------------------------------ Schatten
    def draw_shadows(self, parts, strength=0.36):
        if not self.shadows:
            return
        mask = Image.new("L", (self.W, self.H), 0)
        draw = ImageDraw.Draw(mask)
        sx, sy, sz = self.look["sun"]
        for p in parts:
            if not p.shadow or p.transparency > 0.5 or p.extra.get("hidden") or p.shape == "Mesh":
                continue
            if p.size[0] * p.size[1] * p.size[2] < 0.5:
                continue
            if p.shape == "Ball":
                rx, ry, rz = p.size[0] / 2, p.size[1] / 2, p.size[2] / 2
                corners = [p.cf.point((math.cos(a) * rx, 0.0, math.sin(a) * rz)) for a in [i * math.pi / 5 for i in range(10)]]
                corners += [p.cf.point((0.0, ry, 0.0)), p.cf.point((0.0, -ry, 0.0))]
            else:
                corners = part_corners(p)
            if max(c[1] for c in corners) < 2.0:
                continue  # flache Teile (Böden, Spawn) würden sich sonst selbst beschatten
            pts = []
            for c in corners:
                if c[1] < 0:
                    c = (c[0], 0.0, c[2])
                t = c[1] / sy
                pts.append((c[0] - sx * t, c[2] - sz * t))
            hull = _hull(pts)
            if len(hull) < 3:
                continue
            pr = self.project_poly([(x, 0.02, z) for x, z in hull])
            if pr is None:
                continue
            spts = _clip_rect(pr[0], -50, -50, self.W + 50, self.H + 50)
            if len(spts) >= 3:
                draw.polygon(spts, fill=255)
        m = ImageChops.multiply(mask, self.recv)
        m = m.filter(ImageFilter.GaussianBlur(max(1, self.ss)))
        dark = self.color.point(lambda v: int(v * (1 - strength)))
        self.color = Image.composite(dark, self.color, m)

    # ------------------------------------------------------------------ Nachbearbeitung
    def finish(self, glow=0.75):
        lk = self.look
        if self.fog and self.cam.ortho is None:
            d0, d1, fmax = self.fog
            fs = lk.get("fog", 1.0)
            if fs != 1.0:
                d1 = d0 + (d1 - d0) / fs
                fmax = min(0.8, fmax * fs ** 0.5)
            k = 255.0 * fmax / (d1 - d0)
            fogm = ImageMath.lambda_eval(
                lambda a: a["convert"](a["min"](a["max"]((1.0 / a["z"] - d0) * k, 0.0), 255.0 * fmax), "L"), z=self.z)
            # Himmel (kein Treffer) hat z = -1e30 -> 1/z ~ 0 -> kein Dunst
            haze = tuple(int(c) for c in lk.get("haze", HAZE))
            self.color = Image.composite(Image.new("RGB", self.color.size, haze), self.color, fogm)
        if lk.get("weather") and self.cam.ortho is None:
            self._paint_weather(lk["weather"])
        if self.bloom and self.neon.getbbox() is not None:
            src = Image.composite(self.color, Image.new("RGB", self.color.size, (0, 0, 0)), self.neon)
            small = src.resize((max(1, self.W // 4), max(1, self.H // 4)), Image.BILINEAR)
            blur = small.filter(ImageFilter.GaussianBlur(max(2, self.W // 400)))
            blur = blur.resize(self.color.size, Image.BILINEAR)
            blur = ImageEnhance.Brightness(blur).enhance(glow)
            self.color = ImageChops.screen(self.color, blur)
        img = ImageEnhance.Color(self.color).enhance(1.0 + lk.get("sat", 0.12))
        img = ImageEnhance.Contrast(img).enhance(1.0 + lk.get("contrast", 0.06))
        if lk.get("bright", 0.0):
            img = ImageEnhance.Brightness(img).enhance(1.0 + lk["bright"])
        tint = lk.get("tint", (1.0, 1.0, 1.0))
        if any(abs(t - 1.0) > 1e-3 for t in tint):
            bands = img.split()
            img = Image.merge("RGB", [bands[i].point(lambda v, k=tint[i]: min(255, int(v * k))) for i in range(3)])
        if self.ss != 1:
            img = img.resize((self.cam0.w, self.cam0.h), Image.LANCZOS)
        return img

    def _paint_weather(self, emitters):
        """Wetter-Teilchen (Staub, Pollen, Asche, Glut, Schnee) als Flocken über dem Bild. Annäherung an die
        ParticleEmitter des AgeAtmosphereController: Zahl ~ rate, Grösse ~ size, Farbe, Deckkraft 1 - transparency.
        Leuchtende Teilchen (lightEmission > 0.5) zählen zum Glühen (bloom)."""
        rng = random.Random(7741)
        k = self.W / 1600.0
        for em in emitters:
            col = tuple(int(c) for c in em.get("color", (255, 255, 255)))
            n = int(em.get("rate", 10) * 8 * k * k * (self.W * self.H) / (self.W * self.W))
            s0, s1 = em.get("size", (0.5, 1.0))
            alpha = max(0.0, min(1.0, 1.0 - em.get("transparency", 0.0))) * 0.7
            glow = em.get("lightEmission", 0.0) > 0.5
            layer = Image.new("L", (self.W, self.H), 0)
            d = ImageDraw.Draw(layer)
            nd = ImageDraw.Draw(self.neon) if glow else None
            wind = em.get("wind", (0, -1, 0))
            for _ in range(n):
                x = rng.uniform(0, self.W)
                y = rng.uniform(0, self.H)
                r = rng.uniform(s0, s1) * 2.6 * k * rng.uniform(0.6, 1.4)
                # leicht in Windrichtung gezogen (Bewegungs-Unschärfe)
                dx = max(-3.0, min(3.0, wind[0] * 0.35)) * r * 0.5
                d.ellipse([x - r - abs(dx), y - r, x + r + abs(dx), y + r], fill=int(255 * alpha * rng.uniform(0.55, 1.0)))
                if nd is not None:
                    nd.ellipse([x - r, y - r, x + r, y + r], fill=255)
            layer = layer.filter(ImageFilter.GaussianBlur(max(0.6, 0.7 * k)))
            self.color = Image.composite(Image.new("RGB", self.color.size, col), self.color, layer)

    def small_depth(self):
        if self.ss == 1:
            return self.z
        return self.z.resize((self.cam0.w, self.cam0.h), Image.NEAREST)


def _hull(points):
    pts = sorted(set((round(p[0], 4), round(p[1], 4)) for p in points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower = []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    upper = []
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def perspective_coeffs(src_quad, dst_quad):
    """Koeffizienten für Image.transform(PERSPECTIVE): bildet Ausgabe-Punkte (src_quad) auf Textur (dst_quad) ab."""
    rows = []
    rhs = []
    for (x, y), (u, v) in zip(src_quad, dst_quad):
        rows.append([x, y, 1, 0, 0, 0, -x * u, -y * u])
        rhs.append(u)
        rows.append([0, 0, 0, x, y, 1, -x * v, -y * v])
        rhs.append(v)
    n = 8
    M = [rows[i] + [rhs[i]] for i in range(n)]
    for col in range(n):
        piv = max(range(col, n), key=lambda r: abs(M[r][col]))
        if abs(M[piv][col]) < 1e-12:
            return None
        M[col], M[piv] = M[piv], M[col]
        pv = M[col][col]
        M[col] = [v / pv for v in M[col]]
        for r in range(n):
            if r != col and M[r][col] != 0:
                fac = M[r][col]
                M[r] = [a - fac * b for a, b in zip(M[r], M[col])]
    return [M[i][n] for i in range(n)]
