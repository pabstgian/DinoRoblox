"""Yutyrannus – der "gefiederte Tyrann": dichtes Federkleid (Mähne entlang Hals und Rücken, Federbüschel an den
Flanken, Federfächer am Schwanz, Federn an den Armen), Nasenkamm + Federschopf. Bauplan BigTheropod."""
import math
from lib import *

PAL = palette(
    (0.94, 0.88, 0.80),            # g  Federweiss-Creme
    light=(1.0, 0.97, 0.92),
    dark=(0.30, 0.52, 0.66),       # gd Blaue Federspitzen / Streifen
    darker=(0.16, 0.30, 0.44),
    belly=(1.0, 0.94, 0.84),
    mouth=(0.84, 0.42, 0.46),
    eye=(0.98, 0.70, 0.12),
)


def feather_coat(d):
    """Federn als flache, schräg nach hinten stehende Platten: Mähne auf dem Rücken, Büschel an den Flanken,
    Federfächer am Schwanz."""
    for kinds, n, L, u0, u1 in ((("neck", "body"), 5, 0.62, 0.0, 0.95), (("tail",), 4, 0.6, 0.45, 1.0)):
        for i in range(n):
            u = u0 + (u1 - u0) * i / max(1, n - 1)
            q = along(d, kinds, u)
            j = q["joint"]
            a = q["a"]
            top = vadd(q["pos"], R(a, (0, 0, q["h"] / 2 - 0.02)))
            end = vadd(top, vmul(R(a, (-0.75, 0, 0.62)), L))
            d.beam(f"mane{kinds[0][0]}{i}", top, end, 0.34 * min(1.0, q["w"] + 0.3), 0.06,
                   "gd" if i % 2 == 0 else "gl", j)
            for sd, s in SIDES:
                p = vadd(q["pos"], R(a, (0.0, s * q["w"] * 0.5, q["h"] * 0.2)))
                e = vadd(p, vmul(R(a, (-0.8, s * 0.35, -0.3)), L * 0.85))
                d.beam(f"tuft{kinds[0][0]}{i}{sd}", p, e, 0.07, 0.24, "gl" if i % 2 == 0 else "gd", j)
    # Federfächer am Schwanzende
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    for k in range(5):
        t = (k - 2) / 2.0
        ang = math.radians(32 * t)
        end = vadd(tip, (-0.85 * math.cos(ang), 0.85 * math.sin(ang), 0.05 * (2 - abs(t) * 2)))
        d.beam(f"plume{k}", tip, end, 0.2, 0.05, "gd" if k % 2 == 0 else "g", j)


RECIPE = dict(
    id="Yutyrannus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.8, body_len=2.3, neck_len=0.62, hip_x=-1.0,
                        back_z=2.0, body_rise=0.35, body_w=1.2, body_h=1.2, tail_base=0.78, tail_end=0.14,
                        tail_lift=0.4, neck_angle=44, neck_w=0.85, neck_end=0.76),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85, scales_on=(), stripes_on=("tail", "body"),
    ),
    head=C(theropod_head, scale=0.95, snout=1.0, width=0.9, height=0.92, jaw_open=18, teeth=True,
           brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="short", length=0.85, thick=0.95, claws=3),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.0, scale=0.98),
    ],
    features=[
        C(head_crest, style="ridge", size=0.75, role="gd", edge_role="gdd"),
        C(feather_crest, n=5, length=0.55, width=0.12, role="gd", role2="gl", lift=60),
        C(feathers, region="arms", n=3, length=0.5, width=0.14, role="gl", role2="gd"),
    ],
    extras=[feather_coat],
)


def build():
    return assemble(RECIPE)
