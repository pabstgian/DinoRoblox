"""Mosarex = Mosasaurus + Tyrannosaurus rex ("Kaulquappen-Rex"). Bauplan MarineReptile.

Konzept: Kaulquappen-Form im Sprung: der Vorderkörper schnellt schräg aus dem Wasser nach oben. Vorne ein riesiger Rex-Schädel auf einer kurzen, tiefen Fass-Brust, dahinter läuft
der Körper in einen sehr langen, dünnen Aal-Schwanz mit hoher Haiflosse aus. Kleine Vorderpaddel, grosse
flügelartige Hinterpaddel, an der Brust die Winzig-Ärmchen des Rex.

Eltern-Merkmale:
- Mosasaurus: Haischwanz-Flosse (unterer Lappen grösser), Paddelflossen, niedriger Zackenkamm über Rücken und
  Schwanz, Gegenschattierung (helles Flankenband), schlangenartig langer Schwanz.
- T. rex: tyrant_skull (tiefer Kasten, Wangenflügel, Augenhöcker, Bananenzähne), Winzig-Ärmchen mit 2 Krallen,
  Fass-Brust mit gerundetem Bauch und Nacken-Muskelwülsten.
Hybrid-Eigenheit: Kaulquappen-Proportion (Kopf + Brust machen die halbe Masse) in schräger Sprung-Haltung
(Schwanz taucht nach unten ab) und Kiemenschlitze hinter dem Kiefer (keiner der Eltern hat Kiemen).
Stärke "heilt sich in Wasser-Arenen": rosa leuchtende Kiemen (atmet unter Wasser).
Palette: Tiefsee-Blau, türkise Kanten, roter Blick.
"""
from lib import *

PAL = palette(
    (0.12, 0.30, 0.50),            # g  Tiefsee-Blau
    light=(0.30, 0.66, 0.78),      # gl Türkis
    dark=(0.06, 0.16, 0.32),
    darker=(0.03, 0.08, 0.17),
    belly=(0.92, 0.93, 0.86),
    belly_dark=(0.70, 0.76, 0.74),
    mouth=(0.94, 0.42, 0.52),      # p  Maul + Kiemen
    eye=(0.98, 0.28, 0.18),
)


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken von Schwanz und Rumpf (Mosasaurus)."""
    for sg in d.spine.segs:
        if sg.kind == "neck" or (sg.kind == "tail" and sg.k < 3):
            continue
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.3), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.24),
                  "b", sg.joint, frame=sg.frame)


def gills(d):
    """Drei Kiemenschlitze je Seite hinter dem Kiefer (rosa) + Nacken-Muskelwulst."""
    q = along(d, "neck", 0.5)
    fr = Frame(q["pos"], pitch(q["a"]))
    for sd, s in SIDES:
        for k in range(3):
            d.box(f"gill{sd}{k}", (0.07, 0.05, q["h"] * 0.55), (0.12 - 0.17 * k, s * (q["w"] / 2 + 0.02), -0.05),
                  "p", q["joint"], frame=fr, rot=pitch(-12))
        d.box(f"neckm{sd}", (0.5, 0.06, q["h"] * 0.25), (0.0, s * (q["w"] / 2 + 0.01), q["h"] * 0.3), "gl",
              q["joint"], frame=fr)


RECIPE = dict(
    id="Mosarex", plan="MarineReptile", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=7, n_body=2, n_neck=1, tail_len=5.3, body_len=1.75, neck_len=0.45, hip_x=-0.6,
                        back_z=1.8, body_rise=1.05, body_curve=1.0, body_w=1.75, body_h=2.0, tail_base=0.86,
                        tail_end=0.12, tail_lift=-1.7, tail_bend=0.8, tail_flat=1.3, neck_angle=34, neck_w=1.45,
                        neck_end=1.3),
        tail_joints=4, belly_from=3, hip_u=0.1, shoulder_u=0.8, stripes_on=("tail",), scales_on=(),
        muscles_on=(), profile="round", belly_drop=0.34,
    ),
    head=C(tyrant_skull, scale=1.48, snout=1.05, width=1.0, height=1.0, tilt=16, jaw_open=24, tooth_len=1.05,
           look=26),
    limbs=[
        C(flippers, front=dict(length=0.75, width=0.42, sweep=50, droop=28),
          back=dict(length=1.75, width=0.8, sweep=38, droop=18)),
        C(arms, style="short", length=1.0, thick=1.3, claws=2),
    ],
    features=[
        C(tail_fin, style="shark", height=2.0, length=1.7, thickness=0.12),
        C(back_plates, n=6, kinds=("tail", "body"), u_from=0.3, u_to=0.98, height=0.6, alternate=False,
          shape="spike", peak=0.75, min_h=0.45),
    ],
    extras=[flank_band, gills],
)


def build():
    return assemble(RECIPE)
