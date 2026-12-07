"""Plateosaurus – früher Langhals-Vorläufer, läuft ZWEIBEINIG: waagrechter Rumpf auf langen, vogelartig geknickten
Hinterbeinen, langer gerader Schwanz als Gegengewicht, mittellanger Hals schräg nach vorne-oben, kleiner langer
Kopf. Lange Arme hängen vor der Brust, jede Hand mit riesiger, nach vorne zeigender Daumenkralle.
Unterschied zu den Sauropoden: steht nur auf zwei Beinen (Silhouette wie ein Theropode, aber mit Langhals und
Mini-Kopf); zu Melanorosaurus/Mussaurus: deren Vorderbeine stehen am Boden. Bauplan Ornithopod."""
from lib import *


def thumb_claws(d):
    """Grosse Daumenkralle an jeder Hand (Anker hand_L/R aus arms()), zeigt nach vorne-unten-innen."""
    for side, s in SIDES:
        H = d.anchors[f"hand_{side}"]
        base = vadd(H, (0.02, -s * 0.07, 0.04))
        d.box(f"thumbb{side}", (0.14, 0.1, 0.12), base, "gdd", f"ArmLower{side}")
        d.spike(f"thumb{side}", 0.1, 0.48, vadd(base, (0.05, 0, 0.0)), (1.0, -s * 0.3, -0.25), "w", f"ArmLower{side}")


PAL = palette(
    (0.64, 0.58, 0.34),          # g  Oliv-Ocker
    dark=(0.42, 0.36, 0.20),
    darker=(0.26, 0.21, 0.12),
    belly=(0.95, 0.90, 0.72),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.35, 0.60, 0.75),
)

RECIPE = dict(
    id="Plateosaurus",
    plan="Ornithopod",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.6, body_len=2.3, neck_len=2.5, hip_x=-0.9,
                        back_z=2.75, body_rise=0.3, body_curve=1.2, body_arch=0.08, body_w=1.15, body_h=1.25,
                        tail_base=0.78, tail_end=0.1, tail_lift=0.35, tail_bend=1.0, neck_angle=26, neck_bend=5,
                        neck_w=0.58, neck_end=0.36),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.22, shoulder_u=0.9,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.55, arch=0.0, snout=1.4, height=0.95, tilt=-12, jaw_open=8),
    limbs=[
        C(arms, style="long", length=1.3, thick=1.15, claws=3, claw_len=1.2, upper_a=-75, lower_a=-35, hand_a=-20),
        C(biped_legs, stride=(18, -10), scale=1.15, thick=1.05, thigh=1.05, shin=1.25, meta=1.15, knee=-48,
          ankle=58, foot="claw", toes=3, dew=False),
    ],
    features=[],
    extras=[thumb_claws],
)


def build():
    return assemble(RECIPE)
