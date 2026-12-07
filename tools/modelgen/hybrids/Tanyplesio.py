"""Tanyplesio – Hybrid aus Tanystropheus und Plesiosaurus (Stärke: Fernangriff). Bauplan MarineReptile.

Konzept: "Periskop": breiter, flacher Plesiosaurier-Schildrumpf mit vier grossen Flügel-Paddeln, aus dem der
ultralange, gelb-schwarz gebänderte Tanystropheus-Hals SENKRECHT wie ein Periskop aufragt und erst ganz oben
nach vorne abknickt. Oben sitzt der winzige Nadelzahn-Kopf, hinten ein langer dünner Echsenschwanz mit
Paddelflosse. Der Hals ist höher als das ganze Tier lang ist breit – Fernangriff von oben.

Eltern-Merkmale:
- Tanystropheus: extrem langer, dünner Hals mit hellen Querbändern, kleiner Fischfresser-Kopf mit langen
  Nadelzähnen, langer dünner Schwanz.
- Plesiosaurus: breiter flacher Schildkröten-Rumpf mit hellem Flankenband, vier grosse Flügel-Paddel (X-Form
  von oben), Paddelflosse am Schwanz.
Hybrid-Eigenheit: neue Haltung: der Hals steht senkrecht (Fragezeichen-Form) statt flach nach vorne; dazu ein
kleiner Flossenkamm hinten am oberen Hals.
Eigene Palette: Lagunen-Türkis mit Seeschlangen-Bändern (Sonnengelb/Tintenblau).
"""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes (Plesiosaurus)."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def neck_bands(d, n=9):
    """Querbänder entlang des Halses (Tanystropheus), abwechselnd sonnengelb und tintenblau."""
    for i in range(n):
        q = along(d, ("neck",), 0.04 + 0.92 * i / (n - 1))
        d.box(f"nband{i}", (0.16, q["w"] * 1.12, q["h"] * 1.12), q["pos"], "gl" if i % 2 == 0 else "gdd",
              q["joint"], rot=pitch(q["a"]), lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)


def neck_frill(d):
    """Hybrid: kleiner Flossenkamm aus dünnen Hautfahnen hinten am oberen, senkrechten Halsstück."""
    for k, u in enumerate((0.4, 0.52, 0.64, 0.76)):
        q = along(d, ("neck",), u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.02)))   # Halsoberseite zeigt hier nach hinten
        tip = vadd(top, R(q["a"], (-0.12, 0, 0.42 - 0.07 * k)))
        d.beam(f"nfrill{k}", top, tip, 0.04, 0.3 - 0.03 * k, "gd", q["joint"])


PAL = palette(
    (0.16, 0.60, 0.64),            # g  Lagunen-Türkis
    light=(0.99, 0.84, 0.20),      # gl Sonnengelb: Halsbänder, Muskelflächen
    dark=(0.08, 0.24, 0.40),       # gd Tintenblau: Streifen, Flossenkanten
    darker=(0.04, 0.10, 0.18),     # gdd fast schwarz: dunkle Bänder
    belly=(0.93, 0.96, 0.86),
    mouth=(0.90, 0.46, 0.48),
    eye=(0.98, 0.36, 0.12),        # am Korallenrot
)

RECIPE = dict(
    id="Tanyplesio",
    plan="MarineReptile",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-4.7, 1.0), (-3.85, 1.08), (-3.0, 1.15), (-2.2, 1.22), (-1.5, 1.28),
                 (-0.45, 1.4), (0.65, 1.42), (1.6, 1.34),
                 (1.96, 2.33), (2.11, 3.37), (2.14, 4.42), (2.29, 5.46), (2.89, 6.32), (3.9, 6.55)],
            wh=[(0.12, 0.1), (0.22, 0.2), (0.38, 0.32), (0.62, 0.5),
                (2.0, 1.1), (2.4, 1.32), (2.05, 1.12),
                (0.56, 0.54), (0.44, 0.42), (0.36, 0.35), (0.3, 0.29), (0.26, 0.25), (0.23, 0.22)],
            n_tail=4, n_body=3, n_neck=6),
        tail_joints=3, belly_from=2, hip_u=0.15, shoulder_u=0.85, stripes_on=("body",), scales_on=(),
        belly_on=("tail", "body"),
    ),
    head=C(marine_head, scale=0.5, snout=1.5, width=0.8, height=0.85, tilt=-12, jaw_open=24, teeth=True, bumps=0,
           eye_size=1.3, tooth_len=1.5),
    limbs=[C(flippers, front=dict(length=2.4, width=1.0, sweep=50, droop=16),
             back=dict(length=2.2, width=0.95, sweep=62, droop=14))],
    features=[
        C(tail_fin, style="paddle", height=0.7, length=0.7),
    ],
    extras=[flank_band, neck_bands, neck_frill],
)


def build():
    return assemble(RECIPE)
