"""Compsognathus – Archetyp "basal" (wie Coelophysis), winzig und hühnergross. Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull: kleiner spitzer Schädel mit Knick im Oberkiefer, grosse Augen.
- Körper spine_preset("basal"), aber winzig und rundlich: kurzer Rumpf, mittellanger S-Hals, sehr langer
  dünner Schwanz, der leicht nach oben getragen wird.
- Federflaum feather_coat (eine Reihe, Rumpf, Hals, Schwanz, abgespreizt) + Federquaste an der
  Schwanzspitze (extras).
- Arme style="grasp3" (kurz), Beine style="bird" (dünn, lange Zehen, Hallux).
Form-Unterschiede zu den Verwandten: kleinstes Tier der Familie, Flaum macht die Rückenlinie zackig, Quaste an
der Schwanzspitze, Vogelbeine (Eoraptor: nackt, kurzer Schwanz, grosser Kopf; Coelophysis: gross und glatt).
Gelbgrün mit braunen Flecken. Hybride (Compsorex) bauen weiter auf der alten Fassung (HYBRID_RECIPE unten,
unverändert) auf.
"""
from lib import *

# ---------------------------------------------------------------- alte Fassung (für Hybride, nicht ändern)
PAL_V1 = palette(
    (0.72, 0.78, 0.36),
    light=(0.86, 0.90, 0.54),
    dark=(0.42, 0.50, 0.20),
    darker=(0.30, 0.22, 0.12),
    belly=(0.98, 0.94, 0.78),
    mouth=(0.88, 0.44, 0.46),
    eye=(0.96, 0.52, 0.12),
)

HYBRID_RECIPE = dict(
    id="Compsognathus", plan="Raptor", base_scale=0.6,
    palette=PAL_V1,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.6, body_len=1.5, neck_len=0.7, hip_x=-0.55,
                        back_z=1.9, body_rise=0.15, body_curve=1.0, body_w=0.62, body_h=0.66, tail_base=0.4,
                        tail_end=0.07, tail_lift=0.1, tail_bend=0.8, neck_angle=55, neck_bend=-30, neck_w=0.34,
                        neck_end=0.3),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.55, snout=1.2, height=0.8, width=0.8, jaw_open=14, brow_horns=False, bumps=0,
           eye_size=1.4, tooth_len=0.8),
    limbs=[
        C(arms, style="long", length=0.75, thick=0.7, claws=2, claw_len=0.9, upper_a=-40, lower_a=-50, hand_a=-30),
        C(biped_legs, stride=(18, -10), scale=0.82, thick=0.6, meta=1.5, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=9, size=0.13, role="gdd", seed=5, lod=LOD_CORE),
    ],
)

# ---------------------------------------------------------------- neue Fassung
PAL = PAL_V1


def tail_tassel(d):
    """Federquaste an der Schwanzspitze: Fächer aus 5 schmalen Federn nach hinten-oben/-unten."""
    q = along(d, "tail", 0.06)
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    for k, (dz, ln) in enumerate(((0.32, 0.4), (0.14, 0.5), (0.0, 0.56), (-0.14, 0.5), (-0.3, 0.38))):
        base = vadd(tip, R(q["a"], (0.25, 0, 0)))
        d.beam(f"tassel{k}", base, vadd(base, R(q["a"], (-ln, 0, dz))), 0.1, 0.035, "gl" if k % 2 == 0 else "gd", j)


RECIPE = dict(
    id="Compsognathus", plan="Raptor", base_scale=0.6,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, n_neck=2, tail_len=4.3, body_len=1.4, body_w=0.66, body_h=0.72,
                       back_z=1.85, body_rise=0.2, body_curve=1.2, tail_base=0.4, tail_end=0.05, tail_lift=0.55,
                       tail_bend=1.6, neck_len=1.0, neck_w=0.36, neck_end=0.3, neck_angle=60, neck_bend=-34,
                       scales_on=()),
    head=C(basal_skull, scale=0.6, snout=1.05, height=0.95, width=0.95, jaw_open=12, tilt=-6, eye_size=1.45,
           tooth_len=0.8),
    limbs=[
        C(arms, style="grasp3", length=0.75, thick=0.7, claw_len=0.9),
        C(biped_legs, style="bird", stride=(22, -12), scale=0.84, thick=0.95, foot="claw", toes=3),
    ],
    features=[
        C(feather_coat, regions=("body", "neck", "tail"), n=3, n_neck=2, rows=(55.0,),
          length=0.5, width=0.46, lift=40.0, u_from=0.15, u_to=0.95),
        C(spots, kinds=("body", "tail", "neck"), n=7, size=0.12, role="gdd", seed=5, lod=LOD_DETAIL),
    ],
    extras=[tail_tassel],
)


def build():
    return assemble(RECIPE)
