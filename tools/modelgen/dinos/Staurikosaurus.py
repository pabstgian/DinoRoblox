"""Staurikosaurus – kleiner, früher Trias-Jäger. Form-Merkmale gegen Herrerasaurus, Coelophysis, Liliensternus und
die Tyrannosauriden:
- Kopf: KEIN Rex-Kastenkopf, sondern schmaler, langer, niedriger Schädel mit nach unten gebogener Schnauzenspitze
  (Hakennase, überragt den Unterkiefer), grosse Augen.
- Silhouette: langer, schräg aufgestellter Hals (länger als bei Herrerasaurus, kürzer/steiler als Coelophysis),
  kurzer Rumpf, sehr lange dünne Beine, extrem langer, peitschendünner Schwanz, waagrecht getragen.
- Lange Arme mit Greifhand (3 Krallen) nach vorne gestreckt.
- Kreuz des Südens als erhabene helle Sterne mit Zacken auf dem Rücken.
Orange. Bauplan Raptor."""
from lib import *


def stauri_head(d, **kw):
    """Schmaler Langkopf mit nach unten gebogener Schnauzenspitze (statt der stumpfen Rex-Spitze)."""
    hk = theropod_head(d, **kw)
    d.remove(lambda p: p.name == "tip")
    hk.box("hooktip", (0.34, 0.56, 0.36), (1.84, 0, 0.12), "g", rot_=pitch(-30))
    hk.box("premax", (0.22, 0.44, 0.36), (2.0, 0, -0.1), "g", rot_=pitch(-60))
    hk.box("premaxtip", (0.12, 0.3, 0.14), (2.0, 0, -0.3), "gd", rot_=pitch(-60))
    return hk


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
    # langer schräger Hals, kurzer Rumpf, extrem langer dünner Schwanz waagrecht
    spine=dict(
        path=spine_path(n_tail=6, n_body=2, n_neck=2, tail_len=5.0, body_len=1.45, neck_len=1.35, hip_x=-0.5,
                        back_z=2.4, body_rise=0.3, body_curve=1.2, body_w=0.6, body_h=0.66, tail_base=0.4,
                        tail_end=0.04, tail_lift=0.1, tail_bend=1.0, neck_angle=50, neck_bend=-26, neck_w=0.4,
                        neck_end=0.3),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.85, scale_size=0.6,
    ),
    # schmaler, langer, niedriger Kopf mit Hakennase
    head=C(stauri_head, scale=0.6, snout=1.5, height=0.62, width=0.56, tilt=-8, jaw_open=12,
           brow_horns=None, bumps=0, nose_ridge=False, tooth_len=0.8, eye_size=1.3),
    limbs=[
        # lange Greifarme nach vorne
        C(arms, style="long", length=1.1, thick=0.55, claws=3, claw_len=1.1, upper_a=-40, lower_a=5,
          hand_a=-30),
        # sehr lange, dünne Laufbeine
        C(biped_legs, stride=(26, -14), scale=1.0, thick=0.52, thigh=1.05, shin=1.3, meta=1.5, foot="claw",
          toes=3, dew=False),
    ],
    features=[],
    extras=[southern_cross],
)


def build():
    return assemble(RECIPE)
