"""Elasmoboa – Hybrid aus Elasmosaurus und Titanoboa (Mythisch, Stärke: Würgegriff aus dem Wasser, verlangsamt).
Bauplan Other (wie Titanoboa).

Konzept: "Paddel-Riesenschlange". Ein Titanoboa-Schlangenleib liegt als grosses S am Boden, trägt aber in der
Mitte vier lange spitze Elasmosaurus-Paddel, die flach zur Seite gespreizt sind. Vorne steigt der Leib nicht
als kurzer Boa-Hals auf, sondern als langer, dünner Plesiosaurier-Schwanenhals mit dunklen Ringen im hohen
S-Bogen, ganz oben ein winziger Plesiosaurier-Kopf mit Fangzähnen, aus dem eine gespaltene Schlangenzunge
züngelt.

Eltern-Merkmale:
- Elasmosaurus: extrem langer dünner Hals im S-Bogen mit dunklen Halsringen, winziger Kopf mit grossen Augen
  und Kegelzähnen, 4 schmale spitze Paddel, Türkis mit cremefarbenem Bauch.
- Titanoboa: sehr langer, dicker, beinloser Leib in waagrechter S-Kurve am Boden, Anakonda-Muster
  (schwarze Sattelflecken, seitliche Augenflecken mit hellem Kern), gelber Bauch, gespaltene Zunge.
Hybrid-Eigenheit: Schlange mit vier Flossen und Schwanenhals – von oben ein S mit vier Paddeln, von der Seite
ein flacher Leib mit hohem dünnem Halsbogen.
Stärke: Würgegriff aus dem Wasser (verlangsamt).
Palette: Jade-Türkis (Mischung Türkis/Oliv), schwarze Sattelflecken, cremegelber Bauch, rotes Auge.
"""
import math

from lib import *
from hybrids._q3_tools import mod, autolod, budget

BOA = mod("Titanoboa")
N_TAIL, N_BODY, N_NECK = 12, 3, 6
BENDS = {12: 12, 11: 18, 10: 20, 9: 15, 8: -10, 7: -25, 6: -30, 5: -30, 4: -25, 3: -10, 2: 15, 1: 25}


def _path():
    """Gerade Wirbelsäule am Boden (wie Titanoboa), vorne ein langer Elasmosaurus-Schwanenhals im S-Bogen."""
    wh_tail = []
    for j in range(N_TAIL):
        t = j / (N_TAIL - 1)
        w = 0.16 + 0.74 * t ** 0.6
        wh_tail.append((round(w, 3), round(w * 0.86, 3)))
    wh_body = [(0.94, 0.8), (0.98, 0.82), (0.92, 0.78)]
    wh_neck = [(0.8, 0.7), (0.66, 0.6), (0.56, 0.52), (0.48, 0.45), (0.42, 0.4), (0.38, 0.36)]
    wh = wh_tail + wh_body + wh_neck
    tail_len, body_len = 6.4, 3.0
    pts = []
    x = -tail_len - 0.8
    for i in range(N_TAIL + N_BODY + 1):
        if i < N_TAIL:
            h_here = (wh[i][1] + wh[max(0, i - 1)][1]) / 2
            pts.append((round(x, 3), round(h_here / 2, 3)))
            x += tail_len / N_TAIL
        else:
            pts.append((round(x, 3), 0.41))
            x += body_len / N_BODY
    x, z = pts[-1]
    for ang, L in ((20, 0.72), (55, 0.82), (86, 0.86), (102, 0.8), (70, 0.7), (8, 0.62)):
        x += L * math.cos(math.radians(ang))
        z += L * math.sin(math.radians(ang))
        pts.append((round(x, 3), round(z, 3)))
    return dict(pts=pts, wh=wh, n_tail=N_TAIL, n_body=N_BODY, n_neck=N_NECK)


def pattern(d):
    """Anakonda-Muster auf Schwanz und Rumpf (Sattelfleck + Seitenfleck), Halsringe (Elasmosaurus) am Hals."""
    for sg in d.spine.segs:
        i, L, w, h, f, j = sg.idx, sg.L, sg.w, sg.h, sg.frame, sg.joint
        if sg.kind == "neck":
            d.box(f"s{i}band", (0.12, w + 0.03, h + 0.03), (L * 0.15, 0, 0), "gd", j, frame=f)
            continue
        d.box(f"s{i}sad", (L * 0.5, w * 0.62, 0.05), (0, 0, h / 2 + 0.035), "gdd", j, frame=f)
        s = 1 if i % 2 == 0 else -1
        side = "L" if s == 1 else "R"
        d.box(f"s{i}blot{side}", (L * 0.4, 0.04, h * 0.42), (L * 0.18, s * (w / 2 + 0.01), 0.02), "gd", j, frame=f)
        d.box(f"s{i}eye{side}", (L * 0.16, 0.05, h * 0.16), (L * 0.18, s * (w / 2 + 0.02), 0.02), "gl", j, frame=f,
              lod=LOD_DETAIL)


def plesio_face(d):
    """Plesiosaurier-Fangzähne (lange, nach aussen gespreizte Kegel vorne) + gespaltene Boa-Zunge + Augenschilde."""
    hk = d.head
    sc = hk.scale
    for side, s in SIDES:
        for k, x in enumerate((1.55, 1.85)):
            d.spike(f"pfang{side}{k}", 0.07 * sc, 0.42 * sc, hk.p((x, s * 0.24, -0.02)), hk.dir((0.25, s * 0.5, -0.8)),
                    "w", hk.joint)
        hk.box(f"supra{side}", (0.4, 0.16, 0.06), (0.45, s * 0.28, 0.57), "gdd", stretch=False)
    hk.box("tstem", (0.95, 0.08, 0.05), (1.6, 0, 0.06), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"tfork{side}", (0.34, 0.06, 0.045), (2.2, s * 0.075, 0.06), "p", jaw=True, rot_=yaw(s * 22))
        hk.box(f"tforkt{side}", (0.14, 0.05, 0.04), (2.4, s * 0.15, 0.06), "pd", jaw=True, rot_=yaw(s * 22))


def paddles(d):
    """Vier lange, spitze Elasmosaurus-Paddel, flach zur Seite gespreizt (liegen knapp über dem Boden)."""
    body = d.spine.of("body")
    qf = d.spine.at("body", 0.88)
    qb = d.spine.at("body", 0.1)
    flippers(d, front=dict(at=(qf["pos"][0], 0.42 * qf["w"], qf["pos"][2] - 0.18 * qf["h"]), length=2.0,
                           width=0.62, sweep=50, droop=-4),
             back=dict(at=(qb["pos"][0], 0.42 * qb["w"], qb["pos"][2] - 0.18 * qb["h"]), length=1.75, width=0.56,
                       sweep=58, droop=-4),
             roles=dict(main="g", edge="gd", trail="gl", bone="bd"))
    del body


PAL = palette(
    (0.28, 0.55, 0.46),            # g  Jade-Türkis (Elasmo-Türkis + Boa-Oliv)
    light=(0.86, 0.80, 0.42),      # gl heller Kern der Augenflecken, Paddel-Hinterkante
    dark=(0.10, 0.28, 0.26),       # gd Seitenflecken, Halsringe, Paddelkante
    darker=(0.05, 0.08, 0.07),     # gdd schwarze Sattelflecken, Augenschilde
    belly=(0.96, 0.88, 0.56),      # b  cremegelber Bauch
    belly_dark=(0.78, 0.68, 0.36), # bd Bauchschuppen, Lippen, Paddel-Knochen
    mouth=(0.88, 0.40, 0.46),
    eye=(0.94, 0.28, 0.20),        # am rotes Plesiosaurier-Auge
)

RECIPE = dict(
    id="Elasmoboa",
    plan="Other",
    base_scale=1.15,
    palette=PAL,
    spine=dict(path=_path(), tail_joints=6, neck_joints=4, belly_from=1, hip_u=0.1, shoulder_u=0.9,
               stripes_on=(), scales_on=(), muscles_on=(), overlap=0.36, top_stripe=False),
    head=C(marine_head, scale=0.52, snout=1.1, width=1.0, height=0.95, tilt=-16, jaw_open=18, eye_size=1.4, bumps=1,
           tooth_len=1.0),
    limbs=[C(paddles)],
    features=[],
    extras=[pattern, plesio_face, budget(248)],
)


def build():
    d = assemble(RECIPE)
    BOA.bend_tail(d, BENDS)
    autolod(158)(d)
    d.ground()
    return d
