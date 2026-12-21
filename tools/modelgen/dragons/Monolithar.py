"""Monolithar – Tempel-Insel, Legendary, Grösse 8. Schwerer Steindrache mit Runenschwingen und mächtigen Vorderpranken.

Erkennungsmerkmal: hohe Brust, abfallender Rücken, starke Vorderbeine mit leuchtendem Runenkern im Handgelenk, weite flache
Schwingen aus Steinfingern mit durchgehender Haut, auf der türkise Runenbahnen leuchten. Sandstein, Moos, Terrakotta.
Gelenke: FrontUpper/FrontLower/FrontFoot (Runenkern gehört zu FrontLower), LegUpper.., Wing/WingTip, Neck, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.84, 0.68, 0.45),            # g   Sandstein
    light=(0.97, 0.86, 0.63),      # gl  Sandstein hell
    dark=(0.63, 0.47, 0.31),       # gd  Sandstein dunkel
    darker=(0.36, 0.27, 0.22),     # gdd Erdbraun
    belly=(0.48, 0.70, 0.30),      # b   Moos
    belly_dark=(0.80, 0.42, 0.26), # bd  Terrakotta
    mouth=(0.82, 0.36, 0.32),
    eye=(0.20, 1.0, 0.88),         # am  türkise Runen
)


def rune(d, name, f, kind, sc, j="Body"):
    """Leuchtende Rune auf der Fläche des Rahmens f (lokal Y = rechts/links, Z = oben, X = nach aussen)."""
    L = {"A": ((0, 0, 1.0, 0), (0.22, 0.22, 0.62, 45), (-0.22, 0.22, 0.62, -45)),
         "O": ((0.25, 0.25, 0.72, 45), (-0.25, 0.25, 0.72, -45), (0.25, -0.25, 0.72, -45), (-0.25, -0.25, 0.72, 45),
               (0, 0, 0.3, 0))}[kind]
    for i, (y, z, ln, a) in enumerate(L):
        d.box(f"{name}{i}", (0.12, 0.15 * sc, ln * sc), (0, y * sc, z * sc), "am", j, frame=f, rot=roll(a))


def monolith(d, name, base, R0, h, w, j, role="gl"):
    """Stehender Stein mit schräg abgeschlagener Spitze."""
    f = Frame(base, R0)
    d.box(name + "s", (0.62 * w, w, h), (0, 0, h / 2), role, j, frame=f)
    d.box(name + "t", (0.62 * w, w, 0.55 * w), (0, 0, h + 0.26 * w), role, j, frame=f, shape="wedge")
    return f


def hind_leg(d, sd, s, H, F, w, kx=0.55, kz=0.47, main="g", dark="gd", nail="w", claw=0.3, toes=3, pre="l"):
    """Hinterbein: schräger Schenkel nach vorne unten, schmaler Unterschenkel nach hinten, Fersengelenk, Krallen."""
    H, F = mirror(H, s), mirror(F, s)
    K = (H[0] + kx * w, F[1], F[2] + (H[2] - F[2]) * kz)
    A = vadd(F, (-0.55 * w, 0, 0.62 * w))
    ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}th{sd}", vadd(H, (-0.12 * w, 0, 0.42 * w)), vlerp(H, K, 0.72), w, w * 1.25, main, ju, up=fw)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.3), K, w * 0.84, w * 0.92, main, ju, up=fw, extend=w * 0.4)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.62, w * 0.6, main, jl, up=fw, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, vadd(F, (0.05 * w, 0, 0.02 * w)), w * 0.56, w * 0.48, dark, jf, up=fw, extend=w * 0.14)
    d.box(f"{pre}fo{sd}", (w * 1.0, w * 0.86, w * 0.3), vadd(F, (w * 0.26, 0, 0)), dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * claw, w * claw * 1.9, vadd(F, (w * 0.72, 0.3 * q * w, -0.02 * w)), (1, 0.3 * q, -0.2), nail, jf)


def build():
    d = Dino("Monolithar", PAL, "Sprawler", 0.86)
    d.joint("Body", "Root", (-0.4, 0, 2.9))
    torso(d, [(-2.2, 0, 2.15), (-1.0, 0, 2.55), (0.5, 0, 3.4), (1.35, 0, 4.1)], [(1.55, 1.45), (1.3, 1.2), (2.2, 2.05), (1.35, 1.4)],
          n=5, role="g", belly="gl", keel=0.2)
    fc = Frame((1.62, 0, 2.95), pitch(-34))                    # grosse Rune auf der Brust
    d.box("bp", (0.3, 1.25, 1.35), (-0.1, 0, 0), "gl", frame=fc)
    rune(d, "rc", Frame(fc.p((0.1, 0, 0.0)), fc.r), "O", 0.85)
    for i, (p, sz, a) in enumerate((((0.35, 0.3, 4.5), (0.95, 0.8, 0.2), 36), ((-1.75, -0.35, 3.0), (0.8, 0.6, 0.2), 14))):      # Moos
        d.box(f"mo{i}", sz, p, "b", rot=rot(pitch(a), yaw(12 - 24 * i)))
    for i, (x, z, h, w, a) in enumerate(((0.0, 4.05, 0.62, 0.6, 44), (-0.85, 3.2, 0.7, 0.62, 46), (-1.65, 2.8, 0.55, 0.52, 50))):
        monolith(d, f"mn{i}", (x, 0, z), pitch(a), h, w, "Body", "gl")

    # Hals aus Felsen im Bogen, Kopf hoch
    N = [(1.3, 0, 4.0), (2.05, 0, 4.7), (2.35, 0, 5.6), (3.0, 0, 6.15)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, w in enumerate((1.22, 1.02, 0.9)):
        j = "Neck" if i == 0 else "Neck2"
        x = norm(vsub(N[i + 1], N[i]))
        z = norm(cross(x, (0, 1, 0)))
        d.beam(f"ne{i}", N[i], N[i + 1], w * 0.94, w, "gd" if i == 1 else "g", j, up=z, extend=0.36)
        o = vmul(z, -w * 0.5)
        d.beam(f"nu{i}", vadd(vlerp(N[i], N[i + 1], 0.1), o), vadd(vlerp(N[i], N[i + 1], 0.9), o), w * 0.66, 0.16, "gl", j, up=z)
        q = vadd(vlerp(N[i], N[i + 1], 0.55), vmul(z, w * 0.4))
        a = math.degrees(math.atan2(x[2], x[0]))
        monolith(d, f"nm{i}", q, pitch(a + 28), 0.42, 0.44, j, "gl")
    k = dhead(d, (3.12, 0, 5.9), pitch(-10), 1.5, parent="Neck2", jaw_open=17, skull=(0.95, 0.9, 0.64), snout=(0.98, 0.64, 0.38),
              bridge=0.7, taper=0.82, nose="bump", brow=20, eye=1.05, upper=3, lower=2, tooth=0.15, fang=1.3, jaw=(1.0, 0.25),
              lip="gd", under="gl", top="gd", socket="gdd", cheek=False)
    for sd, s in SIDES:
        p, v = (-0.15, s * 0.3, 0.55), norm((-0.9, 0.4 * s, 0.25))
        for i, (w, L) in enumerate(((0.32, 0.6), (0.26, 0.55), (0.2, 0.5))):       # kantige Steinhörner
            q = vadd(p, vmul(v, L))
            d.beam(f"hh{sd}{i}", k.p(p), k.p(q), w * 1.5, w * 1.5, ("gd", "gl", "gl")[i], "Head", extend=0.12)
            p, v = q, norm(vadd(v, (0.0, -0.08 * s, 0.24)))
        k.add(f"hht{sd}", "wedge", (0.19, 0.19, 0.4), vadd(p, vmul(v, 0.14)), "gl", r=rot_to_dir(v))
        k.blade(f"wz{sd}", (-0.05, s * 0.42, 0.25), (-0.75, s * 0.85, 0.1), 0.4, (0.2, 0.3 * s, 1), 0.14, "gd")
    k.box("ru", (0.1, 0.2, 0.2), (0.62, 0, 0.6), "am", r=rot(pitch(30), roll(45)))

    # Schwingen: Steinarm, vier Steinfinger, durchgehende Haut mit Runenbahnen; weit und flach
    S, E, W = (0.1, 0.85, 4.15), (-0.95, 2.1, 5.2), (0.0, 3.6, 6.5)
    tips = [(-0.9, 7.2, 8.5), (-1.9, 7.6, 6.4), (-2.5, 6.5, 4.5), (-2.8, 4.3, 3.2)]
    bat_wing(d, S, E, W, tips, (-1.6, 0.6, 2.95), bone=0.36, th=0.15, sag=0.16, inner_sag=0.14, membrane="bd", membrane2="bd",
             bone_role="gd", finger_role="gl", claw="w")
    for sd, s in SIDES:
        for i in range(3):                                     # Runenbahn in jedem Feld: Strich mit Pfeilspitze
            m = vlerp(vlerp(tips[i], tips[i + 1], 0.5), W, 0.16)
            a, b = vlerp(W, m, 0.34), vlerp(W, m, 0.8)
            n = norm(cross(vsub(tips[i], W), vsub(tips[i + 1], W)))
            u = norm(vsub(b, a))
            o = norm(cross(n, u))
            plate(d, f"wr{sd}{i}", mirror(a, s), mirror(b, s), 0.17, 0.24, mirror(n, s), "am", f"WingTip{sd}")
            for q in (1, -1):
                e = vadd(b, vadd(vmul(u, -0.36), vmul(o, 0.36 * q)))
                plate(d, f"wr{sd}{i}{'pm'[q < 0]}", mirror(vadd(b, vmul(u, 0.06)), s), mirror(e, s), 0.17, 0.24, mirror(n, s), "am", f"WingTip{sd}")

    # Vorderbeine: eine Schulterplatte, Oberarm, Unterarm, leuchtender Runenkern, kräftige Pranke
    for sd, s in SIDES:
        H, E, C, P = (0.75, 1.15 * s, 3.55), (0.35, 1.72 * s, 2.25), (0.85, 1.8 * s, 1.25), (1.0, 1.82 * s, 0.45)
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, E), d.joint(jf, jl, C)
        d.beam(f"oa{sd}", vadd(H, (0, 0, 0.35)), E, 0.95, 1.15, "g", ju, up=(1, 0, 0), extend=0.2)
        d.box(f"sf{sd}", (1.35, 0.3, 1.25), vadd(H, (0.02, 0.46 * s, 0.12)), "gd", ju, rot=rot(roll(22 * s), pitch(20)))
        rune(d, f"rs{sd}", Frame(vadd(H, (0.02, 0.6 * s, 0.1)), rot(roll(22 * s), yaw(90 * s))), "A", 0.75, ju)
        d.beam(f"ua{sd}", E, vlerp(E, C, 0.8), 0.86, 0.9, "gd", jl, up=(1, 0, 0), extend=0.45)
        blade(d, f"oz{sd}", vadd(E, (-0.25, 0, 0.0)), vadd(E, (-1.05, 0.1 * s, 0.35)), 0.55, (0, 1, 0), 0.26, "gl", jl)
        d.beam(f"rk{sd}", vlerp(E, C, 0.8), vadd(P, (-0.05, 0, 0.3)), 0.68, 0.7, "am", jl, up=(1, 0, 0), extend=0.1)
        d.box(f"fm{sd}", (1.05, 1.1, 0.24), vadd(P, (-0.02, 0, 0.34)), "bd", jf)
        d.box(f"fa{sd}", (1.15, 1.15, 0.66), vadd(P, (0.03, 0, -0.08)), "g", jf)
        for i in range(3):
            y = (i - 1) * 0.4
            d.box(f"fi{sd}{i}", (0.62, 0.34, 0.42), vadd(P, (0.75, y, -0.22)), "gd", jf, rot=rot(yaw(10 * (i - 1)), pitch(-8)))
            d.spike(f"fk{sd}{i}", 0.28, 0.6, vadd(P, (1.0, y * 1.1, -0.26)), (1, 0.16 * (i - 1), -0.16), "w", jf)
        hind_leg(d, sd, s, (-2.15, 0.8, 2.4), (-2.2, 1.14, 0.18), 1.18)
    # langer Schwanz aus Felsgliedern, Monolith als Spitze
    T = smooth([(-2.4, 0, 2.1), (-3.6, 0, 1.4), (-5.0, 0, 0.95), (-6.3, 0, 1.2), (-7.0, 0, 2.0)], 6)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, t in enumerate((0, 1, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    for i in range(6):
        w = 1.16 - 0.15 * i
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "gd" if i % 2 else "g", J[i], extend=0.22)
        if 0 < i < 5:
            monolith(d, f"tm{i}", vadd(vlerp(T[i], T[i + 1], 0.5), (0, 0, w * 0.35)), pitch(48), 0.4 - 0.04 * i, 0.44 - 0.04 * i, J[i])
    v = norm(vsub(T[6], T[5]))
    f = monolith(d, "te", vadd(T[6], vmul(v, -0.2)), rot_to_dir(v), 0.95, 0.72, "Tail4")
    d.box("tr", (0.52, 0.86, 0.24), (0, 0, 0.12), "bd", "Tail4", frame=f)
    d.box("rt", (0.5, 0.18, 0.55), (0, 0, 0.6), "am", "Tail4", frame=f)
    return finish(d, never=("hh", "wfi", "rk"))
