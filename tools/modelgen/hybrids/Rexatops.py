"""Rexatops = Tyrannosaurus rex + Triceratops. Bauplan Ceratopsian.

Konzept: schwerer Vierbeiner mit hoher Rex-Hüfte auf langen Rex-Beinen; der Rücken fällt steil zum riesigen
Tri-Schild ab, der Kasten-Schädel des Rex mit drei Hörnern sitzt tief vorne wie bei einem angreifenden Stier.
Dazu zwei Rex-Winzig-Ärmchen vorne an der Brust und ein schräg hoch gereckter Rex-Schwanz.
Eltern-Merkmale:
- Rex: tyrant_skull mit Bananenzähnen und weit offenem Kiefer, Winzig-Ärmchen mit 2 Fingern, dicker, hoch
  getragener Rex-Schwanz, Säulen-Hinterbeine mit Krallenfüssen.
- Triceratops: Vierbeiner-Rumpf mit Hufen vorne, riesiges Nackenschild mit Randzacken, 2 lange Stirnhörner
  + Nasenhorn.
Hybrid-Eigenheit: Stier-Haltung (Hüfte hoch, Kopf tief), sechs Gliedmassen (4 Beine + Brust-Ärmchen), Schild-Randzacken als Zahnkrone (Zahnweiss),
Wangenhörner am Rex-Kiefer. Stärke "erster Angriff doppelt, starker Biss": Kiefer weit offen, lange Fänge.
Palette: Blutrot-Kastanie, Schild mit orangem Innenfeld.
"""
import re

from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.58, 0.20, 0.17),            # g  Kastanienrot
    light=(0.96, 0.62, 0.26),      # gl Schild-Innenfeld, Muskelflächen: Orange
    dark=(0.32, 0.10, 0.09),       # gd Streifen
    darker=(0.17, 0.06, 0.06),     # gdd Hornbasis, Schildrand
    belly=(0.95, 0.86, 0.66),
    mouth=(0.86, 0.36, 0.40),
    eye=(0.98, 0.86, 0.16),
)


def trim_low(*pats):
    """extras-Fabrik: Kern-Teile, deren Name auf ein Muster passt, werden LOD_DETAIL (nur detail=full)."""
    rx = re.compile("|".join(pats))

    def _trim(d):
        for p in d.parts:
            if p.lod == LOD_CORE and rx.fullmatch(p.name):
                p.lod = LOD_DETAIL
    return _trim


def chest_arms(d):
    """Rex-Ärmchen vorne an der Brust, vor den Vorderbeinen."""
    q = d.spine.at("body", 0.97)
    arms(d, shoulder=(q["pos"][0] + 0.12, 0.5 * q["w"], q["pos"][2] - 0.42 * q["h"]), style="short", claws=2,
         length=1.25, thick=1.35)


RECIPE = dict(
    id="Rexatops",
    plan="Ceratopsian",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.5, body_len=2.9, neck_len=0.5, hip_x=-1.2,
                        back_z=2.55, body_rise=-1.0, body_curve=1.0, body_arch=0.2, body_w=1.75, body_h=1.55,
                        tail_base=1.0, tail_end=0.15, tail_lift=1.5, tail_bend=1.4, neck_angle=-12, neck_w=1.1,
                        neck_end=1.0),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.86, profile="round", belly_drop=0.24, scales_on=(),
    ),
    head=C(tyrant_skull, scale=1.0, tilt=-6, jaw_open=28, tooth_len=1.25),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(style="pillar", scale=1.3, thick=0.95, foot="claw", toes=3, dew=True, knee=-36, ankle=44),
          front=dict(scale=1.02, thick=1.12, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof", toes=3)),
        C(chest_arms),
    ],
    features=[
        C(horns, where="brow", length=1.35, base=0.17, segs=3, up=28, out=12, curve=-7),
        C(horns, where="nose", length=0.5, base=0.16, segs=2, up=70, out=0, curve=-10),
        C(horns, where="cheek", length=0.32, base=0.12, segs=1, up=-20, out=80, curve=0, role="gdd"),
        C(frill, width=2.6, height=1.95, tilt=64, curve=10, thickness=0.16, rows=5, rim=11, rim_role="w"),
    ],
    extras=[trim_low(r"s\d+st1", r"s\d+hl[LR]"), diet(246)],
)


def build():
    return assemble(RECIPE)
