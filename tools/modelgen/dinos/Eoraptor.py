"""Eoraptor – kleiner, flinker Urdino: gelbgruen mit dunkelgruenen Streifen und gepunktetem Ruecken, kurze rundliche
Schnauze mit kleinen Zaehnen (Allesfresser), grosse Augen, kurzer Hals, langer duenner Schwanz. Bauplan Raptor."""
from lib import *


def back_dots(d):
    """Helle Punktreihe entlang des Rueckens (Morgenroete-Tupfen)."""
    for i, u in enumerate((0.15, 0.3, 0.45, 0.6, 0.75)):
        q = along(d, ("tail", "body"), u)
        d.box(f"dot{i}", (0.2, 0.2, 0.03), vadd(q["pos"], R(q["a"], (0.05, 0.0, q["h"] / 2 + 0.05))), "b",
              q["joint"], rot=pitch(q["a"]), lod=LOD_DETAIL)


PAL = palette(
    (0.66, 0.74, 0.30),
    light=(0.82, 0.88, 0.46),
    dark=(0.34, 0.50, 0.18),
    darker=(0.18, 0.30, 0.10),
    belly=(0.98, 0.94, 0.72),
    mouth=(0.92, 0.46, 0.48),
    eye=(0.35, 0.80, 0.95),
)

RECIPE = dict(
    id="Eoraptor", plan="Raptor", base_scale=0.7,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.2, body_len=1.6, neck_len=0.9, hip_x=-0.55,
                        back_z=1.9, body_rise=0.18, body_curve=1.0, body_w=0.6, body_h=0.66, tail_base=0.46,
                        tail_end=0.08, tail_lift=0.3, tail_bend=0.9, neck_angle=55, neck_bend=-28, neck_w=0.4,
                        neck_end=0.36),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_size=0.55,
    ),
    head=C(theropod_head, scale=0.5, snout=0.85, height=0.95, width=0.9, jaw_open=14, brow_horns=False, bumps=0,
           eye_size=1.35, tooth_len=0.6),
    limbs=[
        C(arms, style="short", length=0.95, thick=0.65, claws=3, upper_a=-45, lower_a=-35),
        C(biped_legs, stride=(20, -10), scale=0.78, thick=0.65, meta=1.25, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.4, n=3, length=0.45, width=0.14, spread=28),
        C(feathers, region="neck", u_from=0.1, u_to=1.0, n=3, length=0.28, width=0.11, sides=False, top=True),
    ],
    extras=[back_dots],
)


def build():
    return assemble(RECIPE)
