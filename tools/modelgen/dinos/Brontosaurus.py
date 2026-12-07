"""Brontosaurus – "Donnerechse": hoher, kräftiger Hals schräg nach oben, Rumpf mit Rückenkamm aus Stacheln,
mittellanger Schwanz, schwere Säulenbeine. Bauplan Sauropod."""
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
    (0.52, 0.60, 0.28),          # g  Olivgrün
    dark=(0.33, 0.40, 0.16),
    darker=(0.20, 0.24, 0.10),
    belly=(0.95, 0.90, 0.68),
    mouth=(0.85, 0.42, 0.46),
    eye=(0.90, 0.35, 0.15),
)

RECIPE = dict(
    id="Brontosaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.76,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.0, body_len=2.7, neck_len=3.4, hip_x=-1.2,
                        back_z=2.7, body_rise=0.3, body_curve=1.0, body_arch=0.2, body_w=1.6, body_h=1.6,
                        tail_base=0.9, tail_end=0.1, tail_lift=-0.8, tail_bend=1.2, neck_angle=46, neck_bend=-4,
                        neck_w=1.0, neck_end=0.5),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail",),
    ),
    head=C(sauropod_head, scale=0.72, arch=0.4, snout=1.05, tilt=-24),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.3, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.0, thick=1.17, thigh=1.1, shin=1.0, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[
        C(back_plates, n=7, kinds=("body",), u_from=0.1, u_to=0.95, height=0.5, shape="spike", alternate=False,
          role="gd", tip_role="gdd", peak=0.5),
    ],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[leg_shape(hind=dict(thighU=(0.6, 0.85, 1.3), thighD=(0.72, 0.9, 1.0)),
                      front=dict(thighU=(0.62, 0.88, 1.25), thighD=(0.75, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
