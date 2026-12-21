"""Auroryx – Ei "Aurora", Secret, Grösse 10. Nachtschwarzer Drache mit Oryx-Hörnern, der sich zum Sprung in den Himmel aufbäumt.

Erkennungsmerkmal: gewaltige, nach hinten gebogene, geringelte Oryx-Hörner. Seine Flügel sind leuchtende Nordlicht-Bänder in Grün
und Magenta, zwischen denen dunkle Flughaut spannt; die Bänder wehen weit über den Rand hinaus.
Steht auf langen schlanken Hinterbeinen, die Vorderläufe sind wie bei einer springenden Antilope angezogen.
Gelenke zusätzlich: Wing/WingTip, FrontUpper/FrontLower/FrontFoot, Neck..Neck3, Tail1..5, BandL/R (Bänder am Schwanz).
"""
from dragons._bausteine import *

PAL = palette(
    (0.21, 0.24, 0.44),            # g   Polarnacht
    light=(0.98, 0.30, 0.86),      # gl  Nordlicht-Magenta
    dark=(0.13, 0.14, 0.30),       # gd  Nacht dunkel
    darker=(0.15, 0.12, 0.36),     # gdd Flughaut Nachtviolett
    belly=(0.66, 0.98, 0.86),      # b   Mint-Eis
    belly_dark=(0.62, 0.36, 1.0),  # bd  Nordlicht-Violett
    mouth=(0.92, 0.42, 0.72),
    teeth=(0.95, 0.98, 1.0),       # w   Horn-Weiss
    eye=(0.28, 1.0, 0.60),         # am  Nordlicht-Grün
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
            blade(d, f"{pre}z{i}", q, vadd(q, vadd(vmul(z, fh * (0.4 + w * 0.6)), vmul(x, -0.5 * sg))), 0.4 + 0.3 * w, (0, 1, 0), 0.17,
                  fin if isinstance(fin, str) else fin[i % len(fin)], J[i])


def band(d, name, P, W, n, role, tip, j, th=0.12):
    """Wehendes Lichtband entlang P (Breiten W), läuft spitz aus."""
    m = len(P) - 1
    for i in range(m):
        v = norm(vsub(P[i + 1], P[i]))
        nr = norm(vsub(n, vmul(v, dot(n, v))))
        if i < m - 1:
            plate(d, f"{name}{i}", P[i], vadd(P[i + 1], vmul(v, 0.05)), W[i], th + 0.012 * i, nr, role, j)
        else:
            blade(d, f"{name}{i}", vadd(P[i], vmul(v, -0.03)), P[i + 1], W[i], nr, th, tip, j)


def build():
    d = Dino("Auroryx", PAL, "Sauropod", 0.43)
    d.joint("Body", "Root", (-0.4, 0, 5.0))
    torso(d, [(-1.7, 0, 4.1), (-0.7, 0, 4.9), (0.75, 0, 6.6), (1.4, 0, 7.8)], [(1.5, 1.55), (1.2, 1.2), (1.9, 1.95), (1.15, 1.2)], n=5, belly="b", keel=0.18)
    N = smooth([(1.25, 0, 7.6), (2.1, 0, 8.5), (2.5, 0, 9.7), (3.3, 0, 10.6)], 4)
    J = ["Neck", "Neck2", "Neck2", "Neck3"]
    for nm, par, t in (("Neck", "Body", 0), ("Neck2", "Neck", 1), ("Neck3", "Neck2", 3)):
        d.joint(nm, par, N[t])
    kette(d, "n", N, (1.2, 1.06, 0.94, 0.86), J, fin=("am", "gl"), fh=0.9)
    k = dhead(d, (3.4, 0, 10.3), pitch(-14), 1.6, parent="Neck3", jaw_open=15, skull=(0.95, 0.8, 0.6), snout=(1.25, 0.48, 0.32), bridge=0.75,
              taper=0.7, nose="flat", brow=18, eye=1.25, upper=3, lower=1, fang=1.2, cheek=False, main="g", top="gd", lip="b", under="b")
    for sd, s in SIDES:                                          # Oryx-Hörner: sehr lang, sanfter Bogen nach hinten, Leuchtringe
        P = [k.p(p) for p in bez((-0.05, s * 0.24, 0.55), (-0.5, s * 0.42, 1.7), (-1.6, s * 0.75, 2.75), (-3.4, s * 1.0, 2.9), 7)]
        for i in range(6):
            w = 0.42 - 0.042 * i
            d.beam(f"ho{sd}{i}", P[i], P[i + 1], w, w, "w", "Head", extend=0.12)
            if 0 < i < 5:
                v = norm(vsub(P[i + 1], P[i - 1]))
                d.beam(f"hr{sd}{i}", vadd(P[i], vmul(v, -0.09)), vadd(P[i], vmul(v, 0.09)), w + 0.13, w + 0.13, "am" if i % 2 else "gl", "Head")
        blade(d, f"ht{sd}", vadd(P[6], vmul(norm(vsub(P[5], P[6])), 0.12)), P[7], 0.2, (0, 1, 0), 0.18, "w", "Head")
        k.blade(f"oh{sd}", (-0.2, s * 0.36, 0.3), (-0.95, s * 1.0, 0.12), 0.4, (0.3, 0, 1), 0.12, "bd")
    # Nordlicht-Schwingen
    S, E, W, Ro = (0.7, 0.75, 7.0), (-0.3, 2.2, 8.0), (0.2, 3.7, 9.2), (-0.9, 0.55, 5.4)
    ends = [(-0.9, 6.0, 13.4), (-2.3, 8.0, 12.2), (-3.3, 9.0, 10.1), (-3.6, 8.6, 7.8), (-3.4, 6.9, 6.0), (-2.9, 4.6, 5.2)]
    nn = norm(cross(vsub(ends[1], W), vsub(ends[4], W)))
    nn = nn if nn[0] > 0 else vmul(nn, -1)
    for sd, s in SIDES:
        A = lambda q: mirror(q, s)  # noqa: E731, B023
        jw, jt = d.joint(f"Wing{sd}", "Body", A(S)), d.joint(f"WingTip{sd}", f"Wing{sd}", A(W))
        d.beam(f"wa{sd}", A(S), A(E), 0.52, 0.52, "g", jw, extend=0.28)
        d.beam(f"wf{sd}", A(E), A(W), 0.42, 0.42, "g", jw, extend=0.24)
        d.box(f"wk{sd}", (0.62,) * 3, A(W), "gd", jt, rot=rot(roll(30 * s), pitch(30)))
        d.spike(f"wc{sd}", 0.3, 0.95, A(vadd(W, (0.1, 0, 0.2))), A((0.8, 0.1, 0.8)), "b", jt)
        for i, t in enumerate(ends):                             # Bänder: vom Handgelenk nach aussen, Ende weht nach hinten
            v = vsub(t, W)
            u = vmul(norm(cross(nn, v)), 0.74)
            a, b, o = vadd(t, u), vsub(t, u), vmul(nn, 0.03)
            m = vadd(t, vadd(vmul(norm(v), 2.4 + 0.8 * (i % 2)), (-0.9, 0, -0.4)))
            tri(d, f"wb{sd}{i}", A(vadd(W, o)), A(vadd(a, o)), A(vadd(b, o)), 0.13, "am" if i % 2 == 0 else "gl", jt)
            tri(d, f"wt{sd}{i}", A(a), A(b), A(m), 0.13, "gl" if i % 2 == 0 else "bd", jt)
            if i:
                tri(d, f"wm{sd}{i}", A(W), A(vlerp(W, ends[i - 1], 0.93)), A(vlerp(W, t, 0.93)), 0.07, "gdd", jt)   # dunkle Haut dazwischen
        L = vlerp(W, ends[-1], 0.93)
        tri(d, f"wx{sd}", A(W), A(L), A(E), 0.07, "gdd", jw)
        tri(d, f"wy{sd}", A(E), A(L), A(Ro), 0.07, "gdd", jw)
        tri(d, f"wz{sd}", A(E), A(Ro), A(S), 0.07, "gdd", jw)
        # lange schlanke Hinterbeine, angezogene Vorderläufe
        drake_leg(d, sd, s, (-1.4, 0.85, 4.1), (-0.9, 1.1, 2.6), (-1.5, 1.15, 0.2), 1.12, dark="gd", nail="am", claw=0.27, bend=1.2, scale="bd")
        f = 0 if s > 0 else 0.35
        H, K, F, T = A((1.0, 0.9, 6.1)), A((1.75, 1.15, 5.0 + f)), A((2.95, 1.1, 5.5 + f)), A((3.35, 1.1, 4.75 + f))
        ja, jb, jc = d.joint(f"FrontUpper{sd}", "Body", H), d.joint(f"FrontLower{sd}", f"FrontUpper{sd}", K), d.joint(f"FrontFoot{sd}", f"FrontLower{sd}", F)
        d.beam(f"va{sd}", vadd(H, (-0.1, 0, 0.2)), K, 0.72, 0.95, "g", ja, up=(1, 0, 0), extend=0.2)
        d.beam(f"vb{sd}", K, F, 0.5, 0.54, "g", jb, extend=0.2)
        d.beam(f"vc{sd}", F, T, 0.44, 0.44, "gd", jc, extend=0.14)
        for i in range(3):
            y = (i - 1) * 0.18
            d.spike(f"vk{sd}{i}", 0.22, 0.6, vadd(T, (0, y, 0)), (0.5, y, -1), "am", jc)
        G = [A(p) for p in ((-1.7, 0.8, 4.35), (-0.7, 0.66, 5.2), (0.1, 0.92, 6.0))]                                  # Lichtlinie auf der Flanke
        d.beam(f"gl{sd}0", G[0], G[1], 0.2, 0.2, "am", extend=0.05), d.beam(f"gl{sd}1", G[1], G[2], 0.2, 0.2, "gl", extend=0.05)
    # Schwanz mit wehenden Bändern
    T = smooth([(-1.9, 0, 4.0), (-3.4, 0, 2.9), (-5.2, 0, 2.3), (-6.9, 0, 2.9), (-7.9, 0, 4.4)], 7)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail4", "Tail5"]
    for i, t in enumerate((0, 2, 4, 5, 6)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    kette(d, "t", T, [1.2 - 0.12 * i for i in range(7)], J, sg=-1, belly=None, fin=("am", "gl"), fh=0.8, nf=6)
    e = T[-1]
    for sd, s in SIDES:
        jb = d.joint(f"Band{sd}", "Tail5", e)
        P = smooth([e, vadd(e, (-0.4, 0.35 * s, 1.5)), vadd(e, (-1.9, 0.9 * s, 2.6)), vadd(e, (-4.4, 1.2 * s, 2.3))], 4)
        band(d, f"tb{sd}", P, (0.55, 0.62, 0.68, 0.7), (0.2, s, 0.2), "am" if s > 0 else "gl", "bd", jb)
    return finish(d, neon=("am", "gl", "bd", "b"), first=("lcl", "vk", "hr", "nz", "tz", "nb", "gl", "wc", "oh"),
                  never=("tr", "tk", "na", "ta", "hsk", "hsn", "hjw", "hey", "hpu", "wb", "wt", "wm", "wa", "wf", "ho", "ht", "tb", "wx", "wy", "wz", "lth", "ltk", "lsh", "lf", "va", "vb", "vc"))
