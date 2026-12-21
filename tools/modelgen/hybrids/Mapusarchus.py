"""Mapusarchus – Hybrid aus Mapusaurus und Andrewsarchus (Stärke: Riesenkiefer, Biss senkt Verteidigung).
Bauplan Ceratopsian (kurzhalsiger Säuger-Vierbeiner mit schwerem Kopf, wie Andrewsarchus).

Konzept: "Säbel-Schlund". Der massige Andrewsarchus-Säugerkörper (Schulterbuckel, Borstenmähne, stämmige
Beine mit Hufkappen) trägt vorn einen riesigen Mapusaurus-Raubsaurierschädel mit Klingenzähnen und weit
aufgerissenem Maul. Hinten wächst statt des Säugerschwanzes ein langer, hoch geschwungener Theropoden-Schwanz
mit den dunklen Mapusaurus-Querbändern und Zackensaum.

Eltern-Merkmale:
- Mapusaurus: langer, schmaler Keilschädel (carcharo) mit Augenwulst, hellen Nasenkanten und flachen
  Klingenzähnen; lachsrosa Terrakotta-Haut mit dunklen Querbändern; langer, steil nach oben getragener Schwanz
  mit Zackensaum an der Wurzel.
- Andrewsarchus: langer Rumpf mit hohem Schulterbuckel und schwarzer Borstenmähne von Nacken bis Widerrist,
  kurzer dicker Hals, stämmige Beine mit stumpfen Zehen und dunklen Hufkappen, Querstreifen am Hinterteil,
  kleine runde Ohren, grosse Eckzähne.
Hybrid-Eigenheit: Saurier-Kopf auf Säuger-Körper, der Schädel breiter und tiefer als beim Mapusaurus
(Riesenkiefer, ~20 % grösser) mit zusätzlichen Säuger-Eckzähnen, Ohren und Borstenkamm bis auf den Hinterkopf;
Säuger vorn, Raubsaurier-Schwanz hinten.
Stärke: Riesenkiefer – der Biss senkt die Verteidigung.
Palette: Terrakotta-Braun (Mischung aus Mapusaurus-Lachs und Andrewsarchus-Graubraun), lachsrosa Muskelflächen,
dunkle Mapusaurus-Bänder, schwarze Andrewsarchus-Borsten, grüne Mapusaurus-Augen.
"""
import re

from lib import *
from hybrids._q5_tools import autolod, diet, mod

AN = mod("Andrewsarchus")
MP = mod("Mapusaurus")

PAL = palette(
    (0.70, 0.46, 0.36),            # g  Terrakotta (Mapusaurus-Lachs, Andrewsarchus-Braun)
    light=(0.88, 0.60, 0.48),      # gl Lachsrosa (Mapusaurus): Muskelflächen, Nasenkanten
    dark=(0.30, 0.17, 0.13),       # gd dunkle Querbänder
    darker=(0.11, 0.08, 0.07),     # gdd schwarze Borsten, Hufkappen, Zackensaum
    belly=(0.92, 0.84, 0.70),
    belly_dark=(0.58, 0.42, 0.34),
    mouth=(0.78, 0.34, 0.38),
    eye=(0.55, 0.85, 0.30),
)

# Stützpunkte (x, z): Schwanzspitze -> Rumpf -> Halsende. Schwanz lang und hoch getragen (Mapusaurus),
# Rumpf und Hals wie Andrewsarchus (nur für Gelenke/Anker, Rumpf und Hals sind eigene Blöcke).
SPINE_PTS = [(-5.75, 4.15), (-5.2, 3.88), (-4.6, 3.52), (-3.98, 3.17), (-3.3, 2.92), (-2.62, 2.78),
             (-0.80, 2.92), (1.20, 3.05), (1.95, 3.12)]
SPINE_WH = [(0.14, 0.16), (0.24, 0.27), (0.34, 0.38), (0.46, 0.5), (0.6, 0.66), (1.1, 1.2), (1.3, 1.6),
            (1.0, 1.1)]
N_TAIL = 5


def keep_tail(d):
    """Benennt die Schwanz-Segmentteile um, damit Andrewsarchus' stout_legs (räumt die Wirbelsäulen-Quader weg)
    nur Rumpf und Hals entfernt."""
    for p in d.parts:
        m = re.match(r"^s(\d+)(.*)$", p.name)
        if m and int(m.group(1)) < N_TAIL:
            p.name = "t" + m.group(1) + m.group(2)


def jaw_extras(d):
    """Säuger-Zutaten am Saurierschädel: Eckzähne oben und unten, kleine runde Ohren, Borstenkamm auf dem
    Hinterkopf, schwerer tiefer Unterkieferast."""
    hk = d.head
    for side, s in SIDES:
        hk.pyramid(f"canU{side}", (0.16, 0.13, 0.5), (1.55, 0.2 * s, -0.24), "w", rot_=rot(pitch(-8), flip_down()))
        hk.pyramid(f"canL{side}", (0.14, 0.12, 0.4), (1.4, 0.18 * s, 0.15), "w", jaw=True, rot_=pitch(8))
        hk.box(f"ear{side}", (0.16, 0.12, 0.2), (-0.05, 0.3 * s, 0.86), "g", stretch=False)
        hk.box(f"eartip{side}", (0.17, 0.13, 0.04), (-0.05, 0.3 * s, 0.98), "gdd", stretch=False)
    hk.box("jawdeep", (1.0, 0.44, 0.24), (0.55, 0, -0.32), "g", jaw=True)
    hk.box("jawdeepb", (0.9, 0.36, 0.04), (0.55, 0, -0.45), "b", jaw=True)
    for k, x in enumerate((-0.05, 0.2)):
        hk.box(f"hbristle{k}", (0.2, 0.26, 0.22), (x, 0, 0.82 + 0.04 * k), "gdd", rot_=pitch(30), stretch=False)


def tail_saw(d):
    """Mapusaurus-Zackensaum auf der Schwanzwurzel (dunkle Dreiecke) + Quaste weg, Spitze dunkel."""
    for k, u in enumerate((0.9, 0.78, 0.66, 0.54)):
        q = along(d, "tail", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        h = (0.28, 0.26, 0.22, 0.16)[k]
        d.pyramid(f"saw{k}", (0.3, 0.08, h), (0, 0, q["h"] / 2 + h / 2 - 0.02), "gdd", q["joint"], frame=fr,
                  rot=pitch(-20))
    q = along(d, "tail", 0.02)
    d.box("tailtip", (0.24, 0.16, 0.16), q["pos"], "gd", q["joint"], rot=pitch(q["a"]))


def torso_bands(d):
    """Mapusaurus-Querbänder über den Säugerrumpf (zusätzlich zu den Andrewsarchus-Streifen hinten)."""
    for i, (x, top, lz) in enumerate(((0.05, 3.1, 0.7), (0.6, 3.55, 0.8), (1.1, 3.3, 0.75))):
        d.box(f"xband{i}", (0.16, 1.1, 0.05), (x, 0, top + 0.02), "gd", "Body")
        for side, s in SIDES:
            d.box(f"xbs{i}{side}", (0.16, 0.03, lz), (x, s * 0.7, top - lz / 2 - 0.1), "gd", "Body",
                  lod=LOD_DETAIL if i == 1 else LOD_CORE)


RECIPE = dict(
    id="Mapusarchus",
    plan="Ceratopsian",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=dict(pts=SPINE_PTS, wh=SPINE_WH, n_tail=N_TAIL, n_body=2, n_neck=1),
        tail_joints=3, hip_x=-2.0, shoulder_u=0.85,
        top_stripe=False, stripes_on=("tail",), scales_on=(), muscles_on=(), belly_on=(),
    ),
    head=C(carcharo_skull, at=(2.15, 0.0, 2.8), scale=1.2, snout=1.1, width=1.08, height=1.15, tilt=-10,
           jaw_open=26),
    limbs=[C(keep_tail), C(AN.stout_legs, stride=7, lift=-0.3)],
    features=[],
    extras=[AN.torso, AN.neck_mane, MP.snout_ridge, jaw_extras, tail_saw, torso_bands, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
