"""Compsorex = Compsognathus + Tyrannosaurus rex. Hühnergrosser Compsognathus-Körper (lange Beine, langer dünner
Schwanz, Flecken) mit einem viel zu grossen T.-rex-Schädel (Augenbrauen-Höcker, Wangenhöcker, Fangzähne) und den
winzigen Rex-Ärmchen. Goldbraun mit dunklen Tupfen. Plan Raptor (Körperbau Compsognathus)."""
from lib import *

A = load_recipe("Compsognathus")
B = load_recipe("TyrannosaurusRex")

PAL = palette(
    (0.80, 0.62, 0.30),                 # g  Goldbraun
    light=(0.92, 0.78, 0.48),
    dark=(0.46, 0.28, 0.14),            # gd Compsognathus-Braun
    darker=(0.26, 0.16, 0.10),
    belly=(0.98, 0.92, 0.74),
    mouth=(0.84, 0.38, 0.44),
    eye=(0.98, 0.52, 0.12),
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
    hk.box("jscaleKb", (1.0, 0.36, 0.04), (0.6, 0, -0.37), "b", jaw=True, lod=LOD_DETAIL)
    for k, x in enumerate((1.18, 1.5)):
        hk.box(f"bumpN{k}", (0.16, 0.18, 0.08), (x, 0, 0.5), "gdd", lod=LOD_DETAIL, uniform=True)


RECIPE = hybrid(
    A, B, id="Compsorex", plan="Raptor",
    head="b", spine="a", limbs="a",
    features=["a:spots"],
    extras=[rex_skull],
    palette=PAL,
    base_scale=0.62,
    head_kw=dict(scale=0.95, width=1.05, height=1.05, jaw_open=20, bumps=3, tooth_len=1.1, tilt=-6),
    limbs_kw=dict(arms=dict(style="short", length=0.9, thick=0.8, claws=2)),
)


def build():
    return assemble(RECIPE)
