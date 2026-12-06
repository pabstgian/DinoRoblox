"""Wirbelsäule: Schwanzspitze -> Rumpf -> Hals, als gekippte Quader-Segmente (wie beim Rex).

Jedes Segment bekommt (wie beim Rex):
  Kern (g), Rückenstreifen (gd), 2 Seitenstreifen (gd) + 2 Rückenschuppen (gdd),
  Bauchstreifen (b) mit Schuppenlinien (bd), Muskelflächen (gl) am Rumpf.

Gelenke, die spine() anlegt:
  Body (Eltern: Root, Drehpunkt Hüfte)
  Tail1..TailN (Tail1 am Rumpf, TailN an der Spitze; Eltern-Kette Body->Tail1->Tail2...)
  Neck, Neck2, Neck3 ... (Neck am Rumpf; Kopf hängt am letzten Halsgelenk)
"""
import math
from .core import Frame, pitch, mvec, vadd, vlerp, LOD_CORE, LOD_DETAIL

KINDS = ("tail", "body", "neck")


class Segment:
    def __init__(self, idx, kind, k, n_kind, p0, p1, w, h, overlap):
        self.idx, self.kind, self.k, self.n_kind = idx, kind, k, n_kind
        self.p0 = (p0[0], 0.0, p0[1])
        self.p1 = (p1[0], 0.0, p1[1])
        self.w, self.h = w, h
        self.len = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
        self.L = self.len + overlap
        self.a = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
        self.c = vlerp(self.p0, self.p1, 0.5)
        self.frame = Frame(self.c, pitch(self.a))
        self.joint = "Body"


class Spine:
    """Ergebnis von spine(). Abfragen für Merkmale/Beine:

    sp.of("tail")             Segmente einer Art, von hinten nach vorne (Schwanz: Spitze zuerst)
    sp.at("body", u)          Punkt auf der Mittellinie, u=0 hinten .. 1 vorne -> dict(pos,a,w,h,joint,frame)
    sp.at_x(x)                dasselbe an einer X-Position
    sp.top("tail", u, dz)     Punkt auf dem Rücken (Oberfläche + dz)
    sp.bottom("body", u, dz)  Punkt am Bauch
    """

    def __init__(self, segs):
        self.segs = segs

    def of(self, kind):
        return [s for s in self.segs if s.kind == kind]

    def _interp(self, segs, u):
        if not segs:
            raise ValueError("Keine Segmente dieser Art")
        total = sum(s.len for s in segs)
        target = max(0.0, min(1.0, u)) * total
        acc = 0.0
        for s in segs:
            if acc + s.len >= target - 1e-9 or s is segs[-1]:
                t = 0.0 if s.len == 0 else min(1.0, max(0.0, (target - acc) / s.len))
                pos = vlerp(s.p0, s.p1, t)
                return dict(pos=pos, a=s.a, w=s.w, h=s.h, joint=s.joint, seg=s, frame=Frame(pos, pitch(s.a)))
            acc += s.len

    def at(self, kind, u):
        if kind == "all":
            return self._interp(self.segs, u)
        return self._interp(self.of(kind), u)

    def at_x(self, x):
        for s in self.segs:
            lo, hi = min(s.p0[0], s.p1[0]), max(s.p0[0], s.p1[0])
            if lo - 1e-9 <= x <= hi + 1e-9 and hi > lo:
                t = (x - s.p0[0]) / (s.p1[0] - s.p0[0])
                pos = vlerp(s.p0, s.p1, t)
                return dict(pos=pos, a=s.a, w=s.w, h=s.h, joint=s.joint, seg=s, frame=Frame(pos, pitch(s.a)))
        s = self.segs[0] if x < self.segs[0].p0[0] else self.segs[-1]
        pos = s.p0 if s is self.segs[0] else s.p1
        return dict(pos=pos, a=s.a, w=s.w, h=s.h, joint=s.joint, seg=s, frame=Frame(pos, pitch(s.a)))

    def top(self, kind, u, dz=0.0):
        q = self.at(kind, u)
        return vadd(q["pos"], mvec(pitch(q["a"]), (0, 0, q["h"] / 2 + dz)))

    def bottom(self, kind, u, dz=0.0):
        q = self.at(kind, u)
        return vadd(q["pos"], mvec(pitch(q["a"]), (0, 0, -q["h"] / 2 - dz)))

    @property
    def tail_joints(self):
        return sorted({s.joint for s in self.of("tail")}, key=lambda n: int(n[4:]))

    @property
    def last_tail_joint(self):
        t = self.tail_joints
        return t[-1] if t else "Body"

    @property
    def neck_joints(self):
        seen = []
        for s in self.of("neck"):
            if s.joint not in seen:
                seen.append(s.joint)
        return seen

    @property
    def last_neck_joint(self):
        n = self.neck_joints
        return n[-1] if n else "Body"


def spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.25, body_len=2.25, neck_len=0.63,
               hip_x=-1.05, back_z=2.07, body_rise=0.41, body_curve=2.2, body_arch=0.0,
               body_w=1.16, body_h=1.18, tail_base=0.76, tail_end=0.14, tail_lift=0.55, tail_bend=1.3,
               tail_flat=1.0, neck_angle=48.0, neck_bend=0.0, neck_w=0.8, neck_end=None, neck_flat=1.0):
    """Erzeugt Stützpunkte für spine() aus wenigen Werten (Standard ~ Rex).

    n_tail/n_body/n_neck  Segmentzahlen (Hals 0..6)
    tail_len, body_len, neck_len   Längen in Modell-Einheiten
    hip_x, back_z         Beginn des Rumpfes (hinten) und Höhe der Wirbelsäule dort
    body_rise             wie viel der Rumpf nach vorne ansteigt (Rex 0.41, Vierbeiner ~0)
    body_arch             Buckel in der Rumpfmitte (Sauropoden/Ankylosaurier > 0)
    body_w, body_h        grösste Rumpfbreite/-höhe
    tail_base, tail_end   Schwanzdicke am Ansatz / an der Spitze
    tail_lift             Höhe der Schwanzspitze relativ zum Ansatz (negativ = hängt nach unten)
    tail_bend             Krümmung (1 = gerade Linie, >1 = erst flach, dann steiler)
    tail_flat             Höhe/Breite-Verhältnis des Schwanzes (<1 = flach, >1 = hoch wie Ruderschwanz)
    neck_angle            Steigung des Halses in Grad (Rex 48, Sauropode 50-70, Ceratopsier 10)
    neck_bend             Krümmung pro Halssegment in Grad (negativ = Hals biegt sich nach vorne)
    neck_w, neck_end      Halsdicke am Ansatz / am Kopf
    """
    body = []
    for i in range(n_body + 1):
        t = i / n_body
        z = back_z + body_rise * t ** body_curve + body_arch * math.sin(math.pi * t)
        body.append((hip_x + body_len * t, z))
    tail = []
    for j in range(n_tail, 0, -1):
        t = j / n_tail
        tail.append((hip_x - tail_len * t, back_z + tail_lift * t ** tail_bend))
    pts = tail + body
    x, z = body[-1]
    ang = neck_angle
    seg_len = neck_len / max(1, n_neck)
    for _ in range(n_neck):
        x += seg_len * math.cos(math.radians(ang))
        z += seg_len * math.sin(math.radians(ang))
        pts.append((x, z))
        ang += neck_bend
    wh = []
    for j in range(n_tail):          # Spitze zuerst
        t = (n_tail - 1 - j) / max(1, n_tail - 1)  # 0 = Ansatz, 1 = Spitze
        w = tail_base * (tail_end / tail_base) ** t
        wh.append((round(w, 3), round(w * tail_flat, 3)))
    for i in range(n_body):
        t = (i + 0.5) / n_body
        f = 1 - 1.25 * (t - 0.55) ** 2
        wh.append((round(body_w * f, 3), round(body_h * f, 3)))
    ne = neck_end if neck_end is not None else neck_w * 0.8
    for k in range(n_neck):
        t = k / max(1, n_neck - 1) if n_neck > 1 else 0.0
        w = neck_w * (ne / neck_w) ** t
        wh.append((round(w, 3), round(w * neck_flat, 3)))
    return dict(pts=[(round(a, 3), round(b, 3)) for a, b in pts], wh=wh,
                n_tail=n_tail, n_body=n_body, n_neck=n_neck)


def spine(d, pts, wh, n_tail, n_body, n_neck, tail_joints=3, neck_joints=None, belly_from=3,
          stripes_on=("tail", "body"), scales_on=None, muscles_on=("body",), belly_on=("tail", "body", "neck"),
          scale_size=1.0, stripe_pos=(-0.22, 0.2), top_stripe=True, hip_x=None, hip_u=0.33, shoulder_u=0.85,
          overlap=0.12, roles=None, scale_shape="box"):
    """Baut die Wirbelsäule und legt Body/Tail*/Neck*-Gelenke an.

    pts  n+1 Stützpunkte (x, z) von der Schwanzspitze bis zum Halsende (oder **spine_path(...))
    wh   n Paare (Breite, Höhe) je Segment
    tail_joints   Anzahl Schwanzgelenke (Segmente werden gruppiert)
    neck_joints   Anzahl Halsgelenke (Standard: 1 pro Halssegment, max. 4)
    belly_from    Bauchstreifen ab diesem Segment-Index (0 = Schwanzspitze)
    stripes_on / scales_on / muscles_on   auf welchen Abschnitten Streifen / Rückenschuppen / Muskelflächen
    scale_shape   "box" (Rex) oder "pyramid" (spitze Rückenschuppen)
    hip_x / hip_u  Lage der Hüfte (Drehpunkt Body, Standard-Anker für Hinterbeine)
    """
    roles = dict(dict(core="g", top="gd", belly="b", belly_line="bd", stripe="gd", scale="gdd", muscle="gl"),
                 **(roles or {}))
    if scales_on is None:
        scales_on = stripes_on
    n = n_tail + n_body + n_neck
    assert len(pts) == n + 1, f"pts braucht {n + 1} Punkte, hat {len(pts)}"
    assert len(wh) == n, f"wh braucht {n} Einträge, hat {len(wh)}"
    segs = []
    for i in range(n):
        if i < n_tail:
            kind, k, nk = "tail", i, n_tail
        elif i < n_tail + n_body:
            kind, k, nk = "body", i - n_tail, n_body
        else:
            kind, k, nk = "neck", i - n_tail - n_body, n_neck
        segs.append(Segment(i, kind, k, nk, pts[i], pts[i + 1], wh[i][0], wh[i][1], overlap))
    sp = Spine(segs)
    d.spine = sp

    # ---- Gelenke
    body_segs = sp.of("body")
    if hip_x is not None:
        hip = sp.at_x(hip_x)["pos"]
    else:
        hip = sp.at("body", hip_u)["pos"]
    d.joint("Body", "Root", hip)
    for s in body_segs:
        s.joint = "Body"
    tails = list(reversed(sp.of("tail")))  # Ansatz zuerst
    if tails:
        nj = max(1, min(tail_joints, len(tails)))
        per = math.ceil(len(tails) / nj)
        parent = "Body"
        for gi in range(nj):
            group = tails[gi * per:(gi + 1) * per]
            if not group:
                break
            name = f"Tail{gi + 1}"
            d.joint(name, parent, group[0].p1)
            for s in group:
                s.joint = name
            parent = name
    necks = sp.of("neck")
    if necks:
        nj = neck_joints or min(4, len(necks))
        per = math.ceil(len(necks) / nj)
        parent = "Body"
        for gi in range(nj):
            group = necks[gi * per:(gi + 1) * per]
            if not group:
                break
            name = "Neck" if gi == 0 else f"Neck{gi + 1}"
            d.joint(name, parent, group[0].p0)
            for s in group:
                s.joint = name
            parent = name

    # ---- Anker
    d.anchors["hip"] = hip
    d.anchors["shoulder"] = sp.at("body", shoulder_u)["pos"]
    d.anchors["neck_end"] = segs[-1].p1
    d.anchors["tail_tip"] = segs[0].p0
    d.anchors["tail_base"] = body_segs[0].p0 if body_segs else segs[0].p0

    # ---- Teile (Regeln wie beim Rex)
    for s in segs:
        i, L, w, h, a, c, j = s.idx, s.L, s.w, s.h, s.a, s.c, s.joint
        f = s.frame
        nm = f"s{i}"
        d.box(nm, (L, w, h), (0, 0, 0), roles["core"], j, frame=f)
        if top_stripe:
            d.box(nm + "top", (L * 0.92, w * 0.62, 0.07), (0, 0, h / 2 + 0.03), roles["top"], j, frame=f)
        if i >= belly_from and s.kind in belly_on:
            d.box(nm + "bel", (L * 0.9, w * 0.72, 0.06), (0, 0, -h / 2 - 0.02), roles["belly"], j, frame=f)
            nb = 3 if s.kind in ("body", "neck") else 2
            for jj in range(nb):
                lx = -L * 0.35 + jj * (L * 0.7 / (nb - 1))
                d.box(f"{nm}bp{jj}", (0.07, w * 0.74, 0.03), (lx, 0, -h / 2 - 0.055), roles["belly_line"], j,
                      frame=f, lod=LOD_DETAIL)
        if s.kind in stripes_on or s.kind in scales_on:
            for jj, fx in enumerate(stripe_pos):
                lx = L * fx
                if s.kind in stripes_on:
                    d.box(f"{nm}st{jj}", (0.09, w + 0.025, h * 0.5), (lx, 0, h * 0.2), roles["stripe"], j, frame=f)
                if s.kind in scales_on:
                    sz = max(0.06, w * 0.2) * scale_size
                    if scale_shape == "pyramid":
                        d.pyramid(f"{nm}sc{jj}", (sz * 1.2, sz * 0.6, sz * 1.6), (lx + 0.05, 0, h / 2 + 0.06 + sz * 0.8),
                                  roles["scale"], j, frame=f, lod=LOD_DETAIL)
                    else:
                        d.box(f"{nm}sc{jj}", (sz * 1.2, sz * 0.6, sz), (lx + 0.05, 0, h / 2 + 0.06 + sz / 2),
                              roles["scale"], j, frame=f, lod=LOD_DETAIL)
        if s.kind in muscles_on:
            for side, sg in (("L", 1), ("R", -1)):
                d.box(f"{nm}hl{side}", (L * 0.55, 0.03, h * 0.25), (0, sg * (w / 2 + 0.01), h * 0.36), roles["muscle"],
                      j, frame=f)
    return sp
