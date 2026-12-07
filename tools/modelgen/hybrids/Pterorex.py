"""Pterorex = Pteranodon + Tyrannosaurus rex. Pteranodon-Körper mit langen Segelflügeln, aber der Kopf ist der
wuchtige Rex-Zahnkopf mit dem langen Pteranodon-Knochenkamm nach hinten; statt Flugsaurier-Füssen hängen
kräftige Rex-Krallenbeine darunter und der Schwanz ist länger (Rex). Farben: Rex-Grün, orange Flughaut.
Bauplan Pterosaur."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Pteranodon")
REX = load_module("TyrannosaurusRex")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "gdd", "gl"))

RECIPE = hybrid(
    A, B, id="Pterorex", plan="Pterosaur",
    head="a", spine="b", limbs="b", features=[],
    palette=PAL,
    head_kw=dict(scale=0.92, tilt=-6, jaw_open=20, bumps=2, brow_horns=None),
)
RECIPE["base_scale"] = 1.0
RECIPE["spine"] = dict(
    path=spine_path(n_tail=4, n_body=3, n_neck=2, tail_len=2.0, body_len=1.5, neck_len=0.9,
                    hip_x=-0.55, back_z=2.0, body_rise=0.12, body_curve=1.0, body_w=0.78, body_h=0.72,
                    tail_base=0.46, tail_end=0.1, tail_lift=-0.1, tail_bend=1.2,
                    neck_angle=48, neck_bend=-34, neck_w=0.58, neck_end=0.52),
    tail_joints=2, belly_from=2, hip_u=0.12, shoulder_u=0.78, stripes_on=("tail", "body"), scales_on=(),
)
# Flügel von Pteranodon behalten, Flugsaurier-Füsse durch Rex-Krallenbeine ersetzen
wing = B["limbs"][0]
RECIPE["limbs"] = [
    wing,
    C(biped_legs, stride=(-40, -48), scale=0.56, thick=1.15, knee=-34, ankle=55, foot="claw", toes=3, dew=True,
      foot_len=1.0),
]


def blade_crest(d, crest_len=1.0, crest_up=4.0):
    """Langer Knochenkamm (Pteranodon-Spitzhacke) nach hinten über dem Rex-Schädel."""
    import math
    hk = d.head
    e = math.radians(crest_up)
    dirl = (-math.cos(e), 0.0, math.sin(e))
    p = (0.1, 0.0, 0.66)
    segs = ((0.55, 0.46), (0.5, 0.38), (0.48, 0.3), (0.45, 0.22), (0.4, 0.15))
    for i, (L, h) in enumerate(segs):
        L *= crest_len
        c = vadd(p, vmul(dirl, L / 2))
        hk.box(f"crest{i}", (L + 0.05, 0.1, h), c, "gd", rot_=pitch(-crest_up), stretch=False)
        if i % 2 == 0:
            hk.box(f"crestb{i}", (L * 0.8, 0.12, h * 0.28), vadd(c, (0, 0, -0.02)), "gl",
                   rot_=pitch(-crest_up), stretch=False, lod=LOD_DETAIL)
        p = vadd(p, vmul(dirl, L))
    hk.pyramid("crestt", (0.1, 0.08, 0.32), vadd(p, vmul(dirl, 0.13)), "gdd", rot_=rot_to_dir(dirl),
               stretch=False)


def rex_skull(d):
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bumpPO{side}", (0.3, 0.2, 0.16), (0.42, 0.36 * s, 0.7), "gdd", stretch=False)
        hk.box(f"bumpJ{side}", (0.36, 0.1, 0.2), (0.16, 0.49 * s, 0.06), "gd", stretch=False)
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)


RECIPE["extras"] = [blade_crest, rex_skull]


def build():
    return assemble(RECIPE)
