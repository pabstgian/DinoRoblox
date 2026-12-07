"""Archaeopteryx – Archetyp "bird". Urvogel aus dem Jura (Solnhofen). Bauplan Avian (Animations-Set bleibt).

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf bird_skull: kleiner runder Hirnschädel mit Kuppel, kurze spitze Schnauze mit kleinen Zähnen, sehr
  grosses rundes Auge; kleiner Federschopf.
- Körper: kurzer runder Vogelrumpf (profile="round"), S-Hals, lange dünne Echsen-Schwanzwirbelsäule mit
  Federfahne (ein Federpaar je Wirbel).
- Federflügel wings(style="feather") mit 3 Fingerkrallen, Beine style="bird" (dünn, lange Zehen, Hallux)
  mit Federhosen am Oberschenkel.
Form-Unterschiede (schwarze Seitensilhouette): kein anderer Fleischfresser hat Flügel und eine Federfahne am
Schwanz; gegen Microraptor (raptor_skull, Sichelkralle, Beinflügel) runder Kopf ohne lange Schnauze und
Vogelfüsse ohne Sichelkralle.
Steingrau mit rostbraunen Schwingen und cremefarbener Brust.
"""
from lib import *

PAL = palette(
    (0.50, 0.55, 0.62),            # g  Stahlgrau-blau (Körpergefieder)
    light=(0.72, 0.77, 0.82),
    dark=(0.66, 0.36, 0.18),       # gd rostbraune Schwungfedern
    darker=(0.24, 0.20, 0.20),     # gdd Federspitzen / Krallenbasis
    belly=(0.96, 0.92, 0.80),
    belly_dark=(0.86, 0.78, 0.58),
    mouth=(0.86, 0.42, 0.44),
    eye=(0.98, 0.62, 0.10),
)


def tail_fan(d):
    """Lange Schwanzfahne: Federpaare rechts/links entlang der Schwanzspitze (eine Feder je Wirbel, wie beim
    Berliner Exemplar) + Mittelkiel."""
    for i in range(6):
        u = 0.04 + 0.62 * i / 5
        q = along(d, "tail", u)
        L = 0.95 - 0.07 * i
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.3, 0.0)))
            end = vadd(base, R(q["a"], (-L * 0.92, s * L * 0.3, 0.0)))
            d.beam(f"tf{sd}{i}", base, end, 0.17, 0.035, "gd" if i % 2 == 0 else "gl", q["joint"])
            if i % 2 == 0:
                tip = vadd(end, R(q["a"], (-0.11, s * 0.035, 0.0)))
                d.beam(f"tft{sd}{i}", end, tip, 0.17, 0.04, "gdd", q["joint"], lod=LOD_DETAIL)


def bird_details(d):
    """Helle Brust (Gabelbein-Wölbung) und Federkragen am Halsansatz."""
    q = along(d, "body", 0.8)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("breast", (0.5, q["w"] * 0.7, 0.14), (0.08, 0, -q["h"] / 2 - 0.1), "b", "Body", frame=fr)
    d.box("breastl", (0.3, q["w"] * 0.5, 0.04), (0.08, 0, -q["h"] / 2 - 0.19), "bd", "Body", frame=fr,
          lod=LOD_DETAIL)
    q = along(d, "neck", 0.15)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"ruff{side}", (0.3, 0.05, q["h"] * 0.8), (-0.05, s * (q["w"] / 2 + 0.02), 0), "gl", q["joint"],
              frame=fr)
        # Federhosen: Platten direkt aussen am Oberschenkel, hängen nach hinten-unten
        H, K = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"]
        for k, t in enumerate((0.3, 0.75)):
            p = vadd(vlerp(H, K, t), (0.02, s * 0.15, 0.02))
            d.beam(f"trouser{side}{k}", p, vadd(p, (-0.34, s * 0.04, -0.16)), 0.04, 0.2, "g" if k else "gl",
                   f"LegUpper{side}")


RECIPE = dict(
    id="Archaeopteryx", plan="Avian", base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=2, tail_len=3.0, body_len=1.15, neck_len=0.85, hip_x=-0.45,
                        back_z=1.75, body_rise=0.22, body_curve=1.0, body_w=0.8, body_h=0.86, tail_base=0.3,
                        tail_end=0.07, tail_lift=0.2, tail_bend=1.0, neck_angle=62, neck_bend=-44, neck_w=0.4,
                        neck_end=0.32),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.75, stripes_on=("body",), scales_on=(),
        profile="round", belly_drop=0.3,
    ),
    head=C(bird_skull, scale=0.72, tilt=-6, jaw_open=12, tooth_len=1.1),
    limbs=[
        C(wings, style="feather", span=2.6, chord=1.35, sweep=6, dihedral=24, wrist=0.38, claws=3, bone=0.1,
          feather_count=7,
          roles=dict(bone="g", feather="gd", feather2="gl", tip="gdd", covert="g", nail="w")),
        C(biped_legs, style="bird", stride=(14, -8), scale=0.66, thick=1.15, foot="claw", toes=3),
    ],
    features=[
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.2, width=0.1, sides=False, top=True),
        C(feather_crest, n=3, length=0.32, width=0.09, role="gd", role2="gl"),
    ],
    extras=[tail_fan, bird_details],
)


def build():
    return assemble(RECIPE)
