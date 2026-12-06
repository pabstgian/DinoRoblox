"""Köpfe. Jede Funktion legt die Gelenke Head (Eltern: letztes Halsgelenk) und Jaw (Eltern: Head) an
und setzt d.head = HeadKit mit Ankerpunkten für Merkmale (Hörner, Kamm, Nackenschild ...).

Kopf-lokale Koordinaten (vor Skalierung): Ursprung = Kiefergelenk, X nach vorne, Z nach oben.
Gemeinsame Parameter aller Köpfe:
    at        Weltpunkt des Kiefergelenks (Standard: Halsende des Spine + kleiner Versatz)
    scale     Gesamtgrösse (1.0 = Rex-Kopf, ca. 2 Einheiten lang)
    snout     Streckung der Schnauze (nur der vordere Teil ab x0 wird gestreckt)
    width / height   Breite / Höhe relativ
    tilt      Kopfneigung in Grad (positiv = Nase hoch)
    jaw_open  Kieferöffnung in Grad (Ruhepose der Daten; Animationen drehen das Jaw-Gelenk)
    teeth     True/False (bzw. "blunt" wo angeboten)
"""
from .core import (Frame, IDENT, pitch, yaw, roll, rot, flip_down, mmul, mvec, vadd, vsub, vmul,
                   rot_x_to_dir, rot_to_dir, cycle, TOOTH_TILT, UPPER_TOOTH_LEN, LOWER_TOOTH_LEN,
                   LOD_CORE, LOD_DETAIL, SIDES)

SQ2 = 2 ** 0.5


class HeadKit:
    """Hilfsobjekt für Köpfe. Nach dem Bau als d.head verfügbar.

    hk.p(local)        kopf-lokaler Punkt -> Welt (mit Schnauzen-Streckung)
    hk.anchors[name]   Welt-Punkte: brow_L/R, nose, skull_top, skull_back, cheek_L/R, eye_L/R, snout_top, jaw_tip
    hk.local[name]     dieselben Punkte kopf-lokal
    hk.box(...)        Quader kopf-lokal (jaw=True -> im Kiefer-Frame, folgt der Kieferöffnung)
    hk.scale, hk.joint ("Head"), hk.jaw_joint ("Jaw")
    """

    def __init__(self, d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=20.0,
                 x0=0.85, at_offset=(-0.02, 0.0, -0.09), head_pivot=(0.02, 0.0, 0.09), jaw_hinge=(0.0, 0.0, 0.0),
                 parent=None):
        self.d = d
        self.scale, self.snout, self.width, self.height, self.x0 = scale, snout, width, height, x0
        self.tilt, self.jaw_open = tilt, jaw_open
        if at is None:
            ne = d.anchors.get("neck_end", (0.0, 0.0, 0.0))
            at = vadd(ne, mvec(pitch(tilt), vmul(at_offset, scale)))
        self.frame = Frame(at, pitch(tilt))
        self.joint, self.jaw_joint = "Head", "Jaw"
        parent = parent or (d.spine.last_neck_joint if d.spine else "Body")
        self.parent = parent
        self.jaw_hinge = jaw_hinge
        d.joint("Head", parent, self.p(head_pivot, stretch=False))
        d.joint("Jaw", "Head", self.p(jaw_hinge, stretch=False))
        self.jaw_rot = pitch(-jaw_open)
        self.anchors, self.local = {}, {}
        d.head = self

    # ---- Transformationen
    def X(self, x):
        return x if x <= self.x0 else self.x0 + (x - self.x0) * self.snout

    def tp(self, l, stretch=True):
        x = self.X(l[0]) if stretch else l[0]
        return (x * self.scale, l[1] * self.width * self.scale, l[2] * self.height * self.scale)

    def tsize(self, size, cx, stretch=True):
        if stretch:
            x0, x1 = self.X(cx - size[0] / 2), self.X(cx + size[0] / 2)
            lx, cxx = x1 - x0, (x0 + x1) / 2
        else:
            lx, cxx = size[0], cx
        return (lx * self.scale, size[1] * self.width * self.scale, size[2] * self.height * self.scale), cxx

    def p(self, l, stretch=True, jaw=False):
        if jaw:
            hinge = self.tp(self.jaw_hinge, False)
            return self.frame.p(vadd(hinge, mvec(self.jaw_rot, self.tp(vsub(l, self.jaw_hinge), stretch))))
        return self.frame.p(self.tp(l, stretch))

    def R(self, local_rot=IDENT, jaw=False):
        return mmul(self.frame.r, mmul(self.jaw_rot, local_rot) if jaw else local_rot)

    # ---- Teile
    def box(self, name, size, at, role="g", j=None, rot_=IDENT, jaw=False, lod=LOD_CORE, stretch=True, shape="box",
            uniform=False):
        """Quader kopf-lokal. stretch=True: X-Länge folgt der Schnauzen-Streckung.
        uniform=True: Grösse nur mit scale (nicht width/height) skalieren (für Zähne/Augen)."""
        j = j or (self.jaw_joint if jaw else self.joint)
        if uniform:
            sz = vmul(size, self.scale)
            cx = self.X(at[0]) if stretch else at[0]
        else:
            sz, cx = self.tsize(size, at[0], stretch)
        local = (cx, at[1], at[2])
        if jaw:
            rel = vsub(local, self.jaw_hinge)
            hinge = self.tp(self.jaw_hinge, False)
            pos = self.frame.p(vadd(hinge, mvec(self.jaw_rot, self.tp(rel, False))))
        else:
            pos = self.frame.p(self.tp(local, False))
        return self.d.add(name, shape, sz, pos, self.R(rot_, jaw), role, j, lod)

    def pyramid(self, name, size, at, role="w", j=None, rot_=IDENT, jaw=False, lod=LOD_CORE, stretch=True):
        return self.box(name, size, at, role, j, rot_, jaw, lod, stretch, shape="pyramid", uniform=True)

    def set_anchor(self, name, local, stretch=True):
        self.local[name] = local
        self.anchors[name] = self.p(local, stretch)
        self.d.anchors["head_" + name] = self.anchors[name]

    def dir(self, local_dir):
        return mvec(self.frame.r, local_dir)


# ---------------------------------------------------------------- gemeinsame Bausteine
def eye(hk, side, s, x, z, y_surface, size=1.0, socket_role="gdd", iris="am", pupil="k", shine="w"):
    """Augenhöhle (dunkel), Auge (am), Schlitzpupille (k), Glanzpunkt (w) – wie beim Rex. 4 Teile."""
    y = y_surface
    hk.box(f"sock{side}", (0.3 * size, 0.04, 0.24 * size), (x, s * y, z), socket_role, stretch=False)
    hk.box(f"eye{side}", (0.22 * size, 0.05, 0.17 * size), (x, s * (y + 0.013), z), iris, stretch=False)
    hk.box(f"pup{side}", (0.06 * size, 0.06, 0.15 * size), (x + 0.02 * size, s * (y + 0.02), z), pupil, stretch=False)
    hk.box(f"shine{side}", (0.04 * size, 0.066, 0.04 * size), (x - 0.05 * size, s * (y + 0.024), z + 0.05 * size),
           shine, stretch=False, lod=LOD_DETAIL)
    hk.set_anchor(f"eye_{side}", (x, s * y, z), stretch=False)


def tooth(hk, name, x, y, z_gum, length, r=0.06, down=True, tilt=0.0, jaw=False, role="w"):
    """Spitzer Pyramiden-Zahn. down=True: hängt nach unten (Oberkiefer)."""
    size = (r * SQ2, r * SQ2 * 0.75, length)
    zc = z_gum - length / 2 if down else z_gum + length / 2
    rr = mmul(pitch(-tilt), flip_down()) if down else pitch(-tilt)
    hk.pyramid(name, size, (x, y, zc), role, rot_=rr, jaw=jaw, lod=LOD_DETAIL)


def teeth_row(hk, prefix, x_from, x_to, n, y, z_gum, lengths=UPPER_TOOTH_LEN, r=0.06, down=True, jaw=False,
              tilt_offset=0, tilt_scale=1.0, len_scale=1.0):
    for t in range(n):
        x = x_from + (x_to - x_from) * (t / (n - 1) if n > 1 else 0)
        tooth(hk, f"{prefix}{t}", x, y, z_gum, cycle(lengths, t) * len_scale, r, down,
              cycle(TOOTH_TILT, t + tilt_offset) * tilt_scale, jaw)


def front_teeth(hk, prefix, x, y_half, n, z_gum, lengths, r=0.055, down=True, jaw=False, len_scale=1.0):
    for t in range(n):
        y = -y_half + (2 * y_half) * (t / (n - 1) if n > 1 else 0.5)
        tooth(hk, f"{prefix}{t}", x, y, z_gum, cycle(lengths, t) * len_scale, r, down, cycle(TOOTH_TILT, t), jaw)


def blunt_teeth(hk, prefix, x_from, x_to, n, y, z, jaw=False, size=0.07):
    """Stumpfe Pflanzenfresser-Zähne: kleine weisse Blöcke entlang der Lippe."""
    for t in range(n):
        x = x_from + (x_to - x_from) * (t / (n - 1) if n > 1 else 0)
        hk.box(f"{prefix}{t}", (size, 0.04, size * 0.9), (x, y, z), "w", jaw=jaw, lod=LOD_DETAIL, uniform=True)


def _n_teeth(base_n, hk, x_from, x_to):
    if hk.snout == 1.0:
        return base_n
    span_new = hk.X(x_to) - hk.X(x_from)
    return max(3, round(base_n * span_new / (x_to - x_from)))


def _std_anchors(hk, brow, nose, skull_top, skull_back, cheek, snout_top, jaw_tip):
    for side, s in SIDES:
        hk.set_anchor(f"brow_{side}", (brow[0], s * brow[1], brow[2]))
        hk.set_anchor(f"cheek_{side}", (cheek[0], s * cheek[1], cheek[2]))
    hk.set_anchor("nose", nose)
    hk.set_anchor("skull_top", skull_top)
    hk.set_anchor("skull_back", skull_back)
    hk.set_anchor("snout_top", snout_top)
    hk.local["jaw_tip"] = jaw_tip
    hk.anchors["jaw_tip"] = hk.p(jaw_tip, jaw=True)


def _throat(hk, size, at, role="b"):
    hk.box("throat", size, at, role, j=hk.parent, stretch=False)


# ---------------------------------------------------------------- Theropode (Rex)
def theropod_head(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=20.0, teeth=True,
                  brow_horns=True, bumps=3, eye_size=1.0, tooth_len=1.0, throat=True, nose_ridge=True):
    """Rex-Kopf: Schädel, Schnauze, Spitze, dunkle Platte, Höcker, Brauen mit Hörnchen, Wangen, Nase, Augen,
    offenes Maul mit Gaumen/Zunge/Kiefer-innen, Lippen, zackige Pyramiden-Zähne (oben 11+4, unten 9+3)."""
    hk = HeadKit(d, at, scale, snout, width, height, tilt, jaw_open)
    hk.box("cran", (0.95, 0.86, 0.62), (0.38, 0, 0.30), "g")
    hk.box("crantop", (0.8, 0.58, 0.07), (0.38, 0, 0.64), "gd")
    hk.box("snout", (0.9, 0.72, 0.44), (1.26, 0, 0.20), "g")
    hk.box("snouttop", (0.8, 0.42, 0.06), (1.26, 0, 0.44), "gd")
    hk.box("tip", (0.26, 0.62, 0.38), (1.82, 0, 0.17), "g")
    hk.box("roof", (1.75, 0.62, 0.06), (1.0, 0, -0.03), "p")
    for k in range(bumps):
        x = 0.95 + 0.25 * k * (3 / max(3, bumps))
        hk.box(f"bump{k}", (0.12, 0.12, 0.08), (x, 0, 0.50), "gdd", lod=LOD_DETAIL, uniform=True)
    for side, s in SIDES:
        if brow_horns is not None:
            hk.box(f"brow{side}", (0.4, 0.2, 0.15), (0.56, 0.33 * s, 0.66), "gd", stretch=False)
        if brow_horns:
            hk.box(f"horn{side}", (0.16, 0.13, 0.14), (0.62, 0.33 * s, 0.80), "gdd", stretch=False)
        eye(hk, side, s, 0.52, 0.39, 0.432, eye_size)
        hk.box(f"nos{side}", (0.1, 0.12, 0.06), (1.82, 0.17 * s, 0.34), "k", lod=LOD_DETAIL)
        if nose_ridge:
            hk.box(f"nrid{side}", (0.3, 0.1, 0.06), (1.62, 0.2 * s, 0.40), "gd", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.34, 0.06, 0.22), (0.12, 0.45 * s, 0.14), "gd", stretch=False)
        hk.box(f"lip{side}", (1.75, 0.04, 0.07), (1.0, 0.36 * s, 0.0), "bd")
        hk.box(f"sscale{side}", (0.5, 0.04, 0.1), (1.15, 0.37 * s, 0.22), "gd", lod=LOD_DETAIL)
        if teeth:
            n = _n_teeth(11, hk, 0.18, 1.78)
            teeth_row(hk, f"ut{side}", 0.18, 1.78, n, 0.29 * s, -0.06, UPPER_TOOTH_LEN, 0.06, True,
                      len_scale=tooth_len)
    if teeth:
        front_teeth(hk, "utf", 1.9, 0.2, 4, -0.06, (0.14, 0.18, 0.18, 0.14), 0.055, True, len_scale=tooth_len)
    # Unterkiefer (am Gelenk geöffnet)
    hk.box("jaw", (1.8, 0.66, 0.26), (0.9, 0, -0.13), "g", jaw=True)
    hk.box("jawbot", (1.6, 0.5, 0.05), (0.85, 0, -0.285), "b", jaw=True)
    hk.box("jawin", (1.7, 0.56, 0.04), (0.88, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (1.15, 0.34, 0.07), (0.72, 0, 0.05), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.7, 0.04, 0.06), (0.9, 0.34 * s, 0.0), "bd", jaw=True)
        hk.box(f"jscale{side}", (0.6, 0.04, 0.08), (0.7, 0.335 * s, -0.12), "gd", jaw=True, lod=LOD_DETAIL)
        if teeth:
            n = _n_teeth(9, hk, 0.3, 1.66)
            for t in range(n):
                x = 0.3 + (1.66 - 0.3) * (t / (n - 1))
                tooth(hk, f"lt{side}{t}", x, 0.27 * s, 0.0, cycle(LOWER_TOOTH_LEN, t) * tooth_len, 0.055, False,
                      cycle(TOOTH_TILT, t + 1), jaw=True)
    if teeth:
        for t, hh in enumerate((0.13, 0.16, 0.13)):
            tooth(hk, f"ltf{t}", 1.74, -0.14 + 0.14 * t, 0.0, hh * tooth_len, 0.05, False, TOOTH_TILT[t], jaw=True)
    if throat:
        _throat(hk, (0.62, 0.6, 0.34), (-0.15, 0, -0.24))
    _std_anchors(hk, brow=(0.6, 0.33, 0.74), nose=(1.75, 0, 0.42), skull_top=(0.38, 0, 0.68),
                 skull_back=(-0.06, 0, 0.5), cheek=(0.12, 0.47, 0.14), snout_top=(1.26, 0, 0.47),
                 jaw_tip=(1.8, 0, -0.1))
    return hk


# ---------------------------------------------------------------- Schnabel (Pflanzenfresser)
def beak_head(d, at=None, scale=0.8, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=8.0, teeth="blunt",
              duck=False, hook=False, beak_role="bd", eye_size=0.9, throat=True, brow=True):
    """Pflanzenfresser-Kopf mit Hornschnabel (beak_role, Standard bd). duck=True: breiter Entenschnabel
    (Hadrosaurier), hook=True: Hakenschnabel. teeth="blunt": stumpfe Backenzähne, False: keine."""
    hk = HeadKit(d, at, scale, snout, width, height, tilt, jaw_open, x0=0.7)
    hk.box("cran", (0.8, 0.7, 0.6), (0.3, 0, 0.3), "g")
    hk.box("crantop", (0.66, 0.46, 0.07), (0.3, 0, 0.635), "gd")
    hk.box("snout", (0.8, 0.58, 0.4), (1.05, 0, 0.18), "g")
    hk.box("snout2", (0.42, 0.5 if not duck else 0.6, 0.3), (1.6, 0, 0.13), "g")
    hk.box("snouttop", (1.0, 0.3, 0.06), (1.18, 0, 0.41), "gd")
    if duck:
        hk.box("beak", (0.42, 0.78, 0.14), (1.95, 0, 0.04), beak_role)
        hk.box("beaktip", (0.12, 0.66, 0.1), (2.2, 0, 0.0), beak_role)
    else:
        hk.box("beak", (0.3, 0.46, 0.26), (1.92, 0, 0.08), beak_role)
        hk.box("beaktip", (0.14, 0.32, 0.18 if hook else 0.14), (2.12, 0, 0.0 if hook else 0.03), beak_role)
    hk.box("roof", (1.45, 0.46, 0.05), (1.0, 0, -0.02), "p")
    for k in range(2):
        hk.box(f"bump{k}", (0.1, 0.1, 0.06), (0.95 + 0.3 * k, 0, 0.45), "gdd", lod=LOD_DETAIL, uniform=True)
    for side, s in SIDES:
        if brow:
            hk.box(f"brow{side}", (0.36, 0.16, 0.11), (0.45, 0.29 * s, 0.62), "gd", stretch=False)
        eye(hk, side, s, 0.44, 0.38, 0.352, eye_size)
        hk.box(f"nos{side}", (0.16, 0.08, 0.07), (1.68, (0.26 if duck else 0.21) * s, 0.22), "k", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.36, 0.06, 0.24), (0.14, 0.36 * s, 0.14), "gd", stretch=False)
        hk.box(f"lip{side}", (1.4, 0.04, 0.06), (1.05, 0.28 * s, 0.0), "bd")
        hk.box(f"sscale{side}", (0.42, 0.04, 0.09), (1.05, 0.30 * s, 0.22), "gd", lod=LOD_DETAIL)
        if teeth == "blunt":
            blunt_teeth(hk, f"bt{side}", 0.5, 1.3, 4, 0.24 * s, -0.04)
            blunt_teeth(hk, f"lbt{side}", 0.5, 1.2, 3, 0.22 * s, 0.04, jaw=True)
    hk.box("jaw", (1.55, 0.5, 0.2), (0.8, 0, -0.1), "g", jaw=True)
    hk.box("jawbot", (1.35, 0.38, 0.04), (0.75, 0, -0.215), "b", jaw=True)
    hk.box("jawin", (1.4, 0.42, 0.04), (0.78, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.9, 0.26, 0.06), (0.62, 0, 0.04), "p", jaw=True)
    hk.box("lbeak", (0.34, 0.62 if duck else 0.4, 0.14), (1.68, 0, -0.05), beak_role, jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.3, 0.04, 0.05), (0.78, 0.25 * s, 0.0), "bd", jaw=True)
    if throat:
        _throat(hk, (0.5, 0.48, 0.3), (-0.12, 0, -0.2))
    _std_anchors(hk, brow=(0.48, 0.29, 0.68), nose=(1.75, 0, 0.3), skull_top=(0.3, 0, 0.67),
                 skull_back=(-0.08, 0, 0.5), cheek=(0.14, 0.38, 0.14), snout_top=(1.18, 0, 0.44),
                 jaw_tip=(1.8, 0, -0.06))
    return hk


# ---------------------------------------------------------------- Sauropode
def sauropod_head(d, at=None, scale=0.6, snout=1.0, width=1.0, height=1.0, tilt=-10.0, jaw_open=6.0, arch=1.0,
                  eye_size=0.85, throat=True):
    """Kleiner Kastenkopf. arch=1: hoher Nasenbogen (Brachiosaurus), arch=0: flach-lang (Diplodocus).
    Stumpfe Stiftzähne vorne."""
    hk = HeadKit(d, at, scale, snout, width, height, tilt, jaw_open, x0=0.6, at_offset=(0.0, 0.0, -0.1),
                 head_pivot=(0.0, 0.0, 0.1))
    hk.box("cran", (0.62, 0.56, 0.5), (0.25, 0, 0.25), "g")
    hk.box("crantop", (0.5, 0.38, 0.06), (0.25, 0, 0.525), "gd")
    hk.box("snout", (0.7, 0.5, 0.32), (0.85, 0, 0.14), "g")
    hk.box("tip", (0.24, 0.52, 0.3), (1.28, 0, 0.13), "g")
    hk.box("snouttop", (0.72, 0.28, 0.05), (0.95, 0, 0.32), "gd")
    hk.box("roof", (1.2, 0.44, 0.05), (0.75, 0, -0.02), "p")
    if arch > 0:
        hk.box("arch", (0.5, 0.42, 0.26 * arch), (0.55, 0, 0.5 + 0.13 * arch), "g", stretch=False)
        hk.box("archtop", (0.38, 0.3, 0.06), (0.55, 0, 0.5 + 0.26 * arch + 0.03), "gd", stretch=False)
        nz = 0.5 + 0.2 * arch
        for side, s in SIDES:
            hk.box(f"nos{side}", (0.14, 0.06, 0.1), (0.66, 0.2 * s, nz), "k", stretch=False, lod=LOD_DETAIL)
    else:
        for side, s in SIDES:
            hk.box(f"nos{side}", (0.12, 0.08, 0.06), (1.0, 0.12 * s, 0.33), "k", lod=LOD_DETAIL)
    for side, s in SIDES:
        eye(hk, side, s, 0.3, 0.33, 0.282, eye_size)
        hk.box(f"brow{side}", (0.3, 0.12, 0.08), (0.3, 0.24 * s, 0.5), "gd", stretch=False)
        hk.box(f"cheek{side}", (0.3, 0.05, 0.2), (0.08, 0.29 * s, 0.12), "gd", stretch=False)
        hk.box(f"lip{side}", (1.2, 0.04, 0.05), (0.78, 0.25 * s, 0.0), "bd")
        hk.box(f"sscale{side}", (0.36, 0.04, 0.08), (0.9, 0.26 * s, 0.16), "gd", lod=LOD_DETAIL)
    for t in range(6):
        y = -0.2 + 0.08 * t
        hk.box(f"peg{t}", (0.05, 0.05, 0.09), (1.36, y, -0.06), "w", lod=LOD_DETAIL, uniform=True)
    hk.box("jaw", (1.3, 0.48, 0.16), (0.68, 0, -0.08), "g", jaw=True)
    hk.box("jawbot", (1.1, 0.36, 0.04), (0.62, 0, -0.175), "b", jaw=True)
    hk.box("jawin", (1.2, 0.4, 0.04), (0.66, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.7, 0.22, 0.05), (0.55, 0, 0.035), "p", jaw=True)
    for t in range(5):
        hk.box(f"lpeg{t}", (0.05, 0.05, 0.08), (1.26, -0.16 + 0.08 * t, 0.05), "w", jaw=True, lod=LOD_DETAIL,
               uniform=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.15, 0.04, 0.05), (0.68, 0.24 * s, 0.0), "bd", jaw=True)
    if throat:
        _throat(hk, (0.4, 0.42, 0.26), (-0.06, 0, -0.16))
    _std_anchors(hk, brow=(0.3, 0.24, 0.55), nose=(1.2, 0, 0.3), skull_top=(0.4, 0, 0.55 + 0.26 * arch),
                 skull_back=(-0.05, 0, 0.45), cheek=(0.08, 0.3, 0.12), snout_top=(0.95, 0, 0.35),
                 jaw_tip=(1.3, 0, -0.06))
    return hk


# ---------------------------------------------------------------- Ceratopsier
def ceratopsian_head(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=-8.0, jaw_open=10.0,
                     beak_role="gdd", eye_size=1.0, cheek_horns=True, throat=True):
    """Grosser Ceratopsier-Schädel mit Papageienschnabel. Hörner und Nackenschild kommen als Merkmale dazu:
    horns(d, where="nose"/"brow"), frill(d, ...). Anker: brow_L/R, nose, skull_back (Schild-Ansatz)."""
    hk = HeadKit(d, at, scale, snout, width, height, tilt, jaw_open, x0=0.8, at_offset=(0.0, 0.0, -0.12),
                 head_pivot=(0.0, 0.0, 0.12))
    hk.box("cran", (1.0, 0.92, 0.78), (0.35, 0, 0.39), "g")
    hk.box("crantop", (0.8, 0.6, 0.07), (0.35, 0, 0.815), "gd")
    hk.box("snout", (0.75, 0.7, 0.6), (1.2, 0, 0.3), "g")
    hk.box("snouttop", (0.7, 0.4, 0.06), (1.2, 0, 0.62), "gd")
    hk.box("beak", (0.32, 0.5, 0.5), (1.72, 0, 0.25), beak_role)
    hk.box("beakhook", (0.16, 0.34, 0.26), (1.92, 0, 0.06), beak_role)
    hk.box("roof", (1.5, 0.5, 0.05), (1.0, 0, -0.02), "p")
    for k in range(2):
        hk.box(f"bump{k}", (0.12, 0.12, 0.07), (0.95 + 0.25 * k, 0, 0.6), "gdd", lod=LOD_DETAIL, uniform=True)
    for side, s in SIDES:
        hk.box(f"brow{side}", (0.42, 0.2, 0.14), (0.58, 0.36 * s, 0.76), "gd", stretch=False)
        eye(hk, side, s, 0.55, 0.52, 0.462, eye_size)
        hk.box(f"nos{side}", (0.18, 0.08, 0.12), (1.45, 0.355 * s, 0.38), "k", lod=LOD_DETAIL)
        hk.box(f"nrid{side}", (0.3, 0.06, 0.08), (1.42, 0.36 * s, 0.5), "gd", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.46, 0.08, 0.34), (0.2, 0.47 * s, 0.22), "gd", stretch=False)
        hk.box(f"lip{side}", (1.4, 0.04, 0.06), (1.05, 0.34 * s, 0.0), "bd")
        hk.box(f"sscale{side}", (0.45, 0.04, 0.1), (1.1, 0.36 * s, 0.2), "gd", lod=LOD_DETAIL)
        if cheek_horns:
            d.spike(f"jugal{side}", 0.14 * scale, 0.26 * scale, hk.p((0.2, 0.5 * s, 0.08), stretch=False),
                    hk.dir((-0.2, s * 0.8, -0.5)), "gdd", hk.joint)
        blunt_teeth(hk, f"bt{side}", 0.5, 1.2, 3, 0.3 * s, -0.04)
    hk.box("jaw", (1.65, 0.6, 0.24), (0.85, 0, -0.12), "g", jaw=True)
    hk.box("jawbot", (1.45, 0.46, 0.04), (0.8, 0, -0.255), "b", jaw=True)
    hk.box("jawin", (1.5, 0.5, 0.04), (0.83, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (1.0, 0.3, 0.06), (0.7, 0, 0.04), "p", jaw=True)
    hk.box("lbeak", (0.34, 0.4, 0.2), (1.72, 0, -0.06), beak_role, jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.5, 0.04, 0.05), (0.85, 0.3 * s, 0.0), "bd", jaw=True)
    if throat:
        _throat(hk, (0.56, 0.6, 0.34), (-0.1, 0, -0.22))
    _std_anchors(hk, brow=(0.62, 0.34, 0.83), nose=(1.42, 0, 0.62), skull_top=(0.35, 0, 0.85),
                 skull_back=(-0.12, 0, 0.62), cheek=(0.2, 0.5, 0.2), snout_top=(1.2, 0, 0.65),
                 jaw_tip=(1.85, 0, -0.08))
    return hk


# ---------------------------------------------------------------- Flugsaurier
def pterosaur_head(d, at=None, scale=0.7, beak_len=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=6.0,
                   teeth=False, crest="back", crest_len=1.0, crest_h=1.0, beak_role="bd", crest_role="gd",
                   eye_size=0.75, throat=True):
    """Langer spitzer Schnabel + Kamm. crest="back" (Pteranodon), "sail" (Tapejara), "none".
    teeth=True: Nadelzähne (Rhamphorhynchus, Dimorphodon, Eudimorphodon)."""
    hk = HeadKit(d, at, scale, beak_len, width, height, tilt, jaw_open, x0=0.45, at_offset=(-0.02, 0.0, -0.08),
                 head_pivot=(0.0, 0.0, 0.08))
    hk.box("cran", (0.6, 0.46, 0.44), (0.18, 0, 0.24), "g")
    hk.box("crantop", (0.5, 0.3, 0.06), (0.18, 0, 0.47), "gd")
    # Oberschnabel: 4 Stufen, immer schmaler und flacher
    steps = ((0.55, 0.36, 0.3, 0.17, "g"), (0.55, 0.28, 0.22, 0.13, beak_role), (0.5, 0.2, 0.15, 0.09, beak_role),
             (0.4, 0.12, 0.09, 0.055, beak_role))
    x = 0.45
    for i, (L, w, h, zc, role) in enumerate(steps):
        hk.box(f"beak{i}", (L, w, h), (x + L / 2, 0, zc), role)
        x += L
    hk.box("beaktop", (1.2, 0.12, 0.04), (1.05, 0, 0.33), "gd")
    hk.box("roof", (1.6, 0.22, 0.04), (1.1, 0, 0.0), "p")
    if crest == "back":
        cl, ch = crest_len, crest_h
        p0 = hk.p((0.12, 0, 0.38), stretch=False)
        dirv = hk.dir((-0.96, 0, 0.27))
        up = hk.dir((0, 0, 1))
        seg = 0.55 * cl * scale
        hs = (0.34, 0.26, 0.17)
        p = p0
        for i, hgt in enumerate(hs):
            q = vadd(p, vmul(dirv, seg))
            d.beam(f"crest{i}", p, q, 0.11 * scale, hgt * ch * scale, crest_role, hk.joint, up=up, extend=0.06)
            p = q
        d.add("crestt", "pyramid", (0.09 * scale, 0.1 * ch * scale, 0.3 * cl * scale),
              vadd(p, vmul(dirv, 0.14 * cl * scale)), rot_to_dir(dirv), crest_role, hk.joint)
        d.beam("crestedge", vadd(p0, vmul(up, 0.15 * ch * scale)), vadd(p, vmul(up, 0.08 * ch * scale)),
               0.12 * scale, 0.04, "gdd", hk.joint, up=up, lod=LOD_DETAIL)
        crest_top = (-1.5 * cl, 0, 0.95)
    elif crest == "sail":
        for i, (cx, h) in enumerate(((0.55, 0.5), (0.85, 0.85), (1.15, 0.7), (1.4, 0.35))):
            hk.box(f"crest{i}", (0.3, 0.06, h * crest_h), (cx, 0, 0.3 + h * crest_h / 2), crest_role)
        hk.box("crestedge", (1.1, 0.07, 0.06), (0.95, 0, 0.3 + 0.8 * crest_h), "gdd", lod=LOD_DETAIL)
        crest_top = (0.85, 0, 0.3 + 0.85 * crest_h)
    else:
        crest_top = (0.18, 0, 0.5)
    for side, s in SIDES:
        eye(hk, side, s, 0.22, 0.3, 0.232, eye_size)
        hk.box(f"nos{side}", (0.26, 0.04, 0.04), (0.9, 0.11 * s, 0.22), "k", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.26, 0.05, 0.16), (0.02, 0.24 * s, 0.12), "gd", stretch=False)
        hk.box(f"lip{side}", (1.3, 0.03, 0.04), (1.0, 0.13 * s, 0.01), "bd")
        if teeth:
            n = 7
            for t in range(n):
                x = 0.6 + 1.2 * t / (n - 1)
                tooth(hk, f"ut{side}{t}", x, 0.1 * s, 0.0, 0.1 + 0.05 * (t % 2), 0.035, True, cycle(TOOTH_TILT, t) * 3)
    hk.box("jaw", (1.5, 0.3, 0.12), (0.78, 0, -0.06), "g", jaw=True)
    hk.box("jaw2", (0.7, 0.16, 0.08), (1.85, 0, -0.04), beak_role, jaw=True)
    hk.box("jawbot", (1.3, 0.2, 0.03), (0.75, 0, -0.13), "b", jaw=True)
    hk.box("jawin", (1.6, 0.22, 0.03), (1.0, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.6, 0.14, 0.05), (0.5, 0, 0.03), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.6, 0.03, 0.04), (1.0, 0.12 * s, 0.0), "bd", jaw=True)
        if teeth:
            for t in range(6):
                x = 0.7 + 1.1 * t / 5
                tooth(hk, f"lt{side}{t}", x, 0.09 * s, 0.0, 0.09 + 0.04 * (t % 2), 0.035, False,
                      cycle(TOOTH_TILT, t + 1) * 3, jaw=True)
    if throat:
        _throat(hk, (0.36, 0.34, 0.2), (-0.05, 0, -0.12))
    _std_anchors(hk, brow=(0.25, 0.2, 0.46), nose=(1.6, 0, 0.2), skull_top=(0.18, 0, 0.5),
                 skull_back=(-0.1, 0, 0.4), cheek=(0.02, 0.25, 0.12), snout_top=(0.9, 0, 0.3),
                 jaw_tip=(2.2, 0, -0.04))
    hk.set_anchor("crest_top", crest_top, stretch=False)
    return hk


# ---------------------------------------------------------------- Meeresreptil / Krokodil
def marine_head(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=24.0, teeth=True,
                eyes_top=False, eye_size=0.85, tooth_len=0.9, throat=True, bumps=3):
    """Langer flacher Schädel mit konischen Zähnen (Mosasaurus, Liopleurodon, Kronosaurus, Ichthyosaurus,
    Plesiosaurus mit scale klein; Krokodile mit eyes_top=True und snout>1)."""
    hk = HeadKit(d, at, scale, snout, width, height, tilt, jaw_open, x0=0.75, at_offset=(-0.05, 0.0, -0.04),
                 head_pivot=(0.05, 0.0, 0.04))
    hk.box("cran", (0.85, 0.72, 0.5), (0.32, 0, 0.25), "g")
    hk.box("crantop", (0.7, 0.48, 0.06), (0.32, 0, 0.52), "gd")
    hk.box("snout", (1.1, 0.58, 0.32), (1.25, 0, 0.15), "g")
    hk.box("tip", (0.32, 0.5, 0.3), (1.95, 0, 0.14), "g")
    hk.box("snouttop", (1.3, 0.3, 0.05), (1.3, 0, 0.33), "gd")
    hk.box("roof", (1.95, 0.5, 0.05), (1.05, 0, -0.02), "p")
    for k in range(bumps):
        hk.box(f"bump{k}", (0.1, 0.1, 0.06), (0.9 + 0.35 * k, 0, 0.37), "gdd", lod=LOD_DETAIL, uniform=True)
    ez = 0.5 if eyes_top else 0.36
    for side, s in SIDES:
        if eyes_top:
            hk.box(f"eyebump{side}", (0.3, 0.2, 0.14), (0.45, 0.2 * s, 0.52), "g", stretch=False)
            eye(hk, side, s, 0.45, ez, 0.302, eye_size)
        else:
            eye(hk, side, s, 0.45, ez, 0.362, eye_size)
        hk.box(f"brow{side}", (0.36, 0.14, 0.08), (0.45, 0.3 * s, 0.55 if not eyes_top else 0.6), "gd",
               stretch=False)
        hk.box(f"nos{side}", (0.08, 0.08, 0.05), (1.98, 0.1 * s, 0.3), "k", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.4, 0.05, 0.2), (0.12, 0.37 * s, 0.13), "gd", stretch=False)
        hk.box(f"lip{side}", (1.95, 0.04, 0.06), (1.05, 0.3 * s, 0.0), "bd")
        hk.box(f"sscale{side}", (0.6, 0.04, 0.08), (1.2, 0.3 * s, 0.17), "gd", lod=LOD_DETAIL)
        if teeth:
            n = _n_teeth(10, hk, 0.25, 1.95)
            teeth_row(hk, f"ut{side}", 0.25, 1.95, n, 0.25 * s, -0.04, UPPER_TOOTH_LEN, 0.05, True,
                      tilt_scale=0.6, len_scale=tooth_len)
    if teeth:
        front_teeth(hk, "utf", 2.06, 0.16, 3, -0.04, (0.16, 0.2, 0.16), 0.05, True, len_scale=tooth_len)
    hk.box("jaw", (2.0, 0.6, 0.22), (1.0, 0, -0.11), "g", jaw=True)
    hk.box("jawbot", (1.8, 0.46, 0.04), (0.95, 0, -0.235), "b", jaw=True)
    hk.box("jawin", (1.9, 0.5, 0.04), (1.0, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (1.1, 0.3, 0.06), (0.75, 0, 0.04), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.9, 0.04, 0.05), (1.0, 0.29 * s, 0.0), "bd", jaw=True)
        hk.box(f"jscale{side}", (0.7, 0.04, 0.07), (0.8, 0.3 * s, -0.1), "gd", jaw=True, lod=LOD_DETAIL)
        if teeth:
            n = _n_teeth(9, hk, 0.35, 1.85)
            for t in range(n):
                x = 0.35 + 1.5 * t / (n - 1)
                tooth(hk, f"lt{side}{t}", x, 0.23 * s, 0.0, cycle(LOWER_TOOTH_LEN, t) * tooth_len, 0.048, False,
                      cycle(TOOTH_TILT, t + 1) * 0.6, jaw=True)
    if throat:
        _throat(hk, (0.6, 0.6, 0.3), (-0.12, 0, -0.2))
    _std_anchors(hk, brow=(0.45, 0.3, 0.6), nose=(1.95, 0, 0.3), skull_top=(0.32, 0, 0.55),
                 skull_back=(-0.08, 0, 0.42), cheek=(0.12, 0.38, 0.13), snout_top=(1.3, 0, 0.36),
                 jaw_tip=(2.0, 0, -0.1))
    return hk


# ---------------------------------------------------------------- Dickkopf
def dome_head(d, at=None, scale=0.8, snout=1.0, width=1.0, height=1.0, tilt=-10.0, jaw_open=6.0, dome=1.0,
              spikes=False, spike_len=1.0, dome_role="gl", knob_role="gdd", eye_size=0.9, throat=True):
    """Pachycephalosaurus-Kopf: dicke Kuppel aus 3 Schichten, Knubbel rundherum, kurze Schnauze, kleine Zähne.
    spikes=True: lange Stacheln hinten (Stygimoloch)."""
    hk = HeadKit(d, at, scale, snout, width, height, tilt, jaw_open, x0=0.75, at_offset=(0.0, 0.0, -0.08),
                 head_pivot=(0.0, 0.0, 0.08))
    hk.box("cran", (0.8, 0.7, 0.5), (0.3, 0, 0.25), "g")
    hk.box("dome0", (0.92, 0.8, 0.2 * dome), (0.3, 0, 0.5 + 0.1 * dome), dome_role, stretch=False)
    hk.box("dome1", (0.72, 0.64, 0.16 * dome), (0.3, 0, 0.5 + 0.28 * dome), dome_role, stretch=False)
    hk.box("dome2", (0.46, 0.42, 0.1 * dome), (0.3, 0, 0.5 + 0.41 * dome), dome_role, stretch=False)
    hk.box("domestripe", (0.06, 0.66, 0.05), (0.3, 0, 0.5 + 0.375 * dome), "gd", stretch=False, lod=LOD_DETAIL)
    hk.box("snout", (0.6, 0.5, 0.34), (0.92, 0, 0.16), "g")
    hk.box("snouttop", (0.5, 0.3, 0.05), (0.92, 0, 0.355), "gd")
    hk.box("beak", (0.2, 0.38, 0.2), (1.3, 0, 0.08), "bd")
    hk.box("roof", (1.1, 0.4, 0.05), (0.75, 0, -0.02), "p")
    for k in range(3):
        hk.box(f"sknob{k}", (0.08, 0.08, 0.07), (0.78 + 0.13 * k, 0, 0.4), knob_role, lod=LOD_DETAIL, uniform=True)
    for side, s in SIDES:
        eye(hk, side, s, 0.5, 0.34, 0.352, eye_size)
        hk.box(f"nos{side}", (0.1, 0.07, 0.06), (1.15, 0.2 * s, 0.24), "k", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.34, 0.06, 0.22), (0.12, 0.36 * s, 0.14), "gd", stretch=False)
        hk.box(f"lip{side}", (1.05, 0.04, 0.05), (0.78, 0.25 * s, 0.0), "bd")
        # Knubbel-Ring um die Kuppel
        for k, (x, z) in enumerate(((-0.12, 0.55), (0.05, 0.62), (0.6, 0.58), (0.72, 0.5))):
            hk.pyramid(f"knob{side}{k}", (0.1, 0.1, 0.1), (x, 0.4 * s, z), knob_role, stretch=False,
                       rot_=roll(-70 * s))
        if spikes:
            for k, (y, ang) in enumerate(((0.22, 0), (0.36, 25))):
                d.spike(f"dspike{side}{k}", 0.1 * scale, (0.45 - 0.1 * k) * spike_len * scale,
                        hk.p((-0.1, y * s, 0.6), stretch=False), hk.dir((-0.8, s * (0.3 + ang / 60), 0.55)),
                        knob_role, hk.joint)
        blunt_teeth(hk, f"bt{side}", 0.5, 1.05, 3, 0.22 * s, -0.04)
    hk.box("jaw", (1.15, 0.46, 0.18), (0.62, 0, -0.09), "g", jaw=True)
    hk.box("jawbot", (1.0, 0.34, 0.04), (0.58, 0, -0.195), "b", jaw=True)
    hk.box("jawin", (1.05, 0.38, 0.04), (0.6, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.6, 0.22, 0.05), (0.5, 0, 0.035), "p", jaw=True)
    hk.box("lbeak", (0.18, 0.32, 0.12), (1.22, 0, -0.04), "bd", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.0, 0.04, 0.05), (0.62, 0.23 * s, 0.0), "bd", jaw=True)
    if throat:
        _throat(hk, (0.44, 0.46, 0.28), (-0.1, 0, -0.18))
    _std_anchors(hk, brow=(0.5, 0.3, 0.6), nose=(1.2, 0, 0.3), skull_top=(0.3, 0, 0.5 + 0.46 * dome),
                 skull_back=(-0.15, 0, 0.55), cheek=(0.12, 0.37, 0.14), snout_top=(0.92, 0, 0.38),
                 jaw_tip=(1.3, 0, -0.06))
    return hk


# ---------------------------------------------------------------- Hadrosaurier mit Kamm
def crest_head(d, crest="tube", crest_size=1.0, crest_role="gd", crest_edge="gdd", **kw):
    """Hadrosaurier-Kopf = beak_head(duck=True) + head_crest(style=crest).
    crest: "tube" (Parasaurolophus), "helmet" (Corythosaurus), "spike" (Saurolophus), "flat" (Edmontosaurus),
           "ridge" (Maiasaura-Höcker)."""
    from .features import head_crest
    kw.setdefault("duck", True)
    kw.setdefault("scale", 0.8)
    hk = beak_head(d, **kw)
    if crest and crest != "flat":
        head_crest(d, style=crest, size=crest_size, role=crest_role, edge_role=crest_edge)
    return hk
