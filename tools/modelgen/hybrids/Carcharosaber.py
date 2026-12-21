"""Carcharosaber = Carcharodontosaurus + Sabertooth (Stärke: Säbelbiss, mehr Schaden bei normalen Angriffen).
Bauplan BigTheropod.

Konzept: "Säbelhai". Der schwere Carcharodontosaurus mit hohem Keil-Schädel und Klingenzähnen, aber mit zwei
riesigen Säbel-Eckzähnen, die weit unter das Kinn ragen, und dem Fell der Säbelzahnkatze: heller Backenbart an
den Wangen, Nackenmähne um den Hals, kleine runde Katzenohren, Fellflecken an den Flanken, dunkler Aalstrich
und eine dunkle Quaste an der Schwanzspitze.
Eltern-Merkmale:
- Carcharodontosaurus: carcharo_skull hoch und gross mit massiven Brauenwülsten und rauer Nasenleiste, schwerer
  carcharo-Rumpf mit Rückenfirst, kurzer dicker gesenkter Hals, Säulenbeine, Greifarme (grasp3),
  Knochenhöcker neben dem First, Blutrot.
- Sabertooth: zwei lange, leicht nach hinten gebogene Säbelzähne (Wurzel, Klinge, gebogene Spitze),
  Backenbart, Nackenmähne, kleine runde Ohren, lohfarbenes Fell mit dunklen Flecken, Aalstrich,
  Schwanzquaste, cremeweisser Bauch.
Hybrid-Eigenheit: Säbelzähne an einem Theropoden-Schädel (Silhouette: zwei lange Dolche weit unter dem Kinn)
plus Katzen-Mähne an einem Dinosaurier-Hals.
Stärke "Säbelbiss": die Säbelzähne.
Palette: Rost-Lohfarben (Mischung Blutrot + Lohfarben), helles Fell an Mähne und Wangen, dunkelbraune Flecken
und Aalstrich, cremeweisser Bauch, gelbe Augen.
"""
from lib import *
from hybrids._q1_tools import autolod, diet, mod

CARC = mod("Carcharodontosaurus")

PAL = palette(
    (0.76, 0.44, 0.24),            # g  Rost-Lohfarben
    light=(0.93, 0.77, 0.52),      # gl helles Fell: Backenbart, Mähne
    dark=(0.40, 0.20, 0.11),       # gd dunkelbraune Flecken, Aalstrich
    darker=(0.17, 0.08, 0.06),     # gdd Hornbasis, Ohrspitzen, Quaste
    belly=(0.96, 0.91, 0.80),
    belly_dark=(0.68, 0.54, 0.42), # bd Lippen, Knochen-Rauigkeiten
    mouth=(0.84, 0.36, 0.40),
    eye=(1.0, 0.84, 0.20),
)


def sabers(d):
    """Zwei riesige Säbel-Eckzähne vorne im Oberkiefer (Zahnfleisch-Wulst, Klinge, gebogene Mitte, Spitze)."""
    hk = d.head
    for side, s in SIDES:
        x, y = 1.62, 0.25 * s
        hk.box(f"sgum{side}", (0.26, 0.12, 0.1), (x, y, -0.01), "bd", stretch=False)
        hk.box(f"saber{side}", (0.2, 0.08, 0.62), (x, y, -0.33), "w", stretch=False, rot_=pitch(-6), uniform=True)
        hk.box(f"saberm{side}", (0.17, 0.07, 0.44), (x - 0.06, y, -0.82), "w", stretch=False, rot_=pitch(-16),
               uniform=True)
        hk.pyramid(f"sabert{side}", (0.15, 0.07, 0.34), (x - 0.17, y, -1.16), "w", stretch=False,
                   rot_=rot(pitch(-28), flip_down()))


def cat_face(d):
    """Säbelkatzen-Gesicht am Theropoden-Schädel: Backenbart (helle Fellbüschel), kleine runde Ohren."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"ruff{side}", (0.52, 0.14, 0.62), (0.0, 0.36 * s, 0.16), "gl", stretch=False)
        hk.box(f"ruffb{side}", (0.4, 0.12, 0.28), (-0.06, 0.38 * s, -0.22), "b", stretch=False)
        hk.box(f"ruffs{side}", (0.34, 0.03, 0.06), (0.06, 0.44 * s, 0.26), "gd", stretch=False, lod=LOD_DETAIL)
        hk.box(f"ear{side}", (0.16, 0.2, 0.2), (0.02, 0.24 * s, 0.86), "g", stretch=False)
        hk.box(f"earin{side}", (0.03, 0.12, 0.12), (0.1, 0.24 * s, 0.85), "p", stretch=False, lod=LOD_DETAIL)
        hk.box(f"eartip{side}", (0.17, 0.21, 0.04), (0.02, 0.24 * s, 0.97), "gdd", stretch=False)


def neck_mane(d):
    """Säbelkatzen-Nackenmähne: helle Fellkragen seitlich am Hals, dunkler Mähnenkamm oben, Kehlfell."""
    for i, u in enumerate((0.3, 0.75)):
        q = along(d, "neck", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        w, h = q["w"], q["h"]
        for side, s in SIDES:
            d.box(f"mane{i}{side}", (0.5, 0.12, h * 1.15), (0, s * (w / 2 + 0.05), 0.06), "gl", q["joint"],
                  frame=fr)
        d.box(f"manetop{i}", (0.5, w * 0.7, 0.16), (0, 0, h / 2 + 0.07), "gl", q["joint"], frame=fr)
        d.box(f"manec{i}", (0.46, 0.16, 0.08), (0, 0, h / 2 + 0.17), "gd", q["joint"], frame=fr)
        d.box(f"bib{i}", (0.5, w * 0.7, 0.2), (0, 0, -h / 2 - 0.06), "b", q["joint"], frame=fr)
    q = along(d, "body", 0.94)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"shruff{side}", (0.42, 0.1, q["h"] * 0.9), (0, s * (q["w"] / 2 + 0.04), 0.1), "gl", q["joint"],
              frame=fr)


def cat_spots(d):
    """Dunkle Fellflecken an den Flanken (wie Sabertooth), seitlich gespiegelt."""
    pts = [("body", 0.15, 0.2), ("body", 0.35, -0.15), ("body", 0.55, 0.22), ("body", 0.75, -0.1),
           ("tail", 0.92, 0.1), ("tail", 0.8, -0.18), ("tail", 0.66, 0.12)]
    for i, (kind, u, z) in enumerate(pts):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"cspot{i}{side}", (0.26, 0.03, 0.18), (0, s * (q["w"] / 2 + 0.012), q["h"] * z), "gd",
                  q["joint"], frame=fr, lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)


def tail_tuft(d):
    """Dunkle Quaste an der Schwanzspitze (Säbelkatze)."""
    q = along(d, "tail", 0.05)
    d.box("tuft", (0.36, q["w"] + 0.14, q["h"] + 0.16), vadd(q["pos"], (0.02, 0, 0)), "gdd", q["joint"],
          rot=pitch(q["a"]))


RECIPE = dict(
    id="Carcharosaber",
    plan="BigTheropod",
    base_scale=1.15,
    palette=PAL,
    # schwerer Carcharodontosaurus-Rumpf mit Rückenfirst (= Aalstrich), kurzer dicker gesenkter Hals
    spine=spine_preset("carcharo", n_neck=1, neck_len=0.8, neck_angle=18, neck_w=1.04, neck_end=0.94,
                       back_z=2.3, body_len=2.6, body_w=1.3, body_h=1.5, body_arch=0.1, tail_len=4.3,
                       tail_base=0.98, tail_end=0.15, tail_lift=0.3, tail_bend=1.3, stripes_on=()),
    head=C(carcharo_skull, scale=1.2, snout=0.95, height=1.25, width=1.08, tilt=-8, jaw_open=24, tooth_len=1.25),
    limbs=[
        C(arms, style="grasp3", length=0.78, thick=1.2, claw_len=1.2),
        C(biped_legs, style="pillar", stride=(20, -12), foot="claw", toes=3, dew=True, thick=1.05, scale=1.12,
          foot_len=1.12),
    ],
    features=[],
    extras=[CARC.heavy_brows, sabers, cat_face, neck_mane, cat_spots, tail_tuft, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
