"""Chronarch – Ei "Hourglass", Secret, Grösse 10. Sandfarbener Zeitdrache mit einer glühenden Sanduhr in der Brust.

Erkennungsmerkmal: eine grosse Sanduhr, in Bronze gefasst, sitzt vorne in der Brust, der Sand leuchtet. Stolzer Vierbeiner mit
hohem gebeugtem Hals, eine Vorderpranke erhoben, Schneckenhörner aus Bronze und zwei steil aufgestellte nachtblaue Segelflügel.
Gelenke zusätzlich: Hourglass (am Body), Wing/WingTip, Neck..Neck3, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.93, 0.76, 0.46),            # g   Wüstensand
    light=(0.20, 0.32, 0.72),      # gl  Flughaut nachtblau
    dark=(0.68, 0.38, 0.14),       # gd  Bronze
    darker=(0.11, 0.15, 0.38),     # gdd Mitternacht
    belly=(1.0, 0.93, 0.74),       # b   heller Sand
    belly_dark=(0.66, 0.86, 1.0),  # bd  Glas
    mouth=(0.92, 0.42, 0.36),
    eye=(1.0, 0.80, 0.26),         # am  Leuchtsand
)


def kette(d, pre, P, W, J, sg=1, role="g", belly="b", fin=None, fh=0.6, nf=99):
    """Hals oder Schwanz: Stücke, Bauchplatten und Rückenzacken. sg = +1 läuft zum Kopf, -1 zur Schwanzspitze."""
    for i, w in enumerate(W):
        a, b = P[i], P[i + 1]
        x = norm(vsub(b, a))
        z = vmul(norm(cross(x, (0, 1, 0))), sg)
        d.beam(f"{pre}a{i}", a, b, w * 0.92, w, role, J[i], up=z, extend=0.3 * w)
        if belly:
            o = vmul(z, -w * 0.5)
            d.beam(f"{pre}b{i}", vadd(vlerp(a, b, 0.06), o), vadd(vlerp(a, b, 0.94), o), w * 0.6, 0.16, belly, J[i], up=z)
        if fin and i < nf:
            q = vadd(vlerp(a, b, 0.5), vmul(z, w * 0.4))
            blade(d, f"{pre}z{i}", q, vadd(q, vadd(vmul(z, fh * (0.4 + w * 0.6)), vmul(x, -0.5 * sg))), 0.4 + 0.3 * w, (0, 1, 0), 0.17, fin, J[i])


def sanduhr(d, c, up, h, r, j):
    """Sanduhr: zwei Bronzeplatten, vier Säulen, Glas in Stufen zur Mitte schmal, innen leuchtender Sand."""
    z = norm(up)
    x = norm(vsub((1, 0, 0), vmul(z, z[0])))
    y = cross(z, x)
    Rm = cols(x, y, z)

    def at(a, b, e):
        return vadd(c, vadd(vmul(x, a), vadd(vmul(y, b), vmul(z, e))))
    for i, sg in enumerate((1, -1)):
        d.add(f"up{i}", "box", (2 * r, 2 * r, 0.26), at(0, 0, sg * h / 2), Rm, "gd", j)
        d.add(f"uq{i}", "box", (1.5 * r, 1.5 * r, 0.24), at(0, 0, sg * (h / 2 + 0.2)), Rm, "gdd", j)
        for n, (f, e, hh) in enumerate(((1.5, 0.37, 0.24), (1.08, 0.18, 0.16), (0.62, 0.05, 0.12))):
            role = "am" if (sg < 0 and n < 2) or (sg > 0 and n >= 1) else "bd"
            d.add(f"ug{i}{n}", "box", (f * r, f * r, hh * h), at(0, 0, sg * e * h), Rm, role, j)
    for i, (a, b) in enumerate(((1, 1), (1, -1), (-1, 1), (-1, -1))):
        d.beam(f"us{i}", at(a * r * 0.82, b * r * 0.82, -h / 2), at(a * r * 0.82, b * r * 0.82, h / 2), 0.2, 0.2, "gd", j)


def build():
    d = Dino("Chronarch", PAL, "Sauropod", 0.46)
    d.joint("Body", "Root", (-0.7, 0, 4.0))
    torso(d, [(-2.7, 0, 3.75), (-1.2, 0, 3.95), (0.7, 0, 4.4), (1.8, 0, 5.5)], [(1.7, 1.75), (1.4, 1.35), (2.3, 2.4), (1.5, 1.6)], n=5, belly="b", keel=0.18,
          shoulder="gd")
    # hoher, stolz gebeugter Hals
    N = smooth([(1.6, 0, 5.3), (2.3, 0, 6.8), (2.3, 0, 8.4), (2.9, 0, 9.7), (4.1, 0, 9.9)], 6)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3", "Neck3"]
    for nm, par, t in (("Neck", "Body", 0), ("Neck2", "Neck", 2), ("Neck3", "Neck2", 4)):
        d.joint(nm, par, N[t])
    kette(d, "n", N, (1.45, 1.28, 1.14, 1.02, 0.94, 0.9), J, fin="gl", fh=0.8, nf=5)
    k = dhead(d, (4.05, 0, 9.55), pitch(-26), 1.65, parent="Neck3", jaw_open=14, skull=(0.98, 0.86, 0.64), snout=(1.1, 0.56, 0.34), bridge=0.72,
              taper=0.78, nose="bump", brow=20, eye=1.15, upper=3, lower=1, fang=1.2, cheek=False, main="g", top="gd", lip="gd", under="b")
    for sd, s in SIDES:                                          # Schneckenhörner: Spirale wie eine Uhrfeder
        pr = None
        for i in range(8):
            a, r = math.radians(85 + 52 * i), 0.74 - 0.075 * i
            q = k.p((-0.45 + r * math.cos(a), s * (0.36 + 0.08 * i), 0.0 + r * math.sin(a)))
            if pr:
                w = 0.66 - 0.055 * i
                d.beam(f"ho{sd}{i}", pr, q, w, w, "gd" if i < 7 else "am", "Head", up=(0, 1, 0), extend=0.2)
            pr = q
    # Sanduhr in der Brust
    c = (2.2, 0, 4.1)
    sanduhr(d, c, (0.35, 0, 0.94), 2.8, 0.8, d.joint("Hourglass", "Body", c))
    # Segelflügel: steil, hoch, Finger mit Zeigerspitzen
    S, E, W, Ro = (0.7, 0.95, 5.4), (-0.4, 2.0, 7.2), (0.4, 3.1, 9.0), (-1.9, 0.7, 4.8)
    tips = [(-0.5, 5.2, 15.4), (-3.0, 7.5, 14.6), (-5.0, 8.6, 12.4), (-5.6, 8.1, 9.6), (-4.8, 5.9, 7.1)]
    bat_wing(d, S, E, W, tips, Ro, bone=0.34, sag=0.1, inner_sag=0.22, th=0.09, membrane="gl", membrane2="gdd", bone_role="g", finger_role="gd", claw="am")
    nn = norm(cross(vsub(tips[1], W), vsub(tips[3], W)))
    for sd, s in SIDES:
        for i, t in enumerate(tips):                             # Zeigerspitzen
            v = norm(vsub(t, W))
            blade(d, f"wt{sd}{i}", mirror(vadd(t, vmul(v, -0.3)), s), mirror(vadd(t, vmul(v, 1.2)), s), 0.62, mirror(nn, s), 0.16, "am" if i % 2 == 0 else "b",
                  f"WingTip{sd}")
    # Beine, rechte Vorderpranke erhoben
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-2.3, 0.95, 3.7), (-2.3, 1.2, 2.1), (-2.4, 1.3, 0.22), 1.4, dark="gdd", nail="am", claw=0.27)
        F, K = ((1.0, 1.3, 0.2), (0.9, 1.3, 2.3)) if s > 0 else ((2.5, 1.3, 1.5), (1.75, 1.35, 2.5))
        drake_leg(d, sd, s, (0.8, 1.1, 4.0), K, F, 1.2, ("FrontUpper", "FrontLower", "FrontFoot"), front=True, dark="gdd", nail="am", claw=0.27, pre="v")
    # Schwanz mit Zeigerspitze
    T = smooth([(-3.0, 0, 3.7), (-4.7, 0, 2.9), (-6.4, 0.3, 2.2), (-8.1, 0.9, 2.5), (-9.2, 1.4, 4.0)], 8)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4", "Tail5"]
    for i, t in enumerate((0, 2, 4, 6, 7)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    kette(d, "t", T, [1.4 - 0.13 * i for i in range(8)], J, sg=-1, belly=None, fin="gl", fh=0.7, nf=4)
    for x in d.parts:                                            # Unterschenkel Bronze, Schwanzende nachtblau
        if x.name[:3] in ("lsh", "vsh") or x.name == "ta4":
            x.role = "gd"
        elif x.name in ("ta5", "ta6", "ta7"):
            x.role = "gdd"
    e, v = T[-1], norm(vsub(T[-1], T[-2]))
    blade(d, "te0", vadd(e, vmul(v, -0.2)), vadd(e, vmul(v, 1.9)), 0.95, (0, 1, 0), 0.24, "am", "Tail5")
    for i, (x, zz) in enumerate(((0.3, 5.4), (-1.1, 4.7))):
        blade(d, f"rz{i}", (x, 0, zz), (x - 0.7, 0, zz + 0.95), 0.85, (0, 1, 0), 0.18, "gl")
    return finish(d, first=("lcl", "vcl", "nz", "tz", "rz", "nb", "wc", "uq"),
                  never=("tr", "tk", "na", "ta", "hsk", "hsn", "hjw", "hey", "hpu", "u", "wm", "wf", "wu", "wt", "te", "hho", "ho", "lth", "ltk", "lsh", "lf", "vth", "vtk", "vsh", "vf"))
