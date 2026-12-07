"""Tyrannosaurus rex – der Standard-Dino und die Referenz für alle: pompös, wuchtig, sehr detailliert.

Bauplan: BigTheropod. Gleicher Aufbau, Gelenknamen und Farblogik wie das Original (docs/rex_generator.py),
aber wuchtiger: tiefer, breiter Kastenschädel mit Augenbrauen-Höckern (Postorbital), Wangen-Höckern (Jugal),
rauer Nasenleiste und tiefem Unterkiefer; dicker S-Hals mit Nackenmuskeln, tiefe Brust, mächtige Oberschenkel,
dicke Schwanzwurzel, Winzig-Ärmchen mit 2 Fingern.
Hinweis: tools/modelgen/tests/compare_rex.py weicht seit dieser Überarbeitung absichtlich vom Original ab.
Kleinteile heissen bump*/sscale*/jscale*/mscale*/nrid* – fantasy/MeteorRex.py entfernt genau diese Präfixe,
damit die Meteor-Version unter 250 Teilen bleibt.
"""
from lib import *

# Wirbelsäule wie im Original (Schwanzspitze -> Hals), (x, z) und (Breite, Höhe) je Segment – Rumpf, Hals und
# Schwanzwurzel dicker als im Original.
REX_SPINE = dict(
    pts=[(-5.3, 2.62), (-4.6, 2.5), (-3.9, 2.38), (-3.2, 2.27), (-2.5, 2.17), (-1.8, 2.1), (-1.05, 2.07),
         (-0.2, 2.12), (0.6, 2.22), (1.2, 2.48), (1.62, 2.95)],
    wh=[(0.15, 0.15), (0.23, 0.24), (0.34, 0.35), (0.48, 0.5), (0.64, 0.68), (0.86, 0.92), (1.14, 1.22),
        (1.3, 1.36), (1.16, 1.24), (0.9, 0.94)],
    n_tail=6, n_body=3, n_neck=1,
)


def rex_details(d):
    """Pompöse Rex-Details: Schädelhöcker, tiefer Kiefer, Muskelpakete, Flankenband, kräftige Krallen."""
    hk = d.head
    for side, s in SIDES:
        # Postorbital-Höcker hinter/über dem Auge (der typische Rex-"Augenbrauen"-Buckel)
        hk.box(f"bumpPO{side}", (0.3, 0.2, 0.16), (0.42, 0.36 * s, 0.7), "gdd", stretch=False)
        hk.pyramid(f"bumpPOt{side}", (0.16, 0.14, 0.12), (0.42, 0.36 * s, 0.82), "gdd", stretch=False,
                   lod=LOD_DETAIL)
        # Jugal-Höcker unten an der Wange (nach unten-aussen)
        hk.box(f"bumpJ{side}", (0.36, 0.1, 0.2), (0.16, 0.49 * s, 0.06), "gd", stretch=False)
        hk.pyramid(f"bumpJt{side}", (0.14, 0.12, 0.12), (0.12, 0.5 * s, -0.08), "gdd", stretch=False,
                   rot_=flip_down(), lod=LOD_DETAIL)
        # Tränenbein-Leiste vom Auge zur Nase
        hk.box(f"nridL{side}", (0.55, 0.08, 0.07), (0.98, 0.31 * s, 0.47), "gdd", lod=LOD_DETAIL)
        # Schuppenreihe am tiefen Unterkiefer
        hk.box(f"jscaleK{side}", (0.9, 0.04, 0.07), (0.95, 0.335 * s, -0.22), "gdd", jaw=True, lod=LOD_DETAIL)
    # Tiefer Unterkiefer: Kinn-Kiel unter dem Kiefer
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)
    hk.box("jscaleKb", (1.0, 0.36, 0.04), (0.6, 0, -0.37), "b", jaw=True, lod=LOD_DETAIL)
    # Raue Nasenhöcker (2 zusätzliche, grösser)
    for k, x in enumerate((1.18, 1.5)):
        hk.box(f"bumpN{k}", (0.16, 0.18, 0.08), (x, 0, 0.5), "gdd", lod=LOD_DETAIL, uniform=True)

    # Nackenmuskeln: dicke Wülste seitlich am Hals
    q = along(d, "neck", 0.45)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"sscaleNk{side}", (0.62, 0.06, q["h"] * 0.42), (0, s * (q["w"] / 2 + 0.02), q["h"] * 0.12), "gl",
              q["joint"], frame=fr)
    # Brustpaket unter der Schulter
    q = along(d, "body", 0.82)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("sscaleChest", (0.6, q["w"] * 0.8, 0.16), (0.05, 0, -q["h"] / 2 - 0.06), "b", "Body", frame=fr)
    # Helles Flankenband (Seitenlinie) über Rumpf und Schwanzwurzel
    for side, s in SIDES:
        for k, (kind, u, ln) in enumerate((("body", 0.45, 1.9), ("tail", 0.82, 1.2))):
            q = along(d, kind, u)
            fr = Frame(q["pos"], pitch(q["a"]))
            d.box(f"sscaleF{side}{k}", (ln, 0.03, 0.08), (0, s * (q["w"] / 2 + 0.02), -q["h"] * 0.12), "gl",
                  q["joint"], frame=fr, lod=LOD_DETAIL)
    # Schwanzwurzel-Muskel (Caudofemoralis)
    q = along(d, "tail", 0.9)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"sscaleC{side}", (0.7, 0.05, q["h"] * 0.4), (0, s * (q["w"] / 2 + 0.015), -q["h"] * 0.1), "gl",
              q["joint"], frame=fr)
    # Mächtige Oberschenkel: Muskelpaket aussen + Streifen
    for side, s in SIDES:
        H, K = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"]
        a = vadd(vlerp(H, K, 0.12), (0.08, s * 0.3, 0.0))
        b = vadd(vlerp(H, K, 0.72), (0.1, s * 0.27, 0.0))
        d.beam(f"mscaleT{side}", a, b, 0.08, 0.5, "gl", f"LegUpper{side}")
        a = vadd(vlerp(H, K, 0.2), (-0.2, s * 0.33, 0.0))
        b = vadd(vlerp(H, K, 0.6), (-0.18, s * 0.3, 0.0))
        d.beam(f"mscaleS{side}", a, b, 0.05, 0.1, "gd", f"LegUpper{side}", lod=LOD_DETAIL)


RECIPE = dict(
    id="TyrannosaurusRex",
    plan="BigTheropod",
    base_scale=1.0,            # Grösse: nur hier ändern (1.0 = Referenz, ca. 5.5 Studs hoch)
    palette=dict(REX_PALETTE),
    spine=dict(path=REX_SPINE, tail_joints=3, belly_from=3, hip_x=-0.3, shoulder_u=0.85),
    head=C(theropod_head, scale=1.1, width=1.08, height=1.08, jaw_open=22, teeth=True, bumps=4, tooth_len=1.15),
    limbs=[
        C(arms, shoulder=(1.0, 0.6, 1.96), style="short", claws=2, thick=1.1),
        C(biped_legs, hip=(-0.3, 0.68, 1.78), stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.14,
          foot_len=1.1),
    ],
    features=[],
    extras=[rex_details],
)


def build():
    return assemble(RECIPE)
