"""Albertosaurus – Archetyp "tyrant" (Referenz TyrannosaurusRex). Der leichte Langstrecken-Läufer unter den
Tyrannosauriden. Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf tyrant_skull, lang und schmal (snout 1.2, width 0.84, height 0.9), nur flache Tränenbein-Wülste.
- Körper spine_preset("tyrant"), aber schlank (body_h 1.15, body_w 1.08), waagrechte Läuferhaltung: Hals schräg
  nach vorne, langer dünner, gerade nach hinten gestreckter Schwanz, glatte Rückenlinie ohne First.
- Beine style="runner" (lange dünne Schiene, langer Mittelfuss), kleine Ärmchen style="short".
Form-Unterschiede zur Familie (schwarze Seitensilhouette):
- Rex: schwerer Fass-Rumpf auf Säulenbeinen, hoher S-Hals – Albertosaurus: schmaler waagrechter Körper hoch
  auf langen Läuferbeinen, Kopf vorne auf Rückenhöhe.
- Gorgosaurus: ebenfalls Läuferbeine, aber Rückenfirst, hoch erhobener Peitschenschwanz, aufrechter S-Hals
  und hohe Dreieckshörner – Albertosaurus bleibt flach und glatt.
- Tarbosaurus: kurze Säulenbeine, tief. Daspletosaurus: Buckel + Hörner. Yutyrannus: Federkleid.
Flieder mit dunklen Beinstreifen.
"""
from lib import *

PAL = palette(
    (0.68, 0.54, 0.76),            # g  Flieder
    light=(0.84, 0.74, 0.90),
    dark=(0.38, 0.26, 0.48),
    darker=(0.19, 0.12, 0.26),
    belly=(0.94, 0.90, 0.82),
    mouth=(0.82, 0.38, 0.46),
    eye=(0.98, 0.78, 0.15),
)


def long_skull(d):
    """Flache Tränenbein-Wülste + dunkle Längsleiste von Auge zu Nase."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"acrest{side}", (0.36, 0.14, 0.1), (0.66, 0.36 * s, 0.88), "gdd", stretch=False)
        hk.box(f"aridge{side}", (0.9, 0.05, 0.06), (1.2, 0.31 * s, 0.5), "gdd", rot_=pitch(-18), lod=LOD_DETAIL)


def leg_stripes(d):
    """Dunkle Längsstreifen am schlanken Oberschenkel (betont die langen Beine)."""
    for side, s in SIDES:
        H, K = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"]
        a = vadd(vlerp(H, K, 0.15), (0.0, s * 0.22, 0.0))
        b = vadd(vlerp(H, K, 0.8), (0.0, s * 0.2, 0.0))
        d.beam(f"lstr{side}", a, b, 0.04, 0.1, "gd", f"LegUpper{side}")


RECIPE = dict(
    id="Albertosaurus",
    plan="BigTheropod",
    base_scale=0.95,           # schlanker Läufer, etwas kleiner als der Rex
    palette=PAL,
    spine=spine_preset("tyrant", tail_len=4.9, hip_x=-0.8, back_z=2.35, body_rise=0.12, body_len=2.2,
                       body_w=1.08, body_h=1.15, tail_base=0.76, tail_end=0.1, tail_lift=0.2, tail_bend=1.0,
                       neck_len=0.95, neck_angle=34, neck_bend=-14, neck_w=0.8, neck_end=0.66, belly_drop=0.24),
    head=C(tyrant_skull, scale=0.9, snout=1.2, width=0.84, height=0.9, tilt=-4, jaw_open=18, look=22,
           bosses=False),
    limbs=[
        C(arms, style="short", length=0.7, thick=0.85, claws=2),
        C(biped_legs, style="runner", stride=(22, -12), foot="claw", toes=3, dew=True, scale=1.1, thick=1.05,
          foot_len=1.05),
    ],
    features=[],
    extras=[long_skull, leg_stripes],
)


def build():
    return assemble(RECIPE)
