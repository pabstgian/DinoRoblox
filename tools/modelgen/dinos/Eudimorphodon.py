"""Eudimorphodon – kleiner Trias-Flugsaurier: kurzer Kopf mit vielen Nadelzähnen, langer Schwanz mit Rautensegel.

Bauplan Pterosaur. Fischfresser: tiefblauer Rücken, cremeweisser Bauch, türkise Flughaut.
"""
from lib import *

PAL = palette(
    (0.20, 0.38, 0.60),            # g  Rücken: tiefes Meerblau
    light=(0.36, 0.60, 0.80),      # gl Muskelflächen
    dark=(0.12, 0.62, 0.66),       # gd Flughaut, Streifen: Türkis
    darker=(0.07, 0.20, 0.34),     # gdd Adern, Schuppen
    belly=(0.96, 0.92, 0.80),
    belly_dark=(0.93, 0.62, 0.30), # bd Schnabel, Lippen: Orange
    mouth=(0.86, 0.34, 0.40),
    eye=(0.98, 0.84, 0.15),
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
    id="Eudimorphodon",
    plan="Pterosaur",
    base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=2, tail_len=2.3, body_len=1.0, neck_len=0.6,
                        hip_x=-0.45, back_z=1.7, body_rise=0.1, body_curve=1.0, body_w=0.55, body_h=0.5,
                        tail_base=0.3, tail_end=0.07, tail_lift=-0.25, tail_bend=1.0,
                        neck_angle=45, neck_bend=-25, neck_w=0.36, neck_end=0.3),
        tail_joints=2, belly_from=2, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pterosaur_head, scale=0.78, beak_len=0.85, tilt=-10, jaw_open=12, crest="none", teeth=True),
    limbs=[
        C(wings, style="membrane", span=3.0, chord=1.1, sweep=10, dihedral=16, wrist=0.4, panels=(4, 5),
          roles=dict(membrane="gd", membrane2="g", vein="gdd", bone="gl")),
        C(biped_legs, stride=(-30, -42), scale=0.5, thick=0.9, knee=-30, ankle=50, foot="webbed", toes=4,
          claws=True, dew=False),
    ],
    features=[],
    extras=[make_tail_vane(1.0, 0.95)],
)


def build():
    return assemble(RECIPE)
