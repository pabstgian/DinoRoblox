"""Compsorex = Compsognathus + Tyrannosaurus rex. Bauplan Raptor.

Konzept: Chibi-Mini-Körper (rundes Rümpfchen, kurze Vogelbeine, aufgerollter Schwanz) mit einem gigantischen
Rex-Kopf, der etwa 40 % der Körperlänge ausmacht.
Eltern-Merkmale:
- Compsognathus: winzig (base_scale klein), dünne Vogelbeine mit Hallux, langer dünner Schwanz, Flecken.
- Rex: tyrant_skull mit Bananenzähnen und Augenhöckern, Winzig-Ärmchen mit 2 Fingern.
Hybrid-Eigenheit: Kopf grösser als der ganze Rumpf, Riesenaugen, Schwanz zur Sichel nach oben gebogen.
Stärke "klein, schnell, weicht aus": winzig, flinke Vogelbeine.
Palette: Zitronengelb mit schwarzen Wespen-Bändern.
"""
from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.94, 0.80, 0.20),            # g  Zitronengelb
    light=(0.99, 0.93, 0.52),
    dark=(0.14, 0.12, 0.10),       # gd Wespen-Bänder schwarz
    darker=(0.30, 0.18, 0.08),
    belly=(0.99, 0.96, 0.84),
    mouth=(0.88, 0.40, 0.44),
    eye=(0.95, 0.22, 0.14),
)


def bands(d):
    """Schwarze Ringe um Schwanz und Hals (Wespen-Muster)."""
    for k, (kind, u) in enumerate((("tail", 0.15), ("tail", 0.4), ("tail", 0.65), ("neck", 0.5))):
        q = along(d, kind, u)
        d.box(f"ring{k}", (0.12, q["w"] + 0.03, q["h"] + 0.03), (0, 0, 0), "gd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])))


RECIPE = dict(
    id="Compsorex", plan="Raptor", base_scale=0.62,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.1, body_len=1.15, neck_len=0.4, hip_x=-0.35,
                        back_z=1.6, body_rise=0.3, body_curve=1.0, body_w=0.8, body_h=0.85, tail_base=0.42,
                        tail_end=0.08, tail_lift=1.1, tail_bend=2.2, neck_angle=40, neck_w=0.55, neck_end=0.55),
        tail_joints=3, belly_from=3, hip_u=0.3, shoulder_u=0.85, profile="round", belly_drop=0.3, scales_on=(),
    ),
    head=C(tyrant_skull, scale=1.05, jaw_open=24, tilt=2, eye_size=1.35),
    limbs=[
        C(arms, style="short", claws=2, thick=0.9, length=0.7),
        C(biped_legs, style="bird", stride=(24, -16), scale=0.62, thick=0.9, foot="claw", toes=3),
    ],
    features=[
        C(spots, kinds=("body",), n=6, size=0.16, role="gdd", seed=5, lod=LOD_CORE),
    ],
    extras=[bands, diet(246)],
)


def build():
    return assemble(RECIPE)
