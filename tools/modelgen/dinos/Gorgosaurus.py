"""Gorgosaurus – der Sprinter und Rudeljäger unter den Tyrannosauriden. Form-Merkmale gegen Rex/Albertosaurus/
Tarbosaurus/Daspletosaurus:
- Silhouette: sehr lange Stelzenbeine (langer dünner Unterschenkel und Mittelfuss), kurzer, kompakter Rumpf,
  aufrecht getragener S-Hals, hoch erhobener schlanker Schwanz – "steht auf Zehenspitzen".
- Kopf: niedriger, mittellanger Schädel mit grossen dreieckigen Augenhörnchen (je 2 Zacken) und einer
  rot-orangen Kamm-Leiste (Sägezahn-Reihe) auf dem Nasenrücken.
- Winzige Ärmchen.
Limettengrün mit schwarzen Zebrastreifen. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.60, 0.72, 0.28),            # g  Limettengrün
    light=(0.78, 0.86, 0.46),
    dark=(0.14, 0.18, 0.08),       # gd schwarzgrüne Zebrastreifen
    darker=(0.08, 0.10, 0.04),
    belly=(0.98, 0.94, 0.76),
    mouth=(0.84, 0.40, 0.44),
    eye=(0.96, 0.36, 0.08),        # am rot-orange (Auge + Kamm-Leiste)
)


def lacrimal_horns(d):
    """Grosse dreieckige Tränenbein-Hörner (2 Zacken je Seite) + Wangenzacke."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"lbase{side}", (0.34, 0.16, 0.12), (0.72, 0.3 * s, 0.68), "gdd", stretch=False)
        hk.pyramid(f"lhorn{side}", (0.24, 0.14, 0.4), (0.78, 0.3 * s, 0.92), "gdd", stretch=False, rot_=pitch(-12))
        hk.pyramid(f"lhorn2{side}", (0.16, 0.12, 0.22), (0.58, 0.3 * s, 0.82), "gd", stretch=False, rot_=pitch(-30))
        d.spike(f"gjug{side}", 0.12 * hk.scale, 0.22 * hk.scale, hk.p((0.15, 0.46 * s, 0.05), stretch=False),
                hk.dir((-0.2, s * 0.6, -0.8)), "gdd", hk.joint, lod=LOD_DETAIL)


def nose_crest(d):
    """Rot-orange Kamm-Leiste: Sägezahn-Reihe auf dem Nasenrücken (Auge bis Nase)."""
    hk = d.head
    hk.box("gcrestb", (1.0, 0.14, 0.08), (1.28, 0, 0.48), "am")
    for k in range(4):
        h = (0.16, 0.22, 0.2, 0.14)[k]
        hk.pyramid(f"gcrest{k}", (0.16, 0.1, h), (0.95 + 0.24 * k, 0, 0.52 + h / 2), "am", rot_=pitch(-18))


def zebra(d):
    """Schwarze Zebrastreifen über Hals und Beine (Rumpf/Schwanz haben sie aus spine())."""
    for k, u in enumerate((0.25, 0.7)):
        q = along(d, "neck", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"zneck{k}", (0.1, q["w"] + 0.03, q["h"] * 0.6), (0, 0, q["h"] * 0.2), "gd", q["joint"], frame=fr)
    for side, s in SIDES:
        H, K = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"]
        for k, t in enumerate((0.35, 0.65)):
            p = vlerp(H, K, t)
            d.beam(f"zleg{side}{k}", vadd(p, (-0.22, s * 0.235, 0.08)), vadd(p, (0.16, s * 0.235, -0.08)), 0.04, 0.08,
                   "gd", f"LegUpper{side}", lod=LOD_DETAIL)


RECIPE = dict(
    id="Gorgosaurus",
    plan="BigTheropod",
    base_scale=0.95,           # Grösse: nur hier ändern (schlanker Läufer, etwas kleiner als der Rex)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.4, body_len=1.85, neck_len=1.0, hip_x=-0.9,
                        back_z=2.75, body_rise=0.38, body_w=0.86, body_h=1.1, tail_base=0.58, tail_end=0.11,
                        tail_lift=1.25, tail_bend=1.6, neck_angle=66, neck_bend=-36, neck_w=0.62, neck_end=0.54),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85, stripe_pos=(-0.3, 0.0, 0.3),
    ),
    head=C(theropod_head, scale=0.86, snout=1.08, width=0.8, height=0.84, jaw_open=22, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=True),
    limbs=[
        C(arms, style="short", length=0.5, thick=0.75, claws=2, claw_len=0.8),
        C(biped_legs, stride=(30, -18), foot="claw", toes=3, dew=True, thick=0.8, scale=1.12, thigh=1.05,
          shin=1.35, meta=1.45, foot_len=1.1),
    ],
    features=[],
    extras=[lacrimal_horns, nose_crest, zebra],
)


def build():
    return assemble(RECIPE)
