"""Andrewsarchus mongoliensis – Riesen-Huftierräuber (Eozän der Mongolei, Eiszeit-Portal).
Formmerkmale: riesiger, langer und tiefer Schädel (fast halb so lang wie der Rumpf) mit langer, schwerer Schnauze,
Scheitelkamm, kleinen Augen weit hinten, kleinen spitzen Ohren und groben Kegelzähnen mit Fangzähnen; kurzer
dicker Hals mit Borstenmähne; langer, niedriger Wolfskörper mit geradem Rücken; Beine mit stumpfen Hufen statt
Krallen; mittellanger, dünner, hängender Schwanz. Fell: rostbraun mit dunklem Rückenstrich und heller Schnauze.
Unterschied zu den anderen Eiszeit-Säugern: mit Abstand der grösste, längste Schädel (Kopf dominiert die
Silhouette), Hufe; Daeodon hat ebenfalls Hufe + grossen Kopf, aber Buckel, Warzenlappen und sehr dünne Beine.
Bauplan Ceratopsian (kurzhalsiger Vierbeiner mit schwerem Kopf)."""
from lib import *


PAL = palette(
    (0.62, 0.38, 0.24),          # g  Rostbraun
    light=(0.76, 0.52, 0.36),    # gl Flanken, Wangen
    dark=(0.36, 0.20, 0.12),     # gd Rückenstrich, Scheitelkamm
    darker=(0.18, 0.10, 0.07),   # gdd Mähne, Augenhöhle, Hufe-Kranz
    belly=(0.90, 0.80, 0.64),    # b  helle Schnauzenunterseite, Bauch
    belly_dark=(0.58, 0.48, 0.38),   # bd Lippen, Hufe
    mouth=(0.80, 0.36, 0.38),
    eye=(0.98, 0.60, 0.12),
)


def long_skull(d, scale=1.1, tilt=-6.0, jaw_open=20.0):
    """Riesiger langer Schädel (kopf-lokal: Ursprung Kiefergelenk, ca. 2.3 lang)."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.9, at_offset=(-0.08, 0.0, -0.1),
                 head_pivot=(0.06, 0.0, 0.1))
    hk.box("cran", (0.95, 0.82, 0.66), (0.3, 0, 0.36), "g")
    hk.box("crest", (0.8, 0.12, 0.14), (0.25, 0, 0.75), "gd")
    hk.box("crestb", (0.25, 0.5, 0.18), (-0.1, 0, 0.62), "gd", stretch=False)
    hk.box("snout", (0.75, 0.62, 0.58), (1.1, 0, 0.3), "g")
    hk.box("snout2", (0.6, 0.54, 0.5), (1.75, 0, 0.26), "g")
    hk.box("tip", (0.26, 0.5, 0.46), (2.15, 0, 0.24), "g")
    hk.box("snouttop", (1.5, 0.3, 0.06), (1.45, 0, 0.6), "gd")
    hk.box("nose", (0.08, 0.3, 0.14), (2.3, 0, 0.34), "k")
    hk.box("roof", (2.0, 0.48, 0.05), (1.2, 0, 0.0), "p")
    for k in range(3):
        hk.box(f"bump{k}", (0.12, 0.12, 0.07), (1.15 + 0.35 * k, 0, 0.62), "gdd", lod=LOD_DETAIL, uniform=True)
    for side, s in SIDES:
        eye(hk, side, s, 0.55, 0.48, 0.412, 0.55)
        hk.box(f"brow{side}", (0.3, 0.14, 0.08), (0.55, 0.32 * s, 0.62), "gd", stretch=False)
        hk.box(f"cheek{side}", (0.5, 0.1, 0.4), (0.2, 0.45 * s, 0.24), "gl", stretch=False)
        hk.box(f"muzside{side}", (1.2, 0.05, 0.2), (1.6, 0.28 * s, 0.12), "b")
        hk.box(f"lip{side}", (1.9, 0.04, 0.06), (1.2, 0.27 * s, 0.0), "bd")
        hk.box(f"nos{side}", (0.08, 0.06, 0.06), (2.26, 0.12 * s, 0.4), "k", lod=LOD_DETAIL)
        # kleine spitze Ohren weit hinten
        hk.pyramid(f"ear{side}", (0.18, 0.08, 0.24), (-0.02, 0.33 * s, 0.76), "gd", rot_=roll(-25 * s))
        teeth_row(hk, f"ut{side}", 0.45, 1.95, 7, 0.24 * s, -0.02, r=0.06, len_scale=0.75)
        hk.pyramid(f"fang{side}", (0.1, 0.1, 0.32), (2.1, 0.2 * s, -0.12), "w", rot_=flip_down())
    hk.box("jaw", (2.1, 0.56, 0.22), (1.05, 0, -0.12), "g", jaw=True)
    hk.box("jawbot", (1.9, 0.44, 0.04), (1.0, 0, -0.24), "b", jaw=True)
    hk.box("jawin", (2.0, 0.46, 0.04), (1.05, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (1.2, 0.28, 0.06), (0.9, 0, 0.04), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.95, 0.04, 0.05), (1.07, 0.26 * s, 0.0), "bd", jaw=True)
        hk.pyramid(f"lfang{side}", (0.09, 0.09, 0.26), (1.98, 0.18 * s, 0.1), "w", jaw=True)
        teeth_row(hk, f"lt{side}", 0.55, 1.75, 5, 0.22 * s, 0.0, r=0.055, down=False, jaw=True, len_scale=0.65)
    hk.box("throat", (0.6, 0.6, 0.36), (-0.12, 0, -0.2), "b", j=hk.parent, stretch=False)
    return hk


def leg_shape(hind, front=None):
    """Formt die lib.leg()-Quader nach (Faktoren X vorne, Y quer, Z Länge)."""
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
    """Borstenmähne auf Hals und Widerrist (dunkle Spitzen) + kräftiger Nacken für den schweren Kopf."""
    pts = [(("neck",), 0.2), (("neck",), 0.6), (("neck",), 0.95), (("body",), 0.95), (("body",), 0.82)]
    for i, (kinds, u) in enumerate(pts):
        q = along(d, kinds, u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.02)))
        d.spike(f"bristle{i}", (0.24, 0.3), 0.32 - 0.03 * i, top, R(q["a"], (-0.5, 0, 1.0)), "gdd", q["joint"])
    for k, u in enumerate((0.3, 0.8)):
        q = along(d, ("neck",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"nmus{k}{side}", (0.4, 0.08, q["h"] * 0.7), (0, s * (q["w"] / 2 + 0.03), 0.02), "gl", q["joint"],
                  frame=fr)


def fur_body(d):
    """Fellmantel am Rumpf, dunkler Rückenstrich in der Mitte, hellerer Bauch."""
    for sg in d.spine.of("body"):
        d.box(f"furw{sg.idx}", (sg.L * 0.9, sg.w + 0.1, sg.h * 0.55), (0, 0, -0.06), "g", sg.joint, frame=sg.frame)
        d.box(f"dstr{sg.idx}", (sg.L * 0.9, 0.18, 0.05), (0, 0, sg.h / 2 + 0.06), "gdd", sg.joint, frame=sg.frame)


def hoof_rims(d):
    """Dunkler Kranz über jedem Huf (betont die Hufe gegenüber den Pfoten der Raubtiere)."""
    for pre, jn, key in (("f", "FrontFoot", "ffootpt"), ("", "Foot", "footpt")):
        for side, s in SIDES:
            F = d.anchors[f"{key}_{side}"]
            d.box(f"{pre}rim{side}", (0.42, 0.42, 0.08), vadd(F, (0.08, 0, 0.08)), "gdd", f"{jn}{side}")


RECIPE = dict(
    id="Andrewsarchus",
    plan="Ceratopsian",
    # ca. 3.5 m lang, 1.8 m Schulterhöhe – der Schädel allein über 80 cm
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=2, tail_len=1.5, body_len=2.7, neck_len=0.7, hip_x=-1.3,
                        back_z=2.75, body_rise=0.1, body_curve=1.0, body_arch=0.1, body_w=1.05, body_h=1.12,
                        tail_base=0.34, tail_end=0.12, tail_lift=-1.0, tail_bend=0.9, neck_angle=22,
                        neck_bend=-12, neck_w=0.95, neck_end=0.86),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.85,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(long_skull, scale=1.15, tilt=-6, jaw_open=12),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=1.08, thick=0.85, thigh=1.0, shin=1.05, meta=0.85, hip_a=18, knee=-50, ankle=40,
                    foot="hoof", toes=4),
          front=dict(scale=1.1, thick=0.9, thigh=0.95, shin=1.05, meta=0.5, hip_a=-8, knee=10, ankle=4,
                     foot="hoof", toes=4)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.78, 0.9, 1.0), thighD=(0.8, 0.88, 1.0)),
                      front=dict(thighU=(0.7, 0.9, 1.0), thighD=(0.82, 0.9, 1.0))),
            mane, fur_body, hoof_rims],
)


def build():
    return assemble(RECIPE)
