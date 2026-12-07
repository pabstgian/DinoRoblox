"""Paraceratherium – Riesen-Nashorn ohne Horn (Oligozän, ca. 34 bis 23 Mio. Jahre). Seltenheit Legendär.
Eines der grössten Landsäugetiere: giraffenhoch, Kopf bis rund 7 m über dem Boden.

Formmerkmale (Silhouette sofort lesbar):
- sehr lange, schlanke Säulenbeine (Vorderbeine länger), Rumpf hoch über dem Boden, Rücken fast waagrecht
- langer, schräg aufragender Hals, der den Kopf weit über den Rücken hebt
- langer, flacher Nashornschädel OHNE Horn: glatter Nasenrücken, überhängende Greif-Oberlippe,
  zwei nach unten zeigende Stosszahn-Schneidezähne, röhrenförmige aufrechte Ohren
- glatte, faltige graue Haut (keine Wolle): Hautfalten an Schulter, Hüfte, Hals und Knien
- dünner Schwanz mit Quaste
Unterscheidung: Mammut = Fell, Rüssel, Stosszähne, kurzer Hals; Coelodonta = tief, wollig, zwei Hörner, Kopf unten;
Chalicotherium = Pferdekopf, Krallen, abfallender Rücken. Paraceratherium ist das höchste Tier im Portal.
Bauplan Sauropod (Langhals-Vierbeiner, Animation passt am besten).
"""
from lib import *


PAL = palette(
    (0.60, 0.55, 0.47),          # g  sandgraue Haut
    light=(0.74, 0.69, 0.60),    # gl helle Hautflächen
    dark=(0.42, 0.37, 0.31),     # gd Hautfalten
    darker=(0.27, 0.23, 0.19),   # gdd tiefe Falten, Quaste, Hufe
    belly=(0.84, 0.80, 0.71),    # b  heller Bauch
    belly_dark=(0.68, 0.63, 0.54),
    mouth=(0.80, 0.46, 0.46),
    eye=(0.55, 0.33, 0.13),
)


def leg_shape(hind, front=None):
    """Formt die Bein-Quader aus lib.leg() zu schlanken Säulen."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee", "meta"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def indricothere_head(d, scale=1.0, tilt=-8.0, jaw_open=8.0):
    """Langer, flacher Nashornkopf ohne Horn mit Greiflippe, Stosszahn-Schneidezähnen und Röhrenohren."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, at_offset=(-0.05, 0.0, -0.18),
                 head_pivot=(0.0, 0.0, 0.18))
    hk.box("cran", (0.85, 0.72, 0.66), (0.2, 0, 0.32), "g")
    hk.box("crantop", (0.5, 0.44, 0.07), (0.3, 0, 0.67), "gd")
    hk.box("occ", (0.3, 0.6, 0.62), (-0.18, 0, 0.5), "g")
    hk.box("occtop", (0.26, 0.5, 0.1), (-0.16, 0, 0.84), "gd")      # hoher Hinterhauptskamm (Sattelprofil)
    hk.box("snout", (0.95, 0.58, 0.46), (1.02, 0, 0.24), "g")
    hk.box("nasal", (0.75, 0.38, 0.1), (1.0, 0, 0.48), "gl")      # glatter Nasenrücken - kein Horn
    hk.box("nasaltip", (0.2, 0.3, 0.08), (1.42, 0, 0.47), "gd")
    hk.box("lip", (0.32, 0.52, 0.36), (1.56, 0, 0.1), "g")            # Greif-Oberlippe hängt über
    hk.box("liptip", (0.16, 0.34, 0.26), (1.74, 0, -0.04), "gd")
    hk.box("roof", (1.25, 0.4, 0.05), (0.95, 0, -0.02), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.5, 0.44, 0.365, size=0.62)
        hk.box(f"brow{side}", (0.3, 0.08, 0.08), (0.46, 0.3 * s, 0.56), "gd", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.5, 0.06, 0.3), (0.15, 0.38 * s, 0.16), "gd")
        hk.box(f"fold{side}", (0.06, 0.04, 0.3), (0.72, 0.26 * s, 0.24), "gdd", lod=LOD_DETAIL)
        hk.box(f"nos{side}", (0.12, 0.06, 0.08), (1.6, 0.2 * s, 0.24), "k")
        hk.box(f"lipl{side}", (1.0, 0.04, 0.05), (0.95, 0.24 * s, 0.0), "bd")
        # Stosszahn-Schneidezahn (zeigt nach unten-vorne)
        hk.pyramid(f"inc{side}", (0.1, 0.1, 0.32), (1.44, 0.16 * s, -0.12), "w", rot_=rot(pitch(-20), flip_down()))
        # Röhrenohr, leicht nach aussen gekippt
        hk.box(f"ear{side}", (0.18, 0.14, 0.26), (-0.05, 0.3 * s, 0.86), "g", rot_=roll(-30 * s))
        hk.box(f"earin{side}", (0.06, 0.05, 0.14), (0.04, 0.31 * s, 0.9), "p", rot_=roll(-30 * s), lod=LOD_DETAIL)
        hk.box(f"eartip{side}", (0.12, 0.1, 0.06), (-0.05, 0.37 * s, 0.98), "gdd", rot_=roll(-30 * s),
               lod=LOD_DETAIL)
    hk.box("jaw", (1.3, 0.46, 0.2), (0.75, 0, -0.1), "g", jaw=True)
    hk.box("jawbot", (1.1, 0.34, 0.04), (0.7, 0, -0.215), "b", jaw=True)
    hk.box("jawin", (1.2, 0.38, 0.04), (0.78, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.7, 0.22, 0.05), (0.72, 0, 0.035), "p", jaw=True)
    hk.box("chin", (0.22, 0.36, 0.16), (1.38, 0, -0.08), "g", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.1, 0.04, 0.05), (0.8, 0.22 * s, 0.0), "bd", jaw=True)
        hk.pyramid(f"linc{side}", (0.06, 0.06, 0.12), (1.44, 0.1 * s, 0.04), "w", jaw=True, lod=LOD_DETAIL)
    hk.box("throat", (0.5, 0.44, 0.3), (-0.1, 0, -0.18), "b", j=hk.parent)
    hk.set_anchor("skull_top", (0.2, 0, 0.7))
    return hk


def skin_folds(d):
    """Nashorn-Hautfalten: Schulter- und Hüftfalte als dunkle Bänder, Halsringe, Rückenleiste."""
    for name, u in (("sfold", 0.8), ("hfold", 0.12)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"{name}{side}", (0.1, 0.05, q["h"] * 0.9), (0, s * (q["w"] / 2 + 0.02), -0.02), "gdd", q["joint"],
                  frame=fr)
            d.box(f"{name}p{side}", (0.5, 0.05, q["h"] * 0.55), (0.3 if u > 0.5 else -0.3, s * (q["w"] / 2 + 0.015),
                  0.05), "gd", q["joint"], frame=fr)
    for sg in d.spine.of("neck"):
        for side, s in SIDES:
            d.box(f"nfold{sg.idx}{side}", (0.06, 0.04, sg.h * 0.8), (sg.L * 0.25, s * (sg.w / 2 + 0.01), 0), "gd",
                  sg.joint, frame=sg.frame, lod=LOD_DETAIL)
        d.box(f"nmane{sg.idx}", (sg.L * 0.9, sg.w * 0.3, 0.08), (0, 0, sg.h / 2 + 0.04), "gd", sg.joint,
              frame=sg.frame)
    q = along(d, ("body",), 0.86)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("withers", (0.9, q["w"] * 0.6, 0.22), (0, 0, q["h"] / 2 + 0.06), "g", q["joint"], frame=fr)


def knee_wrinkles(d):
    for pre, low in (("", "LegLower"), ("f", "FrontLower")):
        for side, s in SIDES:
            K = d.anchors[f"{pre}knee_{side}"]
            A = d.anchors[f"{pre}ankle_{side}"]
            d.box(f"{pre}kw{side}", (0.36, 0.38, 0.08), vadd(K, (0, 0, -0.16)), "gd", f"{low}{side}")
            d.box(f"{pre}aw{side}", (0.34, 0.36, 0.07), vadd(A, (0, 0, 0.1)), "gd", f"{low}{side}", lod=LOD_DETAIL)


def tail_tuft(d):
    tip = d.anchors["tail_tip"]
    d.box("tailtuft", (0.14, 0.16, 0.32), vadd(tip, (0, 0, -0.1)), "gdd", d.spine.last_tail_joint)


RECIPE = dict(
    id="Paraceratherium",
    plan="Sauropod",
    base_scale=1.4,              # Legendärer Riese: höher als das Mammut (Kopf ca. 7 m)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=3, tail_len=1.0, body_len=2.7, neck_len=2.8, hip_x=-1.25,
                        back_z=3.45, body_rise=0.25, body_curve=1.0, body_arch=0.12, body_w=1.45, body_h=1.6,
                        tail_base=0.24, tail_end=0.08, tail_lift=-0.85, tail_bend=1.0, neck_angle=64, neck_bend=-9,
                        neck_w=1.05, neck_end=0.62),
        tail_joints=3, neck_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.84,
        stripes_on=("body",), scales_on=(), muscles_on=(),
    ),
    head=C(indricothere_head, scale=1.15, tilt=-14, jaw_open=4),
    limbs=[
        C(quad_legs, stride=8,
          hip=(-1.0, 0.45, 2.95), shoulder=(1.05, 0.45, 3.2),
          hind=dict(scale=1.4, thick=0.82, thigh=1.05, shin=1.08, meta=0.55, knee=-8, ankle=8, foot="pillar",
                    toes=3),
          front=dict(scale=1.55, thick=0.76, thigh=1.0, shin=1.05, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.62, 1.0, 1.25), thighD=(0.72, 1.0, 1.0), knee=(0.6, 1.0, 1.0)),
                      front=dict(thighU=(0.6, 1.0, 1.25), thighD=(0.7, 1.0, 1.0), knee=(0.6, 1.0, 1.0))),
            skin_folds, knee_wrinkles, tail_tuft],
)


def build():
    return assemble(RECIPE)
