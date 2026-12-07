"""Titanoboa (Titanoboa cerrejonensis) – Riesenschlange, Paläozän (ca. 60–58 Mio. Jahre), bis 13 m lang und über
1 t schwer; Verwandte von Boas und Anakondas. Mythisch.

Formmerkmale:
- sehr langer, dicker, beinloser Körper aus vielen Segmenten, der hintere Teil liegt als waagrechte S-Kurve am
  Boden (von oben ein grosses S), der Vorderkörper ist aufgerichtet, der Kopf schwebt waagrecht darüber
- breiter, flacher Boa-Kopf mit Kieferwulst, Schuppenschilden über den Augen, Lippen-Grubenreihe, vielen kleinen
  nach hinten gebogenen Zähnen und gespaltener Zunge (Spitzen gabeln sich)
- Anakonda-Muster: schwarze ovale Sattelflecken auf dem Rücken, seitliche dunkle Augenflecken mit hellem Kern,
  gelber Bauch mit Bauchschuppen-Linien
Bauplan "Other" (keine Pflicht-Beingelenke).

Gelenke: Root, Body (Mittelkörper), Tail1..Tail6 (hinterer Körper, je 2 Segmente, Kette Body->Tail1->...->Tail6),
Neck, Neck2, Neck3, Neck4 (aufgerichteter Vorderkörper), Head, Jaw.
Die S-Kurve ist nur die Ruhepose: build() baut die Wirbelsäule gerade (lib.spine) und biegt danach jede
Segmentgrenze des Schwanzteils um die senkrechte Achse (Vorwärtskinematik: alles hinter der Grenze dreht mit,
auch die Gelenk-Drehpunkte). Schlängeln = Drehung der Tail*-Gelenke um Y, wie Schwanzwedeln.
"""
import math
import re
from lib import *
from lib.core import mmul, mvec

N_TAIL, N_BODY, N_NECK = 12, 3, 4
# Biegung (Grad, + = nach links) an den Segmentgrenzen, von der Grenze Rumpf/Schwanz (b = 12) zur Spitze (b = 1)
BENDS = {12: 15, 11: 20, 10: 20, 9: 15, 8: -10, 7: -25, 6: -30, 5: -30, 4: -25, 3: -10, 2: 15, 1: 25}


def _path():
    """Gerade Wirbelsäule am Boden (Unterseite auf z = 0), vorne steigt der Hals im Bogen auf."""
    wh_tail = []
    for j in range(N_TAIL):                       # Spitze zuerst
        t = j / (N_TAIL - 1)                      # 0 = Spitze, 1 = Ansatz
        w = 0.16 + 0.76 * t ** 0.6
        wh_tail.append((round(w, 3), round(w * 0.86, 3)))
    wh_body = [(0.95, 0.82), (0.98, 0.84), (0.93, 0.8)]
    wh_neck = [(0.86, 0.76), (0.78, 0.69), (0.71, 0.63), (0.66, 0.58)]
    wh = wh_tail + wh_body + wh_neck
    tail_len, body_len = 7.0, 2.4
    pts = []
    x = -tail_len - 0.8
    for i in range(N_TAIL + N_BODY + 1):
        if i < N_TAIL:
            h_here = (wh[i][1] + wh[max(0, i - 1)][1]) / 2
            pts.append((round(x, 3), round(h_here / 2, 3)))
            x += tail_len / N_TAIL
        else:
            pts.append((round(x, 3), 0.42))
            x += body_len / N_BODY
    x, z = pts[-1]
    for ang, L in ((25, 0.6), (58, 0.72), (80, 0.72), (50, 0.6)):
        x += L * math.cos(math.radians(ang))
        z += L * math.sin(math.radians(ang))
        pts.append((round(x, 3), round(z, 3)))
    return dict(pts=pts, wh=wh, n_tail=N_TAIL, n_body=N_BODY, n_neck=N_NECK)


# ---------------------------------------------------------------- Muster
def pattern(d):
    """Anakonda-Muster: schwarzer Sattelfleck je Segment auf dem Rücken, abwechselnd links/rechts ein dunkler
    Seitenfleck mit hellem Kern. Teilnamen beginnen mit s<Segment>, damit build() sie mitbiegt."""
    for sg in d.spine.segs:
        i, L, w, h, f, j = sg.idx, sg.L, sg.w, sg.h, sg.frame, sg.joint
        if sg.kind == "neck" and sg.k >= 3:
            continue
        d.box(f"s{i}sad", (L * 0.5, w * 0.62, 0.05), (0, 0, h / 2 + 0.035), "gdd", j, frame=f)
        s = 1 if i % 2 == 0 else -1
        side = "L" if s == 1 else "R"
        d.box(f"s{i}blot{side}", (L * 0.4, 0.04, h * 0.42), (L * 0.18, s * (w / 2 + 0.01), 0.02), "gd", j, frame=f)
        d.box(f"s{i}eye{side}", (L * 0.16, 0.05, h * 0.16), (L * 0.18, s * (w / 2 + 0.02), 0.02), "gl", j, frame=f,
              lod=LOD_DETAIL)


def boa_head(d):
    """Boa-Kopf-Zusätze: Kieferwulst hinten (dreieckige Kopfform), Augenschilde, Lippengruben, gespaltene Zunge."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"jowl{side}", (0.5, 0.14, 0.34), (0.05, s * 0.42, 0.14), "g", stretch=False)
        hk.box(f"supra{side}", (0.4, 0.18, 0.06), (0.47, s * 0.27, 0.56), "gd", stretch=False)
        for k in range(3):
            hk.box(f"pit{side}{k}", (0.07, 0.03, 0.05), (1.15 + 0.22 * k, s * 0.31, 0.06), "k", lod=LOD_DETAIL)
        hk.box(f"stripe{side}", (0.9, 0.03, 0.07), (0.25, s * 0.385, 0.36), "gdd", stretch=False)
    hk.box("headplate", (0.5, 0.36, 0.04), (0.95, 0, 0.36), "gl")
    # gespaltene Zunge (am Kiefer): Stiel + zwei auseinanderlaufende Spitzen
    hk.box("tstem", (0.95, 0.07, 0.05), (1.55, 0, 0.06), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"tfork{side}", (0.32, 0.05, 0.04), (2.12, s * 0.07, 0.06), "p", jaw=True, rot_=yaw(s * 22))
        hk.box(f"tforkt{side}", (0.12, 0.04, 0.035), (2.3, s * 0.135, 0.06), "pd", jaw=True, rot_=yaw(s * 22),
               lod=LOD_DETAIL)


PAL = palette(
    (0.50, 0.55, 0.28),            # g  Oliv-Grün (Anakonda)
    light=(0.80, 0.70, 0.34),      # gl heller Kern der Augenflecken, Kopfplatte
    dark=(0.26, 0.22, 0.12),       # gd dunkle Seitenflecken
    darker=(0.08, 0.08, 0.06),     # gdd schwarze Sattelflecken
    belly=(0.92, 0.84, 0.42),      # b  gelber Bauch
    belly_dark=(0.74, 0.64, 0.30),
    mouth=(0.86, 0.36, 0.46),
    eye=(0.96, 0.62, 0.12),
)

RECIPE = dict(
    id="Titanoboa",
    plan="Other",
    base_scale=1.3,                # Riesenschlange, so lang wie ein T. rex, liegt aber als S zusammen
    palette=PAL,
    spine=dict(path=_path(), tail_joints=6, neck_joints=4, belly_from=1, hip_u=0.5, shoulder_u=0.9,
               stripes_on=(), scales_on=(), muscles_on=(), overlap=0.4, top_stripe=False),
    head=C(marine_head, scale=0.82, snout=0.72, width=1.25, height=0.72, tilt=-6, jaw_open=24, eye_size=0.6,
           tooth_len=0.5, bumps=0),
    limbs=[],
    features=[],
    extras=[pattern, boa_head],
)

_SEG = re.compile(r"^s(\d+)")


def bend_tail(d, bends):
    """Biegt die (gerade gebaute) Wirbelsäule an den Segmentgrenzen um die senkrechte Achse.
    bends = {Grenze b: Grad}; Grenze b liegt zwischen Segment b-1 und b (b = N_TAIL: Schwanz/Rumpf).
    Alles mit Segmentindex < b (Teile s<i>..., Schwanz-Gelenk-Drehpunkte, Grenzpunkte) dreht um den Grenzpunkt."""
    segs = d.spine.segs
    bpts = {b: segs[b].p0 for b in range(1, N_TAIL + 1)}
    bpts[0] = segs[0].p0
    # Gelenk-Drehpunkte der Schwanzgelenke liegen auf Grenze (erstes Segment der Gruppe).p1
    jb = {}
    for s in d.spine.of("tail"):
        jn = s.joint
        jb[jn] = max(jb.get(jn, -1), s.idx + 1)
    seg_of = {}
    for p in d.parts:
        m = _SEG.match(p.name)
        if m:
            seg_of[id(p)] = int(m.group(1))
    for b in sorted(bends, reverse=True):
        R_ = yaw(bends[b])
        c = bpts[b]

        def rp(v):
            return vadd(c, mvec(R_, vsub(v, c)))
        for p in d.parts:
            i = seg_of.get(id(p))
            if (i is not None and i < b) or (i is None and p.joint in jb and jb[p.joint] <= b - 1):
                p.pos = rp(p.pos)
                p.rot = mmul(R_, p.rot)
        for jn, jbnd in jb.items():
            if jbnd < b:
                d.joints[jn].pivot = rp(d.joints[jn].pivot)
        for k in list(bpts):
            if k < b:
                bpts[k] = rp(bpts[k])


def build():
    d = assemble(RECIPE)
    bend_tail(d, BENDS)
    d.ground()
    return d
