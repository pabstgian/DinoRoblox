"""Rhamphorhynchus – Jura-Flugsaurier: langer, dünner Schnabel mit vorstehenden Zähnen, sehr langer Schwanz
mit grossem Rautensegel, schmale lange Flügel. Bauplan Pterosaur."""
from lib import *

PAL = palette(
    (0.44, 0.54, 0.24),            # g  Moosgrün
    light=(0.64, 0.74, 0.38),
    dark=(0.62, 0.50, 0.30),       # gd Flughaut: lederbraun
    darker=(0.25, 0.28, 0.12),
    belly=(0.95, 0.93, 0.78),
    belly_dark=(0.95, 0.76, 0.18), # bd Schnabel + Schwanzsegel: Goldgelb
    mouth=(0.82, 0.38, 0.40),
    eye=(0.95, 0.30, 0.20),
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
    id="Rhamphorhynchus",
    plan="Pterosaur",
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=2, n_neck=2, tail_len=3.0, body_len=1.0, neck_len=0.7,
                        hip_x=-0.45, back_z=1.7, body_rise=0.1, body_curve=1.0, body_w=0.48, body_h=0.46,
                        tail_base=0.26, tail_end=0.05, tail_lift=-0.3, tail_bend=1.0,
                        neck_angle=45, neck_bend=-28, neck_w=0.32, neck_end=0.26),
        tail_joints=3, belly_from=2, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pterosaur_head, scale=0.62, beak_len=1.05, width=0.85, height=0.85, tilt=-10, jaw_open=10,
           crest="none", teeth=True),
    limbs=[
        C(wings, style="membrane", span=3.5, chord=0.85, sweep=6, dihedral=16, wrist=0.42, panels=(4, 5),
          roles=dict(membrane="gd", membrane2="g", vein="gdd", bone="gl")),
        C(biped_legs, stride=(-30, -42), scale=0.5, thick=0.85, knee=-30, ankle=50, foot="webbed", toes=4,
          claws=True, dew=False),
    ],
    features=[],
    extras=[make_tail_vane(1.1, 1.1, role="bd", prof=(0.3, 0.7, 1.0, 0.9, 0.6, 0.3))],
)


def build():
    return assemble(RECIPE)
