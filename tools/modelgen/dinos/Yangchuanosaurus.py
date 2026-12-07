"""Yangchuanosaurus – chinesischer "Tiger" der Jurazeit, Archetyp "carcharo" (wie Giganotosaurus). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf carcharo_skull, kurz und hoch (snout 0.92, height 1.12), mit Nasenknubbel (horns where="nose") und
  höckeriger Leiste über die Schnauze.
- Körper spine_preset("carcharo", profile=("keel", "hump")): Schulterbuckel (hump_at="shoulder") über dem
  Rückenfirst, kurzer dicker Nacken, sehr langer schwerer, fast waagrecht getragener Schwanz.
- Arme style="grasp3" kräftig, Beine style="runner" mit dicken Oberschenkeln.
Form-Unterschiede zu den Verwandten (Silhouette):
- Giganotosaurus: flacher Rücken mit Nackenzacken, Schwanz schräg nach oben.
- Yangchuanosaurus: hoher Buckel über den Schultern, Nasenhöcker vorne auf dem Kopf, längster tief
  getragener Schwanz. Acrocanthosaurus hat einen durchgehenden Kamm statt eines Buckels.
Goldgelb mit schwarzen Tigerstreifen.
"""
from lib import *

PAL = palette(
    (0.90, 0.64, 0.16),
    light=(1.0, 0.82, 0.38),
    dark=(0.14, 0.11, 0.09),          # gd: schwarze Tigerstreifen
    darker=(0.08, 0.06, 0.05),
    belly=(0.98, 0.93, 0.78),
    mouth=(0.84, 0.36, 0.38),
    eye=(0.45, 0.85, 0.30),
)


def nasal_knobs(d):
    """Höckerige Leiste über die Schnauze (Knubbelreihe auf der Keil-Oberseite)."""
    hk = d.head
    x0, x1 = hk.X(-0.15), hk.X(2.15)
    for k, x in enumerate((0.7, 1.0, 1.3)):
        z = 0.81 - 0.58 * (hk.X(x) - x0) / (x1 - x0)
        hk.pyramid(f"nknob{k}", (0.15, 0.13, 0.14), (x, 0, z + 0.04), "gdd", lod=LOD_CORE if k == 1 else LOD_DETAIL)


def tiger_bands(d):
    """Breite schwarze Querbänder über Rumpf und Schwanz."""
    for k, (kind, u) in enumerate((("body", 0.5), ("body", 0.18), ("tail", 0.9), ("tail", 0.76), ("tail", 0.62),
                                   ("tail", 0.48), ("tail", 0.34))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"band{k}", (0.14, q["w"] + 0.04, q["h"] * 0.5), (0, 0, q["h"] * 0.28), "gd", q["joint"], frame=fr)


def hump_knobs(d):
    """Raue Knubbel und schwarze Streifen auf dem Schulterbuckel."""
    top = d.anchors["hump"]
    for k, dx in enumerate((-0.32, 0.0, 0.32)):
        d.pyramid(f"hknob{k}", (0.16, 0.14, 0.16 - 0.04 * abs(k - 1)), vadd(top, (dx, 0, 0.1 - 0.03 * abs(k - 1))),
                  "gdd", "Body", lod=LOD_DETAIL if k != 1 else LOD_CORE)


RECIPE = dict(
    id="Yangchuanosaurus", plan="Raptor",
    base_scale=1.12,           # Grösse: schwerer Jäger, etwas grösser als der Rex-Massstab
    palette=PAL,
    # n_neck=1 hält die Gelenke wie bisher (nur "Neck")
    spine=spine_preset("carcharo", n_neck=1, neck_len=0.7, neck_angle=16, neck_w=0.9, neck_end=0.8,
                       back_z=2.15, body_len=2.4, body_w=1.14, body_h=1.24, body_rise=0.05,
                       tail_len=5.7, tail_base=0.98, tail_end=0.16, tail_lift=-0.1, tail_bend=0.9, tail_flat=1.25,
                       profile=("keel", "hump"), hump_at="shoulder", hump_h=0.9, hump_len=0.55,
                       stripes_on=()),
    head=C(carcharo_skull, scale=1.0, snout=0.92, height=1.12, width=1.0, tilt=-8, jaw_open=20, tooth_len=1.15),
    limbs=[
        C(arms, style="grasp3", length=0.85, thick=1.35, claw_len=1.25),
        C(biped_legs, style="runner", stride=(22, -14), foot="claw", toes=3, dew=True, thick=1.45, scale=1.0),
    ],
    features=[
        C(horns, where="nose", length=0.2, base=0.15, segs=1, up=80, out=0, curve=0, role="gd", tip_role="w",
          collar_role="gdd"),
    ],
    extras=[nasal_knobs, tiger_bands, hump_knobs],
)


def build():
    return assemble(RECIPE)
