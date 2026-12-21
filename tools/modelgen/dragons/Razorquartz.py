"""Razorquartz – Kristall-Insel, Epic, Grösse 5. Sprungbereiter Zweibeiner-Drache mit Kristallschwingen und Klingen an allen Enden.

Erkennungsmerkmal: Klingen. Jeder Flügelfinger endet in einer Quarzklinge, an den eng getragenen Armen sitzen kurze Quarzsicheln,
die Schwanzspitze ist eine grosse Schneide mit Citrinkante. Tiefe Brust, freier S-Hals, kräftige Hinterbeine.
Gelenke zusätzlich: Wing/WingTip, ArmUpper, ArmLower, Scythe (Klinge), Neck2, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.86, 0.91, 1.0),            # g   Silberquarz
    light=(0.62, 0.92, 1.0),       # gl  Glasblau (Klingen)
    dark=(0.46, 0.45, 0.88),       # gd  Lavendelblau
    darker=(0.18, 0.17, 0.44),     # gdd Indigo
    belly=(0.98, 0.98, 1.0),       # b   Weiss
    belly_dark=(0.60, 0.66, 0.96), # bd  Flieder-Stahl
    mouth=(0.92, 0.45, 0.62),
    eye=(1.0, 0.82, 0.22),         # am  Citrin
)


def prof(*st):
    """Körperdicke: Stützstellen (u, Breite, Höhe), dazwischen linear."""
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def build():
    d = Dino("Razorquartz", PAL, "Raptor", 0.64)
    P = smooth([(-5.3, 0, 2.0), (-4.0, 0, 1.55), (-2.6, 0, 1.9), (-1.3, 0, 2.45), (-0.3, 0, 2.75), (0.65, 0, 3.25), (1.2, 0, 4.1), (1.2, 0, 4.95), (1.75, 0, 5.55)], 14)
    S = serpent(d, P, prof((0, 0.24, 0.24), (0.18, 0.4, 0.4), (0.36, 0.75, 0.75), (0.45, 0.98, 1.0), (0.52, 0.86, 0.88), (0.65, 1.25, 1.3), (0.76, 0.78, 0.84),
                           (0.88, 0.54, 0.56), (1, 0.48, 0.5)), body=(0.38, 0.72), tails=3, necks=2, belly="bd", ring=None, fin="gl", fin_h=0.5, fin_every=2)
    for i, q in enumerate(S):                                           # Schienen aus Indigo-Quarz auf Schwanz und Hals
        if i in (2, 4, 11, 13):
            d.add(f"rg{i}", "box", (q["L"] * 0.3, q["w"] * 1.12, q["h"] * 1.02), q["at"](-q["L"] * 0.25, 0, 0.02), cols(q["x"], q["y"], q["z"]), "gd", q["j"])
    # Schwanzschneide mit Citrinkante
    e, j = P[0], S[0]["j"]
    A, B, C, D_ = vadd(e, (0.35, 0, -0.12)), vadd(e, (0.25, 0, 0.22)), vadd(e, (-0.75, 0, 0.75)), vadd(e, (-1.35, 0, 0.35))
    E_ = vadd(e, (-0.95, 0, 2.05))
    tri(d, "tk0", A, B, D_, 0.13, "gl", j), tri(d, "tk1", B, C, D_, 0.13, "gl", j), tri(d, "tk2", C, D_, E_, 0.13, "gl", j)
    d.beam("tk3", A, D_, 0.2, 0.1, "am", j, extend=0.05), d.beam("tk4", D_, E_, 0.2, 0.1, "am", j, extend=0.05)
    # Schwingen: scharf geschnittene Kristallhaut, jeder Finger endet in einer Klinge
    W = (0.05, 2.3, 6.0)
    tips = [(-1.9, 4.5, 7.7), (-3.1, 4.5, 6.2), (-3.2, 3.6, 4.6), (-2.3, 2.2, 3.6)]
    bat_wing(d, (0.55, 0.5, 3.6), (-0.15, 1.45, 4.6), W, tips, (-0.9, 0.36, 2.85), bone=0.2, sag=0.32, inner_sag=0.22, membrane="gl", membrane2="bd",
             bone_role="gd", finger_role="gdd", claw="am", th=0.06)
    for sd, s in SIDES:
        for i, t in enumerate(tips):
            v = norm(vsub(t, W))
            n = cross(vsub(tips[0], W), vsub(tips[2], W))
            a = vadd(t, vmul(v, -0.5))
            blade(d, f"wk{sd}{i}", mirror(a, s), mirror(vadd(t, vmul(v, (1.3, 1.0, 0.85, 0.7)[i])), s), 0.42, mirror(n, s), 0.12, "g", f"WingTip{sd}")
        blade(d, f"we{sd}", mirror((-0.05, 1.7, 4.95), s), mirror((0.75, 2.0, 5.5), s), 0.4, (0.3, -s, 0.4), 0.12, "gl", f"Wing{sd}")
    # Kopf: schmal, lange Klingenhörner nach hinten
    k = dhead(d, (1.9, 0, 5.38), pitch(-9), 1.08, parent=S[-1]["j"], jaw_open=14, skull=(0.9, 0.78, 0.58), snout=(1.15, 0.46, 0.28),
              bridge=0.62, taper=0.7, nose="bump", brow=22, eye=1.15, eye_z=0.58, upper=3, lower=1, tooth=0.12, fang=1.6, top="gd", cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.25, 0.5), (-1, s * 0.22, 0.62), 1.7, 0.2, 3, -13, (0, 1, 0), role="gdd", tip_role="gl", taper=0.45)
        k.blade(f"wa{sd}", (-0.05, s * 0.36, 0.22), (-0.95, s * 0.7, 0.2), 0.36, (0.2, 0, 1), 0.1, "gl")
    # kurze Klingenarme, eng an der Brust
    for sd, s in SIDES:
        H, E, F = (0.75, 0.58 * s, 3.1), (0.6, 0.92 * s, 2.35), (1.25, 0.9 * s, 2.15)
        ju, jl, j = d.joint(f"ArmUpper{sd}", "Body", H), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", E), d.joint(f"Scythe{sd}", f"ArmLower{sd}", F)
        d.beam(f"ou{sd}", H, E, 0.38, 0.42, "g", ju, up=(1, 0, 0), extend=0.15)
        d.beam(f"ol{sd}", E, F, 0.28, 0.3, "gd", jl, extend=0.15)
        d.box(f"ok{sd}", (0.3, 0.3, 0.3), F, "gdd", j, rot=pitch(30))
        p, q, r = (1.95, 0.88 * s, 2.3), (1.7, 0.88 * s, 2.0), (2.35, 0.82 * s, 1.45)
        tri(d, f"k0{sd}", F, p, q, 0.12, "gl", j), tri(d, f"k1{sd}", p, q, r, 0.12, "gl", j)
        d.beam(f"kr{sd}", F, p, 0.16, 0.11, "gd", j, extend=0.06), d.beam(f"ks{sd}", p, r, 0.16, 0.11, "gd", j, extend=0.04)
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.75, 0.45, 2.6), (-0.45, 0.68, 1.5), (-0.25, 0.74, 0.13), 0.84, dark="gd", nail="gdd", claw=0.3, foot=1.15, scale="bd")
    return finish(d, never=("k", "o", "l", "tk", "w", "sb"))
