"""Ankyrex = Ankylosaurus + Tyrannosaurus rex. Bauplan Armored.

Konzept: flacher, sehr breiter Panzer-Tank, waagrecht auf Rex-Säulenbeinen; vorne ein abgeflachter,
verbreiterter Rex-Schädel mit Panzerhelm, hinten ein Skorpion-Schwanz, der die Keule hoch über den Rücken trägt.
Eltern-Merkmale:
- Ankylosaurus: Vollpanzer aus Osteoderm-Reihen mit Knubbeln und Seitenstacheln, Keulenschwanz, Schädel- und
  Wangenhörnchen, breiter flacher Rumpf.
- Rex: tyrant_skull (abgeflacht) mit Bananenzähnen, Säulenbeine mit Keil-Muskel und Krallenfüssen.
Hybrid-Eigenheit: Skorpion-Schwanz (Keule hoch erhoben statt am Boden), Panzer-Helm auf dem Rex-Schädel.
Stärke "hohe Verteidigung und hoher Angriff": Vollpanzer + Riesenkiefer.
Palette: Stahlgrau mit Rost-Panzer.
"""
import re

from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.45, 0.48, 0.53),            # g  Stahlgrau
    light=(0.64, 0.68, 0.72),
    dark=(0.66, 0.34, 0.15),       # gd Rost (Panzer)
    darker=(0.20, 0.20, 0.24),
    belly=(0.88, 0.82, 0.70),
    mouth=(0.84, 0.36, 0.40),
    eye=(1.0, 0.36, 0.12),
)


def trim_low(*pats):
    """extras-Fabrik: Kern-Teile, deren Name auf ein Muster passt, werden LOD_DETAIL (nur detail=full)."""
    rx = re.compile("|".join(pats))

    def _trim(d):
        for p in d.parts:
            if p.lod == LOD_CORE and rx.fullmatch(p.name):
                p.lod = LOD_DETAIL
    return _trim


def helmet(d):
    """Panzerhelm auf dem Rex-Schädel: 2 Platten-Reihen + Knubbel."""
    hk = d.head
    for k, x in enumerate((0.05, 0.4, 0.75)):
        for sd, s in (("", 0),) if k == 1 else SIDES:
            hk.box(f"helm{k}{sd}", (0.3, 0.3, 0.08), (x, 0.24 * s, 0.88), "gd", stretch=False)
            hk.box(f"helmk{k}{sd}", (0.14, 0.14, 0.12), (x, 0.24 * s, 0.97), "gdd", stretch=False, shape="pyramid",
                   uniform=True)


def drop_knobs(d):
    """Knubbel der äussersten Panzerreihe weglassen (Teile-Budget)."""
    d.remove(lambda p: re.fullmatch(r"armk\d2[LR]", p.name) is not None)


RECIPE = dict(
    id="Ankyrex",
    plan="Armored",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.0, body_len=3.0, neck_len=0.45, hip_x=-1.2,
                        back_z=2.0, body_rise=0.0, body_curve=1.0, body_arch=0.15, body_w=2.3, body_h=1.05,
                        tail_base=0.8, tail_end=0.26, tail_lift=2.0, tail_bend=2.6, tail_flat=0.9,
                        neck_angle=-5, neck_w=1.1, neck_end=1.0),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85, stripes_on=(), scales_on=(), top_stripe=False,
    ),
    head=C(tyrant_skull, scale=0.95, width=1.3, height=0.72, tilt=-4, jaw_open=20),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(style="pillar", scale=0.78, thick=1.1, foot="claw", toes=3, dew=False, knee=-14, ankle=16),
          front=dict(style="pillar", scale=0.72, thick=1.05, foot="claw", toes=3, dew=False, knee=4, ankle=-2)),
    ],
    features=[
        C(armor_plates, kinds=("body",), u_from=0.06, u_to=0.94, n=5, rows=(0.0, 35.0, 68.0), size=0.55,
          knobs=True, side_spikes=True, spike_len=0.7, role="gd", knob_role="gdd", spike_role="w"),
        C(armor_plates, kinds=("tail",), u_from=0.3, u_to=0.92, n=3, rows=(0.0,), size=0.4, knobs=False,
          side_spikes=True, spike_len=0.4, role="gd", spike_role="w"),
        C(club_tail, size=0.85, role="gd", knob_role="gdd"),
        C(horns, where="skull", length=0.45, base=0.16, segs=1, up=-10, out=65, curve=0, role="gdd", tip_role="w"),
        C(horns, where="cheek", length=0.3, base=0.12, segs=1, up=-35, out=70, curve=0, role="gdd", tip_role="w"),
    ],
    extras=[helmet, drop_knobs, trim_low(r"helmk\d[LR]?", r"arm\d2[LR]", r"s\d+hl[LR]", r"arms\d[LR]_\d+"), diet(246)],
)


def build():
    return assemble(RECIPE)
