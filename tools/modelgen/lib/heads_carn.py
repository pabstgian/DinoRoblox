"""Fleischfresser-Köpfe als eigene Archetypen (nicht nur Parameter des Rex-Kopfs).

Jeder Kopf hat einen eigenen Aufbau und eine eigene Seiten-Silhouette und nutzt Keile (WedgePart) und
Pyramiden (CornerWedgePart) für schräge, spitze und keilförmige Flächen:

    tyrant_skull       tief, hinten sehr breit, Augen nach vorn, kurze hohe Schnauze, wuchtiger Kiefer
    carcharo_skull     lang, niedrig, schmal, im Profil ein Dreieck (Keil-Oberseite), Klingenzähne, Augenwülste
    abeli_skull        sehr kurz und hoch, stumpf-runde Nase, Höcker-Schädel; horns="bull"/"dome"/"nose"
    spino_skull        lange Röhren-Schnauze, aufgebogene Rosette, Nasenlöcher weit hinten, Kamm, Kegelzähne
    raptor_skull       niedrig, lang, aufgebogene Schnauze, grosses Auge; troodont=True: kurz + Riesenauge
    basal_skull        leicht, spitz, Knick + Lücke im Oberkiefer; crest="double"/"fan"/"ridge"/"helmet"
    megalo_skull       mittellang, vorne tiefer als hinten, überhängende Oberkiefer-Spitze
    synapsid_skull     Dimetrodon: hoch, kurz, Säbel-Eckzähne, ungleiche Zähne, Schläfenfenster
    rauisuchian_skull  Postosuchus: hoch, schmal, tief, gewölbte Nase
    monitor_skull      Megalania: flach, lang, gespaltene Zunge
    bird_skull         Archaeopteryx: klein, rund, kurze bezahnte Schnauze, grosses Auge

Gemeinsam: Gelenke Head + Jaw (HeadKit wie in heads.py), Anker über _std_anchors (brow_L/R, cheek_L/R, eye_L/R,
nose, skull_top, skull_back, snout_top, jaw_tip) -> horns, feather_crest, head_crest usw. funktionieren weiter.
Parameter aller Köpfe: at, scale, snout, width, height, tilt, jaw_open, teeth, eye_size, tooth_len, throat.
Reine theropod_head-Parameter (brow_horns, bumps, nose_ridge, eyes_top) werden angenommen und ignoriert, damit
Hybride mit head_kw weiter bauen.
"""
import math

from .core import (IDENT, pitch, yaw, roll, rot, flip_down, mmul, mvec, vadd, vmul, cycle, rot_to_dir,
                   TOOTH_TILT, LOD_CORE, LOD_DETAIL, SIDES, WEDGE_BACK, WEDGE_UNDER_BACK, WEDGE_UNDER_FWD,
                   GABLE_L, GABLE_R, GABLE_DOWN_L, GABLE_DOWN_R)
from .heads import HeadKit, _std_anchors, _throat, _n_teeth, SQ2

LEGACY_KEYS = ("brow_horns", "bumps", "nose_ridge", "eyes_top")


def _legacy(kw, fn):
    bad = [k for k in kw if k not in LEGACY_KEYS]
    if bad:
        raise TypeError(f"{fn}() kennt die Parameter {bad} nicht")


# ---------------------------------------------------------------- Bausteine
def hgable(hk, name, size, at, role="g", down=False, jaw=False, lod=LOD_CORE, stretch=True):
    """Satteldach (2 Keile) kopf-lokal, First entlang X. size=(Länge, Gesamtbreite, Höhe)."""
    L, W, H = size
    cx = at[0]
    if stretch:
        a, b = hk.X(cx - L / 2), hk.X(cx + L / 2)
        L, cx = b - a, (a + b) / 2
    for side, s in SIDES:
        wr = (GABLE_DOWN_L if s > 0 else GABLE_DOWN_R) if down else (GABLE_L if s > 0 else GABLE_R)
        hk.box(name + side, (W / 2 * hk.width, L, H * hk.height), (cx, at[1] + s * W / 4, at[2]), role, rot_=wr,
               jaw=jaw, lod=lod, stretch=False, shape="wedge", uniform=True)


def fang(hk, name, x, y, z, length, rx=0.06, ry=None, down=True, back=0.0, jaw=False, role="w", lod=LOD_DETAIL):
    """Pyramiden-Zahn. rx/ry = halbe Basis (ry klein = flache Klinge), back = Krümmung nach hinten (Grad)."""
    ry = rx * 0.75 if ry is None else ry
    zc = z - length / 2 if down else z + length / 2
    rr = mmul(pitch(-back), flip_down()) if down else pitch(back)
    hk.box(name, (rx * SQ2, ry * SQ2, length), (x, y, zc), role, rot_=rr, jaw=jaw, lod=lod, shape="pyramid",
           uniform=True)


def fang_row(hk, prefix, x0, x1, n, y, z, lens, rx=0.06, ry=None, down=True, jaw=False, back=0.0, jitter=1.0,
             zfn=None, len_scale=1.0, lod=LOD_DETAIL):
    """Zahnreihe; Anzahl passt sich der Schnauzen-Streckung an. zfn(x) = Zahnfleisch-Höhe an x (optional)."""
    n = _n_teeth(n, hk, x0, x1)
    for t in range(n):
        x = x0 + (x1 - x0) * (t / (n - 1) if n > 1 else 0.5)
        fang(hk, f"{prefix}{t}", x, y, zfn(x) if zfn else z, cycle(lens, t) * len_scale, rx, ry, down,
             back + jitter * cycle(TOOTH_TILT, t), jaw, lod=lod)


def carn_eye(hk, side, s, x, z, y, size=1.0, look=0.0, round_pupil=False, socket="gdd"):
    """Auge (4 Teile wie beim Rex). look = Grad nach vorne gedreht (Tyrannen schauen nach vorn)."""
    Rr = yaw(-s * look)

    def P(dx, dy, dz):
        v = mvec(Rr, (dx, s * dy, dz))
        return (x + v[0], s * y + v[1], z + v[2])
    k = size
    hk.box(f"sock{side}", (0.3 * k, 0.04, 0.24 * k), P(0, 0, 0), socket, rot_=Rr, stretch=False, uniform=True)
    hk.box(f"eye{side}", (0.22 * k, 0.05, 0.17 * k), P(0, 0.013, 0), "am", rot_=Rr, stretch=False, uniform=True)
    pup = (0.1 * k, 0.06, 0.1 * k) if round_pupil else (0.06 * k, 0.06, 0.15 * k)
    hk.box(f"pup{side}", pup, P(0.02 * k, 0.02, 0), "k", rot_=Rr, stretch=False, uniform=True)
    hk.box(f"shine{side}", (0.04 * k, 0.066, 0.04 * k), P(-0.05 * k, 0.024, 0.05 * k), "w", rot_=Rr, stretch=False,
           uniform=True, lod=LOD_DETAIL)
    hk.set_anchor(f"eye_{side}", (x, s * y, z), stretch=False)


def lower_jaw(hk, L, W, H, x_from=0.0, tongue=0.6, lip=True, scale_row=True, bot=True):
    """Unterkiefer-Grundkörper (am Kiefergelenk geöffnet): Knochen, Bauchseite, Mund innen, Zunge, Lippen."""
    xc = x_from + L / 2
    hk.box("jaw", (L, W, H), (xc, 0, -H / 2), "g", jaw=True)
    if bot:
        hk.box("jawbot", (L * 0.86, W * 0.74, 0.04), (xc - L * 0.04, 0, -H - 0.015), "b", jaw=True)
    hk.box("jawin", (L * 0.95, W * 0.84, 0.04), (xc, 0, 0.005), "pd", jaw=True)
    if tongue:
        hk.box("tongue", (L * tongue, W * 0.5, 0.06), (x_from + L * tongue * 0.6, 0, 0.04), "p", jaw=True)
    for side, s in SIDES:
        if lip:
            hk.box(f"jlip{side}", (L * 0.94, 0.04, 0.06), (xc, (W / 2 + 0.005) * s, 0.0), "bd", jaw=True)
        if scale_row:
            hk.box(f"jscale{side}", (L * 0.36, 0.04, 0.07), (x_from + L * 0.4, (W / 2 + 0.008) * s, -H * 0.5), "gd",
                   jaw=True, lod=LOD_DETAIL)


def _lips(hk, L, xc, y, z=0.0, scale_row=True):
    for side, s in SIDES:
        hk.box(f"lip{side}", (L, 0.04, 0.07), (xc, y * s, z), "bd")
        if scale_row:
            hk.box(f"sscale{side}", (L * 0.3, 0.04, 0.09), (xc + L * 0.12, (y + 0.003) * s, z + 0.2), "gd",
                   lod=LOD_DETAIL)


def _kit(d, at, scale, snout, width, height, tilt, jaw_open, x0):
    return HeadKit(d, at, scale, snout, width, height, tilt, jaw_open, x0=x0)


# ---------------------------------------------------------------- Tyrannosaurier
def tyrant_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=20.0, teeth=True,
                 eye_size=1.0, tooth_len=1.0, throat=True, look=30.0, bosses=True, **legacy):
    """Tyrannosaurier: tiefer Kasten-Hinterkopf, hinten sehr breit mit Wangenflügeln, Augen nach vorn
    gerichtet (look), kurze hohe Schnauze mit Keil-Stirn und stumpfer Nase, raue Nasenhöcker,
    Postorbital-Buckel (bosses), dicke Bananen-Zähne, tiefer Unterkiefer mit Keil-Kinn."""
    _legacy(legacy, "tyrant_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.85)
    hk.box("cran", (1.0, 1.04, 0.84), (0.36, 0, 0.38), "g")
    hk.box("crantop", (0.62, 0.56, 0.07), (0.28, 0, 0.83), "gd")
    hk.box("snout", (0.78, 0.66, 0.46), (1.2, 0, 0.2), "g")
    hk.box("snoutw", (1.0, 0.6, 0.4), (1.1, 0, 0.63), "g", shape="wedge")
    hk.box("tip", (0.2, 0.56, 0.4), (1.68, 0, 0.19), "g")
    hk.box("tipw", (0.2, 0.52, 0.1), (1.68, 0, 0.44), "g", shape="wedge")
    hk.box("roof", (1.7, 0.6, 0.05), (0.9, 0, -0.03), "p")
    for k, x in enumerate((0.82, 1.04, 1.26, 1.46)):
        z = 0.83 - 0.4 * (x - 0.6) / 1.0 + 0.03
        hk.box(f"bump{k}", (0.13, 0.16, 0.07), (x, 0, z), "gdd", rot_=pitch(-22), lod=LOD_DETAIL, uniform=True)
    for side, s in SIDES:
        hk.box(f"jugal{side}", (0.6, 0.14, 0.34), (0.3, 0.56 * s, 0.16), "gd", stretch=False)
        hk.box(f"jugalh{side}", (0.16, 0.14, 0.16), (0.18, 0.6 * s, -0.07), "gdd", rot_=flip_down(), stretch=False,
               shape="pyramid", uniform=True, lod=LOD_DETAIL)
        hk.box(f"brow{side}", (0.36, 0.2, 0.12), (0.7, 0.42 * s, 0.72), "gd", stretch=False)
        if bosses:
            hk.box(f"boss{side}", (0.3, 0.2, 0.16), (0.48, 0.4 * s, 0.84), "gdd", stretch=False)
            hk.box(f"bosst{side}", (0.18, 0.16, 0.14), (0.48, 0.4 * s, 0.98), "gdd", stretch=False, shape="pyramid",
                   uniform=True, lod=LOD_DETAIL)
        carn_eye(hk, side, s, 0.76, 0.52, 0.5, 0.95 * eye_size, look=look)
        hk.box(f"nos{side}", (0.08, 0.1, 0.1), (1.69, 0.2 * s, 0.32), "k", lod=LOD_DETAIL)
        if teeth:
            fang_row(hk, f"ut{side}", 0.22, 1.52, 8, 0.27 * s, -0.04, (0.2, 0.28, 0.22, 0.3, 0.24, 0.27, 0.2, 0.24),
                     0.085, 0.075, back=4, len_scale=tooth_len)
    _lips(hk, 1.62, 0.9, 0.335)
    if teeth:
        for t, (y, ln) in enumerate(((-0.18, 0.14), (-0.06, 0.18), (0.06, 0.18), (0.18, 0.14))):
            fang(hk, f"utf{t}", 1.7, y, -0.04, ln * tooth_len, 0.06)
    # Unterkiefer: tief, hinten am tiefsten (Keil zum Kinn), Kaumuskel-Höcker
    lower_jaw(hk, 1.74, 0.78, 0.3)
    hk.box("jawdeep", (0.75, 0.8, 0.2), (0.32, 0, -0.39), "g", jaw=True)
    hk.box("jawtaper", (0.8, 0.72, 0.2), (1.09, 0, -0.39), "g", jaw=True, shape="wedge", rot_=WEDGE_UNDER_BACK)
    for side, s in SIDES:
        hk.box(f"suran{side}", (0.5, 0.06, 0.2), (0.32, 0.41 * s, -0.24), "gd", jaw=True)
        if teeth:
            fang_row(hk, f"lt{side}", 0.36, 1.56, 7, 0.25 * s, 0.0, (0.17, 0.22, 0.19, 0.23, 0.18, 0.21, 0.16), 0.075,
                     down=False, jaw=True, back=4, len_scale=tooth_len)
    if teeth:
        for t, (y, ln) in enumerate(((-0.13, 0.13), (0.0, 0.16), (0.13, 0.13))):
            fang(hk, f"ltf{t}", 1.66, y, 0.0, ln * tooth_len, 0.055, down=False, jaw=True)
    if throat:
        _throat(hk, (0.7, 0.72, 0.36), (-0.15, 0, -0.26))
    _std_anchors(hk, brow=(0.6, 0.4, 0.86), nose=(1.66, 0, 0.46), skull_top=(0.36, 0, 0.84),
                 skull_back=(-0.1, 0, 0.64), cheek=(0.3, 0.63, 0.16), snout_top=(1.1, 0, 0.64),
                 jaw_tip=(1.72, 0, -0.12))
    return hk


# ---------------------------------------------------------------- Carcharodontosaurier / Allosaurier
def carcharo_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=20.0, teeth=True,
                   eye_size=1.0, tooth_len=1.0, throat=True, brow_ridge=True, chin=True, **legacy):
    """Carcharodontosaurier/Allosaurier: lang, niedrig, schmal; die Oberseite ist ein einziger langer Keil
    (Profil = Dreieck), raue Augenwülste (brow_ridge), dunkles Schädelfenster, flache Klingenzähne,
    schlanker Unterkiefer mit eckigem Kinn (chin)."""
    _legacy(legacy, "carcharo_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.6)
    hk.box("cran", (0.82, 0.64, 0.5), (0.26, 0, 0.22), "g")
    hk.box("snout", (1.45, 0.5, 0.26), (1.32, 0, 0.1), "g")
    hk.box("tip", (0.2, 0.4, 0.22), (2.12, 0, 0.09), "g")
    hk.box("topw", (2.3, 0.5, 0.58), (1.0, 0, 0.52), "g", shape="wedge")
    hk.box("topwline", (1.4, 0.16, 0.05), (0.55, 0, 0.66), "gd", rot_=pitch(-14), lod=LOD_DETAIL)
    hk.box("roof", (1.95, 0.44, 0.05), (1.1, 0, -0.03), "p")
    for k, x in enumerate((0.95, 1.3, 1.65)):
        z = 0.23 + 0.58 * (2.15 - x) / 2.3 + 0.02
        hk.box(f"bump{k}", (0.14, 0.12, 0.06), (x, 0, z), "gdd", rot_=pitch(-14), lod=LOD_DETAIL, uniform=True)
    for side, s in SIDES:
        if brow_ridge:
            hk.box(f"brow{side}", (0.5, 0.16, 0.13), (0.4, 0.28 * s, 0.62), "gdd", stretch=False)
            for k, x in enumerate((0.28, 0.5)):
                hk.box(f"browk{side}{k}", (0.13, 0.12, 0.13), (x, 0.28 * s, 0.73), "gdd", stretch=False,
                       shape="pyramid", uniform=True, lod=LOD_CORE if k == 0 else LOD_DETAIL)
        carn_eye(hk, side, s, 0.38, 0.4, 0.32, 0.95 * eye_size)
        hk.box(f"fen{side}", (0.55, 0.03, 0.14), (0.98, 0.255 * s, 0.16), "gdd")
        hk.box(f"nos{side}", (0.1, 0.06, 0.05), (1.98, 0.2 * s, 0.22), "k", lod=LOD_DETAIL)
        if teeth:
            fang_row(hk, f"ut{side}", 0.2, 2.0, 12, 0.22 * s, -0.03,
                     (0.15, 0.2, 0.17, 0.22, 0.16, 0.21, 0.18, 0.2, 0.16, 0.19, 0.15, 0.17), 0.085, 0.025, back=10,
                     len_scale=tooth_len)
    _lips(hk, 1.95, 1.05, 0.255)
    if teeth:
        for t, y in enumerate((-0.12, 0.0, 0.12)):
            fang(hk, f"utf{t}", 2.14, y, -0.03, (0.15, 0.18, 0.15)[t] * tooth_len, 0.06, 0.03, back=8)
    lower_jaw(hk, 2.06, 0.46, 0.2)
    if chin:
        hk.box("chin", (0.32, 0.44, 0.1), (1.88, 0, -0.24), "g", jaw=True)
    for side, s in SIDES:
        if teeth:
            fang_row(hk, f"lt{side}", 0.4, 1.95, 11, 0.2 * s, 0.0,
                     (0.13, 0.17, 0.14, 0.18, 0.13, 0.16, 0.14, 0.17, 0.13, 0.15, 0.12), 0.075, 0.022, down=False,
                     jaw=True, back=10, len_scale=tooth_len)
    if throat:
        _throat(hk, (0.6, 0.56, 0.3), (-0.15, 0, -0.22))
    _std_anchors(hk, brow=(0.4, 0.28, 0.7), nose=(1.95, 0, 0.3), skull_top=(0.2, 0, 0.74),
                 skull_back=(-0.12, 0, 0.6), cheek=(0.1, 0.33, 0.12), snout_top=(1.1, 0, 0.52),
                 jaw_tip=(2.05, 0, -0.1))
    return hk


# ---------------------------------------------------------------- Abelisaurier / Ceratosaurier
def abeli_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=18.0, teeth=True,
                eye_size=1.0, tooth_len=1.0, throat=True, horns=None, horn_len=1.0, horn_role="b", knobs=True,
                **legacy):
    """Abelisaurier: sehr kurz und hoch, stumpf-runde Nase (Keil oben + unten), rauer Höcker-Schädel (knobs),
    kleines tief liegendes Auge unter schwerer Braue, kurzer Kiefer mit kurzen Zähnen.
    horns: None, "bull" (Carnotaurus: dicke Stierhörner seitlich-aufwärts), "dome" (Majungasaurus:
    Stirnkuppel), "nose" (Ceratosaurus: Nasenhorn-Klinge + kleine Tränenbein-Hörner). horn_len skaliert."""
    _legacy(legacy, "abeli_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.55)
    hk.box("cran", (0.72, 0.82, 0.82), (0.22, 0, 0.36), "g")
    hk.box("snout", (0.6, 0.64, 0.74), (0.85, 0, 0.3), "g")
    hk.box("tip", (0.14, 0.56, 0.46), (1.22, 0, 0.26), "g")
    hk.box("tipw", (0.22, 0.6, 0.18), (1.2, 0, 0.58), "g", shape="wedge")
    hk.box("tipu", (0.14, 0.56, 0.1), (1.22, 0, -0.02), "g", shape="wedge", rot_=WEDGE_UNDER_BACK)
    hk.box("crantop", (0.5, 0.5, 0.06), (0.25, 0, 0.79), "gd")
    hk.box("roof", (1.12, 0.56, 0.05), (0.62, 0, -0.06), "p")
    if knobs:
        for k, (x, y, z) in enumerate(((0.02, 0.0, 0.8), (0.3, 0.18, 0.81), (0.3, -0.18, 0.81), (0.78, 0.0, 0.69),
                                       (1.0, 0.12, 0.67), (1.0, -0.12, 0.67))):
            hk.box(f"knob{k}", (0.12, 0.12, 0.1), (x, y, z + 0.05), "gdd", shape="pyramid", uniform=True,
                   stretch=x > 0.55, lod=LOD_CORE if k in (0, 3) else LOD_DETAIL)
    for side, s in SIDES:
        hk.box(f"brow{side}", (0.36, 0.18, 0.14), (0.42, 0.38 * s, 0.62), "gd", stretch=False)
        carn_eye(hk, side, s, 0.42, 0.47, 0.41, 0.68 * eye_size)
        hk.box(f"cheek{side}", (0.4, 0.06, 0.3), (0.1, 0.42 * s, 0.14), "gd", stretch=False)
        hk.box(f"nos{side}", (0.08, 0.06, 0.08), (1.25, 0.2 * s, 0.38), "k", lod=LOD_DETAIL)
        if teeth:
            fang_row(hk, f"ut{side}", 0.15, 1.12, 7, 0.27 * s, -0.06, (0.11, 0.15, 0.12, 0.14, 0.11, 0.13, 0.1), 0.06,
                     back=6, len_scale=tooth_len)
    _lips(hk, 1.15, 0.62, 0.325, z=-0.04)
    if teeth:
        for t, y in enumerate((-0.14, 0.0, 0.14)):
            fang(hk, f"utf{t}", 1.22, y, -0.05, (0.11, 0.13, 0.11)[t] * tooth_len, 0.05)
    lower_jaw(hk, 1.2, 0.6, 0.24)
    for side, s in SIDES:
        if teeth:
            fang_row(hk, f"lt{side}", 0.3, 1.1, 6, 0.24 * s, 0.0, (0.1, 0.13, 0.11, 0.12, 0.1, 0.12), 0.055, down=False,
                     jaw=True, back=6, len_scale=tooth_len)
    if throat:
        _throat(hk, (0.62, 0.66, 0.34), (-0.14, 0, -0.24))
    _std_anchors(hk, brow=(0.42, 0.4, 0.8), nose=(1.12, 0, 0.62), skull_top=(0.25, 0, 0.82),
                 skull_back=(-0.12, 0, 0.62), cheek=(0.1, 0.44, 0.14), snout_top=(0.85, 0, 0.7),
                 jaw_tip=(1.2, 0, -0.1))
    hl = horn_len
    if horns == "bull":
        from .features import curved_horn
        for side, s in SIDES:
            hk.box(f"hbase{side}", (0.42, 0.3, 0.22), (0.44, 0.36 * s, 0.74), "gd", stretch=False)
            curved_horn(d, f"bull{side}", hk.p((0.44, 0.42 * s, 0.8), stretch=False), hk.dir((0.12, s * 0.95, 0.22)),
                        0.72 * hl * scale, 0.28 * scale, segs=2, curve=28, role=horn_role, tip_role="w",
                        collar_role="gdd", j=hk.joint, taper=0.6)
    elif horns == "dome":
        hk.box("dome0", (0.42, 0.36, 0.14 * hl), (0.45, 0, 0.84 + 0.07 * hl), "gd", stretch=False)
        hk.box("dome1", (0.28, 0.24, 0.12 * hl), (0.45, 0, 0.84 + 0.2 * hl), horn_role, stretch=False)
        hk.box("domet", (0.18, 0.16, 0.12 * hl), (0.45, 0, 0.84 + 0.32 * hl), "gdd", stretch=False,
               shape="pyramid", uniform=True)
    elif horns == "nose":
        hk.box("nhorn", (0.34, 0.08, 0.26 * hl), (0.95, 0, 0.67 + 0.13 * hl), horn_role, shape="wedge",
               rot_=WEDGE_BACK)
        hk.box("nhornb", (0.4, 0.12, 0.06), (0.95, 0, 0.69), "gdd")
        for side, s in SIDES:
            hk.box(f"lhorn{side}", (0.14, 0.12, 0.18 * hl), (0.6, 0.3 * s, 0.86), "gdd", stretch=False,
                   shape="pyramid", uniform=True)
    elif horns is not None:
        raise ValueError(f"abeli_skull: horns='{horns}' unbekannt (None/bull/dome/nose)")
    return hk


# ---------------------------------------------------------------- Spinosaurier
def spino_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=16.0, teeth=True,
                eye_size=1.0, tooth_len=1.0, throat=True, crest=True, rosette=1.0, **legacy):
    """Spinosaurier: niedriger Hinterkopf, lange schmale Röhren-Schnauze in 2 Stufen (Kerbe vor der Spitze),
    breite, nach oben gebogene Rosette (rosette = Grösse), Nasenlöcher weit hinten vor den Augen,
    Kamm auf der Stirn (crest), gerade verzahnte Kegelzähne, lange Fangzähne in der Rosette."""
    _legacy(legacy, "spino_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.55)
    r = rosette
    hk.box("cran", (0.72, 0.58, 0.46), (0.2, 0, 0.21), "g")
    hk.box("crantop", (0.5, 0.36, 0.06), (0.2, 0, 0.46), "gd")
    hk.box("cranw", (0.5, 0.48, 0.14), (0.6, 0, 0.33), "g", shape="wedge")
    hk.box("snout", (0.92, 0.4, 0.28), (1.01, 0, 0.12), "g")
    hk.box("snout2", (0.86, 0.3, 0.2), (1.88, 0, 0.08), "g")
    hk.box("rosette", (0.34, 0.44 * r, 0.28 * r), (2.44, 0, 0.13), "g", rot_=pitch(10))
    hk.box("rosettew", (0.3, 0.4 * r, 0.1 * r), (2.44, 0, 0.32), "g", shape="wedge", rot_=WEDGE_BACK)
    hk.box("snouttop", (1.3, 0.16, 0.05), (1.35, 0, 0.255), "gd", lod=LOD_DETAIL)
    hk.box("roof", (2.4, 0.28, 0.05), (1.3, 0, -0.03), "p")
    if crest:
        hk.box("crest", (0.32, 0.07, 0.16), (0.5, 0, 0.52), "gd", stretch=False)
        hk.box("crestw", (0.42, 0.07, 0.16), (0.86, 0, 0.44), "gd", shape="wedge", stretch=False)
    for side, s in SIDES:
        carn_eye(hk, side, s, 0.3, 0.34, 0.29, 0.8 * eye_size)
        hk.box(f"brow{side}", (0.3, 0.12, 0.07), (0.3, 0.25 * s, 0.47), "gd", stretch=False)
        hk.box(f"cheek{side}", (0.36, 0.05, 0.2), (0.05, 0.3 * s, 0.13), "gd", stretch=False)
        hk.box(f"nos{side}", (0.14, 0.05, 0.05), (0.84, 0.14 * s, 0.31), "k", stretch=False, lod=LOD_DETAIL)
        hk.box(f"lip{side}", (0.92, 0.04, 0.05), (1.01, 0.205 * s, 0.0), "bd")
        hk.box(f"lip2{side}", (0.86, 0.04, 0.05), (1.88, 0.155 * s, 0.0), "bd")
        if teeth:
            fang_row(hk, f"ut{side}", 0.62, 2.2, 9, 0.15 * s, -0.02, (0.14, 0.18, 0.15, 0.19, 0.16, 0.18, 0.15),
                     0.05, 0.05, jitter=0.0, len_scale=tooth_len)
            for k, x in enumerate((2.36, 2.52)):
                fang(hk, f"rf{side}{k}", x, 0.19 * s * r, -0.02, (0.26, 0.22)[k] * tooth_len, 0.055, 0.055,
                     back=-6, lod=LOD_CORE)
    # Unterkiefer: lang und schlank, vorne ebenfalls verbreitert
    lower_jaw(hk, 2.5, 0.34, 0.16, scale_row=False)
    hk.box("lrosette", (0.3, 0.42 * r, 0.2), (2.38, 0, -0.08), "g", jaw=True)
    for side, s in SIDES:
        hk.box(f"jscale{side}", (0.8, 0.04, 0.06), (1.0, 0.175 * s, -0.08), "gd", jaw=True, lod=LOD_DETAIL)
        if teeth:
            fang_row(hk, f"lt{side}", 0.71, 2.13, 8, 0.14 * s, 0.0, (0.13, 0.17, 0.14, 0.18, 0.15, 0.16), 0.048,
                     0.048, down=False, jaw=True, jitter=0.0, len_scale=tooth_len)
            fang(hk, f"lrf{side}", 2.44, 0.18 * s * r, 0.0, 0.22 * tooth_len, 0.05, 0.05, down=False, jaw=True,
                 back=-8, lod=LOD_CORE)
    if throat:
        _throat(hk, (0.56, 0.5, 0.26), (-0.12, 0, -0.2))
    _std_anchors(hk, brow=(0.3, 0.26, 0.5), nose=(0.85, 0, 0.32), skull_top=(0.2, 0, 0.5),
                 skull_back=(-0.14, 0, 0.38), cheek=(0.05, 0.31, 0.12), snout_top=(1.4, 0, 0.26),
                 jaw_tip=(2.5, 0, -0.08))
    return hk


# ---------------------------------------------------------------- Dromaeosaurier / Troodontiden
def raptor_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=14.0, teeth=True,
                 eye_size=1.0, tooth_len=1.0, throat=True, troodont=False, cheek_feathers=False,
                 feather_roles=("gl", "gd"), **legacy):
    """Raptor-Schädel: niedrig und lang, Stirn fällt als Keil zur Schnauze ab, Schnauze vorne wieder
    aufgebogen (Keil), grosses rundes Auge, viele kleine nach hinten gekrümmte Zähne.
    troodont=True: kurze Schnauze, Riesenauge, gewölbter Hirnschädel (Troodon).
    cheek_feathers=True: 2 Federplatten je Wange nach hinten (Velociraptor, Microraptor)."""
    _legacy(legacy, "raptor_skull")
    sn = snout * (0.62 if troodont else 1.0)
    hk = _kit(d, at, scale, sn, width, height, tilt, jaw_open, 0.5)
    hk.box("cran", (0.66, 0.6, 0.48), (0.2, 0, 0.22), "g")
    if troodont:
        hk.box("cranw", (0.5, 0.54, 0.16), (0.16, 0, 0.53), "g", stretch=False)
        hk.box("crantop", (0.32, 0.36, 0.05), (0.16, 0, 0.62), "gd", stretch=False)
    else:
        hk.box("crantop", (0.44, 0.38, 0.05), (0.18, 0, 0.47), "gd", stretch=False)
    hk.box("cranslope", (0.45, 0.44, 0.15), (0.62, 0, 0.3), "g", shape="wedge", stretch=False)
    hk.box("snout", (1.25, 0.36, 0.2), (1.12, 0, 0.08), "g")
    hk.box("snoutup", (0.62, 0.32, 0.13), (1.44, 0, 0.245), "g", shape="wedge", rot_=WEDGE_BACK)
    hk.box("roof", (1.3, 0.3, 0.05), (1.05, 0, -0.03), "p")
    for side, s in SIDES:
        carn_eye(hk, side, s, 0.3, 0.3 if not troodont else 0.33, 0.305,
                 (1.7 if troodont else 1.3) * eye_size, look=12 if not troodont else 22, round_pupil=True)
        hk.box(f"fen{side}", (0.42, 0.03, 0.1), (0.88, 0.18 * s, 0.1), "gdd")
        hk.box(f"nos{side}", (0.12, 0.05, 0.05), (1.6, 0.17 * s, 0.19), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (1.25, 0.04, 0.05), (1.05, 0.18 * s, 0.0), "bd")
        if teeth:
            fang_row(hk, f"ut{side}", 0.32, 1.7, 12 if troodont else 9, 0.15 * s, -0.02,
                     (0.08, 0.11, 0.09, 0.12, 0.09, 0.1), 0.035 if troodont else 0.04, back=18,
                     len_scale=tooth_len * (0.75 if troodont else 1.0))
        if cheek_feathers:
            for k in range(2):
                p0 = hk.p((0.04 - 0.06 * k, 0.3 * s, 0.3 - 0.12 * k), stretch=False)
                p1 = vadd(p0, hk.dir(((-0.5 + 0.08 * k) * scale, s * 0.16 * scale, (-0.06 - 0.12 * k) * scale)))
                d.beam(f"cfth{side}{k}", p0, p1, 0.03 * scale, 0.16 * scale, feather_roles[k % 2], hk.joint,
                       up=hk.dir((0, 0, 1)))
    lower_jaw(hk, 1.78, 0.34, 0.13)
    for side, s in SIDES:
        if teeth:
            fang_row(hk, f"lt{side}", 0.42, 1.66, 11 if troodont else 8, 0.14 * s, 0.0, (0.07, 0.1, 0.08, 0.1, 0.08),
                     0.035, down=False, jaw=True, back=18, len_scale=tooth_len * (0.75 if troodont else 1.0))
    if throat:
        _throat(hk, (0.46, 0.44, 0.24), (-0.1, 0, -0.18))
    _std_anchors(hk, brow=(0.3, 0.27, 0.5 if not troodont else 0.6), nose=(1.6, 0, 0.27),
                 skull_top=(0.2, 0, 0.5 if not troodont else 0.64), skull_back=(-0.1, 0, 0.4),
                 cheek=(0.05, 0.31, 0.12), snout_top=(1.1, 0, 0.22), jaw_tip=(1.78, 0, -0.06))
    return hk


# ---------------------------------------------------------------- frühe Theropoden (Coelophysis & Co.)
def basal_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=14.0, teeth=True,
                eye_size=1.0, tooth_len=1.0, throat=True, crest=None, crest_size=1.0, crest_role="gd",
                crest_edge="gdd", **legacy):
    """Frühe Theropoden: leichter, spitzer Schädel; Oberkiefer mit Knick und Lücke (subnarial notch):
    die Zwischenkiefer-Spitze hängt tiefer und ist durch eine zahnlose Kerbe abgesetzt.
    crest: None, "double" (Dilophosaurus: 2 halbrunde Längskämme), "fan" (Cryolophosaurus: Querkamm
    über den Augen mit Zacken), "ridge" (Monolophosaurus: ein Längskamm), "helmet" (Guanlong: hoher dünner
    Helmkamm mit Fenstern)."""
    _legacy(legacy, "basal_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.5)
    hk.box("cran", (0.64, 0.52, 0.44), (0.18, 0, 0.2), "g")
    hk.box("maxilla", (1.0, 0.38, 0.24), (1.0, 0, 0.11), "g")
    hk.box("maxw", (1.1, 0.36, 0.16), (0.95, 0, 0.31), "g", shape="wedge")
    hk.box("notch", (0.14, 0.24, 0.08), (1.57, 0, 0.18), "gd")
    hk.box("premax", (0.34, 0.28, 0.22), (1.8, 0, 0.07), "g", rot_=pitch(-10))
    hk.box("premaxt", (0.16, 0.24, 0.16), (2.02, 0, 0.04), "g", shape="pyramid", rot_=pitch(-100), uniform=True)
    hk.box("roof", (1.4, 0.3, 0.05), (0.85, 0, -0.03), "p")
    for side, s in SIDES:
        carn_eye(hk, side, s, 0.28, 0.28, 0.265, 0.95 * eye_size, round_pupil=False)
        hk.box(f"fen{side}", (0.4, 0.03, 0.12), (0.92, 0.19 * s, 0.12), "gdd")
        hk.box(f"nos{side}", (0.1, 0.05, 0.05), (1.86, 0.14 * s, 0.14), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (1.0, 0.04, 0.05), (1.0, 0.19 * s, 0.0), "bd")
        hk.box(f"plip{side}", (0.3, 0.04, 0.05), (1.8, 0.14 * s, -0.04), "bd", rot_=pitch(-10))
        if teeth:
            fang_row(hk, f"ut{side}", 0.3, 1.45, 8, 0.15 * s, -0.01, (0.09, 0.12, 0.1, 0.13, 0.1, 0.11), 0.04,
                     back=12, len_scale=tooth_len)
            fang_row(hk, f"pt{side}", 1.68, 1.92, 3, 0.11 * s, -0.06, (0.13, 0.15, 0.12), 0.04, back=8,
                     len_scale=tooth_len)
    lower_jaw(hk, 1.9, 0.34, 0.13)
    hk.box("jawtip", (0.2, 0.28, 0.1), (1.85, 0, 0.02), "g", jaw=True, rot_=pitch(14))
    for side, s in SIDES:
        if teeth:
            fang_row(hk, f"lt{side}", 0.4, 1.72, 8, 0.14 * s, 0.0, (0.08, 0.1, 0.09, 0.11, 0.09), 0.036, down=False,
                     jaw=True, back=12, len_scale=tooth_len)
    if throat:
        _throat(hk, (0.42, 0.4, 0.22), (-0.1, 0, -0.17))
    _std_anchors(hk, brow=(0.28, 0.25, 0.46), nose=(1.75, 0, 0.22), skull_top=(0.18, 0, 0.44),
                 skull_back=(-0.12, 0, 0.36), cheek=(0.05, 0.27, 0.1), snout_top=(1.0, 0, 0.36),
                 jaw_tip=(1.9, 0, -0.06))
    _basal_crest(hk, crest, crest_size, crest_role, crest_edge)
    return hk


def _basal_crest(hk, crest, cs, role, edge):
    if crest is None:
        return
    if crest == "double":
        for side, s in SIDES:
            y = 0.13 * s
            hk.box(f"crestr{side}", (0.3, 0.04, 0.3 * cs), (0.52, y, 0.4 + 0.15 * cs), role, shape="wedge",
                   rot_=WEDGE_BACK)
            hk.box(f"crestm{side}", (0.5, 0.04, 0.32 * cs), (0.92, y, 0.36 + 0.16 * cs), role)
            hk.box(f"crestf{side}", (0.36, 0.04, 0.3 * cs), (1.35, y, 0.26 + 0.15 * cs), role, shape="wedge")
            hk.box(f"creste{side}", (0.5, 0.05, 0.04), (0.92, y, 0.36 + 0.32 * cs), edge, lod=LOD_DETAIL)
    elif crest == "fan":
        for k, h in enumerate((0.22, 0.32, 0.36, 0.32, 0.22)):
            y = -0.24 + 0.12 * k
            hk.box(f"crest{k}", (0.1, 0.11, h * cs), (0.4, y, 0.42 + h * cs / 2), role, rot_=pitch(-12),
                   stretch=False)
        for k, y in enumerate((-0.12, 0.0, 0.12)):
            hk.box(f"crestz{k}", (0.1, 0.1, 0.12 * cs), (0.37, y, 0.42 + (0.32, 0.36, 0.32)[k] * cs + 0.05 * cs),
                   edge, shape="pyramid", uniform=True, stretch=False, lod=LOD_CORE if k == 1 else LOD_DETAIL)
    elif crest == "ridge":
        hk.box("crestr", (0.3, 0.07, 0.22 * cs), (0.4, 0, 0.42 + 0.11 * cs), role, shape="wedge", rot_=WEDGE_BACK)
        hk.box("crestm", (0.6, 0.07, 0.24 * cs), (0.85, 0, 0.36 + 0.12 * cs), role)
        hk.box("crestf", (0.36, 0.07, 0.22 * cs), (1.33, 0, 0.27 + 0.11 * cs), role, shape="wedge")
        hk.box("creste", (0.6, 0.08, 0.04), (0.85, 0, 0.36 + 0.24 * cs), edge, lod=LOD_DETAIL)
    elif crest == "helmet":
        hk.box("crestr", (0.26, 0.05, 0.44 * cs), (0.2, 0, 0.44 + 0.22 * cs), role, shape="wedge", rot_=WEDGE_BACK)
        hk.box("crestm", (0.84, 0.05, 0.46 * cs), (0.75, 0, 0.36 + 0.23 * cs), role)
        hk.box("crestf", (0.42, 0.05, 0.44 * cs), (1.38, 0, 0.26 + 0.22 * cs), role, shape="wedge")
        for k, x in enumerate((0.6, 0.95)):
            hk.box(f"crestw{k}", (0.18, 0.06, 0.14 * cs), (x, 0, 0.4 + 0.26 * cs), edge, lod=LOD_DETAIL)
    else:
        raise ValueError(f"basal_skull: crest='{crest}' unbekannt (None/double/fan/ridge/helmet)")


# ---------------------------------------------------------------- Megalosaurier
def megalo_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=18.0, teeth=True,
                 eye_size=1.0, tooth_len=1.0, throat=True, overhang=1.0, **legacy):
    """Megalosaurier: mittellang, vorne tiefer als hinten (Zahnreihe fällt als Keil nach vorne ab),
    hohe überhängende Zwischenkiefer-Spitze mit Hakenzähnen (overhang = Stärke), Tränenbein-Buckel,
    Oberseite steigt als Keil nach vorne, schlanker Unterkiefer mit Kinn-Keil."""
    _legacy(legacy, "megalo_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.7)
    ov = overhang
    hk.box("cran", (0.86, 0.74, 0.5), (0.3, 0, 0.23), "g")
    hk.box("snout", (0.92, 0.6, 0.5), (1.15, 0, 0.23), "g")
    hk.box("topw", (1.72, 0.6, 0.28), (0.75, 0, 0.61), "g", shape="wedge", rot_=WEDGE_BACK)
    hk.box("crantop", (0.5, 0.46, 0.06), (0.25, 0, 0.52), "gd")
    hk.box("maxdrop", (0.92, 0.58, 0.16 * ov), (1.15, 0, -0.02 - 0.08 * ov), "g", shape="wedge",
           rot_=WEDGE_UNDER_FWD)
    hk.box("premax", (0.32, 0.56, 0.9 + 0.2 * ov), (1.76, 0, 0.35 - 0.1 * ov), "g")
    hk.box("premaxh", (0.18, 0.44, 0.14), (1.84, 0, -0.1 - 0.2 * ov), "g", shape="wedge",
           rot_=WEDGE_UNDER_FWD)
    hk.box("naskeel", (1.2, 0.1, 0.07), (1.05, 0, 0.6), "gd", rot_=pitch(6))
    hk.box("roof", (1.6, 0.5, 0.05), (0.85, 0, -0.03), "p")

    def gum(x):
        if x < 0.69:
            return -0.02
        if x < 1.61:
            return -0.02 - 0.16 * ov * (x - 0.69) / 0.92
        return -0.02 - 0.2 * ov
    for side, s in SIDES:
        hk.box(f"lacr{side}", (0.2, 0.2, 0.16), (0.76, 0.3 * s, 0.66), "gdd", stretch=False, shape="pyramid",
               uniform=True)
        hk.box(f"brow{side}", (0.4, 0.18, 0.12), (0.52, 0.34 * s, 0.6), "gd", stretch=False)
        carn_eye(hk, side, s, 0.52, 0.42, 0.37, 0.9 * eye_size)
        hk.box(f"fen{side}", (0.5, 0.03, 0.2), (1.05, 0.305 * s, 0.2), "gdd")
        hk.box(f"cheek{side}", (0.4, 0.06, 0.26), (0.12, 0.38 * s, 0.14), "gd", stretch=False)
        hk.box(f"nos{side}", (0.1, 0.06, 0.1), (1.8, 0.285 * s, 0.4), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (0.75, 0.04, 0.06), (0.32, 0.375 * s, 0.0), "bd")
        hk.box(f"lip2{side}", (0.95, 0.04, 0.06), (1.15, 0.305 * s, -0.1 * ov), "bd", rot_=pitch(-10 * ov))
        if teeth:
            fang_row(hk, f"ut{side}", 0.2, 1.55, 9, 0.27 * s, 0.0, (0.16, 0.22, 0.18, 0.24, 0.19, 0.23, 0.17), 0.065,
                     back=8, zfn=gum, len_scale=tooth_len)
    if teeth:
        for t, y in enumerate((-0.18, -0.06, 0.06, 0.18)):
            fang(hk, f"utf{t}", 1.82, y, gum(1.8) - 0.04, (0.18, 0.24, 0.24, 0.18)[t] * tooth_len, 0.055, back=-10,
                 lod=LOD_CORE if t in (1, 2) else LOD_DETAIL)
    lower_jaw(hk, 1.6, 0.54, 0.2)
    hk.box("jawchin", (0.5, 0.5, 0.1), (1.32, 0, -0.24), "g", jaw=True, shape="wedge", rot_=WEDGE_UNDER_FWD)
    for side, s in SIDES:
        if teeth:
            fang_row(hk, f"lt{side}", 0.32, 1.5, 8, 0.24 * s, 0.0, (0.14, 0.18, 0.15, 0.19, 0.15, 0.17), 0.06,
                     down=False, jaw=True, back=8, len_scale=tooth_len)
    if throat:
        _throat(hk, (0.62, 0.64, 0.34), (-0.14, 0, -0.24))
    _std_anchors(hk, brow=(0.52, 0.36, 0.66), nose=(1.76, 0, 0.8), skull_top=(0.3, 0, 0.58),
                 skull_back=(-0.1, 0, 0.44), cheek=(0.12, 0.4, 0.12), snout_top=(1.15, 0, 0.7),
                 jaw_tip=(1.58, 0, -0.1))
    return hk


# ---------------------------------------------------------------- Synapsid (Dimetrodon)
def synapsid_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=14.0, teeth=True,
                   eye_size=1.0, tooth_len=1.0, throat=True, saber=1.0, **legacy):
    """Dimetrodon: hoher kurzer Schädel, Stirn fällt als Keil zur hohen senkrechten Schnauze, Kiefer-Stufe
    unter den Eckzähnen, grosses dunkles Schläfenfenster hinter dem hohen Auge, ungleiche Zähne:
    Schneidezähne, Säbel-Eckzähne (saber = Länge), kleine Backenzähne."""
    _legacy(legacy, "synapsid_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.6)
    hk.box("cran", (0.74, 0.6, 0.8), (0.24, 0, 0.37), "g")
    hk.box("crantop", (0.5, 0.4, 0.06), (0.22, 0, 0.78), "gd")
    hk.box("snout", (0.68, 0.52, 0.5), (0.94, 0, 0.21), "g")
    hk.box("snoutw", (0.8, 0.5, 0.3), (0.9, 0, 0.61), "g", shape="wedge")
    hk.box("tip", (0.14, 0.46, 0.46), (1.35, 0, 0.21), "g")
    hk.box("step", (0.36, 0.5, 0.16), (1.06, 0, -0.1), "g")
    hk.box("stepw", (0.3, 0.48, 0.12), (0.76, 0, -0.08), "g", shape="wedge", rot_=WEDGE_UNDER_BACK)
    hk.box("roof", (1.3, 0.46, 0.05), (0.7, 0, -0.03), "p")
    for side, s in SIDES:
        hk.box(f"temp{side}", (0.34, 0.03, 0.3), (0.04, 0.305 * s, 0.32), "gdd")
        hk.box(f"brow{side}", (0.3, 0.16, 0.08), (0.42, 0.28 * s, 0.72), "gd", stretch=False)
        carn_eye(hk, side, s, 0.42, 0.55, 0.3, 0.85 * eye_size)
        hk.box(f"nos{side}", (0.08, 0.06, 0.1), (1.38, 0.18 * s, 0.36), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (1.25, 0.04, 0.06), (0.66, 0.265 * s, -0.02), "bd")
        if teeth:
            fang(hk, f"saber{side}", 1.08, 0.2 * s, -0.16, 0.36 * saber * tooth_len, 0.08, back=6, lod=LOD_CORE)
            for k, x in enumerate((1.3, 1.38)):
                fang(hk, f"inc{side}{k}", x, (0.17 - 0.09 * k) * s, -0.02, (0.16, 0.2)[k] * tooth_len, 0.045, back=-4)
            fang_row(hk, f"ut{side}", 0.25, 0.9, 5, 0.22 * s, -0.03, (0.07, 0.08, 0.07), 0.04, back=2,
                     len_scale=tooth_len)
    lower_jaw(hk, 1.38, 0.48, 0.2)
    for side, s in SIDES:
        if teeth:
            fang(hk, f"lsaber{side}", 1.24, 0.18 * s, 0.0, 0.2 * saber * tooth_len, 0.06, down=False, jaw=True,
                 back=4, lod=LOD_CORE)
            fang_row(hk, f"lt{side}", 0.35, 1.0, 5, 0.2 * s, 0.0, (0.06, 0.07, 0.06), 0.04, down=False, jaw=True,
                     len_scale=tooth_len)
    if throat:
        _throat(hk, (0.5, 0.52, 0.3), (-0.12, 0, -0.22))
    _std_anchors(hk, brow=(0.42, 0.3, 0.76), nose=(1.35, 0, 0.46), skull_top=(0.24, 0, 0.8),
                 skull_back=(-0.12, 0, 0.62), cheek=(0.08, 0.31, 0.12), snout_top=(0.9, 0, 0.66),
                 jaw_tip=(1.38, 0, -0.1))
    return hk


# ---------------------------------------------------------------- Rauisuchier (Postosuchus)
def rauisuchian_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=18.0,
                      teeth=True, eye_size=1.0, tooth_len=1.0, throat=True, **legacy):
    """Rauisuchier: hoch, schmal und tief wie ein Krokodil-Hochkopf; gewölbte Nase (Keil auf, Keil ab),
    stumpfe hohe Spitze, Knochen-Lid über dem Auge, grosses Schädelfenster, Klingenzähne."""
    _legacy(legacy, "rauisuchian_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.6)
    hk.box("cran", (0.8, 0.5, 0.64), (0.26, 0, 0.3), "g")
    hk.box("crantop", (0.56, 0.32, 0.05), (0.26, 0, 0.62), "gd")
    hk.box("snout", (1.25, 0.4, 0.56), (1.22, 0, 0.26), "g")
    hk.box("archb", (0.62, 0.38, 0.13), (0.94, 0, 0.6), "g", shape="wedge", rot_=WEDGE_BACK)
    hk.box("archf", (0.62, 0.38, 0.13), (1.55, 0, 0.6), "g", shape="wedge")
    hk.box("tip", (0.16, 0.36, 0.44), (1.92, 0, 0.22), "g")
    hk.box("tipw", (0.16, 0.34, 0.1), (1.92, 0, 0.49), "g", shape="wedge")
    hk.box("roof", (1.9, 0.34, 0.05), (1.0, 0, -0.03), "p")
    for side, s in SIDES:
        hk.box(f"palp{side}", (0.28, 0.14, 0.08), (0.42, 0.24 * s, 0.63), "gdd", stretch=False)
        carn_eye(hk, side, s, 0.42, 0.46, 0.25, 0.8 * eye_size)
        hk.box(f"fen{side}", (0.45, 0.03, 0.2), (1.0, 0.205 * s, 0.24), "gdd")
        hk.box(f"nos{side}", (0.08, 0.05, 0.08), (1.95, 0.15 * s, 0.36), "k", lod=LOD_DETAIL)
        if teeth:
            fang_row(hk, f"ut{side}", 0.25, 1.85, 9, 0.17 * s, -0.02, (0.14, 0.2, 0.16, 0.22, 0.17, 0.2, 0.15), 0.07,
                     0.035, back=10, len_scale=tooth_len)
    _lips(hk, 1.85, 0.98, 0.205)
    lower_jaw(hk, 1.95, 0.4, 0.24)
    for side, s in SIDES:
        if teeth:
            fang_row(hk, f"lt{side}", 0.4, 1.8, 8, 0.16 * s, 0.0, (0.12, 0.16, 0.13, 0.17, 0.13), 0.06, 0.03,
                     down=False, jaw=True, back=10, len_scale=tooth_len)
    if throat:
        _throat(hk, (0.52, 0.44, 0.3), (-0.12, 0, -0.22))
    _std_anchors(hk, brow=(0.42, 0.24, 0.66), nose=(1.9, 0, 0.5), skull_top=(0.26, 0, 0.64),
                 skull_back=(-0.12, 0, 0.5), cheek=(0.08, 0.26, 0.12), snout_top=(1.25, 0, 0.66),
                 jaw_tip=(1.95, 0, -0.1))
    return hk


# ---------------------------------------------------------------- Waran (Megalania)
def monitor_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=16.0, teeth=True,
                  eye_size=1.0, tooth_len=1.0, throat=True, tongue_out=1.0, nasal_crest=True, **legacy):
    """Waran: flacher langer Schädel, Oberseite als flacher Keil, kleine Augen unter Knochenplatten, Ohr-Öffnung,
    niedriger Nasenkamm (nasal_crest), gebogene Sägezähne und eine gespaltene Zunge, die aus dem Maul ragt
    (tongue_out = Länge, 0 = keine)."""
    _legacy(legacy, "monitor_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.5)
    hk.box("cran", (0.62, 0.62, 0.34), (0.18, 0, 0.16), "g")
    hk.box("crantop", (0.44, 0.4, 0.05), (0.18, 0, 0.34), "gd")
    hk.box("snout", (1.15, 0.48, 0.22), (1.07, 0, 0.1), "g")
    hk.box("topw", (1.25, 0.46, 0.1), (0.95, 0, 0.26), "g", shape="wedge")
    hk.box("tip", (0.14, 0.38, 0.18), (1.71, 0, 0.09), "g")
    if nasal_crest:
        hk.box("ncrest", (0.5, 0.05, 0.12), (1.0, 0, 0.32), "gd", shape="wedge")
    hk.box("roof", (1.6, 0.4, 0.05), (0.85, 0, -0.03), "p")
    for side, s in SIDES:
        hk.box(f"brow{side}", (0.3, 0.14, 0.06), (0.3, 0.26 * s, 0.34), "gd", stretch=False)
        carn_eye(hk, side, s, 0.3, 0.24, 0.31, 0.62 * eye_size)
        hk.box(f"ear{side}", (0.14, 0.03, 0.12), (-0.08, 0.31 * s, 0.18), "gdd", stretch=False)
        hk.box(f"nos{side}", (0.1, 0.05, 0.04), (1.15, 0.2 * s, 0.2), "k", lod=LOD_DETAIL)
        if teeth:
            fang_row(hk, f"ut{side}", 0.25, 1.62, 10, 0.2 * s, -0.02, (0.07, 0.09, 0.08, 0.1, 0.08), 0.045, 0.025,
                     back=20, len_scale=tooth_len)
    _lips(hk, 1.6, 0.85, 0.245, scale_row=False)
    lower_jaw(hk, 1.7, 0.46, 0.13, tongue=0)
    for side, s in SIDES:
        if teeth:
            fang_row(hk, f"lt{side}", 0.35, 1.6, 9, 0.19 * s, 0.0, (0.06, 0.08, 0.07, 0.09), 0.04, 0.022, down=False,
                     jaw=True, back=20, len_scale=tooth_len)
    hk.box("tongue", (0.9, 0.14, 0.04), (1.0, 0, 0.03), "p", jaw=True)
    if tongue_out:
        to = tongue_out
        fx, fa = 1.7 + 0.55 * to, 12                  # Gabel: Zinken-Mitte (x) und Spreizwinkel (Grad)
        x0 = 1.45 - 0.005 * to                        # Stiel-Anfang im Maul
        x1 = fx - 0.16 * to * math.cos(math.radians(fa)) + 0.06 * to   # Stiel reicht bis in den Gabel-Ansatz
        hk.box("tonguex", (x1 - x0, 0.07, 0.035), ((x0 + x1) / 2, 0, 0.04), "p", jaw=True)
        for side, s in SIDES:
            hk.box(f"tfork{side}", (0.32 * to, 0.035, 0.03), (fx, 0.05 * s, 0.04), "p", jaw=True,
                   rot_=yaw(fa * s))
    if throat:
        _throat(hk, (0.56, 0.6, 0.22), (-0.12, 0, -0.16))
    _std_anchors(hk, brow=(0.3, 0.26, 0.38), nose=(1.6, 0, 0.22), skull_top=(0.18, 0, 0.36),
                 skull_back=(-0.12, 0, 0.28), cheek=(0.05, 0.32, 0.1), snout_top=(1.0, 0, 0.3),
                 jaw_tip=(1.7, 0, -0.06))
    return hk


# ---------------------------------------------------------------- Urvogel
def bird_skull(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=10.0, teeth=True,
               eye_size=1.0, tooth_len=1.0, throat=True, **legacy):
    """Urvogel (Archaeopteryx): kleiner runder Hirnschädel mit Kuppel, kurze spitz zulaufende Schnauze
    (Keil + Pyramidenspitze) mit kleinen Zähnen, sehr grosses rundes Auge."""
    _legacy(legacy, "bird_skull")
    hk = _kit(d, at, scale, snout, width, height, tilt, jaw_open, 0.4)
    hk.box("cran", (0.56, 0.56, 0.48), (0.12, 0, 0.23), "g")
    hk.box("dome", (0.42, 0.46, 0.12), (0.1, 0, 0.52), "g", stretch=False)
    hk.box("crantop", (0.26, 0.3, 0.04), (0.1, 0, 0.59), "gd", stretch=False)
    hk.box("occ", (0.14, 0.44, 0.3), (-0.2, 0, 0.26), "g", stretch=False)
    hk.box("snout", (0.45, 0.32, 0.2), (0.62, 0, 0.09), "g")
    hk.box("snoutw", (0.5, 0.3, 0.13), (0.6, 0, 0.255), "g", shape="wedge")
    hk.box("snoutt", (0.18, 0.22, 0.14), (0.9, 0, 0.08), "g", shape="pyramid", rot_=pitch(-95), uniform=True)
    hk.box("roof", (0.7, 0.26, 0.04), (0.5, 0, -0.03), "p")
    for side, s in SIDES:
        carn_eye(hk, side, s, 0.16, 0.29, 0.285, 1.25 * eye_size, look=8, round_pupil=True)
        hk.box(f"nos{side}", (0.08, 0.04, 0.04), (0.74, 0.12 * s, 0.17), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (0.6, 0.03, 0.04), (0.6, 0.155 * s, 0.0), "bd")
        if teeth:
            fang_row(hk, f"ut{side}", 0.46, 0.84, 4, 0.12 * s, -0.02, (0.05, 0.065, 0.055, 0.06), 0.03, back=10,
                     len_scale=tooth_len)
    lower_jaw(hk, 0.92, 0.28, 0.1, scale_row=False)
    for side, s in SIDES:
        if teeth:
            fang_row(hk, f"lt{side}", 0.5, 0.82, 3, 0.11 * s, 0.0, (0.045, 0.055, 0.05), 0.028, down=False, jaw=True,
                     back=10, len_scale=tooth_len)
    if throat:
        _throat(hk, (0.3, 0.3, 0.16), (-0.08, 0, -0.12))
    _std_anchors(hk, brow=(0.16, 0.24, 0.48), nose=(0.85, 0, 0.16), skull_top=(0.1, 0, 0.6),
                 skull_back=(-0.18, 0, 0.4), cheek=(0.0, 0.28, 0.1), snout_top=(0.6, 0, 0.3),
                 jaw_tip=(0.92, 0, -0.04))
    return hk


CARN_SKULLS = {
    "tyrant": tyrant_skull, "carcharo": carcharo_skull, "abeli": abeli_skull, "spino": spino_skull,
    "raptor": raptor_skull, "basal": basal_skull, "megalo": megalo_skull, "synapsid": synapsid_skull,
    "rauisuchian": rauisuchian_skull, "monitor": monitor_skull, "bird": bird_skull,
}
