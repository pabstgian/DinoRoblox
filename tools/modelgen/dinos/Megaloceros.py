"""Megaloceros (Riesenhirsch, "Irischer Elch") – Eiszeit-Säugetier, Pleistozän (ca. 400 000 – 7 700 Jahre).
Formmerkmale: gewaltiges Schaufelgeweih (gewölbte, nach aussen breiter werdende Schaufeln mit ausgefranstem Rand
und vielen Sprossen nach vorn und oben, Spannweite rund viermal die Rumpfbreite),
hoher Schulterbuckel mit dunklem Halskragen, langer schlanker Hirschkopf mit grossen Ohren, lange dünne Beine mit Paarhufen, kurzer Wedel mit hellem Spiegel am Hinterteil.
Bauplan Ceratopsian (Vierbeiner, Kopf-Rammstoss mit dem Geweih passt zur Kampf-Animation)."""
from lib import *

PAL = palette(
    (0.56, 0.38, 0.22),            # g  Rehbraun
    light=(0.72, 0.54, 0.34),      # gl helle Flanken
    dark=(0.33, 0.21, 0.12),       # gd dunkler Halskragen / Aalstrich
    darker=(0.20, 0.13, 0.08),     # gdd Nase, Hufe, Augenhöhle
    belly=(0.92, 0.86, 0.72),      # b  Bauch, Spiegel
    belly_dark=(0.80, 0.70, 0.52), # bd Geweih (Knochen-Beige)
    mouth=(0.80, 0.42, 0.44),
    teeth=(0.97, 0.95, 0.88),
    eye=(0.42, 0.24, 0.10),
)


def deer_head(d, scale=0.5, tilt=-18.0, jaw_open=6.0, snout=1.0, width=1.0, height=1.0, eye_size=0.8):
    """Langer schmaler Hirschkopf: Schädel, Gesicht, helle Schnauze mit dunklem Nasenspiegel, grosse Ohren,
    Tränendrüse, Unterkiefer mit Schneidezähnen, Kehle."""
    hk = HeadKit(d, None, scale, snout, width, height, tilt, jaw_open, x0=0.6, at_offset=(0.0, 0.0, -0.1),
                 head_pivot=(0.0, 0.0, 0.12))
    hk.box("cran", (0.72, 0.6, 0.56), (0.2, 0, 0.32), "g")
    hk.box("crantop", (0.5, 0.42, 0.06), (0.2, 0, 0.62), "gd")
    hk.box("face", (0.8, 0.46, 0.4), (0.88, 0, 0.24), "g")
    hk.box("facetop", (0.72, 0.26, 0.05), (0.88, 0, 0.45), "gd")
    hk.box("muzzle", (0.36, 0.4, 0.32), (1.4, 0, 0.16), "gl")
    hk.box("nosepad", (0.08, 0.3, 0.18), (1.6, 0, 0.22), "gdd")
    hk.box("roof", (1.25, 0.34, 0.04), (0.95, 0, -0.01), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.42, 0.42, 0.3, eye_size)
        hk.box(f"gland{side}", (0.16, 0.04, 0.06), (0.62, 0.245 * s, 0.33), "gdd", lod=LOD_DETAIL)
        hk.box(f"nos{side}", (0.06, 0.06, 0.08), (1.6, 0.1 * s, 0.26), "k", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.36, 0.05, 0.22), (0.12, 0.31 * s, 0.16), "gd", stretch=False)
        hk.box(f"lip{side}", (1.0, 0.04, 0.05), (1.0, 0.2 * s, 0.02), "bd")
        # grosse Hirschohren, schräg nach hinten-aussen
        hk.box(f"ear{side}", (0.18, 0.36, 0.08), (-0.02, 0.42 * s, 0.66), "g", stretch=False,
               rot_=rot(roll(28 * s), yaw(-20 * s)))
        hk.box(f"earin{side}", (0.11, 0.26, 0.04), (-0.0, 0.42 * s, 0.7), "b", stretch=False,
               rot_=rot(roll(28 * s), yaw(-20 * s)), lod=LOD_DETAIL)
    hk.box("jaw", (1.3, 0.34, 0.14), (0.78, 0, -0.08), "g", jaw=True)
    hk.box("jawbot", (1.1, 0.26, 0.04), (0.72, 0, -0.165), "b", jaw=True)
    hk.box("jawin", (1.2, 0.28, 0.04), (0.78, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.7, 0.18, 0.05), (0.7, 0, 0.035), "p", jaw=True)
    hk.box("chin", (0.2, 0.3, 0.12), (1.42, 0, -0.06), "gl", jaw=True)
    blunt_teeth(hk, "inc", 1.47, 1.47, 1, 0.0, 0.04, jaw=True, size=0.08)
    for side, s in SIDES:
        blunt_teeth(hk, f"inc{side}", 1.44, 1.44, 1, 0.08 * s, 0.04, jaw=True, size=0.07)
    hk.box("throat", (0.42, 0.4, 0.3), (-0.05, 0, -0.14), "b", j=hk.parent, stretch=False)
    for name, loc in (("skull_top", (0.2, 0, 0.66)), ("nose", (1.55, 0, 0.3))):
        hk.set_anchor(name, loc, stretch=False)
    return hk


def _n(v):
    l = (v[0] ** 2 + v[1] ** 2 + v[2] ** 2) ** 0.5
    return (v[0] / l, v[1] / l, v[2] / l)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


# Schaufel als gewölbte Fläche (kopf-lokal, linke Seite; rechts wird Y gespiegelt):
# t = 0 (Stangenende) .. 1 (äussere Spitze), v = -1 (Hinterrand, oben) .. +1 (Vorderrand, unten-vorne)
_ACROSS = _n((0.8, 0.0, -0.6))           # Querrichtung der Schaufel: vorne tiefer, hinten höher


def _palm_c(t):
    return (-0.1 - 0.8 * t, 0.95 + 3.3 * t, 1.05 + 0.55 * t + 0.5 * t * t)


def _palm_w(t):
    return 0.95 + 2.0 * t - 0.95 * t * t   # Schaufel wird nach aussen breiter


def _palm_n0(t):
    e = 0.01
    a, b = _palm_c(t), _palm_c(t + e)
    dc = _n((b[0] - a[0], b[1] - a[1], b[2] - a[2]))
    nrm = _n(_cross(dc, _ACROSS))
    return nrm if nrm[2] > 0 else (-nrm[0], -nrm[1], -nrm[2])


def _palm_p(t, v):
    """Punkt auf der Schaufel: Mittellinie + Querversatz + Wölbung (Ränder und Spitze nach oben gebogen)."""
    c, w, n0 = _palm_c(t), _palm_w(t), _palm_n0(t)
    bow = 0.26 * v * v + 0.35 * t * t
    return tuple(c[i] + _ACROSS[i] * v * w / 2 + n0[i] * bow for i in range(3))


def antlers(d):
    """Riesiges Schaufelgeweih: Rose, Stange, Augspross + Mittelspross nach vorne, gewölbte Schaufel aus
    3x2 gegeneinander gekippten Platten (Schüssel-Form) mit hellem Innenfeld, ausgefranstem Rand und vielen
    Sprossen: vorne nach vorn-oben, an der Spitze nach aussen-oben, hinten nach oben-hinten.
    Alles am Head-Gelenk, kopf-lokal gebaut (skaliert mit dem Kopf)."""
    hk = d.head
    sc = hk.scale
    J = hk.joint

    for side, s in SIDES:
        def m(p):                                   # kopf-lokal (linke Seite) -> Welt, gespiegelt
            return hk.p((p[0], s * p[1], p[2]), False)

        def md(v):
            return hk.dir((v[0], s * v[1], v[2]))

        def P(t, v):
            return _palm_p(t, v)

        def normal(t, v):
            e = 0.02
            a, b = P(t, v), P(t + e, v)
            c = P(t, v + e)
            dt = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
            dv = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
            nrm = _n(_cross(dt, dv))
            return nrm if nrm[2] > 0 else (-nrm[0], -nrm[1], -nrm[2])

        def tine(name, at_tv, dirv, length, role, lod=LOD_CORE, push=0.0):
            t, v = at_tv
            p = P(t, v)
            p = (p[0] + _ACROSS[0] * push, p[1] + 0.0, p[2] + _ACROSS[2] * push)
            d.spike(name, (0.17 * sc, 0.13 * sc), length * sc, m(p), md(_n(dirv)), role, J, lod=lod)

        base = (0.12, 0.2, 0.62)
        root = P(0.0, 0.0)
        hk.box(f"rose{side}", (0.22, 0.22, 0.1), (base[0], s * base[1], base[2]), "gdd", stretch=False)
        d.beam(f"abeam{side}", m(base), m(root), 0.22 * sc, 0.2 * sc, "bd", J, up=md((0, 0, 1)), extend=0.1 * sc)
        # Augspross (über das Gesicht nach vorne) und Mittelspross (nach vorn-oben)
        d.spike(f"brow{side}", 0.13 * sc, 0.85 * sc, m((0.2, 0.42, 0.78)), md(_n((0.9, 0.3, 0.3))), "bd", J)
        d.spike(f"bez{side}", 0.12 * sc, 0.6 * sc, m((0.0, 0.7, 0.92)), md(_n((0.7, 0.25, 0.65))), "w", J)

        # Schaufel: 3 Abschnitte nach aussen x 2 Hälften quer, jede Platte nach der lokalen Wölbung gekippt
        ts = (0.0, 0.36, 0.7, 1.0)
        for i in range(3):
            t0, t1 = ts[i], ts[i + 1]
            tc = (t0 + t1) / 2
            for k, (v0, v1) in enumerate(((-1.0, 0.0), (0.0, 1.0))):
                vc = (v0 + v1) / 2
                w = _palm_w(tc) * 0.5 + 0.1
                d.beam(f"palm{side}{i}{k}", m(P(t0, vc)), m(P(t1, vc)), w * sc, 0.1 * sc, "bd", J,
                       up=md(normal(tc, vc)), extend=0.12 * sc)
            # helles Innenfeld (Schaufel-Mitte, leicht auf der Oberseite)
            nc = normal(tc, 0.0)
            a, b = P(t0 + 0.04, 0.0), P(t1 - 0.04, 0.0)
            a = tuple(a[q] + nc[q] * 0.07 for q in range(3))
            b = tuple(b[q] + nc[q] * 0.07 for q in range(3))
            d.beam(f"palmin{side}{i}", m(a), m(b), _palm_w(tc) * 0.55 * sc, 0.06 * sc, "gl", J, up=md(nc),
                   lod=LOD_DETAIL)

        # Sprossen: Vorderrand nach vorn-oben, Spitze nach aussen-oben, Hinterrand nach oben-hinten
        for k, (t, ln) in enumerate(((0.12, 0.75), (0.42, 0.9), (0.72, 0.85))):
            tine(f"tfront{side}{k}", (t, 1.0), (0.85, 0.15, 0.55), ln, "w" if k % 2 else "bd")
        for k, (v, ln) in enumerate(((0.75, 0.7), (0.1, 0.85), (-0.6, 0.8))):
            tine(f"ttip{side}{k}", (1.0, v), (0.2, 0.75, 0.75 + 0.1 * k), ln, "bd" if k % 2 else "w")
        for k, (t, ln) in enumerate(((0.18, 0.7), (0.4, 0.9), (0.62, 0.95), (0.85, 0.8))):
            tine(f"tback{side}{k}", (t, -1.0), (-0.45, 0.2, 0.9), ln, "w" if k % 2 else "bd")
        # ausgefranster Rand: kurze Zacken zwischen den Sprossen
        for k, (t, v, dv) in enumerate(((0.28, 1.0, (0.8, 0.2, 0.3)), (0.58, 1.0, (0.8, 0.3, 0.3)),
                                        (0.92, 0.95, (0.5, 0.7, 0.3)), (0.29, -1.0, (-0.5, 0.1, 0.8)),
                                        (0.52, -1.0, (-0.5, 0.2, 0.8)), (0.74, -1.0, (-0.4, 0.3, 0.8)))):
            tine(f"tfray{side}{k}", (t, v), dv, 0.35, "bd", lod=LOD_DETAIL)


def body_marks(d):
    """Schulterbuckel, dunkler Halskragen (Mähne an der Kehle), Aalstrich-Kante, heller Spiegel ums Schwänzchen."""
    q = along(d, ("body",), 0.86)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("hump", (0.9, q["w"] * 0.7, 0.3), (0, 0, q["h"] / 2 + 0.1), "g", q["joint"], frame=fr)
    d.box("humptop", (0.75, q["w"] * 0.36, 0.08), (0, 0, q["h"] / 2 + 0.27), "gd", q["joint"], frame=fr)
    d.box("collar", (0.6, q["w"] * 1.02, q["h"] * 0.8), (0.25, 0, 0.0), "gd", q["joint"], frame=fr)
    # Kehlmähne: hängende dunkle Fellzotteln unter dem Hals
    for i, u in enumerate((0.15, 0.5, 0.85)):
        qn = along(d, ("neck",), u)
        fn = Frame(qn["pos"], pitch(qn["a"]))
        d.box(f"mane{i}", (0.34, qn["w"] * 0.7, 0.32 - 0.06 * i), (0, 0, -qn["h"] / 2 - 0.1), "gd", qn["joint"],
              frame=fn)
        d.box(f"nring{i}", (0.12, qn["w"] * 1.04, qn["h"] * 0.9), (0.1, 0, 0.0), "gd", qn["joint"], frame=fn,
              lod=LOD_DETAIL)
    # heller Spiegel am Hinterteil + Wedel
    qb = along(d, ("body",), 0.02)
    fb = Frame(qb["pos"], pitch(qb["a"]))
    d.box("rump", (0.2, qb["w"] * 0.8, qb["h"] * 0.7), (-0.12, 0, 0.05), "b", qb["joint"], frame=fb)
    for side, s in SIDES:
        d.box(f"rumpside{side}", (0.4, 0.04, qb["h"] * 0.45), (0.1, s * (qb["w"] / 2 + 0.01), 0.06), "b",
              qb["joint"], frame=fb)
        # Fellkante zwischen Flanke und Bauch
        qm = along(d, ("body",), 0.5)
        fm = Frame(qm["pos"], pitch(qm["a"]))
        d.box(f"flank{side}", (1.6, 0.03, 0.1), (0, s * (qm["w"] / 2 + 0.015), -qm["h"] * 0.22), "gd",
              qm["joint"], frame=fm, lod=LOD_DETAIL)
    qt = along(d, ("tail",), 0.2)
    d.box("tailtip", (0.22, 0.16, 0.14), vadd(qt["pos"], (-0.05, 0, -0.05)), "gdd", qt["joint"])


RECIPE = dict(
    id="Megaloceros",
    plan="Ceratopsian",
    # ca. 2 m Schulterhöhe (Rex = 1.0): Geweih macht ihn trotzdem hoch
    base_scale=0.78,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=3, n_neck=2, tail_len=0.5, body_len=2.7, neck_len=1.6, hip_x=-1.25,
                        back_z=2.75, body_rise=0.3, body_curve=1.2, body_arch=0.08, body_w=1.05, body_h=1.2,
                        tail_base=0.3, tail_end=0.16, tail_lift=-0.3, tail_bend=1.0, neck_angle=58, neck_bend=-10,
                        neck_w=0.72, neck_end=0.5),
        tail_joints=1, neck_joints=2, belly_from=2, hip_u=0.18, shoulder_u=0.84,
        stripes_on=(), scales_on=(),
    ),
    head=C(deer_head, scale=0.62, tilt=-8, jaw_open=6),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.0, thick=0.6, thigh=1.15, shin=1.25, meta=1.55, hip_a=8, knee=-40, ankle=36,
                    foot="hoof", toes=2, toe_spread=0.8),
          front=dict(scale=1.0, thick=0.52, thigh=0.85, shin=1.5, meta=1.75, knee=8, ankle=-6, foot="hoof", toes=2,
                     toe_spread=0.8)),
    ],
    features=[],
    extras=[antlers, body_marks],
)


def build():
    return assemble(RECIPE)
