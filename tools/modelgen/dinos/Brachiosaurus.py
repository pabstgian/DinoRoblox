"""Brachiosaurus – Giraffen-Sauropode: steiler Hals, Vorderbeine länger als Hinterbeine, Nasenbogen-Kopf,
Rücken fällt nach hinten ab. Bauplan Sauropod."""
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
    (0.30, 0.58, 0.56),          # g  Teal
    dark=(0.17, 0.38, 0.40),
    darker=(0.09, 0.24, 0.28),
    belly=(0.92, 0.88, 0.70),
    mouth=(0.84, 0.40, 0.44),
    eye=(0.98, 0.78, 0.15),
)

RECIPE = dict(
    id="Brachiosaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=4, tail_len=3.0, body_len=2.7, neck_len=3.3, hip_x=-1.2,
                        back_z=2.4, body_rise=0.95, body_curve=1.0, body_arch=0.1, body_w=1.5, body_h=1.5,
                        tail_base=0.8, tail_end=0.13, tail_lift=-1.0, tail_bend=0.9, neck_angle=72, neck_bend=-4,
                        neck_w=0.8, neck_end=0.4),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.8, arch=1.0, tilt=-30),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.1, thick=1.1, thigh=1.1, shin=1.0, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.2, thick=1.1, thigh=1.25, shin=1.2, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[leg_shape(hind=dict(thighU=(0.62, 0.86, 1.25), thighD=(0.74, 0.9, 1.0)),
                      front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
