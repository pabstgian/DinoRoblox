"""Infernarch – Feuer-Insel, Secret, Grösse 10. Drachenkaiser: stolz aufgerichteter Vierbeiner mit riesigen Flammenschwingen.

Erkennungsmerkmal: über der Krone tragen zwei Leierhörner eine kleine Sonne; langer S-Hals mit Flammenmähne, goldener
Brustpanzer, Schwingen mit goldenen Knochen, deren Rand in Flammenzungen ausläuft; langer Schwanz mit Flammenschweif.
Gelenke zusätzlich: Sun (am Kopf), Neck..Neck3, Wing/WingTip, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.70, 0.12, 0.13),            # g   Kaiserrot
    light=(1.0, 0.46, 0.10),       # gl  Flammenorange
    dark=(0.46, 0.07, 0.13),       # gd  dunkles Rot
    darker=(0.18, 0.10, 0.14),     # gdd Obsidian
    belly=(1.0, 0.78, 0.26),       # b   Gold
    belly_dark=(0.86, 0.52, 0.12), # bd  dunkles Gold
    mouth=(1.0, 0.40, 0.22),
    eye=(1.0, 0.90, 0.38),         # am  Sonnengelb
)


def kette(d, n, P, S, J, parent="Body", role="g", belly=None, fin=None, fin_h=0.5, fin_w=0.6, fin_th=0.14, fin_every=1):
    """Hals oder Schwanz entlang P (vom Rumpf weg): S = (Breite, Höhe) je Stück, J = Gelenk je Stück (wird angelegt).
    belly = Rolle der Platten an der Unter-/Vorderseite, fin = Rolle(n) der Rückenzacken."""
    last = parent
    for i in range(len(P) - 1):
        a, b, (w, h), j = P[i], P[i + 1], S[i], J[i]
        if j != last:
            d.joint(j, last, a)
            last = j
        u = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), vmul(u, -1) if n == "ta" else u))       # Bauchseite
        d.beam(f"{n}{i}", a, b, w, h, role if isinstance(role, str) else role[i], j, up=vmul(f, -1), extend=0.24 * min(w, h))
        if belly:
            o = vmul(f, h / 2)
            d.beam(f"{n}u{i}", vadd(vlerp(a, b, 0.04), o), vadd(vlerp(a, b, 0.96), o), w * 0.66, h * 0.16 + 0.03,
                   belly if isinstance(belly, str) else belly[i % len(belly)], j, up=f)
        if fin and i % fin_every == 0:
            back = u if n == "ta" else vmul(u, -1)
            p = vadd(vlerp(a, b, 0.5), vmul(f, -0.42 * h))
            blade(d, f"{n}f{i}", p, vadd(p, vadd(vmul(f, -fin_h * (0.4 + 0.6 * h)), vmul(back, 0.42 * fin_h))), fin_w * (0.3 + 0.7 * h),
                  (0, 1, 0), fin_th, fin if isinstance(fin, str) else fin[(i // fin_every) % len(fin)], j)


def build():
    d = Dino("Infernarch", PAL, "Sauropod", 0.5)
    d.joint("Body", "Root", (-0.4, 0, 3.4))
    # stolz ansteigender Rumpf mit goldenem Brustpanzer
    torso(d, [(-2.0, 0, 2.9), (-0.9, 0, 3.15), (0.45, 0, 3.95), (1.15, 0, 4.85)], [(1.5, 1.45), (1.25, 1.2), (2.05, 2.1), (1.15, 1.2)],
          n=4, belly="b", belly2="bd", keel=0.24)
    for sd, s in SIDES:                                            # goldene Schulterschalen
        d.box(f"sp{sd}", (1.15, 0.26, 1.0), (0.45, 1.0 * s, 4.35), "b", rot=mmul(roll(-24 * s), pitch(30)))
        gem(d, f"sq{sd}", (0.47, 1.14 * s, 4.42), (0.5, 0, 1), (0, s, 0.4), 0.55, 0.14, "am")
    gem(d, "hz", (1.33, 0, 3.55), (0.4, 0, 1), (1, 0, -0.4), 0.85, 0.24, "bd")
    gem(d, "hy", (1.4, 0, 3.53), (0.4, 0, 1), (1, 0, -0.4), 0.55, 0.24, "am")
    # langer S-Hals mit Flammenmähne
    N = smooth([(1.0, 0, 4.65), (1.75, 0, 5.4), (1.9, 0, 6.5), (2.05, 0, 7.6), (2.85, 0, 8.4)], 5)
    kette(d, "ne", N, [(1.12, 1.16), (0.98, 1.02), (0.88, 0.92), (0.82, 0.85), (0.8, 0.82)], ["Neck", "Neck", "Neck2", "Neck2", "Neck3"],
          belly="b", fin=("gl", "am"), fin_h=1.4, fin_w=1.15, fin_th=0.2)
    k = dhead(d, (3.05, 0, 8.18), pitch(-6), 1.75, parent="Neck3", jaw_open=15, skull=(0.95, 0.84, 0.64), snout=(1.1, 0.54, 0.34),
              bridge=0.72, taper=0.76, nose="bump", brow=22, eye=1.05, upper=2, lower=2, tooth=0.14, fang=1.5, top="gd", lip="bd", cheek=False)
    k.box("cr", (0.26, 0.94, 0.22), (0.2, 0, 0.7), "b")            # Stirnreif
    for sd, s in SIDES:                                            # Leierhörner
        H = smooth([k.p(q) for q in ((-0.12, 0.28 * s, 0.55), (-0.4, 0.78 * s, 0.95), (-0.55, 0.98 * s, 1.65), (-0.5, 0.62 * s, 2.45))], 4)
        tube(d, f"ho{sd}", H, [(0.38, 0.38), (0.33, 0.33), (0.27, 0.27), (0.2, 0.2)], "b", "Head")
        k.blade(f"wa{sd}", (-0.15, 0.4 * s, 0.3), (-1.1, 0.85 * s, 0.25), 0.42, (0.3, 0, 1), 0.12, "gl")
    C = k.p((-0.5, 0, 1.55))                                      # kleine Sonne zwischen den Hörnern
    d.joint("Sun", "Head", C)
    ball(d, "so", C, 0.66, "am", "Sun", simple=True)
    for i in range(7):
        a = math.radians(360 * i / 7 + 90)
        o = (0, math.cos(a), math.sin(a))
        blade(d, f"sr{i}", vadd(C, vmul(o, 0.45)), vadd(C, vmul(o, 1.28)), 0.5, (1, 0, 0), 0.16, "gl", "Sun")
    k.blade("kf", (-0.2, 0, 0.6), (-0.5, 0, 1.4), 0.5, (0, 1, 0), 0.2, "gl")
    # Flammenschwingen
    S, E, W, R = (0.35, 0.75, 4.75), (-0.5, 2.6, 6.7), (0.35, 4.8, 8.3), (-1.6, 0.55, 3.6)
    F = [(-0.8, 8.0, 11.0), (-2.7, 8.5, 8.7), (-3.8, 7.4, 6.3), (-3.8, 5.2, 4.6)]
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        S_, E_, W_, R_ = (mirror(p, s) for p in (S, E, W, R))
        F_ = [mirror(p, s) for p in F]
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wu{sd}", S_, E_, 0.5, 0.5, "b", jw, extend=0.3)
        d.beam(f"wv{sd}", E_, W_, 0.4, 0.4, "b", jw, extend=0.3)
        gem(d, f"wk{sd}", W_, (0, 0, 1), (1, 0, 0), 0.95, 0.6, "am", jt)
        for i, t in enumerate(F_):
            d.beam(f"wf{sd}{i}", W_, vadd(W_, vmul(vsub(t, W_), 0.97)), 0.24, 0.24, "b", jt)
        Z = [(W_, F_[0], F_[1], jt, "g"), (W_, F_[1], F_[2], jt, "g"), (W_, F_[2], F_[3], jt, "g"), (E_, F_[3], R_, jw, "gd")]
        tri(d, f"wq{sd}", W_, F_[3], E_, 0.1, "gd", jw)
        tri(d, f"wr{sd}", E_, R_, S_, 0.1, "gd", jw)
        for i, (Q, a, b, j, r) in enumerate(Z):
            tri(d, f"wm{sd}{i}", Q, a, b, 0.1, r, j)
            nr, e = cross(vsub(a, Q), vsub(b, Q)), norm(vsub(a, b))
            o = norm(vsub(vlerp(a, b, 0.5), Q))
            for q, (t0, t1, L) in enumerate(((-0.04, 0.52, 2.0), (0.46, 1.04, 1.5))):      # Flammenzungen am Rand, zur Spitze hochgezogen
                p0, p1 = vadd(vlerp(a, b, t0), vmul(o, -0.7)), vadd(vlerp(a, b, t1), vmul(o, -0.7))
                tri(d, f"wz{sd}{i}{q}", p0, p1, vadd(vlerp(p0, p1, 0.4), vadd(vmul(o, L + 0.7), vmul(e, 0.7))), 0.2, "gl", j)
            p0, p1 = vlerp(vlerp(a, b, 0.12), Q, 0.14), vlerp(vlerp(a, b, 0.88), Q, 0.14)
            tri(d, f"wy{sd}{i}", p0, p1, vadd(vlerp(p0, p1, 0.35), vadd(vmul(o, 1.75), vmul(e, 0.5))), 0.28, "am", j)
    # Beine mit goldenen Schienen
    drake_legs4(d, -1.75, 0.55, 0.8, 2.95, w=1.2, wf=1.05, dark="gdd", nail="b", claw=0.34, toes=2)
    for sd, s in SIDES:
        d.box(f"gs{sd}", (0.72, 0.82, 0.34), (0.3, 0.9 * s, 0.95), "b", f"FrontLower{sd}", rot=pitch(-10))
    # Schwanz mit Flammenschweif
    T = smooth([(-1.9, 0, 2.9), (-3.4, 0, 2.2), (-5.2, 0, 1.5), (-6.9, 0, 1.7), (-8.0, 0, 3.0)], 6)
    kette(d, "ta", T, [(1.12, 1.1), (0.95, 0.94), (0.78, 0.78), (0.62, 0.62), (0.47, 0.47), (0.33, 0.33)],
          ["Tail1", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5"], fin=("gl", "am"), fin_h=1.05, fin_w=1.0, fin_th=0.18, fin_every=2)
    for i, (v, L, r) in enumerate((((-0.1, 0, 1), 2.6, "gl"), ((-0.7, 0, 0.8), 3.0, "am"), ((-1, 0, 0.1), 2.2, "gl"))):
        blade(d, f"tf{i}", vadd(T[6], (0.1, 0, -0.2)), vadd(T[6], vmul(norm(v), L)), 0.75, (0, 1, 0), 0.2 + 0.03 * i, r, "Tail5")
    return finish(d, first=("lto", "lcl", "vto", "vcl", "neu", "tb", "hlt", "hut", "hwb", "gs", "wy", "sr"), never=("ho", "hkf", "hsk", "tf", "nef", "taf"))
