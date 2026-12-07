"""Quetzarex = Quetzalcoatlus + Tyrannosaurus rex. Der Riese: langer Giraffenhals und Storchenbeine des
Quetzalcoatlus, die Flügel stehen als Vorderbeine am Boden (M-Form), darauf sitzt der gewaltige Rex-Zahnkopf
mit dem kleinen runden Quetzal-Kamm. Karminrote Flügelknochen, Rex-Grün am Kopf. Bauplan Pterosaur.
Riesig (base_scale 1.45): Hals + Flügel machen ihn zum grössten Flieger (strength: riesiger Flieger)."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Quetzalcoatlus")

PAL = mix_palettes(A["palette"], B["palette"], 0.55, take_from_b=("gd", "gdd", "gl", "bd"))

RECIPE = hybrid(
    A, B, id="Quetzarex", plan="Pterosaur",
    head="a", spine="b", limbs="b", features=["b:feathers"],
    palette=PAL,
    head_kw=dict(scale=1.12, tilt=-14, jaw_open=18, bumps=2, brow_horns=None, tooth_len=1.05),
    base_scale=1.45,
)
RECIPE["spine"] = dict(
    path=spine_path(n_tail=2, n_body=2, n_neck=3, tail_len=0.5, body_len=1.3, neck_len=3.3,
                    hip_x=-0.5, back_z=2.0, body_rise=0.4, body_curve=1.0, body_w=0.8, body_h=0.74,
                    tail_base=0.4, tail_end=0.12, tail_lift=-0.12, tail_bend=1.0,
                    neck_angle=62, neck_bend=-7, neck_w=0.58, neck_end=0.46),
    tail_joints=1, belly_from=1, hip_u=0.15, shoulder_u=0.8, stripes_on=("body", "neck"), scales_on=(),
)
RECIPE["features"] = [(f, dict(k, n=3, length=0.2)) for f, k in RECIPE["features"]]


def round_crest(d):
    """Kleiner runder Knochenkamm (Quetzalcoatlus) auf dem Hinterkopf."""
    hk = d.head
    for i, (cx, L, h) in enumerate(((0.3, 0.3, 0.12), (0.08, 0.32, 0.2), (-0.16, 0.28, 0.15))):
        hk.box(f"qcrest{i}", (L, 0.1, h), (cx, 0, 0.72 + h / 2), "gd", stretch=False)


def rex_skull(d):
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bumpPO{side}", (0.3, 0.2, 0.16), (0.42, 0.36 * s, 0.7), "gdd", stretch=False)
        hk.box(f"bumpJ{side}", (0.36, 0.1, 0.2), (0.16, 0.49 * s, 0.06), "gd", stretch=False)
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)


RECIPE["extras"] = [round_crest, rex_skull]


def build():
    return assemble(RECIPE)
