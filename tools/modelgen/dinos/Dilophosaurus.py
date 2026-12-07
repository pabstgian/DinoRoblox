"""Dilophosaurus – Archetyp "basal" (wie Coelophysis). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull(crest="double"): spitzer Schädel mit Knick und Lücke im Oberkiefer, darauf zwei hohe,
  halbrunde Längskämme (rot-orange, runde helle Kuppe; extras), die über der Schnauze vor den Augen stehen.
- Körper spine_preset("basal"), aber grösser und kräftiger als Coelophysis: tieferer Rumpf, waagrecht getragen,
  langer schlanker S-Hals (3 Segmente), langer kräftiger Schwanz, glatter Rücken mit Querstreifen bis zum Hals.
- Arme style="grasp3", Beine style="runner" (lange Läuferbeine mit Afterkralle).
- Nackenkragen: angelegter Hautkragen am oberen Hals (je Seite Fächer aus 4 Rippen, rot-orange/hellgrün).
Form-Unterschiede zu den Verwandten: hoher Doppelkamm (Bogen über der Schnauze) + Halskragen + langer S-Hals;
Coelophysis ohne Kamm und dünner, Monolophosaurus mit flachem breitem Einzelkamm und waagrechtem Hals,
Cryolophosaurus mit Querkamm über den Augen, kurzem steilem Hals und Rückenzacken, Guanlong mit dünnem Helm
und Federn.
Smaragdgrün, Kamm und Kragen rot-orange. Hybride (Dilophoraptor) bauen weiter auf der alten Fassung
(HYBRID_RECIPE unten, unverändert) auf.
"""
import math

from lib import *

# ---------------------------------------------------------------- alte Fassung (für Hybride, nicht ändern)
PAL_V1 = palette(
    (0.28, 0.58, 0.38),
    light=(0.46, 0.76, 0.52),
    dark=(0.90, 0.36, 0.12),          # gd: Kamm + Streifen leuchtend rotorange
    darker=(0.12, 0.28, 0.18),
    belly=(0.96, 0.92, 0.72),
    mouth=(0.86, 0.38, 0.42),
    eye=(1.0, 0.86, 0.12),
)


def twin_crests(d):
    """Zwei hohe, duenne Kammplatten (links/rechts) auf Schnauze und Stirn, mit hellem Rand."""
    hk = d.head
    cols = ((0.62, 0.38), (0.82, 0.66), (1.02, 0.88), (1.22, 0.84), (1.42, 0.62), (1.62, 0.34))
    for side, s in SIDES:
        for k, (x, h) in enumerate(cols):
            hk.box(f"dcr{side}{k}", (0.21, 0.07, h), (x, s * 0.2, 0.40 + h / 2), "gd", stretch=False)
            hk.box(f"dcap{side}{k}", (0.21, 0.09, 0.07), (x, s * 0.2, 0.40 + h + 0.03), "gl", stretch=False,
                   lod=LOD_DETAIL)


HYBRID_RECIPE = dict(
    id="Dilophosaurus", plan="Raptor", base_scale=1.0,
    palette=PAL_V1,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.9, body_len=2.0, neck_len=1.15, hip_x=-0.9,
                        back_z=1.95, body_rise=0.3, body_curve=1.6, body_w=0.82, body_h=0.88, tail_base=0.56,
                        tail_end=0.1, tail_lift=0.35, tail_bend=1.1, neck_angle=50, neck_bend=-20, neck_w=0.48,
                        neck_end=0.4),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.72, snout=1.15, height=0.82, width=0.78, jaw_open=18, brow_horns=False, bumps=0,
           tooth_len=0.9),
    limbs=[
        C(arms, style="long", length=0.9, thick=0.8, claws=3, claw_len=1.0, upper_a=-45, lower_a=-35, hand_a=-30),
        C(biped_legs, stride=(20, -12), scale=0.9, thick=0.82, meta=1.2, foot="claw", toes=3, dew=False),
    ],
    features=[
    ],
    extras=[twin_crests],
)

# ---------------------------------------------------------------- neue Fassung
PAL = palette(
    (0.28, 0.56, 0.38),
    light=(0.46, 0.74, 0.50),
    dark=(0.92, 0.38, 0.12),          # gd: Kamm, Kragen, Streifen rot-orange
    darker=(0.12, 0.28, 0.18),
    belly=(0.96, 0.92, 0.72),
    mouth=(0.86, 0.38, 0.42),
    eye=(1.0, 0.86, 0.12),
)


def crest_arcs(d):
    """Runde Kuppe auf beiden Längskämmen (Bogen statt Trapez) mit hellem Rand."""
    hk = d.head
    cs = 1.4
    for side, s in SIDES:
        y = 0.13 * s
        hk.box(f"arc{side}", (0.4, 0.045, 0.1), (0.92, y, 0.36 + 0.32 * cs + 0.04), "gl")
        hk.box(f"arcf{side}", (0.2, 0.045, 0.08), (1.22, y, 0.26 + 0.3 * cs - 0.02), "gl", lod=LOD_DETAIL)


def neck_frill(d):
    """Angelegter Hautkragen am oberen Hals: je Seite ein Fächer aus Rippen, schräg nach hinten gelegt."""
    q = along(d, "neck", 0.78)
    j = q["joint"]
    for side, s in SIDES:
        for k, ang in enumerate((-60.0, -15.0, 30.0, 75.0)):
            a = math.radians(ang)
            base = vadd(q["pos"], R(q["a"], (0.0, s * q["w"] * 0.42 * math.cos(a), q["h"] * 0.45 * math.sin(a))))
            ln = 0.62 + 0.1 * (k in (1, 2))
            tip = vadd(base, R(q["a"], (-ln * 0.6, s * ln * 0.5 * math.cos(a), ln * 0.75 * math.sin(a))))
            d.beam(f"frill{side}{k}", base, tip, 0.03, 0.2, "gd" if k % 2 == 0 else "gl", j)


RECIPE = dict(
    id="Dilophosaurus", plan="Raptor", base_scale=1.05,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, tail_len=4.7, body_len=2.0, body_w=0.74, body_h=0.84, back_z=2.05,
                       body_rise=0.08, body_curve=1.2, tail_base=0.5, tail_end=0.06, tail_lift=0.12, tail_bend=0.9,
                       neck_len=1.6, neck_w=0.42, neck_end=0.3, neck_angle=50, neck_bend=-27,
                       stripes_on=("tail", "body", "neck"), scales_on=("tail",)),
    head=C(basal_skull, scale=0.72, snout=1.08, jaw_open=16, tilt=-2, crest="double", crest_size=1.4,
           crest_role="gd", crest_edge="gl"),
    limbs=[
        C(arms, style="grasp3", length=0.95, thick=0.8, claw_len=1.1),
        C(biped_legs, style="runner", stride=(22, -12), scale=0.92, thick=0.85, foot="claw", toes=3, dew=True),
    ],
    features=[],
    extras=[crest_arcs, neck_frill],
)


def build():
    return assemble(RECIPE)
