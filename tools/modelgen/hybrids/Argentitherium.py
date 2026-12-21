"""Argentitherium – Hybrid aus Argentinosaurus und Paraceratherium (Stärke: riesige HP, sehr langsam).
Bauplan Sauropod.

Konzept: "Titan-Nashorn": der tonnenbreite Argentinosaurus-Rumpf auf kurzen, sehr dicken Säulenbeinen, mit
Säge-Rückenlinie, trägt auf seinem schrägen Langhals den schweren, hornlosen Nashornkopf des
Paraceratherium mit hängender Greif-Oberlippe und Stosszahn-Schneidezähnen. Die Haut ist faltig und grau
wie beim Riesennashorn, die Rückenzacken waldgrün wie beim Titanosaurier.

Eltern-Merkmale:
- Argentinosaurus: gewaltiger, tiefer Fass-Rumpf mit hängendem Bauch, gezackte Säge-Rückenlinie aus hohen
  Wirbelfortsätzen, schräg getragener Hals, mittellanger Schwanz, kurze dicke Säulenbeine, Waldgrün.
- Paraceratherium: grosser Nashornschädel ohne Horn mit Hinterhauptskamm, glattem Nasenrücken, Greiflippe,
  kurzem Rüsselansatz, Stosszahn-Schneidezähnen und kleinen runden Ohren; Hautfalten an Schulter, Hüfte und
  Hals, Nackenleiste, Hautwülste an Knie und Fessel, Schwanzquaste, sandgraue Haut.
Hybrid-Eigenheit: der Säge-Rücken läuft als Faltenkamm bis über den Hals (Nackenleiste wird zu Zacken),
riesiger Nashornkopf auf einem Sauropodenhals, tief hängender Faltenbauch.
Palette: Paraceratherium-Sandgrau als Haut, Argentinosaurus-Waldgrün an Säge-Zacken, Nackenkamm und Falten.
"""
from lib import *
from hybrids._q4_tools import leg_shape, autolod, diet, mod

ARG = mod("Argentinosaurus")
PAR = mod("Paraceratherium")


def neck_saw(d, n=4):
    """Hybrid: Säge-Zacken laufen als Faltenkamm über den Hals weiter (Keile wie beim Argentinosaurus)."""
    for i in range(n):
        u = 0.1 + 0.8 * i / (n - 1)
        q = along(d, ("neck",), u)
        k = 0.8 - 0.35 * i / (n - 1)
        hgt = 0.45 * k
        fr = Frame(q["pos"], pitch(q["a"]))
        d.wedge(f"nsaw{i}", (0.55 * k, 0.28 * k, hgt), (0.0, 0, q["h"] / 2 + hgt / 2 - 0.05), "gd", q["joint"],
                frame=fr)


def knee_folds(d):
    """Hautwulst am Knie und dunkle Fessel-Manschette (Paraceratherium), nur je ein Ring."""
    for pre, low in (("", "LegLower"), ("f", "FrontLower")):
        for side, s in SIDES:
            K = d.anchors[f"{pre}knee_{side}"]
            A = d.anchors[f"{pre}ankle_{side}"]
            d.box(f"{pre}kw{side}", (0.86, 0.84, 0.12), vadd(K, (0, 0, -0.18)), "gd", f"{low}{side}")
            d.box(f"{pre}cuff{side}", (0.9, 0.88, 0.12), vadd(A, (0.02, 0, -0.06)), "gdd", f"{low}{side}")


def belly_folds(d):
    """Dunkle Hautfalten-Bänder quer über den hängenden Fassbauch (Nashorn-Haut)."""
    for k, u in enumerate((0.3, 0.6)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"bfold{k}{side}", (0.08, 0.05, q["h"] * 0.5), (0, s * (q["w"] * 0.47), -q["h"] * 0.42), "gdd",
                  q["joint"], frame=fr)


PAL = palette(
    (0.58, 0.56, 0.48),            # g  sandgraue Nashornhaut (Paraceratherium)
    light=(0.72, 0.70, 0.60),      # gl helle Hautflächen, Muskeln
    dark=(0.22, 0.38, 0.22),       # gd Waldgrün (Argentinosaurus): Säge-Zacken, Falten, Nackenkamm
    darker=(0.18, 0.20, 0.15),     # gdd tiefe Falten, Kappen, Quaste
    belly=(0.84, 0.81, 0.68),
    belly_dark=(0.68, 0.64, 0.52),
    mouth=(0.80, 0.42, 0.44),
    eye=(0.98, 0.82, 0.22),        # gelbes Argentinosaurus-Auge
)

RECIPE = dict(
    id="Argentitherium",
    plan="Sauropod",
    base_scale=1.15,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.2, body_len=3.0, neck_len=3.4, hip_x=-1.3,
                        back_z=2.6, body_rise=0.4, body_curve=1.0, body_arch=0.35, body_w=2.45, body_h=2.3,
                        tail_base=1.15, tail_end=0.16, tail_lift=-0.9, tail_bend=1.2, neck_angle=42, neck_bend=-6,
                        neck_w=1.3, neck_end=0.85, neck_flat=1.1),
        tail_joints=3, neck_joints=2, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body"), scales_on=(), muscles_on=(),
    ),
    head=C(PAR.indricothere_head, scale=1.0, tilt=-24, jaw_open=6),
    limbs=[
        C(quad_legs, stride=5,
          hind=dict(scale=1.25, thick=1.35, thigh=0.95, shin=0.9, meta=0.4, knee=-8, ankle=8, foot="pillar",
                    toes=3),
          front=dict(scale=1.2, thick=1.32, thigh=1.0, shin=0.9, meta=0.45, knee=5, ankle=-5, foot="pillar",
                     toes=3)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.58, 0.84, 1.3), thighD=(0.7, 0.9, 1.0), foot=1.15),
                      front=dict(thighU=(0.6, 0.86, 1.25), thighD=(0.72, 0.9, 1.0), foot=1.15)),
            ARG.neural_spines, ARG.barrel_belly, neck_saw, PAR.skin_folds, knee_folds, PAR.tail_tuft,
            belly_folds, diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
