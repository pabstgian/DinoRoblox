"""Apatosaurus – massiger Sauropode: sehr dicker, tief getragener Hals, schwerer Rumpf, kräftige Säulenbeine,
Peitschenschwanz. Bauplan Sauropod."""
from lib import *


def leg_shape(hind, front=None):
    """extras-Fabrik: formt die Bein-Quader aus lib.leg() nach, damit der Oberschenkel kein klobiger Block ist.
    hind/front = dict(thighU=(fx, fy, fz), thighD=(..), shin=(..), knee=(..), foot=k)
    Faktoren auf die Teilgrösse: X = vorne/hinten, Y = quer, Z = Beinlänge. foot = Fuss/Sohle/Nägel grösser."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
                k = cfg.get("foot", 1.0)
                if k != 1.0:
                    F = d.anchors[f"{pre}footpt_{side}"]
                    for p in d.parts:
                        if p.name in (f"{pre}foot{side}", f"{pre}pad{side}") or p.name.startswith(f"{pre}nail{side}"):
                            p.size = (p.size[0] * k, p.size[1] * k, p.size[2])
                            p.pos = (F[0] + (p.pos[0] - F[0]) * k, F[1] + (p.pos[1] - F[1]) * k, p.pos[2])
    return shape_legs

PAL = palette(
    (0.62, 0.42, 0.30),          # g  Rostbraun
    dark=(0.40, 0.25, 0.17),
    darker=(0.24, 0.14, 0.10),
    belly=(0.93, 0.82, 0.62),
    mouth=(0.80, 0.36, 0.40),
    eye=(0.96, 0.70, 0.15),
)

RECIPE = dict(
    id="Apatosaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.78,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.6, body_len=2.7, neck_len=3.0, hip_x=-1.2,
                        back_z=2.7, body_rise=0.15, body_curve=1.0, body_arch=0.18, body_w=1.75, body_h=1.7,
                        tail_base=1.0, tail_end=0.1, tail_lift=-0.7, tail_bend=1.3, neck_angle=28, neck_bend=-2,
                        neck_w=1.35, neck_end=0.68),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("body", "neck"),
    ),
    head=C(sauropod_head, scale=0.7, arch=0.25, snout=1.0, width=1.1, tilt=-18),
    limbs=[
        C(quad_legs, stride=6,
          hind=dict(scale=1.0, thick=1.4, thigh=1.0, shin=0.9, meta=0.4, knee=-10, ankle=10, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.25, thigh=1.05, shin=0.95, meta=0.45, knee=6, ankle=-6, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[leg_shape(hind=dict(thighU=(0.6, 0.85, 1.3), thighD=(0.72, 0.9, 1.0)),
                      front=dict(thighU=(0.62, 0.88, 1.25), thighD=(0.75, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
