"""Megalania (Varanus priscus) – Riesenwaran, Pleistozän Australiens (ca. 1,5 Mio.–40 000 Jahre), 5–7 m lang.

Formmerkmale:
- echter Spreizbeiner: Oberschenkel/Oberarme stehen waagrecht zur Seite, Unterschenkel senkrecht, breite
  Krallenfüsse – von vorne ein breites "M", Bauch knapp über dem Boden
- langer, schlanker Waranhals (2 Segmente), schmaler flacher Kopf mit kleinem Nasenkamm
- lange, gespaltene Zunge ragt weit aus dem leicht geöffneten Maul
- sehr langer, seitlich abgeflachter Schwanz, der auf dem Boden schleift
- Perlschuppen-Haut: dunkles Graubraun mit hellgelben Tupfen und dunklen Querbändern am Schwanz
Unterscheidung: Krokodile (Sarcosuchus, Deinosuchus) haben Rückenschilde und lange flache Schnauze, Postosuchus
steht aufrecht mit Rex-Kopf, Dimetrodon hat ein Segel – Megalania: langer Hals + Zunge + gespreizte Beine.
Bauplan Sprawler.
"""
from lib import *
from lib.core import mmul, mvec


def _subtree(d, jn):
    out, changed = {jn}, True
    while changed:
        changed = False
        for n, j in d.joints.items():
            if j.parent in out and n not in out:
                out.add(n)
                changed = True
    return out


def rotate_subtree(d, jn, Rm):
    """Dreht Gelenk jn samt allen Kind-Gelenken und Teilen um seinen Drehpunkt (Ruhepose-Vorwärtskinematik)."""
    sub = _subtree(d, jn)
    c = d.joints[jn].pivot
    for p in d.parts:
        if p.joint in sub:
            p.pos = vadd(c, mvec(Rm, vsub(p.pos, c)))
            p.rot = mmul(Rm, p.rot)
    for n in sub:
        if n != jn:
            d.joints[n].pivot = vadd(c, mvec(Rm, vsub(d.joints[n].pivot, c)))


def sprawl(d, out=58.0):
    """Spreizbein-Pose: Oberschenkel/-arm um 'out' Grad zur Seite, Unterschenkel zurück senkrecht."""
    for side, s in SIDES:
        for up, low in (("LegUpper", "LegLower"), ("FrontUpper", "FrontLower")):
            rotate_subtree(d, f"{up}{side}", roll(s * out))
            rotate_subtree(d, f"{low}{side}", roll(-s * out))


def monitor_head(d):
    """Waran-Kopf-Zusätze: kleiner Nasenkamm, Schläfenschuppen, lange gespaltene Zunge (am Kiefer)."""
    hk = d.head
    for k, (x, h) in enumerate(((1.05, 0.1), (1.3, 0.14), (1.55, 0.1))):
        hk.box(f"ncrest{k}", (0.24, 0.07, h), (x, 0, 0.46 + h / 2), "gd")
    for side, s in SIDES:
        hk.box(f"temple{side}", (0.36, 0.05, 0.18), (0.1, s * 0.47, 0.36), "gl", stretch=False, lod=LOD_DETAIL)
    hk.box("tstem", (1.4, 0.09, 0.06), (1.75, 0, 0.07), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"tfork{side}", (0.42, 0.07, 0.05), (2.6, s * 0.08, 0.07), "p", jaw=True, rot_=yaw(s * 20))
        hk.box(f"tforkt{side}", (0.16, 0.05, 0.045), (2.84, s * 0.165, 0.07), "pd", jaw=True, rot_=yaw(s * 20))


def tail_bands(d):
    """Dunkle Querbänder (Ringe) am hinteren Schwanz."""
    for k, u in enumerate((0.1, 0.25, 0.4, 0.55)):
        q = along(d, "tail", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tband{k}", (0.14, q["w"] + 0.04, q["h"] + 0.04), (0, 0, 0), "gdd", q["joint"], frame=fr)


PAL = palette(
    (0.50, 0.44, 0.33),            # g  Graubraun
    light=(0.86, 0.76, 0.42),      # gl hellgelbe Perlschuppen-Tupfen
    dark=(0.32, 0.26, 0.18),
    darker=(0.14, 0.11, 0.08),
    belly=(0.84, 0.78, 0.60),
    mouth=(0.62, 0.30, 0.50),      # p  violett-rosa Zunge/Maul
    eye=(0.96, 0.58, 0.12),
)

RECIPE = dict(
    id="Megalania",
    plan="Sprawler",
    base_scale=0.95,               # 5–7 m, schwer, aber flach: etwas kleiner als Rex-Norm
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.0, body_len=2.4, neck_len=1.15, hip_x=-1.0,
                        back_z=1.05, body_rise=0.08, body_curve=1.0, body_arch=0.08, body_w=1.12, body_h=0.78,
                        tail_base=0.66, tail_end=0.1, tail_lift=-0.62, tail_bend=0.8, tail_flat=1.2, neck_angle=30,
                        neck_bend=-16, neck_w=0.62, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.88, stripes_on=("body",), scales_on=("tail", "body"),
        scale_shape="box", scale_size=0.7,
    ),
    head=C(theropod_head, scale=0.62, snout=1.22, height=0.72, width=0.85, tilt=-6, jaw_open=12, brow_horns=False,
           bumps=0, nose_ridge=False, tooth_len=0.55),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=0.62, thick=1.12, hip_a=8, knee=-20, ankle=12, shin=0.62, meta=0.7, foot="claw", toes=3, dew=False,
                    foot_len=1.2),
          front=dict(scale=0.54, thick=1.08, hip_a=-6, knee=10, ankle=-4, shin=0.62, meta=0.7, foot="claw", toes=3, dew=False,
                     foot_len=1.1)),
    ],
    features=[
        C(spots, kinds=("body", "neck"), n=14, size=0.17, role="gl", seed=7, u_from=0.0, u_to=1.0),
    ],
    extras=[monitor_head, tail_bands],
)


def build():
    d = assemble(RECIPE)
    sprawl(d, 68.0)
    d.ground()
    return d
