"""Archaeonychus = Archaeopteryx + Deinonychus (Stärke: Sprung- und Flugangriff). Bauplan Avian.

Konzept: Mantel-Greif. Ein grosser, schwerer Raptor-Vogel steht geduckt über seiner Beute: die riesigen
Federflügel sind nach vorne-unten bis fast auf den Boden gesenkt (Mantel-Haltung wie ein Greifvogel), der lange
Federschwanz ist hoch über den Rücken gebogen.
- Archaeopteryx: Federflügel mit drei Fingerkrallen, lange Schwanzfahne aus Federpaaren (eine je Wirbel),
  runder Urvogel-Schädel (bird_skull) mit kleinen Zähnen.
- Deinonychus: schwerer Raptor-Körperbau, riesige Sichelkrallen (Beine style="raptor"), kantige Brauenwülste,
  Federschopf, gestreiftes Federkleid.
- Hybrid-Eigenheit: Mantel-Haltung (Flügel als Zelt bis zum Boden) und der im Bogen aufgestellte Fächerschwanz.
Palette: Elster-Look – blauschwarzes Gefieder mit weissen Flügelfeldern und rostroten Binden, rote Augen.
"""
from lib import *

PAL = palette(
    (0.16, 0.18, 0.27),            # g  Blauschwarz
    light=(0.93, 0.93, 0.90),      # gl Weiss: Flügelfelder, Federbinden
    dark=(0.86, 0.42, 0.16),       # gd Rostrot: Schwungfedern, Streifen, Brauen
    darker=(0.06, 0.06, 0.10),     # gdd Federspitzen, Krallenbasis
    belly=(0.95, 0.92, 0.84),
    belly_dark=(0.66, 0.66, 0.70),
    mouth=(0.84, 0.36, 0.42),
    eye=(1.0, 0.30, 0.14),         # am Rot
)


def brow_ridges(d):
    """Deinonychus-Brauenwülste: kantige Leisten über den Augen + Wangenkante."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"dbrow{side}", (0.4, 0.14, 0.1), (0.2, 0.25 * s, 0.5), "gd", stretch=False)
        hk.box(f"dbrowt{side}", (0.18, 0.1, 0.08), (0.08, 0.26 * s, 0.57), "gdd", stretch=False)
        hk.box(f"dcheek{side}", (0.32, 0.05, 0.12), (0.0, 0.29 * s, 0.08), "gd", stretch=False, lod=LOD_DETAIL)


def tail_fan(d):
    """Archaeopteryx-Schwanzfahne am hochgebogenen Schwanz: je Wirbel ein Federpaar, Spitzen dunkel."""
    for i in range(6):
        u = 0.04 + 0.7 * i / 5
        q = along(d, "tail", u)
        L = 0.9 - 0.06 * i
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.3, 0.0)))
            end = vadd(base, R(q["a"], (-L * 0.85, s * L * 0.42, 0.0)))
            d.beam(f"tf{sd}{i}", base, end, 0.2, 0.04, "gd" if i % 2 == 0 else "gl", q["joint"])
            if i % 2 == 0:
                tip = vadd(end, R(q["a"], (-0.12, s * 0.05, 0.0)))
                d.beam(f"tft{sd}{i}", end, tip, 0.2, 0.045, "gdd", q["joint"], lod=LOD_DETAIL)
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    d.beam("tfend", tip, vadd(tip, R(q["a"], (-0.7, 0, 0))), 0.24, 0.04, "gl", d.spine.last_tail_joint)


RECIPE = dict(
    id="Archaeonychus", plan="Avian", base_scale=1.1,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=2.6, body_len=1.8, neck_len=0.75, hip_x=-0.6,
                        back_z=2.05, body_rise=-0.12, body_curve=1.0, body_w=0.9, body_h=0.92, tail_base=0.5,
                        tail_end=0.1, tail_lift=2.1, tail_bend=1.8, neck_angle=18, neck_bend=-12, neck_w=0.52,
                        neck_end=0.44),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.82, stripes_on=("body",), scales_on=(),
    ),
    head=C(bird_skull, scale=0.9, snout=1.2, height=1.05, width=1.0, tilt=-18, jaw_open=18, tooth_len=1.3),
    limbs=[
        C(wings, style="feather", span=2.9, chord=1.45, sweep=-28, dihedral=-40, wrist=0.4, claws=3, bone=0.12,
          feather_count=7, shoulder=None,
          roles=dict(bone="g", feather="gd", feather2="gl", tip="gdd", covert="g", nail="w")),
        C(biped_legs, style="raptor", stride=(24, -14), scale=0.96, thick=1.0, foot="claw", toes=3),
    ],
    features=[
        C(feather_coat, regions=("body", "neck", "thigh"), n=3, n_neck=2, n_thigh=2, rows=(55.0,),
          length=0.4, width=0.4, role="g", role2="gd"),
        C(feather_crest, n=4, length=0.5, width=0.1, lift=30, role="gd", role2="gl"),
    ],
    extras=[brow_ridges, tail_fan],
)


def build():
    return assemble(RECIPE)
