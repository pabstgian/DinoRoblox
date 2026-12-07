"""Yutyrannus – Archetyp "tyrant" (Referenz TyrannosaurusRex). Der "gefiederte Tyrann" aus der Kreide Chinas.
Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf tyrant_skull, lang und niedrig (snout 1.12, height 0.88), Nasenkamm head_crest("ridge") auf der
  Schnauze, Federschopf am Hinterkopf.
- Körper spine_preset("tyrant"), schlanker, mit Federkleid feather_coat über Rumpf, Hals, Schwanzwurzel und
  Oberschenkel, Federmähne auf Nacken und Rücken, Federfächer an der Schwanzspitze.
- Arme style="grasp3": lange Greifarme mit 3 Fingern (der einzige Dreifinger-Tyrann). Beine style="pillar".
Form-Unterschiede zur Familie (schwarze Seitensilhouette):
- Rex und alle anderen Tyrannen: glatte Haut, Zweifinger-Ärmchen – Yutyrannus: zottige Federkontur (Mähne,
  abstehende Schindeln, Schwanzfächer), Nasenkamm und lange Dreifinger-Arme.
Federweiss-Creme mit blauen Federspitzen.
"""
import math
from lib import *

PAL = palette(
    (0.94, 0.88, 0.80),            # g  Federweiss-Creme
    light=(1.0, 0.97, 0.92),
    dark=(0.30, 0.52, 0.66),       # gd Blaue Federspitzen / Streifen
    darker=(0.16, 0.30, 0.44),
    belly=(1.0, 0.94, 0.84),
    mouth=(0.84, 0.42, 0.46),
    eye=(0.98, 0.70, 0.12),
)


def mane(d):
    """Federmähne: breite, schräg nach hinten stehende Federblätter auf Nacken und Rücken (in der Seitenansicht
    eine gezackte Kontur), zottiger Federsaum unter dem Bauch, Federfächer an der Schwanzspitze."""
    for i in range(6):
        u = 0.02 + 0.92 * i / 5
        q = along(d, ("body", "neck"), u)
        a = q["a"]
        top = vadd(q["pos"], R(a, (0.1, 0, q["h"] / 2 - 0.04)))
        end = vadd(top, vmul(R(a, (-0.8, 0, 0.6)), 0.62 - 0.03 * i))
        d.beam(f"mane{i}", top, end, 0.08, 0.2, "gd" if i % 2 == 0 else "gdd", q["joint"],
               lod=LOD_DETAIL if i in (1, 4) else LOD_CORE)
    for i, u in enumerate((0.25, 0.5, 0.75)):
        q = along(d, "body", u)
        for side, s in SIDES:
            p = vadd(q["pos"], R(q["a"], (0.05, s * q["w"] * 0.36, -q["h"] * 0.42)))
            e = vadd(p, R(q["a"], (-0.32, s * 0.06, -0.42)))
            d.beam(f"fringe{i}{side}", p, e, 0.07, 0.26, "gl" if i % 2 == 0 else "gd", "Body",
                   lod=LOD_DETAIL if i == 1 else LOD_CORE)
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    for k in range(5):
        t = (k - 2) / 2.0
        ang = math.radians(30 * t)
        end = vadd(tip, (-0.8 * math.cos(ang), 0.8 * math.sin(ang), 0.06 * (2 - abs(t) * 2)))
        d.beam(f"plume{k}", tip, end, 0.18, 0.05, "gd" if k % 2 == 0 else "gl", j,
               lod=LOD_DETAIL if k in (1, 3) else LOD_CORE)


RECIPE = dict(
    id="Yutyrannus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=spine_preset("tyrant", tail_len=4.4, n_tail=5, back_z=2.15, body_rise=0.2, body_w=1.24, body_h=1.34,
                       tail_base=0.86, tail_end=0.14, tail_lift=0.45, n_neck=1, neck_len=0.72, neck_angle=40,
                       neck_w=0.9, neck_end=0.76, belly_drop=0.26, scales_on=(), stripes_on=("tail",)),
    head=C(tyrant_skull, scale=0.95, snout=1.12, width=0.86, height=0.88, tilt=-4, jaw_open=18, look=22,
           bosses=False),
    limbs=[
        C(arms, style="grasp3", length=1.0, thick=1.15, claw_len=1.2),
        C(biped_legs, style="pillar", stride=(22, -12), foot="claw", toes=3, dew=True, thick=0.92, scale=1.04),
    ],
    features=[
        C(head_crest, style="ridge", size=0.95, role="gd", edge_role="gdd"),
        C(feather_crest, n=4, length=0.6, width=0.12, role="gd", role2="gl", lift=55),
        C(feather_coat, regions=("body", "neck", "thigh"), n=4, n_neck=2, n_thigh=3, rows=(55.0, 95.0),
          ridge=False, length=0.5, width=0.34, lift=22, role="gl", role2="gd"),
        C(feather_coat, regions=("tail",), n=3, rows=(60.0,), ridge=False, length=0.5, width=0.4, lift=18,
          u_from=0.55, u_to=0.95, role="g", role2="gd"),
    ],
    extras=[mane],
)


def build():
    return assemble(RECIPE)
