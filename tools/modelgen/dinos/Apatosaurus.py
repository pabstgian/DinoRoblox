"""Apatosaurus – der stämmige "Bulldozer" unter den Diplodociden.
Formmerkmale gegenüber den Verwandten:
- kurzer, sehr breiter und flacher Hals, fast waagrecht und zum Kopf hin abgesenkt (Kopf unter Rückenhöhe)
- Kehlwülste unter dem Hals + seitlich abstehende Halsrippen-Wülste (Frontansicht sehr breit)
- breiter, flacher, nach unten gehaltener Kopf
- Hautkamm aus abgerundeten Hautlappen über Rücken und Schwanzansatz (Brontosaurus hat keinen Kamm,
  Diplodocus feine Spitzstacheln von Kopf bis Schwanz)
- gedrungen: kürzerer Rumpf, kurze dicke Beine, niedriger als Brontosaurus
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


def throat_rolls(d):
    """Kehlwülste: je Halssegment zwei hängende Wülste unten + seitliche Halsrippen-Wülste (breiter Hals)."""
    for k, s in enumerate(d.spine.of("neck")):
        f, L, w, h, j = s.frame, s.L, s.w, s.h, s.joint
        for r, (fx, dep) in enumerate(((-0.22, 0.3), (0.2, 0.42))):
            dep = dep * (1 - 0.18 * k)
            d.box(f"roll{k}{r}", (L * 0.38, w * 0.62, dep), (L * fx, 0, -h / 2 - dep / 2 + 0.05),
                  "b" if r else "bd", j, frame=f)
        for side, sg in SIDES:
            d.box(f"rib{k}{side}", (L * 0.86, 0.16, h * 0.5), (0, sg * (w / 2 + 0.06), -h * 0.18), "gd", j,
                  frame=f)


def skin_flaps(n=8, u_from=0.4, u_to=0.95, height=0.6):
    """Hautkamm: abgerundete Hautlappen (2 gestufte Quader) entlang Schwanzansatz und Rücken."""
    def flaps(d):
        for i in range(n):
            t = i / max(1, n - 1)
            u = u_from + (u_to - u_from) * t
            q = along(d, ("tail", "body"), u)
            H = height * (0.55 + 0.45 * math.sin(math.pi * min(1.0, t * 1.15)))
            top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.02)))
            fr = Frame(top, pitch(q["a"]))
            j = q["joint"]
            d.box(f"flap{i}a", (0.55 * H + 0.16, 0.08, 0.62 * H), (0, 0, 0.31 * H), "gd", j, frame=fr)
            d.box(f"flap{i}b", (0.32 * H + 0.08, 0.07, 0.34 * H), (-0.05, 0, 0.75 * H), "gdd", j, frame=fr)
    return flaps


PAL = palette(
    (0.62, 0.42, 0.30),          # g  Rostbraun
    dark=(0.40, 0.25, 0.17),
    darker=(0.24, 0.14, 0.10),
    belly=(0.93, 0.82, 0.62),
    mouth=(0.80, 0.36, 0.40),
    eye=(0.96, 0.70, 0.15),
)

RECIPE = dict(
    id="Apatosaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.78,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=3, tail_len=4.2, body_len=2.35, neck_len=2.5, hip_x=-1.1,
                        back_z=2.35, body_rise=0.0, body_curve=1.0, body_arch=0.15, body_w=1.95, body_h=1.6,
                        tail_base=1.05, tail_end=0.1, tail_lift=-0.6, tail_bend=1.3, neck_angle=0, neck_bend=-11,
                        neck_w=1.5, neck_end=0.85, neck_flat=0.7),
        tail_joints=3, neck_joints=2, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("neck",), belly_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.74, arch=0.15, snout=0.9, width=1.4, height=0.85, tilt=-42),
    limbs=[
        C(quad_legs, stride=6,
          hind=dict(scale=0.95, thick=1.55, thigh=0.95, shin=0.85, meta=0.4, knee=-10, ankle=10, foot="pillar", toes=3),
          front=dict(scale=0.88, thick=1.45, thigh=0.95, shin=0.9, meta=0.45, knee=6, ankle=-6, foot="pillar",
                     toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[throat_rolls, skin_flaps(),
            leg_shape(hind=dict(thighU=(0.6, 0.85, 1.3), thighD=(0.72, 0.9, 1.0)),
                      front=dict(thighU=(0.62, 0.88, 1.25), thighD=(0.75, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
