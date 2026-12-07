"""Baryonyx – "schwere Kralle", der kleine Fischjäger am Ufer. Unterschiede zu den Verwandten:
- kleiner (base_scale 0.9) und gedrungen, tief geduckt: waagrechter Rumpf, kurze kräftige Beine mit gebeugten Knien
  (Suchomimus: hochbeinig und aufrecht; Spinosaurus: riesig).
- KEIN Rückenkamm, kein Segel, keine Rückenschuppen: glatte Rückenlinie.
- kurzer, S-förmiger Hals (erst steil hoch, dann nach vorne), Kopf zum Wasser gesenkt.
- Krokodilschnauze mit kleinem Kamm auf der Nase.
- riesige, gebogene Daumenkralle (Namensgeber), deutlich grösser als die übrigen Finger; Arme nach vorne
  gestreckt wie zum Zuschlagen.
Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.56, 0.62, 0.30),            # g  Olivgrün
    light=(0.74, 0.78, 0.44),
    dark=(0.34, 0.27, 0.14),       # gd braune Streifen
    darker=(0.14, 0.12, 0.07),
    belly=(0.92, 0.88, 0.66),
    mouth=(0.78, 0.38, 0.40),
    eye=(0.98, 0.60, 0.10),
)


def thumb_claws(d):
    """Die berühmte riesige Daumenkralle: dunkle Krallenbasis + 2 gebogene Krallenglieder."""
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        j = f"ArmLower{side}"
        p1 = vadd(h, (0.06, s * 0.1, 0.06))
        p2 = vadd(p1, (0.34, s * 0.04, 0.12))
        d.box(f"thumbbase{side}", (0.16, 0.14, 0.16), p1, "gdd", j)
        d.beam(f"thumbb{side}", p1, p2, 0.17, 0.19, "w", j)
        d.spike(f"thumb{side}", 0.17, 0.75, p2, (0.55, s * 0.08, -0.85), "w", j)


def nose_crest(d):
    """Kleiner dreieckiger Kamm mitten auf der Nase (vor den Augen, hinter den Nasenlöchern)."""
    hk = d.head
    for k, h in enumerate((0.1, 0.2, 0.3, 0.14)):
        hk.box(f"ncrest{k}", (0.14, 0.08, h), (1.05 + 0.15 * k, 0, 0.45 + h / 2), "gdd", stretch=False)


RECIPE = dict(
    id="Baryonyx",
    plan="BigTheropod",
    # Grösse: 0.9 = kleiner als Rex, Suchomimus und Spinosaurus. Nur hier ändern.
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        # waagrecht und tief; Hals S-förmig (steil hoch, dann nach vorne), Kopf gesenkt
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.4, body_len=2.0, neck_len=1.3, hip_x=-0.95,
                        back_z=1.6, body_rise=-0.12, body_curve=1.5, body_w=1.08, body_h=1.12, tail_base=0.74,
                        tail_end=0.14, tail_lift=0.05, tail_bend=1.3, neck_angle=68, neck_bend=-84, neck_w=0.6,
                        neck_end=0.5),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86, scales_on=(),
    ),
    head=C(theropod_head, scale=0.84, snout=1.5, width=0.6, height=0.8, jaw_open=14, tilt=-10, teeth=True,
           brow_horns=False, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.05, thick=1.4, claws=2, claw_len=0.8, upper_a=-30, lower_a=-5, hand_a=-35),
        C(biped_legs, stride=(18, -12), foot="claw", toes=3, dew=True, thick=1.15, scale=0.82, knee=-55, ankle=70),
    ],
    features=[],
    extras=[thumb_claws, nose_crest],
)


def build():
    return assemble(RECIPE)
