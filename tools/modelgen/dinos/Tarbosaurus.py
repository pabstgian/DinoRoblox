"""Tarbosaurus – Archetyp "tyrant" (Referenz TyrannosaurusRex). Der Wüsten-Tyrannosauride aus der Mongolei.
Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf tyrant_skull, aber lang, niedrig und von oben schmal (snout 1.26, width 0.76, height 0.88); Augen
  weniger nach vorn gerichtet als beim Rex (look 14), Reihe rauer Nasenhöcker als Sägekante auf dem
  Schnauzenrücken, Wangenstacheln (Jugalhörner) nach aussen-hinten.
- Körper spine_preset("tyrant"), aber flach gestreckte Pirsch-Haltung: Hals schräg nach vorne statt S-Hals
  (Kopf vor und unter der Rückenlinie), niedriger Rücken, sehr langer, fast gerade getragener Schwanz.
- Arme style="nub": die winzigsten Ärmchen der Familie. Beine style="pillar", kürzer als beim Rex.
Form-Unterschiede zur Familie (schwarze Seitensilhouette):
- Rex: hoher S-Hals mit hoch getragenem Kastenkopf – Tarbosaurus: langer flacher Kopf weit vorne und tief.
- Daspletosaurus: kurzer hoher Kopf mit Hörnern + Schulterbuckel. Albertosaurus/Gorgosaurus: lange
  Läuferbeine. Yutyrannus: Federkleid. Tarbosaurus ist das längste und niedrigste Tier der Gruppe.
Sandfarben mit dunklen Sattelflecken.
"""
from lib import *

PAL = palette(
    (0.76, 0.64, 0.42),            # g  Wüstensand
    light=(0.90, 0.80, 0.60),
    dark=(0.42, 0.28, 0.16),       # gd dunkelbraune Sättel
    darker=(0.24, 0.15, 0.08),
    belly=(0.96, 0.92, 0.80),
    mouth=(0.80, 0.36, 0.38),
    eye=(0.92, 0.40, 0.10),
)


def tarbo_face(d):
    """Sägekante aus rauen Nasenhöckern, Wangenstacheln nach aussen-hinten."""
    hk = d.head
    for k in range(5):
        h = (0.12, 0.17, 0.2, 0.16, 0.11)[k]
        hk.pyramid(f"tnas{k}", (0.16, 0.14, h), (0.9 + 0.19 * k, 0, 0.74 - 0.075 * k + h / 2), "gdd" if k % 2 else "gd",
                   rot_=pitch(-14), stretch=True)
    for side, s in SIDES:
        d.spike(f"tjug{side}", 0.15 * hk.scale, 0.34 * hk.scale, hk.p((0.2, 0.6 * s, 0.06), stretch=False),
                hk.dir((-0.55, s * 0.7, -0.35)), "gdd", hk.joint)


def saddles(d):
    """Dunkle Sattelflecken quer über den Rücken (Rumpf und Schwanz)."""
    for k, (kind, u) in enumerate((("body", 0.3), ("body", 0.75), ("tail", 0.85), ("tail", 0.62), ("tail", 0.4),
                                   ("tail", 0.2))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"saddle{k}", (0.34, q["w"] * 0.9 + 0.04, 0.05), (0, 0, q["h"] / 2 + 0.06), "gd", q["joint"],
              frame=fr, lod=LOD_CORE if k < 4 else LOD_DETAIL)


RECIPE = dict(
    id="Tarbosaurus",
    plan="BigTheropod",
    base_scale=0.95,           # Grösse: nur hier ändern (etwas kleiner als der Rex)
    palette=PAL,
    spine=spine_preset("tyrant", tail_len=4.9, hip_x=-0.75, back_z=1.95, body_rise=0.1, body_w=1.3, body_h=1.36,
                       tail_base=0.9, tail_lift=0.12, tail_bend=1.0, neck_len=0.95, neck_angle=26, neck_bend=-14,
                       neck_w=0.94, neck_end=0.76),
    head=C(tyrant_skull, scale=1.0, snout=1.26, width=0.76, height=0.88, tilt=-7, jaw_open=18, look=14,
           bosses=False),
    limbs=[
        C(arms, style="nub", length=0.75, thick=0.8, claws=2),
        C(biped_legs, style="pillar", stride=(24, -14), foot="claw", toes=3, dew=True, scale=1.0, foot_len=1.05),
    ],
    features=[],
    extras=[tarbo_face, saddles],
)


def build():
    return assemble(RECIPE)
