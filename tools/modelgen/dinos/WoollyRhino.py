"""WoollyRhino antiquitatis – Wollnashorn (Pleistozän, Eiszeit, ca. 3,7 Mio. bis 14 000 Jahre).

Formmerkmale (Silhouette sofort lesbar):
- tief gebauter, langer Rumpf auf kurzen, stämmigen Beinen; mächtiger Fett-/Muskelbuckel über der Schulter
- Kopf hängt tief (Grasfresser), Nase fast am Boden
- riesiges, seitlich abgeflachtes Nasenhorn, das schräg nach vorn-oben schwingt, dahinter ein kleineres Stirnhorn
- breite, eckige Grasfresser-Lippe, hoher Hinterkopf-Kamm, kleine Fellohren
- dichtes rotbraunes Zottelfell: Fellschürze an Flanken und Hals, Mähne auf dem Buckel, Bart unter dem Kiefer
- dreizehige Füsse, kurzer Schwanz mit Quaste
Unterscheidung: Paraceratherium = hornlos, hochbeinig, langer Hals, glatte Haut; Mammut = Rüssel + Stosszähne,
Kopf oben; Doedicurus = Panzer statt Fell. Bauplan Ceratopsian (Horn-Vierbeiner, Stoss-/Rammangriff).
"""
from lib import *


PAL = palette(
    (0.56, 0.36, 0.20),          # g  rotbraunes Fell
    light=(0.74, 0.53, 0.32),    # gl helle Mähne, Fellspitzen
    dark=(0.36, 0.22, 0.12),     # gd dunkles Zottelfell
    darker=(0.21, 0.13, 0.07),   # gdd Fellenden, Hufe
    belly=(0.88, 0.82, 0.68),    # b  Horn (hell)
    belly_dark=(0.62, 0.54, 0.42),  # bd Hornbasis, Lippe
    mouth=(0.78, 0.44, 0.44),
    eye=(0.62, 0.36, 0.12),
)


def chain(d, name, pts, w, h, role, j, lod=LOD_CORE, roles=None):
    """Verjüngte Quaderkette durch Weltpunkte (w = Breite quer, h = Höhe in der Biegeebene)."""
    for k in range(len(pts) - 1):
        r = roles[k] if roles else role
        d.beam(f"{name}{k}", pts[k], pts[k + 1], w[k], h[k], r, j, lod=lod, extend=0.06)


def woolly_rhino_head(d, scale=1.0, tilt=-30.0, jaw_open=6.0):
    """Tiefer Grasfresser-Kopf mit grossem Schwert-Nasenhorn, kleinem Stirnhorn, eckiger Lippe, Fellohren."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, at_offset=(0.0, 0.0, -0.12),
                 head_pivot=(0.0, 0.0, 0.12))
    hk.box("cran", (0.85, 0.66, 0.62), (0.22, 0, 0.3), "g")
    hk.box("occ", (0.28, 0.6, 0.36), (-0.14, 0, 0.64), "gd")          # hoher Hinterkopf-Kamm
    hk.box("snout", (1.0, 0.56, 0.46), (1.0, 0, 0.22), "g")
    hk.box("nasal", (0.8, 0.44, 0.1), (1.05, 0, 0.48), "gd")
    hk.box("lip", (0.26, 0.64, 0.34), (1.58, 0, 0.1), "g")              # breite, eckige Grasfresser-Lippe
    hk.box("lipfront", (0.06, 0.6, 0.2), (1.72, 0, 0.04), "bd")
    hk.box("roof", (1.3, 0.44, 0.05), (0.95, 0, -0.02), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.5, 0.42, 0.335, size=0.6)
        hk.box(f"cheek{side}", (0.55, 0.06, 0.34), (0.16, 0.35 * s, 0.16), "gd")
        hk.box(f"nos{side}", (0.12, 0.06, 0.08), (1.55, 0.25 * s, 0.26), "k")
        hk.box(f"lipl{side}", (1.0, 0.04, 0.05), (0.95, 0.26 * s, 0.0), "bd")
        # Fellohren, nach aussen gekippt, mit dunkler Quaste
        hk.box(f"ear{side}", (0.16, 0.12, 0.26), (-0.06, 0.28 * s, 0.86), "g", rot_=roll(-25 * s))
        hk.box(f"earin{side}", (0.05, 0.05, 0.14), (0.0, 0.29 * s, 0.88), "p", rot_=roll(-25 * s), lod=LOD_DETAIL)
        hk.box(f"eartuft{side}", (0.12, 0.1, 0.08), (-0.06, 0.34 * s, 1.0), "gdd", rot_=roll(-25 * s))
    hk.box("jaw", (1.3, 0.5, 0.2), (0.78, 0, -0.1), "g", jaw=True)
    hk.box("jawin", (1.2, 0.4, 0.04), (0.8, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.7, 0.24, 0.05), (0.72, 0, 0.035), "p", jaw=True)
    hk.box("jchin", (0.22, 0.56, 0.18), (1.42, 0, -0.08), "g", jaw=True)
    hk.box("beard", (0.9, 0.44, 0.22), (0.6, 0, -0.28), "gdd", jaw=True)   # Fellbart unter dem Kiefer
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.1, 0.04, 0.05), (0.82, 0.24 * s, 0.0), "bd", jaw=True)
    # Grosses Nasenhorn: seitlich flach (schmal quer, hoch in der Biegeebene), schwingt nach vorn-oben
    loc = [(1.32, 0, 0.5), (1.45, 0, 0.98), (1.62, 0, 1.42), (1.88, 0, 1.82), (2.18, 0, 2.08)]
    pts = [hk.p(p, stretch=False) for p in loc]
    sc = hk.scale
    chain(d, "nhorn", pts[:-1], [0.24 * sc, 0.2 * sc, 0.15 * sc], [0.5 * sc, 0.38 * sc, 0.28 * sc], "b", "Head",
          roles=("bd", "b", "b"))
    a, b = pts[-2], pts[-1]
    dv = vsub(b, a)
    d.add("nhorntip", "pyramid", (0.11 * sc, 0.2 * sc, vlen(dv) + 0.06), vlerp(a, b, 0.55), rot_to_dir(dv), "w",
          "Head")
    hk.box("nhornbase", (0.42, 0.34, 0.12), (1.3, 0, 0.53), "bd")
    # kleines Stirnhorn
    loc2 = [(0.62, 0, 0.6), (0.7, 0, 0.88)]
    p2 = [hk.p(p, stretch=False) for p in loc2]
    d.beam("fhorn", p2[0], p2[1], 0.18 * sc, 0.24 * sc, "bd", "Head", extend=0.04)
    d.add("fhorntip", "pyramid", (0.13 * sc, 0.16 * sc, 0.26 * sc), hk.p((0.75, 0, 1.0), stretch=False),
          rot_to_dir(hk.dir((0.3, 0, 1))), "w", "Head")
    hk.box("throat", (0.5, 0.5, 0.34), (-0.1, 0, -0.16), "gd", j=hk.parent)
    hk.set_anchor("skull_top", (0.2, 0, 0.66))
    return hk


def fur_skirt(d):
    """Zottelfell an Flanken und Hals mit ausgefransten Enden + Bauchfell."""
    lens = (0.3, 0.22, 0.36, 0.26)
    for sg in d.spine.of("body") + d.spine.of("neck"):
        f = sg.frame
        for side, s in SIDES:
            d.box(f"skirt{sg.idx}{side}", (sg.L * 0.95, 0.06, sg.h * 0.45), (0, s * (sg.w / 2 + 0.025), -sg.h * 0.22),
                  "gd", sg.joint, frame=f)
            for k in range(3):
                lx = -sg.L * 0.33 + k * sg.L * 0.33
                ln = lens[(k + sg.idx) % 4]
                d.box(f"fringe{sg.idx}{side}{k}", (sg.L * 0.3, 0.05, ln),
                      (lx, s * (sg.w / 2 + 0.015), -sg.h * 0.44 - ln / 2 + 0.05), "gdd", sg.joint, frame=f,
                      lod=LOD_DETAIL if k == 1 else LOD_CORE)
        d.box(f"bellyfur{sg.idx}", (sg.L * 0.8, sg.w * 0.66, 0.18), (0, 0, -sg.h / 2 - 0.06), "gdd", sg.joint,
              frame=f)


def hump(d):
    """Mächtiger Schulterbuckel mit heller Mähne – höchster Punkt des Tieres."""
    q = along(d, ("body",), 0.8)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("hump", (1.15, q["w"] * 0.8, 0.42), (-0.05, 0, q["h"] / 2 + 0.14), "g", q["joint"], frame=fr)
    d.box("hump2", (0.7, q["w"] * 0.56, 0.24), (0.0, 0, q["h"] / 2 + 0.42), "g", q["joint"], frame=fr)
    for k, (x, ln) in enumerate(((-0.35, 0.2), (0.0, 0.28), (0.32, 0.22))):
        d.box(f"mane{k}", (0.3, q["w"] * 0.36, ln), (x, 0, q["h"] / 2 + 0.5 + ln / 2 - 0.1), "gl", q["joint"],
              frame=fr)
    q2 = along(d, ("body",), 0.4)
    fr2 = Frame(q2["pos"], pitch(q2["a"]))
    d.box("backfur", (1.2, q2["w"] * 0.5, 0.1), (0, 0, q2["h"] / 2 + 0.05), "gl", q2["joint"], frame=fr2)


def leg_fur(d):
    for pre, up in (("", "LegUpper"), ("f", "FrontUpper")):
        for side, s in SIDES:
            mid = vlerp(d.anchors[f"{pre}hip_{side}"], d.anchors[f"{pre}knee_{side}"], 0.6)
            d.box(f"{pre}lfur{side}", (0.6, 0.48, 0.55), mid, "gd", f"{up}{side}")
            d.box(f"{pre}lfr{side}", (0.5, 0.5, 0.16), vadd(d.anchors[f"{pre}knee_{side}"], (0, 0, -0.02)), "gdd",
                  f"{up}{side}", lod=LOD_DETAIL)


def tail_tuft(d):
    tip = d.anchors["tail_tip"]
    d.box("tailtuft", (0.14, 0.16, 0.3), vadd(tip, (0, 0, -0.1)), "gdd", d.spine.last_tail_joint)


RECIPE = dict(
    id="WoollyRhino",
    plan="Ceratopsian",
    base_scale=0.9,              # etwas kleiner als der Rex (ca. 2 m Schulterhöhe, 3,5 m lang)
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-2.1, 0.95), (-1.98, 1.2), (-1.8, 1.4),                  # kurzer Schwanz
                 (-1.55, 1.5), (-0.5, 1.58), (0.5, 1.72), (1.25, 1.62),     # langer, tiefer Rumpf
                 (1.7, 1.2)],                                             # Hals fällt steil zum tiefen Kopf
            wh=[(0.1, 0.1), (0.17, 0.17), (0.26, 0.26),
                (1.3, 1.25), (1.45, 1.42), (1.4, 1.45),
                (1.0, 1.0)],
            n_tail=3, n_body=3, n_neck=1),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.82, stripes_on=("body",), scales_on=(), muscles_on=(),
        roles=dict(belly="gdd", belly_line="gd"),
    ),
    head=C(woolly_rhino_head, scale=1.05, tilt=-30, jaw_open=5),
    limbs=[
        C(quad_legs, stride=9,
          hip=(-1.15, 0.45, 1.15), shoulder=(0.9, 0.45, 1.22),
          hind=dict(scale=0.78, thick=1.35, thigh=0.85, shin=0.78, meta=0.5, knee=-20, ankle=22, foot="hoof",
                    toes=3),
          front=dict(scale=0.8, thick=1.3, thigh=0.85, shin=0.82, meta=0.5, knee=12, ankle=-10, foot="hoof",
                     toes=3)),
    ],
    features=[],
    extras=[fur_skirt, hump, leg_fur, tail_tuft],
)


def build():
    return assemble(RECIPE)
