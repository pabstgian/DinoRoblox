"""Baryonyx – "schwere Kralle", der kleine Fischjäger am Ufer. Archetyp "spino" (wie Spinosaurus).
Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf spino_skull: lange Krokodil-Röhrenschnauze mit kleiner Rosette, kleiner Stirnkamm, Kegelzähne.
- Körper spine_preset("spino") ohne Segel und ohne Paddelschwanz: Fassbauch, S-Hals (n_neck=2),
  schlanker runder Schwanz, glatte Rückenlinie.
- Arme style="thumbclaw" mit RIESIGER Daumenkralle (claw_len 1.75, Namensgeber), Beine style="runner".
Form-Unterschiede zu den Verwandten (Silhouette):
- Spinosaurus: riesiges Segel, Paddelschwanz, kurze Stummelbeine, sehr gross.
- Baryonyx: KEIN Segel und kein Kamm (flacher Rücken), längere Läuferbeine, kleiner, übergrosse
  Daumenkralle vor der Brust. Suchomimus hat einen niedrigen Hüftkamm und die längste Schnauze.
Olivgrün mit braunen Streifen.

Hybride (Baryosaurus) bauen weiter auf der alten Fassung auf: HYBRID_RECIPE + thumb_claws (unten unverändert).
"""
from lib import *

PAL = palette(
    (0.56, 0.62, 0.30),            # g  Olivgrün
    light=(0.74, 0.78, 0.44),
    dark=(0.34, 0.27, 0.14),       # gd braune Streifen
    darker=(0.14, 0.12, 0.07),
    belly=(0.92, 0.88, 0.66),
    mouth=(0.78, 0.38, 0.40),
    eye=(0.98, 0.60, 0.10),
)


# ---------------------------------------------------------------- alte Fassung (für Hybride, nicht ändern)
def thumb_claws(d):
    """Die berühmte riesige Daumenkralle: dunkle Krallenbasis + 2 gebogene Krallenglieder."""
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        j = f"ArmLower{side}"
        p1 = vadd(h, (0.06, s * 0.1, 0.06))
        p2 = vadd(p1, (0.34, s * 0.04, 0.12))
        d.box(f"thumbbase{side}", (0.16, 0.14, 0.16), p1, "gdd", j)
        d.beam(f"thumbb{side}", p1, p2, 0.17, 0.19, "w", j)
        d.spike(f"thumb{side}", 0.17, 0.75, p2, (0.55, s * 0.08, -0.85), "w", j)


def nose_crest(d):
    """Kleiner dreieckiger Kamm mitten auf der Nase (vor den Augen, hinter den Nasenlöchern)."""
    hk = d.head
    for k, h in enumerate((0.1, 0.2, 0.3, 0.14)):
        hk.box(f"ncrest{k}", (0.14, 0.08, h), (1.05 + 0.15 * k, 0, 0.45 + h / 2), "gdd", stretch=False)


HYBRID_RECIPE = dict(              # load_recipe("Baryonyx") liefert diese Fassung (Baryosaurus bleibt gleich)
    id="Baryonyx",
    plan="BigTheropod",
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.4, body_len=2.0, neck_len=1.3, hip_x=-0.95,
                        back_z=1.6, body_rise=-0.12, body_curve=1.5, body_w=1.08, body_h=1.12, tail_base=0.74,
                        tail_end=0.14, tail_lift=0.05, tail_bend=1.3, neck_angle=68, neck_bend=-84, neck_w=0.6,
                        neck_end=0.5),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86, scales_on=(),
    ),
    head=C(theropod_head, scale=0.84, snout=1.5, width=0.6, height=0.8, jaw_open=14, tilt=-10, teeth=True,
           brow_horns=False, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.05, thick=1.4, claws=2, claw_len=0.8, upper_a=-30, lower_a=-5, hand_a=-35),
        C(biped_legs, stride=(18, -12), foot="claw", toes=3, dew=True, thick=1.15, scale=0.82, knee=-55, ankle=70),
    ],
    features=[],
    extras=[thumb_claws, nose_crest],
)


# ---------------------------------------------------------------- neue Fassung (Archetyp spino)
def back_stripes(d):
    """Braune Querstreifen über Rücken und Schwanz, dunkle Rückenlinie (kein Kamm)."""
    for k, (kind, u) in enumerate((("body", 0.7), ("body", 0.38), ("body", 0.06), ("tail", 0.84), ("tail", 0.66),
                                   ("tail", 0.48), ("tail", 0.3))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"bstripe{k}", (0.13, q["w"] + 0.03, q["h"] * 0.55), (0, 0, q["h"] * 0.22), "gd", q["joint"], frame=fr)


def claw_sheath(d):
    """Dunkle Hornscheide an der Wurzel der grossen Daumenkralle."""
    for side, s in SIDES:
        d.box(f"csheath{side}", (0.14, 0.12, 0.12), vadd(d.anchors[f"hand_{side}"], (0.04, s * 0.04, 0.0)), "gdd",
              f"ArmLower{side}")


RECIPE = dict(
    id="Baryonyx",
    plan="BigTheropod",
    base_scale=0.9,            # Grösse: kleiner als Rex, Suchomimus und Spinosaurus
    palette=PAL,
    # spino-Rumpf ohne Paddelschwanz; n_neck=2 hält die Gelenke wie bisher (Neck, Neck2)
    spine=spine_preset("spino", n_tail=5, n_neck=2, neck_len=1.15, neck_angle=36, neck_bend=-14, neck_w=0.7,
                       neck_end=0.5, back_z=2.0, hip_x=-1.05, body_len=2.35, body_w=1.08, body_h=1.16,
                       body_rise=0.08, tail_len=4.0, tail_base=0.72, tail_end=0.1, tail_lift=0.3, tail_bend=1.3,
                       tail_flat=1.0, stripes_on=()),
    head=C(spino_skull, scale=0.92, snout=1.0, width=1.0, tilt=-10, jaw_open=15, rosette=0.85),
    limbs=[
        C(arms, style="thumbclaw", length=1.3, thick=1.3, claw_len=1.75),
        C(biped_legs, style="runner", stride=(22, -14), foot="claw", toes=3, dew=True, thick=1.3, scale=0.95),
    ],
    features=[],
    extras=[back_stripes, claw_sheath],
)


def build():
    return assemble(RECIPE)
