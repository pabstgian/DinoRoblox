"""Kronosaurus – der wuchtigste Pliosaurier: gewaltiger, sehr breiter und flacher Schädel (von oben ein breites
Dreieck mit ausladenden Kieferwinkeln), riesige Zähne, praktisch kein Hals, breiter flacher Panzer-Rumpf mit
Knochenkamm, sehr grosse Vorderflossen und kleinere Hinterflossen, kurzer Stummelschwanz ohne Flosse.
Silhouette: Breitmaul + flacher Schildkröten-Rumpf. Bauplan MarineReptile."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def broad_skull(d):
    """Breiter Dreiecks-Schädel: ausladende Kieferwinkel hinten, Knochenwülste über den Augen, helle Narben,
    Zackenkamm auf der Schnauze."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"jowl{side}", (0.75, 0.22, 0.42), (0.15, s * 0.45, 0.2), "g", stretch=False)
        hk.box(f"jowl2{side}", (0.45, 0.12, 0.32), (0.75, s * 0.36, 0.17), "g", stretch=False)
        hk.box(f"jowlj{side}", (0.8, 0.2, 0.2), (0.2, s * 0.42, -0.1), "g", jaw=True, stretch=False)
        hk.box(f"boss{side}", (0.4, 0.09, 0.1), (0.4, s * 0.3, 0.6), "gdd", stretch=False)
        for k, (x, z) in enumerate(((-0.05, 0.25), (0.33, 0.16))):
            hk.box(f"scar{side}{k}", (0.3, 0.03, 0.035), (x, s * 0.565, z), "b", stretch=False, rot_=pitch(-25 + 30 * k))
    for k in range(4):
        hk.pyramid(f"ridge{k}", (0.12, 0.12, 0.2), (0.85 + 0.3 * k, 0, 0.36), "gdd", stretch=False)


PAL = palette(
    (0.36, 0.34, 0.46),            # g  Schiefer-Violettgrau
    light=(0.54, 0.52, 0.66),
    dark=(0.20, 0.18, 0.28),
    darker=(0.10, 0.09, 0.16),
    belly=(0.90, 0.88, 0.84),      # b  knochenweisser Bauch
    mouth=(0.78, 0.28, 0.34),
    eye=(0.95, 0.25, 0.20),
)

RECIPE = dict(
    id="Kronosaurus",
    plan="MarineReptile",
    base_scale=1.0,                # Grösse: nur hier ändern (1.0 = Rex-Normgrösse)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=1, tail_len=1.3, body_len=2.7, neck_len=0.3, hip_x=-1.0,
                        back_z=1.15, body_rise=0.0, body_curve=1.0, body_arch=0.12, body_w=2.4, body_h=1.25,
                        tail_base=1.1, tail_end=0.3, tail_lift=0.0, tail_bend=1.0, tail_flat=0.8, neck_angle=0,
                        neck_w=2.0, neck_end=1.9),
        tail_joints=3, belly_from=1, hip_u=0.1, shoulder_u=0.85, stripes_on=("tail", "body"),
    ),
    head=C(marine_head, scale=2.1, snout=0.85, width=1.6, height=0.9, jaw_open=18, eye_size=0.7, tooth_len=1.3),
    limbs=[C(flippers, front=dict(length=2.3, width=1.0, sweep=35, droop=12),
             back=dict(length=1.4, width=0.75, sweep=60, droop=12))],
    features=[
        C(back_plates, n=7, kinds=("tail", "body"), u_from=0.15, u_to=0.95, height=0.45, alternate=False,
          shape="spike", peak=0.7),
        C(spots, kinds=("body",), n=8, size=0.24, role="b", seed=11, top=True, lod=LOD_DETAIL),
    ],
    extras=[flank_band, broad_skull],
)


def build():
    return assemble(RECIPE)
