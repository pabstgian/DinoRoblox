"""Allosaurus – der ikonische Jura-Jäger, Archetyp "carcharo" (wie Giganotosaurus). Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf carcharo_skull ohne Kinn (chin=False), kürzer und etwas höher; grosse dreieckige Augenhörner
  (horns where="brow") vor/über den Augen + zwei knubbelige Leisten über die Schnauze.
- Körper spine_preset("carcharo"), aber aufrechter S-Hals (Kopf hoch getragen), steigender Rumpf mit
  vorgewölbter Brust, kürzerer Schwanz.
- Arme style="grasp3" lang mit grossen Krallen, Beine style="runner".
Form-Unterschiede zu den Verwandten (Silhouette):
- Giganotosaurus: gross, Kopf tief vorne auf flachem Hals, kein Horn.
- Allosaurus: kleiner, Augenhörner als Spitzen über dem Kopf, Kopf hoch auf S-Hals, lange Greifarme.
  Sinraptor hat einen flachen Kopf mit Doppelleiste, Yangchuanosaurus einen Nasenknubbel und Schulterbuckel.
Rot-Orange mit Goldakzenten.
"""
from lib import *

PAL = palette(
    (0.86, 0.40, 0.18),            # g  feuriges Rot-Orange
    light=(1.0, 0.74, 0.34),       # gl Gold
    dark=(0.40, 0.12, 0.08),       # gd tiefes Rotbraun (Streifen, Hörner)
    darker=(0.20, 0.06, 0.05),
    belly=(0.98, 0.90, 0.68),
    mouth=(0.80, 0.30, 0.36),
    eye=(1.0, 0.84, 0.12),
)


def snout_ridges(d):
    """Zwei knubbelige Leisten über die Schnauze (folgen der Keil-Oberseite)."""
    hk = d.head
    x0, x1 = hk.X(-0.15), hk.X(2.15)
    for side, s in SIDES:
        for k, x in enumerate((0.95, 1.3, 1.65)):
            z = 0.81 - 0.58 * (hk.X(x) - x0) / (x1 - x0)
            hk.box(f"sridge{side}{k}", (0.3, 0.07, 0.07), (x, 0.15 * s, z + 0.02), "gd", rot_=pitch(-12))
            hk.pyramid(f"sknob{side}{k}", (0.1, 0.08, 0.1), (x, 0.15 * s, z + 0.08), "gdd", lod=LOD_DETAIL)


def broad_chest(d):
    """Breite vorgewölbte Brust unter der Schulter."""
    q = along(d, "body", 0.8)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("chest", (0.75, q["w"] * 1.12, q["h"] * 0.55), (0.12, 0, -q["h"] * 0.22), "g", q["joint"], frame=fr)
    d.box("chestb", (0.6, q["w"] * 0.8, 0.06), (0.16, 0, -q["h"] * 0.5), "b", q["joint"], frame=fr)


def back_stripes(d):
    """Dunkle Querstreifen mit goldenem Saum über dem Rücken."""
    for k, (kind, u) in enumerate((("body", 0.75), ("body", 0.4), ("body", 0.08), ("tail", 0.8), ("tail", 0.6))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"bstripe{k}", (0.11, q["w"] + 0.03, q["h"] * 0.5), (0, 0, q["h"] * 0.26), "gd", q["joint"], frame=fr)
        d.box(f"bstripeg{k}", (0.05, q["w"] + 0.035, q["h"] * 0.4), (0.09, 0, q["h"] * 0.3), "gl", q["joint"],
              frame=fr, lod=LOD_DETAIL)


RECIPE = dict(
    id="Allosaurus",
    plan="BigTheropod",
    base_scale=0.95,           # Grösse: kleiner als Giganotosaurus
    palette=PAL,
    spine=spine_preset("carcharo", back_z=2.25, body_len=2.4, body_rise=0.35, body_w=1.0, body_h=1.14,
                       neck_len=1.3, neck_angle=64, neck_bend=-22, neck_w=0.68, neck_end=0.54,
                       tail_len=4.3, tail_lift=0.5, stripes_on=()),
    head=C(carcharo_skull, scale=1.0, snout=0.92, height=1.08, width=0.95, tilt=-6, jaw_open=22, chin=False),
    limbs=[
        C(arms, style="grasp3", length=1.15, thick=1.2, claw_len=1.6),
        C(biped_legs, style="runner", stride=(24, -14), foot="claw", toes=3, dew=True, thick=1.2, scale=1.0),
    ],
    features=[
        # grosse dreieckige Augenhörner (Tränenbein-Hörner)
        C(horns, where="brow", length=0.5, base=0.2, segs=1, up=72, out=6, curve=0, role="gd", tip_role="gl",
          collar_role="gdd"),
    ],
    extras=[snout_ridges, broad_chest, back_stripes],
)


def build():
    return assemble(RECIPE)
