"""Tapejara – Kreide-Flugsaurier aus Brasilien: riesiger, hoher Segelkamm, kurzer gebogener Schnabel mit
Haken, kurzer Stummelschwanz, breite Flügel. Bauplan Pterosaur (Allesfresser, daher keine Zähne).

Smaragdgrün mit korallrotem Kamm und gelbem Schnabel.
"""
from lib import *

PAL = palette(
    (0.22, 0.60, 0.50),            # g  Smaragd-Türkis
    light=(0.50, 0.82, 0.68),      # gl Flughaut hell, Muskelflächen
    dark=(0.90, 0.32, 0.28),       # gd Korallrot: Kamm, Streifen
    darker=(0.46, 0.13, 0.16),     # gdd Kammkante, Adern
    belly=(0.96, 0.94, 0.80),
    belly_dark=(0.98, 0.80, 0.22), # bd Schnabel: Gelb
    mouth=(0.84, 0.40, 0.44),
    eye=(0.98, 0.52, 0.10),
)


def beak_hook(d):
    """Gebogene Schnabelspitze: Haken nach unten am Oberschnabel, Spitze am Unterschnabel nach oben,
    dazu kleiner Hinterhauptsstachel."""
    hk = d.head
    xt = 2.05
    hk.box("hookup", (0.2, 0.1, 0.16), (xt, 0, 0.0), "bd")
    hk.box("hookup2", (0.1, 0.07, 0.14), (xt + 0.08, 0, -0.09), "w")
    hk.box("hookdn", (0.16, 0.09, 0.12), (xt - 0.05, 0, -0.1), "bd", jaw=True)
    hk.box("hookdn2", (0.08, 0.07, 0.1), (xt + 0.04, 0, -0.02), "w", jaw=True)
    for k, (L, cx) in enumerate(((0.34, -0.2), (0.3, -0.42), (0.26, -0.62))):
        hk.box(f"occ{k}", (L, 0.05, 0.08), (cx, 0, 0.4 + 0.02 * k), "gdd", stretch=False)


RECIPE = dict(
    id="Tapejara",
    plan="Pterosaur",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=2, n_neck=2, tail_len=0.5, body_len=1.05, neck_len=0.85,
                        hip_x=-0.45, back_z=1.9, body_rise=0.12, body_curve=1.0, body_w=0.62, body_h=0.58,
                        tail_base=0.3, tail_end=0.1, tail_lift=-0.05, tail_bend=1.0,
                        neck_angle=50, neck_bend=-34, neck_w=0.42, neck_end=0.36),
        tail_joints=1, belly_from=2, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pterosaur_head, scale=0.95, beak_len=0.55, width=1.1, height=1.1, tilt=-6, jaw_open=8,
           crest="sail", crest_len=1.0, crest_h=2.0, crest_role="gd"),
    limbs=[
        C(wings, style="membrane", span=3.4, chord=1.35, sweep=6, dihedral=15, wrist=0.42, panels=(4, 5),
          roles=dict(membrane="gl", membrane2="g", vein="gdd", bone="gd")),
        C(biped_legs, stride=(-30, -42), scale=0.55, thick=1.0, knee=-30, ankle=50, foot="webbed", toes=4,
          claws=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.1, u_to=0.7, n=2, length=0.2, width=0.1, sides=False, top=True),
    ],
    extras=[beak_hook],
)


def build():
    return assemble(RECIPE)
