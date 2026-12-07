"""Mosasaurus – riesige Meeresechse: schmaler, spitzer Echsenkopf (Schnauzenspitze ragt vor, Brauenwulst,
Kehlsack), langer schlanker Schlangenkörper, kleine Paddel, sehr langer Schwanz mit grosser Haischwanz-Flosse
(unterer Lappen grösser) und niedrigem Zackenkamm. Silhouette: lang und flach wie ein Aal mit Haiflosse.
Bauplan MarineReptile."""
from lib import *

PAL = palette(
    (0.17, 0.40, 0.38),            # g  dunkles Petrol-Grün (Rücken)
    light=(0.30, 0.55, 0.50),
    dark=(0.09, 0.24, 0.26),
    darker=(0.05, 0.13, 0.16),
    belly=(0.90, 0.88, 0.76),      # b  heller Bauch (Gegenschattierung)
    mouth=(0.86, 0.40, 0.42),
    eye=(0.95, 0.80, 0.20),
)


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken von Schwanz und Rumpf."""
    for kind in ("tail", "body"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 3:
                continue
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                      "b", sg.joint, frame=sg.frame)


def lizard_head(d):
    """Echsenkopf: Schnauzenspitze ragt über den Unterkiefer vor (Rostrum), flacher Keil-Schädel mit
    Brauenwulst, Schläfenschuppen, heller Kehlsack unter dem Kiefer."""
    hk = d.head
    hk.box("rostrum", (0.32, 0.34, 0.22), (2.2, 0, 0.17), "g")
    hk.box("gular", (1.0, 0.42, 0.12), (0.55, 0, -0.27), "b", jaw=True)
    for side, s in SIDES:
        hk.box(f"brridge{side}", (0.55, 0.12, 0.1), (0.5, s * 0.32, 0.62), "gdd", stretch=False)
        hk.box(f"temple{side}", (0.3, 0.05, 0.16), (0.02, s * 0.37, 0.32), "gl", stretch=False, lod=LOD_DETAIL)


RECIPE = dict(
    id="Mosasaurus",
    plan="MarineReptile",
    base_scale=1.0,                # Grösse: nur hier ändern (1.0 = Rex-Normgrösse)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.3, body_len=3.3, neck_len=0.45, hip_x=-1.2,
                        back_z=1.2, body_rise=0.0, body_curve=1.0, body_arch=0.05, body_w=1.15, body_h=1.15,
                        tail_base=0.95, tail_end=0.28, tail_lift=0.35, tail_bend=1.4, tail_flat=1.35, neck_angle=3,
                        neck_w=0.95, neck_end=0.85),
        tail_joints=4, belly_from=2, hip_u=0.1, shoulder_u=0.85,
    ),
    head=C(marine_head, scale=1.45, snout=1.1, width=0.85, height=0.95, tilt=2, jaw_open=22, eye_size=0.8),
    limbs=[C(flippers, front=dict(length=0.95, width=0.45, sweep=55, droop=25),
             back=dict(length=0.75, width=0.4, sweep=60, droop=22))],
    features=[
        C(tail_fin, style="shark", height=2.1, length=1.6, thickness=0.12),
        C(back_plates, n=7, kinds=("tail", "body"), u_from=0.2, u_to=0.92, height=0.7, alternate=False,
          shape="spike", peak=0.5, min_h=0.5),
    ],
    extras=[flank_band, lizard_head],
)


def build():
    return assemble(RECIPE)
