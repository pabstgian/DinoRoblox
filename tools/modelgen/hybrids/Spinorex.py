"""Spinorex = Spinosaurus + Tyrannosaurus rex. Bauplan BigTheropod.

Konzept: tief geduckter Spino-Körper mit langem Hals und hohem Paddelschwanz, vorne ein Rex-Schädel mit
verlängerter Schnauze; auf dem Rücken ein Doppel-Gipfel-Segel (zwei Bögen mit tiefer Kerbe).
Eltern-Merkmale:
- Spinosaurus: Rumpf "spino" (tief, langer Hals, Fassbauch), hoher Paddelschwanz mit Flossensaum, Segel,
  Daumenkrallen-Arme.
- Rex: tyrant_skull mit Bananenzähnen und Augenhöckern, dicke Säulen-Oberschenkel mit Keil-Muskel.
Hybrid-Eigenheit: Doppel-Gipfel-Segel (über Hüfte und Schulter), Schwimmhaut-Füsse an Rex-Säulenbeinen.
Stärke "Bonus in Wasser-Arenen": Paddelschwanz + Schwimmfüsse, Meeres-Palette.
Palette: Tiefseeblau, Segel hell-aqua mit cremefarbenen Bahnen.
"""
from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.18, 0.32, 0.58),            # g  Tiefseeblau
    light=(0.48, 0.86, 0.92),      # gl Aqua (Segel)
    dark=(0.08, 0.15, 0.34),       # gd Streifen, Segelkante
    darker=(0.05, 0.08, 0.18),
    belly=(0.96, 0.90, 0.66),
    mouth=(0.84, 0.36, 0.42),
    eye=(1.0, 0.55, 0.12),
)

RECIPE = dict(
    id="Spinorex",
    plan="BigTheropod",
    base_scale=1.15,
    palette=PAL,
    spine=spine_preset("spino", stripes_on=("body",)),
    head=C(tyrant_skull, scale=0.92, snout=1.3, width=0.9, jaw_open=20, tilt=-6),
    limbs=[
        C(arms, style="thumbclaw", length=1.45, thick=1.4, claw_len=1.2),
        C(biped_legs, style="pillar", stride=(18, -10), foot="webbed", toes=3, thick=1.0, scale=0.95,
          foot_len=1.5, toe_spread=1.4),
    ],
    features=[
        # Segel 1 über der Hüfte (Schwanzwurzel bis Rumpfmitte), Segel 2 über der Schulter
        C(sail, kinds=("tail", "body"), u_from=0.5, u_to=0.8, height=2.7, n=7, profile="peak", role="gl",
          role2="b", spine_role="gdd", edge_role="gd", stripes=False),
        C(sail, kinds=("body", "neck"), u_from=0.42, u_to=0.84, height=2.2, n=7, profile="peak", role="gl",
          role2="b", spine_role="gdd", edge_role="gd", stripes=False),
        C(sail, kinds=("tail",), u_from=0.05, u_to=0.6, height=0.6, n=4, profile="fin", role="gd",
          role2="gd", spine_role="gdd", edge_role="gdd", stripes=False),
    ],
    extras=[diet(246)],
)


def build():
    return assemble(RECIPE)
