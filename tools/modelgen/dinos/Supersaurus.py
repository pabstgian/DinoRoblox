"""Supersaurus – gewaltiger Diplodocide: sehr langer, leicht angehobener Hals und Peitschenschwanz, hoher Rumpf
mit Schulterbuckel und durchgehendem Stachelkamm, flacher Kopf. Grösser als Diplodocus. Bauplan Sauropod."""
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


def whip_tail(d):
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    f = Frame(tip, pitch(d.spine.of("tail")[0].a))
    for i in range(3):
        w = 0.07 - 0.015 * i
        d.box(f"whip{i}", (0.34, w, w), (-0.14 - 0.3 * i, 0, 0), "gdd" if i % 2 else "gd", j, frame=f)


PAL = palette(
    (0.62, 0.66, 0.46),          # g  Salbeigrün-Khaki
    dark=(0.40, 0.44, 0.26),
    darker=(0.22, 0.26, 0.14),
    belly=(0.94, 0.90, 0.74),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.98, 0.72, 0.18),
)

RECIPE = dict(
    id="Supersaurus",
    plan="Sauropod",
    # Grösse: grosser Diplodocide, deutlich grösser als Diplodocus. Nur hier ändern.
    base_scale=0.82,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=5, tail_len=5.0, body_len=2.7, neck_len=4.4, hip_x=-1.2,
                        back_z=2.8, body_rise=0.35, body_curve=1.0, body_arch=0.2, body_w=1.5, body_h=1.6,
                        tail_base=0.85, tail_end=0.1, tail_lift=-0.6, tail_bend=1.4, neck_angle=34, neck_bend=-2,
                        neck_w=0.75, neck_end=0.3),
        tail_joints=3, neck_joints=4, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    head=C(sauropod_head, scale=0.66, arch=0.0, snout=1.2, tilt=-12),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.05, thick=1.2, thigh=1.05, shin=1.0, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.1, thick=1.0, thigh=1.12, shin=1.0, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[
        # durchgehender Stachelkamm von der Halsbasis über den Rücken bis zum Schwanzansatz (Unterschied zu Diplodocus)
        C(back_plates, n=10, kinds=("tail", "body", "neck"), u_from=0.3, u_to=0.74, height=0.62, shape="spike",
          alternate=False, role="gd", tip_role="gdd", peak=0.5),
    ],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[whip_tail, leg_shape(hind=dict(thighU=(0.6, 0.85, 1.25), thighD=(0.72, 0.9, 1.0)),
                                   front=dict(thighU=(0.62, 0.88, 1.2), thighD=(0.75, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
