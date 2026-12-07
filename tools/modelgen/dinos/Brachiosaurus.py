"""Brachiosaurus (Secret) – der Giraffen-Sauropode, prächtigster Langhals des Pakets.
Unterscheidet sich von den Verwandten durch: Hals fast senkrecht (ca. 80°), Vorderbeine klar länger als die
Hinterbeine, Rücken fällt steil zur Hüfte ab (hohe Schulter, Widerrist-Buckel), kurzer, fast waagrechter Schwanz,
hoher Nasenbogen-Helm über den Augen, Kamm aus Hautplatten auf dem Nacken, helle Giraffen-Flecken.
(Brontosaurus/Apatosaurus/Diplodocus: Rücken waagrecht, Hals schräg, langer Peitschenschwanz.) Bauplan Sauropod."""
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

PAL = palette(
    (0.30, 0.58, 0.56),          # g  Teal
    dark=(0.17, 0.38, 0.40),
    darker=(0.09, 0.24, 0.28),
    belly=(0.92, 0.88, 0.70),
    mouth=(0.84, 0.40, 0.44),
    eye=(0.98, 0.78, 0.15),
)


def nasal_helmet(d):
    """Hoher Nasenbogen-Helm: zwei gestufte Blöcke über dem lib-Nasenbogen, dunkle Kappe, helle Seitenfelder."""
    hk = d.head
    hk.box("helm", (0.44, 0.36, 0.3), (0.52, 0, 0.9), "g", stretch=False)
    hk.box("helmtop", (0.34, 0.28, 0.16), (0.5, 0, 1.1), "gd", stretch=False)
    hk.box("helmcap", (0.24, 0.2, 0.06), (0.48, 0, 1.2), "gdd", stretch=False)
    hk.box("helmfront", (0.12, 0.3, 0.32), (0.76, 0, 0.78), "gd", stretch=False)
    for side, s in SIDES:
        hk.box(f"helmside{side}", (0.3, 0.03, 0.18), (0.52, 0.185 * s, 0.92), "gl", stretch=False)


def neck_crest(d):
    """Kamm aus abgerundeten Hautplatten auf dem Nacken (Prachtmerkmal), zum Kopf hin kleiner."""
    n = 7
    for i in range(n):
        u = 0.06 + 0.86 * i / (n - 1)
        q = along(d, ("neck",), u)
        k = 1.0 - 0.45 * i / (n - 1)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"ncrest{i}", (0.26 * k, 0.12 * k, 0.2 * k), (0, 0, q["h"] / 2 + 0.08 * k), "gd", q["joint"], frame=fr)


def withers(d):
    """Widerrist-Buckel über den Schultern: betont die hohe Front und den abfallenden Rücken."""
    q = along(d, ("body",), 0.82)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("wither", (0.9, q["w"] * 0.7, 0.22), (0, 0, q["h"] / 2 + 0.08), "g", q["joint"], frame=fr)
    d.box("withertop", (0.7, q["w"] * 0.45, 0.06), (0, 0, q["h"] / 2 + 0.2), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Brachiosaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=4, tail_len=2.2, body_len=2.5, neck_len=3.25, hip_x=-1.2,
                        back_z=2.2, body_rise=1.45, body_curve=1.0, body_arch=0.12, body_w=1.45, body_h=1.6,
                        tail_base=0.85, tail_end=0.16, tail_lift=-0.35, tail_bend=1.0, neck_angle=82, neck_bend=-4,
                        neck_w=0.85, neck_end=0.42),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail",),
    ),
    head=C(sauropod_head, scale=0.95, arch=1.0, tilt=-30),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.12, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.15, thick=1.1, thigh=1.25, shin=1.3, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "neck"), n=10, size=0.26, role="gl", seed=7, top=False),
    ],
    # Oberschenkel als Säule (Runde 1), dazu Prachtmerkmale
    extras=[leg_shape(hind=dict(thighU=(0.62, 0.86, 1.25), thighD=(0.74, 0.9, 1.0)),
                      front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0))),
            nasal_helmet, neck_crest, withers],
)


def build():
    return assemble(RECIPE)
