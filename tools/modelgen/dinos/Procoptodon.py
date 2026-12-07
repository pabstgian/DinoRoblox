"""Procoptodon goliah (Riesen-Kurzgesichtskänguru) – Eiszeit-Beuteltier, Pleistozän Australiens
(ca. 2 Mio. – 45 000 Jahre), aufgerichtet gut 2 m gross. Formmerkmale: aufrecht sitzend auf riesigen
Sprungbeinen mit langem Fuss und nur einer grossen Zehe, dicker Stützschwanz am Boden (Dreibein-Stand),
sehr kurzes, hohes Gesicht mit dunkler Nase, lange aufgestellte Ohren, lange Arme mit zwei langen
Greifkrallen, Beutel-Saum am hellen Bauch.
Bauplan Ornithopod (Zweibeiner; Arme über arms() mit ArmUpperL/R, ArmLowerL/R)."""
from lib import *

PAL = palette(
    (0.70, 0.44, 0.26),            # g  rötliches Sandbraun
    light=(0.82, 0.60, 0.40),      # gl helle Gesichts-/Muskelflächen
    dark=(0.45, 0.26, 0.15),       # gd Rückenstreifen, Ohrränder
    darker=(0.24, 0.15, 0.10),     # gdd Nase, Pfoten, Ohrspitzen
    belly=(0.93, 0.86, 0.72),      # b  heller Bauch
    belly_dark=(0.78, 0.66, 0.50), # bd Beutelsaum, Lippen
    mouth=(0.84, 0.44, 0.46),
    teeth=(0.95, 0.92, 0.84),
    eye=(0.30, 0.18, 0.10),
)


def roo_head(d, scale=0.6, tilt=0.0, jaw_open=6.0, eye_size=0.8):
    """Kurzgesichtiger Känguru-Kopf: runder Schädel, kurze hohe Schnauze mit dunkler Nase, lange Ohren
    (aufrecht, leicht gespreizt), Schneidezähne, Unterkiefer."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.7, at_offset=(-0.04, 0.0, -0.08),
                 head_pivot=(0.0, 0.0, 0.1))
    hk.box("cran", (0.7, 0.62, 0.6), (0.2, 0, 0.34), "g")
    hk.box("crantop", (0.5, 0.42, 0.06), (0.18, 0, 0.66), "gd")
    hk.box("face", (0.5, 0.52, 0.52), (0.72, 0, 0.28), "g")
    hk.box("facetop", (0.42, 0.3, 0.05), (0.72, 0, 0.55), "gd")
    hk.box("muzzle", (0.24, 0.44, 0.38), (1.04, 0, 0.22), "gl")
    hk.box("nosepad", (0.08, 0.32, 0.18), (1.18, 0, 0.32), "gdd")
    hk.box("roof", (0.8, 0.36, 0.04), (0.7, 0, 0.0), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.5, 0.42, 0.29, eye_size)
        hk.box(f"stripe{side}", (0.36, 0.04, 0.06), (0.75, 0.27 * s, 0.3), "b", lod=LOD_DETAIL)
        hk.box(f"nos{side}", (0.05, 0.08, 0.08), (1.2, 0.1 * s, 0.33), "k", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.4, 0.06, 0.26), (0.3, 0.32 * s, 0.18), "gl", stretch=False)
        hk.box(f"lip{side}", (0.5, 0.04, 0.05), (0.85, 0.22 * s, 0.02), "bd")
        er = rot(roll(-14 * s), pitch(-12))
        hk.box(f"ear{side}", (0.08, 0.24, 0.6), (-0.02, 0.24 * s, 0.92), "g", stretch=False, rot_=er)
        hk.box(f"earin{side}", (0.04, 0.15, 0.42), (0.03, 0.24 * s, 0.9), "p", stretch=False, rot_=er,
               lod=LOD_DETAIL)
        hk.box(f"eartip{side}", (0.09, 0.2, 0.14), (-0.04, 0.27 * s, 1.2), "gdd", stretch=False, rot_=er)
    hk.box("incU", (0.06, 0.16, 0.1), (1.12, 0, -0.02), "w", lod=LOD_DETAIL)
    hk.box("jaw", (0.9, 0.4, 0.16), (0.6, 0, -0.1), "g", jaw=True)
    hk.box("jawbot", (0.8, 0.3, 0.04), (0.58, 0, -0.185), "b", jaw=True)
    hk.box("jawin", (0.8, 0.32, 0.04), (0.62, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.5, 0.2, 0.05), (0.55, 0, 0.035), "p", jaw=True)
    hk.box("incL", (0.14, 0.12, 0.06), (1.08, 0, 0.0), "w", jaw=True, rot_=pitch(25))
    hk.box("throat", (0.42, 0.44, 0.3), (-0.06, 0, -0.14), "b", j=hk.parent, stretch=False)
    hk.set_anchor("skull_top", (0.18, 0, 0.68), stretch=False)
    return hk


def roo_body(d):
    """Heller Bauch mit Beutelsaum, dunkler Rückenstreifen, kräftige Oberschenkel-Muskeln, dicke Schwanzwurzel,
    Schwanzspitze dunkel, Fellbüschel an den Ellbogen."""
    for i, u in enumerate((0.2, 0.55)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"bellyp{i}", (0.6, q["w"] * 0.66, 0.12), (0, 0, -q["h"] / 2 - 0.05), "b", q["joint"], frame=fr)
    q = along(d, ("body",), 0.18)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("pouch", (0.5, q["w"] * 0.6, 0.05), (0.05, 0, -q["h"] / 2 - 0.13), "bd", q["joint"], frame=fr)
    d.box("pouchrim", (0.06, q["w"] * 0.62, 0.08), (0.3, 0, -q["h"] / 2 - 0.13), "gd", q["joint"], frame=fr,
          lod=LOD_DETAIL)
    for side, s in SIDES:
        hip = d.anchors[f"hip_{side}"]
        d.box(f"haunch{side}", (0.85, 0.36, 0.75), vadd(hip, (-0.05, s * 0.06, -0.05)), "g", f"LegUpper{side}")
        d.box(f"haunchl{side}", (0.55, 0.05, 0.45), vadd(hip, (0.0, s * 0.25, -0.05)), "gl", f"LegUpper{side}")
        el = d.anchors[f"elbow_{side}"]
        d.box(f"elbtuft{side}", (0.16, 0.14, 0.18), vadd(el, (-0.06, 0, -0.04)), "gd", f"ArmLower{side}",
              lod=LOD_DETAIL)
    # Fellbänder: dunkler Rückenstreifen über Rumpf und Schwanzwurzel, helle Brust, Fersenbüschel
    for i, u in enumerate((0.15, 0.5, 0.85)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"dstripe{i}", (0.42, q["w"] * 0.2, 0.06), (0, 0, q["h"] / 2 + 0.06), "gdd", q["joint"], frame=fr)
        for side, s in SIDES:
            d.box(f"ffur{side}{i}", (0.3, 0.06, q["h"] * 0.5), (0.0, s * (q["w"] / 2 + 0.02), q["h"] * 0.05), "gd",
                  q["joint"], frame=fr, rot=pitch(-20), lod=LOD_DETAIL if i == 1 else LOD_CORE)
    for i, u in enumerate((0.55, 0.8)):
        q = along(d, ("tail",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tstripe{i}", (0.5, q["w"] * 0.25, 0.06), (0, 0, q["h"] / 2 + 0.03), "gd", q["joint"], frame=fr)
    for side, s in SIDES:
        a = d.anchors[f"ankle_{side}"]
        d.box(f"heel{side}", (0.22, 0.26, 0.2), vadd(a, (-0.12, 0, 0.0)), "gd", f"Foot{side}")
        d.box(f"knucl{side}", (0.2, 0.24, 0.12), vadd(d.anchors[f"hand_{side}"], (0.0, 0, 0.06)), "gd",
              f"ArmLower{side}")
    segs = d.spine.of("tail")
    tip = segs[0]
    d.box("tailtip", (tip.L * 0.8, tip.w * 1.05, tip.h * 1.05), tip.c, "gdd", tip.joint, rot=tip.frame.r)
    for p in d.parts:
        if p.name.startswith("toe") or p.name.startswith("foot"):
            p.role = "gdd"


RECIPE = dict(
    id="Procoptodon",
    plan="Ornithopod",
    # aufgerichtet ca. 2 m: kleiner als der Rex
    base_scale=0.72,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=2.6, body_len=1.15, neck_len=0.6, hip_x=-0.4,
                        back_z=1.75, body_rise=1.85, body_curve=1.0, body_arch=-0.08, body_w=1.25, body_h=1.2,
                        tail_base=0.62, tail_end=0.2, tail_lift=-1.2, tail_bend=0.55, neck_angle=50, neck_bend=-10,
                        neck_w=0.6, neck_end=0.52),
        tail_joints=3, neck_joints=1, belly_from=2, hip_u=0.12, shoulder_u=0.82,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(roo_head, scale=0.9, tilt=0, jaw_open=6),
    limbs=[
        C(biped_legs, stride=(57, 53), scale=1.0, thick=1.0, thigh=1.0, shin=1.45, meta=2.1, knee=-118,
          ankle=150, foot="claw", toes=1, dew=False, foot_len=1.5),
        C(arms, style="long", length=1.25, thick=1.05, claws=2, claw_len=1.8, upper_a=-62, lower_a=-12,
          hand_a=-30),
    ],
    features=[],
    extras=[roo_body],
)


def build():
    return assemble(RECIPE)
