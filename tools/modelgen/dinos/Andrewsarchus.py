"""Andrewsarchus mongoliensis – Riesen-Huftierräuber (Eozän der Mongolei, Eiszeit-Portal).
Formmerkmale: gewaltiger, langer UND hoher Schädel (wolfs-/schweineartig, kein Krokodil): hoher Hirnschädel mit
Scheitelkamm, ausladende Jochbögen/Wangen, tiefe stumpfe Schnauze mit breitem Nasenspiegel, schwerer tiefer
Unterkiefer, grosse Eckzähne oben und unten, die aus dem Maul ragen; kleine Augen hoch und weit hinten, kleine
runde Ohren. Kurzer, sehr dicker Hals; massiger Vorderkörper mit hohem Schulterbuckel und schwarzer
Borstenmähne von Nacken bis Widerrist; Rücken fällt zur Hüfte ab; langer Rumpf; stämmige, dicke Beine mit
stumpfen Zehen und dunklen Hufkappen; mittellanger, dicker, hängender Schwanz. Fell: dunkles Graubraun mit
dunklen Querstreifen auf Rücken und Hinterteil (nach Burian), heller Schnauze und Bauch.
Bau: Wirbelsäule nur für die Gelenke (Body/Tail1-3/Neck), Rumpf, Kopf und Beine komplett als eigene Blöcke.
Bauplan Ceratopsian (kurzhalsiger Vierbeiner mit schwerem Kopf; Gelenke Neck, Head, Jaw, Tail1-3,
LegUpper/LegLower/Foot L+R, FrontUpper/FrontLower/FrontFoot L+R)."""
import re

from lib import *
from lib.core import mvec


PAL = palette(
    (0.45, 0.34, 0.26),          # g  dunkles Graubraun
    light=(0.62, 0.50, 0.38),    # gl Flanken-/Muskelflächen, Wangen
    dark=(0.27, 0.19, 0.13),     # gd Querstreifen, Scheitelkamm, Brauen
    darker=(0.11, 0.08, 0.07),   # gdd Borstenmähne, Hufkappen, Augenhöhle
    belly=(0.82, 0.72, 0.58),    # b  helle Schnauze, Kehle, Bauch
    belly_dark=(0.50, 0.41, 0.33),   # bd Lippen, Ballen
    mouth=(0.78, 0.34, 0.36),
    eye=(0.96, 0.46, 0.10),
)

# Wirbelsäulen-Stützpunkte (x, z): Schwanzspitze -> Rumpf -> Halsende. Nur für Gelenke/Anker.
SPINE_PTS = [(-4.25, 1.40), (-3.80, 1.85), (-3.20, 2.45), (-2.62, 2.78), (-0.80, 2.92), (1.20, 3.05),
             (1.95, 3.12)]
SPINE_WH = [(0.2, 0.2), (0.26, 0.26), (0.36, 0.36), (1.1, 1.2), (1.3, 1.6), (1.0, 1.1)]


def P(x, z, y=0.0):
    return (x, y, z)


def _rot_about(p, pivot, ang):
    """Dreht Punkt p um pivot (Nicken, + = nach vorne) – für die Schrittstellung."""
    return vadd(pivot, mvec(pitch(ang), vsub(p, pivot)))


def strip_spine(d):
    """Entfernt die Standard-Segmentquader der Wirbelsäule (Rumpf wird selbst gebaut)."""
    d.remove(lambda p: re.match(r"^s\d+", p.name) is not None)


def torso(d):
    """Langer Rumpf: Becken tiefer, massiger Brustkorb mit hohem Schulterbuckel, Querstreifen hinten."""
    B = "Body"
    d.box("rump", (1.3, 1.1, 1.16), P(-2.05, 2.3), "g", B)
    d.box("rumpback", (0.14, 0.86, 0.86), P(-2.74, 2.36), "g", B)
    d.box("waist", (1.35, 1.12, 1.2), P(-0.82, 2.38), "g", B)
    d.box("ribs", (1.4, 1.36, 1.64), P(0.42, 2.42), "g", B)
    d.box("hump", (1.35, 1.1, 0.4), P(0.5, 3.42), "g", B)
    d.box("hump2", (0.85, 0.82, 0.16), P(0.6, 3.64), "g", B)
    d.box("slope", (0.75, 1.0, 0.2), P(-0.4, 3.04), "g", B)
    d.box("forechest", (0.55, 1.18, 1.42), P(1.25, 2.42), "g", B)
    d.box("chestfr", (0.1, 0.8, 0.8), P(1.56, 2.12), "b", B)
    # Bauch
    d.box("bellyw", (1.15, 0.82, 0.05), P(-0.82, 1.77), "b", B)
    d.box("bellyc", (1.25, 1.02, 0.05), P(0.45, 1.6), "b", B)
    d.box("bellyr", (0.8, 0.7, 0.05), P(-1.85, 1.72), "b", B)
    for k, x in enumerate((-1.2, -0.45, 0.15, 0.75)):
        d.box(f"bline{k}", (0.06, 0.74, 0.03), P(x, 1.74 if x < -0.1 else 1.57), "bd", B, lod=LOD_DETAIL)
    # Aalstrich
    d.box("dstr0", (1.2, 0.2, 0.05), P(-2.05, 2.9), "gd", B)
    d.box("dstr1", (1.25, 0.2, 0.05), P(-0.82, 3.0), "gd", B)
    for side, s in SIDES:
        d.box(f"flank{side}", (1.2, 0.04, 0.32), P(-0.82, 1.98, s * 0.57), "gl", B)
        d.box(f"ribfl{side}", (1.1, 0.04, 0.36), P(0.4, 1.85, s * 0.69), "gl", B)
        d.box(f"humps{side}", (1.0, 0.05, 0.3), P(0.55, 3.38, s * 0.56), "gd", B)
    # Querstreifen auf Rücken und Hinterteil (über den Rücken + an beiden Flanken)
    for i, (x, w, top, lz) in enumerate(((-2.45, 1.1, 2.88, 0.55), (-2.0, 1.1, 2.88, 0.6), (-1.5, 1.12, 2.96, 0.6),
                                          (-1.0, 1.12, 2.98, 0.55), (-0.5, 1.12, 3.06, 0.45))):
        d.box(f"bstr{i}", (0.15, w * 0.9, 0.04), P(x, top + 0.02), "gd", B)
        for side, s in SIDES:
            d.box(f"sstr{i}{side}", (0.15, 0.03, lz), P(x, top - 0.05 - lz / 2, s * (w / 2 + 0.01)), "gd", B,
                  lod=LOD_DETAIL)
    # Borstenmähne auf Widerrist und Buckel
    d.box("maneb", (1.5, 0.4, 0.12), P(0.5, 3.76), "gdd", B)
    for i, x in enumerate((-0.15, 0.17, 0.49, 0.81, 1.13)):
        h = 0.26 if i % 2 else 0.34
        d.box(f"bristle{i}", (0.24, 0.36 - 0.04 * (i % 2), h), P(x - 0.05, 3.78 + h * 0.36), "gdd", B,
              rot=pitch(32))


def neck_mane(d):
    """Kurzer, sehr dicker Hals mit Borstenmähne und heller Kehle."""
    N = "Neck"
    d.box("neckc", (0.95, 1.04, 1.24), P(1.62, 2.9), "g", N, rot=pitch(8))
    d.box("neckmane", (0.9, 0.36, 0.16), P(1.55, 3.6), "gdd", N, rot=pitch(8))
    for i, x in enumerate((1.3, 1.6, 1.88)):
        h = 0.3 if i % 2 else 0.24
        d.box(f"nbristle{i}", (0.22, 0.32, h), P(x - 0.05, 3.62 + (x - 1.55) * 0.14 + h * 0.34), "gdd", N,
              rot=pitch(34))
    d.box("ngullet", (0.75, 0.8, 0.14), P(1.72, 2.3), "b", N, rot=pitch(8))
    for side, s in SIDES:
        d.box(f"nmus{side}", (0.7, 0.05, 0.75), P(1.6, 2.9, s * 0.54), "gl", N, rot=pitch(8))


def skull(d, scale=0.9, tilt=-8.0, jaw_open=16.0):
    """Riesiger langer, hoher Schädel (kopf-lokal: Ursprung Kiefergelenk, X vorne, Z oben)."""
    hk = HeadKit(d, (2.05, 0.0, 2.72), scale, 1.0, 1.0, 1.0, tilt, jaw_open, head_pivot=(-0.12, 0.0, 0.5))
    # Hirnschädel hoch, Scheitelkamm, Nackenkamm
    hk.box("cran", (1.0, 0.96, 1.2), (0.3, 0, 0.52), "g")
    hk.box("crest", (0.95, 0.16, 0.2), (0.25, 0, 1.18), "gd")
    hk.box("nuchal", (0.22, 0.78, 0.3), (-0.18, 0, 1.0), "gd")
    # Schnauze: tief, lang, stumpf (in 3 Stufen leicht abnehmend)
    hk.box("snout1", (0.82, 0.82, 1.0), (1.16, 0, 0.48), "g")
    hk.box("snout2", (0.62, 0.76, 0.92), (1.78, 0, 0.44), "g")
    hk.box("snouttip", (0.26, 0.74, 0.86), (2.2, 0, 0.42), "g")
    hk.box("forehd", (0.6, 0.8, 0.2), (0.85, 0, 1.06), "g")
    hk.box("bridge", (1.3, 0.4, 0.06), (1.62, 0, 0.93), "gl")
    hk.box("nasal", (0.5, 0.16, 0.04), (1.25, 0, 0.98), "gd", lod=LOD_DETAIL)
    hk.box("nosepad", (0.06, 0.56, 0.4), (2.35, 0, 0.62), "k")
    hk.box("roof", (2.0, 0.6, 0.04), (1.2, 0, 0.0), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.74, 0.8, 0.48, 0.6)
        hk.box(f"brow{side}", (0.34, 0.18, 0.12), (0.78, 0.38 * s, 0.98), "gd")
        hk.box(f"zyg{side}", (0.85, 0.18, 0.42), (0.42, 0.54 * s, 0.34), "gl")
        hk.box(f"temp{side}", (0.5, 0.06, 0.5), (0.12, 0.5 * s, 0.74), "g")
        hk.box(f"nos{side}", (0.06, 0.1, 0.12), (2.38, 0.15 * s, 0.66), "gdd", lod=LOD_DETAIL)
        hk.box(f"muzside{side}", (1.2, 0.03, 0.3), (1.72, 0.385 * s, 0.22), "b")
        hk.box(f"lip{side}", (1.85, 0.04, 0.12), (1.4, 0.39 * s, 0.05), "bd")
        # kleine runde Ohren hinten oben
        hk.box(f"ear{side}", (0.18, 0.14, 0.22), (-0.05, 0.38 * s, 1.18), "g")
        hk.box(f"earin{side}", (0.02, 0.08, 0.13), (0.045, 0.38 * s, 1.17), "p", lod=LOD_DETAIL)
        hk.box(f"eartip{side}", (0.19, 0.15, 0.04), (-0.05, 0.38 * s, 1.3), "gdd")
        # grosse Eckzähne oben (ragen über die Unterlippe)
        hk.pyramid(f"fang{side}", (0.17, 0.14, 0.52), (2.0, 0.37 * s, -0.22), "w", rot_=rot(pitch(-6), flip_down()))
        teeth_row(hk, f"ut{side}", 0.8, 1.75, 4, 0.3 * s, 0.0, r=0.07, len_scale=0.6)
    for t in range(3):
        hk.box(f"inc{t}", (0.06, 0.08, 0.1), (2.28, -0.14 + 0.14 * t, -0.02), "w", lod=LOD_DETAIL)
    # schwerer, tiefer Unterkiefer
    hk.box("jaw", (2.2, 0.7, 0.52), (1.1, 0, -0.27), "g", jaw=True)
    hk.box("jawang", (0.6, 0.74, 0.3), (0.2, 0, -0.6), "g", jaw=True)
    hk.box("jawbot", (1.8, 0.56, 0.04), (1.15, 0, -0.54), "b", jaw=True)
    hk.box("jawin", (2.0, 0.58, 0.03), (1.15, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (1.3, 0.3, 0.05), (1.0, 0, 0.03), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (2.05, 0.04, 0.07), (1.1, 0.35 * s, 0.0), "bd", jaw=True)
        hk.box(f"mass{side}", (0.7, 0.06, 0.5), (0.32, 0.37 * s, -0.26), "gl", jaw=True)
        hk.pyramid(f"lfang{side}", (0.15, 0.13, 0.42), (1.86, 0.33 * s, 0.2), "w", jaw=True, rot_=pitch(8))
        teeth_row(hk, f"lt{side}", 0.9, 1.65, 3, 0.29 * s, 0.0, r=0.065, down=False, jaw=True, len_scale=0.6)
    hk.box("throat", (0.7, 0.8, 0.44), (-0.2, 0, -0.3), "b", j=hk.parent)
    hk.set_anchor("skull_top", (0.25, 0, 1.2))
    return hk


def stout_legs(d, stride=7.0, lift=0.15):
    """Stämmige, dicke Beine unter dem Körper; stumpfe Zehen mit dunklen Hufkappen."""
    strip_spine(d)
    for side, s in SIDES:
        st = stride if side == "L" else -stride
        # ---------------- Hinterbein
        H = (-2.0, s * 0.46, 2.38)
        K, A, F = [_rot_about((x, s * 0.48, z + lift * f), H, st)
                   for x, z, f in ((-1.6, 1.45, 0.5), (-2.05, 0.62, 1.0), (-1.92, 0.16, 1.0))]
        ju, jl, jf = f"LegUpper{side}", f"LegLower{side}", f"Foot{side}"
        d.joint(ju, "Body", H)
        d.joint(jl, ju, K)
        d.joint(jf, jl, A)
        d.box(f"haunch{side}", (1.0, 0.32, 0.85), vadd(H, (-0.05, s * 0.06, -0.12)), "g", ju)
        d.beam(f"thigh{side}", vadd(H, (-0.05, 0, -0.1)), K, 0.52, 0.82, "g", ju, up=(1, 0, 0))
        d.box(f"hmus{side}", (0.55, 0.03, 0.45), vadd(H, (0.0, s * 0.235, -0.3)), "gl", ju)
        d.box(f"hstr{side}", (0.14, 0.03, 0.5), vadd(H, (-0.3, s * 0.235, -0.1)), "gd", ju, lod=LOD_DETAIL)
        d.beam(f"shin{side}", K, A, 0.46, 0.54, "g", jl, up=(1, 0, 0), extend=0.12)
        d.box(f"knee{side}", (0.22, 0.34, 0.22), vadd(K, (0.08, 0, 0)), "gd", jl, lod=LOD_DETAIL)
        d.beam(f"meta{side}", A, vadd(F, (0, 0, 0.06)), 0.4, 0.42, "g", jf, up=(1, 0, 0), extend=0.08)
        d.box(f"heel{side}", (0.18, 0.3, 0.18), vadd(A, (-0.08, 0, 0)), "gd", jf)
        _hoof_foot(d, f"h{side}", F, s, jf, 0.46, 0.4)
        # ---------------- Vorderbein
        S = (0.78, s * 0.5, 2.62)
        E, W, Q = [_rot_about((x, s * 0.52, z + lift * f), S, -st)
                   for x, z, f in ((0.5, 1.55, 0.5), (0.72, 0.42, 1.0), (0.82, 0.16, 1.0))]
        fu, fl, ff = f"FrontUpper{side}", f"FrontLower{side}", f"FrontFoot{side}"
        d.joint(fu, "Body", S)
        d.joint(fl, fu, E)
        d.joint(ff, fl, W)
        d.beam(f"uarm{side}", vadd(S, (0.12, 0, 0.45)), E, 0.54, 0.88, "g", fu, up=(1, 0, 0))
        d.box(f"delt{side}", (0.55, 0.04, 0.7), vadd(S, (0.02, s * 0.235, -0.25)), "gl", fu, rot=pitch(-15))
        d.box(f"tric{side}", (0.34, 0.36, 0.5), vadd(E, (-0.18, 0, 0.36)), "g", fu)
        d.beam(f"farm{side}", E, W, 0.5, 0.56, "g", fl, up=(1, 0, 0), extend=0.1)
        d.box(f"fmus{side}", (0.12, 0.34, 0.5), vadd(vlerp(E, W, 0.32), (0.22, 0, 0)), "gl", fl)
        d.box(f"elbow{side}", (0.22, 0.34, 0.22), vadd(E, (-0.19, 0, 0)), "gd", fl, lod=LOD_DETAIL)
        d.beam(f"wrist{side}", W, vadd(Q, (0, 0, 0.08)), 0.46, 0.42, "g", ff, up=(1, 0, 0), extend=0.06)
        _hoof_foot(d, f"f{side}", Q, s, ff, 0.52, 0.46)


def _hoof_foot(d, pre, F, s, j, length, width):
    """Breiter Fuss mit 4 stumpfen Zehen und dunklen Hufkappen."""
    d.box(f"{pre}foot", (length, width, 0.2), (F[0] + 0.08, F[1], F[2] - 0.06), "g", j)
    d.box(f"{pre}pad", (length * 0.8, width * 0.85, 0.03), (F[0] + 0.06, F[1], F[2] - 0.145), "bd", j,
          lod=LOD_DETAIL)
    for t in range(4):
        dy = (-0.15 + 0.3 * t / 3) * s * width / 0.42
        x = F[0] + 0.08 + length / 2 + 0.04 - (0.04 if t in (0, 3) else 0.0)
        d.box(f"{pre}toe{t}", (0.14, 0.11, 0.14), (x, F[1] + dy, F[2] - 0.08), "g", j, lod=LOD_DETAIL)
        d.box(f"{pre}hoof{t}", (0.1, 0.12, 0.12), (x + 0.1, F[1] + dy, F[2] - 0.09), "gdd", j)


def tail(d):
    """Mittellanger, dicker, hängender Schwanz mit Querstreifen."""
    a, b, c, e = P(-2.6, 2.78), P(-3.2, 2.45), P(-3.8, 1.85), P(-4.22, 1.42)
    d.beam("tail0", a, b, 0.38, 0.4, "g", "Tail1", extend=0.1)
    d.beam("tail1", b, c, 0.29, 0.3, "g", "Tail2", extend=0.08)
    d.beam("tail2", c, e, 0.2, 0.21, "g", "Tail3", extend=0.06)
    d.box("tailtip", (0.18, 0.18, 0.18), vadd(e, (-0.05, 0, -0.05)), "gdd", "Tail3", rot=pitch(-45))
    for i, (p, q, w, j) in enumerate(((a, b, 0.4, "Tail1"), (b, c, 0.31, "Tail2"))):
        m = vlerp(p, q, 0.5)
        d.beam(f"tstr{i}", vadd(m, (0.06, 0, 0.06)), vadd(m, (-0.06, 0, -0.06)), w + 0.02, w * 0.7, "gd", j,
               lod=LOD_DETAIL)


RECIPE = dict(
    id="Andrewsarchus",
    plan="Ceratopsian",
    # ca. 3.5 m lang, 1.8 m Schulterhöhe – der Schädel allein über 80 cm; modelliert ca. 8.6 x 4 Einheiten
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=dict(pts=SPINE_PTS, wh=SPINE_WH, n_tail=3, n_body=2, n_neck=1),
        tail_joints=3, hip_x=-2.0, shoulder_u=0.85,
        top_stripe=False, stripes_on=(), scales_on=(), muscles_on=(), belly_on=(),
    ),
    head=C(skull, scale=1.05, tilt=-6, jaw_open=7),
    limbs=[C(stout_legs, stride=7, lift=-0.3)],
    features=[],
    extras=[torso, neck_mane, tail],
)


def build():
    return assemble(RECIPE)
