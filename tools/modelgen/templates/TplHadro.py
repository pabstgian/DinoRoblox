"""Vorlage Ornithopode/Hadrosaurier (Parasaurolophus; Corythosaurus mit crest="helmet",
Iguanodon mit beak_head + Daumenstachel als horns(at=...)). Bauplan Ornithopod."""
from lib import *

RECIPE = dict(
    id="TplHadro", plan="Ornithopod", base_scale=1.0,
    palette=palette((0.38, 0.55, 0.62), dark=(0.2, 0.34, 0.42), darker=(0.12, 0.22, 0.3), light=(0.55, 0.72, 0.76),
                    belly=(0.94, 0.9, 0.78), eye=(0.98, 0.7, 0.2)),
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.4, body_len=2.3, neck_len=1.0, hip_x=-0.9,
                        back_z=2.4, body_rise=-0.25, body_curve=1.0, body_arch=0.15, body_w=1.15, body_h=1.25,
                        tail_base=0.75, tail_end=0.14, tail_lift=-0.1, tail_bend=1.0, neck_angle=30, neck_bend=-15,
                        neck_w=0.62, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(crest_head, crest="tube", crest_size=1.0, scale=0.68, tilt=-15, jaw_open=6),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=1.0, thick=1.05, shin=1.0, meta=0.85, knee=-35, ankle=45, foot="hoof", toes=3),
          front=dict(scale=0.78, thick=0.7, thigh=1.0, shin=1.0, meta=0.5, knee=20, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)
