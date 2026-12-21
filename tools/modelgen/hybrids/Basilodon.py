"""Basilodon – Hybrid aus Basilosaurus und Megalodon (Secret, Stärke: Meeres-Titan, heilt sich in Wasser-Arenen).
Bauplan MarineReptile.

Konzept: "Hai-Seeschlange". Vorne ein massiger Megalodon-Haikörper mit dem riesigen Haikopf, Kiemenspalten,
der grossen Sichel-Rückenflosse und den Sichel-Brustflossen; nach hinten verjüngt sich der Leib zum extrem
langen, wogenden Urwal-Aalkörper, der in der waagrechten Walfluke endet. Von der Seite: dicker Hai-Bug,
dünner langer Wal-Schwanz.

Eltern-Merkmale:
- Basilosaurus: extrem langer aalartiger Körper in sanfter senkrechter Welle, WAAGRECHTE Schwanzfluke,
  winzige Hinterbeinchen mit Zehen am Becken, helle Flecken auf dem Rücken, cremeweisse untere Flanken,
  Nasenöffnung (Blasloch) mitten auf der Schnauze.
- Megalodon: Haikopf mit stumpfer Kegelschnauze und Maul unten voller Dreieckszähne (2 Reihen), 5
  Kiemenspalten, grosse dreieckige Rückenflosse mit schwarzer Spitze, Sichel-Brustflossen, Spindel-Rumpf,
  scharfe Gegenschattierung mit dunklem Sattel, Kampfnarben, eisblaue Augen.
Hybrid-Eigenheit: Hai-Bug auf Wal-Schlangenleib; statt des Walkiels trägt der lange Schwanz eine Reihe
kleiner Hai-Flösschen (Sägekamm) bis zur Fluke, die Flukenspitzen sind schwarz wie Haiflossen.
Stärke: Meeres-Titan (heilt in Wasser-Arenen) – gross und lang, Base-Scale wie Basilosaurus.
Palette: Schiefer-Graubraun (Mischung Walhaut/Hai-Rücken), dunkler Sattel, weisser Bauch, schwarze
Flossenspitzen, helle Walflecken, eisblaue Augen.
"""
import math

from lib import *
from hybrids._q3_tools import mod, autolod, budget

BASILO = mod("Basilosaurus")
MEGA = mod("Megalodon")


def _path():
    """Basilosaurus-Welle hinten, vorne zum Hai-Spindelrumpf aufgedickt, Kiemen-Segment als Hals."""
    n_tail, n_body, n_neck = 6, 4, 1
    xs = [-6.9 + 5.1 * i / n_tail for i in range(n_tail)] + [-1.8 + 3.9 * i / n_body for i in range(n_body + 1)]
    xs.append(2.95)
    pts = []
    for x in xs:
        t = (x + 6.9) / 9.85
        amp = 0.22 * max(0.0, 1 - t) ** 1.3
        pts.append((round(x, 3), round(1.15 + amp * math.sin(t * 2.6 * math.pi) + 0.06 * t, 3)))
    wh = [(0.22, 0.22), (0.32, 0.34), (0.44, 0.46), (0.58, 0.6), (0.72, 0.76), (0.86, 0.92),
          (1.0, 1.06), (1.18, 1.3), (1.34, 1.5), (1.3, 1.44),
          (1.12, 1.2)]
    return dict(pts=pts, wh=wh, n_tail=n_tail, n_body=n_body, n_neck=n_neck)


def shark_bow(d):
    """Hai-Spindel an den vorderen 2 Rumpfsegmenten (Megalodon): breiterer flacher + höherer schmaler Block."""
    for sg in d.spine.of("body")[2:]:
        d.box(f"spw{sg.idx}", (sg.L * 0.88, sg.w + 0.12, sg.h * 0.6), (0, 0, -0.04), "g", sg.joint, frame=sg.frame)
        d.box(f"sph{sg.idx}", (sg.L * 0.88, sg.w * 0.62, sg.h + 0.12), (0, 0, 0.0), "g", sg.joint, frame=sg.frame)


def countershade(d):
    """Weisse untere Flanken (beide Eltern), dunkler Hai-Sattel oben am Bug und Hals."""
    bow = {sg.idx for sg in d.spine.of("body")[2:]}
    for kind in ("tail", "body", "neck"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 2:
                continue
            off = 0.065 if sg.idx in bow else 0.006
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.4), (0, s * (sg.w / 2 + off), -sg.h * 0.22),
                      "b", sg.joint, frame=sg.frame)
                if sg.idx in bow or kind == "neck":
                    d.box(f"cape{sg.idx}{side}", (sg.L * 0.9, 0.04, sg.h * 0.2),
                          (0, s * (sg.w / 2 + off + 0.006), sg.h * 0.3), "gd", sg.joint, frame=sg.frame)


def blowhole(d):
    """Wal-Nasenöffnung oben auf der Hai-Schnauze (Basilosaurus) + kleiner Wulst."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"blow{side}", (0.2, 0.07, 0.05), (1.3, 0.12 * s, 0.98), "k")
    hk.box("blowridge", (0.35, 0.34, 0.06), (1.22, 0, 0.95), "gd", lod=LOD_DETAIL)


def tail_finlets(d):
    """Hybrid: Reihe kleiner Hai-Flösschen auf dem langen Walschwanz (statt Basilosaurus-Kiel), schwarze Spitzen."""
    for k, u in enumerate((0.2, 0.4, 0.6, 0.8)):
        q = along(d, "tail", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        hgt = 0.2 + 0.16 * u
        d.wedge(f"finlet{k}", (0.42 + 0.2 * u, 0.07, hgt), (0.0, 0, q["h"] / 2 + hgt / 2 - 0.02), "gd", q["joint"],
                frame=fr)
        d.spike(f"finlett{k}", 0.07, 0.14 + 0.08 * u, fr.p((-0.2 - 0.1 * u, 0, q["h"] / 2 + hgt - 0.04)),
                fr.dir((-0.8, 0, 0.6)), "gdd", q["joint"], lod=LOD_DETAIL)


def fin_tips(d):
    """Schwarze Spitzen an den Sichel-Brustflossen (Megalodon)."""
    for side, s in SIDES:
        jn = f"FlipperFront{side}"
        A = d.joints[jn].pivot
        fr = Frame(A, rot(yaw(30 * s), roll(-34 * s)))
        d.box(f"fintip{side}", (0.3, 0.26, 0.08), (-0.22, s * 1.42, 0), "gdd", jn, frame=fr)


def fluke_tips(d):
    """Flukenspitzen und Flukenkante schwarz wie Hai-Flossenspitzen."""
    for p in d.parts:
        if p.name.startswith("fluketip"):
            p.role = "gdd"
        if p.name.startswith("fluke") and p.name[-2:-1] in "LR" and p.name.endswith("2"):
            p.role = "gd"


def scars(d):
    """Helle Kampfnarben auf dem Hai-Bug (Megalodon, Secret-Detail)."""
    bow = d.spine.of("body")[2:]
    for k, (sg, fx, fz, ang, side) in enumerate(((bow[0], 0.1, 0.18, 25, "L"), (bow[1], -0.15, 0.1, -20, "R"))):
        s = 1 if side == "L" else -1
        d.box(f"scar{k}{side}", (0.5, 0.03, 0.04), (sg.L * fx, s * (sg.w / 2 + 0.07), sg.h * fz), "bd", sg.joint,
              frame=sg.frame, rot=pitch(ang))


PAL = palette(
    (0.42, 0.44, 0.47),            # g  Schiefer-Graubraun (Walhaut + Hai-Rücken)
    light=(0.66, 0.68, 0.66),      # gl helle Walflecken
    dark=(0.24, 0.26, 0.31),       # gd dunkler Hai-Sattel, Flösschen
    darker=(0.07, 0.08, 0.10),     # gdd schwarze Flossenspitzen, Kiemen
    belly=(0.95, 0.94, 0.90),      # b  weisser Bauch
    belly_dark=(0.80, 0.79, 0.76), # bd Lippen, Narben
    mouth=(0.80, 0.34, 0.40),
    eye=(0.45, 0.82, 0.96),        # am eisblaues Hai-Auge
)

RECIPE = dict(
    id="Basilodon",
    plan="MarineReptile",
    base_scale=1.2,
    palette=PAL,
    spine=dict(path=_path(), tail_joints=4, belly_from=2, hip_u=0.05, shoulder_u=0.86,
               stripes_on=(), scales_on=(), muscles_on=()),
    head=C(MEGA.shark_head, scale=0.74, jaw_open=24),
    limbs=[C(flippers, front=dict(length=1.5, width=0.74, sweep=30, droop=34))],
    features=[
        C(spots, kinds=("tail", "body"), n=8, size=0.18, role="gl", seed=4, u_from=0.05, u_to=0.7),
    ],
    extras=[shark_bow, countershade, MEGA.gills, MEGA.first_dorsal, BASILO.flukes, fluke_tips, BASILO.hind_legs,
            tail_finlets, fin_tips, blowhole, scars, budget(246), autolod(156)],
)


def build():
    return assemble(RECIPE)
