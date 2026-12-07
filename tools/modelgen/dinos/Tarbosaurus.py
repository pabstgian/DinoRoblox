"""Tarbosaurus – der Wüsten-Tyrannosauride aus der Mongolei. Form-Merkmale gegen Rex, Daspletosaurus,
Albertosaurus und Gorgosaurus:
- Silhouette: flache, gestreckte Pirsch-Haltung (Hals tief nach vorne, langer gerade getragener Schwanz) mit
  gebogener Rückenlinie (Buckel über der Rumpfmitte), kurze, kräftige Beine – das niedrigste Tier der Gruppe.
- Kopf: lang und von oben sehr schmal, Reihe hoher Nasenhöcker, Wangenstacheln (Jugalhörner) nach
  aussen-hinten, kleine Tränenbein-Zacken.
- Die winzigsten Ärmchen aller Tyrannosauriden.
Sandfarben mit dunklen Sattelflecken. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.76, 0.64, 0.42),            # g  Wüstensand
    light=(0.90, 0.80, 0.60),
    dark=(0.42, 0.28, 0.16),       # gd dunkelbraune Sättel
    darker=(0.24, 0.15, 0.08),
    belly=(0.96, 0.92, 0.80),
    mouth=(0.80, 0.36, 0.38),
    eye=(0.92, 0.40, 0.10),
)


def tarbo_skull(d):
    """Nasenhöcker-Reihe, Wangenstacheln, Tränenbein-Zacken."""
    hk = d.head
    for k in range(5):
        h = (0.14, 0.2, 0.24, 0.19, 0.13)[k]
        hk.box(f"tnas{k}", (0.13, 0.16, h), (0.92 + 0.2 * k, 0, 0.44 + h / 2), "gdd" if k % 2 else "gd")
    for side, s in SIDES:
        d.spike(f"tjug{side}", 0.15 * hk.scale, 0.34 * hk.scale, hk.p((0.12, 0.46 * s, 0.02), stretch=False),
                hk.dir((-0.55, s * 0.7, -0.35)), "gdd", hk.joint)
        hk.pyramid(f"tlac{side}", (0.14, 0.12, 0.16), (0.74, 0.3 * s, 0.74), "gdd", stretch=False, rot_=pitch(-15))
        hk.box(f"tbrow{side}", (0.36, 0.15, 0.1), (0.5, 0.33 * s, 0.68), "gd", stretch=False)


def saddles(d):
    """Dunkle Sattelflecken quer über den Rücken (Rumpf und Schwanz)."""
    for k, (kind, u) in enumerate((("body", 0.3), ("body", 0.75), ("tail", 0.85), ("tail", 0.6), ("tail", 0.35))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"saddle{k}", (0.34, q["w"] * 0.9 + 0.04, 0.05), (0, 0, q["h"] / 2 + 0.06), "gd", q["joint"],
              frame=fr)


RECIPE = dict(
    id="Tarbosaurus",
    plan="BigTheropod",
    base_scale=0.95,           # Grösse: nur hier ändern (etwas kleiner als der Rex)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.7, body_len=2.4, neck_len=0.9, hip_x=-0.95,
                        back_z=1.85, body_rise=0.05, body_arch=0.42, body_w=1.16, body_h=1.24, tail_base=0.78,
                        tail_end=0.13,
                        tail_lift=0.12, tail_bend=1.0, neck_angle=12, neck_bend=-8, neck_w=0.82, neck_end=0.72),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=1.02, snout=1.24, width=0.64, height=0.86, tilt=-6, jaw_open=18, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="short", length=0.3, thick=0.75, claws=2, claw_len=0.7),
        C(biped_legs, stride=(26, -16), foot="claw", toes=3, dew=True, thick=1.15, scale=0.9, shin=0.92,
          meta=0.9),
    ],
    features=[],
    extras=[tarbo_skull, saddles],
)


def build():
    return assemble(RECIPE)
