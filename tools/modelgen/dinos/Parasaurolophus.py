"""Parasaurolophus – Entenschnabel-Hadrosaurier mit langem Röhrenkamm nach hinten. Bauplan Ornithopod."""
from lib import *

PAL = palette(
    (0.22, 0.60, 0.56),
    light=(0.42, 0.78, 0.70),
    dark=(0.86, 0.45, 0.16),
    darker=(0.13, 0.30, 0.34),
    belly=(0.95, 0.90, 0.72),
    eye=(0.98, 0.78, 0.15),
)

def long_tube_crest(d):
    """Langer, nach hinten geschwungener Röhrenkamm (ersetzt den kurzen Bibliothekskamm)."""
    hk = d.head
    pts = [(1.25, 0.42), (0.8, 0.78), (0.05, 0.96), (-0.75, 0.95), (-1.45, 0.82), (-2.0, 0.62)]
    P = [hk.p((x, 0, z), stretch=False) for x, z in pts]
    up = hk.dir((0, 0, 1))
    for k in range(len(P) - 1):
        f = 1 - 0.07 * k
        d.beam(f"tube{k}", P[k], P[k + 1], 0.36 * hk.scale * f, 0.32 * hk.scale * f, "gd", "Head", extend=0.06, up=up)
        d.beam(f"tubetop{k}", vadd(P[k], hk.dir((0, 0, 0.14 * hk.scale))), vadd(P[k + 1], hk.dir((0, 0, 0.14 * hk.scale))),
               0.12 * hk.scale, 0.05 * hk.scale, "gl", "Head", up=up, lod=LOD_DETAIL)
    hk.box("tubebase", (0.7, 0.3, 0.3), (0.0, 0, 0.78), "gd", stretch=False)
    d.add("tubecap", "box", (0.12 * hk.scale, 0.26 * hk.scale, 0.2 * hk.scale), P[-1], hk.R(), "gdd", "Head")
    for k in (1, 3):
        q = vlerp(P[k], P[k + 1], 0.5)
        d.box(f"tubeband{k}", (0.1 * hk.scale, 0.34 * hk.scale, 0.3 * hk.scale), q, "gdd", "Head",
              rot=hk.R(), lod=LOD_DETAIL)


RECIPE = dict(
    id="Parasaurolophus", plan="Ornithopod", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.4, body_len=2.3, neck_len=1.0, hip_x=-0.9,
                        back_z=2.4, body_rise=-0.25, body_curve=1.0, body_arch=0.15, body_w=1.15, body_h=1.25,
                        tail_base=0.75, tail_end=0.14, tail_lift=-0.1, tail_bend=1.0, neck_angle=30, neck_bend=-15,
                        neck_w=0.62, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(crest_head, crest="flat", scale=0.74, tilt=-6, jaw_open=6),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=1.0, thick=1.05, shin=1.0, meta=0.85, knee=-35, ankle=45, foot="hoof", toes=3),
          front=dict(scale=0.78, thick=0.7, thigh=1.0, shin=1.0, meta=0.5, knee=20, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[],
    extras=[long_tube_crest],
)


def build():
    return assemble(RECIPE)
