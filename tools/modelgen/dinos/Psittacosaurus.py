"""Psittacosaurus – kleiner, zweibeiniger "Papageien-Echse": kurzer, hoher Kopf mit orangem Papageienschnabel,
Wangenhörnchen, schlanke Hinterbeine, kurze Ärmchen, lange Borsten auf dem Schwanz. Bauplan Ceratopsian
(laut DinoStats; die kleinen Vorderglieder heissen deshalb FrontUpper/FrontLower/FrontFoot).
"""
from lib import *

PAL = palette(
    (0.55, 0.68, 0.38),            # Hauptfarbe: frisches Blattgrün
    light=(0.76, 0.84, 0.50),
    dark=(0.30, 0.42, 0.22),       # Streifen
    darker=(0.17, 0.25, 0.14),     # Schuppen, Borsten-Ansatz
    belly=(0.98, 0.93, 0.70),
    belly_dark="#d98a2b",          # Papageien-Orange: Schnabel, Lippen, Zehenballen
    eye=(0.90, 0.20, 0.15),
)


def short_arms(d):
    """Kleine Vorderglieder (Hand mit 3 Fingern) – der Psittacosaurus läuft auf den Hinterbeinen."""
    sh = d.anchors["shoulder"]
    q = d.spine.at_x(sh[0])
    S = (q["pos"][0] + 0.05, 0.5 * q["w"], q["pos"][2] - 0.2 * q["h"])
    for side, s in SIDES:
        leg(d, side, s, (S[0], s * S[1], S[2]), names=("FrontUpper", "FrontLower", "FrontFoot"), prefix="f",
            scale=0.4, thick=0.65, hip_a=-20 if side == "L" else 5, knee=48, ankle=-25, foot="claw", toes=3,
            claws=True, dew=False, muscle=False, toe_spread=0.8)


def parrot_beak(d):
    """Hoher, nach unten gebogener Papageienschnabel (Oberschnabel) + Nasenwarze."""
    hk = d.head
    hk.box("pbeak", (0.42, 0.52, 0.64), (1.5, 0, 0.3), "bd")
    hk.box("pbeakhook", (0.18, 0.4, 0.32), (1.72, 0, -0.04), "bd")
    hk.box("pbeakridge", (0.4, 0.14, 0.06), (1.5, 0, 0.64), "w", lod=LOD_DETAIL)


RECIPE = dict(
    id="Psittacosaurus",
    plan="Ceratopsian",
    base_scale=0.7,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.2, body_len=2.1, neck_len=0.5, hip_x=-0.8,
                        back_z=2.15, body_rise=0.55, body_curve=1.0, body_arch=0.05, body_w=0.95, body_h=0.95,
                        tail_base=0.6, tail_end=0.12, tail_lift=0.35, tail_bend=1.0, neck_angle=40, neck_bend=-12,
                        neck_w=0.55, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.28, shoulder_u=0.9,
    ),
    head=C(ceratopsian_head, scale=0.85, snout=0.7, height=1.2, width=0.95, tilt=-4, jaw_open=12, beak_role="bd",
           cheek_horns=True),
    limbs=[
        C(biped_legs, stride=(18, -12), scale=0.9, thick=0.9, thigh=1.0, shin=1.0, meta=1.2, knee=-45, ankle=55,
          foot="claw", toes=3, dew=False),
    ],
    features=[
        C(feathers, region="tail", u_from=0.1, u_to=0.85, n=6, length=0.75, width=0.07, sides=False, top=True,
          role="gd", role2="gl"),
        C(feathers, region="tail", u_from=0.2, u_to=0.7, n=3, length=0.45, width=0.06, spread=20, role="gl",
          role2="gd"),
        C(feathers, region="neck", u_from=0.1, u_to=0.9, n=2, length=0.3, width=0.07, sides=False, top=True,
          role="gd", role2="gl"),
        C(horns, where="nose", length=0.12, base=0.1, segs=1, up=60, out=0, curve=0, collar=False),
    ],
    extras=[short_arms, parrot_beak],
)


def build():
    return assemble(RECIPE)
