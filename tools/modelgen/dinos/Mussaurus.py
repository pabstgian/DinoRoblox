"""Mussaurus – "Mäuseechse": kleiner, STÄMMIGER Vierbeiner zum Knuddeln: runder, hoher Kugelrumpf, sehr kurzer
dicker Hals, übergrosser runder Kopf mit Stirnbuckel, kurzer Schnauze und riesigen Augen, kurzer dicker
Stummelschwanz, kurze dicke Beine. Babyhaut mit Tupfen.
Unterschied zu den Verwandten: alle anderen Sauropoden/Prosauropoden haben lange Hälse und Schwänze und kleine
Köpfe – Mussaurus ist kompakt wie ein Ferkel mit Kopf-zu-Körper-Verhältnis eines Jungtiers. Bauplan Sauropod."""
from lib import *


def leg_shape(hind, front=None):
    """extras-Fabrik: formt die Bein-Quader aus lib.leg() nach (Faktoren auf die Teilgrösse, X/Y/Z)."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def baby_face(d):
    """Hoher, runder Stirnbuckel + Hinterkopf-Wulst (Kindchenschema) und kleine Wangenpolster."""
    hk = d.head
    hk.box("dome", (0.5, 0.5, 0.2), (0.22, 0, 0.6), "g", stretch=False)
    hk.box("domecap", (0.36, 0.38, 0.08), (0.22, 0, 0.73), "gl", stretch=False)
    hk.box("occip", (0.18, 0.46, 0.34), (-0.1, 0, 0.36), "g", stretch=False)
    for side, s in SIDES:
        hk.box(f"cpad{side}", (0.24, 0.06, 0.16), (0.55, 0.27 * s, 0.1), "gl", stretch=False)


PAL = palette(
    (0.90, 0.62, 0.30),          # g  Orange
    dark=(0.66, 0.38, 0.16),
    darker=(0.42, 0.22, 0.10),
    belly=(0.99, 0.94, 0.78),
    mouth=(0.90, 0.48, 0.50),
    eye=(0.20, 0.55, 0.30),
)

RECIPE = dict(
    id="Mussaurus",
    plan="Sauropod",
    base_scale=0.55,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=1.7, body_len=1.75, neck_len=1.0, hip_x=-0.85,
                        back_z=1.75, body_rise=0.1, body_curve=1.0, body_arch=0.08, body_w=1.5, body_h=1.45,
                        tail_base=0.78, tail_end=0.26, tail_lift=-0.3, tail_bend=1.3, neck_angle=50, neck_bend=-6,
                        neck_w=0.82, neck_end=0.7),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.82,
        stripes_on=("tail", "body", "neck"), scales_on=("tail",), overlap=0.3,
    ),
    head=C(sauropod_head, scale=1.18, arch=0.0, snout=0.55, width=1.15, height=1.25, tilt=-4, eye_size=1.7,
           jaw_open=8),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=0.74, thick=1.35, thigh=0.95, shin=0.9, meta=0.6, knee=-20, ankle=20, foot="hoof", toes=3),
          front=dict(scale=0.66, thick=1.3, thigh=0.9, shin=0.9, meta=0.55, knee=14, ankle=-14, foot="hoof", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=10, size=0.2, role="gd", seed=3, top=True, lod=LOD_CORE),
    ],
    extras=[baby_face, leg_shape(hind=dict(thighU=(0.72, 0.8, 1.0), thighD=(0.85, 0.85, 1.0)),
                                 front=dict(thighU=(0.72, 0.8, 1.0), thighD=(0.85, 0.85, 1.0)))],
)


def build():
    return assemble(RECIPE)
