"""Therizitops – Hybrid aus Therizinosaurus und Triceratops (Stärke: hohe Verteidigung). Bauplan Raptor.

Konzept: "Schildträger": ein fast senkrecht aufgerichteter, bärenhafter Therizinosaurus mit Federkleid und
Topfbauch, auf dessen langem Hals ein Triceratops-Kopf mit riesigem Nackenschild und drei Hörnern sitzt. Die
langen Arme mit den Sensenklauen tragen zusätzlich Knochenschilde wie Armschienen (Hybrid) – vorne gehalten
wie eine Deckung. Steht auf stämmigen Huf-Füssen, der kurze Schwanz stützt nach hinten ab.

Eltern-Merkmale:
- Therizinosaurus: aufrechter Zweibeiner mit dickem Bauch und langem Hals, sehr lange Arme mit drei riesigen
  Sensenklauen, Federkleid (Rumpf, Hals) und Federn am Schwanz.
- Triceratops: grosser Schnabelkopf, breiter Nackenschild mit Randzacken und Innenfeld, zwei lange
  Stirnhörner + Nasenhorn, Huf-Füsse.
Hybrid-Eigenheit: Arm-Schilde: auf beiden Unterarmen sitzt ein Knochenschild mit Randzacken (wie ein kleiner
Nackenschild); neue Haltung: Rumpf steht ca. 45 Grad aufrecht wie bei einem Bären.
Eigene Palette: Rost-Braun mit Elfenbein-Schild, Schokoladen-Streifen und grünem Auge.
"""
from lib import *


def scythe_claws(d):
    """Sensenklauen (Therizinosaurus): 3 grosse, nach unten gebogene Klingen je Hand."""
    for sd, s in SIDES:
        W = d.anchors[f"hand_{sd}"]
        for k in range(3):
            fan = (k - 1)
            start = vadd(W, (0.1, s * 0.07 * fan, -0.05))
            curved_horn(d, f"scythe{sd}{k}", start, (1.0, s * 0.12 * fan, -0.45 - 0.1 * abs(fan)),
                        1.35 - 0.2 * abs(fan), 0.12, 2, -22, None, "w", "w", "gdd", f"ArmLower{sd}", taper=0.45,
                        collar=False)


def arm_shields(d):
    """Hybrid: Knochenschild auf jedem Unterarm (Innenfeld hell, Rand rostbraun, 3 Randzacken)."""
    for sd, s in SIDES:
        E, W = d.anchors[f"elbow_{sd}"], d.anchors[f"hand_{sd}"]
        j = f"ArmLower{sd}"
        out = (0, s * 0.2, 0)
        d.beam(f"ashield{sd}", vadd(vlerp(E, W, 0.05), out), vadd(vlerp(E, W, 0.95), out), 0.08, 0.8, "g", j)
        d.beam(f"ashin{sd}", vadd(vlerp(E, W, 0.15), (0, s * 0.25, 0)), vadd(vlerp(E, W, 0.85), (0, s * 0.25, 0)),
               0.04, 0.55, "gl", j)
        for k, t in enumerate((0.2, 0.5, 0.8)):
            p = vadd(vlerp(E, W, t), (0, s * 0.2, 0.38))
            d.spike(f"ashsp{sd}{k}", 0.1, 0.2, p, (0, s * 0.3, 1), "gdd", j, lod=LOD_CORE if k == 1 else LOD_DETAIL)


PAL = palette(
    (0.55, 0.30, 0.22),            # g  Rost-Braun
    light=(0.95, 0.86, 0.64),      # gl Elfenbein: Schild-Innenfeld, Federn
    dark=(0.30, 0.16, 0.12),       # gd Schokolade: Streifen, Federn, Flecken
    darker=(0.14, 0.08, 0.06),     # gdd Schild-Randzacken, Hornbasis
    belly=(0.96, 0.90, 0.76),      # b  Hörner (Horn), Bauch
    belly_dark=(0.82, 0.68, 0.42), # bd Schnabel
    mouth=(0.82, 0.40, 0.42),
    eye=(0.55, 0.90, 0.30),
)

RECIPE = dict(
    id="Therizitops",
    plan="Raptor",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=3, tail_len=1.9, body_len=2.1, neck_len=1.4, hip_x=-0.6,
                        back_z=2.5, body_rise=1.85, body_curve=1.0, body_arch=0.12, body_w=1.65, body_h=1.45,
                        tail_base=0.66, tail_end=0.18, tail_lift=-1.2, tail_bend=1.4, neck_angle=72,
                        neck_bend=-14, neck_w=0.74, neck_end=0.62),
        tail_joints=2, belly_from=2, hip_u=0.15, shoulder_u=0.85, stripes_on=("body",), scales_on=(),
        muscles_on=(),
    ),
    head=C(ceratopsian_head, scale=0.74, tilt=-14, jaw_open=10, cheek_horns=True),
    limbs=[
        C(arms, style="long", length=1.85, thick=1.25, claws=1, claw_len=0.5, upper_a=-40, lower_a=-2, hand_a=-25,
          feathers=0),
        C(biped_legs, stride=(14, -10), scale=1.2, thick=1.15, thigh=0.95, shin=0.95, meta=0.7, foot="hoof",
          toes=3, foot_len=1.2, toe_spread=1.2),
    ],
    features=[
        C(frill, width=2.3, height=1.6, tilt=38, curve=7, rows=4, rim=9, scale=0.95),
        C(horns, where="brow", length=1.15, base=0.16, segs=2, up=30, out=12, curve=-8),
        C(horns, where="nose", length=0.4, base=0.14, segs=1, up=70, out=0, curve=-10),
        C(feather_coat, regions=("body", "neck"), n=3, n_neck=2, rows=(55.0,), length=0.5, width=0.32, lift=18,
          role="gd", role2="g"),
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=2, length=0.6, width=0.2, spread=25, lift=8,
          role="gl", role2="gd"),
    ],
    extras=[scythe_claws, arm_shields],
)


def build():
    return assemble(RECIPE)
