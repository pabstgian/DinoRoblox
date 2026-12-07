"""Daeodon shoshonensis – "Höllenschwein" (Entelodont, Miozän Nordamerikas, Eiszeit-Portal).
Formmerkmale: riesiger, langer, tief hängender Kopf mit knöchernen Warzenhöckern: grosse Wangenlappen unter den
Augen und zwei Paar Knochenzapfen unter dem Unterkiefer, Schweine-Rüsselscheibe vorne, kräftige Eck- und
Schneidezähne; mächtiger hoher Schulterbuckel mit Borstenkamm, Rücken fällt steil zur schmalen Hüfte ab;
lange, sehr schlanke Beine mit Zwei-Zehen-Hufen; kurzer dünner Schwanz mit Quaste. Fell: dunkles Schiefergrau
mit rötlichen Warzen.
Unterschied zu den anderen Eiszeit-Säugern: einzige mit Warzenlappen am Kopf + dünnen Stelzenbeinen mit
Spalthufen; Kopf hängt tiefer als der Buckel (DireBear: kleiner runder Kopf, dicke Beine; Andrewsarchus:
gerader Rücken). Bauplan Ceratopsian (Vierbeiner mit schwerem, gesenktem Kopf)."""
from lib import *


PAL = palette(
    (0.36, 0.34, 0.37),          # g  Schiefergrau
    light=(0.52, 0.49, 0.52),    # gl Flanken, Buckel-Seiten
    dark=(0.22, 0.20, 0.23),     # gd Rückenstrich, Beine
    darker=(0.11, 0.10, 0.12),   # gdd Borsten, Augenhöhle, Hufe-Kranz
    belly=(0.70, 0.62, 0.58),    # b  Bauch, Kehle
    belly_dark=(0.72, 0.42, 0.36),   # bd Warzen, Lippen, Hufe (rötlich)
    mouth=(0.86, 0.48, 0.50),
    eye=(0.92, 0.30, 0.12),
)


def hell_pig_head(d, scale=1.05, tilt=-14.0, jaw_open=16.0):
    """Langer Entelodonten-Kopf mit Warzenlappen (kopf-lokal: Ursprung Kiefergelenk, ca. 2.1 lang)."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.9, at_offset=(-0.08, 0.0, -0.1),
                 head_pivot=(0.06, 0.0, 0.1))
    hk.box("cran", (0.85, 0.7, 0.62), (0.28, 0, 0.36), "g")
    hk.box("crest", (0.7, 0.1, 0.12), (0.2, 0, 0.72), "gd")
    hk.box("snout", (0.8, 0.5, 0.44), (1.08, 0, 0.24), "g")
    hk.box("snout2", (0.5, 0.44, 0.38), (1.68, 0, 0.21), "g")
    hk.box("snouttop", (1.2, 0.26, 0.06), (1.35, 0, 0.45), "gd")
    # Rüsselscheibe
    hk.box("disc", (0.1, 0.46, 0.4), (1.97, 0, 0.24), "bd")
    hk.box("roof", (1.8, 0.42, 0.05), (1.05, 0, 0.0), "p")
    for side, s in SIDES:
        hk.box(f"nos{side}", (0.04, 0.1, 0.1), (2.02, 0.1 * s, 0.26), "k")
        eye(hk, side, s, 0.6, 0.5, 0.352, 0.55)
        hk.box(f"brow{side}", (0.28, 0.12, 0.08), (0.6, 0.28 * s, 0.64), "gd", stretch=False)
        hk.box(f"lip{side}", (1.7, 0.04, 0.06), (1.1, 0.23 * s, 0.0), "bd")
        # Wangenlappen unter den Augen: grosser, hängender Knochenflügel + Warzen
        hk.box(f"flange{side}", (0.46, 0.2, 0.5), (0.5, 0.42 * s, 0.08), "gl", stretch=False)
        hk.box(f"flangeb{side}", (0.3, 0.16, 0.18), (0.5, 0.46 * s, -0.22), "gl", stretch=False)
        hk.box(f"wart{side}", (0.16, 0.08, 0.16), (0.52, 0.535 * s, 0.1), "bd", stretch=False)
        hk.box(f"wart2{side}", (0.12, 0.08, 0.12), (0.5, 0.52 * s, -0.22), "bd", stretch=False, lod=LOD_DETAIL)
        # Warzen auf der Schnauze
        hk.box(f"swart{side}", (0.14, 0.08, 0.12), (1.3, 0.26 * s, 0.3), "bd", lod=LOD_DETAIL, uniform=True)
        hk.pyramid(f"ear{side}", (0.2, 0.08, 0.24), (-0.02, 0.28 * s, 0.74), "g", rot_=roll(-30 * s))
        hk.pyramid(f"can{side}", (0.1, 0.1, 0.3), (1.78, 0.2 * s, -0.12), "w", rot_=flip_down())
        teeth_row(hk, f"ut{side}", 0.5, 1.55, 5, 0.2 * s, -0.02, r=0.055, len_scale=0.5)
    for t in range(4):
        hk.box(f"inc{t}", (0.06, 0.06, 0.09), (1.94, -0.12 + 0.08 * t, -0.04), "w", uniform=True, lod=LOD_DETAIL)
    hk.box("jaw", (1.9, 0.48, 0.22), (0.95, 0, -0.12), "g", jaw=True)
    hk.box("jawbot", (1.6, 0.36, 0.04), (0.9, 0, -0.24), "b", jaw=True)
    hk.box("jawin", (1.8, 0.4, 0.04), (0.98, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (1.0, 0.24, 0.06), (0.85, 0, 0.04), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.75, 0.04, 0.05), (1.0, 0.22 * s, 0.0), "bd", jaw=True)
        hk.pyramid(f"lcan{side}", (0.09, 0.09, 0.26), (1.7, 0.18 * s, 0.1), "w", jaw=True)
        # zwei Paar Knochenzapfen unter dem Unterkiefer (die "Warzen" des Höllenschweins)
        hk.box(f"jknob{side}", (0.2, 0.14, 0.26), (0.42, 0.2 * s, -0.34), "gl", jaw=True, stretch=False)
        hk.box(f"jknobw{side}", (0.14, 0.1, 0.08), (0.42, 0.2 * s, -0.48), "bd", jaw=True, stretch=False)
        hk.box(f"jknob2{side}", (0.16, 0.12, 0.2), (1.25, 0.16 * s, -0.3), "gl", jaw=True)
    hk.box("throat", (0.6, 0.56, 0.34), (-0.12, 0, -0.2), "b", j=hk.parent, stretch=False)
    return hk


def leg_shape(hind, front=None):
    """Formt die lib.leg()-Quader nach (Faktoren X vorne, Y quer, Z Länge) – Stelzenbeine."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee", "meta"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def hump(d):
    """Hoher Schulterbuckel + Borstenkamm (Pyramiden) vom Nacken bis zur Rückenmitte."""
    q = along(d, ("body",), 0.78)
    fr = Frame(q["pos"], pitch(q["a"]))
    w, h = q["w"], q["h"]
    d.box("hump0", (1.2, w * 0.86, 0.36), (0, 0, h / 2 + 0.12), "g", q["joint"], frame=fr)
    d.box("hump1", (0.7, w * 0.6, 0.24), (0.1, 0, h / 2 + 0.4), "g", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"humps{side}", (1.0, 0.08, h * 0.6), (0.0, s * (w / 2 + 0.03), h * 0.2), "gl", q["joint"], frame=fr)
    # Borstenkamm: (Abschnitt, u, Länge, Höhe über dem Rücken = Oberkante des Buckels an dieser Stelle)
    for i, (kinds, u, ln, extra) in enumerate(((("body",), 0.42, 0.18, 0.0), (("body",), 0.58, 0.24, 0.28),
                                               (("body",), 0.7, 0.3, 0.5), (("body",), 0.84, 0.3, 0.5),
                                               (("body",), 0.97, 0.24, 0.28), (("neck",), 0.5, 0.2, 0.0))):
        q = along(d, kinds, u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + extra - 0.03)))
        d.spike(f"bristle{i}", (0.14, 0.26), ln, top, R(q["a"], (-0.45, 0, 1.0)), "gdd", q["joint"])
    for sg in d.spine.of("body"):
        d.box(f"furw{sg.idx}", (sg.L * 0.9, sg.w + 0.08, sg.h * 0.5), (0, 0, -0.08), "g", sg.joint, frame=sg.frame)


def tufted_tail(d):
    tip = d.spine.of("tail")[0]
    d.box("tuft", (0.3, 0.2, 0.22), (-tip.L * 0.45, 0, 0), "gdd", tip.joint, frame=tip.frame)


def hoof_rims(d):
    """Dunkler Kranz über den Spalthufen."""
    for pre, jn, key in (("f", "FrontFoot", "ffootpt"), ("", "Foot", "footpt")):
        for side, s in SIDES:
            F = d.anchors[f"{key}_{side}"]
            d.box(f"{pre}rim{side}", (0.3, 0.32, 0.07), vadd(F, (0.06, 0, 0.07)), "gdd", f"{jn}{side}")


RECIPE = dict(
    id="Daeodon",
    plan="Ceratopsian",
    # ca. 3.6 m lang, 1.8 m Schulterhöhe – grösstes Entelodont
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=3, n_neck=2, tail_len=0.9, body_len=2.5, neck_len=0.75, hip_x=-1.15,
                        back_z=2.9, body_rise=0.55, body_curve=0.8, body_arch=0.15, body_w=0.95, body_h=1.15,
                        tail_base=0.24, tail_end=0.12, tail_lift=-0.75, tail_bend=1.0, neck_angle=-2,
                        neck_bend=-18, neck_w=0.95, neck_end=0.85),
        tail_joints=2, belly_from=2, hip_u=0.14, shoulder_u=0.84,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(hell_pig_head, scale=1.05, tilt=-14, jaw_open=16),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=1.2, thick=0.62, thigh=1.0, shin=1.1, meta=1.0, hip_a=16, knee=-44, ankle=34,
                    foot="hoof", toes=2, toe_spread=0.9),
          front=dict(scale=1.3, thick=0.66, thigh=0.95, shin=1.1, meta=0.7, hip_a=-6, knee=8, ankle=4,
                     foot="hoof", toes=2, toe_spread=0.9)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.85, 1.0, 1.0), thighD=(0.8, 0.9, 1.0)),
                      front=dict(thighU=(0.75, 1.0, 1.0), thighD=(0.8, 0.9, 1.0))),
            hump, tufted_tail, hoof_rims],
)


def build():
    return assemble(RECIPE)
