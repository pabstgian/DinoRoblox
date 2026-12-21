"""Eocoptodon = Eoraptor + Procoptodon (Stärke: Sprungtritte, sehr schnell). Bauplan Ornithopod.

Konzept: Känguru-Echse. Der aufrecht sitzende Körper des Riesen-Kurzgesichtskängurus mit den gewaltigen
Sprungbeinen und dem Dreibein-Stand auf dem Schwanz, aber vorne ein grüner Eoraptor-Kopf mit Riesenaugen und
kleinen Zähnen (dazu die langen Känguru-Ohren) und hinten ein schuppiger grüner Echsenschwanz mit heller
Punktreihe. Die Hände sind Eoraptor-Greifhände mit drei Krallenfingern.
Eltern-Merkmale:
  Eoraptor    – basal-Schädel mit kurzer rundlicher Schnauze, grossen Augen und kleinen Zähnen, Greifhand mit
                3 Krallenfingern (grasp3), schuppiger Schwanz mit heller Punktreihe, Gelbgrün.
  Procoptodon – aufrechter Rumpf mit hellem Bauch und Beutelsaum, riesige Sprungbeine mit langem Fuss und einer
                grossen Zehe, kräftige Oberschenkel, Dreibein-Stand auf dem Schwanz, lange Ohren, sandbraunes Fell
                mit dunklem Rückenstreifen.
Hybrid-Eigenheit: Echsenkopf mit Känguru-Ohren und Fellkragen, halb Fell (Rumpf, Beine) halb Schuppen (Kopf,
Schwanz); Sprungtritt-Stärke über die riesigen Hinterbeine.
Palette: Sandbraun (Procoptodon) für Fell, Gelbgrün (Eoraptor) für Kopf und Schwanz, dunkle Zehen.
"""
from lib import *
from hybrids._q2_tools import autolod, diet, mod

ROO = mod("Procoptodon")
EORA = mod("Eoraptor")

PAL = palette(
    (0.70, 0.46, 0.28),            # g  Sandbraun (Procoptodon-Fell)
    light=(0.68, 0.76, 0.32),      # gl Gelbgrün (Eoraptor): Kopf, Schwanz
    dark=(0.45, 0.27, 0.16),       # gd Dunkelbraun: Rückenstreifen, Fellsäume
    darker=(0.20, 0.28, 0.10),     # gdd Dunkelgrün: Zehen, Schwanzspitze, Schuppen
    belly=(0.94, 0.88, 0.72),      # b  heller Bauch, Rückenpunkte
    belly_dark=(0.80, 0.66, 0.48), # bd Beutelsaum, Lippen
    mouth=(0.90, 0.46, 0.48),
    eye=(0.35, 0.80, 0.95),
)


def roo_ears(d):
    """Lange Känguru-Ohren auf dem Eoraptor-Schädel (aufrecht, leicht gespreizt) + Fellkragen am Hinterkopf."""
    hk = d.head
    for side, s in SIDES:
        er = rot(roll(-16 * s), pitch(-18))
        hk.box(f"ear{side}", (0.1, 0.24, 0.62), (0.02, 0.2 * s, 0.78), "g", stretch=False, rot_=er)
        hk.box(f"earin{side}", (0.05, 0.15, 0.44), (0.07, 0.2 * s, 0.76), "p", stretch=False, rot_=er,
               lod=LOD_DETAIL)
        hk.box(f"eartip{side}", (0.11, 0.2, 0.14), (-0.02, 0.23 * s, 1.08), "gd", stretch=False, rot_=er)
    hk.box("furcap", (0.42, 0.5, 0.12), (0.05, 0, 0.47), "g", stretch=False)


def lizard_ends(d):
    """Schuppen-Teile grün: Kopf, Kiefer und Schwanz bekommen Eoraptor-Gelbgrün statt Fell-Braun."""
    for p in d.parts:
        if (p.joint in ("Head", "Jaw") or p.joint.startswith("Tail")) and p.role == "g" \
                and not p.name.startswith(("ear", "furcap")):
            p.role = "gl"


RECIPE = dict(
    id="Eocoptodon", plan="Ornithopod", base_scale=0.72,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.0, body_len=1.15, neck_len=0.6, hip_x=-0.4,
                        back_z=1.75, body_rise=1.85, body_curve=1.0, body_arch=-0.08, body_w=1.2, body_h=1.15,
                        tail_base=0.5, tail_end=0.1, tail_lift=-1.1, tail_bend=0.6, neck_angle=46, neck_bend=-12,
                        neck_w=0.56, neck_end=0.46),
        tail_joints=3, neck_joints=1, belly_from=2, hip_u=0.12, shoulder_u=0.82,
        stripes_on=(), scales_on=("tail",), muscles_on=("body",), scale_size=0.8,
    ),
    head=C(basal_skull, scale=0.78, snout=0.75, height=1.1, width=1.0, jaw_open=14, tilt=-6, eye_size=1.45,
           tooth_len=0.7),
    limbs=[
        C(biped_legs, stride=(57, 53), scale=1.0, thick=1.0, thigh=1.0, shin=1.45, meta=2.1, knee=-118,
          ankle=150, foot="claw", toes=1, dew=False, foot_len=1.5),
        C(arms, style="grasp3", length=1.25, thick=1.0, claw_len=1.4, upper_a=-62, lower_a=-12, hand_a=-30),
    ],
    features=[],
    extras=[roo_ears, ROO.roo_body, EORA.back_dots, lizard_ends, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
