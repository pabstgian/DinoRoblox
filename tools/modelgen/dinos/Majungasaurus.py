"""Majungasaurus – Madagaskars Abelisaurier, der "Dackel" unter den Raubsauriern. Form-Merkmale gegen Carnotaurus
und die Tyrannosauriden:
- Kopf: kurz, hoch und stumpf (abgerundete Kastenschnauze), EIN kleines Horn/Knubbel mitten auf der Stirn
  (Carnotaurus hat zwei seitliche Stierhörner), raue Knubbel-Haut auf Schnauze und Wangen.
- Silhouette: langer, niedriger, tiefer Rumpf auf kurzen, sehr kräftigen Beinen – tief am Boden (Carnotaurus
  steht auf langen Läuferbeinen); dicker kurzer Hals trägt den Kopf ÜBER die Rückenlinie (Tarbosaurus trägt ihn
  darunter), steifer, leicht erhobener Schwanz.
- Winzige Stummelarme, kräftiger, langer Schwanz.
Terrakotta mit dunklen Streifen und hellen Narben-Flecken. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.76, 0.46, 0.28),
    light=(0.92, 0.66, 0.46),
    dark=(0.44, 0.22, 0.14),
    darker=(0.24, 0.12, 0.08),
    belly=(0.96, 0.88, 0.72),
    mouth=(0.84, 0.38, 0.40),
    eye=(0.96, 0.84, 0.18),
)


def forehead_knob(d):
    """Ein Stirnhorn mitten auf dem Schädeldach (Sockel + stumpfer Knubbel) und raue Gesichtsknubbel."""
    hk = d.head
    hk.box("knob0", (0.36, 0.34, 0.12), (0.55, 0, 0.72), "gd", stretch=False)
    hk.box("knob1", (0.26, 0.24, 0.16), (0.57, 0, 0.85), "b", stretch=False)
    hk.pyramid("knob2", (0.22, 0.22, 0.24), (0.59, 0, 1.03), "w", stretch=False)
    # stumpfe, gerundete Schnauzenfront
    hk.box("bluntnose", (0.16, 0.5, 0.3), (1.95, 0, 0.12), "g")
    for k, (x, z) in enumerate(((1.0, 0.5), (1.3, 0.5), (1.6, 0.46))):
        hk.box(f"rnose{k}", (0.14, 0.18, 0.08), (x, 0, z), "gdd", uniform=True)
    for side, s in SIDES:
        for k, (x, z) in enumerate(((0.95, 0.3), (1.3, 0.26), (0.25, 0.32))):
            hk.pyramid(f"rough{side}{k}", (0.11, 0.11, 0.09), (x, 0.38 * s, z), "gdd", stretch=k < 2,
                       rot_=roll(-85 * s), lod=LOD_DETAIL)


RECIPE = dict(
    id="Majungasaurus", plan="Raptor", base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.7, body_len=2.6, neck_len=0.6, hip_x=-0.9,
                        back_z=1.6, body_rise=0.18, body_curve=1.5, body_w=1.12, body_h=1.18, tail_base=0.76,
                        tail_end=0.13, tail_lift=0.45, tail_bend=1.2, neck_angle=32, neck_bend=-8, neck_w=0.9,
                        neck_end=0.84),
        tail_joints=3, belly_from=3, hip_u=0.22, shoulder_u=0.88, scale_shape="box",
    ),
    head=C(theropod_head, scale=0.84, snout=0.62, height=1.22, width=1.12, tilt=-4, jaw_open=16, brow_horns=None,
           bumps=0, tooth_len=0.95, nose_ridge=False),
    limbs=[
        C(arms, style="short", length=0.26, thick=0.85, claws=3, claw_len=0.7),
        C(biped_legs, stride=(18, -10), scale=0.74, thick=1.3, thigh=1.0, shin=0.9, meta=0.8, foot="claw",
          toes=3, dew=False, foot_len=1.1),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=10, size=0.17, role="gl", seed=8, lod=LOD_CORE),
    ],
    extras=[forehead_knob],
)


def build():
    return assemble(RECIPE)
