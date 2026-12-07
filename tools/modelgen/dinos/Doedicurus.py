"""Doedicurus clavicaudatus – Riesengürteltier / Glyptodont (Pleistozän, ca. 2 Mio. bis 11 000 Jahre, Südamerika).

Formmerkmale (Silhouette sofort lesbar):
- hoher, geschlossener Kuppelpanzer wie eine umgedrehte Schüssel, reicht fast bis zum Boden; Rosetten-
  Platten (helle Mitte, dunkler Rand) in Reihen, dunkler Panzersaum unten
- kurzer, gepanzerter Schwanz aus Knochenringen, am Ende eine schwere Keule mit grossen Stacheln (Morgenstern)
- kleiner, tiefer Kopf mit Knochenkappe (Kopfschild) und tiefem Unterkiefer, schaut vorne unter dem Panzer hervor
- kurze, dicke Säulenbeine, nur unter dem Panzersaum sichtbar, Vorderfüsse mit Grabkrallen
Unterscheidung: kein Fell, keine Hörner – einziges Panzertier im Eiszeit-Portal; im Gegensatz zu Ankylosaurus
eine hohe runde Kuppel statt flachem Rücken und eine Stachel-Keule statt Knochenkeule.
Bauplan Armored (Panzer-Vierbeiner mit Keulenschwanz).
"""
from lib import *


PAL = palette(
    (0.56, 0.45, 0.30),          # g  sandbrauner Panzer
    light=(0.72, 0.62, 0.45),    # gl helle Rosetten-Mitten
    dark=(0.38, 0.29, 0.19),     # gd Plattenränder, Schwanzringe
    darker=(0.23, 0.17, 0.11),   # gdd Panzersaum, Kopfkappe
    belly=(0.86, 0.80, 0.66),    # b  Knochen (Keulenstacheln, Kehle)
    belly_dark=(0.64, 0.56, 0.43),
    mouth=(0.76, 0.44, 0.44),
    eye=(0.30, 0.20, 0.12),
)

SHELL = (-0.05, 3.1)      # Mitte X, Länge


def glypto_head(d, scale=1.0, tilt=-15.0, jaw_open=6.0):
    """Kleiner, tiefer Kopf mit Knochenkappe, stumpfer Schnauze und tiefem Unterkiefer."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, at_offset=(0.0, 0.0, -0.1),
                 head_pivot=(0.0, 0.0, 0.1))
    hk.box("cran", (0.62, 0.62, 0.55), (0.15, 0, 0.3), "g")
    hk.box("cap", (0.58, 0.6, 0.12), (0.2, 0, 0.62), "gdd")
    for k, (x, y) in enumerate(((0.05, 0.15), (0.05, -0.15), (0.33, 0.15), (0.33, -0.15))):
        hk.box(f"capp{k}", (0.2, 0.2, 0.05), (x, y, 0.7), "gl", lod=LOD_DETAIL)
    hk.box("snout", (0.42, 0.52, 0.5), (0.62, 0, 0.27), "g")
    hk.box("nose", (0.1, 0.42, 0.26), (0.86, 0, 0.36), "gdd")
    hk.box("roof", (0.6, 0.4, 0.05), (0.52, 0, 0.0), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.32, 0.38, 0.32, size=0.55)
        hk.box(f"ear{side}", (0.12, 0.08, 0.14), (-0.06, 0.3 * s, 0.56), "gd")
        hk.box(f"nos{side}", (0.05, 0.06, 0.07), (0.92, 0.12 * s, 0.4), "k")
        hk.box(f"lip{side}", (0.55, 0.04, 0.05), (0.55, 0.25 * s, 0.02), "bd")
        hk.box(f"cheek{side}", (0.34, 0.06, 0.24), (0.1, 0.32 * s, 0.14), "gd")
    hk.box("jaw", (0.72, 0.46, 0.2), (0.45, 0, -0.08), "g", jaw=True)
    hk.box("jawdeep", (0.32, 0.42, 0.24), (0.25, 0, -0.28), "gd", jaw=True)   # tiefer Unterkiefer-Ast
    hk.box("jawin", (0.6, 0.36, 0.04), (0.48, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.4, 0.2, 0.05), (0.48, 0, 0.035), "p", jaw=True)
    hk.box("jlipf", (0.08, 0.4, 0.07), (0.8, 0, -0.01), "bd", jaw=True)
    hk.box("throat", (0.4, 0.44, 0.3), (-0.05, 0, -0.14), "b", j=hk.parent)
    hk.set_anchor("skull_top", (0.2, 0, 0.7))
    return hk


def carapace(d):
    """Kuppelpanzer: gestufte Schichten mit abgeschrägten Ecken (von oben fast oval), abwechselnd helle und dunkle
    Panzerringe, dunkler Saum, dicht gepackte Rosetten-Platten an den Flanken, helle Scheitelplatten."""
    cx, L = SHELL
    j = "Body"
    # (Länge, Breite, Höhe, Mitte Z, Rolle) – je Schicht ein Langblock + ein breiterer, kürzerer Block (Ecken rund)
    layers = ((L - 0.1, 2.2, 0.66, 0.8, "g"), (L, 2.28, 0.5, 1.33, "g"), (L - 0.25, 2.06, 0.36, 1.75, "gd"),
              (L - 0.6, 1.8, 0.3, 2.07, "g"), (L - 1.05, 1.44, 0.24, 2.32, "gd"), (L - 1.7, 0.96, 0.16, 2.5, "g"))
    for k, (lx, wy, hz, z, role) in enumerate(layers):
        d.box(f"shell{k}", (lx, wy * 0.86, hz), (cx, 0, z), role, j)
        d.box(f"shellw{k}", (lx * 0.86, wy, hz * 0.98), (cx, 0, z), role, j)
    d.box("rim", (L - 0.05, 2.0, 0.12), (cx, 0, 0.5), "gdd", j)
    d.box("rimw", (L * 0.86 - 0.05, 2.26, 0.12), (cx, 0, 0.5), "gdd", j)
    # Nackenausschnitt vorne und Schwanzausschnitt hinten (dunkle Kanten)
    d.box("collar", (0.1, 1.2, 0.55), (cx + L / 2, 0, 0.95), "gdd", j)
    d.box("tailrim", (0.1, 0.9, 0.45), (cx - L / 2, 0, 1.0), "gdd", j)
    # Rosetten-Platten: 3 versetzte Reihen dicht an dicht auf den Flanken
    rows = ((0.7, 1.105, 0.0), (1.0, 1.105, 0.5), (1.38, 1.145, 0.0))
    n = 6
    span = L * 0.86 - 0.45
    for r, (z, y, off) in enumerate(rows):
        for i in range(n - (1 if off else 0)):
            x = cx - span / 2 + span * (i + off) / (n - 1)
            for side, s in SIDES:
                d.box(f"ros{r}{i}{side}", (0.4, 0.05, 0.27), (x, s * y, z), "gd", j)
                d.box(f"rosc{r}{i}{side}", (0.18, 0.06, 0.12), (x, s * (y + 0.01), z), "gl", j, lod=LOD_DETAIL)
    for i in range(3):
        d.box(f"crown{i}", (0.34, 0.34, 0.06), (cx - 0.42 + 0.42 * i, 0, 2.6), "gl", j)


def tail_rings(d):
    """Gepanzerter Schwanz: Knochenringe je Segment mit dunklem Rand."""
    for sg in d.spine.of("tail"):
        f = sg.frame
        d.box(f"ring{sg.idx}", (sg.L * 0.5, sg.w + 0.12, sg.h + 0.12), (sg.L * 0.15, 0, 0), "gd", sg.joint, frame=f)
        d.box(f"ringe{sg.idx}", (0.06, sg.w + 0.16, sg.h + 0.16), (sg.L * 0.42, 0, 0), "gdd", sg.joint, frame=f,
              lod=LOD_DETAIL)


def mace(d):
    """Morgenstern-Keule: grosse Knochenstacheln oben und seitlich an der Schwanzkeule."""
    q = along(d, "tail", 0.05)
    j = d.spine.last_tail_joint
    fr = Frame(q["pos"], pitch(q["a"]))
    spikes = (((0.15, 0.0, 0.32), (0.2, 0, 1)), ((-0.25, 0.0, 0.3), (-0.2, 0, 1)),
              ((0.1, 0.5, 0.1), (0.3, 1, 0.5)), ((-0.25, 0.5, 0.05), (-0.3, 1, 0.3)),
              ((0.1, -0.5, 0.1), (0.3, -1, 0.5)), ((-0.25, -0.5, 0.05), (-0.3, -1, 0.3)),
              ((-0.6, 0.0, 0.05), (-1, 0, 0.2)))
    for k, (pos, dirv) in enumerate(spikes):
        d.spike(f"mspk{k}", 0.16, 0.45, pos, dirv, "b", j, frame=fr)
        d.box(f"mspb{k}", (0.2, 0.2, 0.08), pos, "bd", j, frame=fr, lod=LOD_DETAIL)
        d.spike(f"mspt{k}", 0.06, 0.12, tuple(p + 0.42 * v / max(1e-6, (sum(c * c for c in dirv)) ** 0.5)
                                              for p, v in zip(pos, dirv)), dirv, "w", j, frame=fr, lod=LOD_DETAIL)


RECIPE = dict(
    id="Doedicurus",
    plan="Armored",
    base_scale=0.95,             # ca. 3,6 m lang, 1,5 m hoch – Panzer-Klotz etwas kleiner als der Rex
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-3.05, 1.02), (-2.72, 1.04), (-2.4, 1.07), (-2.06, 1.1), (-1.72, 1.14),  # kurzer Schwanz
                 (-1.4, 1.2), (-0.5, 1.32), (0.5, 1.32), (1.3, 1.15),                      # Rumpf (im Panzer)
                 (1.72, 0.92)],                                                          # Hals
            wh=[(0.3, 0.3), (0.34, 0.34), (0.4, 0.4), (0.46, 0.46), (0.52, 0.52),
                (1.6, 1.2), (1.8, 1.3), (1.6, 1.2),
                (0.72, 0.7)],
            n_tail=5, n_body=3, n_neck=1),
        tail_joints=3, belly_from=5, hip_u=0.2, shoulder_u=0.85, stripes_on=(), scales_on=(), muscles_on=(),
        top_stripe=True,
    ),
    head=C(glypto_head, scale=0.85, tilt=-14, jaw_open=6),
    limbs=[
        C(quad_legs, stride=8,
          hip=(-0.95, 0.68, 0.95), shoulder=(0.95, 0.68, 0.95),
          hind=dict(scale=0.58, thick=1.9, thigh=0.95, shin=0.9, meta=0.5, knee=-18, ankle=22, foot="pillar", toes=3,
                    roles=dict(main="gd", dark="gdd")),
          front=dict(scale=0.58, thick=1.75, thigh=0.95, shin=0.9, meta=0.5, knee=14, ankle=-10, foot="claw", toes=3,
                     dew=False, roles=dict(main="gd", dark="gdd"))),
    ],
    features=[C(club_tail, size=0.75, role="g", knob_role="gd", handle=False)],
    extras=[carapace, tail_rings, mace],
)


def build():
    return assemble(RECIPE)
