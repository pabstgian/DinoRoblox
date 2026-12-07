"""Ichthyoraptor = Ichthyosaurus + Velociraptor (Stärke: schnellster Schwimmer). Bauplan MarineReptile.

Konzept: Segelfisch-Raptor. Ein langer, flacher Torpedo-Körper (viel schlanker als der Ichthyosaurus) mit einem
hohen Feder-Rückensegel wie beim Segelfisch, vorne der schmale Raptor-Kopf voller Hakenzähne.
- Ichthyosaurus: Spindel-Rumpf mit Gegenschattierung (heller Bauch, dunkler Sattel), grosse senkrechte
  Halbmond-Schwanzflosse, Paddelflossen vorne und hinten.
- Velociraptor: raptor_skull mit Wangenfedern und Federschopf, Sichelkrallen (hier an den Vorderflossen),
  Federfächer am Schwanz, sandfarbene Raptor-Federn und Streifen.
- Hybrid-Eigenheit: Feder-Rückensegel (Segelfisch statt Dreiecksflosse) und Sichelkrallen an den Flossen.
Palette: Kobaltblau mit Cyan-Glanz, silberweissem Bauch und sand-orangen Raptor-Federn.
"""
from lib import *
from lib.core import mmul

PAL = palette(
    (0.14, 0.24, 0.56),            # g  Kobaltblau
    light=(0.36, 0.78, 0.95),      # gl Cyan: Segelfedern, Muskelflächen
    dark=(0.92, 0.60, 0.28),       # gd Sand-Orange: Raptor-Federn, Streifen, Flossenkanten
    darker=(0.06, 0.09, 0.20),     # gdd Navy: Sattel, Federspitzen
    belly=(0.93, 0.95, 0.97),      # b  silberweiss
    belly_dark=(0.66, 0.72, 0.82),
    mouth=(0.86, 0.42, 0.48),
    eye=(1.0, 0.82, 0.16),
)


def countershade(d):
    """Gegenschattierung (nach Ichthyosaurus): helle untere Flanken, dunkler Rücken-Sattel am Rumpf."""
    for kind in ("tail", "body"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 2:
                continue
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.25),
                      "b", sg.joint, frame=sg.frame, lod=LOD_DETAIL if kind == "tail" else LOD_CORE)
                if kind == "body":
                    d.box(f"cape{sg.idx}{side}", (sg.L * 0.9, 0.04, sg.h * 0.14),
                          (0, s * (sg.w / 2 + 0.01), sg.h * 0.36), "gdd", sg.joint, frame=sg.frame)


def crescent_fluke(d, height=1.25, root_chord=0.52, thick=0.11):
    """Senkrechte Halbmond-Schwanzflosse (nach Ichthyosaurus): 2 Lappen aus je 3 Balken + Spitzen."""
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    a = d.spine.of("tail")[0].a
    fr = Frame(tip, pitch(a))
    d.box("fluke", (0.5, thick + 0.04, 0.46), (0.05, 0, 0), "g", j, frame=fr)
    d.box("flukeedge", (0.08, thick + 0.06, 0.42), (-0.2, 0, 0), "gd", j, frame=fr)
    for nm, sg in (("u", 1), ("d", -1)):
        p = (0.1, 0, sg * 0.12)
        for k, (dx, dz) in enumerate(((-0.25, 1.0), (-0.7, 1.0), (-1.3, 1.0))):
            n = (dx * dx + dz * dz) ** 0.5
            seg = height / 3
            q2 = (p[0] + dx / n * seg, 0, p[2] + sg * dz / n * seg)
            d.beam(f"lobe{nm}{k}", fr.p(p), fr.p(q2), thick, root_chord * (1 - 0.28 * k), "g", j, extend=0.08,
                   up=fr.dir((1, 0, 0)))
            p = q2
        d.spike(f"lobetip{nm}", 0.14, 0.3, fr.p(p), fr.dir((-0.9, 0, sg * 0.5)), "gdd", j)
        d.beam(f"lobeedge{nm}", fr.p((0.22, 0, sg * 0.18)), fr.p((p[0] + 0.12, 0, p[2] * 0.95)), thick + 0.03, 0.07,
               "gd", j, up=fr.dir((1, 0, 0)))


def feather_sail(d, n=7, u_from=0.28, u_to=0.9, height=1.5):
    """Segelfisch-Rückensegel aus Federn: vorne hoch, nach hinten flacher, Federn nach hinten geneigt."""
    for i in range(n):
        t = i / (n - 1)
        u = u_from + (u_to - u_from) * t
        q = along(d, ("tail", "body"), u)
        H = height * (0.35 + 0.65 * t ** 0.8)
        base = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.05)))
        top = vadd(base, R(q["a"], (-0.42 * H, 0, H)))
        d.beam(f"fsail{i}", base, top, 0.05, 0.34, "gl" if i % 2 == 0 else "gd", q["joint"], up=(1, 0, 0))
        tipp = vadd(top, R(q["a"], (-0.08, 0, 0.16)))
        d.beam(f"fsailt{i}", top, tipp, 0.06, 0.3, "gdd", q["joint"], up=(1, 0, 0), lod=LOD_DETAIL)


def flipper_sickles(d):
    """Raptor-Sichelkrallen vorne an den Brustflossen (Hybrid-Eigenheit) + kleine Kralle an den Bauchflossen."""
    for name, L, sw, dr, big in (("Front", 1.35, 34.0, 30.0, True), ("Back", 0.75, 50.0, 28.0, False)):
        for side, s in SIDES:
            jn = f"Flipper{name}{side}"
            A = d.joints[jn].pivot
            fr = Frame(A, rot(yaw(sw * s), roll(-dr * s)))      # Flossen-Rahmen wie in lib.flippers
            start = fr.p((0.06, s * L * (0.72 if big else 0.8), 0.02))
            curved_horn(d, f"fsick{name[0]}{side}", start, fr.dir((0.8, s * 0.35, 0.5)), 0.62 if big else 0.3,
                        0.1 if big else 0.06, segs=2, curve=-55, bend_axis=fr.dir((0, s, 0)),
                        role="w", tip_role="w", j=jn, taper=0.55, collar=False)


def tail_feathers(d):
    """Raptor-Federfächer vor der Schwanzflosse: 2 Paare seitlich."""
    for k, u in enumerate((0.12, 0.26)):
        q = along(d, "tail", u)
        for side, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, 0)))
            ln = 0.55 - 0.08 * k
            d.beam(f"tfan{side}{k}", base, vadd(base, R(q["a"], (-ln * 0.75, s * ln * 0.6, 0.0))), 0.16, 0.035,
                   "gd", q["joint"])


RECIPE = dict(
    id="Ichthyoraptor", plan="MarineReptile", base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-4.6, 1.30), (-3.9, 1.30), (-3.2, 1.30), (-2.5, 1.30), (-1.8, 1.30), (-1.1, 1.30), (-0.3, 1.32),
                 (0.5, 1.34), (1.3, 1.34), (2.0, 1.34), (2.5, 1.42), (2.95, 1.54)],
            wh=[(0.14, 0.22), (0.22, 0.34), (0.34, 0.5), (0.5, 0.66), (0.66, 0.82),
                (0.82, 0.98), (0.92, 1.06), (0.9, 1.0), (0.78, 0.84), (0.56, 0.6), (0.44, 0.46)],
            n_tail=5, n_body=4, n_neck=2),
        tail_joints=3, belly_from=3, hip_u=0.1, shoulder_u=0.85, stripes_on=("tail",), scales_on=(),
        muscles_on=("body",), roles=dict(top="gdd"),
    ),
    head=C(raptor_skull, scale=0.82, snout=1.3, width=0.95, tilt=-4, jaw_open=18, cheek_feathers=True,
           feather_roles=("gd", "gl")),
    limbs=[C(flippers, front=dict(length=1.35, width=0.5, sweep=34, droop=30),
             back=dict(length=0.75, width=0.32, sweep=50, droop=28),
             roles=dict(main="g", edge="gd", trail="gl", bone="bd"))],
    features=[
        C(feather_crest, n=4, length=0.95, width=0.13, lift=26, role="gd", role2="gl"),
    ],
    extras=[countershade, feather_sail, crescent_fluke, flipper_sickles, tail_feathers],
)


def build():
    return assemble(RECIPE)
