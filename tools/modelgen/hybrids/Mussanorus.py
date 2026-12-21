"""Mussanorus – Hybrid aus Mussaurus und Melanorosaurus (Stärke: HP steigt alle 10 Sekunden).
Bauplan Sauropod.

Konzept: "grosses Baby": ein früher Halb-Langhals mit dem gebeugten Rücken des Melanorosaurus (hinten hoch,
vorne tief), aber mit dem runden Kulleraugen-Kopf und dem Fassbauch des Mussaurus. Der mittellange Hals
läuft tief nach vorne und hebt nur vorne den übergrossen runden Kopf an, die Vorderbeine greifen mit grossen
Daumenkrallen.

Eltern-Merkmale:
- Mussaurus: runder Kinderkopf mit kurzer stumpfer Schnauze, Hornschnabel, riesige dunkle Kulleraugen,
  runde Stirn und Pausbacken, Kehlfalten, Babytupfen, Honig-Orange.
- Melanorosaurus: hoher Kreuzbein-Buckel über der Hüfte, Rücken fällt zur tiefen Schulter ab, dicke
  Säulen-Hinterbeine, kürzere geknickte Vorderbeine mit grosser Daumenkralle, langer waagrechter Schwanz,
  dunkles Mauve.
Hybrid-Eigenheit: Kopf übergross (Baby-Proportionen) auf einem tief getragenen Halb-Langhals, runder
Fassbauch unter dem Hüftbuckel; mauvefarbener Sattel und helle Rehkitz-Tupfen (Stärke: wächst = HP steigt).
Palette: Honig-Orange (Mussaurus) mit Mauve-Braun (Melanorosaurus) an Buckel, Streifen und Beinen.
Unterschied zu Supercamarus: klein, kurzer Hals tief vorne, Rücken fällt nach vorne ab, runder Kopf.
"""
from lib import *
from hybrids._q4_tools import leg_shape, autolod, diet, mod, neck_angles

MUS = mod("Mussaurus")
MEL = mod("Melanorosaurus")


def barrel(d):
    """Runder Fassbauch (Mussaurus) unter dem Rumpf, mit hellem Bauchschild."""
    q = along(d, ("body",), 0.45)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("barrel", (1.5, q["w"] * 0.86, 0.4), (0, 0, -q["h"] / 2 - 0.08), "g", q["joint"], frame=fr)
    d.box("barrelb", (1.3, q["w"] * 0.62, 0.06), (0, 0, -q["h"] / 2 - 0.29), "b", q["joint"], frame=fr)


def saddle(d):
    """Mauve-Sattel über dem Hüftbuckel (Melanorosaurus-Farbe) – trägt die Honig-Tupfen."""
    for k, u in enumerate((0.15, 0.4)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"sadl{k}{side}", (0.7, 0.06, q["h"] * 0.45), (0, s * (q["w"] / 2 + 0.02), q["h"] * 0.18), "gd",
                  q["joint"], frame=fr)


PAL = palette(
    (0.92, 0.62, 0.30),            # g  Honig-Orange (Mussaurus)
    light=(1.0, 0.82, 0.52),
    dark=(0.47, 0.34, 0.34),       # gd Mauve-Braun (Melanorosaurus)
    darker=(0.22, 0.15, 0.16),
    belly=(0.99, 0.94, 0.80),
    belly_dark=(0.78, 0.60, 0.40), # bd Schnabel, Lippen
    mouth=(0.92, 0.52, 0.52),
    eye=(0.24, 0.20, 0.16),        # dunkle Kulleraugen
)

RECIPE = dict(
    id="Mussanorus",
    plan="Sauropod",
    base_scale=0.7,
    palette=PAL,
    spine=dict(
        path=neck_angles(spine_path(n_tail=6, n_body=3, n_neck=3, tail_len=3.4, body_len=2.2, neck_len=1.9,
                                    hip_x=-1.0, back_z=2.45, body_rise=-0.75, body_curve=1.3, body_arch=0.14,
                                    body_w=1.55, body_h=1.55, tail_base=0.95, tail_end=0.14, tail_lift=0.05,
                                    tail_bend=1.4, neck_w=0.78, neck_end=0.5),
                         (2, 10, 38)),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body"), scales_on=("tail",), overlap=0.2,
    ),
    head=C(beak_head, scale=1.0, snout=0.5, width=1.15, height=1.05, tilt=-8, jaw_open=4, teeth=False,
           eye_size=1.9, brow=False, beak_role="bd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.98, thick=1.45, thigh=1.05, shin=1.0, meta=0.6, knee=-16, ankle=16, foot="pillar",
                    toes=3),
          front=dict(scale=0.8, thick=1.1, thigh=0.95, shin=1.0, meta=0.6, knee=24, ankle=-22, foot="claw",
                     toes=3, dew=False)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=10, size=0.2, role="b", seed=3, top=True, lod=LOD_CORE),
    ],
    extras=[MUS.baby_face, MUS.neck_folds, MEL.thumb_claws, MEL.hip_hump, barrel, saddle,
            leg_shape(hind=dict(thighU=(0.72, 0.85, 1.25), thighD=(0.84, 0.9, 1.0), shin=(1.1, 1.05, 1.0)),
                      front=dict(thighU=(0.75, 0.88, 1.15), thighD=(0.85, 0.9, 1.0))),
            diet(246), autolod(156)],
)


def build():
    return assemble(RECIPE)
