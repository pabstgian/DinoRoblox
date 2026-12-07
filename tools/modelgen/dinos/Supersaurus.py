"""Supersaurus – der Riese der Diplodociden: grösster der Gruppe, in alle Richtungen extrem lang.
Formmerkmale gegenüber den Verwandten:
- hoher, gebogener Rückenbuckel (höchster Punkt mitten auf dem Rücken) mit grossen Buckel-Knubbeln
- langer, dicker Hals schräg nach vorn, der nach oben einschwingt (Schwanenbogen; Mamenchisaurus: gerade Lanze)
- sehr langer, tief hängender Peitschenschwanz, lange kräftige Beine, grösstes base_scale der Diplodociden
- Kopf flach und lang; kein Stachelkamm (den hat Diplodocus)
Bauplan Sauropod."""
import math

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


def whip_tail(d):
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    f = Frame(tip, pitch(d.spine.of("tail")[0].a))
    for i in range(3):
        w = 0.07 - 0.015 * i
        d.box(f"whip{i}", (0.34, w, w), (-0.14 - 0.3 * i, 0, 0), "gdd" if i % 2 else "gd", j, frame=f)


def hump_dome(n=7, rise=0.75, u_from=0.08, u_to=0.92):
    """Runder Rückenbuckel: senkrechte Blöcke, die in der Rumpfmitte verankert sind und oben einer Bogenlinie
    folgen (keine Lücken zum Rumpf), mit dunkler Firstlinie und hellen Seitenwülsten."""
    def dome(d):
        segs = d.spine.of("body")
        x_a, x_b = segs[0].p0[0], segs[-1].p1[0]
        step = (x_b - x_a) * (u_to - u_from) / (n - 1)
        for i in range(n):
            t = i / (n - 1)
            x = x_a + (x_b - x_a) * (u_from + (u_to - u_from) * t)
            q = d.spine.at_x(x)
            zc, h, w = q["pos"][2], q["h"], q["w"]
            top = zc + h / 2 + rise * math.sin(math.pi * t) ** 0.8
            H = top - zc
            d.box(f"dome{i}", (step * 1.12, w * 0.82, H), (x, 0, zc + H / 2), "g", "Body")
            d.box(f"domeridge{i}", (step * 1.02, w * 0.4, 0.07), (x, 0, top + 0.02), "gd" if i % 2 else "gdd",
                  "Body")
            if 0 < i < n - 1:
                for side, sg in SIDES:
                    d.box(f"domeside{i}{side}", (step * 0.8, 0.05, H * 0.3), (x, sg * w * 0.42, top - H * 0.28),
                          "gl", "Body", lod=LOD_DETAIL)
    return dome


PAL = palette(
    (0.62, 0.66, 0.46),          # g  Salbeigrün-Khaki
    dark=(0.40, 0.44, 0.26),
    darker=(0.22, 0.26, 0.14),
    belly=(0.94, 0.90, 0.74),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.98, 0.72, 0.18),
)

RECIPE = dict(
    id="Supersaurus",
    plan="Sauropod",
    # Grösse: grösster Diplodocide, deutlich grösser als Diplodocus. Nur hier ändern.
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=5, tail_len=4.9, body_len=2.9, neck_len=4.3, hip_x=-1.3,
                        back_z=3.0, body_rise=0.1, body_curve=1.0, body_arch=0.15, body_w=1.8, body_h=1.9,
                        tail_base=0.95, tail_end=0.09, tail_lift=-1.0, tail_bend=1.2, neck_angle=18, neck_bend=6,
                        neck_w=0.95, neck_end=0.36),
        tail_joints=3, neck_joints=4, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    head=C(sauropod_head, scale=0.7, arch=0.05, snout=1.3, height=0.9, tilt=-16),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.33, thick=1.05, thigh=1.05, shin=1.0, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.27, thick=0.95, thigh=1.12, shin=1.0, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[whip_tail, hump_dome(),
            leg_shape(hind=dict(thighU=(0.6, 0.85, 1.25), thighD=(0.72, 0.9, 1.0)),
                      front=dict(thighU=(0.62, 0.88, 1.2), thighD=(0.75, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
