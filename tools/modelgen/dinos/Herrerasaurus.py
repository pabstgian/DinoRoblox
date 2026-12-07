"""Herrerasaurus – Archetyp "basal" (wie Coelophysis), der robuste Urjäger. Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull gross und hoch (scale 0.74, height 1.15, breiter) mit langen Zähnen, rauen
  Augenleisten und Wangenwulst; Maul fauchend offen.
- Körper spine_preset("basal") umgebaut zur Schleich-Pose: dicker, kurzer Hals (n_neck=2) flach nach vorne,
  tiefer kräftiger Rumpf mit Rückenfirst (profile="keel"), Rumpf fällt nach vorne ab, Schwanz hoch erhoben.
- Arme style="grasp3" lang mit grossen Krallen (claw_len 1.5), Beine style="runner" kräftig (thick 1.15).
Form-Unterschiede zu den Verwandten (Silhouette):
- Coelophysis: kein langer dünner S-Hals, sondern kurzer dicker Hals tief nach vorne; Schwanz steil
  aufgestellt statt waagrechter Peitsche; doppelt so schwerer Rumpf mit First; viel grösserer Kopf.
- Staurikosaurus: grösser und schwerer, Kopf tief statt hoch getragen, Schwanz hoch, grosse Greifhände.
Rotbraun mit dunklen Querbändern. Keine Hybride hängen am Herrerasaurus.
"""
from lib import *

PAL = palette(
    (0.64, 0.27, 0.20),
    light=(0.80, 0.45, 0.32),
    dark=(0.38, 0.14, 0.12),
    darker=(0.22, 0.08, 0.08),
    belly=(0.95, 0.85, 0.68),
    mouth=(0.85, 0.36, 0.40),
    eye=(0.98, 0.70, 0.12),
)


def brow_ridges(d):
    """Raue dunkle Knochenleisten über den Augen, Wangenwulst und Nasenleiste."""
    hk = d.head
    for sd, s in SIDES:
        hk.box(f"browk{sd}", (0.38, 0.12, 0.1), (0.34, 0.25 * s, 0.47), "gdd", shape="wedge", stretch=False)
        hk.box(f"jugal{sd}", (0.5, 0.04, 0.1), (0.5, 0.2 * s, 0.06), "gd", lod=LOD_DETAIL)


def back_bands(d):
    """Dunkle Querbänder über Rücken und Schwanzwurzel (Sattelflecken)."""
    for k, (kind, u) in enumerate((("body", 0.2), ("body", 0.6), ("tail", 0.85), ("tail", 0.6), ("neck", 0.4))):
        q = along(d, kind, u)
        d.box(f"band{k}", (0.16, q["w"] + 0.03, q["h"] * 0.55), (0, 0, q["h"] * 0.22), "gd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])), lod=LOD_CORE if k < 4 else LOD_DETAIL)


RECIPE = dict(
    id="Herrerasaurus", plan="Raptor", base_scale=1.05,
    palette=PAL,
    # Schleich-Pose: Rumpf nach vorne geneigt, dicker Hals flach nach vorne, Schwanz hoch erhoben
    spine=spine_preset("basal", n_tail=6, n_neck=2, tail_len=4.0, body_len=2.0, hip_x=-0.7, back_z=2.25,
                       body_rise=-0.3, body_curve=1.0, body_w=0.9, body_h=1.02, tail_base=0.62, tail_end=0.08,
                       tail_lift=1.2, tail_bend=1.5, neck_len=0.9, neck_angle=16, neck_bend=-10, neck_w=0.66,
                       neck_end=0.54, profile="keel", keel_h=0.2, profile_on=("tail", "body"), scales_on=(),
                       stripes_on=("body",)),
    head=C(basal_skull, scale=0.74, snout=1.12, height=1.15, width=1.1, jaw_open=22, tilt=-6, tooth_len=1.3),
    limbs=[
        # lange Greifarme nach vorne, grosse Hakenkrallen
        C(arms, style="grasp3", length=1.05, thick=1.0, claw_len=1.5, upper_a=-30, lower_a=-20),
        # kräftige Läuferbeine
        C(biped_legs, style="runner", stride=(24, -14), scale=0.95, thick=1.15, foot="claw", toes=3, dew=True),
    ],
    features=[],
    extras=[brow_ridges, back_bands],
)


def build():
    return assemble(RECIPE)
