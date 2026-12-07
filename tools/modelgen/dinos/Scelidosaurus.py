"""Scelidosaurus – früher, schlanker Schild-Dino: hohe Hüfte (lange Hinterbeine), Rücken fällt zu den kurzen
Vorderbeinen und dem kleinen, schmalen Kopf ab, langer gerader Schwanz. Statt Platten, Keule oder grosser Stacheln:
parallele Doppelreihen kleiner gekielter Kegel links und rechts (keine Mittelreihe) von Hals bis Schwanzspitze,
dazu ein Paar dreizackiger Schilde direkt hinter dem Kopf. Bauplan Armored."""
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


def keel_rows(d, n=12, rows=(28.0, 58.0, 88.0), size=0.38):
    """Parallele Reihen gekielter Kegel links/rechts der Wirbelsäule (keine Mittelreihe!), Hals bis Schwanz."""
    for i in range(n):
        u = 0.02 + 0.9 * i / (n - 1)
        q = along(d, ("neck", "body", "tail"), u)
        sz = size * (0.5 + 0.5 * min(1.0, q["w"] / 0.9))
        j = q["joint"]
        for ri, th in enumerate(rows):
            if ri == 2 and q["w"] < 0.4:
                continue                       # Flankenreihe nur an Rumpf, Hals und Schwanzansatz
            for sd, s in SIDES:
                tr = math.radians(th)
                local = (0, s * (q["w"] / 2) * math.sin(tr), (q["h"] / 2) * math.cos(tr))
                pos = vadd(q["pos"], R(q["a"], local))
                rr = mmul(pitch(q["a"]), roll(-s * th))
                k = (1.0, 0.85, 0.6)[ri]
                d.add(f"keel{i}{ri}{sd}", "pyramid", (sz * 1.5 * k, sz * 0.62 * k, sz * 1.25 * k),
                      vadd(pos, mvec(rr, (0, 0, sz * 0.55 * k))), rr, "gd" if (i + ri) % 2 == 0 else "gdd", j,
                      LOD_CORE if ri == 0 else LOD_DETAIL)


def tricorn(d):
    """Dreizackige Nackenschilde: je Seite eine Basisplatte mit drei Kegeln (hinter dem Kopf)."""
    q = along(d, ("neck", "body"), 0.97)
    j = q["joint"]
    for sd, s in SIDES:
        pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.28, q["h"] / 2)))
        rr = mmul(pitch(q["a"]), roll(-s * 25))
        d.add(f"tric{sd}", "box", (0.34, 0.26, 0.07), pos, rr, "gdd", j)
        for k, (dx, dy, h) in enumerate(((0.1, -0.06, 0.3), (-0.1, -0.08, 0.26), (0.0, 0.08, 0.36))):
            d.add(f"tricp{sd}{k}", "pyramid", (0.11, 0.11, h), vadd(pos, mvec(rr, (dx, s * dy, h / 2 + 0.02))),
                  rr, "bd", j)


RECIPE = dict(
    id="Scelidosaurus",
    plan="Armored",
    base_scale=0.95,             # Grösse: nur hier ändern (schlanker, mittelgrosser Dino)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.0, body_len=2.5, neck_len=0.75, hip_x=-0.8,
                        back_z=2.45, body_rise=-0.55, body_curve=1.0, body_arch=0.12, body_w=1.1, body_h=1.05,
                        tail_base=0.66, tail_end=0.12, tail_lift=0.15, tail_bend=1.0, neck_angle=-4, neck_bend=0,
                        neck_w=0.62, neck_end=0.48),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86, scales_on=(), top_stripe=False,
    ),
    head=C(beak_head, scale=0.5, snout=1.1, width=0.85, tilt=-14, jaw_open=8, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=1.05, thick=0.95, thigh=1.05, shin=1.0, meta=0.6, knee=-35, ankle=40, foot="hoof", toes=3),
          front=dict(scale=0.66, thick=0.85, shin=0.85, meta=0.45, knee=24, ankle=-16, foot="hoof", toes=3)),
    ],
    features=[],
    extras=[keel_rows, tricorn, trim_low],
)


def build():
    return assemble(RECIPE)
