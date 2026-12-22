"""Weihnachts-Zubehör für die 5 Limited-Drachen des Drachen-Weihnachtseis (22.12.2026, Wunsch des Nutzers).
Kein Rezept (Name beginnt mit "_").   from dragons._weihnacht import *

Eigene Farbrollen (hr rot, hw weiss, hk schwarz, hy gold, hg grün, hb Holz, c1..c5 Bonbonfarben): Zubehör, behält bei
Farbvarianten seine Farbe. Körperfarben bleiben die 11 normalen Rollen.
"""
from dragons._bausteine import *  # noqa: F401,F403
from dragons._bausteine import LOD_CORE, LOD_DETAIL, blade, cross, dot, norm, plate, smooth, tri, tube, vadd, vlen, vlerp, vmul, vsub

ZUBEHOER = dict(hr=(0.80, 0.09, 0.13), hw=(0.98, 0.98, 0.97), hk=(0.10, 0.10, 0.13), hy=(1.0, 0.78, 0.22), hg=(0.10, 0.50, 0.22),
                hb=(0.38, 0.23, 0.13), ho=(1.0, 0.50, 0.10), c1=(1.0, 0.20, 0.26), c2=(0.22, 0.86, 0.36), c3=(1.0, 0.80, 0.16),
                c4=(0.22, 0.56, 1.0), c5=(1.0, 0.40, 0.78))
BUNT = ("c1", "c2", "c3", "c4", "c5")


def zubehoer(d, *rollen):
    """Trägt nur die gebrauchten Zubehör-Farben in die Palette ein."""
    for r in rollen:
        d.palette[r] = ZUBEHOER[r]


def kugel(d, name, c, r, role, j, lod=LOD_CORE, mat=None):
    return d.add(name, "ball", (2 * r,) * 3, c, role=role, j=j, lod=lod, material=mat)


def kette(d, n, P, S, J, parent="Body", role="g", belly=None, fin=None, fin_h=0.5, fin_w=0.6, fin_th=0.14, fin_every=1, schwanz=False,
          ext=0.24):
    """Hals oder Schwanz entlang P (vom Rumpf weg): S = (Breite, Höhe) je Stück, J = Gelenk je Stück. Rollen als Text oder Liste
    (wiederholt sich, z.B. Streifen)."""
    last = parent
    def r_(x, i): return x if isinstance(x, str) else x[i % len(x)]
    for i in range(len(P) - 1):
        a, b, (w, h), j = P[i], P[i + 1], S[i], J[i]
        if j != last:
            d.joint(j, last, a)
            last = j
        u = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), vmul(u, -1) if schwanz else u))
        d.beam(f"{n}{i}", a, b, w, h, r_(role, i), j, up=vmul(f, -1), extend=ext * min(w, h))
        if belly:
            o = vmul(f, h / 2)
            d.beam(f"{n}u{i}", vadd(vlerp(a, b, 0.04), o), vadd(vlerp(a, b, 0.96), o), w * 0.66, h * 0.16 + 0.03, r_(belly, i), j, up=f)
        if fin and i % fin_every == 0:
            back = u if schwanz else vmul(u, -1)
            p = vadd(vlerp(a, b, 0.5), vmul(f, -0.42 * h))
            blade(d, f"{n}f{i}", p, vadd(p, vadd(vmul(f, -fin_h * (0.4 + 0.6 * h)), vmul(back, 0.42 * fin_h))), fin_w * (0.3 + 0.7 * h),
                  (0, 1, 0), fin_th, r_(fin, i // fin_every), j)


def schneekugel(d, name, c, r, role, j):
    """Eckige Schneekugel ohne Lücken: Würfel und drei gekreuzte Quader."""
    d.box(f"{name}w", (1.52 * r,) * 3, c, role, j)
    for i, q in enumerate(((2.0, 1.12, 1.12), (1.12, 2.0, 1.12), (1.12, 1.12, 2.0))):
        d.box(f"{name}{i}", tuple(r * t for t in q), c, role, j)


def ruecken(P, i, h, schwanz=False, t=0.5):
    """Punkt auf dem Rücken eines Hals-/Schwanzstücks (für Bonbons, Lichter)."""
    u = norm(vsub(P[i + 1], P[i]))
    f = norm(cross((0, 1, 0), vmul(u, -1) if schwanz else u))
    return vadd(vlerp(P[i], P[i + 1], t), vmul(f, -h / 2))


def fluegel(d, S, E, W, R, F, names=("Wing", "WingTip"), pre="w", arm=0.5, finger=0.22, bone="b", fbone=None, haut=("g", "g"), innen="gd",
            th=0.12, knob=None, rand=None, parent="Body", arm2=None):
    """Grosse Flughaut (links/rechts). F = Fingerspitzen von oben/vorne nach unten/hinten. haut = Rollen der Felder im Wechsel.
    rand(sd, i, Q, a, b, n, o, e, j) zeichnet zusätzlich je Feld den Rand: Q Handgelenk, a/b Fingerspitzen, n Normale, o nach aussen, e a<-b."""
    for sd, s in SIDES:
        jw, jt = f"{names[0]}{sd}", f"{names[1]}{sd}"
        S_, E_, W_, R_ = (mirror(p, s) for p in (S, E, W, R))
        F_ = [mirror(p, s) for p in F]
        d.joint(jw, parent, S_), d.joint(jt, jw, W_)
        d.beam(f"{pre}u{sd}", S_, E_, arm, arm, bone, jw, extend=0.6 * arm)
        d.beam(f"{pre}v{sd}", E_, W_, arm * 0.8, arm * 0.8, arm2 or bone, jw, extend=0.6 * arm)
        if knob:
            knob(sd, s, W_, jt)
        for i, t in enumerate(F_):
            d.beam(f"{pre}f{sd}{i}", W_, vadd(W_, vmul(vsub(t, W_), 0.97)), finger, finger, fbone or bone, jt)
        for i in range(len(F_) - 1):
            a, b = F_[i], F_[i + 1]
            tri(d, f"{pre}m{sd}{i}", W_, a, b, th, haut[i % len(haut)], jt)
            if rand:
                n = norm(cross(vsub(a, W_), vsub(b, W_)))
                n = vmul(n, s)
                rand(sd, i, W_, a, b, n, norm(vsub(vlerp(a, b, 0.5), W_)), norm(vsub(a, b)), jt)
        tri(d, f"{pre}q{sd}", W_, F_[-1], E_, th, innen, jw)
        tri(d, f"{pre}p{sd}", E_, F_[-1], R_, th, haut[(len(F_) - 1) % len(haut)], jw)
        tri(d, f"{pre}r{sd}", E_, R_, S_, th, innen, jw)


# ---------------------------------------------------------------- Zubehör
def zickzack(d, name, a, b, nrm, n, hoch, w, th, role, j, lod=LOD_CORE, mat=None):
    """Zuckerguss-Zickzack von a nach b."""
    q = norm(cross(nrm, vsub(b, a)))
    P = [vadd(vlerp(a, b, i / n), vmul(q, hoch * (0.5 if i % 2 else -0.5))) for i in range(n + 1)]
    for i in range(n):
        plate(d, f"{name}{i}", P[i], vadd(P[i + 1], vmul(norm(vsub(P[i + 1], P[i])), w * 0.4)), w, th, nrm, role, j, lod, mat)


def nikolausmuetze(k, x=0.05, z=0.66, sc=1.0, kipp=-1, stoff="hr", pelz="hw"):
    """Nikolausmütze auf dem Kopf: Pelzring, geknickter Zipfel nach hinten, Bommel."""
    k.box("mr", (0.86 * sc, 0.98 * sc, 0.24 * sc), (x, 0, z), pelz, r=pitch(6))
    P = [(x - 0.02 * sc, z + 0.05 * sc), (x - 0.10 * sc, z + 0.42 * sc), (x - 0.34 * sc, z + 0.74 * sc), (x - 0.70 * sc, z + 0.88 * sc),
         (x - 1.02 * sc, z + 0.74 * sc)]
    for i, w in enumerate((0.80, 0.62, 0.46, 0.32)):
        a, b = k.p((P[i][0], 0, P[i][1])), k.p((P[i + 1][0], 0, P[i + 1][1]))
        k.d.beam(f"hmz{i}", a, b, w * sc * k.sc, w * sc * 0.92 * k.sc, stoff, k.j, up=(1, 0, 0), extend=0.16 * sc * k.sc)
    kugel(k.d, "hmb", k.p((P[4][0] - 0.06 * sc, 0, P[4][1] - 0.04 * sc)), 0.22 * sc * k.sc, pelz, k.j)


def glocke(d, name, c, r, j, role="hy", lod=LOD_CORE, dunkel="hk", mat=None):
    """Glocke (hängt an c): Kuppel, Körper, breiter Rand, Klöppel."""
    d.box(name + "o", (0.5 * r, 0.5 * r, 0.5 * r), vadd(c, (0, 0, -0.1 * r)), role, j, lod=lod, material=mat)
    for i, (w, h, z) in enumerate(((1.15, 0.6, -0.5), (1.5, 0.8, -1.05), (2.0, 0.34, -1.55))):
        d.box(f"{name}m{i}", (w * r, w * r, h * r), vadd(c, (0, 0, z * r)), role, j, lod=lod, material=mat)
        if i:
            d.box(f"{name}n{i}", (w * r * 0.98, w * r * 0.98, h * r * 0.96), vadd(c, (0, 0, z * r)), role, j, rot=yaw(45), lod=lod, material=mat)
    kugel(d, name + "k", vadd(c, (0, 0, -1.85 * r)), 0.34 * r, dunkel, j, lod=lod)


def schelle(d, name, c, r, j, lod=LOD_CORE):
    """Kleine runde Schelle."""
    kugel(d, name, c, r, "hy", j, lod=lod)
    d.box(name + "s", (r * 1.95, r * 0.3, r * 0.34), vadd(c, (0, 0, -r * 0.5)), "hk", j, lod=LOD_DETAIL)


def geschenk(d, name, c, g, j, farbe="hr", band="hy", R=IDENT, lod=LOD_CORE):
    """Geschenk mit Band und Schleife, g = (x, y, z)."""
    f = Frame(c, R)
    d.box(name, g, (0, 0, 0), farbe, j, frame=f, lod=lod)
    d.box(name + "x", (g[0] * 1.05, g[1] * 0.22, g[2] * 1.05), (0, 0, 0), band, j, frame=f, lod=lod)
    d.box(name + "y", (g[0] * 0.22, g[1] * 1.05, g[2] * 1.05), (0, 0, 0), band, j, frame=f, lod=lod)
    for i, a in enumerate((35, -35)):
        d.box(f"{name}s{i}", (g[0] * 0.42, g[1] * 0.2, g[2] * 0.2), (g[0] * (0.16 if i else -0.16), 0, g[2] * 0.62), band, j, rot=pitch(a), frame=f,
              lod=LOD_DETAIL)


def schleife(d, name, c, g, j, vorne=(1, 0, 0), oben=(0, 0, 1), role="hr", enden=True, knoten=None):
    """Grosse Schleife (Flügel links/rechts, Knoten, zwei Bänder)."""
    x = norm(vorne)
    z = norm(vsub(oben, vmul(x, dot(oben, x))))
    y = cross(z, x)
    for sd, s in SIDES:
        o = vmul(y, s)
        blade(d, f"{name}f{sd}", vadd(c, vadd(vmul(o, g), vmul(z, 0.12 * g))), vadd(c, vmul(o, -0.1 * g)), g * 0.95, x, g * 0.26, role, j)
        if enden:
            p = vadd(c, vadd(vmul(o, 0.12 * g), vmul(x, 0.02)))
            plate(d, f"{name}e{sd}", p, vadd(p, vadd(vmul(o, 0.42 * g), vmul(z, -1.15 * g))), g * 0.34, g * 0.14, x, role, j)
    d.box(name + "k", (g * 0.38, g * 0.38, g * 0.38), c, knoten or role, j, rot=cols(x, y, z))


def kranz(d, name, c, x, r, w, j, n=10, beeren=5, role="hg", hoch=1.0, up=(0, 0, 1)):
    """Tannenkranz als Ring um den Hals: x = Achse. Rote Beeren vorne."""
    x = norm(x)
    z = norm(vsub(up, vmul(x, dot(up, x))))
    y = cross(z, x)
    P = [vadd(c, vadd(vmul(y, r * math.cos(2 * math.pi * i / n)), vmul(z, r * hoch * math.sin(2 * math.pi * i / n)))) for i in range(n + 1)]
    for i in range(n):
        d.beam(f"{name}{i}", P[i], P[i + 1], w, w * 1.05, role, j, up=x, extend=0.45 * w)
    for i in range(beeren):
        a = 2 * math.pi * (i + 0.5) / beeren - math.pi / 2
        q = vadd(c, vadd(vmul(y, r * 1.06 * math.cos(a)), vmul(z, r * 1.06 * hoch * math.sin(a))))
        kugel(d, f"{name}b{i}", vadd(q, vmul(x, w * 0.5)), w * 0.3, "hr", j)
    return y, z


def ring(d, name, c, x, r, w, th, role, j, n=8, hoch=1.0, up=(0, 0, 1)):
    """Glatter Ring (Schal, Pelzkragen, Halsband): role Text oder Liste im Wechsel."""
    x = norm(x)
    z = norm(vsub(up, vmul(x, dot(up, x))))
    y = cross(z, x)
    P = [vadd(c, vadd(vmul(y, r * math.cos(2 * math.pi * (i + 0.5) / n)), vmul(z, r * hoch * math.sin(2 * math.pi * (i + 0.5) / n)))) for i in range(n + 1)]
    for i in range(n):
        d.beam(f"{name}{i}", P[i], P[i + 1], w, th, role if isinstance(role, str) else role[i % len(role)], j, up=vsub(vlerp(P[i], P[i + 1], 0.5), c), extend=0.35 * th)


def lichter(d, name, P, j, r=0.13, farben=BUNT, start=0, draht="hg", dick=0.07, haenge=0.0):
    """Lichterkette: Draht entlang P, an jedem Punkt eine leuchtende Birne."""
    for i in range(len(P) - 1):
        if draht:
            d.beam(f"{name}d{i}", P[i], P[i + 1], dick, dick, draht, j if isinstance(j, str) else j[i], lod=LOD_DETAIL)
    for i, p in enumerate(P):
        kugel(d, f"{name}l{i}", vadd(p, (0, 0, -haenge)), r, farben[(i + start) % len(farben)], j if isinstance(j, str) else j[min(i, len(j) - 1)], mat="Neon")


def stern(d, name, c, x, up, R, r, th, role, j, n=5, mat="Neon"):
    """Flacher Stern (n Zacken), Normale x."""
    x = norm(x)
    z = norm(vsub(up, vmul(x, dot(up, x))))
    y = cross(z, x)
    for i in range(n):
        a = math.pi / 2 + 2 * math.pi * i / n
        o = vadd(vmul(y, math.cos(a)), vmul(z, math.sin(a)))
        blade(d, f"{name}{i}", vadd(c, vmul(o, r * 0.15)), vadd(c, vmul(o, R)), r * 1.45, x, th, role, j, mat=mat)


def zuckerstange(d, name, P, w, j, a="hr", b="hw", j2=None):
    """Gestreifte Stange entlang P (Punkte dicht setzen)."""
    n = len(P) - 1
    for i in range(n):
        d.beam(f"{name}{i}", P[i], P[i + 1], w, w, a if i % 2 == 0 else b, j if isinstance(j, str) else j[i], up=(0, 1, 0), extend=w * 0.18)
