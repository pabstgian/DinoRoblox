"""Staurikosaurus – kleiner, aufrecht-wachsamer Urdino: auffaellig grosser Kastenkopf auf kurzem Hals, kurzer
steiler Rumpf, sehr lange duenne Beine, langer duenner Haengeschwanz, Kreuz des Suedens als erhabene helle Sterne auf
dem Ruecken. Bauplan Raptor."""
from lib import *


def southern_cross(d):
    """Kreuz des Suedens als erhabene Sterne auf dem Ruecken: je Stern ein flacher Vierzack (2 gekreuzte Leisten)
    und eine helle Spitze nach oben – in der Seitenansicht als helle Zacken sichtbar."""
    stars = ((0.82, 0.0, 0.34), (0.3, 0.0, 0.3), (0.56, 0.42, 0.26), (0.56, -0.42, 0.26), (0.56, 0.0, 0.18))
    for i, (u, y, sz) in enumerate(stars):
        q = along(d, ("body",), u)
        base = vadd(q["pos"], R(q["a"], (0.0, y * q["w"], q["h"] / 2 + 0.04)))
        for k, ang in enumerate((45, -45)):
            d.box(f"star{i}{k}", (sz, 0.06, 0.04), base, "b", q["joint"], rot=rot(pitch(q["a"]), yaw(ang)),
                  lod=LOD_DETAIL if i == 4 else LOD_CORE)
        d.spike(f"starp{i}", sz * 0.42, sz * 1.6, base, R(q["a"], (0, 0, 1)), "b", q["joint"])


PAL = palette(
    (0.92, 0.56, 0.20),
    light=(0.98, 0.74, 0.40),
    dark=(0.62, 0.30, 0.10),
    darker=(0.36, 0.16, 0.06),
    belly=(0.98, 0.92, 0.76),
    mouth=(0.88, 0.40, 0.42),
    eye=(0.30, 0.78, 0.55),
)

RECIPE = dict(
    id="Staurikosaurus", plan="Raptor",
    base_scale=0.8,                 # Grösse: hier zentral ändern (eine Zahl); kleiner Urdino
    palette=PAL,
    # aufrecht-wachsame Haltung: kurzer, steil ansteigender Rumpf, kurzer Hals, dünner Schwanz hängt leicht ab
    spine=dict(
        path=spine_path(n_tail=6, n_body=2, n_neck=2, tail_len=3.7, body_len=1.4, neck_len=0.8, hip_x=-0.5,
                        back_z=2.4, body_rise=0.6, body_curve=1.0, body_w=0.6, body_h=0.68, tail_base=0.42,
                        tail_end=0.06, tail_lift=-0.25, tail_bend=0.8, neck_angle=62, neck_bend=-34, neck_w=0.42,
                        neck_end=0.4),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.85, scale_size=0.6,
    ),
    # auffällig grosser, kastiger Kopf (Unterkiefer fast so lang wie der Oberschenkel)
    head=C(theropod_head, scale=0.66, snout=1.2, height=0.86, width=0.8, tilt=-10, jaw_open=9,
           brow_horns=False, bumps=0, tooth_len=0.8, eye_size=1.3),
    limbs=[
        C(arms, style="short", length=1.35, thick=0.6, claws=3, upper_a=-50, lower_a=-25),
        # sehr lange, dünne Laufbeine
        C(biped_legs, stride=(26, -14), scale=1.0, thick=0.52, thigh=1.05, shin=1.3, meta=1.5, foot="claw",
          toes=3, dew=False),
    ],
    features=[],
    extras=[southern_cross],
)


def build():
    return assemble(RECIPE)
