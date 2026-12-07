"""Dimetrorex = Dimetrodon + Tyrannosaurus rex. Niedriger Dimetrodon-Spreizbeiner mit dem grossen Rückensegel
(Dornfortsätze, orange Bahnen), aber mit dem wuchtigen Kastenschädel des T. rex (Augenbrauen-Höcker, Wangenhöcker,
Fangzähne), tiefem Rex-Kiefer und Rex-Hals-Muskelwülsten. Rex-Grün mit orangem Segel. Plan Sprawler."""
from lib import *

A = load_recipe("Dimetrodon")
B = load_recipe("TyrannosaurusRex")

PAL = palette(
    (0.40, 0.58, 0.40),                 # g  Rex-Grün
    light=(0.96, 0.66, 0.30),           # gl Dimetrodon-Orange (Segel, Muskelflächen)
    dark=(0.62, 0.22, 0.14),            # gd Rotbraun (Streifen, Segelkante)
    darker=(0.28, 0.10, 0.08),          # gdd Segel-Dornen
    belly=(0.96, 0.88, 0.68),
    mouth=(0.84, 0.38, 0.44),
    eye=(0.98, 0.80, 0.14),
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
        hk.box(f"jscaleK{side}", (0.9, 0.04, 0.07), (0.95, 0.335 * s, -0.22), "gdd", jaw=True, lod=LOD_DETAIL)
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)
    hk.box("jscaleKb", (1.0, 0.36, 0.04), (0.6, 0, -0.37), "b", jaw=True, lod=LOD_DETAIL)
    for k, x in enumerate((1.18, 1.5)):
        hk.box(f"bumpN{k}", (0.16, 0.18, 0.08), (x, 0, 0.5), "gdd", lod=LOD_DETAIL, uniform=True)
    # Nackenmuskeln wie beim Rex
    q = along(d, "neck", 0.5)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"sscaleNk{side}", (0.5, 0.06, q["h"] * 0.5), (0, s * (q["w"] / 2 + 0.02), q["h"] * 0.1), "gl",
              q["joint"], frame=fr)


RECIPE = hybrid(
    A, B, id="Dimetrorex", plan="Sprawler",
    head="b", spine="a", limbs="a",
    features=["a:*"],
    extras=[rex_skull],
    palette=PAL,
    base_scale=1.0,
    head_kw=dict(scale=1.0, width=1.05, height=1.05, jaw_open=20, bumps=3, tooth_len=1.1, tilt=-4),
)


def build():
    return assemble(RECIPE)
