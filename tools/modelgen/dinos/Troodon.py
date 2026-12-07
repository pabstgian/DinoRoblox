"""Troodon – schlanker, dicht gefiederter Nachtjaeger: kleiner Kopf mit gewoelbtem Hirnschaedel, riesigen Augen und
schmaler spitzer Schnauze, langer S-Hals mit Federkrause, Federfluegel an den Armen, grosser Schwanzfaecher, lange
duenne Beine mit Sichelkralle. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.40, 0.46, 0.60),
    light=(0.62, 0.70, 0.82),
    dark=(0.22, 0.26, 0.38),
    darker=(0.12, 0.14, 0.22),
    belly=(0.92, 0.93, 0.95),
    mouth=(0.80, 0.42, 0.50),
    eye=(1.0, 0.92, 0.20),
)

def big_brain(d):
    """Gewölbter, grosser Hirnschädel hinter den riesigen Augen + heller Gesichtsschleier (Nachtjäger-Gesicht)."""
    hk = d.head
    hk.box("dome", (0.72, 0.82, 0.36), (0.24, 0, 0.7), "g", stretch=False)
    hk.box("dometop", (0.5, 0.56, 0.06), (0.22, 0, 0.9), "gd", stretch=False)
    for sd, s in SIDES:
        # heller Gesichtsschleier um das Auge (wie bei Eulen) – lässt die riesigen Augen hervortreten
        hk.box(f"disc{sd}", (1.1, 0.02, 0.85), (0.48, 0.43 * s, 0.42), "b", stretch=False)


RECIPE = dict(
    id="Troodon", plan="Raptor",
    base_scale=0.85,                # Grösse: hier zentral ändern (eine Zahl)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.0, body_len=1.45, neck_len=1.35, hip_x=-0.55,
                        back_z=2.2, body_rise=0.38, body_curve=1.0, body_w=0.62, body_h=0.7, tail_base=0.4,
                        tail_end=0.08, tail_lift=0.35, tail_bend=0.8, neck_angle=84, neck_bend=-32, neck_w=0.36,
                        neck_end=0.3),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, stripes_on=("tail",), scales_on=(),
    ),
    # kleiner Kopf mit riesigen Augen und schmaler, spitzer Schnauze voller kleiner Zähne
    head=C(theropod_head, scale=0.56, snout=1.4, height=0.82, width=0.8, jaw_open=12, brow_horns=None, bumps=0,
           eye_size=2.35, tooth_len=0.55, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.1, thick=0.7, claws=3, claw_len=1.0, upper_a=-35, lower_a=-55, hand_a=-30),
        # lange dünne Beine mit erhobener Sichelkralle
        C(biped_legs, stride=(18, -10), scale=0.9, thick=0.58, meta=1.75, shin=1.25, foot="claw", toes=3,
          sickle=True, dew=False),
    ],
    features=[
        # dichtes Federkleid: Flügelfedern, grosser Schwanzfächer, Flanken, Halskrause, Schopf
        C(feathers, region="arms", n=4, length=0.6, width=0.18, role="gl", role2="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.55, n=4, length=0.75, width=0.17, spread=32, lift=6),
        C(feathers, region="body", u_from=0.15, u_to=0.95, n=3, length=0.5, width=0.16, spread=14, lift=-22,
          role="gl", role2="gd"),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=3, length=0.3, width=0.12, sides=True, top=True,
          spread=60, lift=-20),
        C(feather_crest, n=3, length=0.45, width=0.1, lift=35),
    ],
    extras=[big_brain],
)


def build():
    return assemble(RECIPE)
