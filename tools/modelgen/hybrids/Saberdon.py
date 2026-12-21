"""Saberdon – Hybrid aus Sabertooth und Megalodon (Secret, Stärke: Zähne von Hai und Säbelkatze, Bisse bluten).
Bauplan Ceratopsian (Säuger-Vierbeiner wie der Sabertooth).

Konzept: "Hai-Tiger". Eine massige Säbelzahnkatze auf Pranken, aber mit dem Rüstzeug eines Riesenhais: auf dem
Rücken steht eine grosse dreieckige Hai-Rückenflosse, hinter den Wangen sitzen Kiemenschlitze, an den
Oberarmen ragen Sichel-Brustflossen nach hinten, und statt des Stummelschwanzes endet der Körper in einem
Hai-Schwanzstiel mit hoher Sichelflosse. Im halb offenen Maul stehen die Säbel UND Reihen dreieckiger Haizähne.

Eltern-Merkmale:
- Sabertooth: Katzenrumpf mit eingezogener Taille und tiefer Brust, Widerrist, Katzenbeine mit runden Pranken,
  runder Katzenkopf mit kleinen Ohren, Backenbart, Nasenspiegel, zwei lange Säbel-Eckzähne mit Kinnlappen,
  Nackenmähne, Aalstrich und Fellflecken.
- Megalodon: grosse dreieckige Rückenflosse mit schwarzer Spitze, Kiemenspalten, Sichel-Brustflossen,
  heterozerke Schwanzflosse (oberer Lappen grösser) mit seitlichen Kielen am Schwanzstiel, Reihen breiter
  Dreieckszähne, Schiefer-Rücken mit scharf abgesetzter weisser Unterseite, eisblaue Augen.
Hybrid-Eigenheit: Landraubtier mit Hai-Silhouette: Rückenflosse über der Taille + Sichel-Schwanzflosse statt
Katzenschwanz; Säbel und Haizähne im selben Maul.
Stärke: blutende Bisse (Säbel + Sägezähne).
Palette: Schiefer-Blaugrau (Hai) mit lohfarbenem Katzen-Backenbart und Muskelflächen, dunkle Fellflecken,
weisse Gegenschattierung, schwarze Flossenspitzen, eisblaue Augen.
"""
from lib import *
from lib.heads import tooth
from hybrids._q3_tools import mod, autolod, budget, recolor

SABER = mod("Sabertooth")


def P(x, z, y=0.0):
    return (x, y, z)


# Wirbelsäule nur für die Gelenke: wie Sabertooth, aber mit langem waagrechtem Hai-Schwanzstiel
SPINE_PTS = [(-3.55, 2.66), (-2.85, 2.74), (-2.15, 2.78), (-0.30, 2.75), (1.75, 2.80), (2.32, 2.92)]
SPINE_WH = [(0.26, 0.3), (0.34, 0.4), (1.0, 1.0), (1.1, 1.3), (0.8, 0.8)]


def saber_head(d, **kw):
    """Katzenkopf des Sabertooth + Hai-Zahnreihen (breite Dreieckszähne oben und unten, 2 Reihen)."""
    hk = SABER.cat_head(d, **kw)
    for side, s in SIDES:
        for t in range(4):
            x = 0.3 + 0.12 * t
            tooth(hk, f"st{side}{t}", x, 0.24 * s, 0.05, 0.15 - 0.015 * t, r=0.075, down=True, tilt=(-5, 4, -3, 5)[t])
            tooth(hk, f"lst{side}{t}", x + 0.05, 0.2 * s, 0.0, 0.13, r=0.07, down=False, tilt=(4, -4, 3, -3)[t],
                  jaw=True)
        for t in range(2):
            tooth(hk, f"st2{side}{t}", 0.42 + 0.16 * t, 0.15 * s, 0.05, 0.09, r=0.05, down=True)
    return hk


def shark_counter(d):
    """Scharfe Hai-Gegenschattierung: helle Flankenlinien des Katzenrumpfs werden weiss."""
    recolor(d, lambda p: p.name.startswith(("flank", "ribfl", "chestb")), "b")


def gills(d):
    """4 Kiemenschlitze je Seite an der Halsseite (vor der Schulter) + Kiemenbogen."""
    for side, s in SIDES:
        for k in range(4):
            x = 1.42 + 0.13 * k
            d.box(f"gill{side}{k}", (0.05, 0.04, 0.62 - 0.06 * k), P(x, 2.52 + 0.03 * k, s * 0.505), "gdd", "Body",
                  rot=pitch(-12))


def dorsal_fin(d, x=-0.35, z=3.0, k=0.72):
    """Grosse dreieckige Hai-Rückenflosse über der Taille: 3 gestufte Platten, Vorderkante, schwarze Spitze."""
    fr = Frame((x, 0, z), IDENT)
    A, B = (0.62 * k, 0, 0.0), (-0.72 * k, 0, 1.62 * k)
    e = vsub(B, A)
    n = (-0.77, 0.0, -0.64)
    for i, (t0, t1, chord) in enumerate(((-0.15, 0.4, 1.25), (0.38, 0.72, 0.85), (0.7, 0.95, 0.5))):
        c = chord * k
        p0 = vadd(vadd(A, vmul(e, t0)), vmul(n, c / 2))
        p1 = vadd(vadd(A, vmul(e, t1)), vmul(n, c / 2))
        d.beam(f"dfin{i}", fr.p(p0), fr.p(p1), 0.12 - 0.015 * i, c, "g", "Body", up=fr.dir(n), extend=0.06)
    d.beam("dfinedge", fr.p((0.66 * k, 0, 0.0)), fr.p((-0.7 * k, 0, 1.62 * k)), 0.15, 0.09, "gd", "Body")
    d.spike("dfintip", 0.14, 0.3, fr.p((-0.7 * k, 0, 1.55 * k)), (-0.55, 0, 1.0), "gdd", "Body")


def pec_fins(d):
    """Sichel-Brustflossen an den Oberarmen, nach hinten-aussen-unten (Megalodon), schwarze Spitze."""
    for side, s in SIDES:
        S = d.joints[f"FrontUpper{side}"].pivot
        a = vadd(S, (0.05, s * 0.18, -0.25))
        b = vadd(a, (-0.6, s * 0.3, -0.42))
        c = vadd(b, (-0.45, s * 0.14, -0.2))
        ju = f"FrontUpper{side}"
        d.beam(f"pfin{side}0", a, b, 0.1, 0.5, "g", ju, up=(0.3, 0, 1), extend=0.1)
        d.beam(f"pfin{side}1", b, c, 0.08, 0.3, "g", ju, up=(0.3, 0, 1), extend=0.06)
        d.beam(f"pfine{side}", vadd(a, (0.12, 0, 0.18)), vadd(b, (0.08, 0, 0.12)), 0.12, 0.08, "gd", ju)
        d.spike(f"pfint{side}", 0.12, 0.26, c, (-0.85, s * 0.35, -0.3), "gdd", ju)


def shark_tail(d):
    """Hai-Schwanzstiel (2 Segmente) mit seitlichen Kielen und heterozerker Sichelflosse."""
    a, b, c = P(-2.12, 2.8), P(-2.85, 2.74), P(-3.55, 2.66)
    d.beam("tail0", a, b, 0.36, 0.42, "g", "Tail1", extend=0.1)
    d.beam("tailtop", vadd(a, (0, 0, 0.21)), vadd(b, (0, 0, 0.2)), 0.16, 0.04, "gd", "Tail1")
    d.beam("tailund", vadd(a, (0, 0, -0.21)), vadd(b, (0, 0, -0.2)), 0.24, 0.04, "b", "Tail1")
    d.beam("tail1", b, c, 0.26, 0.3, "g", "Tail2", extend=0.08)
    for side, s in SIDES:
        d.box(f"tkeel{side}", (0.5, 0.1, 0.08), vadd(vlerp(b, c, 0.5), (0, s * 0.16, 0)), "gdd", "Tail2")
    fr = Frame(c, pitch(6))
    d.box("fluke", (0.36, 0.14, 0.36), (0.05, 0, 0), "g", "Tail2", frame=fr)
    for nm, sg, H, dirs in (("u", 1, 1.25, ((-0.55, 1.0), (-0.95, 1.0), (-1.5, 1.0))),
                            ("d", -1, 0.68, ((-0.2, 1.0), (-0.45, 1.0), (-0.9, 1.0)))):
        p = (0.1, 0, sg * 0.08)
        for k, (dx, dz) in enumerate(dirs):
            n = (dx * dx + dz * dz) ** 0.5
            seg = H / 3
            q2 = (p[0] + dx / n * seg, 0, p[2] + sg * dz / n * seg)
            chord = (0.42 if nm == "u" else 0.36) * (1 - 0.27 * k)
            d.beam(f"lobe{nm}{k}", fr.p(p), fr.p(q2), 0.1, chord, "g", "Tail2", extend=0.06, up=fr.dir((1, 0, 0)))
            p = q2
        d.spike(f"lobetip{nm}", 0.11, 0.22, fr.p(p), fr.dir((-1.0, 0, sg * 0.45)), "gdd", "Tail2")
        d.beam(f"lobeedge{nm}", fr.p((0.18, 0, sg * 0.12)), fr.p((p[0] + 0.09, 0, p[2] * 0.95)), 0.12, 0.06, "gd",
               "Tail2", up=fr.dir((1, 0, 0)))


def scars(d):
    """Helle Kampfnarben auf Schulter und Flanke (Megalodon-Secret-Detail)."""
    for k, (x, z, ang, side) in enumerate(((0.55, 2.75, 25, "L"), (-0.9, 2.55, -20, "R"))):
        s = 1 if side == "L" else -1
        d.box(f"scar{k}{side}", (0.42, 0.03, 0.04), P(x, z, s * (0.59 if x > 0 else 0.52)), "bd", "Body",
              rot=pitch(ang))


PAL = palette(
    (0.42, 0.49, 0.57),            # g  Schiefer-Blaugrau (Hai-Rücken) als Fell
    light=(0.86, 0.68, 0.42),      # gl lohfarben: Backenbart, Muskeln, Nackenmähne (Säbelkatze)
    dark=(0.22, 0.26, 0.34),       # gd dunkle Fellflecken, Aalstrich, Flossenkanten
    darker=(0.07, 0.08, 0.11),     # gdd schwarze Flossenspitzen, Kiemen, Ohrspitzen
    belly=(0.96, 0.96, 0.94),      # b  scharf weisse Unterseite
    belly_dark=(0.66, 0.62, 0.58), # bd Lippen, Ballen, Narben
    mouth=(0.80, 0.32, 0.38),
    eye=(0.45, 0.82, 0.96),        # am eisblaue Augen
)

RECIPE = dict(
    id="Saberdon",
    plan="Ceratopsian",
    base_scale=0.92,
    palette=PAL,
    spine=dict(
        path=dict(pts=SPINE_PTS, wh=SPINE_WH, n_tail=2, n_body=2, n_neck=1),
        tail_joints=2, hip_x=-1.55, shoulder_u=0.85,
        top_stripe=False, stripes_on=(), scales_on=(), muscles_on=(), belly_on=(),
    ),
    head=C(saber_head, scale=1.12, tilt=-4, jaw_open=24),
    limbs=[C(SABER.cat_legs, stride=7)],
    features=[],
    extras=[SABER.torso, SABER.neck_mane, shark_counter, gills, dorsal_fin, pec_fins, shark_tail, scars,
            budget(246), autolod(156)],
)


def build():
    return assemble(RECIPE)
