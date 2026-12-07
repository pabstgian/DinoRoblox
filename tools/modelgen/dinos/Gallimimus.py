"""Gallimimus – straussenartiger Läufer: sehr langer S-Hals, kleiner Kopf mit zahnlosem Flachschnabel, schlanker
Rumpf, extrem lange Beine, steifer waagrechter Schwanz. Bauplan Raptor (Zweibeiner mit Armen)."""
from lib import *

PAL = palette(
    (0.78, 0.62, 0.52),            # g  rosiges Taupe
    light=(0.84, 0.70, 0.62),
    dark=(0.40, 0.26, 0.22),       # gd dunkelbraune Streifen
    darker=(0.24, 0.15, 0.13),
    belly=(0.97, 0.94, 0.88),
    belly_dark=(0.93, 0.62, 0.20),  # bd Schnabel: kräftig orange
    mouth=(0.88, 0.45, 0.48),
    eye=(0.98, 0.84, 0.15),
)

def sprint_legs(d, **kw):
    """Sprint-Pose: linkes Bein greift weit nach vorne, rechtes stösst hinten ab (Fuss angehoben)."""
    from lib.limbs import _default_hip
    hip = _default_hip(d)
    poses = {"L": dict(hip_a=36, knee=-48, ankle=62), "R": dict(hip_a=-8, knee=-62, ankle=96)}
    out = {}
    for side, s in SIDES:
        out[side] = leg(d, side, s, (hip[0], s * abs(hip[1]), hip[2]), **poses[side], **kw)
    d.anchors["foot_L"], d.anchors["foot_R"] = out["L"]["foot"], out["R"]["foot"]
    return out


RECIPE = dict(
    id="Gallimimus", plan="Raptor",
    base_scale=0.9,                 # Grösse: hier zentral ändern (eine Zahl)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=3, tail_len=3.2, body_len=1.55, neck_len=2.3, hip_x=-0.7,
                        back_z=3.0, body_rise=0.05, body_curve=1.0, body_w=0.7, body_h=0.82, tail_base=0.4,
                        tail_end=0.07, tail_lift=0.18, tail_bend=1.0, neck_angle=50, neck_bend=-12,
                        neck_w=0.3, neck_end=0.2),
        tail_joints=3, belly_from=2, hip_u=0.3, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    # kleiner Kopf mit flachem, zahnlosem Schnabel, im Sprint nach vorne gestreckt
    head=C(beak_head, scale=0.42, snout=1.4, width=0.8, height=0.8, tilt=-4, jaw_open=6, teeth=False,
           beak_role="bd"),
    limbs=[
        # Arme im Sprint eng angelegt
        C(arms, style="long", length=0.85, thick=0.7, claws=3, claw_len=0.8, upper_a=-25, lower_a=-75, hand_a=-20,
          feathers=2),
        # sehr lange Laufbeine, weiter Sprint-Schritt (vorne greift aus, hinten stösst ab)
        C(sprint_legs, scale=1.1, thick=0.62, thigh=1.0, shin=1.35, meta=2.0, foot="claw",
          toes=3, dew=False, claws=True),
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.3, n=2, length=0.45, width=0.14, spread=12, lift=2),
        C(feathers, region="neck", u_from=0.0, u_to=0.8, n=3, length=0.22, width=0.09, sides=False, top=True),
        C(feathers, region="body", u_from=0.1, u_to=0.9, n=3, length=0.45, width=0.15, spread=20, lift=4,
          role="gl", role2="gd"),
        C(feather_crest, n=2, length=0.35, width=0.1, lift=25),
    ],
)


def build():
    return assemble(RECIPE)
