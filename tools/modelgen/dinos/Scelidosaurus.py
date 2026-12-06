"""Scelidosaurus – früher, primitiver Panzer-Dino: lang, niedrig, Reihen von Knochenschilden mit Kiel
vom Hals bis zum langen Schwanz, kleiner dreieckiger Kopf. Bauplan Armored."""
import math
from lib.core import mmul, mvec, vadd, R
import re
from lib import *

PAL = palette(
    (0.58, 0.40, 0.30),
    dark=(0.90, 0.80, 0.55),
    darker=(0.22, 0.14, 0.12),
    belly=(0.93, 0.89, 0.72),
    eye=(0.95, 0.55, 0.15),
    teeth=(0.92, 0.90, 0.80),
)


def trim_low(d):
    """Kleinteile nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL


def keel_rows(d, n=11, rows=(0.0, 38.0, 70.0), size=0.4, flank=True):
    """Reihen gekielter Knochenschilde (Pyramiden) von Hals bis Schwanz + kleine Flankenstacheln."""
    for i in range(n):
        u = i / (n - 1)
        q = along(d, ("neck", "body", "tail"), u)
        sz = size * (0.55 + 0.45 * min(1.0, q["w"] / 0.9))
        j = q["joint"]
        for ri, th in enumerate(rows):
            for sd, s in ((("", 0),) if th == 0 else SIDES):
                tr = math.radians(th)
                local = (0, (s or 1) * (q["w"] / 2) * math.sin(tr), (q["h"] / 2) * math.cos(tr))
                pos = vadd(q["pos"], R(q["a"], local))
                rr = mmul(pitch(q["a"]), roll(-(s or 1) * th))
                big = 1.25 if th == 0 else 1.0
                d.add(f"keel{i}{ri}{sd}", "pyramid", (sz * 1.3, sz * 0.85, sz * 0.85 * big),
                      vadd(pos, mvec(rr, (0, 0, sz * 0.4 * big))), rr, "gdd" if ri != 1 else "gd", j)
        if flank:
            for sd, s in SIDES:
                pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.02)))
                d.spike(f"flank{i}{sd}", sz * 0.45, 0.3 * (0.5 + 0.5 * min(1.0, q["w"])), pos,
                        R(q["a"], (-0.3, s * 1.0, -0.1)), "bd", j, lod=LOD_DETAIL)


RECIPE = dict(
    id="Scelidosaurus",
    plan="Armored",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=3.8, body_len=2.7, neck_len=0.65, hip_x=-0.9,
                        back_z=2.15, body_rise=-0.1, body_curve=1.0, body_arch=0.15, body_w=1.35, body_h=1.15,
                        tail_base=0.72, tail_end=0.14, tail_lift=-0.05, tail_bend=1.0, neck_angle=8, neck_bend=0,
                        neck_w=0.7, neck_end=0.55),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85, scales_on=(), top_stripe=False,
    ),
    head=C(beak_head, scale=0.55, snout=1.0, width=0.95, tilt=-8, jaw_open=7, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.9, thick=1.1, shin=0.85, meta=0.5, knee=-20, ankle=22, foot="pillar", toes=3),
          front=dict(scale=0.78, thick=1.0, shin=0.85, meta=0.45, knee=20, ankle=-12, foot="pillar", toes=3)),
    ],
    features=[],
    extras=[keel_rows, trim_low],
)


def build():
    return assemble(RECIPE)
