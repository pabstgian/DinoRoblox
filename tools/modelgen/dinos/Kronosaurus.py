"""Kronosaurus – "U-Boot mit Krokodilkopf": gewaltiger, flacher und sehr breiter Schädel (rund 40 % der
Körperlänge, von oben ein breites Dreieck mit ausladenden Kieferwinkeln), riesige Zähne, praktisch kein Hals,
dahinter ein massiger, hoher, tonnenförmiger Rumpf (abgerundeter Querschnitt), kurzer dicker Stummelschwanz
ohne Flosse, vier riesige breite Paddel – die hinteren grösser als die vorderen. Rücken mit Knochenknubbeln
und Seepocken-Flecken statt Stacheln. Bauplan MarineReptile.

Unterscheidung: Liopleurodon ist schlank, mit schmalem hohem Spitzkopf, langen schmalen Flügel-Flossen und
Schwanzfähnchen; Mosasaurus hat langen Körper, Haischwanz und Rückenstacheln; Plesio-/Elasmosaurus haben
lange Hälse und kleine Köpfe. Kronosaurus: flacher Riesenkopf liegt deutlich TIEFER als der hohe Tonnen-Rücken
(Stufe Kopf -> Rumpf in der Seitenansicht), Rumpf fast so hoch wie breit, Schwanz nur ein Stummel."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def barrel(d):
    """Tonnen-Querschnitt: je Rumpfsegment ein breiterer flacher und ein höherer schmaler Block, die die Ecken
    des Kernquaders abrunden (Front- und Draufsicht wirken rund und massig)."""
    for sg in d.spine.of("body"):
        d.box(f"brlw{sg.idx}", (sg.L * 0.9, sg.w + 0.16, sg.h * 0.62), (0, 0, -0.02), "g", sg.joint, frame=sg.frame)
        d.box(f"brlh{sg.idx}", (sg.L * 0.9, sg.w * 0.66, sg.h + 0.14), (0, 0, 0.0), "g", sg.joint, frame=sg.frame)


def back_knobs(d):
    """Knochenknubbel in zwei Reihen auf dem Tonnenrücken + helle Seepocken-Grüppchen (rau, nicht stachelig)."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"knob{sg.idx}{side}", (0.3, 0.22, 0.13), (0.0, s * sg.w * 0.2, sg.h / 2 + 0.1),
                  "gdd", sg.joint, frame=sg.frame)
    bodies = d.spine.of("body")
    for c, (sg, fx, fy) in enumerate(((bodies[1], 0.1, 0.32), (bodies[2], -0.25, -0.3), (bodies[0], 0.2, -0.15))):
        for k, (dx, dy, sz) in enumerate(((0.0, 0.0, 0.14), (0.12, 0.08, 0.1), (-0.08, 0.1, 0.08))):
            d.box(f"barn{c}{k}", (sz, sz, sz * 0.7), (sg.L * fx + dx, sg.w * fy + dy, sg.h / 2 + 0.08 + sz * 0.3),
                  "b", sg.joint, frame=sg.frame, lod=LOD_DETAIL)


def broad_skull(d):
    """Breiter flacher Dreiecks-Schädel: ausladende Kieferwinkel hinten, flache Knochenwülste über den Augen,
    breite Schnauzenplatte, helle Narben, niedrige Höcker auf der Schnauze, extra Fangzähne vorne."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"jowl{side}", (0.75, 0.22, 0.4), (0.15, s * 0.45, 0.2), "g", stretch=False)
        hk.box(f"jowl2{side}", (0.45, 0.12, 0.3), (0.75, s * 0.36, 0.17), "g", stretch=False)
        hk.box(f"jowlj{side}", (0.8, 0.2, 0.2), (0.2, s * 0.42, -0.1), "g", jaw=True, stretch=False)
        hk.box(f"boss{side}", (0.42, 0.12, 0.08), (0.42, s * 0.3, 0.58), "gdd", stretch=False)
        for k, (x, z) in enumerate(((-0.05, 0.25), (0.33, 0.16))):
            hk.box(f"scar{side}{k}", (0.3, 0.03, 0.035), (x, s * 0.565, z), "b", stretch=False, rot_=pitch(-25 + 30 * k))
        # Fangzahn-Paar seitlich vorne (oben und unten), ragt deutlich heraus
        hk.pyramid(f"fang{side}", (0.09, 0.09, 0.3), (1.7, s * 0.27, -0.12), "w", rot_=flip_down())
        hk.pyramid(f"fangj{side}", (0.08, 0.08, 0.26), (1.6, s * 0.25, 0.1), "w", jaw=True)
    hk.box("snoutplate", (1.2, 0.56, 0.05), (1.3, 0, 0.345), "gd")
    for k in range(3):
        hk.box(f"ridge{k}", (0.16, 0.14, 0.07), (0.95 + 0.35 * k, 0, 0.39), "gdd", stretch=False)


PAL = palette(
    (0.36, 0.34, 0.46),            # g  Schiefer-Violettgrau
    light=(0.54, 0.52, 0.66),
    dark=(0.20, 0.18, 0.28),
    darker=(0.10, 0.09, 0.16),
    belly=(0.90, 0.88, 0.84),      # b  knochenweisser Bauch
    mouth=(0.78, 0.28, 0.34),
    eye=(0.95, 0.25, 0.20),
)

RECIPE = dict(
    id="Kronosaurus",
    plan="MarineReptile",
    base_scale=1.1,                # massig: etwas grösser als Rex-Normgrösse
    palette=PAL,
    spine=dict(
        # Eigene Punkte: kurzer dicker Stummelschwanz, hoher Tonnen-Rumpf, Hals nur ein dicker Stummel,
        # der nach vorne unten zum flachen Kopf abfällt.
        path=dict(
            pts=[(-2.75, 1.12), (-2.25, 1.22), (-1.7, 1.32),                           # Schwanz
                 (-1.1, 1.4), (-0.25, 1.44), (0.6, 1.43), (1.35, 1.32), (1.85, 1.12),   # Rumpf
                 (2.2, 0.92)],                                                          # Hals
            wh=[(0.42, 0.36), (0.85, 0.75), (1.3, 1.15),
                (1.75, 1.6), (2.15, 2.0), (2.15, 1.95), (1.8, 1.55),
                (1.45, 1.1)],
            n_tail=3, n_body=4, n_neck=1),
        tail_joints=3, belly_from=1, hip_u=0.2, shoulder_u=0.85, stripes_on=("tail", "body"),
    ),
    head=C(marine_head, scale=1.6, snout=1.05, width=1.55, height=0.68, tilt=-2, jaw_open=18, eye_size=0.75,
           tooth_len=1.45),
    limbs=[C(flippers, front=dict(length=2.0, width=1.1, sweep=30, droop=12),
             back=dict(length=2.5, width=1.3, sweep=50, droop=18))],
    features=[],
    extras=[flank_band, barrel, back_knobs, broad_skull],
)


def build():
    return assemble(RECIPE)
