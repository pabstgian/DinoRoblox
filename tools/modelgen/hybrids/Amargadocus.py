"""Amargadocus – Amargasaurus + Diplodocus: Langhals mit Dornen-Segel von Kopf bis Schwanz.

Konzept: niedriger, langer Sauropode. Hals waagrecht nach vorne (Kopf auf Rückenhöhe), endlos langer
Peitschenschwanz. Eine Doppelreihe hoher, nach hinten geneigter Dornen mit roter Hautfahne läuft als
durchgehendes Segel über Hals, Rücken und Schwanzansatz, am höchsten über den Schultern.
Eltern-Merkmale:
  Amargasaurus – V-förmig gespreizte Doppelreihe langer Dornen mit Hautfahnen, kurze Säulenbeine.
  Diplodocus   – langer flacher Kopf, waagrechter dünner Hals, extrem langer Peitschenschwanz mit
                 Hautstachel-Kamm an der Schwanzspitze.
Hybrid-Eigenheit: das Dornen-Segel ist nicht nur am Hals, sondern ein durchgehender Kamm über das ganze Tier
(wie ein Segel-Rücken), dazu eine Peitschen-Quaste aus Stacheln. Rückschaden = Stärke.
Bauplan Sauropod."""
import math
from lib import *


def leg_shape(hind, front=None):
    """Bein-Quader nachformen (aus den Sauropoden kopiert): schlanke Säulen-Oberschenkel."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def spine_sail(d, n=11, u_from=0.42, u_to=0.97, peak=0.5, hmax=3.6, hmin=0.7):
    """Doppelreihe Dornen (V-gespreizt, nach hinten geneigt) über Schwanzansatz, Rücken und Hals,
    zwischen den Dornen einer Seite eine Hautfahne (Segel)."""
    prev = {}
    for i in range(n):
        t = i / (n - 1)
        u = u_from + (u_to - u_from) * t
        q = along(d, ("tail", "body", "neck"), u)
        f = max(0.0, 1 - ((t - peak) / max(peak, 1 - peak)) ** 2)
        L = hmin + (hmax - hmin) * f
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.18, q["h"] / 2 - 0.03)))
            dirv = R(q["a"], (-0.32, s * 0.26, 1.0))
            n_ = vlen(dirv)
            tip = vadd(base, vmul(dirv, L / n_))
            d.spike(f"asp{i}{sd}", 0.13 if L > 1.0 else 0.1, L, base, dirv, "w" if L > 1.0 else "b", q["joint"])
            mid = vadd(base, vmul(dirv, L * 0.45 / n_))
            if sd in prev:
                pm, pj = prev[sd]
                d.beam(f"aweb{i}{sd}", pm, mid, 0.03, L * 0.55, "gd", q["joint"], up=dirv)
            prev[sd] = (mid, q["joint"])
        d.box(f"asb{i}", (0.24, q["w"] * 0.5, 0.1), vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2))), "gdd",
              q["joint"], rot=pitch(q["a"]), lod=LOD_DETAIL)


def whip_tail(n=6, seg=0.3, w0=0.07):
    """Peitschenspitze (Diplodocus) mit Stachel-Quaste am Ende."""
    def whip(d):
        tip = d.anchors["tail_tip"]
        j = d.spine.last_tail_joint
        f = Frame(tip, pitch(d.spine.of("tail")[0].a))
        for i in range(n):
            w = max(0.035, w0 * (1 - 0.12 * i))
            d.box(f"whip{i}", (seg + 0.04, w, w), (-seg * 0.5 - seg * i, 0, 0), "gdd" if i % 2 else "g", j, frame=f)
        end = f.p((-seg * n, 0, 0))
        for k, dv in enumerate(((-1, 0, 0.6), (-1, 0.6, -0.1), (-1, -0.6, -0.1), (-0.6, 0, -0.8))):
            d.spike(f"tassel{k}", 0.06, 0.32, end, f.dir(dv), "w", j)
    return whip


def tail_spikes_small(d, n=6):
    """Kamm kleiner Hautstacheln auf der hinteren Schwanzhälfte (Diplodocus)."""
    for i in range(n):
        u = 0.05 + 0.4 * i / (n - 1)
        q = along(d, ("tail",), u)
        H = 0.1 + 0.3 * q["h"]
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + H / 2 - 0.02)))
        d.add(f"dspike{i}", "pyramid", (H * 0.7, 0.07, H), top, pitch(q["a"] + 12), "gdd", q["joint"],
              lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)


PAL = palette(
    (0.86, 0.66, 0.24),          # g  Goldgelb
    light=(0.96, 0.84, 0.46),
    dark=(0.72, 0.14, 0.16),     # gd Rot: Hautfahnen (Segel), Streifen
    darker=(0.22, 0.12, 0.10),   # gdd Schwarzbraun
    belly=(0.98, 0.93, 0.78),
    mouth=(0.86, 0.45, 0.50),
    eye=(0.30, 0.75, 0.95),
)

RECIPE = dict(
    id="Amargadocus",
    plan="Sauropod",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=7, n_body=3, n_neck=4, tail_len=4.6, body_len=2.3, neck_len=3.2, hip_x=-1.0,
                        back_z=1.95, body_rise=0.05, body_curve=1.0, body_arch=0.08, body_w=1.25, body_h=1.2,
                        tail_base=0.75, tail_end=0.08, tail_lift=-0.25, tail_bend=2.0, neck_angle=18, neck_bend=-2,
                        neck_w=0.64, neck_end=0.32),
        tail_joints=4, neck_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body"), scales_on=(), muscles_on=("body",),
    ),
    head=C(sauropod_head, scale=0.66, arch=0.0, snout=1.55, height=0.75, tilt=-8),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.82, thick=1.05, thigh=0.9, shin=0.85, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.76, thick=1.0, thigh=0.95, shin=0.9, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    extras=[spine_sail, whip_tail(), tail_spikes_small,
            leg_shape(hind=dict(thighU=(0.64, 0.82, 1.25), thighD=(0.74, 0.88, 1.0)),
                      front=dict(thighU=(0.66, 0.85, 1.2), thighD=(0.76, 0.88, 1.0)))],
)


def autolod(d, keep=158):
    """extra (zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens keep Teile hat."""
    core = [p for p in d.parts if p.lod <= LOD_CORE]
    per = {}
    for p in core:
        per[p.joint] = per.get(p.joint, 0) + 1
    for p in sorted(core, key=lambda p: p.volume):
        if d.count(1) <= keep:
            break
        if per[p.joint] > 1:
            p.lod = LOD_DETAIL
            per[p.joint] -= 1


RECIPE["extras"].append(autolod)


def build():
    return assemble(RECIPE)
