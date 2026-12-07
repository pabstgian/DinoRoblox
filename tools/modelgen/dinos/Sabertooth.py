"""Sabertooth – Säbelzahnkatze (Smilodon populator, Pleistozän, Eiszeit-Portal, Legendär).
Formmerkmale: klar eine grosse Raubkatze. Waagrechter, muskulöser Rücken, Widerrist etwas höher als die Hüfte,
eingezogene Taille, tiefe Brust; Katzen-Gang mit Beinen unter dem Körper (Hinterbein mit Sprunggelenk/Ferse,
digitigrad), sehr kräftige Vorderbeine mit grossen runden Pranken; kurzer Stummelschwanz mit dunkler Spitze;
kurzer runder Katzenkopf mit kleinen runden Ohren oben, kurze breite Schnauze mit Nasenspiegel, Backenbart und
Nackenmähnen-Ansatz; zwei lange, leicht nach hinten gebogene Säbel-Eckzähne, die deutlich unter das Kinn ragen
(Maul halb offen, Kinnlappen am Unterkiefer). Fell: lohfarben, heller Bauch und Schnauze, dunkler Aalstrich,
dunkle Fellflecken an den Flanken.
Bau: Wirbelsäule nur für die Gelenke (Body/Tail1-2/Neck), Rumpf, Kopf und Beine komplett als eigene Blöcke.
Bauplan Ceratopsian (kurzhalsiger Vierbeiner; Gelenke Neck, Head, Jaw, Tail1-2, LegUpper/LegLower/Foot L+R,
FrontUpper/FrontLower/FrontFoot L+R)."""
import re

from lib import *
from lib.core import mvec


PAL = palette(
    (0.80, 0.60, 0.34),          # g  Lohfarben
    light=(0.91, 0.76, 0.50),    # gl helle Fellpartien (Backenbart, Muskeln)
    dark=(0.50, 0.33, 0.16),     # gd Aalstrich, Flecken, Brauen
    darker=(0.25, 0.16, 0.08),   # gdd Ohrspitzen, Schwanzquaste, Augenhöhle
    belly=(0.96, 0.91, 0.80),    # b  cremeweisser Bauch, Schnauze, Kehle
    belly_dark=(0.62, 0.50, 0.40),   # bd Lippen, Ballen
    mouth=(0.80, 0.36, 0.40),
    eye=(0.96, 0.80, 0.22),
)

# Wirbelsäulen-Stützpunkte (x, z): Schwanzspitze -> Rumpf -> Halsende. Nur für Gelenke/Anker.
SPINE_PTS = [(-2.85, 2.30), (-2.50, 2.60), (-2.15, 2.75), (-0.30, 2.75), (1.75, 2.80), (2.32, 2.92)]
SPINE_WH = [(0.28, 0.28), (0.32, 0.32), (1.0, 1.0), (1.1, 1.3), (0.8, 0.8)]


def P(x, z, y=0.0):
    return (x, y, z)


def strip_spine(d):
    """Entfernt die Standard-Segmentquader der Wirbelsäule (Rumpf wird unten selbst gebaut)."""
    d.remove(lambda p: re.match(r"^s\d+", p.name) is not None)


def torso(d):
    """Katzenrumpf: Becken, eingezogene Taille, tiefer Brustkorb, Widerrist, Brust; Fellzeichnung."""
    B = "Body"
    d.box("rump", (1.25, 1.02, 1.12), P(-1.55, 2.38), "g", B)
    d.box("waist", (1.25, 0.92, 0.96), P(-0.40, 2.46), "g", B)
    d.box("ribs", (1.32, 1.14, 1.42), P(0.75, 2.38), "g", B)
    d.box("withers", (1.05, 0.96, 0.22), P(1.05, 3.12), "g", B)
    d.box("forechest", (0.55, 0.98, 1.2), P(1.58, 2.36), "g", B)
    d.box("rumptop", (0.9, 0.84, 0.1), P(-1.62, 2.97), "g", B)
    d.box("rumpback", (0.12, 0.8, 0.8), P(-2.2, 2.42), "g", B)
    # Aalstrich
    d.box("dstr0", (1.1, 0.2, 0.05), P(-1.6, 3.03), "gd", B)
    d.box("dstr1", (1.2, 0.2, 0.05), P(-0.40, 2.96), "gd", B)
    d.box("dstr2", (1.0, 0.22, 0.05), P(1.05, 3.25), "gd", B)
    d.box("dstr3", (0.5, 0.2, 0.05), P(0.3, 3.1), "gd", B)
    # Bauch und Brust (creme), hängendes Bauchfell
    d.box("bellyw", (1.05, 0.7, 0.05), P(-0.40, 1.96), "b", B)
    d.box("bellyc", (1.15, 0.86, 0.05), P(0.8, 1.66), "b", B)
    d.box("bellyfr", (0.7, 0.6, 0.1), P(0.55, 1.6), "b", B)
    d.box("chestb", (0.1, 0.72, 0.75), P(1.88, 2.1), "b", B)
    for k, x in enumerate((-0.75, -0.05, 0.6, 1.1)):
        d.box(f"bline{k}", (0.06, 0.66, 0.03), P(x, 1.95 if x < 0.2 else 1.63), "bd", B, lod=LOD_DETAIL)
    for side, s in SIDES:
        # helle Flankenlinien
        d.box(f"flank{side}", (1.1, 0.04, 0.26), P(-0.40, 2.08, s * 0.47), "gl", B)
        d.box(f"ribfl{side}", (0.9, 0.04, 0.28), P(0.65, 1.86, s * 0.575), "gl", B)
        d.box(f"loin{side}", (0.7, 0.05, 0.5), P(-1.0, 2.6, s * 0.5), "g", B)
    # Fellflecken (Flanken), Muster pro Seite gespiegelt
    spots_xz = [(-1.85, 2.55, 0.52), (-1.35, 2.2, 0.52), (-1.2, 2.7, 0.52), (-0.7, 2.45, 0.47),
                (-0.2, 2.68, 0.47), (0.05, 2.28, 0.47), (0.45, 2.75, 0.58), (0.6, 2.25, 0.58)]
    for i, (x, z, w) in enumerate(spots_xz):
        for side, s in SIDES:
            d.box(f"spot{i}{side}", (0.17 + 0.03 * (i % 2), 0.03, 0.13), P(x, z, s * (w + 0.01)), "gd", B,
                  lod=LOD_DETAIL)
    for i, x in enumerate((-1.95, -1.25, -0.75, 0.0)):
        d.box(f"bspot{i}", (0.16, 0.18, 0.03), P(x, 2.99 if x < -1.0 else 2.95, 0.22 if i % 2 else -0.22), "gd", B,
              lod=LOD_DETAIL)


def neck_mane(d):
    """Kurzer, dicker Hals mit Nackenmähne (Mähnenansatz) und heller Kehle."""
    N = "Neck"
    d.box("neckc", (0.8, 0.84, 0.92), P(2.0, 2.82), "g", N, rot=pitch(14))
    d.box("necktop", (0.62, 0.62, 0.12), P(1.92, 3.28), "gl", N, rot=pitch(10))
    d.box("necktop2", (0.4, 0.46, 0.12), P(2.2, 3.28), "gl", N, rot=pitch(6))
    d.box("neckstr", (0.6, 0.18, 0.05), P(1.95, 3.35), "gd", N, rot=pitch(10))
    d.box("bib", (0.55, 0.66, 0.3), P(2.0, 2.38), "b", N, rot=pitch(14))
    for side, s in SIDES:
        d.box(f"nruff{side}", (0.55, 0.08, 0.8), P(2.05, 2.8, s * 0.45), "gl", N, rot=pitch(14))
        d.box(f"nruffd{side}", (0.3, 0.04, 0.4), P(1.9, 2.95, s * 0.5), "gd", N, rot=pitch(14), lod=LOD_DETAIL)


def cat_head(d, scale=1.0, tilt=-4.0, jaw_open=24.0):
    """Kurzer runder Katzenkopf (kopf-lokal: Ursprung Kiefergelenk, X vorne, Z oben)."""
    hk = HeadKit(d, (2.42, 0.0, 2.66), scale, 1.0, 1.0, 1.0, tilt, jaw_open, head_pivot=(-0.12, 0.0, 0.26))
    # Hirnschädel rund (2 Lagen), Stirn, kurze breite Schnauze
    hk.box("cran", (0.74, 0.78, 0.64), (0.18, 0, 0.33), "g")
    hk.box("cranhi", (0.54, 0.6, 0.1), (0.14, 0, 0.69), "g")
    hk.box("crantop", (0.4, 0.22, 0.04), (0.12, 0, 0.75), "gd")
    hk.box("forehead", (0.26, 0.6, 0.18), (0.5, 0, 0.55), "g")
    hk.box("muzzle", (0.48, 0.58, 0.42), (0.78, 0, 0.27), "g")
    hk.box("bridge", (0.42, 0.3, 0.06), (0.76, 0, 0.5), "gl")
    hk.box("nosepad", (0.07, 0.24, 0.13), (1.03, 0, 0.42), "k")
    hk.box("noseb", (0.06, 0.06, 0.12), (1.03, 0, 0.3), "bd", lod=LOD_DETAIL)
    hk.box("roof", (0.7, 0.46, 0.04), (0.66, 0, 0.04), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.45, 0.45, 0.39, 0.72)
        hk.box(f"brow{side}", (0.24, 0.2, 0.07), (0.48, 0.26 * s, 0.62), "gd")
        hk.box(f"whisk{side}", (0.26, 0.18, 0.26), (0.9, 0.2 * s, 0.17), "b")
        hk.box(f"whdot{side}", (0.12, 0.02, 0.06), (0.92, 0.29 * s, 0.2), "gdd", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (0.5, 0.04, 0.07), (0.76, 0.29 * s, 0.05), "bd")
        # Backenbart: helle Fellbüschel an den Wangen, cremefarbener Saum
        hk.box(f"ruff{side}", (0.44, 0.12, 0.56), (0.02, 0.43 * s, 0.22), "gl")
        hk.box(f"ruffb{side}", (0.34, 0.1, 0.24), (-0.02, 0.45 * s, -0.08), "b")
        hk.box(f"ruffs{side}", (0.28, 0.03, 0.05), (0.12, 0.5 * s, 0.32), "gd", lod=LOD_DETAIL)
        # kleine runde Ohren oben
        hk.box(f"ear{side}", (0.13, 0.18, 0.17), (-0.04, 0.27 * s, 0.82), "g")
        hk.box(f"earin{side}", (0.02, 0.1, 0.1), (0.035, 0.27 * s, 0.81), "p", lod=LOD_DETAIL)
        hk.box(f"eartip{side}", (0.14, 0.19, 0.03), (-0.04, 0.27 * s, 0.91), "gdd")
        # Säbelzähne: Wurzel, Klinge, gebogene Mitte, Spitze – leicht nach hinten gebogen
        hk.box(f"sgum{side}", (0.17, 0.08, 0.07), (0.83, 0.17 * s, 0.06), "bd", lod=LOD_DETAIL)
        hk.box(f"saber{side}", (0.15, 0.055, 0.42), (0.84, 0.17 * s, -0.14), "w", rot_=pitch(-6))
        hk.box(f"saberm{side}", (0.13, 0.05, 0.3), (0.8, 0.17 * s, -0.47), "w", rot_=pitch(-16))
        hk.pyramid(f"sabert{side}", (0.11, 0.05, 0.24), (0.72, 0.17 * s, -0.71), "w",
                   rot_=rot(pitch(-28), flip_down()))
    for t in range(4):
        hk.box(f"inc{t}", (0.04, 0.05, 0.06), (0.99, -0.11 + 0.073 * t, 0.0), "w", lod=LOD_DETAIL)
    # Unterkiefer mit Kinnlappen
    hk.box("jaw", (0.86, 0.48, 0.17), (0.43, 0, -0.1), "g", jaw=True)
    hk.box("chin", (0.18, 0.4, 0.26), (0.84, 0, -0.14), "b", jaw=True)
    hk.box("jawbot", (0.72, 0.38, 0.04), (0.42, 0, -0.2), "b", jaw=True)
    hk.box("jawin", (0.78, 0.4, 0.03), (0.47, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (0.5, 0.24, 0.05), (0.43, 0, 0.03), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (0.78, 0.04, 0.05), (0.47, 0.23 * s, 0.0), "bd", jaw=True)
        hk.pyramid(f"lcan{side}", (0.06, 0.06, 0.11), (0.8, 0.14 * s, 0.05), "w", jaw=True)
    hk.box("throat", (0.5, 0.56, 0.32), (-0.12, 0, -0.16), "b", j=hk.parent)
    hk.set_anchor("skull_top", (0.15, 0, 0.75))
    return hk


def _rot_about(p, pivot, ang):
    """Dreht Punkt p um pivot (Nicken, + = nach vorne) – für die Schrittstellung."""
    return vadd(pivot, mvec(pitch(ang), vsub(p, pivot)))


def cat_legs(d, stride=7.0, lift=0.25):
    """Katzenbeine unter dem Körper. Hinten: Oberschenkel nach vorn, Unterschenkel nach hinten zur Ferse,
    steiler Mittelfuss (digitigrad). Vorne: muskulöser Oberarm, dicker gerader Unterarm, grosse Pranke."""
    strip_spine(d)
    for side, s in SIDES:
        st = stride if side == "L" else -stride
        # ---------------- Hinterbein
        H = (-1.55, s * 0.4, 2.45)
        K, A, F = [_rot_about((x, s * 0.42, z + lift * f), H, st)
                   for x, z, f in ((-1.12, 1.5, 0.5), (-1.72, 0.66, 1.0), (-1.6, 0.16, 1.0))]
        ju, jl, jf = f"LegUpper{side}", f"LegLower{side}", f"Foot{side}"
        d.joint(ju, "Body", H)
        d.joint(jl, ju, K)
        d.joint(jf, jl, A)
        d.box(f"haunch{side}", (0.95, 0.3, 0.78), vadd(H, (-0.02, s * 0.04, -0.12)), "g", ju)
        d.beam(f"thigh{side}", vadd(H, (-0.05, 0, -0.1)), K, 0.38, 0.68, "g", ju, up=(1, 0, 0))
        d.box(f"hmus{side}", (0.6, 0.03, 0.5), vadd(H, (0.0, s * 0.2, -0.22)), "gl", ju)
        d.box(f"hspot{side}", (0.16, 0.03, 0.12), vadd(H, (-0.25, s * 0.22, 0.0)), "gd", ju, lod=LOD_DETAIL)
        d.beam(f"shin{side}", K, A, 0.3, 0.36, "g", jl, up=(1, 0, 0), extend=0.12)
        d.box(f"knee{side}", (0.2, 0.27, 0.2), vadd(K, (0.06, 0, 0)), "gl", jl, lod=LOD_DETAIL)
        d.box(f"calf{side}", (0.18, 0.2, 0.42), vadd(vlerp(K, A, 0.4), (-0.1, 0, 0)), "g", jl, rot=pitch(-30))
        d.beam(f"meta{side}", A, vadd(F, (0, 0, 0.06)), 0.27, 0.25, "g", jf, up=(1, 0, 0), extend=0.08)
        d.box(f"heel{side}", (0.16, 0.24, 0.16), vadd(A, (-0.06, 0, 0)), "gd", jf)
        d.box(f"hpaw{side}", (0.42, 0.36, 0.18), (F[0] + 0.1, F[1], F[2] - 0.07), "g", jf)
        d.box(f"hpad{side}", (0.34, 0.3, 0.03), (F[0] + 0.1, F[1], F[2] - 0.145), "bd", jf, lod=LOD_DETAIL)
        for t in range(4):
            dy = (-0.13 + 0.26 * t / 3) * s
            d.box(f"htoe{side}{t}", (0.13, 0.08, 0.11), (F[0] + 0.33, F[1] + dy, F[2] - 0.1), "g", jf, lod=LOD_DETAIL)
        # ---------------- Vorderbein
        S = (1.12, s * 0.42, 2.5)
        E, W, Q = [_rot_about((x, s * 0.45, z + lift * f), S, -st)
                   for x, z, f in ((0.82, 1.5, 0.5), (0.98, 0.4, 1.0), (1.1, 0.16, 1.0))]
        fu, fl, ff = f"FrontUpper{side}", f"FrontLower{side}", f"FrontFoot{side}"
        d.joint(fu, "Body", S)
        d.joint(fl, fu, E)
        d.joint(ff, fl, W)
        d.beam(f"uarm{side}", vadd(S, (0.12, 0, 0.35)), E, 0.42, 0.72, "g", fu, up=(1, 0, 0))
        d.box(f"delt{side}", (0.5, 0.04, 0.6), vadd(S, (0.0, s * 0.2, -0.3)), "gl", fu, rot=pitch(-15))
        d.box(f"tric{side}", (0.3, 0.3, 0.5), vadd(E, (-0.16, 0, 0.35)), "g", fu)
        d.beam(f"farm{side}", E, W, 0.42, 0.46, "g", fl, up=(1, 0, 0), extend=0.1)
        d.box(f"fmus{side}", (0.14, 0.32, 0.55), vadd(vlerp(E, W, 0.35), (0.2, 0, 0)), "gl", fl)
        d.box(f"elbow{side}", (0.2, 0.3, 0.2), vadd(E, (-0.17, 0, 0.0)), "gd", fl, lod=LOD_DETAIL)
        d.beam(f"wrist{side}", W, vadd(Q, (0, 0, 0.08)), 0.38, 0.32, "g", ff, up=(1, 0, 0), extend=0.06)
        d.box(f"fpaw{side}", (0.56, 0.5, 0.22), (Q[0] + 0.12, Q[1], Q[2] - 0.05), "g", ff)
        d.box(f"fpad{side}", (0.46, 0.42, 0.03), (Q[0] + 0.12, Q[1], Q[2] - 0.145), "bd", ff, lod=LOD_DETAIL)
        d.box(f"dew{side}", (0.1, 0.06, 0.1), (Q[0] - 0.02, Q[1] - s * 0.24, Q[2] + 0.06), "w", ff, lod=LOD_DETAIL)
        for t in range(4):
            dy = (-0.18 + 0.36 * t / 3) * s
            d.box(f"ftoe{side}{t}", (0.16, 0.1, 0.14), (Q[0] + 0.44, Q[1] + dy, Q[2] - 0.09), "g", ff)
            d.box(f"fclaw{side}{t}", (0.07, 0.05, 0.05), (Q[0] + 0.54, Q[1] + dy, Q[2] - 0.12), "w", ff,
                  rot=pitch(-25), lod=LOD_DETAIL)
    d.anchors["foot_L"] = d.joints["FootL"].pivot


def bobtail(d):
    """Kurzer Stummelschwanz (ca. 1/6 der Körperlänge) mit dunkler Quaste."""
    a, b, c = P(-2.12, 2.76), P(-2.5, 2.6), P(-2.83, 2.33)
    d.beam("tail0", a, b, 0.32, 0.34, "g", "Tail1", extend=0.08)
    d.beam("tailtop", vadd(a, (0, 0, 0.17)), vadd(b, (0, 0, 0.17)), 0.14, 0.04, "gd", "Tail1")
    d.beam("tailund", vadd(a, (0, 0, -0.17)), vadd(b, (0, 0, -0.17)), 0.2, 0.04, "b", "Tail1", lod=LOD_DETAIL)
    d.beam("tail1", b, c, 0.27, 0.29, "g", "Tail2", extend=0.06)
    d.box("tailtuft", (0.2, 0.25, 0.25), vadd(c, (-0.03, 0, -0.03)), "gdd", "Tail2", rot=pitch(-40))


RECIPE = dict(
    id="Sabertooth",
    plan="Ceratopsian",
    # Smilodon ca. 2 m lang, 1.2 m Schulterhöhe – modelliert wie ein Säuger-Vierbeiner (ca. 6.5 x 3.6 Einheiten)
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=dict(pts=SPINE_PTS, wh=SPINE_WH, n_tail=2, n_body=2, n_neck=1),
        tail_joints=2, hip_x=-1.55, shoulder_u=0.85,
        top_stripe=False, stripes_on=(), scales_on=(), muscles_on=(), belly_on=(),
    ),
    head=C(cat_head, scale=1.12, tilt=-4, jaw_open=24),
    limbs=[C(cat_legs, stride=7)],
    features=[],
    extras=[torso, neck_mane, bobtail],
)


def build():
    return assemble(RECIPE)
