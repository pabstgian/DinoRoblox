"""Monolophosaurus – "Ein-Kamm-Echse": kleiner, flinker tuerkis-goldener Jaeger mit grossem, langem Kopf und einem
einzigen massiven, breiten Knochenkamm, der als flacher Helm von der Nase bis ueber die Augen laeuft (mit dunklen
Kammfenstern an den Seiten, hinten abrupt endend). Kurzer dicker Hals, Kopf weit vorne und waagrecht, langer
Balancierschwanz, lange Beine. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.16, 0.58, 0.60),
    light=(0.36, 0.78, 0.76),
    dark=(0.96, 0.78, 0.18),          # gd: Kamm + Streifen goldgelb
    darker=(0.07, 0.26, 0.30),
    belly=(0.98, 0.94, 0.78),
    mouth=(0.86, 0.40, 0.44),
    eye=(1.0, 0.45, 0.10),
)

# Kamm-Saeulen (x kopf-lokal, Hoehe): steigt von der Nase an, flaches Dach ueber Schnauze/Augen, hinten steiler Abbruch
CREST = ((1.86, 0.22), (1.64, 0.44), (1.42, 0.62), (1.2, 0.74), (0.98, 0.8), (0.78, 0.8), (0.6, 0.7))


def helmet_crest(d):
    """Ein massiver, breiter Laengskamm (kein duennes Blech wie bei Dilophosaurus/Guanlong)."""
    hk = d.head
    z0 = 0.42
    for k, (x, h) in enumerate(CREST):
        hk.box(f"mcr{k}", (0.24, 0.3, h), (x, 0, z0 + h / 2), "gd")
        hk.box(f"mcap{k}", (0.24, 0.2, 0.05), (x, 0, z0 + h + 0.02), "gl", lod=LOD_DETAIL if k % 2 else LOD_CORE)
    # dunkle Kammfenster (der Kamm ist hohl) – 2 je Seite
    for side, s in SIDES:
        for k, (x, zc, h) in enumerate(((1.3, 0.8, 0.24), (0.88, 0.88, 0.32))):
            hk.box(f"mwin{side}{k}", (0.26, 0.04, h), (x, s * 0.155, zc), "gdd")
    # hinterer Abbruch als dunkle Kante ueber den Augen
    hk.box("mback", (0.06, 0.32, 0.66), (0.47, 0, z0 + 0.33), "gdd", stretch=False)


RECIPE = dict(
    id="Monolophosaurus", plan="Raptor",
    # Grösse: 0.85 = kleiner, flinker Jaeger (kleiner als Rex-Massstab). Nur hier ändern.
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.3, body_len=1.9, neck_len=0.62, hip_x=-0.85,
                        back_z=2.15, body_rise=0.08, body_curve=1.3, body_w=0.86, body_h=0.92, tail_base=0.58,
                        tail_end=0.1, tail_lift=0.45, tail_bend=1.5, neck_angle=20, neck_w=0.68, neck_end=0.6),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="box",
    ),
    head=C(theropod_head, scale=0.98, snout=1.28, height=0.86, width=0.8, jaw_open=16, tilt=-4, brow_horns=False,
           bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=0.85, thick=0.85, claws=3, claw_len=1.0, upper_a=-40, lower_a=-30, hand_a=-25),
        C(biped_legs, stride=(26, -16), scale=0.98, thick=0.8, thigh=1.0, shin=1.15, meta=1.3, foot="claw", toes=3,
          dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=6, size=0.15, role="gd", seed=4, lod=LOD_DETAIL),
    ],
    extras=[helmet_crest],
)


def build():
    return assemble(RECIPE)
