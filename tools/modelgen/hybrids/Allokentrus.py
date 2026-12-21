"""Allokentrus = Allosaurus + Kentrosaurus (Stärke: Schulterstacheln, Rückschaden bei Bissen). Bauplan BigTheropod.

Konzept: "Stachel-Jäger". Ein aufrechter Allosaurus mit hoch getragenem Kopf auf S-Hals und langen Greifarmen,
dessen Rücken der Kentrosaurus-Panzer bedeckt: vorne kleine Platten über Nacken und Schultern, hinten lange
Stacheln über Hüfte und Schwanz, an jeder Schulter zwei riesige, seitlich abstehende Stacheln und am
Schwanzende der Thagomizer. Wer zubeisst, sticht sich.
Eltern-Merkmale:
- Allosaurus: carcharo_skull kurz und hoch ohne Kinn, grosse dreieckige Augenhörner, knubbelige Leisten über
  der Schnauze, aufrechter S-Hals, steigender Rumpf mit vorgewölbter Brust, Greifarme (grasp3) mit grossen
  Krallen, Läuferbeine, Rot-Orange mit Gold.
- Kentrosaurus: kleine Platten vorne (Hals/Schulter), lange Stacheln hinten (Hüfte/Schwanz) in zwei versetzten
  Reihen, grosser Schulterstachel, Thagomizer, rotbraune Platten mit knochenweissen Stacheln.
Hybrid-Eigenheit: Doppel-Schulterstacheln (zwei je Seite, weit abstehend) an einem Zweibeiner-Räuber und der
Thagomizer am Theropoden-Schwanz: Silhouette mit Stachelkranz an den Schultern und Stachelreihe auf dem Rücken.
Stärke "Rückschaden bei Bissen": Schulter- und Rückenstacheln.
Palette: Bernstein-Orange (Mischung Rot-Orange + Kentro-Ocker), goldene Muskelflächen, rotbraune Platten,
knochenweisse Stacheln, gelbe Augen.
"""
from lib import *
from hybrids._q1_tools import autolod, diet, mod

ALLO = mod("Allosaurus")

PAL = palette(
    (0.84, 0.50, 0.24),            # g  Bernstein-Orange
    light=(1.0, 0.76, 0.38),       # gl Gold (Allosaurus)
    dark=(0.56, 0.22, 0.15),       # gd Rotbraun: Platten, Augenhörner (Kentrosaurus)
    darker=(0.25, 0.10, 0.08),
    belly=(0.98, 0.91, 0.72),
    mouth=(0.80, 0.30, 0.36),
    teeth=(0.97, 0.94, 0.84),      # w  Knochenweiss: Stacheln, Zähne
    eye=(1.0, 0.86, 0.14),
)


RECIPE = dict(
    id="Allokentrus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    # Allosaurus-Rumpf: aufrechter S-Hals, steigender Rumpf, etwas kürzerer Schwanz (Platz für Stacheln)
    spine=spine_preset("carcharo", n_tail=5, back_z=2.25, body_len=2.4, body_rise=0.35, body_w=1.04, body_h=1.16,
                       neck_len=1.3, neck_angle=62, neck_bend=-22, neck_w=0.68, neck_end=0.54,
                       tail_len=4.2, tail_lift=0.45, stripes_on=(), roles=dict(top="gdd")),
    head=C(carcharo_skull, scale=1.0, snout=0.92, height=1.08, width=0.95, tilt=-6, jaw_open=22, chin=False),
    limbs=[
        C(arms, style="grasp3", length=1.15, thick=1.2, claw_len=1.6),
        C(biped_legs, style="runner", stride=(24, -14), foot="claw", toes=3, dew=True, thick=1.2, scale=1.0),
    ],
    features=[
        # Allosaurus: grosse dreieckige Augenhörner
        C(horns, where="brow", length=0.5, base=0.2, segs=1, up=72, out=6, curve=0, role="gd", tip_role="gl",
          collar_role="gdd"),
        # Kentrosaurus: kleine Platten vorne (Nacken/Schulter)
        C(back_plates, n=5, kinds=("body", "neck"), u_from=0.5, u_to=0.92, height=1.35, peak=0.35, parts=3,
          lean=4, min_h=0.55, role="gd", tip_role="gdd", vein_role="gl"),
        # Kentrosaurus: lange Stacheln hinten (Hüfte und Schwanz), zwei versetzte Reihen
        C(back_plates, n=6, kinds=("tail", "body"), u_from=0.22, u_to=0.6, height=1.15, shape="spike",
          alternate=True, offset=0.22, role="w", tip_role="gd", peak=0.7, min_h=0.55),
        # Hybrid: zwei grosse Schulterstacheln je Seite
        C(shoulder_spikes, n=2, u=0.82, length=1.25, base=0.17, out=80, back=30, up=14, spacing=0.42,
          body_role="gd", role="w"),
        C(tail_spikes, pairs=2, length=0.85, base=0.1, u_from=0.04, u_to=0.16, out=45, back=25),
    ],
    extras=[ALLO.snout_ridges, ALLO.broad_chest, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
