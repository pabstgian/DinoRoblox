"""Dreadflare – Limited, Secret, Grösse 9. Schwarz-violetter Langhals-Drache aus blauem Feuer.

Erkennungsmerkmal: blaues Feuer als hohe Mähne den ganzen langen Schwanenhals hinab, als Schwanzflamme und in den Schwingen, die ab dem
Handgelenk in einzelne Flammenzungen geteilt sind. Schreitet auf zwei starken Beinen, Kopf drohend gesenkt, gewundene Dämonenhörner.
Gelenke zusätzlich: Wing/WingTip, Neck..Neck4, Tail1..3, TailFlame.
"""
from dragons._bausteine import *

PAL = palette(
    (0.27, 0.18, 0.41),            # g   Schwarzviolett
    light=(0.47, 0.30, 0.74),      # gl  Violett
    dark=(0.17, 0.11, 0.29),       # gd  tiefes Violett
    darker=(0.09, 0.07, 0.15),     # gdd Schwarz
    belly=(0.62, 0.95, 1.0),       # b   heisser Flammenkern (leuchtet)
    belly_dark=(0.10, 0.36, 1.0),  # bd  blaues Feuer (leuchtet)
    mouth=(0.55, 0.42, 0.98),
    eye=(0.16, 0.72, 1.0),         # am  Flammenblau hell (leuchtet)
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


def flamme(d, name, p, q, z, th, j, roles=("bd", "am"), bauch=0.3, kern=0.62):
    """Geschwungene Flammenzunge von der Wurzel p-q zur Spitze z: Bauch auf der q-Seite (1-2 Dreiecke), innen heller Kern."""
    m = vlerp(p, q, 0.5)
    v = vsub(z, m)
    if bauch:
        k = vadd(vadd(q, vmul(v, 0.36)), vmul(norm(vsub(q, p)), bauch))
        tri(d, f"{name}a", p, q, k, th, roles[0], j)
        tri(d, f"{name}b", p, k, z, th, roles[0], j)
    else:
        tri(d, f"{name}a", p, q, z, th, roles[0], j)
    if len(roles) > 1:
        tri(d, f"{name}k", vlerp(p, q, 0.24), vlerp(p, q, 0.84), vadd(m, vmul(v, kern)), th * 1.8, roles[1], j, lod=LOD_DETAIL)


def build():
    d = Dino("Dreadflare", PAL, "Avian", 0.37)
    Q = [(-7.6, 0, 3.0, 0.3, 0.3), (-6.3, 0, 1.9, 0.45, 0.45), (-4.6, 0, 1.7, 0.66, 0.68), (-3.0, 0, 2.5, 0.92, 0.96), (-1.7, 0, 3.3, 1.3, 1.4),
         (-0.4, 0, 3.7, 1.1, 1.12), (0.9, 0, 4.4, 1.55, 1.75), (2.2, 0, 5.4, 1.05, 1.15), (2.8, 0, 6.7, 0.82, 0.9), (2.8, 0, 8.1, 0.72, 0.78), (3.4, 0, 9.2, 0.66, 0.72), (4.5, 0, 9.3, 0.62, 0.66)]
    S = leib(d, Q, 13, 4, 7, tails=3, necks=4, ring=None, belly="gl", fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su4"))
    # Feuermähne am Hals, Rückenkamm, alles lodert nach hinten oben
    for i, q in enumerate(S):
        if i < 4:
            continue
        neck = q["j"].startswith("Neck")
        L, w = (2.9, 1.5) if neck else (1.35, 1.0)
        h = q["h"] * 0.3
        a, b = q["at"](w / 2, 0, h), q["at"](-w / 2, 0, h)
        z = vadd(q["at"](0, 0, h), vadd(vmul(q["z"], L * 0.72), vadd(vmul(q["x"], -0.35 * L), (-0.2 * L, 0, 0.35 * L if neck else 0))))
        flamme(d, f"fm{i}", a, b, z, 0.2, q["j"], roles=("bd", "am") if neck else ("bd",) if i % 2 else ("am",), bauch=0.35 if neck else 0)
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.3)), pitch(-20), 1.5, parent=S[-1]["j"], jaw_open=20, skull=(0.98, 0.84, 0.6), snout=(1.15, 0.52, 0.34),
              bridge=0.75, taper=0.7, nose="bump", brow=26, eye=1.15, upper=2, lower=2, tooth=0.15, fang=1.5, top="gl", lip="gl", under="gl", cheek=False)
    d.remove(lambda p: p.name in ("hbrt", "hroof"))
    for sd, s in SIDES:                                          # gewundene Hörner: zur Seite, zurück, hoch
        H = smooth([k.p(q) for q in ((-0.1, 0.3 * s, 0.45), (-0.5, 0.95 * s, 0.55), (-1.25, 1.1 * s, 0.75), (-1.6, 0.85 * s, 1.5), (-1.35, 0.8 * s, 2.2))], 5)
        tube(d, f"ho{sd}", H[:5], [(0.42, 0.42), (0.36, 0.36), (0.29, 0.29), (0.22, 0.22)], "gdd", "Head", role2="gl")
        d.spike(f"hs{sd}", 0.2, 0.75, H[4], vsub(H[5], H[4]), "am", "Head")
    # geteilte Flammenschwingen
    Sh, E, W, R = (0.8, 0.7, 5.0), (-0.5, 2.0, 6.3), (-0.1, 3.5, 7.4), (-1.5, 0.5, 3.8)
    F = [(-0.8, 6.0, 11.4), (-2.0, 8.6, 10.2), (-3.2, 9.6, 7.9), (-4.0, 8.8, 5.6), (-4.2, 6.6, 4.1)]
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        S_, E_, W_, R_ = (mirror(p, s) for p in (Sh, E, W, R))
        T = [mirror(p, s) for p in F]
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wu{sd}", S_, E_, 0.5, 0.5, "g", jw, extend=0.3)
        d.beam(f"wv{sd}", E_, W_, 0.42, 0.42, "g", jw, extend=0.3)
        d.box(f"wk{sd}", (0.62,) * 3, W_, "b", jt, rot=rot(roll(45), pitch(35)))
        K = [vlerp(W_, T[0], 0.5)] + [vlerp(W_, vlerp(T[i], T[i + 1], 0.5), 0.52) for i in range(4)] + [vlerp(W_, T[4], 0.5)]
        K[0], K[5] = vadd(K[0], (0.2, -0.75 * s, 0.1)), vadd(K[5], (0, -0.5 * s, -0.4))
        for i in range(5):
            p, q = K[i], K[i + 1]
            tri(d, f"wm{sd}{i}", W_, p, q, 0.12, "g" if i % 2 == 0 else "gd", jt)                   # dunkle Flughaut
            z = vadd(vlerp(W_, T[i], 1.02), (-0.4, 0.2 * s, 1.5 - 0.15 * i))                         # Spitze lodert hoch
            flamme(d, f"wf{sd}{i}", p, q, z, 0.18, jt, bauch=0.35)
            d.beam(f"wj{sd}{i}", W_, q, 0.2, 0.2, "gl", jt)
        d.beam(f"wj{sd}5", W_, K[0], 0.24, 0.24, "gl", jt)
        e = K[5]
        tri(d, f"wx{sd}", W_, e, E_, 0.12, "gd", jw)
        tri(d, f"wy{sd}", E_, e, R_, 0.12, "g", jw)
        tri(d, f"wz{sd}", E_, R_, S_, 0.12, "gd", jw)
        a = vlerp(e, R_, 0.55)                                    # Feuer am inneren Flügelrand
        flamme(d, f"wi{sd}", e, a, vadd(e, (-2.2, 0.9 * s, -0.6)), 0.18, jw, roles=("am",), bauch=0)
    # kräftige Laufbeine
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.0, 0.8, 3.5), (-1.0 + 0.5 * s, 1.0, 2.0), (-1.0 + 1.1 * s, 1.0, 0.2), 1.3, dark="gd", nail="am", claw=0.4, foot=1.15, toes=2)
    # Schwanzflamme
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    d.joint("TailFlame", S[0]["j"], e)
    u = cross((0, 1, 0), v)                                       # quer zur Schwanzachse, in der Bildebene
    for i, (sg, L, w) in enumerate(((-0.15, 4.0, 1.5), (0.55, 2.9, 1.1), (-0.75, 2.7, 1.1))):
        o = norm(vadd(v, vmul(u, sg)))
        x = norm(cross((0, 1, 0), o))
        c = vadd(e, vmul(v, -0.15))
        flamme(d, f"tf{i}", vadd(c, vmul(x, -w / 2)), vadd(c, vmul(x, w / 2)), vadd(vadd(c, vmul(o, L)), (0, 0, 0.5)), 0.2 + 0.05 * i, "TailFlame",
               roles=("bd", "b") if i == 0 else ("bd", "am"), bauch=0.3 if i == 0 else 0)
    return finish(d, neon=("am", "b", "bd"), first=("lcl", "su", "hut", "hlt"), never=("wu", "wv", "lth", "ltk", "lsh", "lfe", "lfo", "hsk", "hso", "hey", "wj", "wk", "fm", "wm", "wf", "ho", "tf", "hsn", "sb"))
