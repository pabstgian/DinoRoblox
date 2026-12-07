"""Megalosaurus – der erste benannte Dinosaurier, hier als nächtlicher Lauerjäger. Form-Merkmale: geduckte
Pirschhaltung (gewölbter Rücken, Hals und Kopf tief nach vorne, Schwanz leicht hängend), mittelgrosser
flacher Kopf mit übergrossen Nachtaugen und dunklen Augenringen, Mähne aus langen, nach hinten gelegten
Stachelborsten von Nacken bis Schulter, lange kräftige Arme mit 3 Krallen. Dunkles Nachtgrau mit hellen
Querbändern. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.36, 0.38, 0.42),            # g  Nachtgrau
    light=(0.62, 0.64, 0.66),      # gl helle Querbänder
    dark=(0.20, 0.21, 0.25),
    darker=(0.10, 0.10, 0.13),     # gdd Borsten, Augenringe
    belly=(0.84, 0.82, 0.74),
    mouth=(0.78, 0.36, 0.40),
    eye=(0.80, 0.96, 0.30),        # leuchtend gelbgrüne Nachtaugen
)


def quill_mane(d):
    """Lange, nach hinten gelegte Stachelborsten von Nacken bis Schulter (abwechselnd links/rechts versetzt)."""
    pts = [("neck", 0.95, 0.42), ("neck", 0.7, 0.55), ("neck", 0.45, 0.66), ("neck", 0.2, 0.72), ("body", 0.95, 0.7),
           ("body", 0.82, 0.6), ("body", 0.68, 0.48), ("body", 0.55, 0.36)]
    for i, (kind, u, L) in enumerate(pts):
        q = along(d, kind, u)
        for side, s in SIDES:
            at = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.16, q["h"] / 2 - 0.03)))
            d.spike(f"quill{i}{side}", 0.11, L * 1.15, at, R(q["a"], (-1.0, s * 0.22, 0.62)), "gl" if i % 2 else "gdd",
                    q["joint"])


def night_eyes(d):
    """Dunkle Augenringe + Brauenwulst über den grossen Augen."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"ering{side}", (0.64, 0.03, 0.5), (0.52, 0.42 * s, 0.4), "gdd", stretch=False)
        hk.box(f"ebrow{side}", (0.5, 0.18, 0.1), (0.52, 0.34 * s, 0.68), "gd", stretch=False)


def light_bands(d):
    """Helle Querbänder auf Rumpf und Schwanz (Nachtmuster)."""
    for k, (kind, u) in enumerate((("body", 0.35), ("tail", 0.85), ("tail", 0.6), ("tail", 0.38), ("tail", 0.18))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"lband{k}", (0.12, q["w"] + 0.035, q["h"] * 0.6), (0, 0, q["h"] * 0.18), "gl", q["joint"], frame=fr)


RECIPE = dict(
    id="Megalosaurus", plan="Raptor",
    base_scale=0.95,           # Grösse: nur hier ändern (mittelgross, etwas kleiner als der Rex)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.9, body_len=2.2, neck_len=0.95, hip_x=-0.9,
                        back_z=2.05, body_rise=-0.05, body_arch=0.28, body_w=1.0, body_h=1.06, tail_base=0.68,
                        tail_end=0.12, tail_lift=-0.25, tail_bend=1.2, neck_angle=8, neck_bend=-12, neck_w=0.74,
                        neck_end=0.62),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.86, scales_on=("tail",), stripes_on=("tail",),
    ),
    head=C(theropod_head, scale=0.9, snout=1.18, height=0.86, width=0.9, tilt=-8, jaw_open=20, brow_horns=None,
           bumps=3, eye_size=1.55, tooth_len=1.1),
    limbs=[
        C(arms, style="long", length=1.05, thick=1.15, claws=3, claw_len=1.4, upper_a=-55, lower_a=10, hand_a=-40),
        C(biped_legs, stride=(24, -14), scale=1.0, thick=0.98, shin=1.08, foot="claw", toes=3, dew=True),
    ],
    features=[],
    extras=[quill_mane, night_eyes, light_bands],
)


def build():
    return assemble(RECIPE)
