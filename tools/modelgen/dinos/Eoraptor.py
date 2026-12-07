"""Eoraptor – Archetyp "basal" (wie Coelophysis), kleiner flinker Urdino der Trias. Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull: kurze rundliche Schnauze (snout 0.75), hoher Schädel, grosse Augen, kleine Zähne
  (Allesfresser), im Verhältnis grosser Kopf.
- Körper spine_preset("basal"), aber gedrungen: kurzer Hals (2 Segmente, steil), kurzer kompakter Rumpf,
  Schwanz deutlich kürzer und dicker als die Coelophysis-Peitsche, leicht gesenkt.
- Arme style="grasp3" (lang, Greifhand), Beine style="bird" (dünn, lange Zehen, Hallux).
- Helle Punktreihe auf dem Rücken (extras).
Form-Unterschiede zu den Verwandten: kleines kompaktes Tier mit grossem kurzschnäuzigem Kopf auf kurzem
Hals und kurzem Schwanz (Coelophysis: langer S-Hals, Peitschenschwanz), keine Federn (Compsognathus: Flaum
und langer Schwanz), kein Kamm.
Gelbgrün mit dunkelgrünen Streifen, hellblaue Augen.
"""
from lib import *

PAL = palette(
    (0.66, 0.74, 0.30),
    light=(0.82, 0.88, 0.46),
    dark=(0.34, 0.50, 0.18),
    darker=(0.18, 0.30, 0.10),
    belly=(0.98, 0.94, 0.72),
    mouth=(0.92, 0.46, 0.48),
    eye=(0.35, 0.80, 0.95),
)


def back_dots(d):
    """Helle Punktreihe entlang des Rückens (Morgenröte-Tupfen)."""
    for i, u in enumerate((0.2, 0.36, 0.52, 0.68, 0.84)):
        q = along(d, ("tail", "body"), u)
        d.box(f"dot{i}", (0.16, 0.16, 0.03), vadd(q["pos"], R(q["a"], (0.0, 0.0, q["h"] / 2 + 0.085))), "b",
              q["joint"], rot=pitch(q["a"]), lod=LOD_DETAIL if i % 2 else LOD_CORE)


RECIPE = dict(
    id="Eoraptor", plan="Raptor", base_scale=0.72,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, n_neck=2, tail_len=3.0, body_len=1.4, body_w=0.62, body_h=0.72,
                       back_z=1.9, body_rise=0.24, body_curve=1.2, tail_base=0.44, tail_end=0.09, tail_lift=-0.15,
                       tail_bend=1.3, neck_len=0.7, neck_w=0.4, neck_end=0.34, neck_angle=66, neck_bend=-34,
                       scales_on=("tail", "body"), scale_size=0.6),
    head=C(basal_skull, scale=0.7, snout=0.75, height=1.08, width=0.95, jaw_open=12, tilt=-2, eye_size=1.4,
           tooth_len=0.65),
    limbs=[
        C(arms, style="grasp3", length=1.0, thick=0.7, claw_len=1.0),
        C(biped_legs, style="bird", stride=(20, -10), scale=0.86, thick=0.95, foot="claw", toes=3),
    ],
    features=[],
    extras=[back_dots],
)


def build():
    return assemble(RECIPE)
