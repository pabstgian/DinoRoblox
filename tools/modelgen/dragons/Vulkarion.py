"""Vulkarion – Feuer-Insel, Legendary, Grösse 8. Klassischer Riesendrache, aus dessen Rücken ein Vulkan ragt.

Erkennungsmerkmal: hoher, schroffer schwarzer Vulkankegel mit Aschekappe, Rauchsäule und Lavabächen, dunkelroter Körper auf vier
Säulenbeinen, weit gespannte Flügel mit Glutadern. Gelenke: Neck, Neck2, Tail1..4, Wing/WingTip, Smoke.
"""
from dragons._bausteine import *

PAL = palette(
    (0.64, 0.12, 0.11),            # g   Dunkelrot
    light=(0.95, 0.32, 0.12),      # gl  Flughaut Glutrot
    dark=(0.28, 0.24, 0.28),       # gd  Vulkangestein
    darker=(0.16, 0.14, 0.17),     # gdd
    belly=(0.98, 0.72, 0.40),      # b   Bauchplatten
    belly_dark=(0.80, 0.78, 0.80), # bd  Asche, Rauch
    mouth=(0.95, 0.42, 0.34),
    eye=(1.0, 0.62, 0.08),         # am  Lava
)


def trap(d, name, C0, C1, w0, w1, nrm, th, role, j="Body"):
    """Trapez (unten w0, oben w1 schmaler) aus Quader und zwei Keilen."""
    z = norm(vsub(C1, C0))
    H = vlen(vsub(C1, C0))
    t = norm(cross(nrm, z))
    c = vlerp(C0, C1, 0.5)
    d.add(name + "m", "box", (w1, th, H), c, cols(t, cross(z, t), z), role, j)
    e = (w0 - w1) / 2
    for n, x in (("p", t), ("q", vmul(t, -1))):
        d.add(name + n, "wedge", (e, th, H), vadd(c, vmul(x, w1 / 2 + e / 2)), cols(x, cross(z, x), z), role, j)


def build():
    d = Dino("Vulkarion", PAL, "Sauropod", 0.84)
    d.joint("Body", "Root", (-0.2, 0, 2.9))
    d.box("bo", (3.9, 2.2, 1.7), (-0.2, 0, 2.85), "g")
    d.box("bo2", (3.2, 2.6, 1.25), (-0.2, 0, 2.8), "g")
    d.box("br", (0.9, 1.8, 1.6), (1.85, 0, 2.95), "g", rot=pitch(20))
    for i in range(4):
        d.box(f"bu{i}", (0.76, 1.6, 0.2), (1.25 - 0.9 * i, 0, 1.96), "b")
    # Vulkan: sechsseitiger schroffer Kegel in zwei Stufen
    X, top = -0.45, 6.7
    tg = math.tan(math.radians(30))
    d.box("ks1", (2.2, 1.9, 1.3), (X, 0, 3.9), "gdd"), d.box("ks2", (1.0, 1.0, 1.4), (X, 0, 5.2), "gdd")
    for i in range(6):
        a = math.radians(60 * i + 30)
        n = (math.cos(a), math.sin(a), 0)
        t = (-n[1], n[0], 0)

        def o(r, z):
            return X + n[0] * r, n[1] * r, z
        for m, (r0, z0, r1, z1) in enumerate(((1.75, 3.3, 1.12, 4.85), (1.08, 4.75, 0.6, top))):
            nr = norm(cross(t, vsub(o(r1, z1), o(r0, z0))))
            trap(d, f"v{m}{i}", o(r0, z0), o(r1, z1), 2 * r0 * tg, 2 * r1 * tg, nr, 0.26, "gd" if (i + m) % 2 else "gdd")
            if m == 1:                                                     # Aschekappe
                plate(d, f"ak{i}", vadd(o(r1, z1 + 0.04), vmul(nr, 0.08)),
                      vadd(vlerp(o(r1, z1), o(r0, z0), 0.24 + 0.14 * (i % 3)), vmul(nr, 0.08)), 0.62, 0.2, nr, "bd")
            if i in (0, 2, 5):                                             # Lavabäche über beide Stufen
                a0 = vlerp(o(r1, z1), o(r0, z0), -0.03)
                a1 = vlerp(o(r1, z1), o(r0, z0), 1.0 if m == 1 else (0.95, 0, 0.7, 0.85, 0, 0.65)[i])
                plate(d, f"lb{m}{i}", vadd(a0, vmul(nr, 0.17)), vadd(a1, vmul(nr, 0.17)), 0.26 if m else 0.4, 0.16, nr, "am")
        d.spike(f"kz{i}", 0.42, 0.5 + 0.18 * (i % 2), o(0.56, top - 0.12), vadd(vmul(n, 0.3), (0, 0, 1)), "gdd")
    d.box("la", (0.86, 0.86, 0.3), (X, 0, top), "am", rot=yaw(30))
    d.joint("Smoke", "Body", (X, 0, top + 0.1))
    for i, (x, y, z, w) in enumerate(((-0.05, 0, 0.42, 0.72), (-0.35, 0.15, 0.95, 0.95), (-0.85, -0.1, 1.55, 1.15),
                                      (-1.55, 0.1, 1.95, 0.85), (-0.35, -0.42, 1.3, 0.62))):
        d.box(f"ra{i}", (w, w, w * 0.85), (X + x, y, top + z), "bd", "Smoke", rot=rot(yaw(20 + 35 * i), pitch(12 * (i % 3))))
    drake_legs4(d, -1.55, 1.2, 0.98, 2.6, 1.12, knee=0.08, toes=3, claw=0.2, wf=1.08)
    for sd, s in SIDES:                                                    # glühende Risse an Beinen und Flanke
        for i, (x, y, z, a) in enumerate(((1.2, 1.55, 2.2, 60), (-1.5, 1.58, 2.3, -55))):
            d.box(f"ri{sd}{i}", (0.8, 0.14, 0.15), (x, y * s, z), "am", rot=pitch(a))
    # Flügel weit gespannt, Glutadern neben den Fingern
    W, tips = (0.6, 3.7, 6.3), [(-0.6, 7.0, 7.6), (-1.7, 6.7, 5.3), (-2.2, 4.8, 3.6)]
    bat_wing(d, (0.9, 1.0, 3.6), (0.2, 2.3, 5.2), W, tips, (-0.9, 1.2, 3.1), bone=0.3, th=0.11, sag=0.24, bone_role="gd",
             finger_role="gdd", claw="bd")
    for sd, s in SIDES:
        for i, t in enumerate(tips[:2]):
            a, b = mirror(W, s), mirror(t, s)
            d.beam(f"ga{sd}{i}", vlerp(a, b, 0.15), vlerp(a, b, 0.72), 0.12, 0.3, "am", f"WingTip{sd}")
    # Hals
    N = [(1.9, 0, 3.2), (2.75, 0, 3.85), (3.35, 0, 4.7), (3.85, 0, 5.35)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, (w, j) in enumerate(((1.4, "Neck"), (1.18, "Neck2"), (1.02, "Neck2"))):
        x = norm(vsub(N[i + 1], N[i]))
        z = norm(cross(x, (0, 1, 0)))
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", j, up=z, extend=0.35)
        d.beam(f"nu{i}", vadd(vlerp(N[i], N[i + 1], 0.08), vmul(z, -w * 0.5)), vadd(vlerp(N[i], N[i + 1], 0.92), vmul(z, -w * 0.5)),
               w * 0.7, 0.16, "b", j, up=z)
        m = vadd(vlerp(N[i], N[i + 1], 0.5), vmul(z, w * 0.42))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(z, 0.75), vmul(x, -0.45))), 0.72, (0, 1, 0), 0.36, "gdd", j)
    k = dhead(d, (4.0, 0, 5.2), pitch(-8), 1.6, parent="Neck2", jaw_open=22, skull=(0.95, 0.98, 0.7), snout=(0.95, 0.7, 0.4),
              bridge=0.65, taper=0.84, nose="bump", brow=20, eye=1.0, eye_z=0.58, upper=3, lower=2, tooth=0.15, fang=1.2, top="gd", cheek=False)
    k.horn("nh", (k.a["xe"] - 0.2, 0, 0.46), (-0.1, 0, 1), 0.5, 0.24, 1, role="gdd", tip_role="bd")
    for sd, s in SIDES:                                                    # grosse Hörner: hinaus, dann nach oben
        k.horn(f"ho{sd}", (-0.12, s * 0.36, 0.6), (-0.8, s * 0.6, 0.45), 1.75, 0.34, 3, 26, (0, 1, 0), "gdd", "bd", 0.5)
        k.horn(f"hk{sd}", (-0.2, s * 0.46, 0.3), (-0.85, s * 0.6, 0.0), 0.75, 0.24, 1, role="gdd", tip_role="bd")
    # Schwanz mit Lavabrocken am Ende
    T = smooth([(-1.9, 0, 2.8), (-3.2, 0.1, 2.1), (-4.6, 0.4, 1.4), (-6.0, 0.9, 1.5)], 5)
    par = "Body"
    for i, w in enumerate((1.35, 1.1, 0.88, 0.68, 0.5)):
        if i < 4:
            d.joint(f"Tail{i + 1}", par, T[i])
            par = f"Tail{i + 1}"
        d.beam(f"ta{i}", T[i], T[i + 1], w, w * 0.94, "g", par, extend=0.3)
        m = vlerp(T[i], T[i + 1], 0.5)
        blade(d, f"tz{i}", vadd(m, (0, 0, w * 0.4)), vadd(m, (-0.4, 0, w * 0.45 + 0.55)), 0.62, (0, 1, 0), 0.3, "gdd", par)
    e = T[5]
    d.box("kb", (0.95, 0.95, 0.9), e, "am", par, rot=yaw(20))
    d.box("kc", (0.8, 1.12, 0.66), vadd(e, (0, 0, 0.12)), "gd", par, rot=yaw(20))
    d.box("kd", (1.12, 0.6, 0.6), vadd(e, (0, 0, -0.1)), "gdd", par, rot=yaw(20))
    for i, v in enumerate(((-1, 0.3, 0.2), (-0.2, 1, 0.3), (0.1, -1, 0.3))):
        d.spike(f"ke{i}", 0.4, 0.55, vadd(e, vmul(v, 0.42)), v, "gdd", par)
    return finish(d, never=("ra", "lb", "kz"))
