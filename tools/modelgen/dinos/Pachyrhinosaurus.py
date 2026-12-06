"""Pachyrhinosaurus – gedrungener Ceratopsier: statt Nasenhorn ein dicker, rauer Knochenbuckel auf der Nase
(und über den Augen), breiter Kragen mit zwei Haken oben. Bauplan Ceratopsian.
"""
from lib import *

PAL = palette(
    (0.42, 0.52, 0.60),            # Hauptfarbe: kühles Schiefer-Blaugrau
    light=(0.58, 0.68, 0.74),
    dark=(0.24, 0.31, 0.40),       # Streifen, Buckel
    darker=(0.13, 0.17, 0.24),     # Schuppen, Schnabel
    belly=(0.88, 0.86, 0.78),
    eye=(0.98, 0.55, 0.12),
)


def nose_boss(d):
    """Dicker Nasenbuckel aus gestapelten Blöcken + Brauenbuckel + raue Knubbel (alles am Kopf)."""
    hk = d.head
    hk.box("boss0", (0.78, 0.74, 0.22), (1.2, 0, 0.68), "bd")
    hk.box("boss1", (0.6, 0.62, 0.22), (1.15, 0, 0.88), "gd")
    hk.box("boss2", (0.4, 0.46, 0.16), (1.1, 0, 1.05), "bd")
    hk.box("bosscap", (0.3, 0.34, 0.06), (1.08, 0, 1.16), "b", lod=LOD_DETAIL)
    for side, s in SIDES:
        hk.box(f"bbrow{side}", (0.4, 0.3, 0.26), (0.62, 0.34 * s, 0.9), "bd", stretch=False)
        hk.box(f"bbrowc{side}", (0.26, 0.2, 0.1), (0.62, 0.34 * s, 1.08), "gd", stretch=False, lod=LOD_DETAIL)
    for k, (x, y, z) in enumerate(((1.45, 0.2, 0.74), (1.45, -0.2, 0.74), (0.95, 0.24, 0.8), (0.95, -0.24, 0.8),
                                   (1.2, 0.0, 1.18))):
        hk.pyramid(f"knob{k}", (0.1, 0.1, 0.12), (x, y, z), "gdd", lod=LOD_DETAIL, stretch=False)


def frill_hooks(d):
    """Zwei nach vorn gebogene Haken oben am Kragen (typisch Pachyrhinosaurus)."""
    top = d.head.anchors["frill_top"]
    for side, s in SIDES:
        curved_horn(d, f"fhook{side}", vadd(top, (0.0, s * 0.6, -0.12)), (-0.25, s * 0.15, 1.0), 0.95, 0.12, 3, 32,
                    (0, 1, 0), "b", "w", "gdd", d.head.joint)


RECIPE = dict(
    id="Pachyrhinosaurus",
    plan="Ceratopsian",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.6, body_len=3.1, neck_len=0.4,
                        hip_x=-1.3, back_z=2.2, body_rise=-0.25, body_curve=1.0, body_arch=0.15,
                        body_w=1.8, body_h=1.5, tail_base=1.0, tail_end=0.16, tail_lift=-0.8, tail_bend=1.1,
                        neck_angle=-12, neck_w=1.1, neck_end=1.05),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88,
    ),
    head=C(ceratopsian_head, scale=1.15, tilt=-10, jaw_open=8, cheek_horns=False),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=1.0, thick=1.3, thigh=1.0, shin=0.8, meta=0.55, knee=-28, ankle=36, foot="hoof", toes=3),
          front=dict(scale=0.86, thick=1.2, thigh=0.95, shin=0.8, meta=0.5, knee=26, ankle=-20, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(frill, width=2.15, height=1.15, tilt=62, curve=8, rows=4, rim=7),
    ],
    extras=[nose_boss, frill_hooks],
)


def build():
    return assemble(RECIPE)
