"""Megalosaurus – der erste benannte Dinosaurier, hier als wuchtiger, altmodischer Nacht-Lauerjaeger. Bauplan Raptor.
Form-Merkmale gegenueber den Verwandten:
- kompakt und gedrungen: kurzer Rumpf mit stark gewoelbter Buckel-Rueckenlinie, kurze dicke Beine, kurzer dicker
  haengender Schwanz (kuerzester der Gruppe)
- stark gebogener S-Hals, der den grossen, hohen, kurzschnauzigen Kopf tief vor die Brust bringt
- uebergrosse Nachtaugen mit dunklen Augenringen und Brauenwulst
- Maehne aus nach hinten gelegten Stachelborsten von Nacken bis Schulter (Yangchuanosaurus: geschlossener Buckel)
- lange kraeftige Arme mit 3 Krallen. Dunkles Nachtgrau mit hellen Querbaendern."""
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
    pts = [("neck", 0.9, 0.4), ("neck", 0.62, 0.52), ("neck", 0.34, 0.62), ("neck", 0.08, 0.66), ("body", 0.92, 0.6),
           ("body", 0.78, 0.48)]
    for i, (kind, u, L) in enumerate(pts):
        q = along(d, kind, u)
        for side, s in SIDES:
            at = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.16, q["h"] / 2 - 0.03)))
            d.spike(f"quill{i}{side}", 0.12, L * 1.1, at, R(q["a"], (-1.0, s * 0.22, 0.62)), "gl" if i % 2 else "gdd",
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
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.1, body_len=1.95, neck_len=1.0, hip_x=-0.8,
                        back_z=1.8, body_rise=-0.05, body_arch=0.5, body_w=1.14, body_h=1.22, tail_base=0.82,
                        tail_end=0.2, tail_lift=-0.45, tail_bend=1.4, neck_angle=34, neck_bend=-46, neck_w=0.8,
                        neck_end=0.7),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.86, scales_on=("tail",), stripes_on=("tail",),
    ),
    head=C(theropod_head, scale=1.08, snout=1.0, height=1.05, width=0.95, tilt=-14, jaw_open=20, brow_horns=None,
           bumps=3, eye_size=1.55, tooth_len=1.15),
    limbs=[
        C(arms, style="long", length=1.0, thick=1.3, claws=3, claw_len=1.4, upper_a=-55, lower_a=10, hand_a=-40),
        C(biped_legs, stride=(20, -12), scale=0.86, thick=1.3, shin=0.95, meta=0.85, foot="claw", toes=3, dew=True,
          foot_len=1.1),
    ],
    features=[],
    extras=[quill_mane, night_eyes, light_bands],
)


def build():
    return assemble(RECIPE)
