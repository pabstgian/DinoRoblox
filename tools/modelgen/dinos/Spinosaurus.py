"""Spinosaurus – der Riese unter den Raubsauriern: langes Krokodil-Maul mit Rosetten-Spitze, riesiges Rückensegel,
massiger, tiefer Rumpf (Fassbauch), kurze kräftige Hinterbeine, hoher Ruderschwanz mit Flossensaum,
lange, kräftige Arme (deutlich länger als bei Baryonyx/Suchomimus), nach vorne-unten hängend, mit grossen
sichelförmig gebogenen Daumenkrallen. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.24, 0.58, 0.62),            # g  Türkis
    light=(0.93, 0.62, 0.25),      # gl Segel/Muskelflächen: warmes Orange
    dark=(0.78, 0.28, 0.16),       # gd Streifen/Segel: Rot-Orange
    darker=(0.10, 0.21, 0.27),
    belly=(0.95, 0.90, 0.72),
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.78, 0.12),
)


def snout_crest(d):
    """Niedriger Nasenkamm vor den Augen + Rosette (verbreiterte, leicht hochgebogene Schnauzenspitze)."""
    hk = d.head
    for k, (x, h) in enumerate(((0.62, 0.14), (0.8, 0.22), (0.98, 0.16))):
        hk.box(f"screst{k}", (0.14, 0.06, h), (x, 0, 0.34 + h / 2 - 0.02), "gd", stretch=False)
    # Rosette: breiter Knubbel oben + unten an der Schnauzenspitze
    hk.box("rosette", (0.3, 0.66, 0.34), (2.0, 0, 0.2), "g")
    hk.box("lrosette", (0.3, 0.62, 0.2), (1.92, 0, -0.12), "g", jaw=True)
    for side, s in SIDES:
        tooth(hk, f"rost{side}", 2.06, 0.27 * s, 0.03, 0.26, 0.06, True, 8)


def belly_bulk(d):
    """Fassbauch: tiefe Bauchwölbung unter dem Rumpf + breite Brust – macht die Körpermitte massig."""
    for k, u in enumerate((0.35, 0.62)):
        q = along(d, "body", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"gut{k}", (0.95, q["w"] * 0.86, 0.36), (0, 0, -q["h"] / 2 - 0.08), "g", q["joint"], frame=fr)
    q = along(d, "body", 0.9)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"chest{side}", (0.7, 0.12, q["h"] * 0.55), (0, s * (q["w"] / 2 + 0.04), -q["h"] * 0.1), "gl",
              q["joint"], frame=fr)


def thumb_claws(d):
    """Grosse, sichelförmig nach unten gebogene Daumenkrallen an der Hand-Innenseite (Fischhaken)."""
    for side, s in SIDES:
        W = d.anchors[f"hand_{side}"]
        start = vadd(W, (0.04, -s * 0.12, 0.02))
        curved_horn(d, f"thumb{side}", start, (1.0, -s * 0.22, -0.05), 1.0, 0.17, segs=2, curve=-42, role="w",
                    tip_role="w", j=f"ArmLower{side}", taper=0.55, collar=False)


RECIPE = dict(
    id="Spinosaurus",
    plan="BigTheropod",
    # Grösse: 1.25 = deutlich grösser als der Rex (grösster Raubsaurier). Nur hier ändern.
    base_scale=1.25,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.3, body_len=3.0, neck_len=1.0, hip_x=-1.3,
                        back_z=2.35, body_rise=0.18, body_curve=1.6, body_w=1.55, body_h=1.72, tail_base=0.9,
                        tail_end=0.2, tail_lift=0.05, tail_bend=1.2, tail_flat=1.7, neck_angle=40, neck_bend=-14,
                        neck_w=0.95, neck_end=0.66),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.86, scales_on=(),
    ),
    head=C(marine_head, scale=1.06, snout=1.32, width=0.72, height=0.9, jaw_open=16, tilt=-4, eyes_top=False,
           teeth=True, tooth_len=0.95, bumps=0),
    limbs=[
        # lange, kräftige Arme, nach vorne-unten hängend; 2 Finger + extra Daumenkralle (thumb_claws)
        C(arms, style="long", length=1.75, thick=1.95, claws=2, claw_len=1.6, upper_a=-62, lower_a=-18, hand_a=-35),
        C(biped_legs, stride=(18, -10), foot="claw", toes=3, dew=False, thick=1.3, scale=0.95),
    ],
    features=[
        C(sail, kinds=("tail", "body"), u_from=0.42, u_to=1.0, height=2.7, n=9, profile="arc", role="gd",
          role2="gl", spine_role="gdd", edge_role="gdd"),
        C(sail, kinds=("tail",), u_from=0.08, u_to=0.62, height=0.5, n=3, profile="fin", role="gd",
          role2="gd", spine_role="gdd", edge_role="gdd", stripes=False),
    ],
    extras=[snout_crest, belly_bulk, thumb_claws],
)


def build():
    return assemble(RECIPE)
