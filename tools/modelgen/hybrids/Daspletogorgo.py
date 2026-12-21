"""Daspletogorgo = Daspletosaurus + Gorgosaurus (Stärke: Chance auf Doppelbiss). Bauplan BigTheropod.

Konzept: "Zangenmaul". Ein wuchtiger Daspletosaurus-Körper mit Schulterbuckel und Stiernacken trägt einen kurzen,
extrem breiten Tyrannenkopf: Ober- und Unterkiefer haben seitlich ausgestellte Knochenleisten mit einer zweiten,
äusseren Zahnreihe. Von vorne sieht das Maul doppelt so breit aus wie bei den Eltern, mit zwei Zahnreihen je Seite.
Darüber die hohen Gorgosaurus-Dreieckshörner und der rote Sägekamm auf der Nase.
Eltern-Merkmale:
- Daspletosaurus: tyrant-Rumpf mit Fassbauch und Schulterbuckel, kurzer dicker Stiernacken mit Kehlwamme und
  Nackenwülsten, kurzer tiefer Kastenkopf mit tiefem Kinn und ockerhellen Knochen-Knubbeln, kräftige Ärmchen
  mit Daumenkralle, Säulenbeine, Petrol-Grundton.
- Gorgosaurus: hohe dreieckige Tränenbein-Hörner (2 Zacken je Seite), rot-oranger Sägekamm auf dem Nasenrücken,
  schwarze Zebrastreifen (Hals, Oberschenkel, Rumpf, Schwanz), hoch erhobener Peitschenschwanz, Limettengrün.
Hybrid-Eigenheit: "Doppelbiss-Kiefer": breit ausgestellte Kieferleisten mit zweiter Zahnreihe oben und unten
(breiteste Kopf-Silhouette aller Tyrannen von vorne), dazu Stier-Haltung mit hoch aufgestelltem Schwanz.
Stärke "Chance auf Doppelbiss": zwei Zahnreihen je Kieferseite.
Palette: Jadegrün (Mischung Petrol + Limette), schwarze Zebrastreifen, rot-oranger Kamm und Augen, ockerhelle
Knubbel, dunkelbraune Hornbasis.
"""
from lib import *
from hybrids._q1_tools import autolod, diet, mod

DASP = mod("Daspletosaurus")
GORG = mod("Gorgosaurus")

PAL = palette(
    (0.40, 0.64, 0.44),            # g  Jadegrün
    light=(0.58, 0.78, 0.54),
    dark=(0.10, 0.16, 0.10),       # gd schwarzgrüne Zebrastreifen
    darker=(0.30, 0.17, 0.10),     # gdd Hornbasis, Augenhöhle (dunkles Braun, Daspletosaurus)
    belly=(0.94, 0.88, 0.68),
    belly_dark=(0.82, 0.66, 0.40), # bd Knochen-Knubbel, Kieferleisten (Ocker)
    mouth=(0.80, 0.32, 0.34),
    eye=(0.98, 0.38, 0.08),        # am rot-orange (Auge + Nasenkamm, Gorgosaurus)
)


def double_bite(d):
    """Hybrid: seitlich ausgestellte Knochenleisten an Ober- und Unterkiefer mit einer zweiten, äusseren
    Zahnreihe (oben nach unten, unten nach oben gerichtet)."""
    hk = d.head
    for side, s in SIDES:
        # Oberkiefer-Leiste unter dem Wangenflügel
        hk.box(f"ubar{side}", (1.0, 0.2, 0.14), (0.9, 0.5 * s, 0.04), "bd")
        hk.box(f"ubarw{side}", (0.5, 0.16, 0.14), (1.6, 0.44 * s, 0.04), "bd", shape="wedge")
        for t, (x, ln) in enumerate(((0.5, 0.26), (0.85, 0.32), (1.2, 0.28), (1.52, 0.22))):
            fang(hk, f"uo{side}{t}", x, 0.53 * s, -0.03, ln, 0.08, 0.07, back=4,
                 lod=LOD_CORE if t in (1, 2) else LOD_DETAIL)
        # Unterkiefer-Leiste (folgt der Kieferöffnung)
        hk.box(f"lbar{side}", (1.1, 0.2, 0.16), (0.95, 0.5 * s, -0.1), "bd", jaw=True)
        for t, (x, ln) in enumerate(((0.6, 0.22), (0.95, 0.28), (1.3, 0.24))):
            fang(hk, f"lo{side}{t}", x, 0.53 * s, -0.02, ln, 0.075, 0.065, down=False, jaw=True, back=4,
                 lod=LOD_CORE if t == 1 else LOD_DETAIL)


RECIPE = dict(
    id="Daspletogorgo",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    # Daspletosaurus-Rumpf (Fassbauch + Schulterbuckel, Stiernacken), Gorgosaurus-Schwanz hoch erhoben
    spine=spine_preset("tyrant", tail_len=4.0, n_tail=5, back_z=2.1, body_rise=0.24, body_w=1.46, body_h=1.6,
                       tail_base=0.98, tail_end=0.12, tail_lift=1.2, tail_bend=1.6, n_neck=1, neck_len=0.62,
                       neck_angle=26, neck_w=1.12, neck_end=0.98, profile=("round", "hump"), belly_drop=0.34,
                       hump_at="shoulder", hump_h=0.32, hump_len=0.42),
    head=C(tyrant_skull, scale=1.08, snout=0.88, width=1.28, height=1.1, tilt=-10, jaw_open=24, tooth_len=1.15,
           look=26),
    limbs=[
        C(arms, style="short", length=1.05, thick=1.25, claws=2),
        C(biped_legs, style="pillar", stride=(22, -13), foot="claw", toes=3, dew=True, thick=1.05, scale=1.08,
          foot_len=1.1),
    ],
    features=[],
    extras=[DASP.rough_face, DASP.bull_neck, DASP.thumbs, GORG.lacrimal_horns, GORG.nose_crest, GORG.zebra,
            double_bite, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
