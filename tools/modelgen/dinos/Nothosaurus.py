"""Nothosaurus – Küsten-Räuber der Trias mit Echsen-Körper: flacher, langer Rumpf, kurzer kräftiger Hals,
langer flacher Kopf mit Nadelzahn-Schnauze und seitlich herausragenden Fangzähnen, 4 abgespreizte Beine mit
breiten Schwimmhaut-Paddelfüssen (Krallen an den Zehen), sehr langer, gebänderter Schwanz mit niedrigem Kamm.
Bauplan MarineReptile (die Beine hängen an den FlipperFront/FlipperBack-Gelenken).

Unterscheidung zu Plesiosauriern: keine Flügel-Paddel, sondern echte Spreizbeine mit Füssen, kurzer Hals,
langer Schwanz. Zu Krokodilen: keine Rückenschilde, Augen seitlich, Fangzähne nach aussen gespreizt, Schwimmfüsse."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def fangs(d):
    """Lange Fangzähne vorne, nach aussen und leicht nach vorne gespreizt (Nothosaurus-Zahnkranz)."""
    hk = d.head
    for side, sd in SIDES:
        for k, x in enumerate((1.75, 1.95)):
            d.spike(f"fang{side}{k}", 0.07 * hk.scale, 0.55 * hk.scale, hk.p((x, sd * 0.22, -0.02)),
                    hk.dir((0.35, sd * 0.8, -0.5)), "w", hk.joint)
            d.spike(f"jfang{side}{k}", 0.07 * hk.scale, 0.5 * hk.scale, hk.p((x - 0.1, sd * 0.2, 0.02), jaw=True),
                    hk.dir((0.35, sd * 0.8, 0.5)), "w", hk.jaw_joint)


def paddle_legs(d, front=None, back=None):
    """Echsen-Spreizbeine mit Schwimmhaut-Paddelfüssen. Gelenke FlipperFrontL/R + FlipperBackL/R
    (Bauplan MarineReptile), je Bein: Oberarm, Ellbogen, Unterarm, Fussplatte, Schwimmhaut, Zehen, Krallen."""
    specs = (
        ("Front", "shoulder", dict(dict(out=0.55, down=0.28, fwd=0.12, low=0.42, foot=0.9, fw=0.66, toes=4, yaw=18,
                                        thick=0.24), **(front or {}))),
        ("Back", "hip", dict(dict(out=0.62, down=0.3, fwd=-0.1, low=0.46, foot=1.2, fw=0.82, toes=4, yaw=-8,
                                  thick=0.28), **(back or {}))),
    )
    for name, anchor, f in specs:
        q = d.spine.at_x(d.anchors[anchor][0])
        for side, s in SIDES:
            jn = f"Flipper{name}{side}"
            A = (q["pos"][0], s * 0.42 * q["w"], q["pos"][2] - 0.2 * q["h"])
            d.joint(jn, "Body", A)
            E = vadd(A, (f["fwd"], s * f["out"], -f["down"]))
            W = vadd(E, (f["fwd"] * 0.5 + 0.05, s * 0.08, -f["low"]))
            t = f["thick"]
            d.beam(f"up{name[0]}{side}", A, E, t, t * 0.9, "g", jn, extend=0.1)
            d.box(f"elb{name[0]}{side}", (t * 0.9, t * 0.9, t * 0.9), E, "gd", jn)
            d.beam(f"low{name[0]}{side}", E, W, t * 0.85, t * 0.8, "g", jn, extend=0.08)
            fr = Frame(vadd(W, (0, 0, -0.02)), yaw(s * f["yaw"]))
            L, Wd = f["foot"], f["fw"]
            d.box(f"foot{name[0]}{side}", (L * 0.55, Wd * 0.75, 0.12), (L * 0.18, 0, 0), "g", jn, frame=fr)
            d.box(f"web{name[0]}{side}", (L * 0.55, Wd, 0.05), (L * 0.6, 0, -0.03), "gl", jn, frame=fr)
            n = f["toes"]
            for k in range(n):
                y = (-0.5 + k / (n - 1)) * Wd * 0.85
                d.box(f"toe{name[0]}{side}{k}", (L * 0.75, 0.06, 0.07), (L * 0.5, y, 0.02), "bd", jn, frame=fr,
                      lod=LOD_DETAIL)
                d.spike(f"cl{name[0]}{side}{k}", 0.06, 0.13, fr.p((L * 0.88, y, 0.0)), fr.dir((1, 0, -0.25)), "w",
                        jn, lod=LOD_DETAIL)


def tail_crest(d):
    """Niedriger Hautkamm auf dem Schwanz (Echse, keine Krokodil-Schilde)."""
    for k in range(6):
        u = 0.15 + 0.13 * k
        q = along(d, "tail", u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2)))
        hgt = 0.08 + 0.05 * k / 5
        d.wedge(f"crest{k}", (0.3, 0.06, hgt), vadd(top, (0, 0, hgt / 2)), "gd", q["joint"], rot=pitch(q["a"]))


PAL = palette(
    (0.70, 0.56, 0.32),            # g  sandiges Ocker
    light=(0.84, 0.72, 0.46),
    stripe=(0.45, 0.28, 0.14),     # gd/gdd: braune Querbänder
    belly=(0.97, 0.92, 0.76),      # b  heller Bauch
    mouth=(0.86, 0.42, 0.40),
    eye=(0.55, 0.85, 0.30),
)

RECIPE = dict(
    id="Nothosaurus",
    plan="MarineReptile",
    base_scale=0.95,               # Grösse: mittel (langer flacher Körper)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.6, body_len=2.8, neck_len=1.7, hip_x=-1.3,
                        back_z=1.0, body_rise=0.05, body_curve=1.0, body_arch=0.06, body_w=1.3, body_h=0.82,
                        tail_base=0.66, tail_end=0.1, tail_lift=-0.3, tail_bend=1.4, tail_flat=1.05, neck_angle=10,
                        neck_bend=-2, neck_w=0.64, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.12, shoulder_u=0.85, stripes_on=("tail", "body"), scales_on=(),
    ),
    head=C(marine_head, scale=0.72, snout=1.7, width=0.95, height=0.62, jaw_open=20, eye_size=1.2, bumps=2,
           tooth_len=1.4),
    limbs=[C(paddle_legs)],
    features=[],
    extras=[flank_band, fangs, tail_crest],
)


def build():
    return assemble(RECIPE)
