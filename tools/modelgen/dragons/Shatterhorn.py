"""Shatterhorn – Kristall-Insel, Legendary, Grösse 7. Bulliger Vierbeiner-Drache mit einem gigantischen Kristallhorn.

Erkennungsmerkmal: das riesige Horn, das zwischen den Augen nach vorne oben wächst, dazu leuchtende Risse in den
runden Schulter- und Hüftplatten. Tiefe Brust, schmale Taille, abgewinkelte Beine, breite Schwingen. Langer Drachenschwanz mit Splitterkeule. Gelenke: Horn (am Kopf), Wing/WingTip, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.44, 0.58, 0.90),            # g   Stahlblau
    light=(0.74, 0.84, 1.0),      # gl  Silberblau (Platten)
    dark=(0.30, 0.38, 0.72),       # gd  Schieferblau
    darker=(0.14, 0.16, 0.36),     # gdd Nachtblau
    belly=(0.97, 0.80, 0.93),      # b   blasser Rosenquarz
    belly_dark=(0.93, 0.36, 0.62), # bd  Rosenquarz kräftig
    mouth=(0.90, 0.42, 0.55),
    eye=(1.0, 0.42, 0.72),         # am  Glutrosa (Risse)
)


def shard(d, name, a, v, L, w, role, tip_role, j, cut=0.5, spin=45.0, mat=None):
    """Spitzer Kristall: Säule + Spitze über einer Kante."""
    u, R0 = norm(v), mmul(rot_to_dir(v), yaw(spin))
    s = L * (1 - cut)
    d.add(name + "s", "box", (w, w, s), vadd(a, vmul(u, s / 2)), R0, role, j)
    d.add(name + "p", "pyramid", (w, w, L * cut), vadd(vadd(a, mvec(R0, (w / 2, -w / 2, 0))), vmul(u, s + L * cut / 2 - 0.005)),
          R0, tip_role, j)


def crack(d, name, pts, w, nrm, j):
    """Leuchtender Riss: Zickzack aus flachen Streifen."""
    for i in range(len(pts) - 1):
        plate(d, f"{name}{i}", pts[i], pts[i + 1], w * (1 - 0.15 * i), 0.08, nrm, "am", j)


def build():
    d = Dino("Shatterhorn", PAL, "Ceratopsian", 0.68)
    d.joint("Body", "Root", (-0.4, 0, 2.1))
    # durchgehender Rumpf: starke Hüfte, Taille, tiefe Brust mit Schulterbuckel
    torso(d, [(-2.0, 0, 2.45), (-0.8, 0, 2.4), (0.75, 0, 2.7), (1.9, 0, 3.15)], [(1.55, 1.55), (1.35, 1.25), (1.95, 2.0), (1.5, 1.5)], n=5)
    d.remove(lambda p: p.name in ("tb3", "tb4"))
    V = [(0.45, 0, 1.58), (1.45, 0, 1.78), (2.3, 0, 2.3), (2.85, 0, 2.95), (3.2, 0, 3.6)]     # überlappende Brustplatten bis zur Kehle
    for i, w in enumerate((1.2, 1.3, 1.12, 0.94)):
        up = norm(cross(vsub(V[i + 1], V[i]), (0, 1, 0)))
        d.beam(f"br{i}", vadd(V[i], vmul(up, 0.0)), vadd(V[i + 1], vmul(up, 0.1)), w, 0.42, "b" if i % 2 == 0 else "gl", "Body" if i < 2 else "Neck", up=up, extend=0.12)
    d.box("bk", (1.5, 1.25, 0.5), (0.5, 0, 3.72), "gd", rot=pitch(-16))
    # Panzerplatten: Sattel, Hüfte, Schulter
    for i, (x, z, L, w, a) in enumerate(((-1.75, 3.3, 1.2, 1.25, 4), (-0.65, 3.24, 1.1, 1.2, -8), (0.45, 3.98, 1.15, 1.15, -16))):
        d.box(f"pt{i}", (L, w, 0.22), (x, 0, z), "gl", rot=pitch(a))
        d.box(f"pr{i}", (L * 0.2, w * 1.06, 0.27), (x - L * 0.42, 0, z - 0.02 + 0.42 * L * math.sin(math.radians(a))), "gdd", rot=pitch(a))
    # runde Schulterplatten (Achteck aus zwei Quadern) mit leuchtendem Riss
    for sd, s in SIDES:
        for n, (x, y, z, q, j) in enumerate(((0.8, 1.32, 3.0, 1.2, "Body"),)):
            for m in range(2):
                d.box(f"p{'sf'[n]}{sd}{m}", (q, 0.2 - 0.03 * m, q), (x, y * s, z), "gl", j, rot=mmul(roll(-7 * s), pitch(45 * m)))
            c = (y + 0.13) * s
            crack(d, f"r{'ac'[n]}{sd}", [(x + 0.4 * q, c, z + 0.42 * q), (x + 0.02, c, z + 0.16 * q), (x + 0.16 * q, c, z - 0.12 * q), (x - 0.34 * q, c, z - 0.42 * q)],
                  0.15, (0, s, 0.1), j)
    # Kristallsplitter auf Buckel und Rücken
    for i, (x, y, z, v, L, w) in enumerate(((0.55, 0, 4.0, (-0.45, 0, 1), 1.25, 0.42), (0.75, 0.42, 3.85, (-0.15, 0.4, 1), 0.85, 0.32),
                                            (0.75, -0.42, 3.85, (-0.15, -0.4, 1), 0.85, 0.32), (-0.6, 0, 3.25, (-0.45, 0, 1), 0.95, 0.36),
                                            (-1.75, 0, 3.3, (-0.6, 0, 1), 0.8, 0.32))):
        shard(d, f"kr{i}", (x, y, z), v, L, w, "bd" if i % 2 == 0 else "b", "b" if i % 2 == 0 else "bd", "Body")
    # kräftiger Hals steigt an, Drachenkopf mit langer Schnauze
    N = [(1.65, 0, 3.05), (2.35, 0, 3.6), (2.95, 0, 4.25)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    d.beam("ne0", (1.4, 0, 2.95), N[1], 1.3, 1.4, "g", "Neck", extend=0.35)
    d.beam("ne1", N[1], N[2], 1.1, 1.2, "g", "Neck2", extend=0.35)
    for i, t in enumerate((0.35, 1.0, 1.6)):
        q = vlerp(N[int(min(t, 1))], N[int(min(t, 1)) + 1], t - int(min(t, 1)))
        shard(d, f"kn{i}", vadd(q, (-0.25, 0, 0.35)), (-0.75, 0, 1), 1.0 - 0.12 * i, 0.36, "b" if i % 2 else "bd", "bd" if i % 2 else "b", "Neck" if t < 1 else "Neck2")
    k = dhead(d, (3.2, 0, 4.0), pitch(-10), 1.35, parent="Neck2", jaw_open=14, skull=(1.0, 0.95, 0.74), snout=(1.15, 0.66, 0.42),
              bridge=0.55, taper=0.85, nose="bump", brow=24, eye=1.0, eye_x=0.32, eye_z=0.52, upper=5, lower=3, tooth=0.13, fang=1.6,
              jaw=(0.94, 0.22), lip="gl")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.2, s * 0.4, 0.5), (-1, s * 0.55, 0.25), 1.15, 0.24, 3, 14, (0, -1, 0), role="b", tip_role="bd")
        k.blade(f"oh{sd}", (-0.15, s * 0.45, 0.2), (-0.75, s * 0.95, 0.1), 0.4, (0.3, 0, 1), 0.12, "gd")
        k.blade(f"kz{sd}", (0.3, s * 0.36, -0.15), (0.0, s * 0.62, -0.62), 0.3, (0, 1, 0), 0.1, "bd", jaw=True)
    # Das Horn: Stücke werden dünner und biegen sich nach oben
    base = k.p((0.5, 0, 0.62))
    d.joint("Horn", "Head", base)
    H = smooth([base, vadd(base, (0.8, 0, 0.7)), vadd(base, (1.55, 0, 1.75)), vadd(base, (1.95, 0, 3.2))], 4)
    for i, w in enumerate((0.6, 0.5, 0.4)):
        v = norm(vsub(H[i + 1], H[i]))
        R0 = mmul(rot_to_dir(v), yaw(45))
        L = vlen(vsub(H[i + 1], H[i]))
        d.add(f"hr{i}", "box", (w, w, L + 0.2), vlerp(H[i], H[i + 1], 0.5), R0, "bd" if i % 2 == 0 else "b", "Horn")
        d.add(f"hg{i}", "box", (w * 1.06, w * 1.06, 0.12), H[i + 1], R0, "am", "Horn")
    v = norm(vsub(H[4], H[3]))
    w = 0.36
    R0 = mmul(rot_to_dir(v), yaw(45))
    d.add("hs", "pyramid", (w, w, 1.7), vadd(vadd(H[3], mvec(R0, (w / 2, -w / 2, 0))), vmul(v, 0.82)), R0, "am", "Horn")
    d.box("hb", (0.7, 0.75, 0.32), vadd(base, (0.02, 0, 0.0)), "gdd", "Horn", rot=pitch(50))
    for i, (y, x, L) in enumerate(((0.4, 0.3, 0.95), (-0.4, 0.3, 0.95), (0.25, -0.35, 0.8), (-0.25, -0.35, 0.8))):
        shard(d, f"hk{i}", vadd(base, (x * 0.6, y * 0.6, 0.1)), (0.6 + x, y * 1.3, 0.9), L, 0.26, "b" if i < 2 else "bd", "am", "Horn")
    # kräftige, abgewinkelte Drachenbeine
    for sd, s in SIDES:                                         # Anlauf: Beine im Schritt
        drake_leg(d, sd, s, (-1.7, 0.82, 2.3), (-1.65 + 0.15 * s, 0.98, 1.3), (-1.8 + 0.3 * s, 1.02, 0.17), 1.08, claw=0.26)
        drake_leg(d, sd, s, (0.9, 0.95, 2.4), (0.95 - 0.12 * s, 1.08, 1.35), (1.2 - 0.3 * s, 1.12, 0.17), 1.05, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v", claw=0.26,
                  front=True, bend=1.3)
    # schwere, breite Schwingen hinter der Schulter, nach hinten gezogen
    bat_wing(d, (0.35, 0.85, 3.5), (-0.6, 2.1, 5.3), (-0.4, 3.4, 6.4), [(-1.4, 6.6, 6.6), (-3.1, 6.1, 4.8), (-3.8, 4.4, 3.5), (-3.2, 2.6, 2.9)],
             (-1.9, 0.65, 3.0), bone=0.27, membrane="b", membrane2="bd", bone_role="g", finger_role="gd", claw="am", sag=0.2, th=0.07)
    # langer Drachenschwanz mit Splitterkeule
    T = [(-2.1, 0, 2.45), (-3.2, 0, 1.95), (-4.3, 0, 1.45), (-5.4, 0, 1.3), (-6.4, 0, 1.75)]
    for i in range(4):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[i])
        w = 1.18 - 0.23 * i
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g", f"Tail{i + 1}", extend=0.3)
        q = vlerp(T[i], T[i + 1], 0.5)
        if i < 3:
            shard(d, f"tz{i}", vadd(q, (0, 0, w * 0.35)), (-0.6, 0, 1), 0.95 - 0.15 * i, 0.34 - 0.04 * i, "bd" if i % 2 == 0 else "b", "b" if i % 2 == 0 else "bd", f"Tail{i + 1}")
    for i, (y, z) in enumerate(((0, 0.75), (0.75, 0.1), (-0.75, 0.1), (0, -0.5), (0, 0.12))):
        shard(d, f"tk{i}", T[4], (-1, y, z + 0.1), 1.6 if i == 4 else 1.05, 0.34, "bd" if i % 2 else "b", "am", "Tail4")
    return finish(d, first=("hut", "hlt", "hsh", "hli", "hch", "hhk", "rl", "vcl", "lcl"), never=("hr", "hg", "hs", "hho", "w", "kr", "tr", "ta", "tk", "ne", "hsk", "hsn"))
