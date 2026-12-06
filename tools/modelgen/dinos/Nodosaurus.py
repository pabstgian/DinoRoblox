"""Nodosaurus – Panzer-Dino OHNE Keule: breite Plattenbänder von Hals bis Hüfte, Stacheln an den
Seiten und an der Schulter, längere schmale Schnauze, normal auslaufender Schwanz. Bauplan Armored."""
import re
from lib import *
from lib.core import mvec, vadd, R

PAL = palette(
    (0.30, 0.40, 0.42),
    dark=(0.86, 0.82, 0.68),
    darker=(0.11, 0.15, 0.17),
    belly=(0.80, 0.86, 0.78),
    eye=(1.0, 0.55, 0.12),
    teeth=(0.93, 0.93, 0.86),
)


def trim_low(d):
    """Kleinteile nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL
        elif re.fullmatch(r"shspike\w*c", p.name):
            p.lod = LOD_DETAIL


def bands(d, n=9, size=0.46, rows=(0.0, 0.25, 0.42)):
    """Querbänder aus Platten (Mitte + 2 Seitenplatten), Knubbel in der Mitte, Seitenstacheln."""
    for i in range(n):
        u = 0.08 + 0.87 * i / (n - 1)
        q = along(d, ("neck", "body", "tail"), u)
        sz = size * (0.55 + 0.45 * min(1.0, q["w"] / 1.1))
        j = q["joint"]
        rr = pitch(q["a"])
        for ri, f in enumerate(rows):
            for sd, s in ((("", 0),) if f == 0 else SIDES):
                pos = vadd(q["pos"], R(q["a"], (0, s * f * q["w"], q["h"] / 2 + 0.035)))
                d.add(f"bnd{i}{ri}{sd}", "box", (sz * 1.05, sz * (1.0 if ri == 0 else 0.75), 0.08), pos, rr,
                      "gd" if ri != 1 else "gdd", j, LOD_DETAIL if ri == 2 else LOD_CORE)
                if ri == 0:
                    d.add(f"bnk{i}", "pyramid", (sz * 0.55, sz * 0.55, sz * 0.7),
                          vadd(pos, mvec(rr, (0, 0, 0.04 + sz * 0.35))), rr, "w", j)
        if i % 2 == 1 or i == 0:
            for sd, s in SIDES:
                pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.3)))
                d.spike(f"bsp{i}{sd}", sz * 0.5, 0.45 * (0.6 + 0.4 * min(1.0, q["w"])), pos,
                        R(q["a"], (-0.2, s * 1.0, 0.1)), "w", j)


RECIPE = dict(
    id="Nodosaurus",
    plan="Armored",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.0, body_len=2.7, neck_len=0.55, hip_x=-1.1,
                        back_z=1.85, body_rise=-0.1, body_curve=1.0, body_arch=0.15, body_w=1.6, body_h=1.1,
                        tail_base=0.65, tail_end=0.1, tail_lift=-0.1, tail_bend=1.0, neck_angle=-5, neck_w=0.9,
                        neck_end=0.7),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85, stripes_on=("tail",), scales_on=(),
        top_stripe=False, muscles_on=("body",),
    ),
    head=C(beak_head, scale=0.75, width=1.0, height=0.95, snout=1.35, tilt=-8, jaw_open=7),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.82, thick=1.2, shin=0.85, meta=0.55, knee=-25, ankle=30, foot="hoof", toes=3),
          front=dict(scale=0.72, thick=1.15, shin=0.9, meta=0.5, knee=22, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(shoulder_spikes, n=2, u=0.8, length=1.0, base=0.17, out=80, back=25, up=10, spacing=0.5, body_role="gd",
          role="w", segs=2),
        C(horns, where="skull", length=0.35, base=0.14, segs=1, up=-10, out=70, curve=0, role="gdd", tip_role="w"),
    ],
    extras=[bands, trim_low],
)


def build():
    return assemble(RECIPE)
