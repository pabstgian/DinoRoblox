"""Ankylosaurus – breit und flach wie ein Panzer, Osteoderm-Raster mit Knubbeln, Seitenstacheln,
grosser Keulenschwanz, kleiner breiter Schnabelkopf mit Hörnchen an Schädel und Wangen. Bauplan Armored."""
import math
import re
from lib import *
from lib.core import mmul, mvec, vadd, R

PAL = palette(
    (0.45, 0.38, 0.33),
    dark=(0.66, 0.45, 0.28),
    darker=(0.19, 0.14, 0.12),
    belly=(0.86, 0.78, 0.62),
    eye=(1.0, 0.82, 0.12),
    teeth=(0.93, 0.91, 0.82),
)


def trim_low(d):
    """Kleinteile nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL


def osteoderm(d, n=8, size=0.5, rows=(0.0, 0.27, 0.43), spike_len=0.5):
    """Panzerraster: Mittelreihe gd mit Knubbeln, Seitenreihen gdd, Seitenstacheln bd (flach auf dem Rumpf)."""
    for i in range(n):
        u = 0.08 + 0.87 * i / (n - 1)
        q = along(d, ("body", "tail"), u)
        sz = size * (0.55 + 0.45 * min(1.0, q["w"] / 1.1))
        j = q["joint"]
        rr = pitch(q["a"])
        for ri, f in enumerate(rows):
            for sd, s in ((("", 0),) if f == 0 else SIDES):
                local = (0, s * f * q["w"], q["h"] / 2 + 0.035)
                pos = vadd(q["pos"], R(q["a"], local))
                d.add(f"osd{i}{ri}{sd}", "box", (sz * 1.1, sz * (1.0 if ri == 0 else 0.7), 0.08), pos, rr,
                      "gd" if (i + ri) % 2 == 0 else "gdd", j,
                      LOD_DETAIL if ri == 2 else LOD_CORE)
                if ri == 0:
                    d.add(f"osk{i}", "pyramid", (sz * 0.7, sz * 0.7, sz * 0.55),
                          vadd(pos, mvec(rr, (0, 0, 0.04 + sz * 0.27))), rr, "bd", j)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.38)))
            d.spike(f"osp{i}{sd}", sz * 0.55, spike_len * (0.7 + 0.3 * min(1.0, q["w"])), pos,
                    R(q["a"], (-0.3, s * 1.0, 0.05)), "bd", j)


RECIPE = dict(
    id="Ankylosaurus",
    plan="Armored",
    base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.7, body_len=2.9, neck_len=0.35, hip_x=-1.2,
                        back_z=1.65, body_rise=-0.15, body_curve=1.0, body_arch=0.18, body_w=2.0, body_h=1.1,
                        tail_base=0.75, tail_end=0.24, tail_lift=-0.15, tail_bend=1.0, neck_angle=-12, neck_w=0.95,
                        neck_end=0.85),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85, stripes_on=("tail",), scales_on=(), top_stripe=False,
        muscles_on=("body",),
    ),
    head=C(beak_head, scale=0.75, width=1.5, height=0.9, tilt=-8, jaw_open=6),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.72, thick=1.3, shin=0.8, meta=0.55, knee=-25, ankle=30, foot="hoof", toes=3),
          front=dict(scale=0.62, thick=1.25, shin=0.85, meta=0.5, knee=22, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(club_tail, size=0.85, role="gd", knob_role="bd"),
        C(horns, where="skull", length=0.4, base=0.16, segs=1, up=-10, out=65, curve=0, role="gdd", tip_role="bd"),
        C(horns, where="cheek", length=0.25, base=0.12, segs=1, up=-35, out=70, curve=0, role="gdd", tip_role="bd"),
    ],
    extras=[osteoderm, trim_low],
)


def build():
    return assemble(RECIPE)
