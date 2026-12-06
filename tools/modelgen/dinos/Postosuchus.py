"""Postosuchus – aufrecht laufender Krokodilverwandter: braungruen mit Rex-artigem Kopf, schwerem Rumpf, vier
kraeftigen Saeulenbeinen (hinten laenger), breiten Rueckenschilden in zwei Reihen. Bauplan Sprawler."""
from lib import *

def osteoderms(d):
    """Zwei Reihen erhabener Knochenschilde mit Kielspitze ueber Rumpf und Schwanzansatz."""
    n = 8
    for i in range(n):
        u = 0.08 + 0.87 * i / (n - 1)
        q = along(d, ("tail", "body"), u)
        sz = 0.16 + 0.24 * min(1.0, q["w"] / 1.0)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.2, q["h"] / 2 + 0.05)))
            d.box(f"osd{i}{sd}", (sz * 1.1, sz * 0.8, 0.1), pos, "gl", q["joint"], rot=pitch(q["a"]))
            d.pyramid(f"osk{i}{sd}", (sz * 0.7, sz * 0.45, sz * 0.5), vadd(pos, R(q["a"], (0, 0, 0.1 + sz * 0.2))),
                      "gdd", q["joint"], rot=pitch(q["a"]))


PAL = palette(
    (0.62, 0.58, 0.36),
    light=(0.78, 0.74, 0.50),
    dark=(0.40, 0.34, 0.20),
    darker=(0.22, 0.18, 0.10),
    belly=(0.90, 0.84, 0.64),
    mouth=(0.80, 0.34, 0.38),
    eye=(0.95, 0.80, 0.10),
)

RECIPE = dict(
    id="Postosuchus", plan="Sprawler", base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.4, body_len=2.7, neck_len=0.6, hip_x=-1.2,
                        back_z=2.3, body_rise=0.1, body_curve=1.0, body_arch=0.15, body_w=1.0, body_h=0.95,
                        tail_base=0.72, tail_end=0.12, tail_lift=-0.1, tail_bend=1.1, neck_angle=22, neck_w=0.8,
                        neck_end=0.7),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.86, scales_on=("tail",), stripes_on=("tail", "body"),
    ),
    head=C(theropod_head, scale=0.78, snout=1.25, height=1.0, width=0.95, jaw_open=16, brow_horns=False, bumps=3),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.85, thick=0.95, hip_a=-4, knee=-35, ankle=45, foot="claw", toes=3, dew=False),
          front=dict(scale=0.62, thick=0.82, hip_a=-2, knee=25, ankle=-18, foot="claw", toes=3, dew=False)),
    ],
    features=[],
    extras=[osteoderms],
)


def build():
    return assemble(RECIPE)
