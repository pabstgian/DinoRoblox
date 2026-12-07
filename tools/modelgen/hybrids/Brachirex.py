"""Brachirex = Brachiosaurus + Tyrannosaurus rex. Riesiger Giraffen-Sauropode (fast senkrechter Hals, lange
Vorderbeine, Säulenbeine, Widerristbuckel, Nackenkamm, Flecken) der oben statt des Sauropoden-Köpfchens den wuchtigen
Kastenschädel mit Fangzähnen und Höckern des T. rex trägt. Teal mit dunkelgrünen Rex-Tönen. Plan Sauropod."""
from lib import *

A = load_recipe("Brachiosaurus")
B = load_recipe("TyrannosaurusRex")

PAL = palette(
    (0.30, 0.58, 0.54),                 # g  Brachiosaurus-Teal
    light=(0.56, 0.78, 0.60),           # gl Rex-Hellgrün
    dark=(0.14, 0.36, 0.34),
    darker=(0.08, 0.22, 0.22),
    belly=(0.93, 0.88, 0.72),
    mouth=(0.84, 0.38, 0.44),
    eye=(0.98, 0.76, 0.16),
)


def rex_skull(d):
    """Rex-Schädel-Details: Postorbital-/Wangenhöcker, Kiefer-Kiel, Nasenhöcker (kopf-lokal)."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bumpPO{side}", (0.3, 0.2, 0.16), (0.42, 0.36 * s, 0.7), "gdd", stretch=False)
        hk.pyramid(f"bumpPOt{side}", (0.16, 0.14, 0.12), (0.42, 0.36 * s, 0.82), "gdd", stretch=False, lod=LOD_DETAIL)
        hk.box(f"bumpJ{side}", (0.36, 0.1, 0.2), (0.16, 0.49 * s, 0.06), "gd", stretch=False)
        hk.pyramid(f"bumpJt{side}", (0.14, 0.12, 0.12), (0.12, 0.5 * s, -0.08), "gdd", stretch=False,
                   rot_=flip_down(), lod=LOD_DETAIL)
        hk.box(f"nridL{side}", (0.55, 0.08, 0.07), (0.98, 0.31 * s, 0.47), "gdd", lod=LOD_DETAIL)
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)
    for k, x in enumerate((1.18, 1.5)):
        hk.box(f"bumpN{k}", (0.16, 0.18, 0.08), (x, 0, 0.5), "gdd", lod=LOD_DETAIL, uniform=True)


keep = [e for e in A["extras"] if e.__name__ in ("shape_legs", "neck_crest", "withers")]

RECIPE = hybrid(
    A, B, id="Brachirex", plan="Sauropod",
    head="b", spine="a", limbs="a",
    features=[C(spots, kinds=("body", "neck"), n=8, size=0.26, role="gl", seed=7, top=False)],
    extras=keep + [rex_skull],
    palette=PAL,
    base_scale=0.85,
    head_kw=dict(scale=0.85, width=1.0, height=1.0, jaw_open=22, bumps=3, tooth_len=1.1, tilt=-26),
    spine_kw=dict(stripes_on=("tail", "body"), scales_on=()),
)


def build():
    return assemble(RECIPE)
