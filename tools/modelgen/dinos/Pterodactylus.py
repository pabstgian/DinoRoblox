"""Pterodactylus – kleiner Jura-Flugsaurier: langer dünner Schnabel mit feinen Zähnen, kurzer niedriger
Kamm, kurzer Stummelschwanz, lila-rosa gefärbt. Bauplan Pterosaur."""
from lib import *

PAL = palette(
    (0.80, 0.60, 0.68),            # g  Rosa-Flieder
    light=(0.93, 0.78, 0.82),
    dark=(0.52, 0.40, 0.74),       # gd Flughaut + Kamm: Violett
    darker=(0.28, 0.20, 0.42),
    belly=(0.98, 0.95, 0.90),
    belly_dark=(0.90, 0.66, 0.50), # bd Schnabel: Lachs
    mouth=(0.88, 0.40, 0.48),
    eye=(0.30, 0.86, 0.92),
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
    id="Pterodactylus",
    plan="Pterosaur",
    base_scale=0.75,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=2, n_neck=2, tail_len=0.55, body_len=1.0, neck_len=0.9,
                        hip_x=-0.45, back_z=1.9, body_rise=0.12, body_curve=1.0, body_w=0.55, body_h=0.5,
                        tail_base=0.28, tail_end=0.09, tail_lift=-0.1, tail_bend=1.0,
                        neck_angle=52, neck_bend=-36, neck_w=0.34, neck_end=0.28),
        tail_joints=1, belly_from=2, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pterosaur_head, scale=0.75, beak_len=1.15, width=0.9, height=0.9, tilt=-12, jaw_open=8,
           crest="back", crest_len=0.45, crest_h=0.55, teeth=True),
    limbs=[
        C(wings, style="membrane", span=3.1, chord=0.95, sweep=8, dihedral=16, wrist=0.42, panels=(4, 5),
          roles=dict(membrane="gd", membrane2="g", vein="gdd", bone="gl")),
        C(biped_legs, stride=(-30, -42), scale=0.5, thick=0.9, knee=-30, ankle=50, foot="webbed", toes=4,
          claws=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.1, u_to=0.6, n=2, length=0.2, width=0.1, sides=False, top=True),
    ],
)


def build():
    return assemble(RECIPE)
