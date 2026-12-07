"""Diplodocus – der lange, schlanke "Hängebrücken"-Sauropode.
Formmerkmale gegenüber den Verwandten:
- extrem langer Peitschenschwanz, fast waagrecht getragen und dünn auslaufend (längstes Tier der Gruppe)
- dünner Hals waagrecht nach vorn (Kopf auf Rückenhöhe), langer flacher Kopf
- Rückenkamm aus vielen kleinen spitzen Hautstacheln vom Hals bis zur Schwanzspitze
- niedriger, schmaler Rumpf, Hüfte etwas höher als die Schultern, schlanke Beine
Bauplan Sauropod."""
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


def whip_tail(n=6, seg=0.3, w0=0.055):
    """Peitschenspitze: dünne, auslaufende Verlängerung hinter der Schwanzspitze (am letzten Schwanzgelenk)."""
    def whip(d):
        tip = d.anchors["tail_tip"]
        j = d.spine.last_tail_joint
        f = Frame(tip, pitch(d.spine.of("tail")[0].a))
        for i in range(n):
            w = max(0.03, w0 * (1 - 0.12 * i))
            d.box(f"whip{i}", (seg + 0.04, w, w), (-seg * 0.5 - seg * i, 0, 0), "gdd" if i % 2 else "gd", j, frame=f)
    return whip


def dermal_spikes(n=24, u_from=0.06, u_to=0.93):
    """Rückenkamm aus vielen kleinen Hautstacheln (je 1 Pyramide) über Schwanz, Rücken und Hals."""
    def spikes(d):
        for i in range(n):
            t = i / max(1, n - 1)
            u = u_from + (u_to - u_from) * t
            q = along(d, ("tail", "body", "neck"), u)
            H = 0.1 + 0.26 * q["h"]
            top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + H / 2 - 0.02)))
            d.add(f"dspike{i}", "pyramid", (H * 0.7, 0.07, H), top, pitch(q["a"] + 12),
                  "gdd" if i % 3 == 0 else "gd", q["joint"], lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)
    return spikes


PAL = palette(
    (0.45, 0.56, 0.74),          # g  Schiefer-Blau
    dark=(0.27, 0.34, 0.52),
    darker=(0.16, 0.20, 0.34),
    belly=(0.90, 0.88, 0.80),
    mouth=(0.86, 0.45, 0.50),
    eye=(0.95, 0.80, 0.25),
)

RECIPE = dict(
    id="Diplodocus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.72,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=7, n_body=3, n_neck=4, tail_len=5.4, body_len=2.25, neck_len=3.1, hip_x=-1.0,
                        back_z=2.25, body_rise=-0.12, body_curve=1.0, body_arch=0.08, body_w=1.25, body_h=1.25,
                        tail_base=0.78, tail_end=0.07, tail_lift=-0.2, tail_bend=2.2, neck_angle=8, neck_bend=-0.5,
                        neck_w=0.62, neck_end=0.27),
        tail_joints=4, neck_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    head=C(sauropod_head, scale=0.64, arch=0.0, snout=1.55, height=0.75, tilt=-6),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=1.0, thick=1.05, thigh=0.95, shin=0.9, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.9, thick=0.95, thigh=1.0, shin=0.9, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[whip_tail(), dermal_spikes(),
            leg_shape(hind=dict(thighU=(0.62, 0.85, 1.25), thighD=(0.74, 0.9, 1.0)),
                      front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
