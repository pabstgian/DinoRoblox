"""Styracosaurus – Ceratopsier mit langem, steil aufragendem Nasenhorn und Kragen mit 6 langen Stacheln.

Bauplan Ceratopsian: schlanker als der Triceratops, terracotta-orange mit dunklen Streifen, cremefarbene Hörner.
Unterscheidung (Form): kurzes Schild, aus dessen Rand eine Krone aus 6 sehr langen, geraden Stacheln strahlt
(+ 2 kurze seitlich), ein sehr langes, gerades Nasenhorn und nur winzige Brauenknubbel (keine Stirnhörner).
"""
import math
from lib import *
from lib.core import Frame, mmul, pitch
from lib.features import curved_horn, _norm


def crown_spikes(d, width=1.6, height=0.95, tilt=60.0, curve=9.0, rows=4, n=6, length=1.75, short=2):
    """Strahlenkrone: lange gerade Stacheln radial aus dem oberen Schildrand (gleiche Geometrie wie frill())."""
    hk = d.head
    sc = hk.scale
    W, H = width * sc, height * sc
    dz = H / rows
    chain, p = [], hk.p(hk.local["skull_back"], stretch=False)
    for r in range(rows):
        fr = Frame(p, mmul(hk.frame.r, pitch(90 - (tilt - curve * r))))
        chain.append(fr)
        p = fr.p((0, 0, dz))

    def F(z):
        r = min(rows - 1, max(0, int(z / dz)))
        return Frame(chain[r].p((0, 0, z - r * dz)), chain[r].r)

    zc, ry, rz = 0.4 * H, W / 2, 0.6 * H
    for i in range(n):
        phi = math.radians(-64 + 128 * i / (n - 1))
        y, z = ry * math.sin(phi) * 0.95, min(H, zc + rz * math.cos(phi) * 0.95)
        fz = F(z)
        dl = _norm((-0.2, math.sin(phi), math.cos(phi)))
        L = length * sc * (1 - 0.22 * abs(math.sin(phi)))
        curved_horn(d, f"crown{i}", fz.p((0, y, 0)), fz.dir(dl), L, 0.14 * sc, 2, 3, None, "b", "w", "gdd",
                    hk.joint)
    for i in range(short):
        s = 1 if i % 2 == 0 else -1
        phi = math.radians(s * 100)
        y, z = ry * math.sin(phi) * 0.95, max(0.05, zc + rz * math.cos(phi) * 0.95)
        fz = F(z)
        d.spike(f"crowns{i}", 0.1 * sc, 0.45 * sc, fz.p((0, y, 0)), fz.dir(_norm((0, s, -0.1))), "b", hk.joint)

PAL = palette(
    (0.80, 0.42, 0.22),            # Hauptfarbe: Terrakotta-Orange
    light=(0.93, 0.60, 0.34),      # Muskelflächen, Kragen-Innenfeld
    dark=(0.52, 0.22, 0.14),       # Streifen
    darker=(0.31, 0.13, 0.10),     # Schuppen, Hornbasis, Schnabel
    belly=(0.97, 0.88, 0.68),
    eye=(0.45, 0.85, 0.35),
)

RECIPE = dict(
    id="Styracosaurus",
    plan="Ceratopsian",
    base_scale=1.0,              # Grösse: nur hier ändern (1.0 = Triceratops-Normgrösse)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.8, body_len=3.0, neck_len=0.45,
                        hip_x=-1.25, back_z=2.2, body_rise=-0.25, body_curve=1.0, body_arch=0.1,
                        body_w=1.4, body_h=1.35, tail_base=0.85, tail_end=0.15, tail_lift=-0.7, tail_bend=1.15,
                        neck_angle=-12, neck_w=0.95, neck_end=0.95),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88,
    ),
    head=C(ceratopsian_head, scale=1.1, tilt=-6, jaw_open=10),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.0, thick=1.1, thigh=1.0, shin=0.85, meta=0.6, knee=-30, ankle=38, foot="hoof", toes=3),
          front=dict(scale=0.86, thick=1.0, thigh=0.95, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof",
                     toes=3)),
    ],
    features=[
        # sehr langes, gerades Nasenhorn (steil nach oben)
        C(horns, where="nose", length=2.0, base=0.2, segs=3, up=70, out=0, curve=-2),
        # nur winzige Brauenknubbel statt Stirnhörner
        C(horns, where="brow", length=0.16, base=0.12, segs=1, up=40, out=25, curve=0, role="gdd", tip_role="gd",
          collar=False),
        C(frill, width=1.6, height=0.95, tilt=60, curve=9, rows=4, rim=5, rim_len=0.14, long_spikes=0),
    ],
    extras=[crown_spikes],
)


def build():
    return assemble(RECIPE)
