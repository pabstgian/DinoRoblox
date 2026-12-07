"""Diplodocus – langgestreckter Sauropode: waagrechter Hals, flacher Kopf, sehr langer dünner Peitschenschwanz,
alle vier Beine fast gleich lang. Bauplan Sauropod."""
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
    """Peitschenspitze: dünne Verlängerung hinter der Schwanzspitze (hängt am letzten Schwanzgelenk)."""
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    seg = d.spine.of("tail")[0]
    a = seg.a
    f = Frame(tip, pitch(a))
    for i in range(4):
        w = 0.07 - 0.012 * i
        d.box(f"whip{i}", (0.34, w, w), (-0.14 - 0.3 * i, 0, 0), "gdd" if i % 2 else "gd", j, frame=f)


PAL = palette(
    (0.45, 0.56, 0.74),          # g  Schiefer-Blau
    dark=(0.27, 0.34, 0.52),
    darker=(0.16, 0.20, 0.34),
    belly=(0.90, 0.88, 0.80),
    mouth=(0.86, 0.45, 0.50),
    eye=(0.95, 0.80, 0.25),
)

RECIPE = dict(
    id="Diplodocus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.72,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=7, n_body=3, n_neck=4, tail_len=5.7, body_len=2.6, neck_len=3.4, hip_x=-1.1,
                        back_z=2.55, body_rise=0.1, body_curve=1.0, body_arch=0.12, body_w=1.35, body_h=1.4,
                        tail_base=0.8, tail_end=0.09, tail_lift=-0.5, tail_bend=1.5, neck_angle=24, neck_bend=-2,
                        neck_w=0.72, neck_end=0.3),
        tail_joints=4, neck_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("body",), scale_shape="pyramid",
    ),
    head=C(sauropod_head, scale=0.7, arch=0.0, snout=1.15, tilt=-12),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.1, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.0, thigh=1.05, shin=0.95, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[whip_tail, leg_shape(hind=dict(thighU=(0.62, 0.85, 1.25), thighD=(0.74, 0.9, 1.0)),
                                   front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
