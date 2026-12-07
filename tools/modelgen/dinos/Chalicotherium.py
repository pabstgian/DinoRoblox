"""Chalicotherium – Krallen-Huftier (Miozän, ca. 15 bis 5 Mio. Jahre), Verwandter von Pferd und Nashorn.

Formmerkmale (Silhouette sofort lesbar):
- pferdeartiger, langer Kopf mit heller Schnauze, Blesse, spitzen aufrechten Ohren und Stirnschopf
- sehr lange Vorderbeine, kurze Hinterbeine: Rücken fällt steil vom hohen Widerrist zur tiefen Kruppe ab
  (gorillaartig), kurze aufrechte Pferdemähne am Hals
- Knöchelgang: die Vorderfüsse stehen auf den Knöcheln, drei grosse Krallen sind nach hinten eingerollt
- Hinterfüsse mit drei Krallenzehen, hell gestreifte Oberschenkel (Okapi-Anklang), kurzer Quastenschwanz
Unterscheidung: Paraceratherium hat einen Nashornkopf, gleich lange Säulenbeine und einen langen Hals;
Megatherium steht aufrecht; Mammut/Wollnashorn tragen Zottelfell und Stosszähne/Hörner.
Bauplan Ornithopod (Pflanzenfresser, der sich zum Fressen auf die Hinterbeine aufrichten kann;
Front*-Gelenke aus quad_legs vorhanden).
"""
from lib import *


PAL = palette(
    (0.45, 0.30, 0.20),          # g  kastanienbraunes Fell
    light=(0.66, 0.50, 0.36),    # gl helle Schnauze, Blesse
    dark=(0.29, 0.18, 0.11),     # gd dunkle Beine, Wangen
    darker=(0.15, 0.10, 0.07),   # gdd Mähne, Stirnschopf, Knöchel
    belly=(0.86, 0.80, 0.68),    # b  heller Bauch, Beinstreifen
    belly_dark=(0.66, 0.58, 0.46),
    mouth=(0.78, 0.45, 0.45),
    teeth=(0.92, 0.89, 0.80),    # w  Krallen
    eye=(0.42, 0.26, 0.12),
)


def leg_shape(cfg_hind, cfg_front):
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", cfg_hind), ("f", cfg_front)):
            for side in "LR":
                for key, f in cfg.items():
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None:
                        p.size = tuple(a * b for a, b in zip(p.size, f))
    return shape_legs


def horse_head(d, scale=1.0, tilt=-40.0, jaw_open=6.0):
    """Langer Pferdekopf: schmale Stirn, lange Nasenpartie mit Blesse, helle Schnauze, spitze Ohren."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, at_offset=(-0.05, 0.0, -0.12),
                 head_pivot=(0.0, 0.0, 0.15))
    hk.box("cran", (0.62, 0.52, 0.58), (0.12, 0, 0.36), "g")
    hk.box("face", (1.05, 0.42, 0.42), (0.85, 0, 0.32), "g")
    hk.box("blaze", (0.95, 0.16, 0.06), (0.82, 0, 0.55), "gl")
    hk.box("forehead", (0.4, 0.4, 0.08), (0.25, 0, 0.66), "gd")
    hk.box("muzzle", (0.32, 0.46, 0.4), (1.45, 0, 0.2), "gl")
    hk.box("roof", (1.2, 0.36, 0.05), (0.85, 0, -0.01), "p")
    hk.box("lipup", (0.1, 0.42, 0.1), (1.6, 0, 0.04), "bd")
    for side, s in SIDES:
        eye(hk, side, s, 0.32, 0.5, 0.265, size=0.6)
        hk.box(f"jowl{side}", (0.5, 0.06, 0.42), (0.12, 0.27 * s, 0.16), "gd")
        hk.box(f"nos{side}", (0.1, 0.05, 0.1), (1.55, 0.21 * s, 0.3), "k")
        hk.box(f"lip{side}", (0.9, 0.04, 0.05), (1.0, 0.2 * s, 0.0), "bd")
        # spitze Pferdeohren
        hk.box(f"ear{side}", (0.16, 0.1, 0.28), (-0.06, 0.18 * s, 0.82), "g", rot_=roll(-22 * s))
        hk.box(f"earin{side}", (0.06, 0.04, 0.18), (-0.01, 0.2 * s, 0.82), "p", rot_=roll(-22 * s), lod=LOD_DETAIL)
        hk.pyramid(f"eartip{side}", (0.13, 0.09, 0.14), (-0.06, 0.22 * s, 1.0), "g", rot_=roll(-22 * s))
    hk.box("forelock", (0.22, 0.24, 0.12), (0.22, 0, 0.74), "gdd")
    hk.box("jaw", (1.25, 0.38, 0.18), (0.82, 0, -0.08), "g", jaw=True)
    hk.box("jawbot", (0.6, 0.3, 0.04), (0.5, 0, -0.18), "b", jaw=True)
    hk.box("jawin", (1.1, 0.3, 0.04), (0.86, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.6, 0.18, 0.05), (0.85, 0, 0.035), "p", jaw=True)
    hk.box("chin", (0.26, 0.4, 0.18), (1.42, 0, -0.07), "gl", jaw=True)
    for t in range(4):
        hk.box(f"inc{t}", (0.05, 0.05, 0.06), (1.6, -0.12 + 0.08 * t, -0.03), "w", lod=LOD_DETAIL, uniform=True)
    hk.box("throat", (0.42, 0.4, 0.3), (-0.08, 0, -0.12), "b", j=hk.parent)
    hk.set_anchor("skull_top", (0.12, 0, 0.66))
    return hk


def mane(d):
    """Kurze, aufrechte Pferdemähne entlang des Halses bis zum Widerrist."""
    k = 0
    for sg in d.spine.of("neck"):
        for fx in (-0.25, 0.2):
            d.box(f"mane{k}", (0.2, 0.12, 0.26), (sg.L * fx, 0, sg.h / 2 + 0.11), "gdd", sg.joint, frame=sg.frame)
            k += 1
    q = along(d, ("body",), 0.92)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("withers", (0.7, q["w"] * 0.6, 0.2), (0, 0, q["h"] / 2 + 0.06), "g", q["joint"], frame=fr)
    d.box("withmane", (0.5, 0.14, 0.18), (0.05, 0, q["h"] / 2 + 0.22), "gdd", q["joint"], frame=fr)


def knuckle_claws(d):
    """Knöchelgang: Faust auf dem Boden, drei grosse Krallen nach hinten eingerollt."""
    for side, s in SIDES:
        F = d.anchors[f"ffootpt_{side}"]
        j = f"FrontFoot{side}"
        d.box(f"fist{side}", (0.36, 0.4, 0.22), vadd(F, (0.08, 0, 0.12)), "gdd", j)
        for t in range(3):
            dy = (-0.13 + 0.13 * t)
            a = vadd(F, (0.3, dy, 0.08))
            b = vadd(F, (0.42, dy, 0.34))
            d.beam(f"knk{side}{t}", a, b, 0.1, 0.12, "w", j, extend=0.04)
            # Kralle: von vorne oben nach hinten über den Handrücken gekrümmt
            c = vadd(F, (0.05, dy, 0.56))
            dv = vsub(c, b)
            d.add(f"kclaw{side}{t}", "pyramid", (0.1, 0.09, vlen(dv) + 0.12), vlerp(b, c, 0.6), rot_to_dir(dv), "w",
                  j)


def leg_stripes(d):
    """Helle Querstreifen an den Hinterschenkeln (Okapi-Anklang) + dunkle Beinenden vorne."""
    for side, s in SIDES:
        H = d.anchors[f"hip_{side}"]
        K = d.anchors[f"knee_{side}"]
        for k in range(3):
            p = vlerp(H, K, 0.25 + 0.22 * k)
            d.box(f"lstr{side}{k}", (0.44, 0.6, 0.07), vadd(p, (-0.05, 0, 0)), "b", f"LegUpper{side}", rot=pitch(15))
        A = d.anchors[f"fankle_{side}"]
        d.box(f"fsock{side}", (0.3, 0.32, 0.3), vadd(A, (0, 0, 0.05)), "gdd", f"FrontLower{side}")


def power_shoulders(d):
    """Kräftige Schulter- und Unterarmmuskeln (lange Grabe-/Zieharme) und Haunchen hinten."""
    for side, s in SIDES:
        S = d.anchors[f"fhip_{side}"]
        K = d.anchors[f"fknee_{side}"]
        d.box(f"shm{side}", (0.62, 0.12, 0.5), vadd(S, (0.0, s * 0.3, -0.1)), "gd", f"FrontUpper{side}")
        d.box(f"fore{side}", (0.36, 0.42, 0.42), vadd(K, (0.0, 0, -0.3)), "g", f"FrontLower{side}")
        H = d.anchors[f"hip_{side}"]
        d.box(f"haunch{side}", (0.55, 0.12, 0.45), vadd(H, (-0.1, s * 0.3, 0.05)), "gd", f"LegUpper{side}")
        A = d.anchors[f"ankle_{side}"]
        d.box(f"hsock{side}", (0.26, 0.3, 0.22), vadd(A, (0, 0, 0.05)), "gdd", f"LegLower{side}", lod=LOD_DETAIL)


def tail_tuft(d):
    tip = d.anchors["tail_tip"]
    d.box("tailtuft", (0.14, 0.16, 0.3), vadd(tip, (0, 0, -0.1)), "gdd", d.spine.last_tail_joint)


RECIPE = dict(
    id="Chalicotherium",
    plan="Ornithopod",
    base_scale=0.95,             # ca. 2,6 m Schulterhöhe – etwas kleiner als der Rex
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-1.8, 1.15), (-1.66, 1.38), (-1.48, 1.58),                # kurzer Schwanz
                 (-1.25, 1.72), (-0.42, 2.06), (0.42, 2.45), (1.12, 2.72),  # Rücken fällt nach hinten ab
                 (1.52, 3.12), (1.95, 3.48)],                               # Hals
            wh=[(0.1, 0.1), (0.16, 0.16), (0.24, 0.26),
                (1.05, 1.1), (1.2, 1.3), (1.15, 1.35),
                (0.7, 0.82), (0.56, 0.66)],
            n_tail=3, n_body=3, n_neck=2),
        tail_joints=3, neck_joints=2, belly_from=3, hip_u=0.15, shoulder_u=0.84, stripes_on=(), scales_on=(),
        muscles_on=(),
    ),
    head=C(horse_head, scale=1.02, tilt=-32, jaw_open=5),
    limbs=[
        C(quad_legs, stride=9,
          hip=(-1.0, 0.4, 1.5), shoulder=(0.9, 0.42, 2.38),
          hind=dict(scale=0.88, thick=1.15, thigh=0.9, shin=0.85, meta=0.55, knee=-28, ankle=34, foot="claw", toes=3,
                    dew=False),
          front=dict(scale=1.32, thick=0.85, thigh=1.0, shin=1.08, meta=0.38, knee=10, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[],
    extras=[leg_shape({"thighU": (0.8, 1.0, 1.1)}, {"thighU": (0.7, 1.0, 1.15), "thighD": (0.8, 1.0, 1.0)}),
            mane, knuckle_claws, leg_stripes, power_shoulders, tail_tuft],
)


def build():
    return assemble(RECIPE)
