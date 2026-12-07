"""Majungasaurus – Madagaskars Abelisaurier, der "Dackel" unter den Raubsauriern. Archetyp "abeli" (wie
Carnotaurus). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf abeli_skull(horns="dome"): kurzer, hoher, stumpfer Schädel mit EINER Stirnkuppel mitten auf dem Kopf,
  raue Knubbelhaut, etwas längere Schnauze als Carnotaurus.
- Körper spine_preset("abeli"), aber lang und tief am Boden: langer Rumpf, sehr dicke Schwanzwurzel,
  kurzer dicker Hals.
- Beine style="pillar" kurz und stämmig, Arme style="nub" (winzige Stummel).
Form-Unterschiede zu den Verwandten (Silhouette):
- Carnotaurus: zwei Stierhörner seitlich, hohe lange Läuferbeine.
- Majungasaurus: Kuppel statt Hörnern, kurze dicke Säulenbeine, Rumpf tief über dem Boden, langer
  Dackel-Rumpf. Ceratosaurus hat ein Nasenhorn, Greifarme und eine Rückenreihe.
Terrakotta mit dunklen Streifen und hellen Narben-Flecken.
"""
from lib import *

PAL = palette(
    (0.76, 0.46, 0.28),
    light=(0.92, 0.66, 0.46),
    dark=(0.44, 0.22, 0.14),
    darker=(0.24, 0.12, 0.08),
    belly=(0.96, 0.88, 0.72),
    mouth=(0.84, 0.38, 0.40),
    eye=(0.96, 0.84, 0.18),
)


def back_scutes(d):
    """Flache Knochenschuppen (Osteoderme) als Doppelreihe über Nacken und Schultern (wie bei Abelisauriern)."""
    for i, (kind, u) in enumerate((("neck", 0.3), ("neck", 0.8), ("body", 0.9), ("body", 0.7))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.pyramid(f"oscute{i}{side}", (0.2, 0.14, 0.12), (0, s * q["w"] * 0.22, q["h"] / 2 + 0.04), "gdd",
                      q["joint"], frame=fr, lod=LOD_CORE if i < 2 else LOD_DETAIL)


def body_stripes(d):
    """Dunkle Querstreifen über Rücken und Schwanz."""
    for k, (kind, u) in enumerate((("body", 0.62), ("body", 0.32), ("body", 0.04), ("tail", 0.82), ("tail", 0.6))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"mstripe{k}", (0.12, q["w"] + 0.03, q["h"] * 0.46), (0, 0, q["h"] * 0.3), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Majungasaurus", plan="Raptor",
    base_scale=1.0,            # Grösse: etwas kleiner als Carnotaurus
    palette=PAL,
    spine=spine_preset("abeli", back_z=1.85, body_len=2.85, body_w=1.16, body_h=1.32, body_rise=0.06,
                       neck_len=0.6, neck_angle=24, tail_len=3.9, tail_lift=0.3, stripes_on=()),
    head=C(abeli_skull, scale=0.98, snout=1.12, height=0.98, width=1.02, tilt=-2, jaw_open=16, horns="dome",
           horn_len=1.25, horn_role="b"),
    limbs=[
        C(arms, style="nub", length=0.85, thick=0.95, claws=4),
        C(biped_legs, style="pillar", stride=(18, -10), foot="claw", toes=3, dew=False, thick=1.0, scale=0.92,
          foot_len=1.15),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=10, size=0.17, role="gl", seed=8, lod=LOD_CORE),
    ],
    extras=[back_scutes, body_stripes],
)


def build():
    return assemble(RECIPE)
