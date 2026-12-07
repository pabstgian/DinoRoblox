"""Therizorex = Therizinosaurus + Tyrannosaurus rex. Bauplan Raptor.

Konzept: fast senkrecht aufgerichteter Oberkörper mit dickem Bauch (Therizino-Haltung), langer S-Hals mit
Rex-Schädel obendrauf, riesige Sensenklauen an langen Armen, kurzer hängender Schwanz.
Eltern-Merkmale:
- Therizinosaurus: aufrechter Rumpf mit Fassbauch, langer Hals, lange Arme mit 3 Sensenklauen, Federkleid an
  Rumpf und Armen, kurzer Schwanz.
- Rex: tyrant_skull mit Bananenzähnen, Säulenbeine mit Keil-Muskel und Krallenfüssen.
Hybrid-Eigenheit: Rex-Fresskopf auf Giraffen-S-Hals; Klauen doppelt gestaffelt (2 Paare Sensen je Hand).
Stärke "zwei Treffer pro Angriff": zwei Klauen-Reihen je Hand.
Palette: Ocker-Orange mit cremefarbenen Federn und dunkelbraunen Bändern.
"""
import re

from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.80, 0.50, 0.18),            # g  Ocker-Orange
    light=(0.97, 0.88, 0.62),      # gl Federn creme
    dark=(0.42, 0.22, 0.10),       # gd Bänder
    darker=(0.22, 0.12, 0.06),
    belly=(0.97, 0.92, 0.78),
    mouth=(0.84, 0.36, 0.40),
    eye=(0.55, 0.95, 0.25),
)


def trim_low(*pats):
    """extras-Fabrik: Kern-Teile, deren Name auf ein Muster passt, werden LOD_DETAIL (nur detail=full)."""
    rx = re.compile("|".join(pats))

    def _trim(d):
        for p in d.parts:
            if p.lod == LOD_CORE and rx.fullmatch(p.name):
                p.lod = LOD_DETAIL
    return _trim


def scythes(d):
    """Je Hand 3 lange Sensenklauen + 2 kürzere davor (zweite Reihe)."""
    for sd, s in SIDES:
        W = d.anchors[f"hand_{sd}"]
        for k in range(3):
            fan = k - 1
            curved_horn(d, f"scythe{sd}{k}", vadd(W, (0.1, s * 0.08 * fan, -0.05)),
                        (1.0, s * 0.12 * fan, -0.55 - 0.1 * abs(fan)), 1.7 - 0.25 * abs(fan), 0.14, 2, -24, None,
                        "w", "w", "gdd", f"ArmLower{sd}", taper=0.45, collar=False)
        for k in range(2):
            curved_horn(d, f"scythb{sd}{k}", vadd(W, (-0.05, s * (0.06 - 0.12 * k), 0.05)),
                        (1.0, s * (0.1 - 0.2 * k), -0.2), 0.9, 0.1, 2, -22, None, "w", "w", "gdd", f"ArmLower{sd}",
                        taper=0.5, collar=False)


RECIPE = dict(
    id="Therizorex", plan="Raptor",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=3, tail_len=1.9, body_len=1.9, neck_len=1.9, hip_x=-0.8,
                        back_z=2.55, body_rise=1.9, body_curve=1.0, body_arch=0.0, body_w=1.65, body_h=1.45,
                        tail_base=0.65, tail_end=0.14, tail_lift=-0.55, tail_bend=1.2, neck_angle=58,
                        neck_bend=-32, neck_w=0.72, neck_end=0.62),
        tail_joints=2, belly_from=2, hip_u=0.15, shoulder_u=0.85, profile="round", belly_drop=0.42,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    head=C(tyrant_skull, scale=0.74, tilt=-16, jaw_open=20),
    limbs=[
        C(arms, style="long", length=1.9, thick=1.25, claws=1, claw_len=0.4, upper_a=-62, lower_a=-28,
          hand_a=-20, feathers=3, roles=dict(nail="w", feather="gl", feather2="gd")),
        C(biped_legs, style="pillar", stride=(14, -10), scale=1.05, thick=0.95, foot="claw", toes=3, dew=True),
    ],
    features=[
        C(feather_coat, regions=("body", "neck"), n=3, n_neck=2, rows=(55.0,), length=0.5, width=0.4,
          role="gl", role2="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.6, n=2, length=0.55, width=0.2, spread=25, lift=8),
        C(feather_crest, n=3, length=0.5, width=0.12),
    ],
    extras=[scythes, trim_low(r"s\d+st1", r"ftht\w\d", r"s\d+hl[LR]", r"scythb[LR]\d1"), diet(246)],
)


def build():
    return assemble(RECIPE)
