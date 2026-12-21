"""Bausteine für die Drachen (Drachenwelt). Kein Rezept (Name beginnt mit "_", build.py überspringt die Datei).
Import in den Rezepten:   from dragons._bausteine import *

Alle Flächen bestehen aus Quadern und Keilen, damit sie in Roblox genau so aussehen wie in der Vorschau
(Pyramiden sind in Roblox CornerWedges mit versetzter Basis, darum hier nur für kleine Spitzen und Zähne).

Flächen     tri (beliebiges Dreieck aus 2 Keilen), blade (Klinge/Zacke), feather (Feder), gem (flache Raute)
Körper      ball (runder Körper), tube (Kette aus Quadern entlang Punkten: Hals, Arm, Schwanz), crystal (Kristallzapfen), horn (Bogenhorn)
Kopf        dhead (Drachenkopf mit frei wählbarer Schädel-, Schnauzen- und Kieferform, beliebig gedreht)
Flügel      bat_wing (Flughaut mit Fingern und gebogtem Rand)
Beine       stump_leg (kräftiges Drachenbein, wenige Teile), legs4 (vier davon)
Schlangen   serpent (langer Körper entlang beliebiger Kurve, auch Schlaufen), antler (Geweih), whisker (Bartfaden),
            mane (Zackenkranz um Hals oder Kopf) -> Festival-Drachen, Beispiel: Jadelong
Abschluss   glow (Neon nach Rolle/Name), autolod (detail=low begrenzen), mirror (Punkt spiegeln)
"""
import math

from lib import *  # noqa: F401,F403
from lib import IDENT, LOD_CORE, LOD_DETAIL, SIDES, Frame, pitch, roll, yaw, rot, rot_to_dir, rot_x_to_dir
from lib.core import _cross as cross, _norm as norm, mmul, mvec, vadd, vlen, vlerp, vmul, vsub  # noqa: F401
from lib.features import _rotate as rotate_about  # noqa: F401


def mirror(p, s):
    return (p[0], p[1] * s, p[2])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cols(x, y, z):
    """Rotation aus drei Achsen (lokal X, Y, Z in Welt)."""
    return ((x[0], y[0], z[0]), (x[1], y[1], z[1]), (x[2], y[2], z[2]))


# ---------------------------------------------------------------- Flächen
def tri(d, name, A, B, C, th, role, j="Body", lod=LOD_CORE, mat=None):
    """Dreieck A-B-C mit Dicke th aus 1-2 Keilen (für Flughäute, Flossen, Klingen)."""
    es = sorted(((vlen(vsub(B, A)), A, B, C), (vlen(vsub(C, B)), B, C, A), (vlen(vsub(A, C)), C, A, B)),
                key=lambda e: -e[0])
    L, P, Q, apex = es[0]
    u = norm(vsub(Q, P))
    t = dot(vsub(apex, P), u)
    D = vadd(P, vmul(u, t))
    h = vsub(apex, D)
    H = vlen(h)
    if H < 0.015:
        return
    z = norm(h)
    for k, (E, ln, x) in enumerate(((P, t, vmul(u, -1)), (Q, L - t, u))):
        if ln < 0.03:
            continue
        c = vadd(D, vadd(vmul(x, ln / 2), vmul(z, H / 2)))
        d.add(f"{name}{'ab'[k]}", "wedge", (ln, th, H), c, cols(x, cross(z, x), z), role, j, lod, mat)


def blade(d, name, a, b, width, nrm, th, role, j="Body", lod=LOD_CORE, mat=None):
    """Spitze Klinge: Basis (Breite width) bei a, Spitze bei b, Flächen-Normale nrm. 2 Keile."""
    side = norm(cross(nrm, vsub(b, a)))
    tri(d, name, vadd(a, vmul(side, width / 2)), vadd(a, vmul(side, -width / 2)), b, th, role, j, lod, mat)


def plate(d, name, a, b, width, th, nrm, role, j="Body", lod=LOD_CORE, mat=None):
    """Flacher Streifen von a nach b, Breite width, Normale nrm."""
    x = norm(vsub(b, a))
    y = norm(cross(nrm, x))
    return d.add(name, "box", (vlen(vsub(b, a)), width, th), vlerp(a, b, 0.5), cols(x, y, cross(x, y)), role, j, lod,
                 mat)


def feather(d, name, a, dirv, nrm, L, W, th, role, tip_role, j, body=0.62, lod=LOD_CORE, mat=None, tip_mat=None,
            shaft=None):
    """Feder: Streifen + zugespitztes Ende (3 Teile), optional dunkler Kiel (shaft = Rolle)."""
    dirv = norm(dirv)
    m = vadd(a, vmul(dirv, L * body))
    e = vadd(a, vmul(dirv, L))
    plate(d, name + "v", a, vadd(m, vmul(dirv, 0.01)), W, th, nrm, role, j, lod, mat)
    blade(d, name + "t", m, e, W, nrm, th, tip_role, j, lod, tip_mat)
    if shaft:
        plate(d, name + "s", a, vadd(m, vmul(dirv, L * 0.2)), W * 0.14, th * 1.6, nrm, shaft, j, LOD_DETAIL)
    return e


def gem(d, name, c, dirv, nrm, size, th, role, j="Body", lod=LOD_CORE, mat=None):
    """Flache Raute (Quader, 45 Grad gedreht). size = (Länge entlang dirv, Breite)."""
    x = norm(dirv)
    y = norm(cross(nrm, x))
    z = cross(x, y)
    a = size / 2 ** 0.5
    k = 2 ** -0.5
    x2, y2 = vadd(vmul(x, k), vmul(y, k)), vadd(vmul(x, -k), vmul(y, k))
    return d.add(name, "box", (a, a, th), c, cols(x2, y2, z), role, j, lod, mat)


# ---------------------------------------------------------------- Körper
def tube(d, name, pts, sizes, role, joints, extend=0.12, up=(0, 0, 1), role2=None):
    """Kette aus Quadern entlang pts. sizes = [(Breite, Höhe)] je Stück, joints = Gelenk je Stück (oder eins)."""
    out = []
    n = len(pts) - 1
    for i in range(n):
        w, h = sizes[i] if isinstance(sizes, list) else sizes
        jn = joints[i] if isinstance(joints, (list, tuple)) else joints
        r = role if not role2 or i % 2 == 0 else role2
        out.append(d.beam(f"{name}{i}", pts[i], pts[i + 1], w, h, r, jn, up=up, extend=extend * min(w, h) * 2))
    return out


def ball(d, name, c, r, role="g", j="Body", stretch=(1, 1, 1), rot=IDENT, simple=False):
    """Runder Körper aus 6 (simple: 3) gekreuzten Quadern. r = Radius, stretch = Streckung in x, y, z."""
    f = Frame(c, rot)
    S = [(1.0, 0.56, 0.56), (0.56, 1.0, 0.56), (0.56, 0.56, 1.0), (0.84, 0.84, 0.5), (0.84, 0.5, 0.84), (0.5, 0.84, 0.84)]
    for i, q in enumerate(S[3:] if simple else S):
        d.box(f"{name}{i}", tuple(2 * r * q[k] * stretch[k] for k in range(3)), (0, 0, 0), role, j, frame=f)


def bez(p0, p1, p2, p3, n):
    """n+1 Punkte auf einer Bezier-Kurve."""
    out = []
    for i in range(n + 1):
        t = i / n
        a, b, c, e = (1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3
        out.append(tuple(a * p0[k] + b * p1[k] + c * p2[k] + e * p3[k] for k in range(3)))
    return out


def crystal(d, name, base, dirv, L, w, role, j, tip_role=None, spin=45.0, mat=None, tip_mat=None, lod=LOD_CORE,
            cut=0.32):
    """Kristallzapfen: Säule + schräg geschnittene Spitze (2 Teile)."""
    R0 = mmul(rot_to_dir(dirv), yaw(spin))
    u = norm(dirv)
    s = L * (1 - cut)
    d.add(name + "s", "box", (w, w, s), vadd(base, vmul(u, s / 2)), R0, role, j, lod, mat)
    d.add(name + "p", "wedge", (w, w, L * cut), vadd(base, vmul(u, s + L * cut / 2 - 0.005)), R0, tip_role or role, j,
          lod, tip_mat or mat)


def horn(d, name, start, dirv, L, base, segs=3, bend=0.0, axis=(0, 1, 0), role="b", tip_role="w", j="Head",
         taper=0.5, lod=LOD_CORE):
    """Gebogenes Horn: Quader werden dünner, Pyramiden-Spitze. bend = Grad je Stück um axis."""
    p, v = start, norm(dirv)
    sl = L / (segs + 0.8)
    for k in range(segs):
        t = k / max(1, segs)
        w = base * (1 - (1 - taper) * t)
        q = vadd(p, vmul(v, sl))
        d.beam(f"{name}{k}", vadd(p, vmul(v, -0.02)), q, w, w, role, j, extend=w * 0.25, lod=lod)
        p, v = q, norm(rotate_about(v, axis, bend))
    w = base * taper * 0.95
    d.add(f"{name}t", "pyramid", (w, w, sl), vadd(p, vmul(v, sl * 0.45)), rot_to_dir(v), tip_role, j, lod)
    return vadd(p, vmul(v, sl * 0.9))


# ---------------------------------------------------------------- Kopf
class Kit:
    """Kopf-Rahmen: lokale Koordinaten (Kiefergelenk = Ursprung, X vorne, Z oben), beliebig gedreht."""

    def __init__(self, d, at, R0, sc, j, jj, pre, jaw_open):
        self.d, self.sc, self.j, self.jj, self.pre = d, sc, j, jj, pre
        self.f = Frame(at, R0)
        self.jr = pitch(-jaw_open)
        self.a = {}

    def p(self, l, jaw=False):
        v = vmul(l, self.sc)
        return self.f.p(mvec(self.jr, v) if jaw else v)

    def dir(self, v, jaw=False):
        return self.f.dir(mvec(self.jr, v) if jaw else v)

    def add(self, name, shape, size, at, role, jaw=False, r=IDENT, lod=LOD_CORE, mat=None):
        R0 = mmul(self.f.r, mmul(self.jr, r) if jaw else r)
        return self.d.add(self.pre + name, shape, vmul(size, self.sc), self.p(at, jaw), R0, role,
                          self.jj if jaw else self.j, lod, mat)

    def box(self, name, size, at, role, jaw=False, r=IDENT, lod=LOD_CORE, mat=None):
        return self.add(name, "box", size, at, role, jaw, r, lod, mat)

    def wedge(self, name, size, at, role, jaw=False, r=IDENT, lod=LOD_CORE, mat=None):
        return self.add(name, "wedge", size, at, role, jaw, r, lod, mat)

    def fang(self, name, x, y, z, L, w=0.09, down=True, jaw=False, lod=LOD_DETAIL, role="w", lean=0.0):
        """Zahn (Pyramide). down: hängt vom Oberkiefer."""
        r = mmul(pitch(lean), flip_down()) if down else pitch(-lean)
        self.add(name, "pyramid", (w, w * 0.75, L), (x, y, z - L / 2 if down else z + L / 2), role, jaw, r, lod)

    def horn(self, name, at, dirv, L, base, segs=3, bend=0.0, axis=(0, 1, 0), role="b", tip_role="w", taper=0.5,
             lod=LOD_CORE):
        return horn(self.d, self.pre + name, self.p(at), self.dir(dirv), L * self.sc, base * self.sc, segs, bend,
                    self.dir(axis), role, tip_role, self.j, taper, lod)

    def blade(self, name, a, b, width, nrm, th, role, jaw=False, lod=LOD_CORE, mat=None):
        blade(self.d, self.pre + name, self.p(a, jaw), self.p(b, jaw), width * self.sc, self.dir(nrm, jaw),
              th * self.sc, role, self.jj if jaw else self.j, lod, mat)


def dhead(d, at, R0=IDENT, sc=1.0, j="Head", jj="Jaw", parent="Neck", pre="h", jaw_open=16.0,
          skull=(0.95, 0.86, 0.64), snout=(1.0, 0.56, 0.32), bridge=0.55, taper=0.8, nose="bump", brow=16.0,
          eye=1.0, eye_x=None, eye_z=0.56, round_eye=False, jaw=(0.94, 0.2), upper=5, lower=4, fang=1.0, tooth=0.14,
          hook=0.0, cheek=True, lite=False, main="g", top="gd", lip="bd", under="b", socket="gdd", pivot=None):
    """Drachenkopf. Gibt Kit mit Ankern zurück (k.a: back, top, brow, nose, chin, cheek; links = +Y).
    skull (L, B, H), snout (L, B, H), bridge = Anteil der Schnauze unter dem Stirn-Keil, taper = Spitze/Ansatz,
    nose "bump"/"flat"/None, brow = Neigung der Braue (Grad, böse > 0), jaw = (Länge relativ, Höhe),
    upper/lower = Zähne je Seite, fang = Länge der Eckzähne, hook = Schnabelhaken vorne, lite = Sparfassung."""
    k = Kit(d, at, R0, sc, j, jj, pre, jaw_open)
    d.joint(j, parent, pivot or k.p((-0.15, 0, 0.2)))
    d.joint(jj, j, k.p((0, 0, 0)))
    L, W, H = skull
    Ls, Ws, Hs = snout
    x0, x1 = -0.35, L - 0.35
    xe = x1 + Ls
    k.box("sk", (L, W, H), ((x0 + x1) / 2, 0, H / 2), main)
    if not lite:
        k.box("sktop", (L * 0.8, W * 0.62, 0.07), ((x0 + x1) / 2 - 0.02, 0, H + 0.025), top)
    if lite:
        k.box("sn", (Ls + 0.1, Ws, Hs), (x1 + Ls / 2 - 0.05, 0, Hs / 2 + 0.01), main)
    else:
        La = Ls * 0.55
        k.box("sna", (La + 0.1, Ws, Hs), (x1 + La / 2 - 0.05, 0, Hs / 2 + 0.01), main)
        k.box("snb", (Ls - La + 0.04, Ws * taper, Hs * 0.94), (xe - (Ls - La) / 2, 0, Hs * 0.47 + 0.01), main)
    hb = H * 0.92 - Hs
    if bridge > 0 and hb > 0.05:
        k.wedge("br", (Ls * bridge, Ws * 0.92, hb), (x1 + Ls * bridge / 2 - 0.01, 0, Hs + hb / 2), main)
        if not lite:
            a = math.degrees(math.atan2(hb, Ls * bridge))
            k.box("brt", (math.hypot(hb, Ls * bridge) * 0.86, Ws * 0.3, 0.05),
                  (x1 + Ls * bridge * 0.48, 0, Hs + hb * 0.55), top, r=pitch(-a))
    if nose == "bump":
        k.box("no", (Ls * 0.26, Ws * taper * 0.96, Hs * 0.42), (xe - Ls * 0.15, 0, Hs * 1.08), top)
        for sd, s in SIDES:
            k.box(f"nos{sd}", (0.08, 0.05, 0.08), (xe - Ls * 0.1, s * Ws * taper * 0.47, Hs * 1.1), "k",
                  lod=LOD_DETAIL)
    elif nose == "flat":
        for sd, s in SIDES:
            k.box(f"nos{sd}", (0.1, 0.07, 0.05), (xe - 0.12, s * Ws * taper * 0.28, Hs * 0.96), "k", lod=LOD_DETAIL)
    if hook:
        k.blade("hk", (xe - 0.04, 0, Hs * 0.62), (xe + hook * 0.45, 0, -hook * 1.1), Hs * 1.05, (0, 1, 0),
                Ws * taper * 0.62, lip)
    if not lite or nose == "bump":
        k.box("roof", (Ls + 0.3, Ws * 0.8, 0.05), (x1 + Ls / 2 - 0.2, 0, -0.01), "p")
    ex = eye_x if eye_x is not None else x1 - 0.24
    ez = H * eye_z
    e = eye
    for sd, s in SIDES:
        y = W / 2
        if not lite:
            k.box(f"so{sd}", (0.4 * e, 0.04, 0.3 * e), (ex, s * y, ez), socket)
        k.box(f"ey{sd}", (0.3 * e, 0.07, 0.22 * e), (ex + 0.01, s * (y + 0.008), ez), "am")
        k.box(f"pu{sd}", ((0.16 if round_eye else 0.08) * e, 0.09, (0.17 if round_eye else 0.21) * e),
              (ex + 0.04 * e, s * (y + 0.012), ez), "k")
        if not lite:
            k.box(f"sh{sd}", (0.06 * e, 0.1, 0.06 * e), (ex - 0.05 * e, s * (y + 0.014), ez + 0.06 * e), "w",
                  lod=LOD_DETAIL)
        if brow is not None:
            k.box(f"bw{sd}", (0.56 * e, 0.17, 0.12), (ex + 0.02, s * (y - 0.02), ez + 0.17 * e), top, r=pitch(-brow))
        if cheek and not lite:
            k.box(f"ch{sd}", (0.34, 0.06, H * 0.36), (0.0, s * (y + 0.01), H * 0.24), top)
            k.box(f"li{sd}", (Ls * 0.96, 0.05, 0.07), (x1 + Ls * 0.46, s * Ws * 0.49, 0.02), lip, lod=LOD_DETAIL)
        tl = [tooth * f for f in (1.0, 0.7, 1.15, 0.75, 1.0, 0.7, 1.1)]
        for t in range(upper):
            x = x1 + 0.08 + (Ls - 0.2) * (t / max(1, upper - 1))
            wy = Ws * (0.44 if x < x1 + Ls * 0.55 else 0.44 * taper)
            big = t == upper - 1 and fang > 0
            k.fang(f"ut{sd}{t}", x, s * wy, 0.0, tl[t % 7] * (1.7 * fang if big else 1), 0.1 if big else 0.08,
                   lod=LOD_CORE if big else LOD_DETAIL)
    Lj, Hj = (x1 + Ls) * jaw[0], jaw[1]
    k.box("jw", (Lj, Ws * 0.9, Hj), (Lj / 2, 0, -Hj / 2 - 0.02), main, jaw=True)
    if not lite:
        k.box("jb", (Lj * 0.55, W * 0.8, Hj * 1.05), (Lj * 0.2, 0, -Hj * 0.5 - 0.03), main, jaw=True)
        k.box("ju", (Lj * 0.84, Ws * 0.6, 0.05), (Lj * 0.45, 0, -Hj - 0.045), under, jaw=True)
    k.box("ji", (Lj * 0.95, Ws * 0.76, 0.04), (Lj * 0.5, 0, 0.0), "pd", jaw=True)
    if not lite:
        k.box("to", (Lj * 0.62, Ws * 0.4, 0.06), (Lj * 0.48, 0, 0.04), "p", jaw=True)
    for sd, s in SIDES:
        for t in range(lower):
            x = Lj - 0.08 - (Ls - 0.25) * (t / max(1, lower))
            k.fang(f"lt{sd}{t}", x, s * Ws * 0.38, -0.02, tooth * (1.2 if t == 0 else 0.8), 0.075, down=False, jaw=True)
    k.a = dict(back=(x0, 0, H * 0.85), top=((x0 + x1) / 2, 0, H), brow=(ex, W * 0.42, H), nose=(xe - 0.15, 0, Hs * 1.2),
               cheek=(-0.12, W / 2, H * 0.25), chin=(Lj, 0, -Hj), corner=(x0 + 0.08, W * 0.4, H * 0.8), xe=xe, x1=x1)
    return k


# ---------------------------------------------------------------- Flügel
def bat_wing(d, S, E, W, tips, root, bone=0.16, th=0.045, sag=0.3, membrane="gl", membrane2=None, bone_role="g",
             finger_role="gd", claw="w", names=("Wing", "WingTip"), pre="w", inner_sag=0.3, parent="Body", two=False):
    """Flughaut-Flügel (links und rechts). Punkte für die linke Seite (+Y):
    S Schulter, E Ellbogen, W Handgelenk, tips = Fingerspitzen von vorne/aussen nach hinten/innen,
    root = Ansatz der Haut hinten am Körper. sag = Bogen des Hautrands zwischen den Fingern (0..0.5), two = Finger aus 2 Stücken (läuft dünner aus)."""
    m2 = membrane2 or membrane
    for sd, s in SIDES:
        jw, jt = f"{names[0]}{sd}", f"{names[1]}{sd}"
        M = [mirror(p, s) for p in (S, E, W, root)]
        S_, E_, W_, Ro = M
        T_ = [mirror(p, s) for p in tips]
        d.joint(jw, parent, S_)
        d.joint(jt, jw, W_)
        d.beam(f"{pre}up{sd}", S_, E_, bone * 1.5, bone * 1.5, bone_role, jw, extend=bone)
        d.beam(f"{pre}fo{sd}", E_, W_, bone * 1.15, bone * 1.15, bone_role, jw, extend=bone)
        d.box(f"{pre}kn{sd}", (bone * 1.7,) * 3, W_, finger_role, jt)
        for i, t in enumerate(T_):
            m = vlerp(W_, t, 0.55) if two else t
            d.beam(f"{pre}fi{sd}{i}", W_, m, bone * 0.7, bone * 0.7, finger_role, jt, extend=0.03)
            if two:
                d.beam(f"{pre}fj{sd}{i}", m, t, bone * 0.5, bone * 0.5, finger_role, jt)
        out = norm(vsub(T_[0], W_))
        d.spike(f"{pre}cl{sd}", bone * 0.9, bone * 3.2, vadd(W_, vmul(norm(vsub(W_, E_)), bone * 0.6)),
                vadd(norm(vsub(W_, E_)), (0.7, 0, 0.35)), claw, jt)
        for i in range(len(T_) - 1):
            a, b = T_[i], T_[i + 1]
            mid = vlerp(vlerp(a, b, 0.5), W_, sag)
            r = membrane if i % 2 == 0 else m2
            tri(d, f"{pre}ma{sd}{i}", W_, a, mid, th, r, jt)
            tri(d, f"{pre}mb{sd}{i}", W_, mid, b, th, r, jt)
        last = T_[-1]
        mid = vlerp(vlerp(last, Ro, 0.5), E_, inner_sag)
        r = membrane if (len(T_) - 1) % 2 == 0 else m2
        tri(d, f"{pre}mc{sd}", W_, last, E_, th, r, jw)
        tri(d, f"{pre}md{sd}", E_, last, mid, th, r, jw)
        tri(d, f"{pre}me{sd}", E_, mid, Ro, th, r, jw)
        tri(d, f"{pre}mf{sd}", E_, Ro, S_, th, r, jw)
        d.anchors[f"wing_tip_{sd}"] = T_[0]
        d.anchors[f"wrist_{sd}"] = W_


# ---------------------------------------------------------------- Beine
def stump_leg(d, side, s, H, K, F, w=0.6, names=("LegUpper", "LegLower", "Foot"), toes=3, claw=0.24, main="g",
              dark="gd", nail="w", pre="l", foot=1.0, knee=True):
    """Drachenbein mit wenigen Teilen: H Hüfte, K Knie, F Fussgelenk (Boden = F.z - 0.16 w). Links = +Y."""
    H, K, F = (mirror(p, s) for p in (H, K, F))
    ju, jl, jf = (f"{n}{side}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
    fw = (1, 0, 0)
    d.beam(f"{pre}th{side}", vadd(H, (0, 0, w * 0.25)), K, w, w * 1.25, main, ju, up=fw, extend=w * 0.2)
    d.beam(f"{pre}sh{side}", K, F, w * 0.72, w * 0.78, main, jl, up=fw, extend=w * 0.3)
    if knee:
        d.box(f"{pre}kn{side}", (w * 0.3, w * 0.76, w * 0.42), vadd(K, (w * 0.38, 0, 0)), dark, jl)
    d.box(f"{pre}fo{side}", (w * 1.15 * foot, w * 0.92, w * 0.34), vadd(F, (w * 0.22, 0, 0.0)), dark, jf)
    for t in range(toes):
        y = (-0.3 + 0.6 * t / max(1, toes - 1)) * w
        d.spike(f"{pre}cl{side}{t}", w * claw * 1.1, w * claw * 2.0,
                vadd(F, (w * (0.72 * foot), y, -0.02 * w)), (1, 0, -0.22), nail, jf)


def drake_leg(d, side, s, H, K, F, w=0.6, names=("LegUpper", "LegLower", "Foot"), toes=3, claw=0.24, main="g",
              dark="gd", nail="w", pre="l", foot=1.0, front=False, bend=1.0, scale=None):
    """Schönes Drachenbein statt Säule: dicker Schenkel, schmaler Unterschenkel, Fersengelenk, einzelne Zehen.
    Punkte wie stump_leg (H Hüfte, K Knie, F Fuss am Boden). front=True: Vorderbein (Ellbogen hinten, kein Fersengelenk).
    bend = Stärke der Knickung (0 gerade, 1 normal), scale = Farbrolle einer Schuppenplatte aussen am Schenkel."""
    H, K, F = (mirror(p, s) for p in (H, K, F))
    b = bend * w
    fw = (1, 0, 0)
    if front:
        K = vadd(K, (-0.38 * b, 0, 0.05 * w))
        A = vadd(F, (-0.06 * w, 0, 0.22 * w))
    else:
        K = vadd(K, (0.42 * b, 0.04 * s * w, 0.08 * w))
        A = vadd(F, (-0.55 * b, 0, 0.72 * w))
    ju, jl, jf = (f"{n}{side}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    top, mid = vadd(H, (0, 0, w * 0.3)), vlerp(H, K, 0.62)
    d.beam(f"{pre}th{side}", top, mid, w * 0.98, w * (1.2 if front else 1.55), main, ju, up=fw, extend=w * 0.08)
    d.beam(f"{pre}tk{side}", vlerp(H, K, 0.35), K, w * 0.8, w * (0.86 if front else 1.0), main, ju, up=fw, extend=w * 0.22)
    d.beam(f"{pre}sh{side}", K, A, w * 0.6, w * (0.66 if front else 0.62), main, jl, up=fw, extend=w * 0.18)
    if not front:
        d.beam(f"{pre}fe{side}", A, vadd(F, (0.05 * w, 0, 0.02 * w)), w * 0.56, w * 0.5, dark, jf, up=fw, extend=w * 0.12)
    if scale:
        d.box(f"{pre}sc{side}", (w * 0.8, w * 0.14, w * 0.8), vadd(vlerp(top, mid, 0.45), (0, s * w * 0.5, 0)), scale, ju, rot=pitch(45))
    d.box(f"{pre}fo{side}", (w * 0.8 * foot, w * 0.8, w * 0.32), vadd(F, (w * 0.12, 0, 0)), dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / max(1, toes - 1) if toes > 1 else 0
        a = math.radians(20 * q)
        v = (math.cos(a), math.sin(a), 0)
        base = vadd(F, (w * 0.38 * foot, 0.3 * q * w, 0))
        tip = vadd(base, vmul(v, w * (0.5 - 0.08 * abs(q)) * foot))
        d.beam(f"{pre}to{side}{t}", base, tip, w * 0.27, w * 0.27, dark, jf)
        d.spike(f"{pre}cl{side}{t}", w * claw * 1.0, w * claw * 1.9, vadd(tip, (0, 0, -0.03 * w)), vadd(v, (0, 0, -0.25)), nail, jf)


def drake_legs4(d, hx, fx, y, z, w=0.6, knee=0.12, toes=3, claw=0.24, wf=None, ground=0.0, stance=1.12, bend=1.0, **kw):
    """Vier drake_leg-Beine, Aufruf wie legs4. stance = wie weit die Füsse nach aussen stehen (1 = gerade unter der Hüfte)."""
    kw.pop("knee", None)
    for x, nm, pre, ww, fr in ((hx, ("LegUpper", "LegLower", "Foot"), "l", w, False),
                               (fx, ("FrontUpper", "FrontLower", "FrontFoot"), "v", wf or w * 0.88, True)):
        for sd, s in SIDES:
            drake_leg(d, sd, s, (x, y, z), (x, y * (1 + stance) / 2 + 0.06 * ww, ground + (z - ground) * 0.55),
                      (x + (0.1 if fr else 0) * ww, y * stance, ground + 0.16 * ww), ww, nm, toes=toes, claw=claw, pre=pre,
                      front=fr, bend=bend, **kw)


# ---------------------------------------------------------------- Rumpf
def torso(d, pts, sizes, n=5, role="g", belly="b", belly2=None, pre="t", j="Body", shoulder=None, keel=0.16):
    """Geformter Rumpf statt Kasten: weiche Kurve durch pts (Hüfte -> Taille -> Brust -> Halsansatz) mit
    sizes = (Breite, Höhe) je Punkt, dazu Bauchplatten. Taille schmaler und flacher als Brust = Drachenlinie.
    shoulder = Farbrolle für zwei schräge Schulterplatten (Flügelansatz) an der Brust (vorletzter Punkt)."""
    P = smooth(pts, n)
    acc = [0.0]
    for a, b in zip(pts, pts[1:]):
        acc.append(acc[-1] + vlen(vsub(b, a)))

    def at(u):
        q = u * acc[-1]
        for i in range(len(pts) - 1):
            if q <= acc[i + 1] or i == len(pts) - 2:
                f = min(1.0, max(0.0, (q - acc[i]) / max(1e-9, acc[i + 1] - acc[i])))
                f = f * f * (3 - 2 * f)
                return tuple(sizes[i][k] + (sizes[i + 1][k] - sizes[i][k]) * f for k in (0, 1))
    for i in range(n):
        a, b = P[i], P[i + 1]
        w, h = at((i + 0.5) / n)
        d.beam(f"{pre}r{i}", a, b, w, h, role, j, extend=0.16 * h)
        d.beam(f"{pre}k{i}", a, b, w * 0.72, h * 1.12, role, j, extend=0.08 * h)
        if belly:
            t = norm(vsub(b, a))
            dn = cross(norm(cross(t, (0, 0, 1))), t)
            dn = dn if dn[2] < 0 else vmul(dn, -1)
            o = vmul(dn, h * 0.56)
            d.beam(f"{pre}b{i}", vadd(a, o), vadd(b, o), w * 0.56, keel, belly if i % 2 == 0 or not belly2 else belly2, j, extend=0.03)
    if shoulder:
        c, (w, h) = pts[-2], sizes[-2]
        for sd, s in SIDES:
            d.box(f"{pre}s{sd}", (h * 0.75, w * 0.24, h * 0.6), vadd(c, (-0.05 * h, s * w * 0.46, h * 0.2)), shoulder, j,
                  rot=mmul(roll(-24 * s), pitch(-18)))
    return P


# ---------------------------------------------------------------- Schlangen- und Festival-Drachen
def smooth(ctrl, n):
    """n+1 Punkte gleichmässig auf einer weichen Kurve durch die Stützpunkte ctrl (Catmull-Rom)."""
    c = [vsub(vmul(ctrl[0], 2), ctrl[1])] + list(ctrl) + [vsub(vmul(ctrl[-1], 2), ctrl[-2])]
    fine = []
    for i in range(1, len(c) - 2):
        for t in (k / 24 for k in range(24)):
            a, b, e, f = c[i - 1], c[i], c[i + 1], c[i + 2]
            fine.append(tuple(0.5 * (2 * b[k] + (e[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * e[k] - f[k]) * t * t
                                     + (3 * b[k] - a[k] - 3 * e[k] + f[k]) * t ** 3) for k in range(3)))
    fine.append(tuple(ctrl[-1]))
    acc = [0.0]
    for a, b in zip(fine, fine[1:]):
        acc.append(acc[-1] + vlen(vsub(b, a)))
    out, k = [], 0
    for i in range(n + 1):
        s = acc[-1] * i / n
        while k < len(fine) - 2 and acc[k + 1] < s:
            k += 1
        out.append(vlerp(fine[k], fine[k + 1], (s - acc[k]) / max(1e-9, acc[k + 1] - acc[k])))
    return out


def serpent(d, pts, size, body=(0.45, 0.65), tails=3, necks=2, up=(0, 0, 1), role="g", belly="b", ring="gd", fin="gl",
            fin_h=0.5, fin_every=1, side=None, pre="s", extend=0.3, neon_fin=False, loop=False):
    """Langer Schlangenkörper entlang pts (Schwanzspitze -> Kopf), legt Body, Tail1.. und Neck, Neck2.. an.
    size = Funktion u -> (Breite, Höhe) mit u 0 (Schwanz) .. 1 (Kopf). body = Anteil u, der zum Gelenk Body gehört.
    belly/ring/fin/side = Farbrollen für Bauchplatte, Schuppenring, Rückenzacke, Seitenschuppe (None = weglassen).
    loop=False: Rücken zeigt immer nach oben. loop=True: Rücken läuft mit der Kurve mit (für Schlaufen, Ringe, Spiralen).
    Rückgabe: Liste Stücke mit c (Mitte), x (vorwärts), y (links), z (oben), L, w, h, j, u. Kopf-Eltern-Gelenk = Stück[-1].j"""
    n = len(pts) - 1
    i0, i1 = max(1, round(body[0] * n)), min(n - 1, max(round(body[0] * n) + 1, round(body[1] * n)))
    d.joint("Body", "Root", vlerp(pts[i0], pts[i1], 0.5))
    jn = ["Body"] * n
    for k in range(tails):                                     # Tail1 am Körper, dann Richtung Spitze
        a, b = round(i0 * (1 - k / tails)), round(i0 * (1 - (k + 1) / tails))
        if a > b:
            d.joint(f"Tail{k + 1}", f"Tail{k}" if k else "Body", pts[a])
            for i in range(b, a):
                jn[i] = f"Tail{k + 1}"
    for k in range(necks):
        a, b = i1 + round((n - i1) * k / necks), i1 + round((n - i1) * (k + 1) / necks)
        if b > a:
            nm = "Neck" if k == 0 else f"Neck{k + 1}"
            d.joint(nm, "Body" if k == 0 else "Neck" if k == 1 else f"Neck{k}", pts[a])
            for i in range(a, b):
                jn[i] = nm
    out = []
    z = up
    for i in range(n):
        a, b = pts[i], pts[i + 1]
        u = (i + 0.5) / n
        x = norm(vsub(b, a))
        if not loop:                                           # sanft zur Welt-Oben-Richtung zurückdrehen
            z = vadd(vmul(z, 0.25), up)
        z = norm(vsub(z, vmul(x, dot(z, x))))
        y = cross(z, x)
        w, h = size(u)
        L = vlen(vsub(b, a))
        c = vlerp(a, b, 0.5)
        Rm = cols(x, y, z)
        J = jn[i]

        def at(dx, dy, dz, c=c, x=x, y=y, z=z):
            return vadd(c, vadd(vmul(x, dx), vadd(vmul(y, dy), vmul(z, dz))))
        d.add(f"{pre}b{i}", "box", (L + extend * min(w, h), w, h), c, Rm, role, J)
        if belly:
            d.add(f"{pre}u{i}", "box", (L * 0.94, w * 0.72, h * 0.12 + 0.03), at(0, 0, -h / 2), Rm, belly, J)
        if ring:
            d.add(f"{pre}r{i}", "box", (L * 0.24, w * 1.09, h * 0.98), at(-L * 0.3, 0, h * 0.06), Rm, ring, J)
        if side:
            for sd, s in SIDES:
                gem(d, f"{pre}g{i}{sd}", at(L * 0.14, s * w * 0.51, h * 0.04), x, y, min(L * 0.6, h * 0.62), 0.07, side, J)
        if fin and i % fin_every == 0:
            blade(d, f"{pre}f{i}", at(L * 0.08, 0, h * 0.42), at(-L * 0.45, 0, h * (0.5 + fin_h) + 0.05), L * 0.8, y,
                  0.09 + w * 0.05, fin, J, mat="Neon" if neon_fin else None)
        out.append(dict(c=c, x=x, y=y, z=z, L=L, w=w, h=h, j=J, u=u, at=at))
    return out


def antler(d, name, at, dirv, L, w, role="b", tip_role="bd", j="Head", side=1, twigs=2):
    """Geweih-Stange nach hinten oben mit Zweigen nach vorne (je Zweig 1 Teil). side = +1 links, -1 rechts."""
    v = norm(dirv)
    P = [at]
    for k in range(3):
        P.append(vadd(P[-1], vmul(v, L / 3)))
        v = norm(vadd(v, (0.12, 0.12 * side, 0.28)))
    for k in range(3):
        q = w * (1 - 0.24 * k)
        d.beam(f"{name}{k}", P[k], P[k + 1], q, q, role if k < 2 else tip_role, j, extend=q * 0.5)
    for k in range(twigs):
        a = P[k + 1]
        d.beam(f"{name}z{k}", a, vadd(a, vmul(norm((0.75, 0.3 * side, 0.9)), L * (0.32 - 0.06 * k))), w * 0.6, w * 0.6,
               tip_role, j, extend=w * 0.2)
    return P[-1]


def whisker(d, name, pts, w, role="gl", j="Head", tip_role=None):
    """Langer Bartfaden (Punkte mit smooth/bez erzeugen), wird zur Spitze dünner."""
    n = len(pts) - 1
    for i in range(n):
        q = w * (1 - 0.6 * i / n)
        d.beam(f"{name}{i}", pts[i], pts[i + 1], q, q, tip_role if tip_role and i >= n - 1 else role, j, extend=q * 0.6)


def mane(d, name, c, x, up, r, L, n, width, roles, j, back=0.9, th=0.09, arc=(0, 360), stretch=1.0, mat=None):
    """Kranz aus n Klingen um den Punkt c (x = Blickrichtung, up = oben): zeigen nach aussen und mit back nach hinten.
    r = Abstand der Wurzel von der Mitte, L = Länge, arc = Winkelbereich (90 = oben, 0 = links), stretch = Höhe/Breite."""
    x = norm(x)
    z = norm(vsub(up, vmul(x, dot(up, x))))
    y = cross(z, x)
    full = abs(arc[1] - arc[0]) >= 360
    for i in range(n):
        a = math.radians(arc[0] + (arc[1] - arc[0]) * i / (n if full else max(1, n - 1)))
        o = vadd(vmul(y, math.cos(a)), vmul(z, math.sin(a) * stretch))
        p = vadd(c, vmul(o, r))
        t = norm(vsub(norm(o), vmul(x, back)))
        nr = norm(vadd(vmul(norm(o), back), x))
        blade(d, f"{name}{i}", p, vadd(p, vmul(t, L * (1 if i % 2 == 0 else 0.78))), width, nr, th,
              roles[i % len(roles)], j, mat=mat)


def legs4(d, hx, fx, y, z, w=0.6, knee=0.12, toes=3, claw=0.24, wf=None, ground=0.0, **kw):
    """Vier stump_leg-Beine: hx/fx = x der Hinter-/Vorderbeine, y = halbe Spurbreite, z = Höhe der Hüfte."""
    for x, nm, pre, ww, kn in ((hx, ("LegUpper", "LegLower", "Foot"), "l", w, knee),
                               (fx, ("FrontUpper", "FrontLower", "FrontFoot"), "v", wf or w, -knee)):
        for sd, s in SIDES:
            stump_leg(d, sd, s, (x, y, z), (x + kn, y * 1.06, ground + (z - ground) * 0.5),
                      (x, y * 1.08, ground + 0.17 * ww), ww, nm, toes=toes, claw=claw, pre=pre, **kw)


# ---------------------------------------------------------------- Abschluss
def glow(d, roles=("am",), prefixes=()):
    """Teile dieser Rollen bzw. Namens-Präfixe leuchten (Neon)."""
    for p in d.parts:
        if p.role in roles or (prefixes and p.name.startswith(tuple(prefixes))):
            p.material = "Neon"


def autolod(d, keep=155, first=(), never=()):
    """Kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens keep Teile hat.
    first / never = Namens-Präfixe, die zuerst wegfallen bzw. immer bleiben (z.B. Krone, Säulen)."""
    per = {}
    core = [p for p in d.parts if p.lod <= LOD_CORE]
    for p in core:
        per[p.joint] = per.get(p.joint, 0) + 1
    for p in sorted(core, key=lambda p: (not (first and p.name.startswith(tuple(first))), p.volume)):
        if d.count(1) <= keep:
            break
        if per[p.joint] > 1 and (p.role not in ("am", "k") or (first and p.name.startswith(tuple(first)))) and not (
                never and p.name.startswith(tuple(never))):
            p.lod = LOD_DETAIL
            per[p.joint] -= 1


def finish(d, neon=("am",), neon_names=(), keep=155, first=(), never=()):
    glow(d, neon, neon_names)
    autolod(d, keep, first, never)
    d.ground()
    return d
