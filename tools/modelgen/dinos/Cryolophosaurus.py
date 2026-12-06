"""Cryolophosaurus – Jaeger der Antarktis: tiefblauer Koerper, hellblaue Bauchseite und ein breiter, quer stehender
Faecherkamm ueber den Augen (leuchtend orange, wie ein Haarschopf). Schlanke Beine, kraeftiger Hals. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.22, 0.34, 0.58),
    light=(0.40, 0.56, 0.80),
    dark=(0.98, 0.52, 0.12),          # gd: Faecherkamm + Streifen orange
    darker=(0.09, 0.14, 0.28),
    belly=(0.88, 0.94, 0.98),
    mouth=(0.86, 0.42, 0.48),
    eye=(0.60, 0.92, 1.0),
)


def fan_crest(d):
    """Quer stehender Faecherkamm: Reihe hoher Platten ueber den Augen, in der Mitte am hoechsten."""
    hk = d.head
    ys = (-0.46, -0.32, -0.18, -0.06, 0.06, 0.18, 0.32, 0.46)
    hs = (0.32, 0.5, 0.66, 0.78, 0.78, 0.66, 0.5, 0.32)
    for k, (y, h) in enumerate(zip(ys, hs)):
        hk.box(f"fan{k}", (0.3, 0.13, h), (0.62, y, 0.62 + h / 2), "gd", stretch=False)
        hk.box(f"fant{k}", (0.2, 0.13, 0.06), (0.5, y, 0.64 + h), "gl", stretch=False, lod=LOD_DETAIL)
    hk.box("fanbase", (0.26, 1.1, 0.1), (0.62, 0, 0.66), "gdd", stretch=False)


RECIPE = dict(
    id="Cryolophosaurus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.7, body_len=2.0, neck_len=0.9, hip_x=-0.9,
                        back_z=1.9, body_rise=0.3, body_curve=1.5, body_w=0.9, body_h=0.95, tail_base=0.6,
                        tail_end=0.11, tail_lift=0.3, tail_bend=1.1, neck_angle=46, neck_bend=-10, neck_w=0.58,
                        neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.78, snout=1.1, height=0.95, width=0.9, jaw_open=18, brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="short", length=0.85, thick=0.9, claws=3, claw_len=1.0),
        C(biped_legs, stride=(20, -12), scale=0.9, thick=0.85, meta=1.2, foot="claw", toes=3, dew=False),
    ],
    features=[],
    extras=[fan_crest],
)


def build():
    return assemble(RECIPE)
