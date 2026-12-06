"""Euoplocephalus – schlanker als Ankylosaurus, grosser gepanzerter Schädel mit Augenlid-Platten, viele
kleine Knubbel-Platten in dichten Reihen, lange Keule am langen Schwanz. Bauplan Armored."""
import math
import re
from lib import *
from lib.core import mmul, mvec, vadd, R

PAL = palette(
    (0.64, 0.58, 0.36),
    dark=(0.36, 0.44, 0.27),
    darker=(0.17, 0.20, 0.12),
    belly=(0.95, 0.91, 0.76),
    eye=(0.92, 0.32, 0.18),
    teeth=(0.95, 0.94, 0.86),
)


def trim_low(d):
    """Kleinteile nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL


def studs(d, n=9, size=0.3, rows=(0.0, 0.2, 0.36)):
    """Dichte Reihen kleiner Knubbel-Platten (Grundplatte + Pyramide) auf Rumpf und Schwanz."""
    for i in range(n):
        u = 0.1 + 0.85 * i / (n - 1)
        q = along(d, ("body", "tail"), u)
        sz = size * (0.55 + 0.45 * min(1.0, q["w"] / 1.0))
        j = q["joint"]
        rr = pitch(q["a"])
        for ri, f in enumerate(rows):
            for sd, s in ((("", 0),) if f == 0 else SIDES):
                pos = vadd(q["pos"], R(q["a"], (0, s * f * q["w"], q["h"] / 2 + 0.03)))
                d.add(f"stp{i}{ri}{sd}", "box", (sz * 1.1, sz, 0.07), pos, rr, "gd" if ri != 1 else "gdd", j,
                      LOD_DETAIL if ri == 2 else LOD_CORE)
                if ri == 0:
                    d.add(f"stk{i}{ri}{sd}", "pyramid", (sz * 0.55, sz * 0.55, sz * 0.5),
                          vadd(pos, mvec(rr, (0, 0, 0.035 + sz * 0.25))), rr, "bd", j,
                          LOD_CORE if ri == 0 else LOD_DETAIL)
        if i % 2 == 0:
            for sd, s in SIDES:
                pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.35)))
                d.spike(f"stsp{i}{sd}", sz * 0.5, 0.38 * (0.7 + 0.3 * min(1.0, q["w"])), pos,
                        R(q["a"], (-0.3, s * 1.0, 0.0)), "bd", j)


def skull_armor(d):
    """Augenlid-Panzer (Platten über und unter dem Auge) + Schädelplatten + Nasenwulst."""
    hk = d.head
    for sd, s in SIDES:
        ex, ey, ez = hk.local[f"eye_{sd}"]
        hk.box(f"lid{sd}", (0.34, 0.2, 0.09), (ex + 0.02, s * (abs(ey) + 0.04), ez + 0.11), "gdd", uniform=True)
        hk.box(f"lidlow{sd}", (0.26, 0.14, 0.07), (ex + 0.02, s * (abs(ey) + 0.05), ez - 0.1), "gdd", uniform=True,
               lod=LOD_DETAIL)
        hk.pyramid(f"lidk{sd}", (0.14, 0.14, 0.14), (ex + 0.02, s * (abs(ey) + 0.04), ez + 0.19), "bd")
    sb = hk.local["skull_back"]
    hk.box("skplate", (0.5, 0.7, 0.07), (sb[0] + 0.28, 0, sb[2] + 0.12), "gd", uniform=True)
    nz = hk.local["nose"]
    hk.box("noseplate", (0.4, 0.34, 0.08), (nz[0] - 0.35, 0, nz[2] + 0.2), "gdd", uniform=True)


RECIPE = dict(
    id="Euoplocephalus",
    plan="Armored",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.4, body_len=2.6, neck_len=0.4, hip_x=-1.1,
                        back_z=1.95, body_rise=-0.1, body_curve=1.0, body_arch=0.15, body_w=1.55, body_h=1.05,
                        tail_base=0.6, tail_end=0.2, tail_lift=-0.1, tail_bend=1.0, neck_angle=-8, neck_w=0.9,
                        neck_end=0.8),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85, stripes_on=("tail",), scales_on=(),
        top_stripe=False, muscles_on=("body",),
    ),
    head=C(beak_head, scale=0.85, width=1.25, height=1.0, snout=0.9, tilt=-10, jaw_open=6),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.85, thick=1.15, shin=0.85, meta=0.55, knee=-25, ankle=30, foot="hoof", toes=3),
          front=dict(scale=0.72, thick=1.1, shin=0.9, meta=0.5, knee=22, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(club_tail, size=0.7, role="gd", knob_role="bd"),
        C(horns, where="skull", length=0.45, base=0.16, segs=1, up=-5, out=75, curve=0, role="gdd", tip_role="bd"),
        C(horns, where="cheek", length=0.3, base=0.13, segs=1, up=-30, out=75, curve=0, role="gdd", tip_role="bd"),
    ],
    extras=[studs, skull_armor, trim_low],
)


def build():
    return assemble(RECIPE)
