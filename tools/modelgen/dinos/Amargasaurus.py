"""Amargasaurus – kleiner Sauropode mit doppelter Reihe hoher Stacheln am Hals und Rücken, kurzem Hals und
Schwanz. Bauplan Sauropod."""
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


def neck_spikes(d):
    """Zwei parallele Stachelreihen (links/rechts der Mittellinie) über Hals und vorderen Rücken."""
    n = 6
    for i in range(n):
        t = i / (n - 1)
        q = along(d, ("neck", "body"), 0.45 + 0.55 * (1 - t) * 0.98 + 0.0)
        # t=0 vorne am Kopf, t=1 am Rücken: Stacheln werden zum Rücken hin kürzer
        L = 1.25 - 0.55 * t
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.16, q["h"] / 2 - 0.02)))
            dirv = (-0.35, s * 0.15, 1.0)
            d.box(f"nsb{i}{sd}", (0.2, 0.1, 0.12), vadd(base, (0, 0, 0.0)), "gdd", q["joint"], rot=pitch(q["a"]))
            d.spike(f"nsp{i}{sd}", 0.14, L, base, dirv, "w" if t < 0.5 else "b", q["joint"])


PAL = palette(
    (0.50, 0.42, 0.66),          # g  Violett
    dark=(0.32, 0.26, 0.46),
    darker=(0.18, 0.14, 0.28),
    belly=(0.94, 0.88, 0.80),
    mouth=(0.86, 0.45, 0.50),
    eye=(0.98, 0.80, 0.20),
    teeth=(0.98, 0.84, 0.55),
)

RECIPE = dict(
    id="Amargasaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=4, tail_len=3.2, body_len=2.4, neck_len=2.6, hip_x=-1.1,
                        back_z=2.3, body_rise=0.25, body_curve=1.0, body_arch=0.1, body_w=1.3, body_h=1.35,
                        tail_base=0.75, tail_end=0.12, tail_lift=-0.5, tail_bend=1.1, neck_angle=42, neck_bend=-2,
                        neck_w=0.7, neck_end=0.4),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("body", "neck"), scales_on=(),
    ),
    head=C(sauropod_head, scale=0.62, arch=0.0, snout=1.0, tilt=-20),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=0.92, thick=1.02, thigh=0.95, shin=0.9, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.9, thick=0.95, thigh=1.0, shin=0.95, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[neck_spikes, leg_shape(hind=dict(thighU=(0.64, 0.82, 1.25), thighD=(0.74, 0.88, 1.0)),
                                   front=dict(thighU=(0.66, 0.85, 1.2), thighD=(0.76, 0.88, 1.0)))],
)


def build():
    return assemble(RECIPE)
