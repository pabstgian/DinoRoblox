"""Desmatosuchus – gepanzerter Pflanzenfresser: breiter, niedriger Koerper in Steingrau mit Knochenschilden auf dem
Ruecken, zwei Paar langen Schulterstacheln, kleinem Schaufelschnauzen-Kopf, kurzen Spreizbeinen. Bauplan Sprawler.
Form-Merkmale: Rückenpanzer aus 4 Schildreihen (2 gekielte Mittelreihen, 2 schräge Seitenreihen) vom Nacken bis
zum Schwanz, kleine Seitenstacheln entlang der Flanken, zwei Paar sehr lange, nach hinten-oben geschwungene
Schulterstacheln, Schaufelschnauze."""
import math
from lib import *
from lib.core import mmul, mvec, vadd, R


def carapace(d, n=9, size=0.5, u_from=0.03, u_to=0.97):
    """Aetosaurier-Panzer: je Position 2 Mittelschilde mit Kielhöcker + 2 schräge Seitenschilde,
    an Rumpf und Schwanzansatz kleine Seitenstacheln."""
    for i in range(n):
        u = u_from + (u_to - u_from) * i / (n - 1)
        q = along(d, ("neck", "body", "tail"), u)
        j = q["joint"]
        sz = size * (0.45 + 0.55 * min(1.0, q["w"] / 1.0))
        for sd, s in SIDES:
            # Mittelschild
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.2, q["h"] / 2 + 0.02)))
            rr = mmul(pitch(q["a"]), roll(-s * 8))
            d.add(f"cpm{i}{sd}", "box", (sz * 0.95, q["w"] * 0.4, 0.08), pos, rr, "gd" if i % 2 == 0 else "gdd", j)
            d.add(f"cpk{i}{sd}", "pyramid", (sz * 0.55, sz * 0.3, sz * 0.32),
                  vadd(pos, mvec(rr, (0, 0, 0.04 + sz * 0.15))), rr, "gl", j, lod=LOD_DETAIL)
            # Seitenschild (schräg)
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.46, q["h"] * 0.32)))
            rr = mmul(pitch(q["a"]), roll(-s * 58))
            d.add(f"cpl{i}{sd}", "box", (sz * 0.95, q["w"] * 0.3, 0.07), pos, rr, "gdd" if i % 2 == 0 else "gd", j,
                  LOD_CORE if i % 2 == 0 else LOD_DETAIL)
            if 0.35 < u < 0.85:
                sp = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.55, q["h"] * 0.15)))
                d.spike(f"cps{i}{sd}", sz * 0.3, 0.32 * (0.6 + 0.4 * min(1.0, q["w"])), sp,
                        R(q["a"], (-0.45, s * 1.0, -0.05)), "b", j, lod=LOD_DETAIL)

PAL = palette(
    (0.58, 0.52, 0.46),
    light=(0.74, 0.68, 0.60),
    dark=(0.38, 0.30, 0.26),
    darker=(0.22, 0.16, 0.13),
    belly=(0.92, 0.86, 0.72),
    mouth=(0.86, 0.46, 0.46),
    eye=(0.92, 0.66, 0.16),
)

RECIPE = dict(
    id="Desmatosuchus", plan="Sprawler",
    base_scale=1.0,              # Grösse: nur hier ändern (1.0 = Rex-Normgrösse)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.9, body_len=2.7, neck_len=0.5, hip_x=-1.2,
                        back_z=1.45, body_rise=0.0, body_curve=1.0, body_arch=0.1, body_w=1.3, body_h=1.0,
                        tail_base=0.8, tail_end=0.15, tail_lift=-0.15, tail_bend=1.1, neck_angle=8, neck_w=0.85,
                        neck_end=0.62),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.86, scales_on=(),
    ),
    head=C(beak_head, scale=0.58, snout=0.85, width=1.05, height=0.85, jaw_open=10, duck=True, teeth="blunt",
           beak_role="bd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.6, thick=1.05, hip_a=-10, knee=-65, ankle=70, foot="hoof", toes=3),
          front=dict(scale=0.55, thick=1.0, hip_a=-10, knee=45, ankle=-30, foot="hoof", toes=3)),
    ],
    features=[
        # zwei Paar sehr lange Schulterstacheln, nach hinten-aussen-oben geschwungen
        C(shoulder_spikes, n=2, u=0.93, spacing=0.6, length=1.7, base=0.28, out=78, back=38, up=22, role="w",
          body_role="b", segs=3),
    ],
    extras=[carapace],
)


def build():
    return assemble(RECIPE)
