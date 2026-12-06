"""Deinocheirus – gewaltiger Buckelrücken-Allesfresser: Rückenhöcker (Dornfortsätze mit Haut), Entenschnabel auf
tief getragenem Kopf, mächtige Arme mit Sichelklauen, dicker Bauch, kurzer Federschwanz. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.58, 0.38, 0.30),            # g  Rotbraun
    light=(0.74, 0.54, 0.42),
    dark=(0.84, 0.50, 0.22),       # gd Orange: Rückenhöcker, Streifen
    darker=(0.32, 0.18, 0.14),
    belly=(0.93, 0.85, 0.70),
    belly_dark=(0.62, 0.48, 0.30),  # bd Schnabel: Horn
    mouth=(0.80, 0.40, 0.42),
    eye=(0.92, 0.72, 0.18),
)

def hand_claws(d):
    """Grosse, stumpfere Hakenklauen (3 je Hand)."""
    for sd, s in SIDES:
        W = d.anchors[f"hand_{sd}"]
        for k in range(3):
            fan = k - 1
            start = vadd(W, (0.1, s * 0.09 * fan, -0.05))
            curved_horn(d, f"hclaw{sd}{k}", start, (1.0, s * 0.1 * fan, -0.5), 1.0 - 0.12 * abs(fan), 0.15, 2, -14,
                        None, "w", "w", "gdd", f"ArmLower{sd}", taper=0.5, collar=False)


RECIPE = dict(
    id="Deinocheirus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=2, tail_len=2.1, body_len=2.7, neck_len=1.35, hip_x=-1.1,
                        back_z=2.55, body_rise=0.1, body_curve=1.0, body_arch=0.0, body_w=1.6, body_h=1.3,
                        tail_base=0.6, tail_end=0.14, tail_lift=-0.15, tail_bend=1.2, neck_angle=40,
                        neck_bend=-18, neck_w=0.62, neck_end=0.46),
        tail_joints=2, belly_from=2, hip_u=0.35, shoulder_u=0.85,
        stripes_on=("tail", "body"), scales_on=(),
    ),
    head=C(beak_head, scale=0.7, snout=1.3, width=1.0, height=0.95, tilt=-14, jaw_open=9, teeth="blunt", duck=True,
           beak_role="bd"),
    limbs=[
        C(arms, style="long", length=2.0, thick=1.3, claws=1, claw_len=0.5, upper_a=-55, lower_a=-8, hand_a=-30,
          feathers=0),
        C(biped_legs, stride=(14, -8), scale=1.2, thick=1.0, thigh=0.9, shin=0.95, meta=0.75, foot="claw",
          toes=3, dew=False, foot_len=1.15, toe_spread=1.4),
    ],
    features=[
        C(sail, kinds=("body",), u_from=0.0, u_to=1.0, height=1.1, n=6, profile="hump", role="gd", stripes=False,
          spine_role="gdd", edge_role="gdd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.6, n=3, length=0.5, width=0.18, spread=25, lift=6),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.25, width=0.12, sides=False, top=True),
    ],
    extras=[hand_claws],
)


def build():
    return assemble(RECIPE)
