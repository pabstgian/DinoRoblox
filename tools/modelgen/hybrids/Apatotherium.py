"""Apatotherium – Hybrid aus Apatosaurus und Megatherium (Stärke: Riesenkrallen und Langhals, viel HP).
Bauplan Ornithopod (aufgerichtet auf zwei Beinen, Arme über arms()).

Konzept: "Langhals-Faultier": ein aufgerichtetes Riesenfaultier mit Birnen-Rumpf, Zottelfell und drei
riesigen Sichelkrallen an jedem Arm. Statt des kurzen Faultier-Halses wächst aus den Schultern der breite,
flache Apatosaurus-Hals schräg nach vorne-oben, vorne mit dem flachen, gesenkten Apatosaurus-Kopf. Hinten
liegt der lange, rostrote Apatosaurus-Peitschenschwanz am Boden und stützt das Tier wie ein Stativ.

Eltern-Merkmale:
- Apatosaurus: kurzer, sehr breiter und flacher Hals mit Kehlwülsten und seitlichen Halsrippen-Wülsten,
  breiter flacher Kopf nach unten gehalten, Hautkamm aus abgerundeten Hautlappen über Rücken und Schwanz,
  langer Schwanz, Rostbraun.
- Megatherium: aufgerichteter Birnen-Rumpf mit breiten Hüftpolstern, lange Arme mit Fellmantel und je drei
  riesigen gebogenen Sichelkrallen, kurze stämmige Hinterbeine mit Krallenfüssen, dunkle Augenmaske,
  graubraunes Zottelfell mit hellem Brustlatz.
Hybrid-Eigenheit: Sauropoden-Hals auf einem aufrechten Faultier (Silhouette wie ein "Fragezeichen"), der
Hautlappen-Kamm läuft den aufrechten Rücken hinab bis über den langen Stützschwanz.
Palette: Faultier-Graubraun am Fell, Apatosaurus-Rost an Hals und Schwanz, elfenbeinfarbene Krallen.
Unterschied zu Doeditherium: langer Hals und langer Schwanz, kein Panzer.
"""
from lib import *
from hybrids._q4_tools import autolod, diet, mod

APA = mod("Apatosaurus")
MEG = mod("Megatherium")

# Wirbelsäule von Hand: langer Apatosaurus-Schwanz liegt am Boden, aufrechter Faultier-Rumpf, Apato-Hals
SPINE_PTS = [(-4.3, 0.14), (-3.6, 0.17), (-2.9, 0.22), (-2.2, 0.32), (-1.55, 0.48), (-0.95, 0.78),  # Schwanz
             (-0.45, 1.25), (-0.12, 2.05), (0.15, 2.78), (0.38, 3.35),                              # Rumpf
             (1.05, 3.9), (1.82, 4.28), (2.62, 4.34)]                                             # Hals
SPINE_WH = [(0.14, 0.12), (0.24, 0.2), (0.36, 0.3), (0.52, 0.44), (0.72, 0.62), (0.95, 0.8),
            (1.75, 1.7), (1.6, 1.5), (1.3, 1.2),
            (1.3, 0.82), (1.12, 0.72), (0.92, 0.6)]


def sloth_face(d):
    """Dunkle Faultier-Augenmaske und Haarschopf auf dem flachen Apatosaurus-Kopf."""
    hk = d.head
    for side, s in SIDES:
        e = hk.local[f"eye_{side}"] if f"eye_{side}" in hk.local else (0.3, 0.3 * s, 0.4)
        hk.box(f"mask{side}", (0.4, 0.05, 0.18), (e[0], e[1] + 0.02 * s, e[2]), "gdd", stretch=False)
    st = hk.local.get("skull_top", (0.2, 0, 0.6))
    hk.box("tuft", (0.32, 0.3, 0.1), (st[0] - 0.05, 0, st[2] + 0.02), "gd", stretch=False)


def scaly_parts(d):
    """Hals und Schwanz sind Apatosaurus-Haut (rostrot) statt Fell; Brustlatz hell."""
    for p in d.parts:
        if (p.joint.startswith("Tail") or p.joint.startswith("Neck")) and p.role == "g":
            p.role = "gl"
        if p.name in ("chest", "chest2"):
            p.role = "b"


PAL = palette(
    (0.47, 0.39, 0.31),            # g  graubraunes Faultierfell (Megatherium)
    light=(0.66, 0.42, 0.28),      # gl Apatosaurus-Rost: Hals- und Schwanzhaut
    dark=(0.31, 0.24, 0.18),       # gd dunkles Zottelfell, Hautlappen, Halsrippen
    darker=(0.17, 0.13, 0.10),     # gdd Augenmaske, Fellenden, Lappenränder
    belly=(0.86, 0.78, 0.62),      # b  Brustlatz, Kehlwülste
    belly_dark=(0.66, 0.56, 0.44),
    mouth=(0.80, 0.40, 0.42),
    teeth=(0.93, 0.89, 0.80),      # w  Krallen (elfenbein)
    eye=(0.96, 0.70, 0.15),        # Apatosaurus-Gelb
)

RECIPE = dict(
    id="Apatotherium",
    plan="Ornithopod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=dict(pts=SPINE_PTS, wh=SPINE_WH, n_tail=6, n_body=3, n_neck=3),
        tail_joints=3, neck_joints=2, belly_from=99, hip_u=0.1, shoulder_u=0.84, stripes_on=("tail", "neck"),
        scales_on=(), muscles_on=(), stripe_pos=(-0.25, 0.22),
    ),
    head=C(sauropod_head, scale=0.85, arch=0.15, snout=0.9, width=1.4, height=0.85, tilt=-38),
    limbs=[
        C(biped_legs, hip=(-0.35, 0.62, 1.15), stride=(14, -6), scale=0.95, thick=1.55, thigh=0.75, shin=0.7,
          meta=0.45, knee=-35, ankle=45, foot="claw", toes=3, dew=False, foot_len=1.25, toe_spread=1.3),
        C(arms, shoulder=(0.3, 0.62, 2.95), style="long", length=2.4, thick=1.9, claws=3, claw_len=2.6,
          upper_a=-48, lower_a=-8, hand_a=-40),
    ],
    features=[],
    extras=[MEG.pear_body, MEG.arm_fur, MEG.ruff, APA.throat_rolls,
            APA.skin_flaps(n=8, u_from=0.12, u_to=0.95, height=0.55), sloth_face, scaly_parts,
            diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
