"""Staurikosaurus – leichter, schneller Laeufer mit langen Beinen: orangeroter Koerper, Kreuz des Suedens als helle
Punkte auf dem Ruecken, schmaler Kopf mit gerader Schnauze, mittellanger Hals. Bauplan Raptor."""
from lib import *


def southern_cross(d):
    """Vier helle Sterne im Kreuz-Muster auf dem Ruecken (plus ein kleiner fuenfter)."""
    stars = ((0.74, 0.0, 0.2), (0.46, 0.0, 0.16), (0.6, 0.34, 0.16), (0.6, -0.34, 0.16), (0.6, 0.0, 0.1))
    for i, (u, y, sz) in enumerate(stars):
        q = along(d, ("body",), u)
        d.box(f"star{i}", (sz, sz, 0.04), vadd(q["pos"], R(q["a"], (0.0, y * q["w"], q["h"] / 2 + 0.05))), "b",
              q["joint"], rot=pitch(q["a"]))


PAL = palette(
    (0.92, 0.56, 0.20),
    light=(0.98, 0.74, 0.40),
    dark=(0.62, 0.30, 0.10),
    darker=(0.36, 0.16, 0.06),
    belly=(0.98, 0.92, 0.76),
    mouth=(0.88, 0.40, 0.42),
    eye=(0.30, 0.78, 0.55),
)

RECIPE = dict(
    id="Staurikosaurus", plan="Raptor", base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.3, body_len=1.8, neck_len=1.0, hip_x=-0.6,
                        back_z=2.15, body_rise=0.1, body_curve=0.8, body_w=0.66, body_h=0.72, tail_base=0.5,
                        tail_end=0.1, tail_lift=0.1, tail_bend=0.7, neck_angle=45, neck_bend=-22, neck_w=0.4,
                        neck_end=0.34),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_size=0.6,
    ),
    head=C(theropod_head, scale=0.52, snout=1.25, height=0.78, width=0.8, jaw_open=16, brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="short", length=0.9, thick=0.6, claws=3, upper_a=-50, lower_a=-25),
        C(biped_legs, stride=(24, -12), scale=0.95, thick=0.7, thigh=1.1, shin=1.2, meta=1.3, foot="claw", toes=3,
          dew=False),
    ],
    features=[],
    extras=[southern_cross],
)


def build():
    return assemble(RECIPE)
