"""Iguanorex = Iguanodon + Tyrannosaurus rex. Bauplan Ornithopod (vierbeinig, Front*-Gelenke -> Vierbeiner-Gang).

Konzept: Vierbeiner mit langen Vorderbeinen (Schulter höher als die Hüfte, Rücken fällt nach hinten ab wie bei
einer Hyäne), riesige Daumen-Lanzen an den Vorderfüssen, Rex-Kopf vorne.
Eltern-Merkmale:
- Iguanodon: Daumenstachel (hier als Lanze nach vorn), Hufe, Rückenstachel-Reihe, Ornithopoden-Rumpf.
- Rex: tyrant_skull mit Bananenzähnen und Augenhöckern, Säulen-Hinterbeine mit Keil-Muskel und Krallen.
Hybrid-Eigenheit: Hyänen-Haltung mit hoher Schulter, Daumen-Lanzen nach vorne gerichtet.
Stärke "höhere Krit-Chance": lange spitze Lanzen.
Palette: Smaragdgrün mit gelbem Bauch und schwarzen Streifen.
"""
from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.22, 0.55, 0.34),            # g  Smaragd
    light=(0.52, 0.80, 0.50),
    dark=(0.08, 0.22, 0.14),       # gd Streifen fast schwarz
    darker=(0.05, 0.12, 0.08),
    belly=(0.98, 0.86, 0.36),      # b  Gelb
    mouth=(0.84, 0.36, 0.42),
    teeth=(0.97, 0.95, 0.86),
    eye=(0.98, 0.50, 0.10),
)


def thumb_lances(d):
    """Daumen-Lanze an jedem Vorderfuss: Knochensockel + langer Stachel schräg nach vorne-oben-aussen."""
    for side, s in SIDES:
        A = d.anchors[f"fankle_{side}"]
        j = f"FrontFoot{side}"
        d.box(f"thumbbase{side}", (0.2, 0.16, 0.2), vadd(A, (0.12, s * 0.18, -0.05)), "gdd", j)
        d.spike(f"thumb{side}", 0.2, 1.0, vadd(A, (0.18, s * 0.22, -0.02)), (0.85, s * 0.35, 0.3), "w", j)


RECIPE = dict(
    id="Iguanorex", plan="Ornithopod", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.3, body_len=2.6, neck_len=0.9, hip_x=-1.0,
                        back_z=1.55, body_rise=1.2, body_curve=1.0, body_arch=0.1, body_w=1.3, body_h=1.35,
                        tail_base=0.85, tail_end=0.14, tail_lift=-0.35, tail_bend=1.0, neck_angle=12, neck_bend=-8,
                        neck_w=0.88, neck_end=0.74),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.86, scales_on=(),
    ),
    head=C(tyrant_skull, scale=0.86, tilt=-12, jaw_open=20),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(style="pillar", scale=0.82, thick=1.0, foot="claw", toes=3, dew=False, knee=-36, ankle=46),
          front=dict(scale=1.18, thick=1.1, thigh=1.1, shin=1.1, meta=0.6, knee=22, ankle=-16, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(back_plates, n=8, kinds=("tail", "body", "neck"), u_from=0.45, u_to=0.95, height=0.42, parts=3,
          role="gd", tip_role="gdd", shape="spike", alternate=False),
    ],
    extras=[thumb_lances, diet(246)],
)


def build():
    return assemble(RECIPE)
