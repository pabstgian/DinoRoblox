"""Postorex = Postosuchus + Tyrannosaurus rex ("Hyänen-Bulle"). Bauplan Sprawler (aufrechter Vierbeiner).

Konzept: kurzer, hochbeiniger Vierbeiner in Hyänen-Haltung: lange Vorderbeine, kürzere stämmige Hinterbeine,
der Rücken fällt von einem hohen Schulterbuckel steil zur Hüfte ab. Dicker, steil getragener Hals mit einem
übergrossen, hohen und schmalen Kopf voller Rex-Zähne; kurzer hängender Schwanz.

Eltern-Merkmale:
- Postosuchus: rauisuchian_skull (hoher schmaler Krokodil-Hochkopf mit gewölbter Nase und Knochen-Lid),
  aufrechte Vierbeiner-Haltung, Doppelreihe gekielter Rückenschilde über Rücken und Schwanz.
- T. rex: Rex-Wangenflügel und Augenhöcker am Kopf, dicke Bananen-Fangzähne vorne, Säulen-Hinterbeine mit
  Keil-Muskel und Afterkralle, Fass-Brust.
Hybrid-Eigenheit: Hyänen-Haltung mit Schulterbuckel + hoher Nackenpanzer-Kamm aus stehenden Kielschilden über
Hals und Buckel (keiner der Eltern hat ihn).
Stärke "sehr starker erster Biss": übergrosser Kopf (Kopf fast so lang wie der Rumpf), weit offenes Maul.
Palette: Hyänen-Ocker mit schwarzbraunen Querbändern, rotes Auge.
"""
from lib import *
from lib.core import mmul

PAL = palette(
    (0.68, 0.53, 0.30),            # g  Ocker
    light=(0.84, 0.70, 0.44),
    dark=(0.30, 0.20, 0.13),       # gd Querbänder, Schilde
    darker=(0.14, 0.09, 0.07),
    belly=(0.95, 0.88, 0.70),
    belly_dark=(0.78, 0.66, 0.48),
    mouth=(0.80, 0.30, 0.34),
    eye=(1.0, 0.36, 0.10),
)


def rex_face(d):
    """Rex-Elemente am Rauisuchier-Kopf: breite Wangenflügel, Augenhöcker, Bananen-Fangzähne vorne."""
    hk = d.head
    for sd, s in SIDES:
        hk.box(f"jugal{sd}", (0.55, 0.12, 0.3), (0.28, 0.34 * s, 0.12), "gd", stretch=False)
        hk.box(f"boss{sd}", (0.28, 0.16, 0.14), (0.42, 0.27 * s, 0.74), "gdd", stretch=False)
        hk.pyramid(f"bosst{sd}", (0.16, 0.14, 0.14), (0.42, 0.27 * s, 0.86), "gdd", stretch=False)
        for k, x in enumerate((1.55, 1.8)):
            fang(hk, f"banana{sd}{k}", x, 0.17 * s, -0.04, (0.36, 0.3)[k], 0.085, back=4, lod=LOD_CORE)
        fang(hk, f"lbanana{sd}", 1.7, 0.15 * s, 0.0, 0.26, 0.075, down=False, jaw=True, back=4, lod=LOD_CORE)


def osteoderms(d, n=6):
    """Postosuchus: zwei Reihen gekielter Knochenschilde über Rumpf und Schwanzwurzel."""
    for i in range(n):
        u = 0.1 + 0.86 * i / (n - 1)
        q = along(d, ("tail", "body"), u)
        sz = 0.16 + 0.22 * min(1.0, q["w"] / 1.0)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.22, q["h"] / 2 + 0.04)))
            d.box(f"osd{i}{sd}", (sz * 1.1, sz * 0.8, 0.1), pos, "gl", q["joint"], rot=pitch(q["a"]))
            d.pyramid(f"osk{i}{sd}", (sz * 0.7, sz * 0.45, sz * 0.5), vadd(pos, R(q["a"], (0, 0, 0.1 + sz * 0.2))),
                      "gdd", q["joint"], rot=pitch(q["a"]), lod=LOD_DETAIL)


def nape_crest(d):
    """Nackenpanzer-Kamm: hohe, nach hinten geneigte Kielschilde über Hals und Schulterbuckel."""
    pts = [("neck", 0.85, 0.36), ("neck", 0.5, 0.48), ("neck", 0.12, 0.6), ("body", 0.95, 0.7), ("body", 0.8, 0.66),
           ("body", 0.66, 0.5), ("body", 0.52, 0.34)]
    for k, (kind, u, h) in enumerate(pts):
        q = along(d, kind, u)
        top = d.spine.top(kind, u, 0.0)
        if kind == "body" and 0.7 <= u <= 1.0:
            top = vadd(top, (0, 0, 0.22))
        fr = Frame(top, pitch(q["a"]))
        d.box(f"nape{k}", (0.34, 0.2, 0.1), (0, 0, 0.02), "gd", q["joint"], frame=fr)
        d.add(f"napek{k}", "pyramid", (0.3, 0.12, h), fr.p((-0.05, 0, h / 2)), mmul(fr.r, pitch(22)), "gdd",
              q["joint"])


def chest(d):
    """Rex-Fassbrust + Hals-Muskelwülste."""
    q = along(d, "body", 0.82)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("chest", (0.7, q["w"] * 0.72, 0.2), (0.0, 0, -q["h"] / 2 - 0.08), "b", "Body", frame=fr)
    q = along(d, "neck", 0.35)
    fr = Frame(q["pos"], pitch(q["a"]))
    for sd, s in SIDES:
        d.box(f"neckm{sd}", (0.6, 0.07, q["h"] * 0.5), (0, s * (q["w"] / 2 + 0.02), q["h"] * 0.05), "gl", q["joint"],
              frame=fr)


RECIPE = dict(
    id="Postorex", plan="Sprawler", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=2.7, body_len=2.25, neck_len=1.05, hip_x=-0.85,
                        back_z=2.0, body_rise=0.85, body_curve=1.0, body_arch=0.05, body_w=1.12, body_h=1.2,
                        tail_base=0.78, tail_end=0.12, tail_lift=-1.05, tail_bend=1.0, neck_angle=40,
                        neck_bend=-14, neck_w=0.98, neck_end=0.86),
        tail_joints=3, belly_from=3, hip_u=0.18, shoulder_u=0.84, stripes_on=("body", "neck"), scales_on=(), muscles_on=(),
        profile="hump", hump_at="shoulder", hump_h=0.34, hump_len=0.42,
    ),
    head=C(rauisuchian_skull, scale=1.28, snout=1.05, width=1.0, height=1.12, tilt=-14, jaw_open=26,
           tooth_len=1.3),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(style="pillar", scale=0.82, thick=1.05, hip_a=-6, knee=-30, ankle=40, foot="claw", toes=3,
                    dew=True),
          front=dict(scale=1.12, thick=0.95, hip_a=-4, knee=22, ankle=-16, foot="claw", toes=3, dew=False)),
    ],
    features=[],
    extras=[rex_face, osteoderms, nape_crest, chest],
)


def build():
    return assemble(RECIPE)
