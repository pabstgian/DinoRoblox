"""Megalodon (Otodus megalodon) – Riesenhai, Miozän bis Pliozän (ca. 23–3,6 Mio. Jahre), bis 15–18 m lang.
Secret-Tier, darum prächtig: dunkler Graphit-Rücken mit scharfer weisser Gegenschattierung, schwarze
Flossenspitzen, helle Kampfnarben, eisblaue Augen.

Formmerkmale (Hai, kein Reptil):
- kurze, stumpfe Kegelschnauze, die über das Maul ragt; Maul UNTEN und weit offen, mehrere Reihen breiter
  dreieckiger Zähne (vordere Reihe gross, dahinter eine zweite Reihe kleiner und steiler)
- 5 senkrechte Kiemenspalten je Seite hinter dem Kopf
- grosse dreieckige erste Rückenflosse, kleine zweite Rückenflosse und Afterflosse am Schwanzstiel
- heterozerke Haischwanzflosse: OBERER Lappen deutlich grösser (Mosasaurus: unterer grösser,
  Ichthyosaurus: symmetrischer Halbmond), seitliche Schwanzkiele am Schwanzstiel
- grosse sichelförmige Brustflossen (FlipperFront), kleine Bauchflossen (FlipperBack)
- spindelförmiger, sehr massiger Rumpf
Unterscheidung: Ichthyosaurus hat Nadelschnauze + Riesenauge, Mosasaurus/Liopleurodon/Kronosaurus haben
Echsen-/Krokodilschädel mit Maul vorne und keine Kiemen. Bauplan MarineReptile.
"""
from lib import *
from lib.core import mmul

SQ2 = 2 ** 0.5


# ---------------------------------------------------------------- Kopf
def shark_head(d, scale=1.0, jaw_open=26.0, tilt=0.0):
    """Hai-Kopf: hoher Kegel-Schädel, stumpfe überhängende Schnauze, Maul unten mit 2 Zahnreihen oben und unten,
    kleine Augen weit vorne, Nasenlöcher unter der Schnauze, Lorenzini-Poren."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, at_offset=(-0.15, 0.0, -0.42),
                 head_pivot=(0.1, 0.0, 0.42))
    # Schädel / Schnauzen-Kegel (oben)
    hk.box("cran", (1.0, 1.24, 1.08), (0.3, 0, 0.44), "g")
    hk.box("crantop", (0.9, 0.8, 0.08), (0.3, 0, 1.0), "gd")
    hk.box("snout", (0.85, 1.02, 0.86), (1.1, 0, 0.5), "g")
    hk.box("snouttop", (0.8, 0.6, 0.07), (1.1, 0, 0.95), "gd")
    hk.box("snout2", (0.5, 0.78, 0.66), (1.65, 0, 0.56), "g")
    hk.box("snout3", (0.24, 0.5, 0.46), (2.0, 0, 0.58), "g")
    hk.box("snoutbot", (1.1, 0.74, 0.08), (1.5, 0, 0.24), "b")       # helle Schnauzen-Unterseite
    hk.box("roof", (1.25, 0.86, 0.05), (0.75, 0, 0.08), "p")          # Gaumen
    hk.box("gum", (1.2, 0.92, 0.06), (0.8, 0, 0.13), "pd")
    for side, s in SIDES:
        eye(hk, side, s, 1.28, 0.66, 0.43, size=0.75)
        hk.box(f"nos{side}", (0.16, 0.12, 0.05), (1.85, 0.2 * s, 0.32), "k", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.7, 0.05, 0.42), (0.3, 0.63 * s, 0.3), "b", stretch=False)
        hk.box(f"lip{side}", (1.15, 0.05, 0.07), (0.78, 0.49 * s, 0.12), "bd")
        for k, (x, z) in enumerate(((1.62, 0.5), (1.78, 0.62), (1.5, 0.66))):
            hk.box(f"pore{side}{k}", (0.05, 0.03, 0.05), (x, 0.395 * s, z), "k", lod=LOD_DETAIL)
        # obere Zahnreihe 1 (gross, breit dreieckig) entlang der Maulseite
        for t in range(5):
            x = 0.32 + 1.05 * t / 4
            tooth(hk, f"ut{side}{t}", x, 0.41 * s, 0.11, 0.24 - 0.02 * abs(t - 2), r=0.1, down=True,
                  tilt=(-6, 4, -3, 5, -4)[t])
        # obere Zahnreihe 2 (kleiner, weiter innen)
        for t in range(3):
            x = 0.45 + 0.7 * t / 2
            tooth(hk, f"ut2{side}{t}", x, 0.3 * s, 0.11, 0.14, r=0.07, down=True)
    # Front-Zähne vorne quer
    for t in range(4):
        tooth(hk, f"utf{t}", 1.42, -0.27 + 0.18 * t, 0.11, (0.22, 0.26, 0.26, 0.22)[t], r=0.1, down=True)
    # Unterkiefer
    hk.box("jaw", (1.45, 1.0, 0.3), (0.72, 0, -0.16), "g", jaw=True)
    hk.box("jawbot", (1.35, 0.86, 0.06), (0.7, 0, -0.33), "b", jaw=True)
    hk.box("jawin", (1.3, 0.8, 0.04), (0.74, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (0.8, 0.5, 0.07), (0.6, 0, 0.04), "p", jaw=True)
    hk.box("chin", (0.3, 0.7, 0.26), (1.45, 0, -0.14), "b", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.3, 0.05, 0.06), (0.75, 0.47 * s, 0.0), "bd", jaw=True)
        for t in range(4):
            x = 0.4 + 0.95 * t / 3
            tooth(hk, f"lt{side}{t}", x, 0.38 * s, 0.0, 0.2, r=0.085, down=False, tilt=(5, -4, 3, -5)[t], jaw=True)
        for t in range(2):
            tooth(hk, f"lt2{side}{t}", 0.55 + 0.5 * t, 0.27 * s, 0.0, 0.12, r=0.06, down=False, jaw=True)
    for t in range(3):
        tooth(hk, f"ltf{t}", 1.5, -0.2 + 0.2 * t, 0.0, 0.2, r=0.09, down=False, jaw=True)
    hk.box("throat", (0.8, 1.0, 0.36), (-0.2, 0, -0.1), "b", j=hk.parent, stretch=False)
    hk.set_anchor("nose", (2.05, 0, 0.75))
    hk.set_anchor("skull_top", (0.3, 0, 1.05))
    hk.set_anchor("skull_back", (-0.2, 0, 0.8))
    hk.set_anchor("snout_top", (1.1, 0, 0.98))
    for side, s in SIDES:
        hk.set_anchor(f"brow_{side}", (1.2, 0.42 * s, 0.85))
        hk.set_anchor(f"cheek_{side}", (0.3, 0.63 * s, 0.3))
    hk.local["jaw_tip"] = (1.55, 0, -0.1)
    hk.anchors["jaw_tip"] = hk.p(hk.local["jaw_tip"], jaw=True)
    return hk


# ---------------------------------------------------------------- Körper
def gills(d):
    """5 senkrechte Kiemenspalten je Seite auf dem Kiemen-Segment (Hals) + Kiemenbogen dazwischen."""
    sg = d.spine.of("neck")[0]
    for side, s in SIDES:
        for k in range(5):
            lx = -sg.L * 0.38 + k * sg.L * 0.17
            d.box(f"gill{side}{k}", (0.05, 0.04, sg.h * (0.62 - 0.05 * k)), (lx, s * (sg.w / 2 + 0.01), -0.04),
                  "gdd", sg.joint, frame=sg.frame)


def countershade(d):
    """Scharfe Gegenschattierung: weisse untere Flanken, dunkler Sattel oben (gd) an Rumpf und Hals."""
    for kind in ("tail", "body", "neck"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 2:
                continue
            for side, s in SIDES:
                off = 0.08 if kind == "body" else 0.006       # Rumpf ist durch spindle() breiter
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.46), (0, s * (sg.w / 2 + off), -sg.h * 0.2),
                      "b", sg.joint, frame=sg.frame)
                if kind != "tail":
                    d.box(f"cape{sg.idx}{side}", (sg.L * 0.9, 0.04, sg.h * 0.2), (0, s * (sg.w / 2 + off + 0.006), sg.h * 0.3),
                          "gd", sg.joint, frame=sg.frame)


def spindle(d):
    """Rundet den Spindel-Rumpf: je Rumpfsegment ein breiterer flacher und ein höherer schmaler Block."""
    for sg in d.spine.of("body"):
        d.box(f"spw{sg.idx}", (sg.L * 0.88, sg.w + 0.14, sg.h * 0.6), (0, 0, -0.04), "g", sg.joint, frame=sg.frame)
        d.box(f"sph{sg.idx}", (sg.L * 0.88, sg.w * 0.62, sg.h + 0.14), (0, 0, 0.0), "g", sg.joint, frame=sg.frame)


def first_dorsal(d):
    """Grosse dreieckige erste Rückenflosse: 4 gestufte Keile (Vorderkante schräg nach hinten, Hinterkante fast
    senkrecht), Vorderkante (gd) und schwarze Spitze."""
    q = along(d, "body", 0.5)
    top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + 0.02)))
    fr = Frame(top, pitch(q["a"]))
    j = q["joint"]
    A, B = (0.62, 0.0, 0.0), (-0.72, 0.0, 1.62)
    e = vsub(B, A)
    el = vlen(e)
    n = (-0.77, 0.0, -0.64)                       # senkrecht zur Vorderkante, nach hinten-unten
    for k, (t0, t1, chord) in enumerate(((-0.15, 0.4, 1.25), (0.38, 0.72, 0.85), (0.7, 0.95, 0.5))):
        p0 = vadd(vadd(A, vmul(e, t0)), vmul(n, chord / 2))
        p1 = vadd(vadd(A, vmul(e, t1)), vmul(n, chord / 2))
        d.beam(f"dfin{k}", fr.p(p0), fr.p(p1), 0.14 - 0.015 * k, chord, "g", j, up=fr.dir(n), extend=0.06)
    d.beam("dfinedge", fr.p((0.66, 0, 0.0)), fr.p((-0.7, 0, 1.62)), 0.17, 0.1, "gd", j)
    d.spike("dfintip", 0.16, 0.34, fr.p((-0.7, 0, 1.55)), fr.dir((-0.55, 0, 1.0)), "gdd", j)
    

def small_fins(d):
    """Zweite Rückenflosse und Afterflosse am Schwanzstiel, seitliche Schwanzkiele."""
    q = along(d, "tail", 0.55)
    fr = Frame(q["pos"], pitch(q["a"]))
    j = q["joint"]
    d.wedge("d2fin", (0.45, 0.08, 0.38), (0.0, 0, q["h"] / 2 + 0.17), "g", j, frame=fr)
    d.spike("d2tip", 0.09, 0.2, fr.p((-0.18, 0, q["h"] / 2 + 0.3)), fr.dir((-0.8, 0, 0.6)), "gdd", j)
    d.wedge("afin", (0.42, 0.08, 0.32), (0.02, 0, -q["h"] / 2 - 0.13), "b", j, frame=fr, rot=roll(180))
    q2 = along(d, "tail", 0.2)
    fr2 = Frame(q2["pos"], pitch(q2["a"]))
    for side, s in SIDES:
        d.box(f"keel{side}", (0.7, 0.14, 0.09), (0, s * (q2["w"] / 2 + 0.05), 0.0), "gdd", q2["joint"], frame=fr2)


def heterocercal_tail(d, up_h=2.1, low_h=1.15, thick=0.13):
    """Haischwanz: oberer Lappen lang und schräg nach hinten-oben (Wirbelsäule läuft hinein), unterer Lappen
    kürzer und steiler. Schwarze Spitzen (gdd), Vorderkanten (gd)."""
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    a = d.spine.of("tail")[0].a
    fr = Frame(tip, pitch(a))
    d.box("fluke", (0.55, thick + 0.05, 0.5), (0.1, 0, 0), "g", j, frame=fr)
    for nm, sg, H, dirs in (("u", 1, up_h, ((-0.55, 1.0), (-0.95, 1.0), (-1.5, 1.0))),
                            ("d", -1, low_h, ((-0.2, 1.0), (-0.45, 1.0), (-0.9, 1.0)))):
        p = (0.15, 0, sg * 0.12)
        for k, (dx, dz) in enumerate(dirs):
            n = (dx * dx + dz * dz) ** 0.5
            seg = H / 3
            q2 = (p[0] + dx / n * seg, 0, p[2] + sg * dz / n * seg)
            chord = (0.62 if nm == "u" else 0.55) * (1 - 0.27 * k)
            d.beam(f"lobe{nm}{k}", fr.p(p), fr.p(q2), thick, chord, "g", j, extend=0.08, up=fr.dir((1, 0, 0)))
            p = q2
        d.spike(f"lobetip{nm}", 0.15, 0.32, fr.p(p), fr.dir((-1.0, 0, sg * 0.45)), "gdd", j)
        d.beam(f"lobeedge{nm}", fr.p((0.28, 0, sg * 0.18)), fr.p((p[0] + 0.13, 0, p[2] * 0.95)), thick + 0.03, 0.08,
               "gd", j, up=fr.dir((1, 0, 0)))


def fin_tips(d):
    """Schwarze Spitzen an Brust- und Bauchflossen."""
    for side, s in SIDES:
        for nm, L in (("Front", 1.9), ("Back", 0.7)):
            jn = f"Flipper{nm}{side}"
            A = d.joints[jn].pivot
            sweep, droop = (32, 34) if nm == "Front" else (55, 30)
            fr = Frame(A, rot(yaw(sweep * s), roll(-droop * s)))
            w = 0.95 if nm == "Front" else 0.45
            d.box(f"fintip{nm[0]}{side}", (w * 0.4, L * 0.16, 0.08), (-w * 0.3, s * L * 0.93, 0), "gdd", jn, frame=fr)


def scars(d):
    """Helle Kampfnarben auf den Flanken (Secret-Detail)."""
    bodies = d.spine.of("body")
    for k, (sg, fx, fz, ang, side) in enumerate(((bodies[1], 0.1, 0.18, 25, "L"), (bodies[1], -0.15, 0.08, 18, "L"),
                                                  (bodies[2], 0.05, 0.22, -20, "R"), (bodies[0], 0.2, 0.15, 30, "R"))):
        s = 1 if side == "L" else -1
        d.box(f"scar{k}{side}", (0.55, 0.03, 0.04), (sg.L * fx, s * (sg.w / 2 + 0.085), sg.h * fz), "bd", sg.joint,
              frame=sg.frame, rot=pitch(ang), lod=LOD_DETAIL)


PAL = palette(
    (0.38, 0.44, 0.52),            # g  Schiefer-Blaugrau (Rücken)
    light=(0.54, 0.60, 0.68),
    dark=(0.22, 0.26, 0.33),
    darker=(0.07, 0.08, 0.11),     # gdd schwarze Flossenspitzen, Kiemenspalten
    belly=(0.95, 0.95, 0.93),      # b  scharf abgesetzter weisser Bauch
    belly_dark=(0.78, 0.80, 0.82),
    mouth=(0.80, 0.32, 0.38),
    eye=(0.45, 0.80, 0.95),        # am eisblaues Auge (Secret)
)

RECIPE = dict(
    id="Megalodon",
    plan="MarineReptile",
    base_scale=1.45,               # Riesenhai: deutlich grösser als Kronosaurus (1.1)
    palette=PAL,
    spine=dict(
        path=dict(
            # Spindel: Schwanzwirbelsäule steigt in den oberen Flossenlappen, hoher Rumpf, Kiemen-Segment vorne
            pts=[(-4.45, 1.95), (-3.85, 1.7), (-3.15, 1.56), (-2.4, 1.5), (-1.5, 1.5), (-0.4, 1.53), (0.7, 1.54),
                 (1.6, 1.5), (2.3, 1.45)],
            wh=[(0.22, 0.3), (0.4, 0.52), (0.66, 0.9), (1.0, 1.3),
                (1.38, 1.72), (1.6, 1.98), (1.5, 1.82),
                (1.3, 1.55)],
            n_tail=4, n_body=3, n_neck=1),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.9, stripes_on=(), scales_on=(),
    ),
    head=C(shark_head, scale=1.05, jaw_open=26),
    limbs=[C(flippers, front=dict(length=1.9, width=0.95, sweep=32, droop=34),
             back=dict(length=0.7, width=0.45, sweep=55, droop=30))],
    features=[],
    extras=[spindle, countershade, gills, first_dorsal, small_fins, heterocercal_tail, fin_tips, scars],
)


def build():
    return assemble(RECIPE)
