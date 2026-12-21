"""Blazeglide – Feuer-Insel, Rare, Grösse 4. Flacher Gleitdrache, die Flügel bilden eine riesige Raute.

Erkennungsmerkmal: von oben und vorn eine Raute aus Flughaut mit glühendem Rautenmuster, steigt steil auf, schlanker Kopf vorn, zwei Feuerbänder
am Schwanz. Gelenke: Wing/WingTip, Tail1..2, BandL1..3 / BandR1..3 (Feuerbänder).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.76, 0.14),             # g   Goldgelb
    light=(1.0, 0.90, 0.48),       # gl  Flughaut hell
    dark=(0.88, 0.32, 0.10),       # gd  Rotorange (Rand, Rippen)
    darker=(0.46, 0.16, 0.10),     # gdd
    belly=(1.0, 0.96, 0.80),       # b
    belly_dark=(1.0, 0.56, 0.12),  # bd  Orange
    mouth=(0.95, 0.42, 0.40),
    eye=(1.0, 0.36, 0.08),         # am  Glut
)


def build():
    d = Dino("Blazeglide", PAL, "Pterosaur", 0.8)
    f = Frame((0, 0, 3.0), pitch(54))
    N = f.dir((0, 0, 1))
    d.joint("Body", "Root", f.p((-0.3, 0, 0)))
    for i, (x, l, w, h) in enumerate(((0.75, 1.1, 0.8, 0.66), (-0.2, 1.1, 0.9, 0.74), (-1.2, 1.1, 0.7, 0.58), (-2.05, 0.8, 0.5, 0.42))):
        d.box(f"bo{i}", (l, w, h), (x, 0, 0), "g", frame=f)
        d.box(f"bu{i}", (l * 0.8, w * 0.66, 0.1), (x, 0, -h / 2 - 0.02), "b", frame=f)
        blade(d, f"za{i}", f.p((x + 0.1, 0, h * 0.42)), f.p((x - 0.4, 0, h * 0.5 + 0.42)), 0.6, (0, 1, 0), 0.16, "gd")
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        q = lambda x, y, z=0.0: f.p((x, y * s, z))  # noqa: E731
        z = lambda y: 0.13 * y * y ** 0.3 - 0.0  # noqa: E731    leichte V-Stellung
        F, B = q(1.2, 0.25, 0.08), q(-2.35, 0.15, 0.05)
        E = q(-0.45, 3.3, 0.75)
        Mf, Mb, Mm = q(0.42, 1.75, 0.34), q(-1.45, 1.75, 0.34), q(-0.45, 1.75, 0.34)
        O = q(-0.4, 0.3, 0.06)
        d.joint(jw, "Body", O), d.joint(jt, jw, Mm)
        tri(d, f"ha{sd}", F, O, Mf, 0.09, "bd", jw), tri(d, f"hb{sd}", O, Mf, Mm, 0.09, "gl", jw)
        tri(d, f"hc{sd}", B, O, Mb, 0.09, "gl", jw), tri(d, f"hd{sd}", O, Mb, Mm, 0.09, "bd", jw)
        tri(d, f"he{sd}", Mf, Mm, E, 0.09, "bd", jt), tri(d, f"hf{sd}", Mb, Mm, E, 0.09, "gl", jt)
        # Knochen: Vorderkante kräftig, Rippen, dünner Saum hinten
        d.beam(f"ka{sd}", F, Mf, 0.3, 0.3, "gd", jw, up=N, extend=0.15)
        d.beam(f"kb{sd}", Mf, E, 0.24, 0.24, "gd", jt, up=N, extend=0.1)
        d.box(f"kk{sd}", (0.34, 0.34, 0.34), Mf, "gdd", jt, rot=f.r)
        d.spike(f"kl{sd}", 0.18, 0.5, Mf, f.dir((1, 0.35 * s, 0.2)), "w", jt)
        d.beam(f"ra{sd}", O, Mm, 0.16, 0.16, "gd", jw, up=N)
        d.beam(f"rb{sd}", Mm, E, 0.13, 0.15, "gd", jt, up=N)
        d.beam(f"sa{sd}", B, Mb, 0.14, 0.15, "gd", jw, up=N, extend=0.1)
        d.beam(f"sb{sd}", Mb, E, 0.12, 0.14, "gd", jt, up=N, extend=0.1)
        # Glutmuster: Rautenrahmen auf der Flughaut + Kern
        c = Mm
        R = [vlerp(c, p, t) for p, t in ((Mf, 0.62), (E, 0.55), (Mb, 0.62), (O, 0.6))]
        for i in range(4):
            j = jt if i in (0, 1) else jw
            d.beam(f"gm{sd}{i}", R[i], R[(i + 1) % 4], 0.15, 0.2, "am", j, up=N, extend=0.06)
        gem(d, f"gk{sd}", c, f.dir((1, 0, 0)), N, 0.56, 0.26, "am", jt)
        blade(d, f"fe{sd}", E, vadd(E, f.dir((-0.95, 0.5 * s, 0.12))), 0.4, N, 0.14, "am", jt)      # Glutspitze
        # angelegte Beinchen
        a, b, e = f.p((-1.2, 0.3 * s, -0.2)), f.p((-1.55, 0.5 * s, -0.55)), f.p((-1.2, 0.55 * s, -0.85))
        d.beam(f"bl{sd}", a, b, 0.3, 0.32, "g", extend=0.12), d.beam(f"bm{sd}", b, e, 0.22, 0.22, "gd", extend=0.12)
        for i in (-1, 1):
            d.spike(f"bk{sd}{i + 1}", 0.13, 0.34, vadd(e, (0, 0.07 * i, 0)), f.dir((1, 0.25 * i, -0.5)), "w")
    # Hals und schlanker Kopf
    n0, n1 = f.p((1.1, 0, 0.0)), vadd(f.p((1.5, 0, 0.0)), (0.75, 0, 0.25))
    d.joint("Neck", "Body", n0)
    d.beam("ne", n0, n1, 0.6, 0.58, "g", "Neck", extend=0.2)
    d.beam("nu", vadd(n0, (0.12, 0, -0.3)), vadd(n1, (0.08, 0, -0.3)), 0.42, 0.1, "b", "Neck")
    k = dhead(d, vadd(n1, (0.25, 0, -0.15)), pitch(6), 1.1, parent="Neck", jaw_open=16, skull=(0.9, 0.8, 0.6), snout=(0.95, 0.5, 0.32),
              bridge=0.7, taper=0.7, nose="flat", brow=16, eye=1.15, eye_z=0.58, round_eye=True, upper=4, lower=3, tooth=0.11, cheek=False,
              top="gd")
    for sd, s in SIDES:                                                    # flache, breite Hörner in Verlängerung der Raute
        k.horn(f"ho{sd}", (-0.15, s * 0.3, 0.5), (-1, s * 0.55, 0.25), 1.15, 0.2, 3, 8, (0, -1, 0), "gdd", "b")
        k.blade(f"oh{sd}", (-0.05, s * 0.4, 0.3), (-0.6, s * 0.85, 0.2), 0.34, (0.2, 0, 1), 0.1, "bd")
    # Schwanz und zwei Feuerbänder
    T = [f.p((-2.3, 0, 0)), vadd(f.p((-2.3, 0, 0)), (-0.65, 0, -0.4)), vadd(f.p((-2.3, 0, 0)), (-1.4, 0, -0.45))]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[1])
    tube(d, "ta", T, [(0.38, 0.34), (0.3, 0.26)], "g", ["Tail1", "Tail2"])
    for sd, s in SIDES:
        P = smooth([T[2], vadd(T[2], (-0.9, 0.45 * s, 0.1)), vadd(T[2], (-1.7, 0.9 * s, 0.75)), vadd(T[2], (-2.6, 0.95 * s, 0.75)),
                    vadd(T[2], (-3.3, 1.4 * s, 1.55))], 6)
        par = "Tail2"
        for i in range(6):
            if i % 2 == 0:
                d.joint(f"Band{sd}{i // 2 + 1}", par, P[i])
                par = f"Band{sd}{i // 2 + 1}"
            v = norm(vsub(P[i + 1], P[i]))
            nr = norm(cross(v, (0, 1, 0)))
            nr = nr if nr[2] > 0 else vmul(nr, -1)
            plate(d, f"ba{sd}{i}", vadd(P[i], vmul(v, -0.05)), vadd(P[i + 1], vmul(v, 0.05)), 0.4, 0.1, nr, "am" if i % 2 else "bd", par)
        v = norm(vsub(P[6], P[5]))
        blade(d, f"be{sd}", P[6], vadd(P[6], vmul(v, 0.9)), 0.62, norm(cross(v, (0, 1, 0))), 0.12, "am", par)
    return finish(d)
