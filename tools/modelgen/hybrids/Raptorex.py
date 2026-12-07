"""Raptorex = Velociraptor + Tyrannosaurus rex. Bauplan Raptor.

Konzept: schlanker, steil aufgerichteter, gefiederter Raptor-Läufer auf langen Beinen, der einen
überdimensionierten Rex-Schädel trägt.
Eltern-Merkmale:
- Velociraptor: Federkleid (feather_coat), Federflügel-Arme (wingarm), Raptor-Beine mit angehobener
  Sichelkralle, steifer Stabschwanz mit Federfächer.
- Rex: tyrant_skull (tiefer Kasten-Kopf, Bananenzähne, Augenhöcker), dicker kurzer Rex-Hals.
Hybrid-Eigenheit: aufrechte Haltung (Rumpf ~30 Grad), Feder-Mähne hinter dem Rex-Kopf, Kopf fast so lang
wie der Rumpf. Stärke "schnell und hoher Biss-Schaden": lange Läuferbeine + Riesenkiefer.
Palette: Anthrazit mit Goldfedern.
"""
import re

from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.24, 0.25, 0.31),            # g  Anthrazit-Blau
    light=(0.98, 0.72, 0.20),      # gl Goldfedern
    dark=(0.62, 0.30, 0.10),       # gd Kupfer (Federn, Streifen)
    darker=(0.10, 0.10, 0.13),
    belly=(0.88, 0.86, 0.80),
    mouth=(0.86, 0.36, 0.40),
    eye=(0.30, 0.95, 0.90),
)


def trim_low(*pats):
    """extras-Fabrik: Kern-Teile, deren Name auf ein Muster passt, werden LOD_DETAIL (nur detail=full)."""
    rx = re.compile("|".join(pats))

    def _trim(d):
        for p in d.parts:
            if p.lod == LOD_CORE and rx.fullmatch(p.name):
                p.lod = LOD_DETAIL
    return _trim


def tail_fan(d):
    """Federfächer am steifen Schwanz (wie Velociraptor) + Endfeder."""
    for k, u in enumerate((0.08, 0.24, 0.4)):
        q = along(d, "tail", u)
        for side, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, 0)))
            ln = 0.7 - 0.1 * k
            d.beam(f"tfan{side}{k}", base, vadd(base, R(q["a"], (-ln * 0.75, s * ln * 0.65, 0.03))), 0.16, 0.035,
                   "gl" if k % 2 == 0 else "gd", q["joint"])
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    d.beam("tfanend", tip, vadd(tip, R(q["a"], (-0.6, 0, 0.02))), 0.22, 0.035, "gl", d.spine.last_tail_joint)


def mane(d):
    """Feder-Mähne: lange Federn fächern hinter dem Rex-Schädel vom Hals nach hinten-oben."""
    for k, u in enumerate((0.35, 0.7, 1.0)):
        q = along(d, "neck", u)
        for side, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, q["h"] * 0.25)))
            ln = 0.75 + 0.1 * k
            d.beam(f"mane{side}{k}", base, vadd(base, R(q["a"], (-ln * 0.8, s * ln * 0.45, ln * 0.35))), 0.18,
                   0.04, "gl" if k % 2 == 0 else "gd", q["joint"])


RECIPE = dict(
    id="Raptorex", plan="Raptor", base_scale=0.95,
    palette=PAL,
    spine=spine_preset("raptor", back_z=2.45, body_len=1.75, body_rise=0.95, body_curve=1.0, body_w=0.82,
                       body_h=0.9, tail_len=4.0, tail_lift=0.1, tail_base=0.5, neck_len=0.7, neck_w=0.66,
                       neck_end=0.62, neck_angle=40, neck_bend=-30),
    head=C(tyrant_skull, scale=0.82, jaw_open=24, tilt=-6, tooth_len=1.15),
    limbs=[
        C(arms, style="wingarm", length=1.15, thick=0.85, feathers=6),
        C(biped_legs, style="raptor", stride=(20, -12), scale=1.08, thick=0.9, foot="claw", toes=3),
    ],
    features=[
        C(feather_coat, regions=("body", "neck", "thigh"), n=3, n_neck=2, n_thigh=3, rows=(62.0,),
          length=0.4, width=0.42),
        C(feather_crest, n=4, length=0.5, width=0.1),
    ],
    extras=[tail_fan, mane, trim_low(r"s\d+st1"), diet(246)],
)


def build():
    return assemble(RECIPE)
