"""Paraceratherium – Riesen-Nashorn ohne Horn (Oligozän, ca. 34 bis 23 Mio. Jahre). Seltenheit Legendär.
Eines der grössten Landsäugetiere: über 5 m Schulterhöhe, gewaltig und schwer gebaut.

Formmerkmale (Silhouette sofort lesbar, "klotzig" nach Designer-Wunsch):
- massiger, tiefer und breiter Rumpf mit Schulterbuckel, Wamme, hängendem Bauch und breitem Hinterteil
- sehr dicke Säulenbeine mit Hautwülsten an Knie und Fessel, breite Dreizehen-Füsse
- langer, aber dicker schräg aufragender Hals mit Hautfalten und Nackenleiste
- grosser, schwerer Nashornschädel OHNE Horn: glatter Nasenrücken, überhängende Greif-Oberlippe mit kurzem
  Rüsselansatz, zwei nach unten zeigende Stosszahn-Schneidezähne, kleine Ohren
- glatte, faltige graue Haut (keine Wolle): Hautfalten an Schulter, Hüfte, Hals und Knien
- kurzer Schwanz mit Quaste
Unterscheidung: Mammut = Fell, Rüssel, Stosszähne, kurzer Hals; WoollyRhino = tief, wollig, zwei Hörner, Kopf unten;
Chalicotherium = Pferdekopf, Krallen, abfallender Rücken. Paraceratherium ist das grösste Tier im Portal.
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
    """Grosser, schwerer Nashornkopf ohne Horn: hoher Schädel mit Hinterhauptskamm, tiefe breite Schnauze,
    überhängende Greif-Oberlippe mit kurzem Rüsselansatz, Stosszahn-Schneidezähne, kleine runde Ohren."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, at_offset=(-0.05, 0.0, -0.2),
                 head_pivot=(0.0, 0.0, 0.2))
    hk.box("cran", (0.95, 0.88, 0.82), (0.15, 0, 0.36), "g")
    hk.box("crantop", (0.6, 0.56, 0.08), (0.22, 0, 0.79), "gd")
    hk.box("occ", (0.36, 0.8, 0.78), (-0.24, 0, 0.44), "g")
    hk.box("occtop", (0.3, 0.66, 0.12), (-0.24, 0, 0.86), "gd")      # Hinterhauptskamm (Sattelprofil)
    hk.box("snout", (1.0, 0.74, 0.62), (0.98, 0, 0.27), "g")
    hk.box("nasal", (0.82, 0.5, 0.1), (0.98, 0, 0.6), "gl")          # glatter Nasenrücken - kein Horn
    hk.box("nasaltip", (0.24, 0.4, 0.1), (1.42, 0, 0.56), "gd")
    hk.box("lip", (0.4, 0.7, 0.5), (1.6, 0, 0.18), "g")              # Greif-Oberlippe hängt über
    hk.box("liptop", (0.3, 0.5, 0.1), (1.6, 0, 0.46), "gl", lod=LOD_DETAIL)
    hk.box("trunk", (0.26, 0.5, 0.4), (1.86, 0, 0.02), "gd", rot_=pitch(-25))   # kurzer Rüsselansatz
    hk.box("trunktip", (0.14, 0.4, 0.2), (1.95, 0, -0.18), "gdd", rot_=pitch(-40))
    hk.box("roof", (1.3, 0.5, 0.05), (0.95, 0, -0.02), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.48, 0.5, 0.425, size=0.6)
        hk.box(f"brow{side}", (0.34, 0.1, 0.1), (0.46, 0.4 * s, 0.64), "gd")
        hk.box(f"cheek{side}", (0.6, 0.08, 0.38), (0.12, 0.45 * s, 0.18), "gd")
        hk.box(f"fold{side}", (0.06, 0.05, 0.4), (0.74, 0.37 * s, 0.26), "gdd", lod=LOD_DETAIL)
        hk.box(f"nos{side}", (0.12, 0.08, 0.1), (1.78, 0.2 * s, 0.24), "k")
        hk.box(f"lipl{side}", (1.0, 0.05, 0.06), (1.0, 0.36 * s, 0.0), "bd")
        hk.box(f"lipside{side}", (0.36, 0.06, 0.3), (1.6, 0.36 * s, 0.12), "gd", lod=LOD_DETAIL)
        # Stosszahn-Schneidezahn (zeigt nach unten-vorne)
        hk.pyramid(f"inc{side}", (0.12, 0.12, 0.34), (1.5, 0.22 * s, -0.12), "w", rot_=rot(pitch(-20), flip_down()))
        # kleine runde Ohren seitlich am Hinterkopf
        hk.box(f"ear{side}", (0.2, 0.12, 0.24), (-0.18, 0.46 * s, 0.82), "g", rot_=roll(-35 * s))
        hk.box(f"earin{side}", (0.1, 0.05, 0.14), (-0.12, 0.47 * s, 0.84), "p", rot_=roll(-35 * s), lod=LOD_DETAIL)
    hk.box("jaw", (1.4, 0.66, 0.28), (0.74, 0, -0.14), "g", jaw=True)
    hk.box("jawbot", (1.2, 0.5, 0.05), (0.7, 0, -0.29), "b", jaw=True)
    hk.box("jawin", (1.2, 0.5, 0.04), (0.8, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.7, 0.3, 0.05), (0.74, 0, 0.035), "p", jaw=True)
    hk.box("chin", (0.26, 0.5, 0.22), (1.42, 0, -0.1), "g", jaw=True)
    hk.box("jowl", (0.5, 0.7, 0.2), (0.15, 0, -0.26), "gd", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.1, 0.05, 0.06), (0.85, 0.32 * s, 0.0), "bd", jaw=True)
        hk.pyramid(f"linc{side}", (0.07, 0.07, 0.13), (1.48, 0.12 * s, 0.04), "w", jaw=True, lod=LOD_DETAIL)
    hk.box("throat", (0.6, 0.66, 0.42), (-0.12, 0, -0.22), "b", j=hk.parent)
    hk.set_anchor("skull_top", (0.2, 0, 0.84))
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
    """Dicke Hautwülste an Knie und Fessel (Säulenbeine)."""
    for pre, low in (("", "LegLower"), ("f", "FrontLower")):
        for side, s in SIDES:
            K = d.anchors[f"{pre}knee_{side}"]
            A = d.anchors[f"{pre}ankle_{side}"]
            d.box(f"{pre}kw{side}", (0.92, 0.88, 0.12), vadd(K, (0, 0, -0.2)), "gd", f"{low}{side}")
            d.box(f"{pre}aw{side}", (0.86, 0.84, 0.1), vadd(A, (0, 0, 0.14)), "gd", f"{low}{side}", lod=LOD_DETAIL)
            d.box(f"{pre}cuff{side}", (0.98, 0.96, 0.14), vadd(A, (0.02, 0, -0.08)), "gdd", f"{low}{side}")


def bulk(d):
    """Massiger Rumpf: Schulterbuckel, Brust/Wamme, hängender Bauch, breites Hinterteil, Schenkelmuskeln."""
    q = along(d, ("body",), 0.82)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("brisket", (0.8, q["w"] * 0.7, 0.4), (0.55, 0, -q["h"] / 2 - 0.05), "b", q["joint"], frame=fr)
    d.box("chest", (0.5, q["w"] * 0.8, q["h"] * 0.7), (q["w"] * 0.36, 0, -0.1), "g", q["joint"], frame=fr)
    qm = along(d, ("body",), 0.45)
    fm = Frame(qm["pos"], pitch(qm["a"]))
    d.box("bellysag", (1.9, qm["w"] * 0.8, 0.3), (0, 0, -qm["h"] / 2 - 0.08), "b", qm["joint"], frame=fm)
    qr = along(d, ("body",), 0.04)
    fb = Frame(qr["pos"], pitch(qr["a"]))
    d.box("rump", (0.5, qr["w"] * 0.92, qr["h"] * 0.85), (-0.2, 0, 0.0), "g", qr["joint"], frame=fb)
    d.box("rumptop", (0.6, qr["w"] * 0.5, 0.1), (0.0, 0, qr["h"] * 0.44), "gd", qr["joint"], frame=fb)
    for side, s in SIDES:
        # dicke Schulter- und Schenkelmuskeln seitlich
        d.box(f"shmus{side}", (1.0, 0.12, q["h"] * 0.55), (0.05, s * (q["w"] / 2 + 0.03), -0.1), "gl", q["joint"],
              frame=fr)
        d.box(f"hmus{side}", (1.1, 0.12, qr["h"] * 0.55), (0.35, s * (qr["w"] / 2 + 0.03), -0.05), "gl",
              qr["joint"], frame=fb)


def tail_tuft(d):
    tip = d.anchors["tail_tip"]
    d.box("tailtuft", (0.2, 0.24, 0.4), vadd(tip, (0, 0, -0.12)), "gdd", d.spine.last_tail_joint)


RECIPE = dict(
    id="Paraceratherium",
    plan="Sauropod",
    base_scale=1.4,              # Legendärer Riese: höher als das Mammut (Kopf ca. 7 m)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=3, tail_len=0.85, body_len=3.3, neck_len=2.3, hip_x=-1.6,
                        back_z=3.95, body_rise=0.3, body_curve=1.0, body_arch=0.22, body_w=2.75, body_h=2.45,
                        tail_base=0.36, tail_end=0.12, tail_lift=-0.7, tail_bend=1.0, neck_angle=44, neck_bend=-4,
                        neck_w=1.65, neck_end=1.2, neck_flat=1.1),
        tail_joints=3, neck_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.84,
        stripes_on=("body",), scales_on=(), muscles_on=(),
    ),
    head=C(indricothere_head, scale=1.3, tilt=-16, jaw_open=4),
    limbs=[
        C(quad_legs, stride=7,
          hip=(-1.15, 0.95, 3.55), shoulder=(1.3, 0.97, 3.75),
          hind=dict(scale=1.6, thick=1.2, thigh=1.1, shin=1.05, meta=0.5, knee=-8, ankle=8, foot="pillar",
                    toes=3),
          front=dict(scale=1.6, thick=1.2, thigh=1.15, shin=1.1, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.85, 1.05, 1.15), shin=(1.1, 1.15, 1.0), meta=(1.25, 1.25, 1.0)),
                      front=dict(thighU=(0.8, 1.05, 1.15), shin=(1.1, 1.15, 1.0), meta=(1.25, 1.25, 1.0))),
            bulk, skin_folds, knee_wrinkles, tail_tuft],
)


def build():
    return assemble(RECIPE)
