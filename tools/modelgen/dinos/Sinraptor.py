"""Sinraptor – "chinesischer Räuber", Archetyp "carcharo" (wie Giganotosaurus), schlanker Hetzjäger. Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf carcharo_skull flach und lang (snout 1.28, height 0.8) mit Doppelleiste: zwei niedrige Längskämme
  auf der Keil-Oberseite (eigene Funktion twin_crest, folgt der Schräge des Schädels).
- Körper spine_preset("carcharo") schlank: schmaler Rumpf, dünner langer Schwanz, S-Hals.
- Beine style="runner" lang und dünn, Arme style="grasp3".
Form-Unterschiede zu den Verwandten (Silhouette):
- Giganotosaurus: gross und schwer, Nackenzacken-Krone, Kopf ohne Kamm.
- Sinraptor: flacher langer Kopf mit Doppelkamm (gezackte Oberkante), dünner Körper, kleiner Kopf
  auf S-Hals. Allosaurus hat Augenhörner, Mapusaurus ist grösser und ohne Kopfkamm.
Violett mit dunklen Streifen.
"""
from lib import *

PAL = palette(
    (0.52, 0.36, 0.64),
    light=(0.74, 0.60, 0.86),
    dark=(0.30, 0.18, 0.42),
    darker=(0.16, 0.09, 0.24),
    belly=(0.96, 0.90, 0.92),
    mouth=(0.88, 0.40, 0.46),
    eye=(0.98, 0.72, 0.14),
)


def twin_crest(d):
    """Doppelleiste: zwei parallele niedrige Längskämme von der Nase bis über die Augen, Oberkante gezackt."""
    hk = d.head
    x0, x1 = hk.X(-0.15), hk.X(2.15)
    hs = (0.18, 0.3, 0.38, 0.32, 0.2)
    for side, s in SIDES:
        for k, (x, h) in enumerate(zip((1.55, 1.27, 0.99, 0.71, 0.43), hs)):
            z = 0.81 - 0.58 * (hk.X(x) - x0) / (x1 - x0)
            hk.box(f"tcrest{side}{k}", (0.3, 0.05, h), (x, 0.13 * s, z + h / 2 - 0.02), "gd", rot_=pitch(-10))
            hk.pyramid(f"tcrestt{side}{k}", (0.16, 0.05, 0.09), (x - 0.04, 0.13 * s, z + h + 0.02), "gdd",
                       rot_=pitch(-25), lod=LOD_DETAIL if k % 2 else LOD_CORE)


def body_stripes(d):
    """Schmale dunkle Längsstreifen an den Flanken (Hetzjäger-Muster)."""
    for side, s in SIDES:
        for k, (kind, u, ln) in enumerate((("body", 0.5, 1.6), ("tail", 0.82, 1.1))):
            q = along(d, kind, u)
            d.box(f"lstripe{side}{k}", (ln, 0.03, 0.08), (0, s * (q["w"] / 2 + 0.015), q["h"] * 0.12), "gd",
                  q["joint"], frame=Frame(q["pos"], pitch(q["a"])))


RECIPE = dict(
    id="Sinraptor", plan="Raptor",
    base_scale=1.0,
    palette=PAL,
    spine=spine_preset("carcharo", back_z=2.45, body_len=2.2, body_w=0.76, body_h=0.86, body_rise=0.2,
                       neck_len=1.05, neck_angle=30, neck_bend=-8, neck_w=0.5, neck_end=0.44,
                       tail_len=4.4, tail_base=0.56, tail_end=0.07, tail_lift=0.7, tail_bend=1.4,
                       stripes_on=()),
    head=C(carcharo_skull, scale=0.86, snout=1.28, height=0.8, width=0.85, tilt=-3, jaw_open=16, tooth_len=0.95),
    limbs=[
        C(arms, style="grasp3", length=0.95, thick=0.85, claw_len=1.2),
        C(biped_legs, style="runner", stride=(26, -16), foot="claw", toes=3, dew=False, thick=0.95, scale=1.1),
    ],
    features=[],
    extras=[twin_crest, body_stripes],
)


def build():
    return assemble(RECIPE)
