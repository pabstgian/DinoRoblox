"""Edmontogorgo = Edmontosaurus + Gorgosaurus (Stärke: zäher Jäger, Effekte wirken schwächer).
Bauplan BigTheropod.

Konzept: "Entenschnabel-Jäger". Ein hochbeiniger Gorgosaurus-Sprinter mit Rückenfirst und hoch erhobenem
Schwanz, aber mit Hadrosaurier-Zügen: vorne am Tyrannenkopf ein breiter, flacher gelber Entenschnabel (oben und
unten), auf dem Schädel der fleischige rote Hahnenkamm des Edmontosaurus, ein hoher Ruderschwanz und die
Hautflecken des Entenschnabelsauriers.
Eltern-Merkmale:
- Edmontosaurus: flacher, breiter Entenschnabel ohne Knochenkamm, aber mit weichem Hautkamm auf dem Kopf
  (Edmontosaurus regalis), tiefer, seitlich flacher Schwanz, dunkle Hautflecken an Rumpf, Schwanz und Hals,
  Oliv-Grundton.
- Gorgosaurus: tyrant_skull mittellang mit Bananenzähnen hinter dem Schnabel, hohe dreieckige
  Tränenbein-Hörner, tyrant-Rumpf mit Rückenfirst, aufrechter S-Hals, lange Läuferbeine (Stelzen), winzige
  Ärmchen, schwarze Zebrastreifen, Limettengrün.
Hybrid-Eigenheit: Entenschnabel am Raubsaurier-Kopf (Silhouette: lange flache Schnabelplatte vor den Zähnen)
mit rotem Hahnenkamm zwischen den Augenhörnern.
Stärke "zäher Jäger": Hadrosaurier-Zähigkeit (Ruderschwanz, dicke Haut mit Flecken) auf einem Sprinter.
Palette: Oliv-Limette (Mischung), schwarzgrüne Zebrastreifen und Flecken, gelber Schnabel, roter Kamm und Augen.
"""
from lib import *
from hybrids._q1_tools import autolod, diet, mod

GORG = mod("Gorgosaurus")

PAL = palette(
    (0.60, 0.66, 0.30),            # g  Oliv-Limette
    light=(0.78, 0.82, 0.48),
    dark=(0.18, 0.24, 0.10),       # gd schwarzgrüne Zebrastreifen, Flecken
    darker=(0.09, 0.11, 0.05),
    belly=(0.96, 0.92, 0.74),
    belly_dark=(0.95, 0.76, 0.30), # bd gelber Entenschnabel
    mouth=(0.82, 0.40, 0.42),
    eye=(0.96, 0.30, 0.10),        # am rot-orange: Hahnenkamm + Augen
)


def duck_bill(d):
    """Hadrosaurier-Entenschnabel vor der Tyrannenschnauze: breite flache Oberschnabel-Platte mit Rampe und
    Kante, Nasenlöcher, breiter Unterschnabel am Kiefer."""
    hk = d.head
    hk.box("bill", (0.66, 1.08, 0.18), (2.02, 0, 0.11), "bd")
    hk.box("billtip", (0.2, 1.26, 0.16), (2.4, 0, 0.09), "bd")
    hk.box("billramp", (0.5, 0.66, 0.2), (1.84, 0, 0.29), "g", shape="wedge")
    hk.box("billedge", (0.6, 0.16, 0.04), (2.02, 0, 0.21), "gdd", lod=LOD_DETAIL)
    for side, s in SIDES:
        hk.box(f"bnos{side}", (0.22, 0.06, 0.05), (1.92, 0.3 * s, 0.21), "k")
    hk.box("lbill", (0.62, 1.0, 0.14), (1.98, 0, -0.08), "bd", jaw=True)
    hk.box("lbilltip", (0.18, 1.16, 0.12), (2.34, 0, -0.07), "bd", jaw=True)


def flesh_comb(d):
    """Edmontosaurus-Hautkamm: weicher roter Hahnenkamm mit gewelltem Rand auf dem Schädeldach."""
    hk = d.head
    for k, (x, h) in enumerate(((0.02, 0.22), (0.22, 0.34), (0.42, 0.3), (0.6, 0.18))):
        hk.box(f"comb{k}", (0.22, 0.08, h), (x, 0, 0.86 + h / 2), "am", stretch=False)
        hk.box(f"combw{k}", (0.12, 0.08, 0.08), (x + 0.04, 0, 0.86 + h + 0.04), "am", stretch=False,
               shape="pyramid", uniform=True, lod=LOD_CORE if k in (1, 2) else LOD_DETAIL)


def no_nose_crest(d):
    """Der Schnabel ersetzt die Gorgosaurus-Kammleiste auf der Nase: Leiste dunkel statt rot (bleibt als Kante)."""
    for p in d.parts:
        if p.name.startswith("gcrest"):
            p.role = "gd"


RECIPE = dict(
    id="Edmontogorgo",
    plan="BigTheropod",
    base_scale=0.98,
    palette=PAL,
    # Gorgosaurus-Rumpf (First, S-Hals, erhobener Schwanz), Schwanz aber hoch und flach wie beim Hadrosaurier
    spine=spine_preset("tyrant", tail_len=4.3, hip_x=-0.8, back_z=2.65, body_len=2.05, body_rise=0.3,
                       body_w=1.08, body_h=1.26, tail_base=0.86, tail_end=0.16, tail_lift=1.0, tail_bend=1.6,
                       tail_flat=1.45, neck_len=1.0, neck_angle=60, neck_bend=-34, neck_w=0.8, neck_end=0.66,
                       profile=("keel", "round"), profile_on=("tail", "body", "neck"), keel_h=0.28,
                       belly_drop=0.22, stripes_on=("tail", "body"), scales_on=()),
    head=C(tyrant_skull, scale=0.9, snout=1.02, width=0.9, height=0.92, tilt=-4, jaw_open=20, look=24,
           bosses=False),
    limbs=[
        C(arms, style="short", length=0.6, thick=0.85, claws=2, claw_len=0.8),
        C(biped_legs, style="runner", stride=(28, -16), foot="claw", toes=3, dew=True, scale=1.18, thick=1.05,
          shin=1.05, foot_len=1.1),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.22, role="gd", seed=5),
        C(spots, kinds=("neck",), n=3, size=0.14, role="gdd", seed=9),
    ],
    extras=[GORG.lacrimal_horns, GORG.nose_crest, no_nose_crest, GORG.zebra, duck_bill, flesh_comb, diet(246),
            autolod(158)],
)


def build():
    return assemble(RECIPE)
