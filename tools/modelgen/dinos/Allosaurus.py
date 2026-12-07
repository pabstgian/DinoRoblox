"""Allosaurus – der ikonische Jura-Jaeger, Mythisch: praechtig in Rot-Orange mit Goldakzenten. Bauplan BigTheropod.
Form-Merkmale gegenueber den Verwandten:
- grosse dreieckige Augenhoerner (Klingen vor/ueber den Augen) – das Kennzeichen; Ceratosaurus hat ein Nasenhorn,
  Yangchuanosaurus nur stumpfe Brauen
- zwei knubbelige Leisten ueber die Schnauze, mittellange hohe Schnauze
- aufrechter S-Hals, stolze Haltung mit breiter, vorgewoelbter Brust
- kraeftige lange 3-Finger-Arme mit grossen Sichelkrallen
- durchgehender Haut-Zackenkamm von Nacken bis Schwanzmitte (kleine Dreiecksplatten mit Goldspitzen)."""
from lib import *

PAL = palette(
    (0.86, 0.40, 0.18),            # g  feuriges Rot-Orange
    light=(1.0, 0.74, 0.34),       # gl Gold
    dark=(0.40, 0.12, 0.08),       # gd tiefes Rotbraun (Streifen, Hoerner, Kamm)
    darker=(0.20, 0.06, 0.05),
    belly=(0.98, 0.90, 0.68),
    mouth=(0.80, 0.30, 0.36),
    eye=(1.0, 0.84, 0.12),         # am Goldauge, auch Kammspitzen
)


def eye_horns(d):
    """Grosse dreieckige Augenhoerner: dunkle Klinge + goldene Vorderkante + dunkler Sockel."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"ehbase{side}", (0.46, 0.18, 0.1), (0.6, 0.3 * s, 0.72), "gdd", stretch=False)
        hk.pyramid(f"ehorn{side}", (0.46, 0.13, 0.52), (0.6, 0.3 * s, 0.98), "gd", stretch=False)
        hk.pyramid(f"ehornf{side}", (0.2, 0.15, 0.3), (0.72, 0.3 * s, 0.88), "gl", stretch=False)


def snout_ridges(d):
    """Zwei Leisten ueber die Schnauze mit rauen Knubbeln."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"sridge{side}", (1.05, 0.08, 0.08), (1.25, 0.16 * s, 0.48), "gd")
        for k, x in enumerate((0.95, 1.25, 1.55)):
            hk.pyramid(f"sknob{side}{k}", (0.1, 0.08, 0.1), (x, 0.16 * s, 0.56), "gdd", lod=LOD_DETAIL)


def broad_chest(d):
    """Breite vorgewoelbte Brust unter der Schulter."""
    q = along(d, "body", 0.8)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("chest", (0.75, q["w"] * 1.18, q["h"] * 0.62), (0.12, 0, -q["h"] * 0.2), "g", q["joint"], frame=fr)
    d.box("chestb", (0.6, q["w"] * 0.8, 0.06), (0.16, 0, -q["h"] * 0.52), "b", q["joint"], frame=fr)


RECIPE = dict(
    id="Allosaurus",
    plan="BigTheropod",
    base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.4, body_len=2.3, neck_len=1.05, hip_x=-1.05,
                        back_z=2.1, body_rise=0.4, body_w=1.06, body_h=1.14, tail_base=0.7, tail_end=0.13,
                        tail_lift=0.4, neck_angle=60, neck_bend=-36, neck_w=0.7, neck_end=0.6),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85, scales_on=(),
    ),
    head=C(theropod_head, scale=0.98, snout=1.12, width=0.8, height=0.98, jaw_open=20, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.15, thick=1.25, claws=3, claw_len=2.0, upper_a=-55, lower_a=25, hand_a=-45),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.0, scale=1.0),
    ],
    features=[
        C(back_plates, n=8, kinds=("tail", "body", "neck"), u_from=0.3, u_to=0.97, height=0.75, alternate=False,
          shape="plate", parts=3, role="gd", tip_role="am", vein_role="gl", peak=0.7, min_h=0.5, lean=0),
    ],
    extras=[eye_horns, snout_ridges, broad_chest],
)


def build():
    return assemble(RECIPE)
