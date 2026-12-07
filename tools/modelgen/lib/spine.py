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


PROFILES = ("keel", "round", "hump")


def spine(d, pts, wh, n_tail, n_body, n_neck, tail_joints=3, neck_joints=None, belly_from=3,
          stripes_on=("tail", "body"), scales_on=None, muscles_on=("body",), belly_on=("tail", "body", "neck"),
          scale_size=1.0, stripe_pos=(-0.22, 0.2), top_stripe=True, hip_x=None, hip_u=0.33, shoulder_u=0.85,
          overlap=0.12, roles=None, scale_shape="box", profile=None, profile_on=None, keel_h=0.22,
          belly_drop=0.3, hump_at="shoulder", hump_h=0.45, hump_len=0.45):
    """Baut die Wirbelsäule und legt Body/Tail*/Neck*-Gelenke an.

    pts  n+1 Stützpunkte (x, z) von der Schwanzspitze bis zum Halsende (oder **spine_path(...))
    wh   n Paare (Breite, Höhe) je Segment
    tail_joints   Anzahl Schwanzgelenke (Segmente werden gruppiert)
    neck_joints   Anzahl Halsgelenke (Standard: 1 pro Halssegment, max. 4)
    belly_from    Bauchstreifen ab diesem Segment-Index (0 = Schwanzspitze)
    stripes_on / scales_on / muscles_on   auf welchen Abschnitten Streifen / Rückenschuppen / Muskelflächen
    scale_shape   "box" (Rex) oder "pyramid" (spitze Rückenschuppen)
    hip_x / hip_u  Lage der Hüfte (Drehpunkt Body, Standard-Anker für Hinterbeine)
    profile       Körperform (Standard None = Kasten wie beim Rex). Text oder Tupel aus:
                  "keel"  Rückenfirst aus 2 Keilen je Segment (ersetzt den Rückenstreifen), Höhe keel_h × h
                  "round" gerundeter Bauch: umgekehrtes Keil-Dach unter jedem Segment (ersetzt Bauchstreifen
                          und Schuppenlinien), Tiefe belly_drop × h
                  "hump"  Buckel aus Quader + 2 Keilen über hump_at ("shoulder", "hip" oder u auf dem Rumpf),
                          Höhe hump_h × h, Länge hump_len × Rumpflänge
    profile_on    Abschnitte für keel/round (Standard: keel ("tail","body","neck"), round ("body","neck"))
    """
    roles = dict(dict(core="g", top="gd", belly="b", belly_line="bd", stripe="gd", scale="gdd", muscle="gl"),
                 **(roles or {}))
    profs = () if not profile else ((profile,) if isinstance(profile, str) else tuple(profile))
    for pr in profs:
        if pr not in PROFILES:
            raise ValueError(f"Unbekanntes profile '{pr}' – erlaubt: {PROFILES}")
    keel_on = (profile_on or ("tail", "body", "neck")) if "keel" in profs else ()
    round_on = (profile_on or ("body", "neck")) if "round" in profs else ()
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
        if s.kind in keel_on:
            kh = keel_h * h + 0.02
            d.gable(nm + "keel", (L * 0.94, w * 0.7, kh), (0, 0, h / 2 + kh / 2 - 0.015), roles["top"], j, frame=f)
        elif top_stripe:
            d.box(nm + "top", (L * 0.92, w * 0.62, 0.07), (0, 0, h / 2 + 0.03), roles["top"], j, frame=f)
        if s.kind in round_on:
            bdp = belly_drop * h
            bel = i >= belly_from and s.kind in belly_on
            d.gable(nm + "rnd", (L * 0.9, w * 0.94, bdp), (0, 0, -h / 2 - bdp / 2 + 0.015),
                    roles["belly"] if bel else roles["core"], j, frame=f, down=True)
        elif i >= belly_from and s.kind in belly_on:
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
    if "hump" in profs:
        _hump(d, sp, hump_at, hump_h, hump_len, hip_u, shoulder_u, hip_x, roles)
    return sp


def _hump(d, sp, at, hh, hl, hip_u, shoulder_u, hip_x, roles):
    """Buckel: Quader + Keil vorne (fällt nach vorne) + Keil hinten (fällt nach hinten) + Firststreifen."""
    from .core import WEDGE_BACK
    body = sp.of("body")
    total = sum(s.len for s in body)
    if at == "shoulder":
        u = shoulder_u
    elif at == "hip":
        if hip_x is not None and total > 0:
            u = (hip_x - body[0].p0[0]) / max(1e-6, body[-1].p1[0] - body[0].p0[0])
        else:
            u = hip_u
    else:
        u = float(at)
    u = max(0.0, min(1.0, u))
    q = sp.at("body", u)
    w, h = q["w"], q["h"]
    H, L = hh * h, hl * total
    f = Frame(q["pos"], pitch(q["a"]))
    z = h / 2 + H / 2 - 0.03
    d.box("hump", (L * 0.5, w * 0.74, H), (0, 0, z), roles["core"], q["joint"], frame=f)
    d.wedge("humpF", (L * 0.26, w * 0.72, H), (L * 0.37, 0, z), roles["core"], q["joint"], frame=f)
    d.wedge("humpB", (L * 0.26, w * 0.72, H), (-L * 0.37, 0, z), roles["core"], q["joint"], rot=WEDGE_BACK,
            frame=f)
    d.box("humptop", (L * 0.5, w * 0.42, 0.06), (0, 0, z + H / 2 + 0.02), roles["top"], q["joint"], frame=f)
    d.anchors["hump"] = f.p((0, 0, z + H / 2))


# ---------------------------------------------------------------- Körper-Voreinstellungen (Archetypen)
# (Pfad-Parameter für spine_path, Parameter für spine). Massstab wie der Rex (Rückenhöhe ~2, Länge ~9).
SPINE_PRESETS = {
    # tiefer Fass-Rumpf, kurzer dicker S-Hals, dicke Schwanzwurzel
    "tyrant": (dict(n_tail=6, n_body=3, n_neck=2, tail_len=4.1, body_len=2.35, neck_len=0.85, hip_x=-0.7,
                    back_z=2.15, body_rise=0.32, body_curve=1.6, body_w=1.42, body_h=1.52, tail_base=0.98,
                    tail_end=0.14, tail_lift=0.45, tail_bend=1.4, neck_angle=62, neck_bend=-40, neck_w=1.02,
                    neck_end=0.86),
               dict(tail_joints=3, hip_u=0.25, shoulder_u=0.84, profile="round", belly_drop=0.32,
                    scales_on=("tail", "body"))),
    # langer waagrechter Rumpf, langer hoch getragener Schwanz, Rückenfirst
    "carcharo": (dict(n_tail=6, n_body=3, n_neck=2, tail_len=5.1, body_len=2.75, neck_len=1.0, hip_x=-1.0,
                      back_z=2.3, body_rise=0.1, body_curve=1.5, body_w=1.04, body_h=1.24, tail_base=0.78,
                      tail_end=0.11, tail_lift=0.6, tail_bend=1.6, neck_angle=30, neck_bend=-8, neck_w=0.78,
                      neck_end=0.62),
                 dict(tail_joints=3, hip_u=0.25, shoulder_u=0.86, profile="keel", keel_h=0.24, scales_on=())),
    # langer tiefer Rumpf, sehr dicke Schwanzwurzel, kurzer dicker Hals
    "abeli": (dict(n_tail=5, n_body=3, n_neck=2, tail_len=3.7, body_len=2.55, neck_len=0.55, hip_x=-0.85,
                   back_z=2.2, body_rise=0.12, body_curve=1.5, body_w=1.1, body_h=1.36, tail_base=1.04,
                   tail_end=0.13, tail_lift=0.22, tail_bend=1.1, neck_angle=26, neck_bend=-6, neck_w=0.96,
                   neck_end=0.9),
              dict(tail_joints=3, hip_u=0.25, shoulder_u=0.88, scales_on=())),
    # langer Hals, tief liegender Rumpf, hoher Paddelschwanz
    "spino": (dict(n_tail=6, n_body=3, n_neck=3, tail_len=4.5, body_len=2.7, neck_len=1.45, hip_x=-1.25,
                   back_z=1.9, body_rise=0.1, body_curve=1.2, body_w=1.34, body_h=1.46, tail_base=0.78,
                   tail_end=0.26, tail_lift=-0.15, tail_bend=1.0, tail_flat=2.1, neck_angle=40, neck_bend=-15,
                   neck_w=0.82, neck_end=0.54),
              dict(tail_joints=3, hip_u=0.2, shoulder_u=0.86, profile="round", belly_drop=0.28, scales_on=())),
    # schlank, steifer dünner Stabschwanz (gerade), S-Hals
    "raptor": (dict(n_tail=6, n_body=3, n_neck=2, tail_len=3.8, body_len=1.6, neck_len=0.85, hip_x=-0.5,
                    back_z=1.95, body_rise=0.16, body_curve=1.0, body_w=0.66, body_h=0.72, tail_base=0.4,
                    tail_end=0.12, tail_lift=0.32, tail_bend=1.0, tail_flat=0.85, neck_angle=62, neck_bend=-34,
                    neck_w=0.42, neck_end=0.34),
               dict(tail_joints=3, hip_u=0.25, shoulder_u=0.9, scales_on=(), stripes_on=("tail", "body"))),
    # sehr schlank, langer S-Hals, peitschenlanger Schwanz
    "basal": (dict(n_tail=7, n_body=3, n_neck=3, tail_len=4.9, body_len=1.6, neck_len=1.6, hip_x=-0.5,
                   back_z=1.9, body_rise=0.12, body_curve=0.9, body_w=0.56, body_h=0.64, tail_base=0.36,
                   tail_end=0.05, tail_lift=0.1, tail_bend=0.7, neck_angle=56, neck_bend=-32, neck_w=0.3,
                   neck_end=0.24),
              dict(tail_joints=3, hip_u=0.25, shoulder_u=0.9, scales_on=("tail",), scale_size=0.7)),
    # hohe Hüfte, buckelig, kurzer dicker Hals, waagrechter Kopf
    "megalo": (dict(n_tail=6, n_body=3, n_neck=1, tail_len=4.2, body_len=2.5, neck_len=0.65, hip_x=-0.9,
                    back_z=2.25, body_rise=-0.18, body_curve=1.0, body_arch=0.12, body_w=1.32, body_h=1.42,
                    tail_base=0.94, tail_end=0.15, tail_lift=0.18, tail_bend=1.2, neck_angle=20, neck_w=1.04,
                    neck_end=0.96),
               dict(tail_joints=3, hip_u=0.25, shoulder_u=0.85, profile="hump", hump_at="hip", hump_h=0.42,
                    hump_len=0.5, scales_on=())),
}


def spine_preset(kind, **kw):
    """Fertige Wirbelsäule eines Fleischfresser-Archetyps -> dict für RECIPE["spine"].
    kind: "tyrant", "carcharo", "abeli", "spino", "raptor", "basal", "megalo" (siehe SPINE_PRESETS).
    kw: überschreibt Werte; spine_path-Parameter (tail_len, back_z, neck_angle ...) gehen in den Pfad,
    alle anderen (profile, hip_u, scales_on ...) an spine()."""
    import inspect
    if kind not in SPINE_PRESETS:
        raise ValueError(f"Unbekannter Archetyp '{kind}' – erlaubt: {tuple(SPINE_PRESETS)}")
    p, s = (dict(x) for x in SPINE_PRESETS[kind])
    path_keys = inspect.signature(spine_path).parameters
    for k, v in kw.items():
        (p if k in path_keys else s)[k] = v
    return dict(path=spine_path(**p), **s)
