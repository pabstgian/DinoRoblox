"""Melanorosaurus – "Schwarzberg-Echse": schwerer früher Vierbeiner (Prosauropode). Unterscheidung zu den echten
Sauropoden: gebeugter Rücken mit hohem Kreuzbein-BUCKEL über der Hüfte, Rückenlinie fällt steil zur tiefen
Schulter ab; sehr dicke Säulen-Hinterbeine, kürzere geknickte Vorderbeine mit Greifhand und grosser, nach vorne
ragender Daumenkralle; mittellanger Hals tief und fast waagrecht nach vorne (Kopf UNTER der Rückenlinie, grösserer
Kopf), langer, am Ansatz dicker, waagrechter Schwanz auf Buckelhöhe. Ein Bronto trägt Kopf und Schulter oben –
Melanorosaurus ist hinten hoch und vorne tief. Bauplan Sauropod."""
from lib import *


def leg_shape(hind, front=None):
    """extras-Fabrik: formt die Bein-Quader aus lib.leg() nach, damit der Oberschenkel kein klobiger Block ist.
    hind/front = dict(thighU=(fx, fy, fz), thighD=(..), shin=(..), knee=(..), foot=k)
    Faktoren auf die Teilgrösse: X = vorne/hinten, Y = quer, Z = Beinlänge. foot = Fuss/Sohle/Nägel grösser."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
                k = cfg.get("foot", 1.0)
                if k != 1.0:
                    F = d.anchors[f"{pre}footpt_{side}"]
                    for p in d.parts:
                        if p.name in (f"{pre}foot{side}", f"{pre}pad{side}") or p.name.startswith(f"{pre}nail{side}"):
                            p.size = (p.size[0] * k, p.size[1] * k, p.size[2])
                            p.pos = (F[0] + (p.pos[0] - F[0]) * k, F[1] + (p.pos[1] - F[1]) * k, p.pos[2])
    return shape_legs


def thumb_claws(d):
    """Grosse Daumenkralle an der Innenseite jeder Vorderhand (typisch für Prosauropoden), zeigt nach vorne-innen."""
    for side, s in SIDES:
        F = d.anchors[f"ffootpt_{side}"]
        base = vadd(F, (0.14, -s * 0.2, 0.1))
        d.box(f"thumbb{side}", (0.2, 0.14, 0.18), base, "gdd", f"FrontFoot{side}")
        d.spike(f"thumb{side}", 0.14, 0.62, vadd(base, (0.06, 0, 0.03)), (0.85, -s * 0.3, 0.45), "w",
                f"FrontFoot{side}")


def hip_hump(d):
    """Hoher Kreuzbein-Buckel über der Hüfte (gebeugter Rücken: höchster Punkt hinten, nicht über der Schulter)."""
    for k, (u, h, L) in enumerate(((0.12, 0.34, 0.75), (0.32, 0.26, 0.7))):
        q = along(d, ("body",), u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.08)))
        d.box(f"hump{k}", (L, q["w"] * 0.7, h), vadd(top, (0, 0, h / 2)), "g", "Body", rot=pitch(q["a"] * 0.5))
        d.box(f"humpt{k}", (L * 0.85, q["w"] * 0.45, 0.07), vadd(top, (0, 0, h + 0.02)), "gd", "Body",
              rot=pitch(q["a"] * 0.5))


PAL = palette(
    (0.47, 0.36, 0.34),          # g  Dunkelbraun-Mauve
    dark=(0.30, 0.22, 0.22),
    darker=(0.17, 0.12, 0.13),
    belly=(0.88, 0.80, 0.68),
    mouth=(0.76, 0.36, 0.40),
    eye=(0.96, 0.64, 0.12),
)

RECIPE = dict(
    id="Melanorosaurus",
    plan="Sauropod",
    # Grösse: mittelgross, kleiner als die grossen Sauropoden. Nur hier ändern.
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=3, tail_len=4.0, body_len=2.6, neck_len=2.2, hip_x=-1.1,
                        back_z=2.85, body_rise=-0.95, body_curve=1.3, body_arch=0.12, body_w=1.5, body_h=1.55,
                        tail_base=1.0, tail_end=0.14, tail_lift=0.05, tail_bend=1.4, neck_angle=14, neck_bend=4,
                        neck_w=0.74, neck_end=0.5),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail",),
    ),
    head=C(sauropod_head, scale=0.85, arch=0.0, snout=1.15, height=1.05, tilt=-14, jaw_open=10),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=1.15, thick=1.4, thigh=1.1, shin=1.05, meta=0.6, knee=-16, ankle=16, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.02, thigh=0.95, shin=1.0, meta=0.6, knee=24, ankle=-22, foot="claw", toes=3,
                     dew=False)),
    ],
    features=[],
    # Daumenkrallen, Hüftbuckel + kräftige, aber nicht klobige Säulen-Oberschenkel (Feedback Designer)
    extras=[thumb_claws, hip_hump,
            leg_shape(hind=dict(thighU=(0.7, 0.85, 1.3), thighD=(0.82, 0.9, 1.0), shin=(1.1, 1.05, 1.0)),
                      front=dict(thighU=(0.72, 0.88, 1.2), thighD=(0.82, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
