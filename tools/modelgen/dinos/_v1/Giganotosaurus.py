"""Giganotosaurus – der riesige Süd-Jäger: extrem pompös und furchteinflössend, aber anders gebaut als der Rex.
Carcharodontiden-Kopf: lang, schmal und flach mit rauen Brauenkämmen (gezackt) und Nasenleisten; langer,
schlanker, hochbeiniger Körper, langer flacher Hals ohne starkes S, sehr langer hoch getragener Schwanz,
Zackenkamm aus spitzen Rückenschuppen vom Nacken bis zur Schwanzspitze, längere Arme mit 3 Krallenfingern.
Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.42, 0.49, 0.60),            # g  Schiefer-Stahlblau
    light=(0.60, 0.67, 0.77),
    dark=(0.20, 0.24, 0.32),       # gd dunkle Schieferbänder
    darker=(0.09, 0.10, 0.15),     # gdd fast schwarz: Kämme, Zacken
    belly=(0.88, 0.86, 0.80),
    mouth=(0.78, 0.30, 0.36),
    eye=(0.98, 0.52, 0.10),        # glühend orange
)


def giga_skull(d):
    """Gezackte Brauenkämme über den Augen, raue Nasenleisten, Kinnhöcker, Schläfenzacken."""
    hk = d.head
    for side, s in SIDES:
        # Brauenkamm: lange Leiste + 3 Zacken (nach hinten-oben)
        hk.box(f"gbrow{side}", (0.62, 0.17, 0.16), (0.5, 0.31 * s, 0.7), "gdd", stretch=False)
        for k in range(3):
            hk.pyramid(f"gbrowz{side}{k}", (0.13, 0.12, 0.2 - 0.04 * k), (0.68 - 0.17 * k, 0.31 * s, 0.86 - 0.02 * k),
                       "gdd", stretch=False, rot_=pitch(-18))
        # Nasenleiste: raue Kante oben auf der Schnauze
        hk.box(f"gnas{side}", (0.95, 0.1, 0.08), (1.3, 0.25 * s, 0.47), "gd")
        for k in range(2):
            hk.box(f"gnasb{side}{k}", (0.1, 0.1, 0.07), (1.05 + 0.4 * k, 0.25 * s, 0.53), "gdd", lod=LOD_DETAIL,
                   uniform=True)
        # Kinnhöcker vorne am Unterkiefer (Carcharodontiden-"Kinn")
        hk.box(f"gchin{side}", (0.3, 0.06, 0.12), (1.55, 0.31 * s, -0.2), "gd", jaw=True, lod=LOD_DETAIL)
    hk.box("gchinb", (0.4, 0.5, 0.12), (1.6, 0, -0.27), "g", jaw=True)
    # Grosse Nackenzacken (über die Schuppen hinaus) – die "Krone" des Zackenkamms
    for k, u in enumerate((0.15, 0.55, 0.95)):
        q = along(d, ("neck",), u) if k < 2 else along(d, ("body",), u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.02)))
        d.spike(f"gcrown{k}", 0.16, 0.36 - 0.04 * k, top, R(q["a"], (-0.45, 0, 1)), "gdd", q["joint"])


RECIPE = dict(
    id="Giganotosaurus",
    plan="BigTheropod",
    base_scale=1.15,           # Grösse: nur hier ändern (grösser als der Rex)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=5.0, body_len=2.7, neck_len=1.15, hip_x=-1.1,
                        back_z=2.3, body_rise=0.22, body_w=1.06, body_h=1.26, tail_base=0.76, tail_end=0.12,
                        tail_lift=0.75, tail_bend=1.5, neck_angle=34, neck_bend=-10, neck_w=0.74, neck_end=0.6),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.86, scales_on=("tail", "body", "neck"),
        scale_shape="pyramid", scale_size=1.5,
    ),
    head=C(theropod_head, scale=1.2, snout=1.45, width=0.66, height=0.74, tilt=-2, jaw_open=22, teeth=True,
           brow_horns=None, bumps=0, tooth_len=1.1),
    limbs=[
        C(arms, style="long", length=0.82, thick=0.95, claws=3, claw_len=1.2, upper_a=-62, lower_a=18, hand_a=-35),
        C(biped_legs, stride=(24, -14), foot="claw", toes=3, dew=True, thick=1.08, scale=1.1, shin=1.06),
    ],
    features=[],
    extras=[giga_skull],
)


def build():
    return assemble(RECIPE)
