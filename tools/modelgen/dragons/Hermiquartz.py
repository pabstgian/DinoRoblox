"""Hermiquartz – Hybrid Bergarok + Quartzling (Eis + Kristall), Legendary, Grösse 8. Einsiedler-Drache in seiner Kristallschale.

Erkennungsmerkmal: riesige Spiralschale aus weissem Eis und violettem Quarz, aus der vorne der zartgrüne Drache mit vier Beinen
schaut. Zwei Kristallglas-Flügel kommen oben aus der Schale, zwei Stielhörner mit Kristallspitzen, hinten lugt der Schwanz heraus.
Gelenke: Shell (ganze Schale), Neck, Neck2, Wing/WingTip (an Shell), StalkL/R (Stielhörner), Tail1.
"""
from dragons._bausteine import *

PAL = palette(
    (0.70, 0.96, 0.76),            # g   Zartgrün
    light=(0.80, 0.72, 1.0),       # gl  Flieder-Eis
    dark=(0.34, 0.76, 0.60),       # gd  Seegrün
    darker=(0.34, 0.18, 0.62),     # gdd Violett tief
    belly=(1.0, 1.0, 1.0),         # b   Schnee-Eis
    belly_dark=(0.60, 0.36, 0.96), # bd  Quarzviolett
    mouth=(0.96, 0.46, 0.58),
    eye=(1.0, 0.62, 0.98),         # am  Kristallrosa
)


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def shard(d, name, a, v, L, w, role, tip_role, j, cut=0.5, spin=45.0):
    """Spitzer Kristall: Säule + Spitze."""
    u, R0 = norm(v), mmul(rot_to_dir(v), yaw(spin))
    s = L * (1 - cut)
    d.add(name + "s", "box", (w, w, s), vadd(a, vmul(u, s / 2)), R0, role, j)
    d.add(name + "p", "pyramid", (w, w, L * cut), vadd(vadd(a, mvec(R0, (w / 2, -w / 2, 0))), vmul(u, s + L * cut / 2 - 0.005)), R0, tip_role, j)


def build():
    d = Dino("Hermiquartz", PAL, "Armored", 0.75)
    d.joint("Body", "Root", (0.5, 0, 2.2))
    torso(d, [(-1.2, 0, 1.95), (0.2, 0, 2.05), (1.7, 0, 2.35), (2.6, 0, 3.1)], [(1.6, 1.4), (1.65, 1.45), (1.85, 1.75), (1.2, 1.25)], n=4, belly="b", keel=0.18)
    # Spiralschale: Öffnung vorne unten, Windung läuft hinten herum nach oben und innen
    C, R0, q, st = (-2.05, 0, 4.1), 3.4, 0.6, 40
    d.joint("Shell", "Body", (-0.6, 0, 2.6))
    pt = lambda a, r, y=0.0: (C[0] + r * math.cos(math.radians(a)), y, C[2] + r * math.sin(math.radians(a)))  # noqa: E731
    for i in range(14):
        th = st * (i + 0.5)
        a, R = -48 - th, R0 * q ** (th / 360)
        o = (math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        t = (o[2], 0, -o[0])
        h, w = R * (1 - q) * 1.2, 3.2 + 0.08 * i
        Rm = cols(t, cross(o, t), o)
        L = 2 * R * math.tan(math.radians(st / 2))
        d.add(f"sp{i}", "box", (L * 1.02, w, h), pt(a, R - h / 2), Rm, "b" if i % 2 == 0 else "gl", "Shell")
        if i < 9:                                                # Rückenleiste: rundet die Windung, violetter Grat
            d.add(f"sg{i}", "box", (L * 0.98, w * 0.6, 0.5), pt(a, R - 0.02), Rm, "bd" if i % 2 else "gl", "Shell")
        if i in (2, 3, 4, 5, 7):                                 # Kristalle auf dem Grat
            shard(d, f"sk{i}", pt(a, R + 0.1), vadd(o, vmul(t, -0.35)), (1.0, 1.25, 1.4, 1.2, 0.8)[(2, 3, 4, 5, 7).index(i)], 0.52, "bd", "am", "Shell", cut=0.6)
    for i in range(2):
        d.box(f"sc{i}", (1.15, 4.55, 1.15), C, "bd", "Shell", rot=pitch(45 * i + 10))
    for i in range(2):                                           # dunkler Grund der Windung
        d.box(f"sn{i}", (3.4, 3.0, 1.42), C, "gdd", "Shell", rot=pitch(45 + 90 * i))
        d.box(f"so{i}", (3.4, 3.0, 1.42), C, "gdd", "Shell", rot=pitch(90 * i))
    d.box("sm", (0.7, 4.8, 0.7), C, "am", "Shell", rot=pitch(30))
    # Lippe der Öffnung
    F = Frame(pt(-48, R0 * 0.8), pitch(26))
    for i, (sz, at) in enumerate((((0.5, 3.6, 0.4), (0.1, 0, 1.05)), ((0.5, 3.6, 0.36), (0.1, 0, -0.95)), ((0.5, 0.42, 2.2), (0.12, 1.66, 0)), ((0.5, 0.42, 2.2), (0.12, -1.66, 0)))):
        d.box(f"sl{i}", sz, at, "bd", "Shell", frame=F)
    # Hals und Kopf
    N = smooth([(2.35, 0, 2.95), (3.15, 0, 3.8), (3.3, 0, 4.9), (3.95, 0, 5.7)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i, w in enumerate((1.22, 1.08, 0.96, 0.9)):
        a, b = N[i], N[i + 1]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"ne{i}", a, b, w * 0.96, w, "g", J[i], up=f, extend=0.28 * w)
        d.beam(f"nb{i}", vadd(a, vmul(f, w * 0.5)), vadd(b, vmul(f, w * 0.5)), w * 0.62, 0.16, "b", J[i], up=f)
        if i < 3:
            shard(d, f"nk{i}", vadd(vlerp(a, b, 0.5), vmul(f, -0.4 * w)), vadd(vmul(f, -1), (-0.15, 0, -0.35)), 0.75, 0.34, "gd", "bd", J[i], cut=0.6)
    k = dhead(d, (4.05, 0, 5.45), pitch(-7), 1.6, parent="Neck2", jaw_open=14, skull=(0.94, 0.94, 0.7), snout=(0.9, 0.62, 0.38), bridge=0.75, taper=0.82,
              nose="bump", brow=10, eye=1.3, upper=2, lower=1, tooth=0.12, fang=1.2, cheek=False, top="gd", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt"))
    eyes(d, k, 0.94, 1.3, 0.38)
    for sd, s in SIDES:                                          # Stielhörner
        A, B, D = k.p((0.1, 0.26 * s, 0.68)), k.p((0.0, 0.42 * s, 1.15)), k.p((0.18, 0.62 * s, 1.62))
        j = f"Stalk{sd}"
        d.joint(j, "Head", A)
        d.beam(f"ha{sd}", A, B, 0.28, 0.28, "gd", j, extend=0.15), d.beam(f"hb{sd}", B, D, 0.24, 0.24, "g", j, extend=0.12)
        shard(d, f"hc{sd}", vadd(D, vmul(norm(vsub(D, B)), -0.05)), vsub(D, B), 0.95, 0.44, "bd", "am", j, cut=0.6)
        k.blade(f"hw{sd}", (-0.2, s * 0.42, 0.35), (-0.95, s * 0.85, 0.3), 0.5, (0.3, 0, 1), 0.12, "gd")
    # Kristallglas-Flügel oben aus der Schale
    nr = norm((0.66, 0.6, 0.18))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((0.0, 0.35, 1.0)), fit((-1.0, 0.9, 0.0))
    A, W = (-2.0, 1.2, 6.3), (-2.05, 2.3, 7.4)
    G, Ls = (-24, 8, 40, 72, 104), (3.2, 4.4, 4.8, 4.3, 3.4)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt, n = f"Wing{sd}", f"WingTip{sd}", M(nr)
        d.joint(jw, "Shell", M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(A, (0, -0.3, -0.4))), M(W), 0.6, 0.6, "gd", jw, extend=0.3)
        T = []
        for i, (g, L) in enumerate(zip(G, Ls)):
            a = math.radians(g)
            v = vadd(vmul(u, math.cos(a)), vmul(w, math.sin(a)))
            T.append(vadd(W, vmul(v, L)))
            d.beam(f"wr{sd}{i}", M(W), M(vadd(W, vmul(v, L * 0.9))), 0.24, 0.28, "b", jt, up=n)
            blade(d, f"wk{sd}{i}", M(vadd(W, vmul(v, L * 0.8))), M(vadd(W, vmul(v, L * 1.22))), 0.72, n, 0.34, "bd" if i % 2 == 0 else "am", jt)
        for i in range(4):
            tri(d, f"wm{sd}{i}", M(W), M(T[i]), M(T[i + 1]), 0.1 + 0.02 * (i % 2), "gl" if i % 2 == 0 else "bd", jt)
        Ro = (-3.1, 1.1, 6.2)
        tri(d, f"wo{sd}", M(W), M(T[4]), M(Ro), 0.1, "gl", jw), tri(d, f"wp{sd}", M(W), M(Ro), M(A), 0.1, "bd", jw)
        d.box(f"wh{sd}", (0.7,) * 3, M(W), "am", jt, rot=rot(roll(45), pitch(35)))
    drake_legs4(d, 0.35, 2.25, 1.0, 2.0, 1.05, wf=0.98, toes=3, stance=1.25, ground=-0.6, claw=0.28, dark="gd", nail="bd")
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    # Schwanzspitze lugt hinten aus der Schale
    d.joint("Tail1", "Shell", (-5.0, 0, 2.7))
    d.beam("ta0", (-4.9, 0, 2.8), (-5.95, 0, 2.5), 0.8, 0.8, "g", "Tail1", extend=0.2), d.beam("ta1", (-5.95, 0, 2.5), (-6.7, 0, 2.75), 0.55, 0.55, "gd", "Tail1", extend=0.2)
    shard(d, "tk", (-6.65, 0, 2.73), (-1, 0, 0.5), 0.9, 0.4, "bd", "am", "Tail1", cut=0.6)
    return finish(d, first=("hut", "hlt", "hno"), never=("hc", "hb", "ha", "tk", "ta", "sp", "sg", "sk", "sl", "sc", "wm", "wr", "wk", "wo", "wp"))
