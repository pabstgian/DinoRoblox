"""Gemgrove – Hybrid Tempel + Kristall, Legendary. Hochbeiniger Gartendrache mit Schwanenhals.

Erkennungsmerkmal: auf dem Rücken wächst ein Garten aus zwei grossen Kristallblüten. Flügel aus Kristallblättern (Fächer aus
Blütenblättern), Leierhörner, Schwanz endet in einer Blütenknospe. Mintgrün, Rosa, Violett.
Gelenke: Neck, Neck2, Neck3, Wing/WingTip, Leg*/Front*, Tail1..4, Flower1, Flower2 (Blüten am Rücken).
"""
from dragons._bausteine import *

PAL = palette(
    (0.42, 0.88, 0.70),            # g   Mint
    light=(1.0, 0.55, 0.80),       # gl  Rosenquarz
    dark=(0.14, 0.60, 0.52),       # gd  Blattgrün tief
    darker=(0.28, 0.14, 0.46),     # gdd Violett dunkel
    belly=(1.0, 0.93, 0.86),       # b   Perlmutt
    belly_dark=(0.66, 0.40, 0.98), # bd  Amethyst
    mouth=(0.95, 0.42, 0.58),
    eye=(1.0, 0.92, 0.42),         # am  Blütenstaub
)


def leaf(d, name, a, v, nrm, L, W, j, r1, r2, rib=None, th=0.1, belly=0.6):
    """Kristallblatt: zwei Hälften in zwei Farben, wahlweise Mittelrippe."""
    v = norm(v)
    side = norm(cross(nrm, v))
    t, m = vadd(a, vmul(v, L)), vadd(a, vmul(v, L * belly))
    tri(d, name + "a", a, t, vadd(m, vmul(side, W / 2)), th, r1, j)
    tri(d, name + "b", a, t, vadd(m, vmul(side, -W / 2)), th, r2, j)
    if rib:
        d.beam(name + "r", a, vlerp(a, t, 0.9), 0.12, 0.2, rib, j, up=nrm)


def flower(d, name, c, up, r, n, roles, j, open_=0.75, core=0.5):
    """Kristallblüte: n spitze Blütenblätter im Kranz, leuchtende Mitte."""
    up = norm(up)
    e1 = norm(cross(up, (0, 1, 0)))
    e2 = cross(up, e1)
    for i in range(n):
        a = 2 * math.pi * (i + 0.5) / n
        o = vadd(vmul(e1, math.cos(a)), vmul(e2, math.sin(a)))
        b = vadd(c, vmul(o, r * 0.2))
        t = vadd(c, vadd(vmul(o, r), vmul(up, r * open_)))
        blade(d, f"{name}{i}", b, t, r * 0.95, norm(vsub(vmul(up, 1), vmul(o, open_))), 0.12, roles[i % len(roles)], j)
    d.add(name + "m", "box", (r * core,) * 3, vadd(c, vmul(up, r * 0.32)), mmul(rot_to_dir(up), rot(roll(45), pitch(35))), "am", j)


def build():
    d = Dino("Gemgrove", PAL, "Sauropod", 0.7)
    d.joint("Body", "Root", (-0.4, 0, 3.0))
    torso(d, [(-2.3, 0, 2.95), (-1.2, 0, 3.0), (0.3, 0, 3.15), (1.35, 0, 3.75)], [(1.25, 1.25), (1.0, 0.98), (1.4, 1.5), (0.88, 0.98)], n=5, belly="b", keel=0.15)
    # Schwanenhals: weiter Bogen nach vorne, Kopf blickt stolz nach unten
    N = smooth([(1.1, 0, 3.7), (2.1, 0, 4.5), (2.15, 0, 5.8), (2.45, 0, 6.8), (3.3, 0, 7.1)], 6)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    for i in range(6):
        a, b, w = N[i], N[i + 1], (1.02, 0.86, 0.74, 0.66, 0.6, 0.58)[i]
        d.beam(f"ne{i}", a, b, w * 0.92, w, "g", J[i], up=(-1, 0, 0.6), extend=0.3 * w)
        f = norm(cross((0, 1, 0), vsub(b, a)))
        o = vmul(f, w / 2)
        d.beam(f"nb{i}", vadd(vlerp(a, b, 0.05), o), vadd(vlerp(a, b, 0.92), o), w * 0.62, 0.13, "b", J[i], up=f)
        if i in (1, 3):                                            # kleine Kristallblätter am Nacken
            p = vadd(vlerp(a, b, 0.5), vmul(o, -0.85))
            blade(d, f"nk{i}", p, vadd(p, vadd(vmul(f, -0.6), vmul(norm(vsub(b, a)), -0.45))), 0.55, (0, 1, 0), 0.15, "gl" if i % 2 else "bd", J[i])
    k = dhead(d, (3.45, 0, 6.88), pitch(-16), 1.3, parent="Neck3", jaw_open=14, skull=(0.88, 0.8, 0.6), snout=(1.08, 0.5, 0.31), bridge=0.65, taper=0.72,
              nose="bump", brow=14, eye=1.2, upper=3, lower=2, tooth=0.13, fang=1.2, cheek=False, top="gd", lip="gd", jaw=(0.94, 0.18))
    for sd, s in SIDES:                                          # Leierhörner: erst auseinander, dann nach oben zusammen
        k.horn(f"ho{sd}", (-0.12, s * 0.24, 0.56), (-0.35, s * 0.85, 0.8), 1.9, 0.21, 4, 24 * s, (1, 0, 0.1), "bd", "gl", 0.55)
        leaf(d, f"oh{sd}", k.p((-0.2, s * 0.36, 0.34)), k.dir((-0.85, s * 0.8, 0.05)), k.dir((0.3, 0, 1)), 1.1, 0.5, "Head", "gd", "g", belly=0.4)
    # Blütenblatt-Flügel
    S, E, W = (0.65, 0.6, 3.95), (0.35, 1.7, 5.3), (0.7, 2.6, 6.7)
    for sd, s in SIDES:
        S_, E_, W_ = (mirror(p, s) for p in (S, E, W))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wu{sd}", S_, E_, 0.44, 0.44, "g", jw, extend=0.16)
        d.beam(f"wf{sd}", E_, W_, 0.36, 0.36, "g", jw, extend=0.14)
        u, w0 = norm(mirror((-0.1, 0.72, 0.68), s)), mirror((-0.92, 0.12, -0.35), s)
        w0 = norm(vsub(w0, vmul(u, dot(u, w0))))
        n = norm(cross(u, w0))
        for i, (g, L, Wd) in enumerate(((-42, 3.1, 1.6), (-8, 4.0, 2.0), (26, 4.4, 2.2), (60, 4.2, 2.1), (92, 3.4, 1.8))):
            g = math.radians(g)
            r = ("gl", "bd") if s > 0 else ("bd", "gl")
            leaf(d, f"wl{sd}{i}", vadd(W_, vmul(n, 0.07 * (i - 2))), vadd(vmul(u, math.cos(g)), vmul(w0, math.sin(g))), n, L, Wd, jt, *r, rib="b")
        d.add(f"wm{sd}", "box", (0.42, 0.42, 0.42), W_, rot(roll(45), pitch(35)), "am", jt)
    # der Garten: zwei grosse Kristallblüten
    for i, (x, z, r, up, ro) in enumerate(((-0.75, 4.05, 1.6, (0.1, 0, 1), ("gl", "gl")), (-2.4, 3.75, 1.35, (-0.4, 0, 1), ("gl", "gl")))):
        j, u = f"Flower{i + 1}", norm(up)
        d.joint(j, "Body", (x, 0, z - 0.2))
        d.box(f"fs{i}", (0.55, 0.55, 0.95), (x, 0, z - 0.3), "gd", j)
        e1 = norm(cross(u, (0, 1, 0)))
        e2 = cross(u, e1)
        for q in range(5):                                       # Rautenblätter
            a = 2 * math.pi * (q + 0.5) / 5
            o = vadd(vmul(e1, math.cos(a)), vmul(e2, math.sin(a)))
            v = norm(vadd(o, vmul(u, 1.25)))
            leaf(d, f"fl{i}{q}", (x, 0, z), v, norm(vsub(u, vmul(o, 1.25))), r * 1.12, r * 0.85, j, *ro, th=0.13)
        d.add(f"fm{i}", "box", (0.5, 0.5, 0.5), vadd((x, 0, z), vmul(u, 0.4)), rot(roll(45), pitch(35)), "am", j)
    drake_legs4(d, -1.95, 0.75, 0.62, 2.85, w=0.86, wf=0.74, stance=1.15, bend=1.1, nail="gdd", claw=0.3, toes=2)
    T = smooth([(-2.6, 0, 2.9), (-3.8, 0, 2.2), (-5.1, 0, 1.6), (-6.4, 0, 1.9), (-7.1, 0, 3.0)], 6)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, t in enumerate((0, 1, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    tube(d, "ta", T, [(0.98, 0.96), (0.8, 0.78), (0.62, 0.6), (0.48, 0.46), (0.36, 0.34), (0.28, 0.26)], "g", J)
    flower(d, "kn", vsub(T[6], (0, 0, 0.05)), vsub(T[6], T[5]), 0.95, 5, ("gl", "bd"), "Tail4", open_=1.6, core=0.36)
    return finish(d, never=("fl", "fs", "fm", "wl", "ho", "kn", "ta", "ne"))
