"""Albertosaurus – der leichte Langstrecken-Läufer unter den Tyrannosauriden. Form-Merkmale gegen Rex,
Daspletosaurus, Gorgosaurus und Tarbosaurus:
- Silhouette: gestreckte, fast waagrechte Läuferhaltung (Hals schräg nach vorne, kein S-Hals), schmaler,
  leichter Rumpf, sehr langer, dünner, gerade nach hinten gestreckter Peitschenschwanz.
- Beine: lang und schlank (länger als Rex/Tarbosaurus, aber nicht so stelzig wie Gorgosaurus).
- Kopf: langer, niedriger, schmaler Schädel (längste Schnauze der Gruppe), nur kleine flache Augenkämme,
  dunkle Längsleiste von Auge zu Nase.
- Arme klein, 2 Finger.
Flieder. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.68, 0.54, 0.76),            # g  Flieder
    light=(0.84, 0.74, 0.90),
    dark=(0.38, 0.26, 0.48),
    darker=(0.19, 0.12, 0.26),
    belly=(0.94, 0.90, 0.82),
    mouth=(0.82, 0.38, 0.46),
    eye=(0.98, 0.78, 0.15),
)


def long_skull(d):
    """Kleine flache Augenkämme + Längsleisten entlang der langen Schnauze."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"acrest{side}", (0.34, 0.12, 0.1), (0.58, 0.32 * s, 0.68), "gdd", stretch=False)
        hk.pyramid(f"acrestt{side}", (0.14, 0.1, 0.12), (0.62, 0.32 * s, 0.78), "gdd", stretch=False,
                   rot_=pitch(-20), lod=LOD_DETAIL)
        hk.box(f"aridge{side}", (0.95, 0.06, 0.06), (1.25, 0.26 * s, 0.46), "gdd", lod=LOD_DETAIL)


def leg_stripes(d):
    """Dunkle Längsstreifen am schlanken Oberschenkel (betont die langen Beine)."""
    for side, s in SIDES:
        H, K = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"]
        a = vadd(vlerp(H, K, 0.15), (0.0, s * 0.24, 0.0))
        b = vadd(vlerp(H, K, 0.8), (0.0, s * 0.22, 0.0))
        d.beam(f"lstr{side}", a, b, 0.04, 0.1, "gd", f"LegUpper{side}")


RECIPE = dict(
    id="Albertosaurus",
    plan="BigTheropod",
    base_scale=0.95,           # schlanker Läufer, etwas kleiner als der Rex
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=5.0, body_len=2.0, neck_len=0.95, hip_x=-0.9,
                        back_z=2.3, body_rise=0.2, body_w=0.86, body_h=0.94, tail_base=0.58, tail_end=0.07,
                        tail_lift=0.18, tail_bend=1.0, neck_angle=34, neck_bend=-10, neck_w=0.6, neck_end=0.52),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85, scale_size=0.8,
    ),
    head=C(theropod_head, scale=0.86, snout=1.42, width=0.68, height=0.7, tilt=-2, jaw_open=16, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=False, tooth_len=0.9),
    limbs=[
        C(arms, style="short", length=0.7, thick=0.8, claws=2),
        C(biped_legs, stride=(30, -18), foot="claw", toes=3, dew=True, thick=0.8, scale=1.06, thigh=1.0,
          shin=1.2, meta=1.25, foot_len=1.05),
    ],
    features=[],
    extras=[long_skull, leg_stripes],
)


def build():
    return assemble(RECIPE)
