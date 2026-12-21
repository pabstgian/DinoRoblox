"""Euoplocurus – Hybrid aus Euoplocephalus und Doedicurus (Stärke: Keulenschwanz, sehr hohe Verteidigung).
Bauplan Armored.

Konzept: "Panzer-Morgenstern". Unter einer hohen, geschlossenen Glyptodonten-Kuppel steckt ein Ankylosaurier:
Vorne schaut der breite, gepanzerte Euoplocephalus-Kopf mit Augenlid-Platten und Wangenhörnern heraus, die
Kuppel ist statt mit Rosetten mit Reihen spitzer Ankylosaurier-Knubbel besetzt, und hinten kommt der lange
Ankylosaurier-Schwanz mit Knochenringen heraus, der in einer Knochenkeule MIT Morgenstern-Stacheln endet.

Eltern-Merkmale:
- Euoplocephalus: breiter, gepanzerter Schädel mit Augenlid-Platten, Schädel- und Wangenhörner, Reihen
  kleiner Knubbel-Platten, Seitenstacheln, langer Schwanz mit breiter Knochenkeule, Khaki mit Olivgrün,
  rote Augen.
- Doedicurus: hohe, runde Kuppel wie eine umgedrehte Schüssel (gestufte Schichten, dunkler Saum fast bis zum
  Boden), gepanzerte Schwanzringe, Morgenstern-Stacheln am Schwanzende, kurze dicke Säulenbeine.
Hybrid-Eigenheit: Kuppel + Knubbel-Reihen + Seitenstacheln am Saum (Igel-Schüssel), langer Ring-Schwanz mit
Keule UND Morgenstern (Stachelkeule) – keins der Eltern hat beides.
Stärke: Keulenschwanz-Schlag, sehr hohe Verteidigung.
Palette: Khaki-Sand (Mischung aus Euoplocephalus und Doedicurus), olivgrüne Ringe und Knubbel-Platten,
knochenhelle Stacheln, dunkler Saum, rote Euoplocephalus-Augen.
"""
from lib import *
from hybrids._q5_tools import autolod, diet, mod

EU = mod("Euoplocephalus")
DO = mod("Doedicurus")

PAL = palette(
    (0.62, 0.54, 0.34),            # g  Khaki-Sand
    light=(0.78, 0.70, 0.50),
    dark=(0.36, 0.44, 0.27),       # gd Olivgrün (Euoplocephalus): Ringe, Knubbel-Platten
    darker=(0.17, 0.19, 0.12),     # gdd dunkler Saum, Lidplatten
    belly=(0.92, 0.88, 0.74),      # b  Knochen: Morgenstern-Stacheln, Kehle
    belly_dark=(0.80, 0.72, 0.52), # bd Knubbel-Spitzen, Lippen
    mouth=(0.76, 0.44, 0.44),
    eye=(0.92, 0.32, 0.18),
)

CX, L = -0.05, 3.1                  # Kuppel: Mitte X, Länge


def dome(d):
    """Glyptodonten-Kuppel: gestufte Schichten (je Langblock + breiterer Kurzblock), dunkler Saum, Ausschnitte."""
    j = "Body"
    layers = ((L - 0.1, 2.2, 0.66, 0.8, "g"), (L, 2.28, 0.5, 1.33, "g"), (L - 0.25, 2.06, 0.36, 1.75, "gd"),
              (L - 0.6, 1.8, 0.3, 2.07, "g"), (L - 1.05, 1.44, 0.24, 2.32, "gd"), (L - 1.7, 0.96, 0.16, 2.5, "gl"))
    for k, (lx, wy, hz, z, role) in enumerate(layers):
        d.box(f"shell{k}", (lx, wy * 0.86, hz), (CX, 0, z), role, j)
        d.box(f"shellw{k}", (lx * 0.86, wy, hz * 0.98), (CX, 0, z), role, j)
    d.box("rim", (L - 0.05, 2.0, 0.12), (CX, 0, 0.5), "gdd", j)
    d.box("rimw", (L * 0.86 - 0.05, 2.26, 0.12), (CX, 0, 0.5), "gdd", j)
    d.box("collar", (0.1, 1.2, 0.55), (CX + L / 2, 0, 0.95), "gdd", j)
    d.box("tailrim", (0.1, 0.9, 0.45), (CX - L / 2, 0, 1.0), "gdd", j)


def dome_knobs(d):
    """Euoplocephalus-Knubbel in Reihen über die Kuppel: Platte (gd) + Pyramide (bd), dazu Saum-Stacheln."""
    j = "Body"
    rows = (  # (z, y, Normale (y, z), n, x-Spanne)
        (1.33, 1.15, (1.0, 0.0), 5, 2.4),
        (1.94, 0.95, (0.7, 0.7), 4, 2.0),
    )
    for r, (z, y, (ny, nz), n, span) in enumerate(rows):
        for i in range(n):
            x = CX - span / 2 + span * i / (n - 1)
            for sd, s in SIDES:
                dirv = (0.0, s * ny, nz)
                rr = rot_to_dir(dirv)
                pos = (x, s * y, z)
                d.add(f"kpl{r}{i}{sd}", "box", (0.34, 0.34, 0.06), pos, rr, "gd", j,
                      LOD_DETAIL if (i + r) % 2 else LOD_CORE)
                d.spike(f"knb{r}{i}{sd}", 0.2, 0.24, pos, dirv, "bd", j)
    for i in range(3):
        x = CX - 0.5 + 0.5 * i
        d.box(f"kplt{i}", (0.34, 0.34, 0.06), (x, 0, 2.6), "gd", j)
        d.spike(f"knbt{i}", 0.22, 0.28, (x, 0, 2.6), (0, 0, 1), "bd", j)
    # Seitenstacheln am Saum (Euoplocephalus), nach aussen-unten
    for i, x in enumerate((-1.25, -0.35, 0.55, 1.3)):
        for sd, s in SIDES:
            d.spike(f"rsp{i}{sd}", 0.18, 0.5, (x, s * 1.12, 0.62), (-0.25, s * 1.0, -0.15), "b", j)


def tail_mace(d):
    """Morgenstern-Stacheln (Doedicurus) auf der Ankylosaurier-Keule (Euoplocephalus)."""
    DO.mace(d)


RECIPE = dict(
    id="Euoplocurus",
    plan="Armored",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-4.75, 0.98), (-4.1, 1.0), (-3.45, 1.03), (-2.8, 1.06), (-2.15, 1.1),      # langer Schwanz
                 (-1.45, 1.2), (-0.5, 1.32), (0.5, 1.32), (1.3, 1.15),                       # Rumpf (in der Kuppel)
                 (1.75, 0.98)],                                                            # Hals
            wh=[(0.26, 0.26), (0.32, 0.32), (0.38, 0.38), (0.45, 0.45), (0.52, 0.52),
                (1.6, 1.2), (1.8, 1.3), (1.6, 1.2),
                (0.78, 0.74)],
            n_tail=5, n_body=3, n_neck=1),
        tail_joints=3, belly_from=5, hip_u=0.2, shoulder_u=0.85, stripes_on=(), scales_on=(), muscles_on=(),
        top_stripe=True,
    ),
    # Euoplocephalus-Kopf: breit, gepanzert
    head=C(beak_head, scale=0.8, width=1.25, height=1.0, snout=0.9, tilt=-12, jaw_open=6),
    limbs=[
        C(quad_legs, stride=8,
          hip=(-0.95, 0.68, 0.95), shoulder=(0.95, 0.68, 0.95),
          hind=dict(scale=0.64, thick=1.8, thigh=0.95, shin=0.9, meta=0.5, knee=-18, ankle=22, foot="pillar", toes=3,
                    roles=dict(main="gd", dark="gdd")),
          front=dict(scale=0.62, thick=1.7, thigh=0.95, shin=0.9, meta=0.5, knee=14, ankle=-10, foot="hoof",
                     toes=3, roles=dict(main="gd", dark="gdd"))),
    ],
    features=[
        C(club_tail, size=0.7, role="gd", knob_role="bd", handle=False),
        C(horns, where="skull", length=0.45, base=0.16, segs=1, up=-5, out=75, curve=0, role="gdd", tip_role="bd"),
        C(horns, where="cheek", length=0.3, base=0.13, segs=1, up=-30, out=75, curve=0, role="gdd", tip_role="bd"),
    ],
    extras=[dome, dome_knobs, EU.skull_armor, DO.tail_rings, tail_mace, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
