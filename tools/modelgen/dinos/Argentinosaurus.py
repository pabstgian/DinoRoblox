"""Argentinosaurus – Titan: gewaltiger, sehr tiefer Fass-Rumpf mit hoher Schulter (Rücken fällt zur Hüfte ab),
lange Vorderbeine, langer steil getragener Hals, kleiner Kopf, mittellanger Schwanz. Zweitgrösster im Paket –
grösseres base_scale. Bauplan Sauropod."""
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
    (0.30, 0.48, 0.30),          # g  Waldgrün
    dark=(0.17, 0.30, 0.18),
    darker=(0.09, 0.18, 0.11),
    belly=(0.88, 0.84, 0.62),
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.82, 0.22),
)

RECIPE = dict(
    id="Argentinosaurus",
    plan="Sauropod",
    # Grösse: zweitgrösster Sauropode (nach Dreadnoughtus). Nur hier ändern.
    base_scale=1.2,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=3.7, body_len=3.0, neck_len=3.4, hip_x=-1.3,
                        back_z=2.55, body_rise=0.6, body_curve=1.0, body_arch=0.25, body_w=2.0, body_h=2.15,
                        tail_base=1.15, tail_end=0.12, tail_lift=-0.8, tail_bend=1.1, neck_angle=50, neck_bend=-4,
                        neck_w=1.1, neck_end=0.48),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.62, arch=0.3, snout=1.0, tilt=-20),
    limbs=[
        C(quad_legs, stride=5,
          hind=dict(scale=1.0, thick=1.5, thigh=0.95, shin=0.85, meta=0.4, knee=-8, ankle=8, foot="pillar", toes=3),
          front=dict(scale=1.0, thick=1.35, thigh=1.15, shin=1.0, meta=0.45, knee=5, ankle=-5, foot="pillar", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.3, role="gd", seed=4, top=False),
    ],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[leg_shape(hind=dict(thighU=(0.58, 0.84, 1.3), thighD=(0.7, 0.9, 1.0)),
                      front=dict(thighU=(0.6, 0.86, 1.25), thighD=(0.72, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
