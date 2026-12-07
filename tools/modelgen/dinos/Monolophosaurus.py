"""Monolophosaurus – Archetyp "basal" (wie Coelophysis), "Ein-Kamm-Echse". Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull(crest="ridge"): gross und lang, darauf ein einziger massiver, breiter Knochenkamm, der als
  flaches Dach von der Nase bis über die Augen läuft (vorne als Rampe verlängert, dunkle Kammfenster, hinten
  steiler Abbruch; extras).
- Körper spine_preset("basal"), aber waagrechte Haltung: kurzer dicker Hals fast waagrecht nach vorne
  (Kopf auf Rückenhöhe), kräftiger Rumpf mit Rückenfirst (profile="keel"), langer gerader Balancierschwanz.
- Arme style="grasp3", Beine style="runner" (lange Beine).
Form-Unterschiede zu den Verwandten: waagrechte Linie Kopf-Hals-Rücken-Schwanz (alle anderen basal-Tiere tragen
den Hals als S-Kurve hoch), grosser Kopf mit flachem, breitem Kammdach (kein dünnes Blech wie Dilophosaurus/
Guanlong, keine Tolle wie Cryolophosaurus), Rückenfirst.
Türkis, Kamm und Streifen goldgelb.
"""
from lib import *

PAL = palette(
    (0.16, 0.58, 0.60),
    light=(0.36, 0.78, 0.76),
    dark=(0.96, 0.78, 0.18),          # gd: Kamm + Streifen goldgelb
    darker=(0.07, 0.26, 0.30),
    belly=(0.98, 0.94, 0.78),
    mouth=(0.86, 0.40, 0.44),
    eye=(1.0, 0.45, 0.10),
)


CS = 1.5                       # crest_size des Kamms
TOP = 0.36 + 0.24 * CS         # Oberkante des Kamm-Mittelteils (kopf-lokal)


def ridge_extend(d):
    """Aus dem Längskamm ein massives, breites Kammdach machen: flache breite Deckplatte, steiler hinterer
    Abbruch über den Augen, lange Rampe nach vorne bis zur Nase, dunkle Kammfenster an den Seiten."""
    hk = d.head
    hk.box("mroof", (0.82, 0.2, 0.06), (0.88, 0, TOP + 0.01), "gl")
    hk.box("mrear", (0.2, 0.16, TOP - 0.4), (0.4, 0, (TOP + 0.4) / 2), "gd", stretch=False)
    hk.box("mramp", (0.5, 0.12, 0.36), (1.52, 0, 0.42), "gd", shape="wedge")
    for side, s in SIDES:
        hk.box(f"msideb{side}", (0.7, 0.04, 0.1), (0.9, s * 0.06, 0.42), "gdd", lod=LOD_DETAIL)
        for k, (x, zc, h) in enumerate(((1.12, 0.55, 0.16), (0.7, 0.58, 0.2))):
            hk.box(f"mwin{side}{k}", (0.22, 0.03, h), (x, s * 0.045, zc), "gdd",
                   lod=LOD_CORE if k == 0 else LOD_DETAIL)


RECIPE = dict(
    id="Monolophosaurus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, n_neck=2, tail_len=4.6, body_len=1.9, body_w=0.74, body_h=0.84,
                       back_z=2.1, body_rise=0.05, body_curve=1.2, tail_base=0.48, tail_end=0.07, tail_lift=0.2,
                       tail_bend=1.0, neck_len=0.8, neck_w=0.56, neck_end=0.44, neck_angle=16, neck_bend=-4,
                       profile="keel", keel_h=0.2, scales_on=(), stripes_on=("tail", "body")),
    head=C(basal_skull, scale=0.86, snout=1.18, height=0.92, width=0.9, jaw_open=14, tilt=-6, crest="ridge",
           crest_size=CS, crest_role="gd", crest_edge="gl"),
    limbs=[
        C(arms, style="grasp3", length=0.9, thick=0.85, claw_len=1.0),
        C(biped_legs, style="runner", stride=(26, -16), scale=0.96, thick=0.82, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=6, size=0.15, role="gd", seed=4, lod=LOD_DETAIL),
    ],
    extras=[ridge_extend],
)


def build():
    return assemble(RECIPE)
