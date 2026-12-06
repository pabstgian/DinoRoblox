"""Kosmoceratops – breiter Kragen, dessen Oberkante von nach vorn gebogenen Haken gesäumt ist (viele Hörner),
dazu zur Seite und nach unten gebogene Brauenhörner und ein kleiner Nasenhöcker. Bauplan Ceratopsian.
"""
import math
from lib import *

PAL = palette(
    (0.60, 0.38, 0.66),            # Hauptfarbe: Violett
    light=(0.78, 0.58, 0.82),
    dark=(0.36, 0.20, 0.44),       # Streifen
    darker=(0.20, 0.11, 0.28),     # Schuppen, Hornbasis, Schnabel
    belly=(0.96, 0.86, 0.80),
    eye=(0.35, 0.85, 0.95),
)

FRILL = dict(width=2.15, height=1.2, tilt=55, curve=8, rows=4)


def frill_hooks(d, n=8, length=0.6):
    """Haken entlang der Oberkante des Schilds, nach vorn über das Schild gebogen (gleiche Geometrie wie frill())."""
    hk = d.head
    sc = hk.scale
    W, H = FRILL["width"] * sc, FRILL["height"] * sc
    rows, tilt, curve = FRILL["rows"], FRILL["tilt"], FRILL["curve"]
    dz = H / rows
    chain, p = [], hk.p(hk.local["skull_back"], stretch=False)
    for r in range(rows):
        fr_r = Frame(p, rot(hk.frame.r, pitch(90 - (tilt - curve * r))))
        chain.append((p, fr_r))
        p = fr_r.p((0, 0, dz))

    def F(z):
        r = min(rows - 1, max(0, int(z / dz)))
        return Frame(chain[r][1].p((0, 0, z - r * dz)), chain[r][1].r)

    zc, ry, rz = 0.4 * H, W / 2, 0.6 * H
    for i in range(n):
        phi = math.radians(-82 + 164 * i / (n - 1))
        y, z = ry * math.sin(phi), min(H, zc + rz * math.cos(phi))
        fz = F(z)
        s = math.sin(phi)
        curved_horn(d, f"hook{i}", fz.p((0, y, 0)), fz.dir((0.15, s * 0.55, 1.0)),
                    length * sc * (0.75 + 0.25 * math.cos(phi)), 0.1 * sc, 2, 55, fz.dir((0, 1, 0)), "b", "w", "gdd",
                    hk.joint, collar=False)


RECIPE = dict(
    id="Kosmoceratops",
    plan="Ceratopsian",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.7, body_len=3.0, neck_len=0.45,
                        hip_x=-1.25, back_z=2.2, body_rise=-0.25, body_curve=1.0, body_arch=0.1,
                        body_w=1.5, body_h=1.4, tail_base=0.9, tail_end=0.15, tail_lift=-0.75, tail_bend=1.15,
                        neck_angle=-12, neck_w=1.0, neck_end=1.0),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88,
    ),
    head=C(ceratopsian_head, scale=1.15, tilt=-6, jaw_open=10),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.0, thick=1.15, thigh=1.0, shin=0.85, meta=0.6, knee=-30, ankle=38, foot="hoof", toes=3),
          front=dict(scale=0.86, thick=1.05, thigh=0.95, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(horns, where="brow", length=0.85, base=0.15, segs=3, up=28, out=62, curve=-14),
        C(horns, where="nose", length=0.26, base=0.15, segs=2, up=66, out=0, curve=-8, collar=False),
        C(frill, rim=5, **FRILL),
    ],
    extras=[frill_hooks],
)


def build():
    return assemble(RECIPE)
