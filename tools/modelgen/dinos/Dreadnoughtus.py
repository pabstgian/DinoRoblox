"""Dreadnoughtus – "Fürchtenichts": der Riese unter den Sauropoden. Extrem breiter, schwerer Rumpf mit
Panzerplatten, riesiger langer Hals fast waagrecht nach vorne, riesig langer Schwanz, riesige Elefantenfüsse
unter schlanken Säulenbeinen. Deutlich grösseres base_scale. Bauplan Sauropod."""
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
    (0.30, 0.38, 0.55),          # g  Marineblau
    dark=(0.17, 0.22, 0.36),
    darker=(0.09, 0.12, 0.22),
    belly=(0.84, 0.82, 0.74),
    mouth=(0.80, 0.38, 0.44),
    eye=(0.95, 0.35, 0.20),
    stripe=(0.55, 0.20, 0.20),
)

RECIPE = dict(
    id="Dreadnoughtus",
    plan="Sauropod",
    # Grösse: der Riese des Pakets (Länge > 14 Einheiten gewollt). Nur hier ändern.
    base_scale=1.5,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=7, n_body=3, n_neck=4, tail_len=6.2, body_len=3.2, neck_len=4.8, hip_x=-1.4,
                        back_z=2.9, body_rise=0.3, body_curve=1.0, body_arch=0.15, body_w=2.3, body_h=1.9,
                        tail_base=1.25, tail_end=0.12, tail_lift=-0.7, tail_bend=1.4, neck_angle=33, neck_bend=-2,
                        neck_w=1.35, neck_end=0.5),
        tail_joints=4, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("body",),
    ),
    head=C(sauropod_head, scale=0.72, arch=0.1, snout=0.95, width=1.1, tilt=-16),
    limbs=[
        C(quad_legs, stride=5,
          hind=dict(scale=1.12, thick=1.45, thigh=1.0, shin=0.95, meta=0.4, knee=-8, ankle=8, foot="pillar", toes=3),
          front=dict(scale=1.12, thick=1.35, thigh=1.1, shin=1.0, meta=0.42, knee=5, ankle=-5, foot="pillar", toes=3)),
    ],
    features=[
        C(armor_plates, kinds=("body",), n=3, rows=(0.0, 50.0), size=0.5, knobs=False, side_spikes=False,
          role="gd", u_from=0.15, u_to=0.85),
    ],
    # schlanke Säulen-Oberschenkel, dafür riesige Füsse (foot = Faktor auf Fuss, Sohle, Nägel)
    extras=[leg_shape(hind=dict(thighU=(0.56, 0.82, 1.3), thighD=(0.7, 0.88, 1.0), foot=1.4),
                      front=dict(thighU=(0.58, 0.85, 1.25), thighD=(0.72, 0.88, 1.0), foot=1.4))],
)


def build():
    return assemble(RECIPE)
