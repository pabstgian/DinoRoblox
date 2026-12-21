"""Argusar – Limited, Secret, Grösse 9. Schwarzer Prunkdrache mit goldenem Augenfächer am Schwanzende.

Erkennungsmerkmal: der lange Drachenschwanz steigt hinter dem Rücken auf und öffnet an seinem Ende einen riesigen Fächer aus
neun Prachtfedern, jede mit rubinrot leuchtendem Auge in goldener Raute. Dazu zwei echte schwarze Flughautflügel mit goldenen Fingern ab
der Schulter, stolzer Stand auf vier Beinen, lange goldene Säbelhörner.
Gelenke zusätzlich: TailFan (ganzer Fächer), Wing/WingTip, Neck..Neck3, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.21, 0.18, 0.25),            # g   Samtschwarz
    light=(0.82, 0.07, 0.17),      # gl  Rubinrot
    dark=(1.0, 0.74, 0.18),        # gd  Gold
    darker=(0.10, 0.08, 0.13),     # gdd Tiefschwarz
    belly=(1.0, 0.86, 0.46),       # b   helles Gold
    belly_dark=(0.52, 0.05, 0.14), # bd  dunkles Rubin
    mouth=(0.92, 0.34, 0.40), teeth=(1.0, 0.95, 0.82),
    eye=(1.0, 0.16, 0.26),         # am  leuchtender Rubin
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


def build():
    d = Dino("Argusar", PAL, "Sauropod", 0.42)
    Q = [(-6.7, 0, 6.6, 0.4, 0.4), (-7.0, 0, 5.0, 0.48, 0.48), (-6.3, 0, 3.4, 0.58, 0.58), (-4.7, 0, 2.5, 0.72, 0.74), (-3.0, 0, 2.7, 0.95, 0.98), (-1.7, 0, 3.2, 1.25, 1.35),
         (-0.4, 0, 3.4, 1.1, 1.15), (0.9, 0, 3.9, 1.55, 1.75), (1.9, 0, 4.7, 1.05, 1.15), (2.1, 0, 5.9, 0.76, 0.84), (2.3, 0, 7.0, 0.66, 0.72), (3.1, 0, 7.7, 0.62, 0.66)]
    S = leib(d, Q, 13, 5, 8, tails=4, necks=3, ring=None, fin="gd", fin_h=0.55, fin_every=2)
    k = dhead(d, vadd(Q[-1][:3], (0.0, 0, -0.2)), pitch(-6), 1.4, parent=S[-1]["j"], jaw_open=14, skull=(0.94, 0.82, 0.62), snout=(1.15, 0.5, 0.32),
              bridge=0.65, taper=0.7, nose="bump", brow=18, eye=1.15, upper=3, lower=2, fang=1.2, top="gd", lip="gd", under="b", cheek=False)
    for sd, s in SIDES:                                          # Säbelhörner: weit nach hinten, Spitze hoch
        k.horn(f"ho{sd}", (-0.12, s * 0.27, 0.55), (-0.9, s * 0.35, 0.3), 2.3, 0.26, 4, 17, (0, 1, 0), "gd", "b")
        k.blade(f"oh{sd}", (-0.15, s * 0.36, 0.3), (-1.0, s * 0.85, 0.1), 0.42, (0.4, 0, 1), 0.1, "gl")
    # Flughautflügel mit goldenen Fingern
    W = (0.6, 3.2, 6.6)
    tips = [(-0.2, 7.8, 8.4), (-1.7, 8.8, 6.4), (-3.2, 7.8, 4.5), (-3.9, 5.4, 3.3)]
    bat_wing(d, (1.0, 0.7, 4.6), (0.3, 1.8, 5.9), W, tips, (-1.2, 0.5, 3.4), bone=0.32, sag=0.22, inner_sag=0.24, th=0.08, membrane="gdd", membrane2="g",
             bone_role="gd", finger_role="gd", claw="b")
    for p in d.parts:                                            # rubinrotes Futter innen an der Schulter
        if p.name.startswith(("wmd", "wme")):
            p.role = "bd"
    # vier kräftige Beine mit goldenen Krallen
    drake_legs4(d, -1.6, 1.0, 0.72, 3.0, w=1.15, wf=1.0, dark="gdd", nail="gd", claw=0.34, toes=2, scale="gl")
    for sd, s in SIDES:                                          # goldene Armreife
        d.box(f"ar{sd}", (0.78, 0.8, 0.3), (0.82, 0.82 * s, 0.95), "gd", f"FrontLower{sd}")
    gem(d, "bj", (1.75, 0, 3.55), (0.5, 0, 1), (1, 0, -0.55), 0.95, 0.3, "gd")       # Brustjuwel
    gem(d, "bk", (1.8, 0, 3.52), (0.5, 0, 1), (1, 0, -0.55), 0.58, 0.34, "am")
    # Augenfächer
    e = Q[0][:3]
    d.joint("TailFan", S[0]["j"], e)
    N = 9
    for i in range(N):
        a = math.radians(90 + (i - (N - 1) / 2) * 25)
        def q(r, da=0.0, a=a):
            w = a + math.radians(da)
            return vadd(e, vmul(norm((-0.5, math.cos(w), math.sin(w))), r))
        L = 5.0 if i % 2 == 0 else 4.5
        v = norm(vsub(q(1), e))
        n = norm(cross(vsub(q(1, 5), q(1, -5)), v))
        tri(d, f"tf{i}", q(0.0), q(L * 0.99, 12.8), q(L * 0.99, -12.8), 0.1 + 0.05 * (i % 2), "gl" if i % 2 else "gdd", "TailFan")
        plate(d, f"tk{i}", q(0.2), q(L * 0.85), 0.2, 0.2, n, "gd", "TailFan")
        for m, (f, r) in enumerate(((1.0, "gd"), (0.76, "gdd"), (0.48, "am"))):
            gem(d, f"ta{i}{m}", q(L), v, n, 1.75 * f, 0.14 + 0.09 * m, r, "TailFan")
    gem(d, "tn", vadd(e, (0, 0, 0.1)), (0, 0, 1), (1, 0, 0), 1.2, 0.6, "gd", "TailFan")
    return finish(d, never=("tf", "ta", "wf", "wm", "hho", "hsn", "sb"))
