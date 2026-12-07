"""Kronospinus – Hybrid aus Kronosaurus und Spinosaurus (Stärke: Wasser-Titan mit viel HP). Bauplan MarineReptile.

Konzept: der Titan der Meere: massiger Kronosaurus-Tonnenrumpf mit Riesenpaddeln und Stummelschwanz, darauf ein
gewaltiges Segelfisch-Segel, das direkt hinter dem Kopf am höchsten ist und schräg nach hinten bis zum
Schwanzstummel ausläuft. Vorne der flache, breite Pliosaurier-Schädel mit der langen Spinosaurus-Röhrenschnauze.

Eltern-Merkmale:
- Kronosaurus: hoher Tonnen-Rumpf, flacher Kopf liegt TIEFER als der Rücken, breite ausladende Kieferwinkel,
  vier riesige Paddel (hintere grösser), Stummelschwanz ohne Flosse, Knochenknubbel + Seepocken.
- Spinosaurus: riesiges Rückensegel aus Dornfortsätzen und Haut (rot-orange), Röhrenschnauze mit Rosette und
  Fangzähnen, Stirnkamm.
Hybrid-Eigenheit: Segelfisch-Segel: beginnt im Nacken, ist vorne am höchsten, die Dornen stehen schräg nach
hinten und das Segel läuft über den ganzen Rücken bis zur Schwanzspitze aus (neue Anordnung).
Eigene Palette: Tiefsee-Pflaume mit Feuer-Segel (Orange/Karmin), giftgrünes Auge.
"""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes (Kronosaurus)."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def barrel(d):
    """Tonnen-Querschnitt (Kronosaurus): breiter flacher + hoher schmaler Block je Rumpfsegment."""
    for sg in d.spine.of("body"):
        d.box(f"brlw{sg.idx}", (sg.L * 0.9, sg.w + 0.16, sg.h * 0.62), (0, 0, -0.02), "g", sg.joint, frame=sg.frame)
        d.box(f"brlh{sg.idx}", (sg.L * 0.9, sg.w * 0.66, sg.h + 0.14), (0, 0, 0.0), "g", sg.joint, frame=sg.frame)


def barnacles(d):
    """Knochenknubbel seitlich des Segels + helle Seepocken-Grüppchen (Kronosaurus)."""
    for sg in d.spine.of("body")[1:3]:
        for side, s in SIDES:
            d.box(f"knob{sg.idx}{side}", (0.3, 0.22, 0.13), (0.0, s * sg.w * 0.24, sg.h / 2 + 0.1),
                  "gdd", sg.joint, frame=sg.frame)
    bodies = d.spine.of("body")
    for c, (sg, fx, fy) in enumerate(((bodies[1], 0.1, 0.34), (bodies[2], -0.25, -0.32))):
        for k, (dx, dy, sz) in enumerate(((0.0, 0.0, 0.14), (0.12, 0.08, 0.1), (-0.08, 0.1, 0.08))):
            d.box(f"barn{c}{k}", (sz, sz, sz * 0.7), (sg.L * fx + dx, sg.w * fy + dy, sg.h / 2 + 0.06 + sz * 0.3),
                  "b", sg.joint, frame=sg.frame, lod=LOD_DETAIL)


def broad_jowls(d):
    """Breite Pliosaurier-Kieferwinkel am Spino-Schädel (von oben ein Dreieck), Knochenwülste, Narben."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"jowl{side}", (0.7, 0.2, 0.38), (0.12, s * 0.38, 0.2), "g", stretch=False)
        hk.box(f"jowl2{side}", (0.5, 0.12, 0.26), (0.62, s * 0.3, 0.17), "g", stretch=False)
        hk.box(f"jowlj{side}", (0.8, 0.18, 0.18), (0.2, s * 0.34, -0.09), "g", jaw=True, stretch=False)
        hk.box(f"boss{side}", (0.4, 0.12, 0.08), (0.35, s * 0.24, 0.5), "gdd", stretch=False)
        hk.box(f"scar{side}", (0.3, 0.03, 0.035), (0.05, s * 0.49, 0.25), "b", stretch=False, rot_=pitch(-25),
               lod=LOD_DETAIL)


def sailfish_sail(d, n=10, hmax=2.7):
    """Segelfisch-Segel: Haut-Felder (rot/orange im Wechsel) mit schräg nach hinten stehenden Dornen, vorne im
    Nacken am höchsten, läuft über Rücken und Stummelschwanz flach aus."""
    kinds = ("tail", "body")
    segs = [s for s in d.spine.segs if s.kind in kinds]
    u0, u1 = 0.08, 0.99
    total = sum(s.len for s in segs) * (u1 - u0)
    L = total / n
    for i in range(n):
        t = (i + 0.5) / n                       # 0 = vorne, 1 = hinten
        u = u1 - (u1 - u0) * t
        q = along(d, kinds, u)
        f = (0.88 + 0.12 * t / 0.1) if t < 0.1 else max(0.1, 1.0 - 0.95 * ((t - 0.1) / 0.9) ** 0.8)
        H = max(0.15, hmax * f)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.06)))
        fr = Frame(top, IDENT)                  # Felder senkrecht: keine Lücken zwischen den Segmenten
        j = q["joint"]
        sink = 0.35
        d.box(f"sail{i}", (L * 1.04, 0.07, H + sink), (0, 0, (H - sink) / 2), "gl" if i % 2 == 0 else "gd", j,
              frame=fr)
        d.beam(f"sailsp{i}", fr.p((L * 0.45, 0, -0.1)), fr.p((L * 0.45 - 0.3 * H, 0, H + 0.14)), 0.09, 0.09,
               "gdd", j)
        d.box(f"sailtop{i}", (L * 1.04, 0.09, 0.05), (0, 0, H), "gdd", j, frame=fr, lod=LOD_DETAIL)


PAL = palette(
    (0.32, 0.22, 0.38),            # g  Tiefsee-Pflaume
    light=(0.98, 0.58, 0.18),      # gl Segel: Feuer-Orange
    dark=(0.72, 0.15, 0.18),       # gd Segel: Karmin, Streifen
    darker=(0.10, 0.06, 0.12),     # gdd Dornen, Knubbel
    belly=(0.92, 0.88, 0.84),      # b  knochenweisser Bauch
    mouth=(0.80, 0.30, 0.36),
    eye=(0.70, 0.98, 0.20),        # am Giftgrün
)

RECIPE = dict(
    id="Kronospinus",
    plan="MarineReptile",
    base_scale=1.4,                # Titan: gross, Länge ca. 18 Studs
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-2.75, 1.12), (-2.25, 1.22), (-1.7, 1.32),
                 (-1.1, 1.4), (-0.25, 1.44), (0.6, 1.43), (1.35, 1.32), (1.85, 1.12),
                 (2.2, 0.92)],
            wh=[(0.42, 0.36), (0.85, 0.75), (1.3, 1.15),
                (1.75, 1.6), (2.15, 2.0), (2.15, 1.95), (1.8, 1.55),
                (1.45, 1.1)],
            n_tail=3, n_body=4, n_neck=1),
        tail_joints=3, belly_from=1, hip_u=0.2, shoulder_u=0.85, stripes_on=("tail",), scales_on=(),
        muscles_on=(), top_stripe=False,
    ),
    head=C(spino_skull, scale=1.35, snout=1.0, width=1.65, height=0.85, tilt=-3, jaw_open=20, tooth_len=1.3,
           rosette=1.15, eye_size=1.1),
    limbs=[C(flippers, front=dict(length=2.0, width=1.1, sweep=30, droop=12),
             back=dict(length=2.5, width=1.3, sweep=50, droop=18))],
    features=[],
    extras=[flank_band, barrel, barnacles, broad_jowls, sailfish_sail],
)


def build():
    return assemble(RECIPE)
