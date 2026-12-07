"""Ceratosaurus – "Horn-Echse", Archetyp "abeli" (wie Carnotaurus). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf abeli_skull(horns="nose"): hohe Nasenhorn-Klinge + kleine Tränenbein-Hörner, länger als bei
  Carnotaurus (snout 1.3), riesige Säbelzähne im weit offenen Maul.
- Körper spine_preset("abeli"), schlanker, mit hohem Krokodil-Ruderschwanz (tail_flat 1.6) und einer
  durchgehenden Reihe kleiner spitzer Knochenschuppen (back_plates) von Nacken bis Schwanz.
- Arme style="grasp3" (kurze Greifhand, deutlich länger als die Abelisaurier-Stummel), Beine style="runner".
Form-Unterschiede zu den Verwandten (Silhouette):
- Carnotaurus: Stierhörner seitlich, glatter Rücken mit Flankenhöckern, Stummelarme.
- Ceratosaurus: ein Horn vorne auf der Nase, gezackte Rückenlinie, hoher Ruderschwanz, Greifarme.
  Majungasaurus hat eine Kuppel und kurze Säulenbeine.
Dunkles Oliv-Schiefer mit blutroten Streifen.
"""
from lib import *

PAL = palette(
    (0.30, 0.33, 0.24),
    light=(0.46, 0.50, 0.36),
    dark=(0.80, 0.16, 0.12),          # gd: rote Streifen, Spitzen der Rückenreihe
    darker=(0.11, 0.12, 0.09),
    belly=(0.86, 0.82, 0.66),
    mouth=(0.78, 0.26, 0.30),
    eye=(1.0, 0.32, 0.08),            # glutrotes Auge
    teeth=(1.0, 0.98, 0.9),
)


def blade_edge(d):
    """Rote Vorderkante und dunkle Spitze auf der Nasenhorn-Klinge, rote Brauen-Akzente."""
    hk = d.head
    hl = 1.35
    hk.box("nhedge", (0.05, 0.1, 0.24 * hl), (1.11, 0, 0.67 + 0.12 * hl), "gd")
    for side, s in SIDES:
        hk.box(f"browr{side}", (0.3, 0.05, 0.06), (0.45, 0.42 * s, 0.68), "gd", stretch=False, lod=LOD_DETAIL)


def red_stripes(d):
    """Blutrote Querstreifen über Rumpf und Ruderschwanz."""
    for k, (kind, u) in enumerate((("body", 0.7), ("body", 0.38), ("body", 0.06), ("tail", 0.8), ("tail", 0.6),
                                   ("tail", 0.4))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"rstripe{k}", (0.1, q["w"] + 0.03, q["h"] * 0.4), (0, 0, q["h"] * 0.12), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Ceratosaurus", plan="Raptor",
    base_scale=1.05,           # Grösse: etwa Rex-Massstab
    palette=PAL,
    spine=spine_preset("abeli", back_z=2.05, body_len=2.25, body_w=0.94, body_h=1.12, body_rise=0.14,
                       neck_len=0.85, neck_angle=30, neck_bend=-10, neck_w=0.72, neck_end=0.62,
                       tail_len=4.0, tail_base=0.8, tail_end=0.16, tail_lift=0.3, tail_flat=1.6, stripes_on=()),
    head=C(abeli_skull, scale=1.0, snout=1.3, height=1.0, width=0.86, tilt=-4, jaw_open=26, tooth_len=1.6,
           horns="nose", horn_len=1.35, horn_role="b"),
    limbs=[
        C(arms, style="grasp3", length=0.62, thick=1.0, claw_len=0.9),
        C(biped_legs, style="runner", stride=(24, -14), foot="claw", toes=3, dew=True, thick=1.15, scale=0.98),
    ],
    features=[
        # durchgehende Reihe kleiner spitzer Knochenschuppen (Osteoderme) von Nacken bis Schwanz
        C(back_plates, n=13, kinds=("tail", "body", "neck"), u_from=0.12, u_to=0.97, height=0.34, alternate=False,
          shape="spike", role="gdd", tip_role="gd", peak=0.62, min_h=0.5),
    ],
    extras=[blade_edge, red_stripes],
)


def build():
    return assemble(RECIPE)
