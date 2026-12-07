"""Postosuchus – Archetyp "rauisuchian" (eigener Schädel, Rumpf und Beine). Aufrecht laufender
Krokodilverwandter der Trias. Bauplan Sprawler (Animations-Set bleibt).

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf rauisuchian_skull: hoher, schmaler, tiefer Krokodil-Hochkopf mit gewölbter Nase (Keil auf, Keil ab),
  Knochen-Lid über dem Auge, grosses Schädelfenster, Klingenzähne.
- Körper: eigener Pfad mit hoher Hüfte und nach vorne abfallendem Rücken (Hinterbeine viel länger als die
  Vorderbeine), Fassbauch (profile="round"), kurzer kräftiger Hals, hängender Schwanz; Doppelreihe
  Rückenschilde (scutes) vom Nacken bis in den Schwanz.
- Beine: quad_legs mit style="pillar" vorne und hinten – senkrechte Säulenbeine unter dem Körper (kein Spreizer).
Form-Unterschiede (schwarze Seitensilhouette):
- Megalania (Waran): flach am Boden, gespreizte Beine, flacher langer Kopf – Postosuchus: hoch auf geraden
  Beinen, Rücken fällt zur Schulter ab, hoher Kastenkopf.
- Krokodile (Sarcosuchus, Deinosuchus): flache lange Schnauze, Bauch am Boden. Dimetrodon: Segel.
Braungrün-sandfarben mit dunklen Schilden und Flankenband.
"""
from lib import *


PAL = palette(
    (0.60, 0.54, 0.34),            # g  Braungrün-Sand
    light=(0.76, 0.70, 0.48),
    dark=(0.36, 0.28, 0.16),       # gd Flankenband, Schildkiel
    darker=(0.20, 0.15, 0.09),     # gdd Rückenschilde
    belly=(0.90, 0.84, 0.64),
    mouth=(0.80, 0.34, 0.38),
    eye=(0.95, 0.80, 0.10),
)


def paramedian_scutes(d):
    """Doppelreihe gekielter Rückenschilde (Paramedian-Osteoderme) vom Nacken bis zur Schwanzmitte: flache
    dunkle Platte + Kiel-Pyramide je Seite -> gezackte Rückenlinie in der Seitenansicht."""
    n = 12
    for i in range(n):
        u = 0.3 + 0.7 * i / (n - 1)
        q = along(d, ("tail", "body", "neck"), u)
        sz = 0.12 + 0.12 * min(1.0, q["w"] / 0.9)
        for side, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.2, q["h"] / 2 + 0.03)))
            fr = Frame(pos, rot(pitch(q["a"]), roll(-12 * s)))
            d.box(f"pscu{i}{side}", (sz * 1.25, sz, 0.06), (0, 0, 0), "gdd", q["joint"], frame=fr)
            d.add(f"pkeel{i}{side}", "pyramid", (sz * 0.8, sz * 0.5, sz * 0.75), fr.p((0, 0, 0.03 + sz * 0.37)),
                  fr.r, "gd", q["joint"], LOD_CORE if i % 2 == 0 else LOD_DETAIL)


def flank_band(d):
    """Dunkles Längsband an der Flanke (Hals bis Schwanzwurzel) + helle Kehle."""
    for k, (kind, u, ln) in enumerate((("body", 0.5, 2.3), ("tail", 0.86, 1.2), ("neck", 0.5, 0.6))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"fband{k}{side}", (ln, 0.03, q["h"] * 0.18), (0, s * (q["w"] / 2 + 0.012), q["h"] * 0.08), "gd",
                  q["joint"], frame=fr, lod=LOD_DETAIL)


RECIPE = dict(
    id="Postosuchus", plan="Sprawler", base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.8, body_len=2.5, neck_len=0.8, hip_x=-1.1,
                        back_z=2.7, body_rise=-0.62, body_curve=1.0, body_arch=0.1, body_w=0.94, body_h=1.06,
                        tail_base=0.74, tail_end=0.1, tail_lift=-0.7, tail_bend=1.0, neck_angle=34, neck_w=0.76,
                        neck_end=0.64),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.86, scales_on=(), stripes_on=("tail",),
        profile="round", belly_drop=0.24,
    ),
    head=C(rauisuchian_skull, scale=0.9, snout=1.0, tilt=-16, jaw_open=18, tooth_len=1.05),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(style="pillar", scale=1.0, thick=0.8, hip_a=-4, knee=-35, ankle=45, foot="claw", toes=3,
                    dew=False),
          front=dict(style="pillar", scale=0.62, thick=0.82, hip_a=-2, knee=15, ankle=-10, foot="claw", toes=3,
                     dew=False)),
    ],
    features=[],
    extras=[paramedian_scutes, flank_band],
)


def build():
    return assemble(RECIPE)
