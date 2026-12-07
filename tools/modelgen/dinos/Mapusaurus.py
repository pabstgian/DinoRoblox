"""Mapusaurus – Rudeljäger Südamerikas, Archetyp "carcharo" (wie Giganotosaurus). Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf carcharo_skull, schmal (width 0.78) und etwas länger, Kopf höher getragen.
- Körper spine_preset("carcharo") schlank gemacht: flacher schmaler Rumpf, längerer schräger Hals,
  Schwanz steil nach oben getragen.
- Beine style="runner" mit langen Schienen (hochbeinigster der Familie), Arme style="grasp3".
- Dunkle Querbänder über Rücken, Flanken und Schwanz; kurzer Zackensaum über der Hüfte.
Form-Unterschiede zu den Verwandten (Silhouette):
- Giganotosaurus: gross, waagrecht, Nackenzacken-Krone, Schwanz fast gerade.
- Mapusaurus: kleiner und leicht, sehr lange Beine, Kopf auf schrägem Hals über der Rückenlinie, Schwanz
  steil nach oben gebogen. Carcharodontosaurus ist schwer mit Säulenbeinen, Acrocanthosaurus hat einen Rückenkamm.
Lachsrosa-Terrakotta mit dunklen Bändern.
"""
from lib import *

PAL = palette(
    (0.86, 0.56, 0.44),            # g  Lachsrosa-Terrakotta
    light=(0.96, 0.74, 0.62),
    dark=(0.36, 0.18, 0.15),       # gd Querbänder
    darker=(0.22, 0.11, 0.10),
    belly=(0.98, 0.91, 0.78),
    mouth=(0.78, 0.34, 0.40),
    eye=(0.55, 0.85, 0.30),
)


def cross_bands(d):
    """Dunkle Querbänder über Rücken und Flanken bis weit in den Schwanz (Rudel-Muster)."""
    pts = [("neck", 0.45), ("body", 0.85), ("body", 0.6), ("body", 0.35), ("body", 0.1), ("tail", 0.9),
           ("tail", 0.76), ("tail", 0.62), ("tail", 0.48), ("tail", 0.34), ("tail", 0.2)]
    for k, (kind, u) in enumerate(pts):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"xband{k}", (0.12, q["w"] + 0.04, q["h"] * 0.62), (0, 0, q["h"] * 0.2), "gd", q["joint"], frame=fr)


def hip_saw(d):
    """Kurzer, niedriger Zackensaum über Hüfte und Schwanzwurzel (dunkle Dreiecke)."""
    for k, (kind, u) in enumerate((("body", 0.42), ("body", 0.22), ("body", 0.04), ("tail", 0.9), ("tail", 0.8))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        h = (0.2, 0.26, 0.26, 0.2, 0.14)[k]
        d.pyramid(f"saw{k}", (0.3, 0.08, h), (0, 0, q["h"] / 2 + q["h"] * 0.2 + h / 2), "gdd", q["joint"],
                  frame=fr, rot=pitch(-20))


def snout_ridge(d):
    """Raue Nasenkante (helle Leiste) auf dem Keilschädel."""
    hk = d.head
    x0, x1 = hk.X(-0.15), hk.X(2.15)
    for k, x in enumerate((0.9, 1.3, 1.7)):
        z = 0.81 - 0.58 * (hk.X(x) - x0) / (x1 - x0)
        hk.box(f"nridge{k}", (0.3, 0.08, 0.07), (x, 0, z + 0.02), "gl", rot_=pitch(-12))


RECIPE = dict(
    id="Mapusaurus",
    plan="BigTheropod",
    base_scale=0.95,           # Grösse: kleiner und leichter als Giganotosaurus
    palette=PAL,
    spine=spine_preset("carcharo", back_z=2.75, body_len=2.45, body_w=0.9, body_h=1.02, body_rise=0.22,
                       neck_len=1.2, neck_angle=40, neck_bend=-10, neck_w=0.62, neck_end=0.52,
                       tail_len=4.6, tail_base=0.7, tail_end=0.09, tail_lift=1.25, tail_bend=2.2,
                       stripes_on=()),
    head=C(carcharo_skull, scale=0.98, snout=1.15, width=0.78, height=0.95, tilt=-8, jaw_open=18),
    limbs=[
        C(arms, style="grasp3", length=0.82, thick=0.9, claw_len=1.1),
        C(biped_legs, style="runner", stride=(26, -16), foot="claw", toes=3, dew=True, thick=1.15, scale=1.2,
          shin=1.05),
    ],
    features=[],
    extras=[cross_bands, hip_saw, snout_ridge],
)


def build():
    return assemble(RECIPE)
