"""Brachirex = Brachiosaurus + Tyrannosaurus rex. Bauplan Sauropod.

Konzept: Giraffen-Sauropode mit senkrecht aufsteigendem Riesenhals, der oben wie ein Kranhaken nach vorne
umbiegt; am Haken hängt ein Rex-Schädel mit offenem Maul (Blick nach unten). Hohe Schulter, lange Vorderbeine,
hoch getragener dicker Rex-Schwanz.
Eltern-Merkmale:
- Brachiosaurus: fast senkrechter Langhals, Vorderbeine länger als Hinterbeine, Säulenbeine, Widerrist-Buckel,
  Giraffen-Flecken.
- Rex: tyrant_skull mit Bananenzähnen und Augenhöckern, dicker hoch getragener Schwanz, Krallen an den Säulenfüssen.
Hybrid-Eigenheit: Kranhaken-Hals (oben nach vorn gebogen) und Zackenkamm (Pyramiden-Stacheln) den ganzen Hals
hinauf bis zum Hinterkopf.
Stärke "riesige HP und starker Biss": Riesenkörper + Rex-Kopf.
Palette: Sandbeige mit dunkelbraunen Flecken und rostrotem Halskamm.
"""
from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.80, 0.66, 0.44),            # g  Sandbeige
    light=(0.93, 0.84, 0.64),
    dark=(0.46, 0.27, 0.16),       # gd Flecken
    darker=(0.62, 0.20, 0.12),     # gdd Rostrot (Halskamm)
    belly=(0.96, 0.92, 0.80),
    mouth=(0.84, 0.36, 0.42),
    eye=(0.98, 0.78, 0.12),
)


def neck_spikes(d):
    """Zackenkamm aus Pyramiden-Stacheln den Hals hinauf, zum Kopf hin kleiner."""
    n = 7
    for i in range(n):
        u = 0.04 + 0.9 * i / (n - 1)
        q = along(d, ("neck",), u)
        k = 1.0 - 0.45 * i / (n - 1)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.pyramid(f"nspk{i}", (0.3 * k, 0.14 * k, 0.42 * k), (0, 0, q["h"] / 2 + 0.18 * k), "gdd", q["joint"],
                  frame=fr, rot=pitch(-25))


def withers(d):
    """Widerrist-Buckel über den Schultern (Brachiosaurus)."""
    q = along(d, ("body",), 0.82)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("wither", (0.9, q["w"] * 0.7, 0.22), (0, 0, q["h"] / 2 + 0.08), "g", q["joint"], frame=fr)
    d.box("withertop", (0.7, q["w"] * 0.45, 0.06), (0, 0, q["h"] / 2 + 0.2), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Brachirex",
    plan="Sauropod",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=4, tail_len=2.9, body_len=2.5, neck_len=3.1, hip_x=-1.2,
                        back_z=2.2, body_rise=1.35, body_curve=1.0, body_arch=0.12, body_w=1.5, body_h=1.6,
                        tail_base=0.95, tail_end=0.15, tail_lift=1.1, tail_bend=1.3, neck_angle=88, neck_bend=-16,
                        neck_w=0.9, neck_end=0.58),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body"), scales_on=(),
    ),
    head=C(tyrant_skull, scale=0.8, tilt=-40, jaw_open=26),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.12, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar",
                    toes=3),
          front=dict(scale=1.15, thick=1.1, thigh=1.25, shin=1.3, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "neck", "tail"), n=12, size=0.3, role="gd", seed=7, top=False, lod=LOD_CORE),
    ],
    extras=[neck_spikes, withers, diet(246)],
)


def build():
    return assemble(RECIPE)
