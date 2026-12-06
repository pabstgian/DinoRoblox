"""Archaeopteryx – Urvogel: Federflügel mit Krallen, lange gefiederte Schwanzfahne, Zähne im Schnabelmaul.
Steingrau mit rostbraunen Schwingen und cremefarbener Brust. Bauplan Avian."""
from lib import *

PAL = palette(
    (0.50, 0.55, 0.62),            # g  Stahlgrau-blau (Körpergefieder)
    light=(0.72, 0.77, 0.82),
    dark=(0.66, 0.36, 0.18),       # gd rostbraune Schwungfedern
    darker=(0.24, 0.20, 0.20),     # gdd Federspitzen / Krallenbasis
    belly=(0.96, 0.92, 0.80),
    belly_dark=(0.86, 0.78, 0.58),
    mouth=(0.86, 0.42, 0.44),
    eye=(0.98, 0.62, 0.10),
)


def tail_fan(d):
    """Lange Schwanzfahne: Federpaare rechts/links entlang der Schwanzspitze (eine Feder je Wirbel, wie beim
    Berliner Exemplar) + Mittelkiel."""
    for i in range(6):
        u = 0.04 + 0.62 * i / 5
        q = along(d, "tail", u)
        L = 0.95 - 0.07 * i
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.3, 0.0)))
            end = vadd(base, R(q["a"], (-L * 0.92, s * L * 0.3, 0.0)))
            d.beam(f"tf{sd}{i}", base, end, 0.17, 0.035, "gd" if i % 2 == 0 else "gl", q["joint"])
            if i % 2 == 0:
                tip = vadd(end, R(q["a"], (-0.11, s * 0.035, 0.0)))
                d.beam(f"tft{sd}{i}", end, tip, 0.17, 0.04, "gdd", q["joint"], lod=LOD_DETAIL)


RECIPE = dict(
    id="Archaeopteryx", plan="Avian", base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=2, tail_len=3.0, body_len=1.25, neck_len=0.8, hip_x=-0.5,
                        back_z=1.7, body_rise=0.15, body_curve=1.0, body_w=0.85, body_h=0.8, tail_base=0.34,
                        tail_end=0.08, tail_lift=0.15, tail_bend=1.0, neck_angle=55, neck_bend=-40, neck_w=0.42,
                        neck_end=0.34),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.75, scale_shape="pyramid",
        stripes_on=("body",), scales_on=(),
    ),
    head=C(theropod_head, scale=0.5, snout=1.0, height=0.9, width=0.95, tilt=-5, jaw_open=10, brow_horns=False,
           bumps=0, tooth_len=0.7),
    limbs=[
        C(wings, style="feather", span=2.6, chord=1.35, sweep=6, dihedral=24, wrist=0.38, claws=3, bone=0.1,
          feather_count=7,
          roles=dict(bone="g", feather="gd", feather2="gl", tip="gdd", covert="g", nail="w")),
        C(biped_legs, stride=(14, -8), scale=0.62, thick=0.7, meta=1.2, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.2, width=0.1, sides=False, top=True),
        C(feathers, region="body", u_from=0.1, u_to=0.9, n=3, length=0.3, width=0.14, spread=60, lift=-10, role="gl", role2="g"),
        C(feather_crest, n=3, length=0.35, width=0.09, role="gd", role2="gl"),
    ],
    extras=[tail_fan],
)


def build():
    return assemble(RECIPE)
