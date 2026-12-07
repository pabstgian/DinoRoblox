"""Cryolophosaurus – Archetyp "basal" (wie Coelophysis), Jäger der Antarktis ("Elvisaurus"). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull(crest="fan"): spitzer Schädel mit Knick im Oberkiefer, darauf ein hoher, quer stehender,
  gewellter Fächerkamm über den Augen (orange, eisweisse Zacken), leicht nach vorne geneigt; dazu Sockel-Wulst,
  niedrigere gefurchte Stufe dahinter und Hörnchen an beiden Enden (extras).
- Körper spine_preset("basal"), aber kräftig: kurzer, dicker, steil aufgerichteter Hals (2 Segmente), tiefer
  Brustkorb, Rücken steigt zur Schulter an, spitze Rückenschuppen, Schwanz hoch getragen und kürzer als bei
  Coelophysis.
- Arme style="grasp3", Beine style="runner" (kräftiger als bei Coelophysis).
Form-Unterschiede zu den Verwandten: senkrechter Querkamm über den Augen (in der Seitenansicht eine hohe
"Tolle" hinten am Kopf, nicht ein Bogen über der Schnauze wie bei Dilophosaurus) + steiler dicker Hals mit
hoch erhobenem Kopf + hoch getragener Schwanz.
Tiefblau, hellblauer Bauch, Kamm orange.
"""
from lib import *

PAL = palette(
    (0.22, 0.34, 0.58),
    light=(0.40, 0.56, 0.80),
    dark=(0.98, 0.52, 0.12),          # gd: Fächerkamm + Streifen orange
    darker=(0.09, 0.14, 0.28),
    belly=(0.88, 0.94, 0.98),
    mouth=(0.86, 0.42, 0.48),
    eye=(0.60, 0.92, 1.0),
)


CS = 2.1   # crest_size des Fächerkamms


def fan_horns(d):
    """Kamm-Sockel (Wulst über den Augen), gefurchte Rückseite (niedrigere Stufe hinter dem Fächer) und
    Hörnchen an beiden Enden des Querkamms (ragen schräg nach aussen-oben)."""
    hk = d.head
    hk.box("fanbase", (0.34, 0.62, 0.1), (0.38, 0, 0.45), "gdd", stretch=False)
    for k, (y, h) in enumerate(((-0.14, 0.42), (0.0, 0.5), (0.14, 0.42))):
        hk.box(f"fanback{k}", (0.12, 0.12, h * CS * 0.6), (0.27, y, 0.42 + h * CS * 0.3), "gd", rot_=pitch(-12),
               stretch=False, lod=LOD_CORE if k == 1 else LOD_DETAIL)
    for side, s in SIDES:
        start = hk.p((0.4, s * 0.3, 0.48), stretch=False)
        d.spike(f"fanhorn{side}", 0.08 * hk.scale, 0.26 * hk.scale, start, hk.dir((0.15, s * 0.55, 0.8)), "gl",
                hk.joint)


RECIPE = dict(
    id="Cryolophosaurus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, n_neck=2, tail_len=4.0, body_len=1.9, body_w=0.8, body_h=0.92,
                       back_z=2.0, body_rise=0.42, body_curve=1.0, tail_base=0.54, tail_end=0.08, tail_lift=0.65,
                       tail_bend=1.2, neck_len=0.95, neck_w=0.56, neck_end=0.46, neck_angle=72, neck_bend=-30,
                       scales_on=("tail", "body"), scale_shape="pyramid", scale_size=0.8),
    head=C(basal_skull, scale=0.74, snout=0.98, height=1.05, width=1.05, jaw_open=18, tilt=0, crest="fan",
           crest_size=CS, crest_role="gd", crest_edge="b"),
    limbs=[
        C(arms, style="grasp3", length=0.85, thick=0.95, claw_len=1.0),
        C(biped_legs, style="runner", stride=(22, -12), scale=0.92, thick=0.95, foot="claw", toes=3, dew=True),
    ],
    features=[],
    extras=[fan_horns],
)


def build():
    return assemble(RECIPE)
