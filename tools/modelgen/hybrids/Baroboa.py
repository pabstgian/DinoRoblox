"""Baroboa – Hybrid aus Barosaurus und Titanoboa (Mythisch, Stärke: Würgehals stiehlt Spezial-Energie).
Bauplan Sauropod (Körper und Säulenbeine vom Barosaurus).

Konzept: "Schlangenhals-Giraffe". Der Barosaurus-Körper mit hohen Schultern, schlanken Säulenbeinen und
waagrechter Peitsche trägt statt des Sauropodenhalses eine Riesenschlange: dick, gleichmässig breit, mit
Anakonda-Sattelflecken, steil hochgereckt und oben im Schlangen-S nach vorne-unten geschwungen, als würde sie
gleich zustossen. Ganz vorne ein breiter, flacher Boa-Kopf mit Kieferwulst, Augenschilden und gespaltener Zunge.

Eltern-Merkmale:
- Barosaurus: Giraffen-Haltung mit fast senkrechtem langem Hals, hohe Schultern, Rücken steigt nach vorne,
  schlanke Säulenbeine mit Säulenfüssen, waagrechter kurzer Schwanz mit Peitschenspitze.
- Titanoboa: breiter flacher Boa-Kopf (dreieckig durch Kieferwulst, Augenschilde, Lippengruben, viele kleine
  Zähne, gespaltene Zunge), Anakonda-Muster (schwarze Sattelflecken, seitliche Augenflecken mit hellem Kern),
  gelber Bauch.
Hybrid-Eigenheit: Schlangenhals im Zustoss-S (statt glattem Sauropoden-Bogen), dick und gleich breit bis zum
Kopf, Boa-Muster läuft über den ganzen Sauropoden-Körper.
Stärke: Würgehals (stiehlt Spezial-Energie).
Palette: flieder Sauropoden-Körper (Barosaurus), anakonda-oliver Schlangenhals und Kopf, schwarze Sattelflecken,
gelber Bauch, orange Augen.
"""
import math

from lib import *
from hybrids._q3_tools import mod, autolod, budget

BARO = mod("Barosaurus")
BOA = mod("Titanoboa")


def _path():
    """Barosaurus-Rumpf und -Schwanz (spine_path), Hals neu als Schlangen-S: senkrecht hoch, oben nach vorne-unten
    eingerollt (Zustoss-Haltung), gleichmässig dick."""
    p = spine_path(n_tail=5, n_body=3, n_neck=5, tail_len=3.3, body_len=2.3, neck_len=4.0, hip_x=-1.0,
                   back_z=2.5, body_rise=0.4, body_curve=1.0, body_arch=0.1, body_w=1.35, body_h=1.4,
                   tail_base=0.78, tail_end=0.08, tail_lift=0.15, tail_bend=1.0, neck_angle=86, neck_bend=-9,
                   neck_w=0.7, neck_end=0.32)
    pts = list(p["pts"][:9])
    x, z = pts[-1]
    for ang, L in ((80, 1.0), (94, 1.05), (76, 0.95), (34, 0.82), (-24, 0.74)):
        x += L * math.cos(math.radians(ang))
        z += L * math.sin(math.radians(ang))
        pts.append((round(x, 3), round(z, 3)))
    wh = list(p["wh"][:8]) + [(0.7, 0.68), (0.62, 0.6), (0.58, 0.56), (0.56, 0.54), (0.54, 0.5)]
    return dict(pts=pts, wh=wh, n_tail=5, n_body=3, n_neck=5)


def pattern(d):
    """Anakonda-Muster über Hals, Rumpf und Schwanz: schwarzer Sattelfleck, seitlicher Augenfleck mit gelbem Kern."""
    for sg in d.spine.segs:
        i, L, w, h, f, j = sg.idx, sg.L, sg.w, sg.h, sg.frame, sg.joint
        if sg.kind == "tail" and sg.k < 2:
            continue
        d.box(f"s{i}sad", (L * 0.42, w * 0.6, 0.05), (0, 0, h / 2 + 0.03), "gdd", j, frame=f)
        s = 1 if i % 2 == 0 else -1
        side = "L" if s == 1 else "R"
        d.box(f"s{i}blot{side}", (L * 0.36, 0.04, h * 0.4), (L * 0.15, s * (w / 2 + 0.01), 0.02), "gd", j, frame=f)
        d.box(f"s{i}eye{side}", (L * 0.14, 0.05, h * 0.15), (L * 0.15, s * (w / 2 + 0.02), 0.02), "b", j, frame=f,
              lod=LOD_DETAIL)


def snake_colors(d):
    """Schlangenhals und Kopf in Anakonda-Oliv (gl), der Sauropoden-Körper bleibt flieder (g)."""
    for p in d.parts:
        if p.role == "g" and (p.joint.startswith("Neck") or p.joint == "Head" or p.joint == "Jaw"):
            p.role = "gl"
        if p.name == "headplate":
            p.role = "b"


PAL = palette(
    (0.64, 0.54, 0.70),            # g  Flieder (Barosaurus-Körper, Beine, Schwanz)
    light=(0.50, 0.56, 0.26),      # gl Anakonda-Oliv: Schlangenhals und Boa-Kopf
    dark=(0.30, 0.24, 0.14),       # gd dunkelbraune Seitenflecken, Rückenstreifen
    darker=(0.08, 0.07, 0.07),     # gdd schwarze Sattelflecken
    belly=(0.94, 0.84, 0.44),      # b  gelber Bauch
    belly_dark=(0.76, 0.64, 0.32),
    mouth=(0.86, 0.36, 0.46),
    eye=(0.96, 0.60, 0.12),
)

RECIPE = dict(
    id="Baroboa",
    plan="Sauropod",
    base_scale=0.72,
    palette=PAL,
    spine=dict(
        path=_path(),
        tail_joints=3, neck_joints=4, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=(), scales_on=(), muscles_on=(),
    ),
    head=C(marine_head, scale=0.7, snout=0.74, width=1.25, height=0.74, tilt=-20, jaw_open=26, eye_size=0.6,
           tooth_len=0.5, bumps=0),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.11, thick=1.1, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.08, thick=1.05, thigh=1.15, shin=1.05, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[],
    extras=[BARO.whip_tail, pattern, BOA.boa_head, snake_colors,
            BARO.leg_shape(hind=dict(thighU=(0.62, 0.85, 1.25), thighD=(0.74, 0.9, 1.0)),
                           front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0))),
            budget(246), autolod(156)],
)


def build():
    return assemble(RECIPE)
