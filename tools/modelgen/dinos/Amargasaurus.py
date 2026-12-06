"""Amargasaurus – kleiner Sauropode mit doppelter Reihe hoher Stacheln am Hals und Rücken, kurzem Hals und
Schwanz. Bauplan Sauropod."""
from lib import *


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
          hind=dict(scale=0.92, thick=1.15, thigh=0.95, shin=0.9, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.9, thick=1.05, thigh=1.0, shin=0.95, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    extras=[neck_spikes],
)


def build():
    return assemble(RECIPE)
