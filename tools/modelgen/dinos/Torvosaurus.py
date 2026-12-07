"""Torvosaurus – der schwere Jura-Megalosaurier. Form-Merkmale: tief und waagrecht gebaut (kurze, sehr dicke
Beine, flacher Rücken, langer gerader Schwanz), riesiger langer, flacher Kopf mit Messerkiel auf der Nase
und hängender Oberkiefer-Spitze (Prämaxilla-"Haken"), kurzer dicker Hals, auffällig kräftige Arme mit einer
riesigen Daumenkralle. Moosgrün mit dunklen Flecken. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.40, 0.48, 0.30),            # g  Moosgrün
    light=(0.56, 0.62, 0.42),
    dark=(0.22, 0.29, 0.18),
    darker=(0.09, 0.13, 0.09),
    belly=(0.82, 0.76, 0.56),
    mouth=(0.76, 0.33, 0.34),
    eye=(0.98, 0.45, 0.10),
)


def torvo_skull(d):
    """Messerkiel auf der Nase, hängende Schnauzenspitze, schwere Brauenwülste, Wangenwulst."""
    hk = d.head
    # Nasenkiel: niedrige Klinge mittig von den Augen bis zur Spitze, vorne höher
    for k, (x, h) in enumerate(((0.95, 0.08), (1.3, 0.13), (1.62, 0.17))):
        hk.box(f"tkeel{k}", (0.36, 0.08, h), (x, 0, 0.44 + h / 2), "gdd")
    # Hängende Prämaxilla: Schnauzenspitze tiefer als der Kiefer, mit zwei Hakenzähnen
    hk.box("tpremax", (0.32, 0.58, 0.32), (1.86, 0, 0.0), "g")
    hk.box("tpremaxb", (0.3, 0.5, 0.05), (1.86, 0, -0.17), "bd")
    for side, s in SIDES:
        hk.pyramid(f"thook{side}", (0.09, 0.07, 0.24), (1.9, 0.2 * s, -0.3), "w", rot_=flip_down())
        hk.box(f"tbrow{side}", (0.6, 0.22, 0.14), (0.6, 0.34 * s, 0.7), "gdd", stretch=False)
        hk.box(f"tcheek{side}", (0.8, 0.06, 0.08), (0.4, 0.47 * s, 0.3), "gl", stretch=False, lod=LOD_DETAIL)


def thumb_claws(d):
    """Riesige gebogene Daumenkralle an jeder Hand."""
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        d.spike(f"thumb{side}", 0.12, 0.42, vadd(h, (0.02, s * 0.1, 0.02)), (0.5, s * 0.25, -0.85), "w",
                f"ArmLower{side}")
        d.box(f"thumbb{side}", (0.14, 0.1, 0.12), vadd(h, (0.0, s * 0.1, 0.03)), "gd", f"ArmLower{side}")


RECIPE = dict(
    id="Torvosaurus",
    plan="BigTheropod",
    base_scale=1.08,           # Grösse: nur hier ändern
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.6, body_len=2.55, neck_len=0.62, hip_x=-1.0,
                        back_z=1.9, body_rise=0.06, body_w=1.42, body_h=1.32, tail_base=0.96, tail_end=0.15,
                        tail_lift=0.05, tail_bend=1.0, neck_angle=22, neck_w=1.06, neck_end=0.9),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=1.22, snout=1.42, width=0.84, height=0.8, tilt=-4, jaw_open=16, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.05, thick=1.55, claws=3, claw_len=1.3, upper_a=-48, lower_a=-5, hand_a=-35),
        C(biped_legs, stride=(20, -12), foot="claw", toes=3, dew=True, thick=1.3, scale=0.95, shin=1.0,
          foot_len=1.15),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=9, size=0.22, role="gd", seed=7, lod=LOD_CORE),
    ],
    extras=[torvo_skull, thumb_claws],
)


def build():
    return assemble(RECIPE)
