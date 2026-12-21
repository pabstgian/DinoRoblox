"""Humfrost – Eis-Insel, Common, Grösse 1. Kleiner Schwirrdrache, fliegt immer auf der Stelle.

Erkennungsmerkmal: breite Eisfederflügel, steil hochgestellt wie im Flügelschlag, dazu eine kleine Eisspitze auf der Nase. Kopf rund mit
Riesenaugen, kurzer Schnauze und langen Hörnern nach hinten; Beinchen baumeln, der Schwanz schwingt nach oben aus.
"""
from dragons._bausteine import *

PAL = palette(
    (0.36, 0.70, 0.95),            # g   Eisblau
    light=(0.74, 0.92, 1.0),       # gl  Eis hell
    dark=(0.18, 0.42, 0.80),       # gd  Kobalt
    darker=(0.10, 0.20, 0.46),     # gdd Tiefblau
    belly=(0.97, 0.98, 1.0),       # b   Schnee
    belly_dark=(0.78, 0.87, 0.95),
    mouth=(0.95, 0.52, 0.66),
    eye=(0.40, 1.0, 0.95),         # am  leuchtendes Türkis
)


def kid_leg(d, sd, s, H, K, F, w, names, pre, claws=3):
    """Schlankes Babybein: dicker Schenkel, schmaler Unterschenkel, Fuss mit Krallen."""
    H, K, F = (mirror(p, s) for p in (H, K, F))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
    d.beam(f"{pre}t{sd}", vadd(H, (0, 0, w * 0.2)), K, w, w * 1.35, "g", ju, up=(1, 0, 0), extend=w * 0.25)
    d.beam(f"{pre}s{sd}", K, F, w * 0.62, w * 0.68, "g", jl, up=(1, 0, 0), extend=w * 0.25)
    d.box(f"{pre}f{sd}", (w * 1.15, w * 0.95, w * 0.36), vadd(F, (w * 0.24, 0, 0)), "gd", jf)
    for i in range(claws):
        q = (i / (claws - 1) - 0.5) * 2
        d.spike(f"{pre}k{sd}{i}", w * 0.28, w * 0.48, vadd(F, (w * 0.76, q * w * 0.3, -0.03 * w)), (1, 0.2 * q, -0.18), "w", jf)


def build():
    d = Dino("Humfrost", PAL, "Avian", 0.55)
    d.joint("Body", "Root", (-0.2, 0, 1.9))
    torso(d, [(-0.85, 0, 1.45), (-0.4, 0, 1.65), (0.2, 0, 2.1), (0.5, 0, 2.55)], [(0.72, 0.7), (0.62, 0.6), (1.02, 0.98), (0.6, 0.62)], n=4)
    # Hals und Kopf
    d.joint("Neck", "Body", (0.42, 0, 2.45))
    d.beam("ne", (0.35, 0, 2.35), (0.62, 0, 3.15), 0.56, 0.58, "g", "Neck", up=(1, 0, 0), extend=0.2)
    for i, z in enumerate((2.55, 2.82)):                       # leuchtende Kehlrauten
        gem(d, f"ke{i}", (0.74 + 0.08 * i, 0, z), (0, 0, 1), (1, 0, -0.25), 0.34 - 0.06 * i, 0.12, "am", "Neck")
    k = dhead(d, (0.75, 0, 3.1), pitch(-3), 1.05, parent="Neck", jaw_open=15, skull=(0.92, 0.92, 0.8), snout=(0.72, 0.46, 0.32),
              bridge=0.8, taper=0.7, nose="flat", brow=12, eye=1.5, eye_x=0.28, eye_z=0.48, round_eye=True, upper=3, lower=0, tooth=0.1,
              fang=1.0, jaw=(0.93, 0.15), cheek=False)
    k.add("nh", "pyramid", (0.17, 0.17, 0.46), (k.a["xe"] - 0.18, 0, 0.5), "gl", r=pitch(-14), lod=LOD_CORE)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.3, 0.68), (-1, s * 0.28, 0.42), 1.5, 0.22, 3, 14, (0, -1, 0), "gdd", "gl")
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.42), (-0.7, s * 0.95, 0.42), 0.42, (0.3, 0.2 * s, 1), 0.09, "gd")
    # Flügel: Armknochen, fünf breite überlappende Eisfedern, kurze Deckfedern
    V = ((-0.15, 0.9, 1.0), (-0.5, 1.0, 0.5), (-0.8, 0.9, 0.0), (-1.0, 0.65, -0.4), (-1.0, 0.3, -0.75))
    S0, E0, W0 = (0.2, 0.38, 2.4), (-0.12, 0.95, 3.0), (0.0, 1.55, 3.45)
    N0 = norm(cross(V[4], V[0]))
    N0 = N0 if N0[0] > 0 else vmul(N0, -1)
    for sd, s in SIDES:
        S, E, W, nr = (mirror(p, s) for p in (S0, E0, W0, N0))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, W)
        d.beam(f"wu{sd}", S, E, 0.3, 0.3, "gd", jw, extend=0.15)
        d.beam(f"wv{sd}", E, W, 0.25, 0.25, "gd", jw, extend=0.15)
        for i, v in enumerate(V):
            a = (W, W, vlerp(E, W, 0.7), vlerp(E, W, 0.25), vlerp(S, E, 0.75))[i]
            feather(d, f"wf{sd}{i}", vadd(a, vmul(nr, -0.05 * i)), mirror(v, s), nr, (2.3, 2.3, 2.1, 1.8, 1.45)[i], (0.72, 0.94, 0.94, 0.9, 0.8)[i],
                    0.08, "gl" if i % 2 == 0 else "g", "b", jt if i < 2 else jw, body=0.7)
        for i, (t, v) in enumerate(((0.9, V[1]), (0.15, V[2]))):
            a = vadd(vlerp(E, W, t), vmul(nr, 0.08))
            blade(d, f"wd{sd}{i}", a, vadd(a, vmul(norm(mirror(v, s)), 0.95)), 0.6, nr, 0.08, "gd", jw)
    # Rückenschuppen
    for i, (x, z) in enumerate(((0.05, 2.6), (-0.4, 2.15), (-0.85, 1.85))):
        blade(d, f"rz{i}", (x + 0.12, 0, z - 0.12), (x - 0.32, 0, z + 0.32), 0.38, (0, 1, 0), 0.12, "gl", "Body")
    # Schwanz schwingt aus, Eisfächer am Ende
    T = smooth([(-0.9, 0, 1.45), (-1.45, 0, 1.0), (-2.1, 0, 0.95), (-2.6, 0, 1.55)], 4)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    js = ["Tail1", "Tail1", "Tail2", "Tail2"]
    tube(d, "ta", T, [(0.56, 0.54), (0.42, 0.4), (0.3, 0.3), (0.22, 0.22)], "g", js)
    v = norm(vsub(T[4], T[3]))
    for i, y in enumerate((0, 0.7, -0.7)):
        w = norm(vadd(v, vmul((-v[2], 0, v[0]), y)))
        blade(d, f"tf{i}", vadd(T[4], vmul(v, -0.12)), vadd(T[4], vmul(w, 0.9 - 0.2 * (i > 0))), 0.36, (0, 1, 0), 0.12, "gl" if i else "bd", "Tail2")
    for sd, s in SIDES:                                        # baumelnde Flugbeine
        kid_leg(d, sd, s, (-0.6, 0.36, 1.45), (-0.2, 0.5, 0.95), (-0.6, 0.54, 0.42), 0.42, ("LegUpper", "LegLower", "Foot"), "l")
    return finish(d)
