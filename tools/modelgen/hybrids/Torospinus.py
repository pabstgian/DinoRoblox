"""Torospinus – Hybrid aus Torosaurus und Gigantspinosaurus (Stärke: Riesenkragen und Schulterstacheln,
Rückschaden). Bauplan Ceratopsian.

Konzept: "Stachel-Kreuz". Ein schwerer Torosaurus mit dem riesigen, flachen Fensterkragen und langen
Brauenhörnern, aus dessen Schultern die gewaltigen Gigantspinosaurus-Stacheln waagrecht nach aussen-hinten
ragen. Von vorn bilden Kragen und Schulterstacheln ein Kreuz, das breiter ist als das Tier lang hoch;
über den Rücken läuft eine niedrige goldene Stegosaurier-Plattenreihe bis zum Thagomizer am Schwanz.

Eltern-Merkmale:
- Torosaurus: riesiger Schädel, langer flacher Nackenschild mit zwei grossen Fenstern, Randzacken und
  Mittelsteg, lange Brauenhörner, kurzes Nasenhorn, massiger Vierbeiner mit Hufen, Petrolgrün.
- Gigantspinosaurus: riesige, waagrecht abstehende Schulterstacheln mit goldenem Schaft, niedrige
  Rückenplatten, zwei Paar Schwanzstacheln, Schieferblau mit Gold, grüne Augen.
Hybrid-Eigenheit: Fensterkragen + Riesen-Schulterstacheln als Kreuz-Silhouette, Stegosaurier-Platten und
Thagomizer auf einem Ceratopsier-Körper; die Kragen-Oberkante ist golden wie die Stachelschäfte.
Stärke: Rückschaden – Kragen und Stacheln schützen von vorn und von der Seite.
Palette: Petrol-Blau (Mischung aus Torosaurus-Petrol und Gigantspinosaurus-Schieferblau), goldene Platten,
Stachelschäfte und Kragenkante, dunkles Marineblau, grüne Gigantspinosaurus-Augen.
"""
from lib import *
from hybrids._q5_tools import autolod, diet, mod, lowcut

TO = mod("Torosaurus")

PAL = palette(
    (0.30, 0.52, 0.58),            # g  Petrol-Blau
    light=(0.50, 0.72, 0.74),      # gl helle Kragen-Innenfelder, Muskelflächen
    dark=(0.86, 0.66, 0.22),       # gd Gold: Platten, Stachelschäfte, Kragen-Oberkante, Streifen
    darker=(0.11, 0.19, 0.27),     # gdd Marineblau: Schuppen, Hornbasis, Schnabel
    belly=(0.90, 0.90, 0.80),
    eye=(0.35, 0.92, 0.62),
)


RECIPE = dict(
    id="Torospinus",
    plan="Ceratopsian",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.8, body_len=3.0, neck_len=0.45,
                        hip_x=-1.25, back_z=2.15, body_rise=-0.25, body_curve=1.0, body_arch=0.15,
                        body_w=1.6, body_h=1.4, tail_base=0.9, tail_end=0.15, tail_lift=-0.65, tail_bend=1.1,
                        neck_angle=-12, neck_w=1.0, neck_end=1.0),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88, scales_on=(),
        roles=dict(top="gdd", stripe="gdd"),
    ),
    head=C(ceratopsian_head, scale=1.35, snout=1.1, tilt=-6, jaw_open=10),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.0, thick=1.15, thigh=1.0, shin=0.85, meta=0.6, knee=-30, ankle=38, foot="hoof", toes=3),
          front=dict(scale=0.86, thick=1.08, thigh=0.95, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(horns, where="brow", length=1.15, base=0.16, segs=3, up=30, out=12, curve=-6),
        C(horns, where="nose", length=0.22, base=0.14, segs=1, up=65, out=0, curve=-8),
        # niedrige Gigantspinosaurus-Platten über Rücken und Schwanz
        C(back_plates, n=7, kinds=("tail", "body"), u_from=0.3, u_to=0.82, height=0.75, peak=0.6, parts=3,
          lean=4, min_h=0.5, role="gd", tip_role="gdd", vein_role="gl"),
        # die riesigen Schulterstacheln
        C(shoulder_spikes, n=1, u=0.74, length=2.5, base=0.34, out=88, back=34, up=16, segs=3,
          body_role="gd", role="w"),
        C(tail_spikes, pairs=2, length=0.85, base=0.1, u_from=0.03, u_to=0.14, out=35, back=28),
    ],
    extras=[TO.big_frill, lowcut("tspike1"), diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
