"""Rimemoth – Hybrid Rimelord + Yetidrake (Eis), Mythic, Grösse 9. Mammut-Drache im schweren Schritt, Hals hoch erhoben.

Erkennungsmerkmal: langer kupferroter Zottelmantel bis zu den Knien, zwischen den Zotteln hängen Eiszapfen. Goldene Königskrone
zwischen zwei Eishörnern und Stosszähne (Rimelord), Fellmähne (Yetidrake), grosse Flügel mit Eiszapfen am Rand.
Gelenke: Neck..Neck3, Crown, Wing/WingTip, Leg*/Front*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.86, 0.36, 0.17),            # g   Kupferrot
    light=(1.0, 0.54, 0.27),       # gl  helles Kupfer
    dark=(0.60, 0.20, 0.11),       # gd  dunkles Kupfer
    darker=(0.16, 0.40, 0.66),     # gdd Gletscherblau
    belly=(0.62, 0.88, 1.0),       # b   Eisblau
    belly_dark=(1.0, 0.78, 0.24),  # bd  Königsgold
    mouth=(0.95, 0.44, 0.48),
    teeth=(0.93, 0.98, 1.0),       # w   Eisweiss
    eye=(0.42, 0.95, 1.0),         # am  Frostlicht
)


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.075 * e, s * (y + 0.065 - 0.045 * e), z), "k")


def build():
    d = Dino("Rimemoth", PAL, "Sauropod", 0.56)
    d.joint("Body", "Root", (-0.3, 0, 4.0))
    torso(d, [(-2.7, 0, 3.6), (-1.0, 0, 4.0), (0.9, 0, 4.6), (2.0, 0, 5.2)], [(1.9, 2.0), (2.0, 2.1), (2.3, 2.9), (1.6, 1.7)], n=4, belly=None)
    # Hals mit Fellkragen
    N = smooth([(1.7, 0, 5.2), (2.7, 0, 6.3), (2.75, 0, 7.8), (3.4, 0, 9.0)], 4)
    J = ["Neck", "Neck2", "Neck2", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1]), d.joint("Neck3", "Neck2", N[3])
    tube(d, "ne", N, [(1.5, 1.6), (1.25, 1.3), (1.08, 1.12), (1.0, 1.02)], "g", J, up=(-1, 0, 0))
    for r, (t, R0, L, m, W) in enumerate(((0.35, 0.72, 2.0, 6, 1.8), (1.35, 0.62, 1.7, 5, 1.6), (2.45, 0.52, 1.35, 5, 1.25))):
        i = int(t)
        c = vlerp(N[i], N[i + 1], t - i)
        ax = norm(vsub(N[i + 1], N[i]))
        mane(d, f"m{'abc'[r]}", c, ax, norm(vsub((-1, 0, 0), vmul(ax, -ax[0]))), R0, L, m, W, (("gd", "g"), ("gl",), ("g",))[r], J[i], back=1.8, th=0.2)
    # Kopf
    k = dhead(d, (3.5, 0, 8.7), pitch(-8), 1.9, parent="Neck3", jaw_open=15, skull=(1.0, 1.0, 0.72), snout=(1.05, 0.68, 0.42), bridge=0.62, taper=0.8, nose="bump",
              brow=16, eye=1.15, upper=0, lower=0, fang=0, cheek=False, top="gd", lip="gd", under="gl", jaw=(0.95, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop", "tk3"))
    eyes(d, k, 1.0, 1.2, 0.4)
    for sd, s in SIDES:                                          # Stosszähne: weiter Mammutbogen
        A = k.p((0.5, s * 0.36, 0.0))
        P = smooth([A, vadd(A, (0.55, 0.75 * s, -0.95)), vadd(A, (1.9, 1.15 * s, -1.25)), vadd(A, (3.0, 0.95 * s, -0.25))], 3)
        for i in range(3):
            q = 0.5 - 0.07 * i
            d.beam(f"st{sd}{i}", P[i], P[i + 1], q, q, "w", "Head", extend=q * 0.45)
        blade(d, f"sp{sd}", vlerp(P[3], P[2], 0.1), vadd(P[3], (0.3, -0.35 * s, 1.0)), 0.34, (0, 1, 0), 0.3, "w", "Head")
        k.horn(f"ho{sd}", (-0.2, s * 0.42, 0.6), (-0.7, s * 0.75, 0.55), 1.75, 0.34, 2, -26 * s, (1, 0, 0), "b", "w")
    d.joint("Crown", "Head", k.p((0.02, 0, 0.74)))
    d.add("cr0", "box", (1.25, 1.3, 0.34), k.p((0.02, 0, 0.8)), k.f.r, "bd", "Crown")
    for i, (x, y, L) in enumerate(((0.26, 0, 1.25), (0.2, 0.3, 0.95), (0.2, -0.3, 0.95), (-0.28, 0.24, 0.95), (-0.28, -0.24, 0.95))):
        a = k.p((x, y, 0.86))
        blade(d, f"cz{i}", a, vadd(a, k.dir((x * 0.25, y * 0.45, L))), 0.56, (1, 0, 0), 0.22, "bd", "Crown")
    gem(d, "ce", k.p((0.37, 0, 0.8)), k.dir((0, 0, 1)), k.dir((1, 0, 0)), 0.42, 0.16, "am", "Crown")
    # Flügel: eisblaue Haut, an den Fingerspitzen und am Rand hängen Eiszapfen
    Sh, E, W, Ro = (0.75, 1.0, 5.75), (-0.45, 2.7, 7.5), (0.1, 4.3, 9.3), (-1.3, 0.95, 5.0)
    T = [(-0.7, 8.3, 10.9), (-2.5, 8.1, 7.9), (-3.1, 5.8, 5.9)]
    sag = 0.14
    bat_wing(d, Sh, E, W, T, Ro, bone=0.32, th=0.1, sag=sag, membrane="b", bone_role="g", finger_role="gdd", claw="bd", inner_sag=0.12)
    d.remove(lambda p: p.name[:3] == "wcl")
    mids = [vlerp(vlerp(T[0], T[1], 0.5), W, sag), vlerp(vlerp(T[1], T[2], 0.5), W, sag)]
    for sd, s in SIDES:
        for i, (p, L) in enumerate(((T[0], 1.6), (mids[0], 1.3), (T[1], 1.7), (mids[1], 1.3), (T[2], 1.6))):
            a = mirror(vadd(p, (0.05, 0, 0.2)), s)
            blade(d, f"wz{sd}{i}", a, vadd(a, (-0.12, 0.1 * s, -L)), 0.52, mirror(norm((0.7, 0.7, 0)), s), 0.26, "w", f"WingTip{sd}" if i < 4 else f"Wing{sd}")
    # Zottelmantel: zwei geordnete Reihen grosser Fellzotteln, dazwischen Eiszapfen
    for sd, s in SIDES:
        for i in range(6):
            x = -3.05 + 0.98 * i
            z = 3.35 + 0.17 * i
            blade(d, f"zu{sd}{i}", (x, 1.12 * s, z), (x - 0.22, 1.5 * s, 1.25 + 0.1 * (i % 2)), 1.32, (0, 1, 0.2 * s), 0.2, "gd", "Body")
            if i in (1, 3):
                blade(d, f"zi{sd}{i}", (x + 0.48, 1.36 * s, z - 0.75), (x + 0.4, 1.52 * s, 1.5), 0.42, (0, 1, 0.2 * s), 0.18, "w", "Body")
        for i in range(6):
            x = -2.7 + 0.86 * i
            z = 4.45 + (0.18, 0.2, 0.32, 0.6, 0.85, 0.95)[i]
            blade(d, f"zo{sd}{i}", (x, (1.08 + 0.03 * (i % 2)) * s, z), (x - 0.3, 1.52 * s, z - 2.1), 1.2, (0, 1, 0.22 * s), 0.24, "gl" if i % 2 == 0 else "g", "Body")
    for i, y in enumerate((-0.62, 0, 0.62)):                      # Brustzotteln
        blade(d, f"zb{i}", (2.1 - 0.15 * abs(y), y, 4.6), (2.2, y * 1.1, 2.3 if y == 0 else 2.6), 1.0, (1, 0, 0.1), 0.24, "gl" if y == 0 else "g", "Body")
    # Beine: unten unter dem Mantel sichtbar, mitten im Schritt
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    for sd, s, nm, pre, x, f in (("L", 1, FL, "v", 1.2, 0.85), ("R", -1, FL, "v", 1.2, -0.25), ("L", 1, HL, "l", -2.3, -0.75), ("R", -1, HL, "l", -2.3, 0.55)):
        H, K, F = (x, 0.8 * s, 3.4), (x + 0.45 * f + (0.15 if pre == "l" else -0.1), 0.95 * s, 1.85), (x + f, 0.98 * s, 0.25)
        ju, jl, jf = (f"{n}{sd}" for n in nm)
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.beam(f"{pre}t{sd}", H, K, 1.05, 1.2, "gd", ju, up=(1, 0, 0), extend=0.2)
        d.beam(f"{pre}s{sd}", K, F, 0.86, 0.95, "gd", jl, up=(1, 0, 0), extend=0.15)
        d.box(f"{pre}f{sd}", (1.35, 1.12, 0.5), vadd(F, (0.18, 0, 0)), "gdd", jf)
        for i in (-1, 1):
            d.spike(f"{pre}c{sd}{i + 1}", 0.34, 0.6, vadd(F, (0.82, 0.3 * i, -0.06)), (1, 0.12 * i, -0.2), "w", jf)
    # Zottelschwanz mit Eiskristall
    T = smooth([(-3.4, 0, 3.7), (-4.7, 0, 2.7), (-6.1, 0, 2.5), (-7.3, 0, 3.6)], 4)
    J = ["Tail1", "Tail1", "Tail2", "Tail3"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[3])
    for i, w in enumerate((1.25, 1.0, 0.8, 0.62)):
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g", J[i], extend=0.25 * w)
    v = norm(vsub(T[4], T[3]))
    mane(d, "tq", vlerp(T[3], T[4], 0.45), vmul(v, -1), (0, 0, 1), 0.3, 1.5, 4, 1.05, ("gl", "g"), "Tail3", back=1.7, th=0.16)
    crystal(d, "tk", vadd(T[4], vmul(v, -0.15)), v, 2.3, 0.62, "am", "Tail3", tip_role="w", cut=0.5)
    return finish(d, first=("ma", "hoh", "hut", "wz", "zi"), never=("zu", "zo", "ne", "ta", "wm", "wf", "wu", "st", "sp", "cr", "cz", "vt", "vs", "vf", "lt", "ls", "lf", "h", "tr"))
