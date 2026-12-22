"""Mosnap – Hybrid Mosling + Snapwing, Common. Gedrungenes Drachenbaby mit einem Maul wie eine Venusfliegenfalle.

Erkennungsmerkmal: Riesenmaul (kirschrot), rundherum lange grüne Fangblatt-Zacken, die ineinander greifen. Zwei runde
Blattflügel mit gezacktem Rand, Blattohren statt Hörner, am Schwanz eine geschlossene Fangblatt-Knospe.
Gelenke: EarL/R, Wing/WingTip, Tail1..2, Bud (Knospe).
"""
from dragons._bausteine import *

PAL = palette(
    (0.62, 0.86, 0.22),            # g   Limettengrün
    light=(0.88, 0.97, 0.45),      # gl  Zacken, Blatt hell
    dark=(0.20, 0.56, 0.24),       # gd  Blattgrün
    darker=(0.10, 0.33, 0.20),     # gdd Stiele
    belly=(0.98, 0.97, 0.78),      # b   Creme
    belly_dark=(0.42, 0.76, 0.28), # bd  Blatt mittel
    mouth=(0.92, 0.10, 0.26), mouth_dark=(0.66, 0.04, 0.18),
    eye=(1.0, 0.84, 0.26),
)


def eyes(d, k, W, e=1.4, z=0.4, top="gd"):
    """Grosse Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.24 * e, 0.33 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.12 * e), z), "gdd")
        k.box(f"av{sd}", (0.31 * e, 0.18 * e, 0.24 * e), (x + 0.045 - 0.155 * e, s * (y + 0.045 - 0.09 * e), z), "am")
        k.box(f"aw{sd}", (0.17 * e, 0.115 * e, 0.2 * e), (x + 0.065 - 0.085 * e, s * (y + 0.065 - 0.0575 * e), z), "k")
        k.box(f"ax{sd}", (0.07 * e, 0.06 * e, 0.07 * e), (x + 0.08 - 0.085 * e, s * (y + 0.08 - 0.03 * e), z + 0.055 * e), "w", lod=LOD_DETAIL)


def leaf(d, name, a, v, nrm, L, W, j, r1, r2, th=0.1, belly=0.45):
    """Blatt aus zwei Hälften in zwei Farben."""
    v = norm(v)
    side = norm(cross(nrm, v))
    t, m = vadd(a, vmul(v, L)), vadd(a, vmul(v, L * belly))
    tri(d, name + "a", a, t, vadd(m, vmul(side, W / 2)), th, r1, j)
    tri(d, name + "b", a, t, vadd(m, vmul(side, -W / 2)), th, r2, j)


def disc(d, name, c, x, nrm, r, th, roles, j, step=0.03):
    """Runde Scheibe mit gezacktem Rand: gedrehte Quadrate (je Quadrat 4 Zacken), Dicke gestuft gegen Flackern."""
    x = norm(x)
    y = norm(cross(nrm, x))
    z = cross(x, y)
    n = len(roles)
    for i, ro in enumerate(roles):
        a = math.radians(45 + 90 * i / n)
        u, v = vadd(vmul(x, math.cos(a)), vmul(y, math.sin(a))), vadd(vmul(x, -math.sin(a)), vmul(y, math.cos(a)))
        d.add(f"{name}{i}", "box", (r * 2 ** 0.5, r * 2 ** 0.5, th + step * i), c, cols(u, v, z), ro, j)


def leg(d, pre, names, sd, s, H, F, w, bk):
    """Kurzes Babybein: Schenkel, Schienbein, Fuss, zwei Krallen."""
    H, F = mirror(H, s), mirror(F, s)
    K = vadd(vlerp(H, F, 0.5), (bk, 0.05 * s, 0.05))
    ju, jl, jf = (n + sd for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
    d.beam(f"{pre}t{sd}", vadd(H, (0, 0, 0.15)), K, w, w * 1.3, "g", ju, up=(1, 0, 0), extend=0.2)
    d.beam(f"{pre}s{sd}", K, F, w * 0.74, w * 0.8, "g", jl, up=(1, 0, 0), extend=0.16)
    d.box(f"{pre}f{sd}", (w * 1.25, w * 0.98, 0.24), vadd(F, (0.12, 0, 0)), "gd", jf)
    for i in (-1, 1):
        d.spike(f"{pre}c{sd}{i + 1}", 0.2, 0.36, vadd(F, (0.12 + w * 0.56, i * w * 0.27, -0.02)), (1, 0.15 * i, -0.2), "w", jf)


def build():
    d = Dino("Mosnap", PAL, "Ceratopsian", 0.6)
    d.joint("Body", "Root", (-0.7, 0, 1.3))
    torso(d, [(-1.75, 0, 1.15), (-1.05, 0, 1.22), (-0.3, 0, 1.4), (0.2, 0, 1.75)], [(1.1, 1.05), (1.0, 0.95), (1.3, 1.25), (1.05, 1.0)], n=3, keel=0.16)
    d.joint("Neck", "Body", (0.0, 0, 1.75))
    d.beam("ne", (-0.15, 0, 1.6), (0.5, 0, 2.55), 0.98, 0.98, "g", "Neck")
    # Riesenkopf, Maul weit offen
    W = 1.14
    k = dhead(d, (0.45, 0, 2.3), pitch(12), 1.6, parent="Neck", jaw_open=40, skull=(0.9, W, 0.76), snout=(0.66, 1.0, 0.36), bridge=0.85, taper=0.86,
              nose="flat", brow=None, upper=0, lower=0, jaw=(0.98, 0.2), cheek=False, main="g", top="gd")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hjb", "hroof", "tk1"))
    eyes(d, k, W, 1.45, 0.47)
    xe = k.a["xe"]
    k.box("rf", (0.95, 0.84, 0.1), (xe - 0.55, 0, -0.03), "p")
    k.box("rk", (0.12, 0.86, 0.5), (-0.02, 0, -0.16), "pd")                      # Rachen
    # Fangblatt-Zacken: oben und unten versetzt
    for sd, s in SIDES:
        for i, x in enumerate((0.44, 0.72, 1.0)):
            k.blade(f"zo{sd}{i}", (x, s * (0.5 - 0.02 * i), 0.05), (x + 0.1, s * 0.66, -0.36), 0.24, (0, 1, 0.3 * s), 0.08, "gl")
        for i, x in enumerate((0.7,)):
            k.blade(f"zu{sd}{i}", (x, s * 0.43, -0.08), (x + 0.12, s * 0.6, 0.36), 0.24, (0, 1, -0.3 * s), 0.08, "gl", jaw=True)
        k.blade(f"zv{sd}", (xe - 0.03, s * 0.29, 0.06), (xe + 0.12, s * 0.36, -0.36), 0.25, (1, 0, 0.3), 0.08, "gl")
        k.blade(f"zw{sd}", (xe - 0.05, s * 0.16, -0.08), (xe + 0.12, s * 0.2, 0.34), 0.25, (1, 0, -0.3), 0.08, "gl", jaw=True)
    # Blattohren
    for sd, s in SIDES:
        a = k.p((-0.1, s * 0.42, 0.68))
        d.joint(f"Ear{sd}", "Head", a)
        leaf(d, f"oh{sd}", a, k.dir((-0.55, 0.42 * s, 1.0)), k.dir((0.8, 0.55 * s, 0.3)), 1.65, 0.95, f"Ear{sd}", *(("gl", "bd") if s > 0 else ("bd", "gl")), th=0.14)
    # Blattflügel
    S, C = (-0.35, 0.5, 1.95), (-1.0, 1.75, 2.95)
    for sd, s in SIDES:
        a, c = mirror(S, s), mirror(C, s)
        v = norm(vsub(c, a))
        n = (0.52, 0.82 * s, 0)
        n = norm(vsub(n, vmul(v, dot(n, v))))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", a), d.joint(jt, jw, vlerp(a, c, 0.35))
        d.beam(f"wa{sd}", vadd(a, vmul(v, -0.15)), vlerp(a, c, 0.5), 0.26, 0.26, "gdd", jw)
        disc(d, f"wd{sd}", c, v, n, 1.45, 0.1, ("bd", "bd", "bd"), jt)
        disc(d, f"we{sd}", vadd(c, vmul(v, -0.05)), v, n, 0.98, 0.2, ("gl", "gl", "gl"), jt)
        d.beam(f"wr{sd}", vlerp(a, c, 0.3), vadd(c, vmul(v, 1.2)), 0.13, 0.36, "gd", jt, up=n)
        for i in (-1, 1):
            q = norm(vadd(v, vmul(cross(n, v), 1.1 * i)))
            d.beam(f"wq{sd}{i + 1}", vadd(c, vmul(v, -0.45)), vadd(vadd(c, vmul(v, -0.45)), vmul(q, 1.25)), 0.1, 0.35, "gd", jt, up=n)
        leg(d, "l", ("LegUpper", "LegLower", "Foot"), sd, s, (-1.5, 0.5, 1.05), (-1.5, 0.66, 0.12), 0.56, 0.2)
        leg(d, "v", ("FrontUpper", "FrontLower", "FrontFoot"), sd, s, (-0.15, 0.55, 1.1), (0.0, 0.72, 0.12), 0.52, -0.14)
    # Schwanz mit geschlossener Fangblatt-Knospe
    T = smooth([(-2.0, 0, 1.15), (-2.8, 0, 0.9), (-3.5, 0, 1.15), (-3.8, 0, 1.8)], 3)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[1]), d.joint("Bud", "Tail2", T[3])
    tube(d, "ta", T, [(0.76, 0.72), (0.54, 0.52), (0.36, 0.36)], "g", ["Tail1", "Tail2", "Tail2"])
    u = norm((-0.75, 0, 1))
    b = vadd(T[3], vmul(u, -0.12))
    f = norm(cross((0, 1, 0), u))
    for sd, s in SIDES:                                          # zwei geschlossene Fangblätter
        leaf(d, f"kb{sd}", vadd(b, (0, 0.12 * s, 0)), u, (0, 1, 0), 1.75, 1.3, "Bud", "p", "p", th=0.24)
    for i, (t, w, q) in enumerate(((0.6, 0.56, 1), (0.95, 0.44, 1), (0.8, 0.5, -1))):   # Zacken greifen am Rand ineinander
        a = vadd(vadd(b, vmul(u, t * 1.12)), vmul(f, q * w * 0.8))
        blade(d, f"kz{i}", a, vadd(a, vadd(vmul(f, 0.4 * q), vmul(u, 0.34))), 0.3, (0, 1, 0), 0.16, "gl", "Bud")
    blade(d, "kc", b, vadd(b, vmul(u, 0.75)), 0.62, (0, 1, 0), 0.56, "gd", "Bud")
    return finish(d)
