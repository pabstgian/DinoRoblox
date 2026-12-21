"""Ouranotherium – Hybrid aus Ouranosaurus und Chalicotherium (Stärke: Rückensegel und Hakenklauen, mehr
Tempo). Bauplan Ornithopod (wie Chalicotherium: Vierbeiner, der sich aufrichten kann; Front*-Gelenke).

Konzept: "Segel-Krallenpferd": das gorillaartige Chalicotherium mit langen Vorderbeinen im Knöchelgang und
steil zur Kruppe abfallendem Rücken, auf dem ein hohes, rot gestreiftes Ouranosaurus-Rückensegel steht.
Der lange Pferdekopf endet vorne in einem breiten, flachen Entenschnabel, auf der Nase sitzt der
Ouranosaurus-Knochenbuckel.

Eltern-Merkmale:
- Ouranosaurus: hohes Rückensegel (Buckelprofil) mit Dornfortsätzen und roten Streifen, breiter
  Entenschnabel, Knochenbuckel auf der Nase, Daumenstachel, Sand-Ocker mit Rot, gelbe Augen.
- Chalicotherium: langer Pferdekopf mit Blesse und spitzen Ohren, Stirnschopf, kurze aufrechte Mähne,
  sehr lange Vorderbeine und kurze Hinterbeine (Rücken fällt nach hinten ab), Knöchelgang mit drei nach
  hinten eingerollten Hakenklauen, gestreifte Hinterschenkel, Quastenschwanz, Kastanienbraun.
Hybrid-Eigenheit: das Segel sitzt auf dem schräg abfallenden Rücken, seine Oberkante bleibt fast waagrecht
(Silhouette: schräge Rampe mit Rechteck-Segel, hinten am höchsten), Daumenstachel neben den Hakenklauen,
Pferdekopf mit Entenschnabel.
Palette: Kastanienbraun (Chalicotherium) mit Sand-Ocker und Rot (Ouranosaurus) an Segel, Blesse und Schnabel.
"""
from lib import *
from hybrids._q4_tools import autolod, diet, mod

CHA = mod("Chalicotherium")


def duck_horse_head(d, scale=1.02, tilt=-32.0, jaw_open=5.0):
    """Chalicotherium-Pferdekopf mit breitem, flachem Ouranosaurus-Entenschnabel und Nasenbuckel."""
    hk = CHA.horse_head(d, scale=scale, tilt=tilt, jaw_open=jaw_open)
    hk.box("bill", (0.46, 0.74, 0.12), (1.72, 0, 0.12), "bd")
    hk.box("billtip", (0.12, 0.82, 0.1), (1.95, 0, 0.1), "bd")
    hk.box("lbill", (0.42, 0.68, 0.1), (1.7, 0, -0.06), "bd", jaw=True)
    hk.box("humpa", (0.5, 0.34, 0.14), (1.0, 0, 0.6), "gl")
    hk.box("humpb", (0.3, 0.24, 0.1), (0.95, 0, 0.7), "gd")
    return hk


def thumb_spikes(d):
    """Ouranosaurus-Daumenstachel innen an jeder Vorderfaust (neben den Hakenklauen). Die Muskelflächen von
    Schulter und Hüfte werden fellfarben (sonst rote Flecken)."""
    for p in d.parts:
        if p.name.startswith(("shm", "haunch")):
            p.role = "g"
    for side, s in SIDES:
        F = d.anchors[f"ffootpt_{side}"]
        d.spike(f"thumbsp{side}", 0.11, 0.42, vadd(F, (0.12, -s * 0.2, 0.2)), (0.5, -s * 0.7, 0.5), "w",
                f"FrontFoot{side}")


PAL = palette(
    (0.50, 0.33, 0.22),            # g  Kastanienbraun (Chalicotherium)
    light=(0.88, 0.72, 0.48),      # gl Sand-Ocker (Ouranosaurus): Segel, Blesse, Schnauze
    dark=(0.62, 0.24, 0.15),       # gd Rotbraun: Segelstreifen, Nasenbuckel, Beine, Wangen
    darker=(0.18, 0.10, 0.07),     # gdd Mähne, Dornfortsätze, Knöchel, Stirnschopf
    belly=(0.92, 0.86, 0.70),      # b  heller Bauch, Beinstreifen
    belly_dark=(0.82, 0.68, 0.40), # bd Entenschnabel, Lippen
    mouth=(0.80, 0.42, 0.42),
    teeth=(0.94, 0.90, 0.80),      # w  Klauen, Daumenstachel
    eye=(0.95, 0.85, 0.20),        # gelbes Ouranosaurus-Auge
)

RECIPE = dict(
    id="Ouranotherium",
    plan="Ornithopod",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-1.8, 1.15), (-1.66, 1.38), (-1.48, 1.58),
                 (-1.25, 1.72), (-0.42, 2.06), (0.42, 2.45), (1.12, 2.72),
                 (1.52, 3.12), (1.95, 3.48)],
            wh=[(0.1, 0.1), (0.16, 0.16), (0.24, 0.26),
                (1.05, 1.1), (1.2, 1.3), (1.15, 1.35),
                (0.7, 0.82), (0.56, 0.66)],
            n_tail=3, n_body=3, n_neck=2),
        tail_joints=3, neck_joints=2, belly_from=3, hip_u=0.15, shoulder_u=0.84, stripes_on=(), scales_on=(),
        muscles_on=(),
    ),
    head=C(duck_horse_head, scale=1.02, tilt=-30, jaw_open=6),
    limbs=[
        C(quad_legs, stride=9,
          hip=(-1.0, 0.4, 1.5), shoulder=(0.9, 0.42, 2.38),
          hind=dict(scale=0.88, thick=1.15, thigh=0.9, shin=0.85, meta=0.55, knee=-28, ankle=34, foot="claw", toes=3,
                    dew=False, roles=dict(dark="gdd")),
          front=dict(scale=1.32, thick=0.85, thigh=1.0, shin=1.08, meta=0.38, knee=10, ankle=-8, foot="pillar",
                     toes=3, roles=dict(dark="gdd"))),
    ],
    features=[
        C(sail, kinds=("body",), u_from=0.04, u_to=0.98, height=1.45, n=9, profile="hump",
          role="gl", role2="gd", spine_role="gdd", edge_role="gdd", stripes=True),
    ],
    extras=[CHA.leg_shape({"thighU": (0.8, 1.0, 1.1)}, {"thighU": (0.7, 1.0, 1.15), "thighD": (0.8, 1.0, 1.0)}),
            CHA.mane, CHA.knuckle_claws, CHA.leg_stripes, CHA.power_shoulders, CHA.tail_tuft, thumb_spikes,
            diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
