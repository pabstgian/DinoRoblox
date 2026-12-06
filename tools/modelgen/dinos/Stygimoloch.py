"""Stygimoloch – 'Höllendämon': Dickkopf mit kleiner Kuppel und Kranz langer Hornstacheln. Plan Ornithopod."""
from lib import *

PAL = palette(
    (0.42, 0.37, 0.42),
    light=(0.66, 0.58, 0.56),
    dark=(0.84, 0.34, 0.14),
    darker=(0.14, 0.11, 0.13),
    belly=(0.86, 0.78, 0.66),
    mouth=(0.78, 0.30, 0.30),
    teeth=(0.95, 0.92, 0.82),
    eye=(1.0, 0.38, 0.08),
)


def horn_crown(d):
    """Zusätzliche lange Hornstacheln hinten am Schädel, kleine Nasenstacheln und Knubbelkranz."""
    hk = d.head
    sc = hk.scale
    # grosse Stacheln: (Position kopf-lokal, Richtung, Länge, Basis)
    big = [((-0.12, 0.30, 0.58), (-0.7, 0.55, 0.45), 1.0, 0.14),
           ((-0.15, 0.40, 0.46), (-0.55, 0.8, 0.1), 0.85, 0.13),
           ((-0.05, 0.18, 0.7), (-0.75, 0.2, 0.7), 0.9, 0.12),
           ((0.08, 0.44, 0.58), (-0.1, 0.9, 0.35), 0.62, 0.11)]
    for side, s in SIDES:
        for k, (p, dr, L, b) in enumerate(big):
            d.spike(f"horn{side}{k}", b * sc, L * sc * 0.8, hk.p((p[0], p[1] * s, p[2]), stretch=False),
                    hk.dir((dr[0], dr[1] * s, dr[2])), "w", hk.joint,
                    lod=LOD_DETAIL if k == 3 else LOD_CORE)
        for k in range(3):
            hk.box(f"dknob{side}{k}", (0.1, 0.1, 0.09), (0.2 + 0.25 * k, 0.4 * s, 0.56), "gdd", stretch=False,
                   uniform=True, rot_=yaw(45), lod=LOD_DETAIL)
    for k, y in enumerate((-0.12, 0.12)):
        d.spike(f"nosehorn{k}", 0.08 * sc, 0.28 * sc, hk.p((1.05, y, 0.36), stretch=False),
                hk.dir((0.4, y * 3, 1.0)), "w", hk.joint, lod=LOD_DETAIL)


RECIPE = dict(
    id="Stygimoloch", plan="Ornithopod", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.0, body_len=1.8, neck_len=0.75, hip_x=-0.6,
                        back_z=2.2, body_rise=0.3, body_curve=1.2, body_w=1.0, body_h=1.05, tail_base=0.64,
                        tail_end=0.12, tail_lift=0.1, tail_bend=1.0, neck_angle=50, neck_bend=-25, neck_w=0.55,
                        neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.3, shoulder_u=0.9,
    ),
    head=C(dome_head, scale=0.85, dome=0.75, spikes=True, spike_len=1.5, tilt=-12, dome_role="gl",
           knob_role="w"),
    limbs=[
        C(arms, style="long", length=0.7, thick=0.8, claws=3, upper_a=-60, lower_a=-20),
        C(biped_legs, stride=(18, -12), scale=0.85, thick=0.9, foot="claw", toes=3, claws=True, dew=False),
    ],
    features=[
        C(back_plates, n=8, kinds=("tail", "body"), u_from=0.25, u_to=0.92, height=0.34, parts=3,
          role="gd", shape="spike"),
    ],
    extras=[horn_crown],
)


def build():
    return assemble(RECIPE)
