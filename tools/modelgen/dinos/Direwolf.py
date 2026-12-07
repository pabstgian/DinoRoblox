"""Direwolf dirus – Schreckenswolf (Pleistozän, Eiszeit-Portal).
Formmerkmale: langer, schmaler Wolfsschädel mit langer Schnauze, hohe spitze Stehohren, helle Lefzen und
zackige Raubtierzähne mit Fangzähnen; dicke Halskrause (Nackenfell) aus Fellblöcken; langer waagrechter Rücken
mit tiefer Brust und dunkler Sattel-Zeichnung, lange schlanke Läuferbeine mit Pfoten, langer buschiger Schwanz,
der hängt und zur Spitze hin dicker wird (dunkle Spitze). Fell: grau-braun mit cremeweissem Bauch.
Unterschied zu den anderen Eiszeit-Säugern: einziger mit Stehohren + Buschschwanz; Rücken waagrecht (Sabertooth fällt
nach hinten ab, DireBear/Daeodon haben Buckel). Bauplan Ceratopsian (kurzhalsiger Vierbeiner, Läufer)."""
from lib import *


PAL = palette(
    (0.56, 0.53, 0.49),          # g  Wolfsgrau
    light=(0.74, 0.71, 0.66),    # gl helle Halskrause, Flanken
    dark=(0.34, 0.31, 0.29),     # gd Sattel, Rückenstrich
    darker=(0.17, 0.15, 0.14),   # gdd Ohr- und Schwanzspitze, Augenhöhle
    belly=(0.93, 0.89, 0.80),    # b  cremeweiss: Bauch, Lefzen, Kehle
    belly_dark=(0.74, 0.70, 0.62),
    mouth=(0.78, 0.34, 0.38),
    eye=(0.96, 0.72, 0.16),
)


def wolf_head(d, scale=0.7, tilt=-4.0, jaw_open=18.0):
    """Langer Wolfsschädel (kopf-lokal: Ursprung Kiefergelenk, X vorne, Z oben)."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=1.0, at_offset=(-0.05, 0.0, -0.1),
                 head_pivot=(0.05, 0.0, 0.1))
    hk.box("cran", (0.78, 0.8, 0.6), (0.26, 0, 0.36), "g")
    hk.box("cranhi", (0.5, 0.58, 0.12), (0.22, 0, 0.71), "g")
    hk.box("crantop", (0.42, 0.26, 0.05), (0.22, 0, 0.78), "gd")
    hk.box("muzzle", (0.6, 0.52, 0.38), (0.88, 0, 0.24), "g")
    hk.box("muzzle2", (0.52, 0.4, 0.3), (1.4, 0, 0.2), "g")
    hk.box("bridge", (0.95, 0.24, 0.06), (1.12, 0, 0.41), "gd")
    hk.box("nose", (0.12, 0.26, 0.16), (1.68, 0, 0.3), "k")
    hk.box("roof", (1.45, 0.4, 0.05), (0.95, 0, 0.0), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.6, 0.47, 0.402, 0.68)
        hk.box(f"brow{side}", (0.26, 0.14, 0.07), (0.6, 0.3 * s, 0.6), "gd", stretch=False)
        hk.box(f"cheekw{side}", (0.95, 0.05, 0.2), (1.1, 0.24 * s, 0.11), "b")
        hk.box(f"lip{side}", (1.25, 0.04, 0.06), (1.02, 0.22 * s, 0.0), "bd")
        hk.box(f"ruff{side}", (0.4, 0.12, 0.46), (0.0, 0.44 * s, 0.26), "gl", stretch=False)
        hk.box(f"ruffd{side}", (0.2, 0.06, 0.32), (-0.14, 0.5 * s, 0.2), "gd", stretch=False, lod=LOD_DETAIL)
        # hohe spitze Stehohren
        hk.pyramid(f"ear{side}", (0.26, 0.12, 0.46), (0.06, 0.27 * s, 0.98), "g", rot_=roll(-14 * s))
        hk.box(f"earin{side}", (0.03, 0.08, 0.2), (0.12, 0.27 * s, 0.9), "p", stretch=False, lod=LOD_DETAIL)
        hk.pyramid(f"eartip{side}", (0.12, 0.07, 0.14), (0.06, 0.3 * s, 1.17), "gdd", rot_=roll(-14 * s))
        teeth_row(hk, f"ut{side}", 0.55, 1.4, 5, 0.19 * s, -0.01, r=0.05, len_scale=0.55)
        hk.pyramid(f"fang{side}", (0.07, 0.07, 0.2), (1.56, 0.15 * s, -0.08), "w", rot_=flip_down())
    hk.box("jaw", (1.5, 0.42, 0.16), (0.78, 0, -0.09), "g", jaw=True)
    hk.box("jawbot", (1.3, 0.32, 0.04), (0.72, 0, -0.18), "b", jaw=True)
    hk.box("jawin", (1.4, 0.36, 0.04), (0.8, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (0.9, 0.22, 0.05), (0.75, 0, 0.035), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.35, 0.04, 0.05), (0.82, 0.2 * s, 0.0), "bd", jaw=True)
        hk.pyramid(f"lfang{side}", (0.06, 0.06, 0.16), (1.42, 0.14 * s, 0.07), "w", jaw=True)
        teeth_row(hk, f"lt{side}", 0.6, 1.25, 4, 0.17 * s, 0.0, r=0.045, down=False, jaw=True, len_scale=0.5)
    hk.box("throat", (0.5, 0.5, 0.32), (-0.1, 0, -0.16), "b", j=hk.parent, stretch=False)
    return hk


def leg_shape(hind, front=None):
    """Formt die lib.leg()-Quader nach (Faktoren X vorne, Y quer, Z Länge) – schlanke Läuferbeine."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee", "meta"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def mane(d):
    """Halskrause: dicke Fellblöcke rund um den Hals (oben dunkel, seitlich hell, Kehle cremeweiss)."""
    for k, u in enumerate((0.25, 0.75)):
        q = along(d, ("neck",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        w, h = q["w"], q["h"]
        d.box(f"manet{k}", (0.46, w * 0.8, 0.26), (0, 0, h / 2 + 0.1), "gd", q["joint"], frame=fr)
        d.box(f"maneb{k}", (0.42, w * 0.8, 0.18), (0.02, 0, -h / 2 - 0.06), "b", q["joint"], frame=fr)
        for side, s in SIDES:
            d.box(f"manes{k}{side}", (0.46, 0.2, h * 1.15), (0, s * (w / 2 + 0.08), 0.02), "gl", q["joint"], frame=fr)
    q = along(d, ("body",), 0.97)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("manecol", (0.3, q["w"] + 0.22, q["h"] * 0.85), (0, 0, 0.05), "gl", q["joint"], frame=fr)


def saddle(d):
    """Dunkler Sattel über dem Rücken + tiefe helle Brust."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"sad{sg.idx}{side}", (sg.L * 0.86, 0.04, sg.h * 0.3), (0, s * (sg.w / 2 + 0.01), sg.h * 0.3),
                  "gd", sg.joint, frame=sg.frame)
    q = along(d, ("body",), 0.82)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("chest", (0.7, q["w"] * 0.75, 0.3), (0.0, 0, -q["h"] / 2 - 0.1), "b", q["joint"], frame=fr)


def bushy_tail(d):
    """Buschiger Schwanz: Fellmantel je Segment (oben dunkel, unten hell), dunkle Spitze."""
    for sg in d.spine.of("tail"):
        w, h = sg.w, sg.h
        d.box(f"tfur{sg.idx}", (sg.L * 0.9, w + 0.12, h + 0.1), (0, 0, 0), "g", sg.joint, frame=sg.frame)
        d.box(f"tfurb{sg.idx}", (sg.L * 0.8, w * 0.8, 0.08), (0, 0, -h / 2 - 0.08), "gl", sg.joint, frame=sg.frame)
    tip = d.spine.of("tail")[0]
    d.box("ttip", (0.34, tip.w + 0.14, tip.h + 0.12), (-tip.L * 0.4, 0, 0), "gdd", tip.joint, frame=tip.frame)


RECIPE = dict(
    id="Direwolf",
    plan="Ceratopsian",
    # ca. 1.7 m lang, 0.8 m Schulterhöhe: klein gegenüber dem Rex
    base_scale=0.7,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=2, tail_len=1.65, body_len=2.6, neck_len=0.85, hip_x=-1.2,
                        back_z=3.0, body_rise=0.12, body_curve=1.0, body_arch=0.06, body_w=0.86, body_h=0.98,
                        tail_base=0.28, tail_end=0.36, tail_lift=-1.0, tail_bend=0.8, neck_angle=46,
                        neck_bend=-16, neck_w=0.74, neck_end=0.6),
        tail_joints=3, belly_from=4, hip_u=0.16, shoulder_u=0.84,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(wolf_head, scale=0.8, tilt=-4, jaw_open=18),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=1.18, thick=0.72, thigh=1.0, shin=1.1, meta=1.0, hip_a=22, knee=-62, ankle=50, foot="claw",
                    toes=4, toe_spread=1.0, foot_len=0.85),
          front=dict(scale=1.2, thick=0.76, thigh=0.95, shin=1.1, meta=0.55, hip_a=-10, knee=12, ankle=10,
                     foot="claw", toes=4, foot_len=0.85)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.8, 0.9, 1.0), thighD=(0.8, 0.85, 1.0)),
                      front=dict(thighU=(0.7, 0.9, 1.0), thighD=(0.8, 0.9, 1.0))),
            mane, saddle, bushy_tail],
)


def build():
    return assemble(RECIPE)
