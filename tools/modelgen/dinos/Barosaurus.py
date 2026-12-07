"""Barosaurus – der "Giraffen"-Diplodocide.
Formmerkmale gegenüber den Verwandten:
- sehr langer, dünner Hals fast senkrecht hochgereckt, oben nach vorn gebogen (Giraffen-S, Kopf schaut nach vorn)
  – Brachiosaurus hat dagegen einen geraden Hals, Bogennase und stark abfallenden Rücken
- kleiner, flacher Kopf; hohe Schultern, Rücken steigt nach vorn an
- für einen Diplodociden kurzer Schwanz, waagrecht nach hinten gestreckt (nicht hängend), kurze Peitsche
- schlanke Säulenbeine mit Oberschenkel-Form wie die Verwandten, glatter Rücken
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


def whip_tail(d):
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    f = Frame(tip, pitch(d.spine.of("tail")[0].a))
    for i in range(3):
        w = 0.07 - 0.015 * i
        d.box(f"whip{i}", (0.34, w, w), (-0.14 - 0.3 * i, 0, 0), "gdd" if i % 2 else "gd", j, frame=f)


def neck_bands(d):
    """Dunkle Querbänder am Hals (Giraffen-Look, betonen die Länge)."""
    for k, s in enumerate(d.spine.of("neck")):
        f, L, w, h, j = s.frame, s.L, s.w, s.h, s.joint
        d.box(f"nband{k}", (0.1, w + 0.03, h + 0.03), (L * 0.3, 0, 0), "gdd", j, frame=f, lod=LOD_DETAIL)


PAL = palette(
    (0.68, 0.54, 0.76),          # g  Flieder
    dark=(0.44, 0.32, 0.54),
    darker=(0.27, 0.18, 0.34),
    belly=(0.95, 0.90, 0.82),
    mouth=(0.78, 0.30, 0.36),
    eye=(0.30, 0.55, 0.85),
)

RECIPE = dict(
    id="Barosaurus",
    plan="Sauropod",
    base_scale=0.7,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=5, tail_len=3.3, body_len=2.3, neck_len=4.0, hip_x=-1.0,
                        back_z=2.5, body_rise=0.4, body_curve=1.0, body_arch=0.1, body_w=1.35, body_h=1.4,
                        tail_base=0.78, tail_end=0.08, tail_lift=0.15, tail_bend=1.0, neck_angle=86, neck_bend=-9,
                        neck_w=0.7, neck_end=0.32),
        tail_joints=3, neck_joints=4, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body"), scales_on=("body",),
    ),
    head=C(sauropod_head, scale=0.6, arch=0.0, snout=1.25, height=0.85, tilt=-8),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.11, thick=1.1, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.08, thick=1.05, thigh=1.15, shin=1.05, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[whip_tail, neck_bands,
            leg_shape(hind=dict(thighU=(0.62, 0.85, 1.25), thighD=(0.74, 0.9, 1.0)),
                      front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
