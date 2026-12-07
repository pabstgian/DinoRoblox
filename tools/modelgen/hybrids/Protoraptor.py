"""Protoraptor = Protoceratops + Velociraptor (Stärke: stärker, wenn er angegriffen wird). Bauplan Ceratopsian.

Konzept: Fächer-Wächter. Ein kleiner, stämmiger Vierbeiner mit Protoceratops-Kopf stellt den kurzen Schwanz steil
auf und spreizt darauf einen riesigen Hahnenschwanz-Fächer aus gebogenen Federn mit Augenflecken – sein
Droh-Rad, mit dem er bei Angriffen grösser wird.
- Protoceratops: grosser Papageienschnabel-Schädel, Nasenhöcker, kurzer Nackenschild mit Randzacken, stämmiger
  Vierbeiner-Rumpf mit Hufen vorne.
- Velociraptor: Sichelkrallen an den Hinterfüssen, gefiederte Vorderbeine (Schwungfedern am Unterarm),
  Federkleid auf Rücken und Flanken, Federschopf.
- Hybrid-Eigenheit: aufgestellter Feder-Fächer mit Augenflecken (Droh-Rad) auf dem steil erhobenen Schwanz.
Palette: Khaki-Braun mit petrolfarbenen und cremeweissen Fächerbinden, orange Augen und Augenflecken.
"""
import math
import re

from lib import *

PAL = palette(
    (0.60, 0.50, 0.34),            # g  Khaki-Braun
    light=(0.95, 0.91, 0.78),      # gl Cremeweiss: Fächerbinden, Schild-Innenfeld
    dark=(0.10, 0.44, 0.48),       # gd Petrol: Federn, Streifen, Schildflecken
    darker=(0.10, 0.15, 0.16),     # gdd Schnabel, Randzacken, Federspitzen
    belly=(0.95, 0.90, 0.74),
    belly_dark=(0.78, 0.68, 0.48),
    mouth=(0.84, 0.40, 0.44),
    eye=(0.99, 0.56, 0.12),        # am Orange (auch Augenflecken im Fächer)
)


def display_fan(d, n=8, length=1.95):
    """Droh-Rad: gebogene Federn strahlen von der erhobenen Schwanzspitze in der Körperebene nach hinten-oben
    (aus der Seite als grosser Halbkreis sichtbar), jede mit Augenfleck an der Spitze."""
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    for i in range(n):
        t = i / (n - 1)
        ang = math.radians(-25 + 150 * t)             # 0 = nach hinten, 90 = senkrecht, >90 nach vorne
        dv = (-math.cos(ang), 0.0, math.sin(ang))
        L = length * (0.78 + 0.22 * math.sin(math.pi * t))
        mid = vadd(tip, vmul(dv, L * 0.55))
        bend = math.radians(-25 + 150 * t + 16)       # Feder biegt sich nach vorne (Hahnenschwanz)
        dv2 = (-math.cos(bend), 0.0, math.sin(bend))
        end = vadd(mid, vmul(dv2, L * 0.5))
        role = "gd" if i % 2 == 0 else "gl"
        d.beam(f"fan{i}a", tip, mid, 0.05, 0.26, role, j, extend=0.04)
        d.beam(f"fan{i}b", mid, end, 0.05, 0.34, role, j, extend=0.04)
        d.beam(f"fanf{i}", vadd(tip, vmul(dv, 0.15)), mid, 0.07, 0.05, "gdd", j,
               lod=LOD_DETAIL)
        for sd, s in SIDES:
            d.box(f"fane{sd}{i}", (0.18, 0.02, 0.2), vadd(end, vadd(vmul(dv2, -0.14), (0, s * 0.03, 0))), "am", j,
                  rot=rot_x_to_dir(dv2), lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)
    for sd, s in SIDES:                                # seitliche Fächerflügel (Front-Ansicht)
        for k in range(2):
            end = vadd(tip, (-0.45, s * (0.75 + 0.3 * k), 0.55 + 0.35 * k))
            d.beam(f"fans{sd}{k}", tip, end, 0.2, 0.04, "gd" if k == 0 else "gl", j)


def front_feathers(d):
    """Velociraptor-Schwungfedern an den Unterarmen (Vorderbeinen), nach hinten-aussen."""
    for sd, s in SIDES:
        K = d.anchors[f"fknee_{sd}"]
        A = d.anchors[f"fankle_{sd}"]
        for i in range(3):
            t = (i + 0.5) / 3
            p = vlerp(K, A, t)
            end = vadd(p, (-0.42, s * 0.22, -0.12 - 0.05 * i))
            d.beam(f"ffth{sd}{i}", vadd(p, (0, s * 0.08, 0)), end, 0.04, 0.14, "gd" if i % 2 == 0 else "gl",
                   f"FrontLower{sd}")


def trim_low(d):
    """Zweiter Querstreifen und Federschindeln jedes zweiten Segments nur bei detail=full."""
    for p in d.parts:
        if re.fullmatch(r"s\d+st1", p.name) or re.fullmatch(r"fcoatb\d1[LR]", p.name):
            p.lod = LOD_DETAIL


RECIPE = dict(
    id="Protoraptor", plan="Ceratopsian", base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=1, tail_len=1.5, body_len=2.1, neck_len=0.35,
                        hip_x=-0.95, back_z=1.75, body_rise=-0.12, body_curve=1.0, body_arch=0.14,
                        body_w=1.3, body_h=1.2, tail_base=0.7, tail_end=0.2, tail_lift=1.45, tail_bend=1.4,
                        neck_angle=-8, neck_w=0.9, neck_end=0.9),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88, stripes_on=("body",), scales_on=(),
    ),
    head=C(ceratopsian_head, scale=1.25, tilt=-4, jaw_open=14, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=0.86, thick=1.05, thigh=1.0, shin=0.9, meta=0.75, knee=-34, ankle=42, foot="claw", toes=3,
                    sickle=True, dew=False),
          front=dict(scale=0.74, thick=1.0, thigh=0.95, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(horns, where="nose", length=0.22, base=0.17, segs=2, up=70, out=0, curve=-6, role="g", tip_role="gdd"),
        C(frill, width=1.75, height=1.05, tilt=52, curve=8, rows=3, rim=9, role="g", inner_role="gl",
          rim_role="gdd", spot_role="gd"),
        C(feather_coat, regions=("body",), n=3, rows=(48.0,), length=0.42, width=0.36, role="gd", role2="g"),
        C(feather_crest, n=3, length=0.42, width=0.1, lift=40, role="gd", role2="gl"),
    ],
    extras=[display_fan, front_feathers, trim_low],
)


def build():
    return assemble(RECIPE)
