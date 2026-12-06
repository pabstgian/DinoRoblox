"""Tanystropheus – Echsenkoerper mit extrem langem, duennem Hals: meergruen mit hellen Querbaendern am Hals, kleiner
Fischfresser-Kopf mit Nadelzaehnen, niedriger Rumpf, kurze Spreizbeine, langer Schwanz. Bauplan Sprawler."""
from lib import *

PAL = palette(
    (0.34, 0.66, 0.52),
    light=(0.62, 0.88, 0.70),
    dark=(0.18, 0.42, 0.36),
    darker=(0.09, 0.24, 0.22),
    belly=(0.95, 0.92, 0.74),
    mouth=(0.90, 0.46, 0.46),
    eye=(0.98, 0.84, 0.18),
)


def neck_bands(d):
    """Helle Querbaender entlang des langen Halses."""
    n = 7
    for i in range(n):
        q = along(d, ("neck",), 0.04 + 0.92 * i / (n - 1))
        d.box(f"nband{i}", (0.16, q["w"] * 1.1, q["h"] * 1.1), q["pos"], "gl", q["joint"], rot=pitch(q["a"]),
              lod=LOD_DETAIL if i % 2 else LOD_CORE)


RECIPE = dict(
    id="Tanystropheus", plan="Sprawler", base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=6, tail_len=3.6, body_len=2.4, neck_len=4.6, hip_x=-0.9,
                        back_z=1.2, body_rise=0.0, body_curve=1.0, body_w=1.1, body_h=0.85, tail_base=0.52,
                        tail_end=0.08, tail_lift=-0.2, tail_bend=1.0, neck_angle=20, neck_bend=-2.5, neck_w=0.3,
                        neck_end=0.2),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.86, scales_on=(), stripes_on=("tail", "body"),
        belly_on=("tail", "body"), scale_size=0.7,
    ),
    head=C(marine_head, scale=0.42, snout=1.1, width=0.8, height=0.8, jaw_open=14, teeth=True, bumps=0,
           tooth_len=1.1),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.65, thick=0.85, hip_a=-12, knee=-70, ankle=75, foot="claw", toes=3, dew=False),
          front=dict(scale=0.55, thick=0.75, hip_a=-12, knee=50, ankle=-35, foot="claw", toes=3, dew=False)),
    ],
    features=[],
    extras=[neck_bands],
)


def build():
    return assemble(RECIPE)
