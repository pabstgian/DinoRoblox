"""Therizinosaurus – aufrechter Pflanzenfresser mit Federkleid, kleinem Schnabelkopf auf langem Hals, dickem
Bauch und riesigen Sensenklauen an den langen Armen. Bauplan Raptor (Zweibeiner mit langen Armen)."""
from lib import *

PAL = palette(
    (0.36, 0.46, 0.28),
    light=(0.52, 0.62, 0.38),
    dark=(0.20, 0.28, 0.17),
    darker=(0.12, 0.16, 0.10),
    belly=(0.92, 0.86, 0.68),
    belly_dark=(0.80, 0.62, 0.30),   # bd Schnabel: Horngelb
    mouth=(0.82, 0.40, 0.42),
    eye=(0.95, 0.80, 0.20),
)

def scythe_claws(d):
    """Die berühmten Sensenklauen: 3 grosse, nach unten gebogene Klingen je Hand."""
    for sd, s in SIDES:
        W = d.anchors[f"hand_{sd}"]
        for k in range(3):
            fan = (k - 1)
            start = vadd(W, (0.1, s * 0.07 * fan, -0.05))
            curved_horn(d, f"scythe{sd}{k}", start, (1.0, s * 0.12 * fan, -0.55 - 0.1 * abs(fan)),
                        1.55 - 0.2 * abs(fan), 0.13, 3, -16, None, "w", "w", "gdd", f"ArmLower{sd}", taper=0.45,
                        collar=False)


RECIPE = dict(
    id="Therizinosaurus", plan="Raptor",
    base_scale=1.0,                 # Grösse: hier zentral ändern (eine Zahl)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=3, tail_len=1.9, body_len=2.3, neck_len=1.6, hip_x=-1.0,
                        back_z=2.6, body_rise=0.8, body_curve=1.2, body_arch=0.15, body_w=1.6, body_h=1.35,
                        tail_base=0.6, tail_end=0.16, tail_lift=-0.35, tail_bend=1.2, neck_angle=62,
                        neck_bend=-18, neck_w=0.74, neck_end=0.6),
        tail_joints=2, belly_from=2, hip_u=0.3, shoulder_u=0.85, scale_shape="pyramid", scale_size=0.9,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    head=C(beak_head, scale=0.66, snout=1.0, width=1.3, height=1.0, tilt=-12, jaw_open=8, teeth="blunt",
           hook=True, beak_role="bd"),
    limbs=[
        C(arms, style="long", length=1.9, thick=1.2, claws=1, claw_len=0.5, upper_a=-50, lower_a=-8, hand_a=-25,
          feathers=3, roles=dict(nail="w", feather="gl", feather2="gd")),
        C(biped_legs, stride=(16, -10), scale=1.2, thick=0.95, thigh=0.9, shin=1.0, meta=0.85, foot="claw",
          toes=3, dew=False, foot_len=1.1),
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.6, n=2, length=0.55, width=0.2, spread=25, lift=8),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.3, width=0.14, sides=False, top=True),
        C(feathers, region="body", u_from=0.2, u_to=0.9, n=2, length=0.45, width=0.2, spread=50, lift=-15,
          role="gl", role2="gd"),
        C(feather_crest, n=2, length=0.45, width=0.12),
    ],
    extras=[scythe_claws],
)


def build():
    return assemble(RECIPE)
