"""Albertoraptor = Albertosaurus + Utahraptor (Stärke: Bonus für jeden Fleischfresser im Team). Bauplan Raptor.

Konzept: "Rudelführer". Der massige, gefiederte Utahraptor-Körper mit Sichelkralle und Federflügel-Armen trägt
den langen, schmalen Tyrannenkopf des Albertosaurus. Den Kopf rahmt ein grosser, aufgestellter Federkragen wie
eine Löwenmähne, hinten auf dem Schädel ein Federschopf als Krone des Rudelführers.
Eltern-Merkmale:
- Utahraptor: raptor-Rumpf massig mit Fassbauch und dicker Schwanzwurzel, kurzer dicker Hals, waagrechter
  Schwanz mit Federfächer, Federflügel-Arme (wingarm) mit grossen Krallen, dicke Raptor-Beine mit riesiger
  Sichelkralle, Firstreihe aus Federn auf dem Rücken, dunkle Flecken, orange Federn.
- Albertosaurus: tyrant_skull lang und schmal mit Bananenzähnen und nach vorn gerichteten Augen, flache
  Tränenbein-Wülste, dunkle Längsleiste von Auge zu Nase, dunkle Längsstreifen auf den Oberschenkeln, Flieder.
Hybrid-Eigenheit: Rudelführer-Mähne: zweireihiger, weit abstehender Federkragen um Hals und Schultern plus
Federkrone auf dem Hinterkopf; Tyrannenkopf auf Raptorkörper (Kopf deutlich grösser als beim Utahraptor).
Stärke "Bonus für jeden Fleischfresser im Team": Rudelführer-Mähne und -Krone.
Palette: Malve (Mischung Flieder + Dunkelbraun), helle Fliederflächen, orange Federn (Utahraptor),
dunkelviolette Flecken und Streifen, gelbe Augen.
"""
from lib import *
from hybrids._q1_tools import autolod, diet, mod

ALB = mod("Albertosaurus")

PAL = palette(
    (0.54, 0.38, 0.50),            # g  Malve
    light=(0.80, 0.68, 0.86),      # gl Flieder (Albertosaurus)
    dark=(0.90, 0.48, 0.12),       # gd Orange: Federn, Kragen (Utahraptor)
    darker=(0.22, 0.12, 0.20),     # gdd Dunkelviolett-Braun: Flecken, Leisten
    belly=(0.94, 0.88, 0.80),
    mouth=(0.82, 0.36, 0.42),
    eye=(0.98, 0.80, 0.16),
)


def leader_tint(d):
    """Utahraptor-Federn hell/orange abwechselnd; die Albertosaurus-Beinstreifen dunkel."""
    for p in d.parts:
        if p.name.startswith("lstr"):
            p.role = "gdd"


RECIPE = dict(
    id="Albertoraptor", plan="Raptor", base_scale=1.18,
    palette=PAL,
    # Utahraptor-Rumpf: breit, Fassbauch, dicke Schwanzwurzel, kurzer dicker Hals (etwas länger für den Kopf)
    spine=spine_preset("raptor", n_tail=5, tail_len=3.4, body_len=2.0, back_z=2.05, body_rise=0.14,
                       body_w=1.1, body_h=1.12, tail_base=0.7, tail_end=0.12, tail_lift=0.18, tail_bend=1.0,
                       tail_flat=0.95, neck_len=0.8, neck_w=0.78, neck_end=0.66, neck_angle=48, neck_bend=-28,
                       profile="round", belly_drop=0.3, profile_on=("body",)),
    head=C(tyrant_skull, scale=0.82, snout=1.2, width=0.84, height=0.9, tilt=-6, jaw_open=20, look=22,
           bosses=False),
    limbs=[
        C(arms, style="wingarm", length=1.15, thick=1.15, feathers=4, claw_len=1.5),
        C(biped_legs, style="raptor", stride=(18, -12), scale=0.88, thick=1.25, foot="claw", toes=3),
    ],
    features=[
        # Rudelführer-Mähne: zwei Reihen weit abstehender Federn an Hals und Schultern
        C(feather_coat, regions=("neck",), n_neck=3, rows=(48.0, 88.0), length=0.78, width=0.5, lift=40.0,
          role="gd", role2="gl", detail_every=3),
        # Utahraptor: Firstreihe auf dem Rumpf, Schwanzfächer, dunkle Flecken
        C(feather_coat, regions=("body",), n=3, rows=(), ridge=True, length=0.5, width=0.5, lift=22.0,
          u_from=0.5, u_to=0.95, role="gd", role2="gdd", detail_every=0),
        C(feathers, region="tail", u_from=0.0, u_to=0.2, n=2, length=0.6, width=0.18, spread=26, lift=4,
          role="gd", role2="gl"),
        C(spots, kinds=("body", "tail"), n=7, size=0.16, role="gdd", seed=3, top=False, lod=LOD_DETAIL),
        # Federkrone auf dem Hinterkopf
        C(feather_crest, n=5, length=0.62, width=0.12, role="gd", role2="gl", spread=34, lift=58),
    ],
    extras=[ALB.long_skull, ALB.leg_stripes, leader_tint, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
