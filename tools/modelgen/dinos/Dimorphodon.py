"""Dimorphodon – Jura-Flugsaurier mit riesigem, hohem Kopf, zwei Zahnarten und langem Schwanz mit Fähnchen.

Bauplan Pterosaur. Rostbraun mit gelb-orangem Schnabel, purpurbrauner Flughaut.
"""
from lib import *

PAL = palette(
    (0.66, 0.32, 0.18),            # g  Rostbraun
    light=(0.82, 0.50, 0.30),
    dark=(0.52, 0.26, 0.42),       # gd Flughaut + Streifen: Purpurbraun
    darker=(0.28, 0.12, 0.18),
    belly=(0.98, 0.90, 0.72),
    belly_dark=(0.98, 0.72, 0.12), # bd Schnabel: leuchtendes Gelb (wie ein Papageitaucher)
    mouth=(0.88, 0.34, 0.36),
    eye=(0.55, 0.92, 0.40),
)

def make_tail_vane(length=1.0, width=0.95, role="bd", edge="gdd", prof=(0.3, 0.7, 1.0, 0.85, 0.55, 0.25)):
    """Rautenförmiges Schwanzsegel (horizontal) an der Schwanzspitze: gestufte Platten + Mittelrippe + Spitze."""
    def tail_vane(d):
        q = along(d, "tail", 0.04)
        j = d.spine.last_tail_joint
        fr = Frame(q["pos"], pitch(q["a"]))
        n = len(prof)
        seg = length / n
        for i, f in enumerate(prof):
            d.box(f"vane{i}", (seg + 0.02, width * f, 0.03), (-0.1 * length - seg * (i + 0.5), 0, 0), role, j,
                  frame=fr)
        d.box("vanerib", (length * 1.05, 0.045, 0.045), (-0.1 * length - length / 2, 0, 0.012), edge, j, frame=fr)
        d.spike("vanetip", 0.1, 0.24, (-0.1 * length - length, 0, 0), (-1, 0, 0), edge, j, lod=LOD_DETAIL,
                frame=fr)
    return tail_vane


RECIPE = dict(
    id="Dimorphodon",
    plan="Pterosaur",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=2, tail_len=2.1, body_len=1.0, neck_len=0.5,
                        hip_x=-0.45, back_z=1.7, body_rise=0.08, body_curve=1.0, body_w=0.6, body_h=0.55,
                        tail_base=0.3, tail_end=0.07, tail_lift=-0.15, tail_bend=1.0,
                        neck_angle=40, neck_bend=-20, neck_w=0.4, neck_end=0.36),
        tail_joints=2, belly_from=2, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pterosaur_head, scale=0.95, beak_len=0.55, width=1.15, height=1.55, tilt=-6, jaw_open=14,
           crest="none", teeth=True),
    limbs=[
        C(wings, style="membrane", span=2.7, chord=1.05, sweep=10, dihedral=16, wrist=0.4, panels=(4, 5),
          roles=dict(membrane="gd", membrane2="g", vein="gdd", bone="gl")),
        C(biped_legs, stride=(-30, -42), scale=0.55, thick=0.95, knee=-30, ankle=50, foot="webbed", toes=4,
          claws=True, dew=False),
    ],
    features=[],
    extras=[make_tail_vane(0.55, 0.4, role="bd", prof=(0.5, 1.0, 0.8, 0.4))],
)


def build():
    return assemble(RECIPE)
