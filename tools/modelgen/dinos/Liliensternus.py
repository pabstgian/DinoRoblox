"""Liliensternus – Archetyp "basal" (wie Coelophysis), grösster Jäger der Trias in Europa. Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull ohne Kamm: sehr lange, niedrige Schnauze (snout 1.3) mit deutlichem Knick im Oberkiefer.
- Körper spine_preset("basal"), aber gross: hohe Hüfte, tieferer Rumpf mit Rückenfirst (profile="keel") über
  Hals, Rumpf und Schwanz, langer S-Hals, Schwanz lang, kräftiger als die Coelophysis-Peitsche und nach hinten
  ansteigend.
- Arme style="grasp3", lang und nach vorne gestreckt (grosse Krallen), Beine style="runner" (sehr lang).
- Dunkle Querbänder über Rücken und Schwanz (extras).
Form-Unterschiede zu den Verwandten: grösstes basal-Tier mit den längsten Beinen, längste Schnauze, lange nach
vorne greifende Arme, scharfer Rückenfirst (Coelophysis: runder schmaler Rücken, kleiner Kopf, kurze Arme),
kein Kamm (Dilophosaurus/Cryolophosaurus/Monolophosaurus/Guanlong haben Kämme).
Violettgrau mit dunklen Streifen, orange Augen.
"""
from lib import *

PAL = palette(
    (0.50, 0.44, 0.66),
    light=(0.68, 0.62, 0.82),
    dark=(0.28, 0.24, 0.42),
    darker=(0.15, 0.12, 0.26),
    belly=(0.92, 0.88, 0.80),
    mouth=(0.84, 0.38, 0.46),
    eye=(0.96, 0.52, 0.10),
)


def back_bands(d):
    """Dunkle Querbänder über Rumpf und Schwanz (Rückenstreifen-Muster)."""
    for k, (kind, u) in enumerate((("body", 0.3), ("body", 0.7), ("tail", 0.55), ("tail", 0.72), ("tail", 0.88))):
        q = along(d, kind, u)
        d.box(f"band{k}", (0.12, q["w"] + 0.03, q["h"] * 0.6), (0, 0, q["h"] * 0.22), "gdd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])), lod=LOD_CORE if k % 2 == 0 else LOD_DETAIL)


RECIPE = dict(
    id="Liliensternus", plan="Raptor", base_scale=1.1,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, tail_len=4.7, body_len=1.9, body_w=0.7, body_h=0.8, back_z=2.35,
                       body_rise=0.18, tail_base=0.48, tail_end=0.06, tail_lift=0.55, tail_bend=1.4, neck_len=1.45,
                       neck_w=0.42, neck_end=0.32, neck_angle=54, neck_bend=-30, profile="keel", keel_h=0.26,
                       scales_on=(), stripes_on=("body",)),
    head=C(basal_skull, scale=0.66, snout=1.32, height=0.9, width=0.85, jaw_open=16, tilt=-4),
    limbs=[
        C(arms, style="grasp3", length=1.3, thick=0.8, claw_len=1.5, upper_a=-25, lower_a=-30),
        C(biped_legs, style="runner", stride=(22, -12), scale=1.02, thick=0.78, foot="claw", toes=3, dew=True),
    ],
    features=[],
    extras=[back_bands],
)


def build():
    return assemble(RECIPE)
