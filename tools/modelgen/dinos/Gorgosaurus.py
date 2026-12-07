"""Gorgosaurus – Archetyp "tyrant" (Referenz TyrannosaurusRex). Der Sprinter und Rudeljäger unter den
Tyrannosauriden. Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf tyrant_skull, mittellang und niedrig (snout 1.05, height 0.9), hohe dreieckige Tränenbein-Hörner (je
  2 Zacken), rot-orange Sägekamm-Leiste auf dem Nasenrücken.
- Körper spine_preset("tyrant") mit Rückenfirst (profile=("keel","round")), kurzer kompakter Rumpf, aufrecht
  getragener S-Hals, hoch erhobener schlanker Peitschenschwanz.
- Beine style="runner", die längsten der Familie (Stelzen), winzige Ärmchen style="short".
Form-Unterschiede zur Familie (schwarze Seitensilhouette):
- Rex: Säulenbeine, glatter Rücken – Gorgosaurus: Stelzenbeine, scharfer Rückenfirst, Hörner, Schwanz steil nach oben.
- Albertosaurus: ebenfalls Läuferbeine, aber flach/waagrecht ohne First und ohne hohe Hörner.
- Tarbosaurus: tief und lang. Daspletosaurus: Buckel, kurzer Kopf. Yutyrannus: Federkleid.
Limettengrün mit schwarzen Zebrastreifen.
"""
from lib import *

PAL = palette(
    (0.60, 0.72, 0.28),            # g  Limettengrün
    light=(0.78, 0.86, 0.46),
    dark=(0.14, 0.18, 0.08),       # gd schwarzgrüne Zebrastreifen, Rückenfirst
    darker=(0.08, 0.10, 0.04),
    belly=(0.98, 0.94, 0.76),
    mouth=(0.84, 0.40, 0.44),
    eye=(0.96, 0.36, 0.08),        # am rot-orange (Auge + Kamm-Leiste)
)


def lacrimal_horns(d):
    """Hohe dreieckige Tränenbein-Hörner (2 Zacken je Seite) + Wangenzacke."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"lbase{side}", (0.34, 0.16, 0.12), (0.72, 0.36 * s, 0.86), "gdd", stretch=False)
        hk.pyramid(f"lhorn{side}", (0.26, 0.16, 0.46), (0.76, 0.36 * s, 1.14), "gdd", stretch=False, rot_=pitch(-14))
        hk.pyramid(f"lhorn2{side}", (0.18, 0.12, 0.24), (0.54, 0.36 * s, 1.0), "gd", stretch=False, rot_=pitch(-34))
        d.spike(f"gjug{side}", 0.12 * hk.scale, 0.24 * hk.scale, hk.p((0.15, 0.6 * s, 0.0), stretch=False),
                hk.dir((-0.2, s * 0.6, -0.8)), "gdd", hk.joint, lod=LOD_DETAIL)


def nose_crest(d):
    """Rot-orange Sägekamm-Leiste auf dem Nasenrücken (Auge bis Nase)."""
    hk = d.head
    for k in range(4):
        x = 0.98 + 0.2 * k
        h = (0.15, 0.2, 0.17, 0.12)[k]
        hk.pyramid(f"gcrest{k}", (0.16, 0.1, h), (x, 0, 0.86 - 0.4 * (x - 0.6) + h / 2), "am", rot_=pitch(-22))


def zebra(d):
    """Schwarze Zebrastreifen über Hals und Oberschenkel (Rumpf/Schwanz haben sie aus spine())."""
    for k, u in enumerate((0.25, 0.7)):
        q = along(d, "neck", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"zneck{k}", (0.1, q["w"] + 0.03, q["h"] * 0.6), (0, 0, q["h"] * 0.2), "gd", q["joint"], frame=fr)
    for side, s in SIDES:
        H, K = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"]
        for k, t in enumerate((0.35, 0.65)):
            p = vlerp(H, K, t)
            d.beam(f"zleg{side}{k}", vadd(p, (-0.2, s * 0.22, 0.08)), vadd(p, (0.14, s * 0.22, -0.08)), 0.04, 0.08,
                   "gd", f"LegUpper{side}", lod=LOD_DETAIL)


RECIPE = dict(
    id="Gorgosaurus",
    plan="BigTheropod",
    base_scale=0.95,           # Grösse: nur hier ändern (schlanker Läufer, etwas kleiner als der Rex)
    palette=PAL,
    spine=spine_preset("tyrant", tail_len=4.4, hip_x=-0.8, back_z=2.65, body_len=2.0, body_rise=0.3, body_w=1.02,
                       body_h=1.2, tail_base=0.74, tail_end=0.1, tail_lift=1.25, tail_bend=1.7, neck_len=1.0,
                       neck_angle=66, neck_bend=-38, neck_w=0.78, neck_end=0.64, profile=("keel", "round"),
                       profile_on=("tail", "body", "neck"), keel_h=0.3, belly_drop=0.22, stripes_on=("tail", "body"),
                       scales_on=()),
    head=C(tyrant_skull, scale=0.9, snout=1.05, width=0.86, height=0.9, tilt=0, jaw_open=22, look=26,
           bosses=False),
    limbs=[
        C(arms, style="short", length=0.55, thick=0.8, claws=2, claw_len=0.8),
        C(biped_legs, style="runner", stride=(30, -18), foot="claw", toes=3, dew=True, scale=1.2, thick=1.0,
          shin=1.05, foot_len=1.1),
    ],
    features=[],
    extras=[lacrimal_horns, nose_crest, zebra],
)


def build():
    return assemble(RECIPE)
