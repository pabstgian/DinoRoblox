"""Mamenchisaurus – "Kran-Sauropode": absurd langer, dünner Hals (gut die Hälfte der Körperlänge), fast WAAGRECHT
weit nach vorne gestreckt wie ein Kranausleger, mit dunklen Halsrippen-Leisten darunter; winziger Kopf am Ende.
Kurzer, kompakter Rumpf mit Schulter höher als Hüfte, kurzer Schwanz mit kleiner Knochenkeule am Ende.
Unterschied zu den Verwandten: Brachiosaurus/Barosaurus/Supersaurus tragen den Hals steil, Diplodocus/Apato/Bronto
haben lange Peitschenschwänze und kürzere Hälse – nur Mamenchisaurus hat den waagrechten Riesenhals + Keule.
Bauplan Sauropod."""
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


def neck_ribs(d):
    """Halsrippen: je Halssegment eine lange dunkle Leiste an der Unterseite (links/rechts), wie ein Kran-Gitter."""
    for s in d.spine.of("neck"):
        for sd, sg in SIDES:
            d.box(f"nrib{s.k}{sd}", (s.L * 0.95, 0.04, max(0.06, s.h * 0.28)),
                  (0, sg * (s.w / 2 + 0.005), -s.h * 0.28), "gdd", s.joint, frame=s.frame)


PAL = palette(
    (0.74, 0.30, 0.26),          # g  Karminrot
    dark=(0.48, 0.17, 0.16),
    darker=(0.28, 0.10, 0.11),
    belly=(0.96, 0.86, 0.68),
    mouth=(0.88, 0.45, 0.48),
    eye=(0.98, 0.85, 0.20),
)

RECIPE = dict(
    id="Mamenchisaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.62,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=6, tail_len=2.3, body_len=2.0, neck_len=6.9, hip_x=-0.95,
                        back_z=2.4, body_rise=0.45, body_curve=1.0, body_arch=0.12, body_w=1.15, body_h=1.3,
                        tail_base=0.7, tail_end=0.3, tail_lift=-0.55, tail_bend=1.0, neck_angle=13, neck_bend=1.2,
                        neck_w=0.62, neck_end=0.22),
        tail_joints=2, neck_joints=4, belly_from=1, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("body", "neck"), scales_on=("body",),
    ),
    head=C(sauropod_head, scale=0.5, arch=0.15, snout=1.05, tilt=-6),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=0.92, thick=1.0, thigh=0.95, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.0, thick=0.98, thigh=1.12, shin=1.05, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[C(club_tail, size=0.56, role="gd", knob_role="gdd", handle=False)],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer); Halsrippen als Kran-Gitter
    extras=[neck_ribs,
            leg_shape(hind=dict(thighU=(0.62, 0.85, 1.25), thighD=(0.74, 0.9, 1.0)),
                      front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
