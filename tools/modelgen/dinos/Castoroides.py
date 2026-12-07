"""Castoroides (Riesenbiber) – Eiszeit-Nagetier, Pleistozän Nordamerikas (ca. 3 Mio. – 10 000 Jahre), so gross
wie ein Schwarzbär. Formmerkmale: gedrungener, runder Buckel-Rumpf, breiter Kopf mit dicken Backen und
riesigen orangen Nagezähnen (oben + unten sichtbar), kleine runde Ohren, kurze Beine mit grossen
Schwimmfüssen hinten, flacher geschuppter Kellenschwanz am Boden, Fellzotteln am Rücken.
Bauplan Armored (niedriger, schwerer Vierbeiner; Schwanzschlag = Schwanz-Angriff)."""
from lib import *

PAL = palette(
    (0.46, 0.30, 0.17),            # g  Biberbraun
    light=(0.60, 0.43, 0.27),      # gl Backen, helle Fellflächen
    dark=(0.30, 0.19, 0.10),       # gd Fellzotteln, Rückenlinie
    darker=(0.22, 0.20, 0.20),     # gdd Kellenschwanz (Schuppenhaut), Nase
    belly=(0.70, 0.58, 0.42),      # b  Bauch (helleres Unterfell)
    belly_dark=(0.56, 0.45, 0.32),
    mouth=(0.78, 0.40, 0.42),
    teeth=(0.93, 0.56, 0.16),      # w  orange Nagezähne (Eisen im Zahnschmelz) und Krallen
    eye=(0.20, 0.12, 0.08),
)


def rodent_head(d, scale=0.6, tilt=-4.0, jaw_open=5.0, width=1.0, height=1.0, eye_size=0.6):
    """Breiter Nagerkopf: runder Schädel, dicke Backen, stumpfe Schnauze mit Nase, kleine Ohren,
    obere und untere Nagezähne (orange), Schnurrhaare."""
    hk = HeadKit(d, None, scale, 1.0, width, height, tilt, jaw_open, x0=0.7, at_offset=(-0.05, 0.0, -0.08),
                 head_pivot=(0.0, 0.0, 0.1))
    hk.box("cran", (0.8, 0.8, 0.62), (0.22, 0, 0.32), "g")
    hk.box("crantop", (0.56, 0.5, 0.06), (0.22, 0, 0.65), "gd")
    hk.box("muzzle", (0.52, 0.62, 0.44), (0.82, 0, 0.24), "g")
    hk.box("muzzletop", (0.4, 0.34, 0.05), (0.82, 0, 0.47), "gd")
    hk.box("nose", (0.14, 0.36, 0.18), (1.1, 0, 0.38), "gdd")
    hk.box("lipU", (0.12, 0.42, 0.18), (1.08, 0, 0.16), "gl")
    hk.box("roof", (0.8, 0.44, 0.04), (0.6, 0, -0.01), "p")
    for side, s in SIDES:
        hk.box(f"jowl{side}", (0.5, 0.12, 0.36), (0.56, 0.42 * s, 0.2), "gl")
        eye(hk, side, s, 0.42, 0.48, 0.38, eye_size)
        hk.box(f"nos{side}", (0.05, 0.08, 0.06), (1.17, 0.1 * s, 0.4), "k", lod=LOD_DETAIL)
        hk.box(f"ear{side}", (0.16, 0.1, 0.16), (0.02, 0.36 * s, 0.66), "g")
        hk.box(f"earin{side}", (0.09, 0.03, 0.1), (0.04, 0.41 * s, 0.66), "gdd", lod=LOD_DETAIL)
        # obere Nagezähne: breit, orange, ragen weit unter der Lippe heraus
        hk.box(f"incU{side}", (0.09, 0.11, 0.3), (1.08, 0.065 * s, -0.04), "w", rot_=pitch(-10))
        for k in range(2):
            hk.box(f"whisk{side}{k}", (0.03, 0.34, 0.03), (1.0, 0.42 * s, 0.24 + 0.08 * k), "w",
                   rot_=yaw(-25 * s + 10 * k * s), lod=LOD_DETAIL)
    hk.box("jaw", (0.82, 0.5, 0.16), (0.52, 0, -0.1), "g", jaw=True)
    hk.box("jawbot", (0.66, 0.38, 0.04), (0.5, 0, -0.185), "b", jaw=True)
    hk.box("jawin", (0.7, 0.4, 0.04), (0.52, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.42, 0.24, 0.05), (0.48, 0, 0.035), "p", jaw=True)
    hk.box("chin", (0.16, 0.34, 0.14), (0.93, 0, -0.08), "bd", jaw=True)
    for side, s in SIDES:
        hk.box(f"incL{side}", (0.08, 0.1, 0.22), (0.98, 0.05 * s, 0.06), "w", jaw=True, rot_=pitch(15))
    hk.box("throat", (0.5, 0.6, 0.3), (-0.08, 0, -0.14), "b", j=hk.parent, stretch=False)
    hk.set_anchor("skull_top", (0.22, 0, 0.66), stretch=False)
    return hk


def paddle_tail(d):
    """Kellenschwanz: breite flache Platte (gdd) mit Schuppen-Kreuzlinien und abgerundetem Ende."""
    segs = d.spine.of("tail")
    for i, sg in enumerate(segs):
        f = sg.frame
        d.box(f"pad{i}", (sg.L * 0.98, sg.w * 1.12, 0.06), (0, 0, sg.h / 2 + 0.01), "gdd", sg.joint, frame=f)
        for side, s in SIDES:
            d.box(f"padrim{i}{side}", (sg.L * 0.9, 0.06, sg.h * 1.1), (0, s * sg.w * 0.56, 0), "gdd", sg.joint,
                  frame=f)
        for k in range(2):
            d.box(f"scl{i}{k}", (0.03, sg.w * 1.0, 0.03), (-sg.L * 0.25 + sg.L * 0.5 * k, 0, sg.h / 2 + 0.045), "gd",
                  sg.joint, frame=f, lod=LOD_DETAIL)
        d.box(f"scll{i}", (sg.L * 0.9, 0.03, 0.03), (0, 0, sg.h / 2 + 0.045), "gd", sg.joint, frame=f,
              lod=LOD_DETAIL)
    tip = segs[0]
    d.box("padtip", (0.2, tip.w * 0.8, tip.h * 0.9), tip.frame.p((-tip.L / 2 - 0.06, 0, 0)), "gdd", tip.joint,
          rot=tip.frame.r)


def fur(d):
    """Fellzotteln: gestufte Fellbüschel am Rücken und an den Flanken, heller Bauchsaum, Fellkragen am Hals."""
    for i in range(5):
        u = 0.1 + 0.2 * i
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tuft{i}", (0.34, q["w"] * 0.5, 0.12), (0, 0, q["h"] / 2 + 0.07), "gd" if i % 2 else "g", q["joint"],
              frame=fr, rot=pitch(-12))
        for side, s in SIDES:
            if i % 2 == 0:
                d.box(f"ftuft{side}{i}", (0.4, 0.08, 0.2), (0.05, s * (q["w"] / 2 + 0.02), -q["h"] * 0.2), "gd",
                      q["joint"], frame=fr, rot=pitch(-15), lod=LOD_DETAIL if i == 2 else LOD_CORE)
    qn = along(d, ("neck",), 0.5)
    fn = Frame(qn["pos"], pitch(qn["a"]))
    d.box("ruff", (0.36, qn["w"] * 1.1, qn["h"] * 1.08), (0, 0, 0), "gl", qn["joint"], frame=fn)


RECIPE = dict(
    id="Castoroides",
    plan="Armored",
    # Bärengross, aber gegenüber dem Rex klein
    base_scale=0.55,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=1, tail_len=1.35, body_len=2.4, neck_len=0.45, hip_x=-1.0,
                        back_z=1.3, body_rise=-0.05, body_curve=1.0, body_arch=0.22, body_w=1.45, body_h=1.15,
                        tail_base=0.72, tail_end=1.0, tail_lift=-0.7, tail_bend=0.7, tail_flat=0.18,
                        neck_angle=12, neck_w=1.0, neck_end=0.9),
        tail_joints=3, belly_from=3, hip_u=0.22, shoulder_u=0.82,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(rodent_head, scale=1.05, tilt=-6, jaw_open=6),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.6, thick=1.05, thigh=0.9, shin=0.8, meta=0.6, hip_a=10, knee=-50, ankle=55,
                    foot="webbed", toes=4, foot_len=1.7, toe_spread=1.3),
          front=dict(scale=0.55, thick=0.95, thigh=0.8, shin=0.8, meta=0.5, knee=20, ankle=-15, foot="claw",
                     toes=4, toe_spread=1.1)),
    ],
    features=[],
    extras=[paddle_tail, fur],
)


def build():
    return assemble(RECIPE)
