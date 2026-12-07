"""Camarasaurus – "Kammerechse": gedrungener Sauropode, kurzer dicker Hals, hoher kastiger Kopf mit stumpfer Schnauze,
kurzer Schwanz, massiger Rumpf. Bauplan Sauropod."""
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
    (0.80, 0.66, 0.30),          # g  Senfgelb
    dark=(0.55, 0.40, 0.16),
    darker=(0.34, 0.24, 0.10),
    belly=(0.96, 0.92, 0.76),
    mouth=(0.84, 0.40, 0.42),
    eye=(0.35, 0.65, 0.30),
)

RECIPE = dict(
    id="Camarasaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.0, body_len=2.7, neck_len=2.2, hip_x=-1.2,
                        back_z=2.6, body_rise=0.35, body_curve=1.0, body_arch=0.2, body_w=1.7, body_h=1.65,
                        tail_base=1.0, tail_end=0.14, tail_lift=-0.7, tail_bend=1.0, neck_angle=42, neck_bend=-3,
                        neck_w=1.1, neck_end=0.7),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.95, arch=0.55, snout=0.6, width=1.25, height=1.35, tilt=-22),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.32, thigh=1.0, shin=0.92, meta=0.42, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.0, thick=1.2, thigh=1.1, shin=1.0, meta=0.48, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[leg_shape(hind=dict(thighU=(0.6, 0.85, 1.3), thighD=(0.72, 0.9, 1.0)),
                      front=dict(thighU=(0.62, 0.88, 1.25), thighD=(0.75, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
