"""Druzark – Kristall-Insel, Epic, Grösse 6. Bulliger Zweibeiner, nach vorne gebeugt, mit einer Geode in der Brust.

Erkennungsmerkmal: in der breiten Brust klafft eine leuchtende Geode. Massige Brust, schmale Taille, starke Schenkel, Arme
mit gekrümmten Kristallkrallen nach vorne unten, breite türkise Schwingen.
Gelenke: Geode (Kristalle in der Brust), ArmUpper, ArmLower, Paw, Wing/WingTip, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.82, 0.32, 0.60),            # g   Beerenrot-Schuppen
    light=(0.92, 0.54, 0.74),      # gl  heller Schuppen
    dark=(0.56, 0.20, 0.50),       # gd  Pflaume
    darker=(0.27, 0.10, 0.28),     # gdd dunkle Pflaume
    belly=(0.98, 0.88, 0.94),      # b   Bauchplatten, Achatring
    belly_dark=(0.16, 0.66, 0.80), # bd  Türkis tief (Geode innen)
    mouth=(0.95, 0.48, 0.58),
    eye=(0.30, 1.0, 0.92),         # am  Leuchttürkis
)


def leib(d, Q, n, hip, chest, bevel=0.8, **kw):
    """Körper aus Stützpunkten (x, y, z, Breite, Höhe) Schwanzspitze -> Kopf; hip/chest = Index von Hüfte und Halsansatz."""
    pts = [q[:3] for q in Q]
    acc = [0.0]
    for a, b in zip(pts, pts[1:]):
        acc.append(acc[-1] + vlen(vsub(b, a)))
    U = [a / acc[-1] for a in acc]

    def size(u):
        for i in range(len(Q) - 1):
            if u <= U[i + 1] or i == len(Q) - 2:
                f = min(1.0, max(0.0, (u - U[i]) / (U[i + 1] - U[i])))
                return tuple(Q[i][k] + (Q[i + 1][k] - Q[i][k]) * f for k in (3, 4))
    S = serpent(d, smooth(pts, n), size, body=(U[hip], U[chest]), **kw)
    for i, q in enumerate(S):                                    # Flanken runden
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), kw.get("role", "g"), q["j"])
    return S


def ebene(o, u, v):
    """Flügel-Ebene: p(a, b) = o + a*u + b*v (u, v rechtwinklig gemacht), n = Normale."""
    u = norm(u)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    return (lambda a, b: vadd(o, vadd(vmul(u, a), vmul(v, b)))), norm(cross(u, v))


def quill(d, name, a, v, L, w, role, j, spin=45.0):
    """Kristallzapfen als lange Pyramide, Basis mittig auf a."""
    u, R0 = norm(v), mmul(rot_to_dir(v), yaw(spin))
    d.add(name, "pyramid", (w, w, L), vadd(vadd(a, mvec(R0, (w / 2, -w / 2, 0))), vmul(u, L / 2)), R0, role, j)


def build():
    d = Dino("Druzark", PAL, "BigTheropod", 0.84)
    Q = [(-5.4, 0, 1.5, 0.3, 0.3), (-4.4, 0, 0.95, 0.5, 0.5), (-3.2, 0, 1.0, 0.78, 0.76), (-2.0, 0, 1.75, 1.12, 1.12), (-0.95, 0, 2.6, 1.45, 1.45),
         (0.05, 0, 3.4, 1.3, 1.25), (1.1, 0, 4.35, 2.1, 1.95), (1.75, 0, 5.35, 1.3, 1.35), (2.2, 0, 6.35, 0.98, 1.02), (3.0, 0, 6.95, 0.88, 0.88)]
    S = leib(d, Q, 12, 4, 7, tails=3, necks=2, ring=None, fin=None, belly="b")
    d.remove(lambda q: q.name.startswith("su") and vlen(vsub(q.pos, (1.75, 0, 3.85))) < 1.05)
    # Geode in der Brust, blickt nach vorne unten
    c = (2.0, 0, 4.0)
    nr = norm((1, 0, -0.22))
    fr = Frame(c, cols(nr, (0, 1, 0), cross(nr, (0, 1, 0))), (1.0, 1.16, 1.16))
    for i in range(4):
        d.box(f"gg{i}", (0.3, 1.2, 0.5), (0.0, 0, 0), "bd", frame=fr, rot=roll(45 * i))
    for i in range(8):
        a = math.radians(45 * i)
        d.box(f"gr{i}", (0.62, 0.32, 0.76), (0.02, math.cos(a) * 0.82, math.sin(a) * 0.82), "gdd" if i % 2 else "gd", frame=fr, rot=roll(45 * i))
    d.joint("Geode", "Body", fr.p((0, 0, 0)))
    for i in range(6):
        a = math.radians(60 * i + 30)
        quill(d, f"gk{i}", fr.p((0.1, 0.36 * math.cos(a), 0.36 * math.sin(a))), fr.dir((1, 0.35 * math.cos(a), 0.35 * math.sin(a))),
              0.6 if i % 2 else 0.75, 0.32, "am", "Geode")
    quill(d, "gm", fr.p((0.05, 0, 0)), fr.dir((1, 0, 0)), 0.95, 0.42, "b", "Geode")
    # Kristallreihe auf dem Rücken
    for i, q in enumerate(S[1:-1]):
        quill(d, f"rk{i}", q["at"](0, 0, q["h"] * 0.4), vadd(q["z"], vmul(q["x"], -0.8)), 0.45 + 0.5 * q["h"], 0.2 + 0.2 * q["h"], "am" if i % 2 else "bd", q["j"])
    k = dhead(d, vadd(Q[-1][:3], (0.0, 0, -0.3)), pitch(6), 1.42, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 1.0, 0.72), snout=(1.0, 0.7, 0.42),
              bridge=0.65, taper=0.82, nose="bump", brow=22, eye=1.0, eye_z=0.58, upper=4, lower=3, tooth=0.14, fang=1.6, jaw=(0.94, 0.24), cheek=False)
    for sd, s in SIDES:                                          # Stierhörner: seitlich hinaus, dann nach vorne oben
        k.horn(f"ho{sd}", (-0.15, s * 0.42, 0.55), (-0.1, s, 0.1), 1.6, 0.32, 3, 30 * s, (1, 0, 0.35), "bd", "am")
        k.blade(f"wk{sd}", (-0.1, s * 0.46, 0.2), (-0.75, s * 0.9, 0.0), 0.42, (0.5, 0, 1), 0.14, "gl")
    # breite Schwingen
    W = (0.1, 3.2, 6.9)
    p, n = ebene(W, (-0.48, 0.87, 0), (0.15, 0, 1))
    bat_wing(d, (0.6, 0.95, 5.0), (0.2, 1.9, 5.9), W, [p(3.5, 2.6), p(4.9, -0.4), p(3.0, -3.0)], (-0.7, 0.6, 3.2), bone=0.3, membrane="bd",
             bone_role="g", finger_role="gd", claw="am", sag=0.22, inner_sag=0.22, th=0.08)
    # Arme nach vorne unten, Krallen gekrümmt
    for sd, s in SIDES:
        A, E, H = (1.05, 1.15 * s, 4.25), (0.9, 1.75 * s, 3.0), (1.95, 1.6 * s, 2.35)
        d.joint(f"ArmUpper{sd}", "Body", A), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", E), d.joint(f"Paw{sd}", f"ArmLower{sd}", H)
        d.box(f"sh{sd}", (1.05, 0.62, 1.0), vadd(A, (0, 0, 0.12)), "gd", f"ArmUpper{sd}", rot=mmul(roll(-24 * s), pitch(-20)))
        d.beam(f"au{sd}", A, E, 0.74, 0.82, "g", f"ArmUpper{sd}", up=(1, 0, 0), extend=0.3)
        d.beam(f"al{sd}", E, H, 0.66, 0.72, "g", f"ArmLower{sd}", extend=0.3)
        blade(d, f"af{sd}", vadd(E, (0.1, 0, 0)), vadd(E, (-0.75, 0.1 * s, 0.25)), 0.5, (0, 1, 0), 0.25, "bd", f"ArmLower{sd}")
        d.box(f"pa{sd}", (0.62, 0.78, 0.4), vadd(H, (0.2, 0, -0.12)), "gd", f"Paw{sd}", rot=pitch(40))
        for i in range(3):
            y = (i - 1) * 0.27
            b0, b1 = vadd(H, (0.38, y, -0.18)), vadd(H, (0.72, y * 1.35, -0.42))
            d.beam(f"pf{sd}{i}", b0, b1, 0.22, 0.24, "gd", f"Paw{sd}", extend=0.1)
            quill(d, f"pk{sd}{i}", b1, (0.12, y * 0.3, -1), 0.72, 0.26, "am", f"Paw{sd}")
    # starke Schenkel
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.55, 0.85, 2.5), (-0.5, 1.1, 1.45), (-0.15, 1.15, 0.19), 1.2, dark="gd", nail="am", claw=0.34, foot=1.15)
    # Kristallkeule am Schwanz
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    for i, (o, L) in enumerate((((0, 0, 0), 1.5), ((0, 0.9, 0), 0.95), ((0, -0.9, 0), 0.95), ((0.4, 0, 0.9), 0.95))):
        quill(d, f"tk{i}", vsub(e, vmul(v, 0.1)), vadd(v, o), L, 0.42, "am" if i == 0 else "bd", S[0]["j"])
    return finish(d, never=("w", "g", "pk", "pa", "pf", "lto", "lfo", "lfe", "lsh", "rk", "t", "hho", "sb", "hsn"))
