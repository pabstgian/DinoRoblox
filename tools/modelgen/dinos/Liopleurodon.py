"""Liopleurodon – Pliosaurier: riesiger, langer, spitz zulaufender Kopf (ca. ein Viertel der Körperlänge),
kurzer Hals, hoher Tropfen-Rumpf, vier grosse flügelartige Flossen (hintere am grössten), kurzer spitzer
Schwanz mit kleiner Flosse. Silhouette: Riesenkopf + Tropfen + 4 lange Flügel. Bauplan MarineReptile."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def pointed_head(d):
    """Lange spitze Schnauze (von oben Dreieck): Schädel hinten verbreitert, schmale Spitze ragt vor,
    dunkle Querstreifen auf dem Schädel."""
    hk = d.head
    hk.box("ptip", (0.34, 0.42, 0.24), (2.2, 0, 0.15), "g")
    hk.box("ptipj", (0.3, 0.44, 0.18), (2.12, 0, -0.1), "g", jaw=True)
    for side, s in SIDES:
        hk.box(f"cheekw{side}", (0.7, 0.14, 0.4), (0.2, s * 0.42, 0.22), "g", stretch=False)
        hk.box(f"cheekwj{side}", (0.7, 0.12, 0.18), (0.25, s * 0.38, -0.1), "g", jaw=True, stretch=False)
    for k in range(3):
        hk.box(f"hband{k}", (0.1, 0.5, 0.03), (0.6 + 0.45 * k, 0, 0.345), "gdd", stretch=False)


PAL = palette(
    (0.52, 0.30, 0.24),            # g  rostiges Braunrot
    light=(0.68, 0.45, 0.34),
    dark=(0.30, 0.16, 0.14),
    darker=(0.17, 0.08, 0.08),
    belly=(0.96, 0.86, 0.72),      # b  heller Pfirsich-Bauch
    mouth=(0.80, 0.30, 0.32),
    eye=(1.0, 0.72, 0.15),
)

RECIPE = dict(
    id="Liopleurodon",
    plan="MarineReptile",
    base_scale=1.0,                # Grösse: nur hier ändern (1.0 = Rex-Normgrösse)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=1, tail_len=1.7, body_len=3.0, neck_len=0.55, hip_x=-1.1,
                        back_z=1.6, body_rise=0.1, body_curve=1.0, body_arch=0.45, body_w=1.55, body_h=2.25,
                        tail_base=0.95, tail_end=0.18, tail_lift=0.1, tail_bend=1.2, tail_flat=1.0, neck_angle=0,
                        neck_w=1.25, neck_end=1.15),
        tail_joints=3, belly_from=1, hip_u=0.15, shoulder_u=0.85, stripes_on=("tail", "body"),
    ),
    head=C(marine_head, scale=1.75, snout=1.3, width=0.9, height=0.95, tilt=2, jaw_open=16, eye_size=0.75,
           tooth_len=1.1),
    limbs=[C(flippers, front=dict(length=2.1, width=0.7, sweep=40, droop=28),
             back=dict(length=2.5, width=0.75, sweep=50, droop=26))],
    features=[
        C(tail_fin, style="paddle", height=0.5, length=0.6),
        C(spots, kinds=("body", "tail"), n=9, size=0.2, role="gd", seed=4, top=True, lod=LOD_DETAIL),
    ],
    extras=[flank_band, pointed_head],
)


def build():
    return assemble(RECIPE)
