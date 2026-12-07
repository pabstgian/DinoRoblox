"""Amargasaurus – kleiner, kurzbeiniger Sauropode mit KURZEM Hals, auf dem eine DOPPELREIHE riesiger, nach hinten
geneigter Dornen steht (V-förmig gespreizt, von vorne wie ein Gabel-Kamm). Die Dornen sind in der Halsmitte am
höchsten (fast doppelt so hoch wie der Hals dick ist) und laufen über den Rücken als niedrige Doppelreihe aus,
dazwischen je eine dünne Hautfahne. Langer, gerader Schwanz, Kopf lang-flach (Diplodocus-Typ).
Unterschied zu den Verwandten: kein anderer Sauropode hat Dornen über Kopfhöhe; dazu niedrig auf kurzen Beinen und
mit kurzem Hals – Silhouette wie ein stacheliger Igel-Kamm statt Langhals. Bauplan Sauropod."""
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


# Dornen-Profil: (u auf Hals+Rumpf, Länge). Vorne am Kopf mittel, Halsmitte am höchsten, Rücken klein werdend.
SPIKES = [(0.97, 1.05), (0.89, 1.55), (0.81, 1.75), (0.73, 1.6), (0.64, 1.15), (0.54, 0.72), (0.42, 0.5),
          (0.30, 0.38), (0.18, 0.28)]


def neck_spikes(d):
    """Zwei V-förmig gespreizte Dornenreihen über Hals und Rücken, stark nach hinten geneigt; auf dem Hals zusätzlich
    eine dünne Hautfahne hinter jedem Dorn (Doppel-Kamm)."""
    for i, (u, L) in enumerate(SPIKES):
        q = along(d, ("neck", "body"), u)
        neck = L > 0.9
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.18, q["h"] / 2 - 0.03)))
            dirv = (-0.62, s * 0.3, 1.0)
            d.box(f"nsb{i}{sd}", (0.22, 0.11, 0.12), base, "gdd", q["joint"], rot=pitch(q["a"]))
            d.spike(f"nsp{i}{sd}", 0.15 if neck else 0.12, L, base, dirv, "w" if neck else "b", q["joint"])
            if neck:
                # Hautfahne: dünner Keil am Dornansatz, halb so hoch wie der Dorn, nach hinten gezogen
                n = vlen(dirv)
                mid = vadd(base, vmul(dirv, L * 0.26 / n))
                d.box(f"nweb{i}{sd}", (0.34, 0.03, L * 0.5), vadd(mid, (-0.1, 0, 0)), "gd", q["joint"],
                      rot=rot(roll(-s * 17), pitch(32)))


PAL = palette(
    (0.50, 0.42, 0.66),          # g  Violett
    dark=(0.32, 0.26, 0.46),
    darker=(0.18, 0.14, 0.28),
    belly=(0.94, 0.88, 0.80),
    mouth=(0.86, 0.45, 0.50),
    eye=(0.98, 0.80, 0.20),
    teeth=(0.98, 0.84, 0.55),
)

RECIPE = dict(
    id="Amargasaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.1, body_len=2.2, neck_len=1.6, hip_x=-1.0,
                        back_z=1.85, body_rise=0.12, body_curve=1.0, body_arch=0.1, body_w=1.25, body_h=1.25,
                        tail_base=0.72, tail_end=0.12, tail_lift=-0.15, tail_bend=1.1, neck_angle=30, neck_bend=4,
                        neck_w=0.66, neck_end=0.48),
        tail_joints=3, neck_joints=2, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("body", "neck"), scales_on=(),
    ),
    head=C(sauropod_head, scale=0.62, arch=0.0, snout=1.15, tilt=-24),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=0.78, thick=1.05, thigh=0.9, shin=0.85, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.74, thick=1.0, thigh=0.95, shin=0.9, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[neck_spikes, leg_shape(hind=dict(thighU=(0.64, 0.82, 1.25), thighD=(0.74, 0.88, 1.0)),
                                   front=dict(thighU=(0.66, 0.85, 1.2), thighD=(0.76, 0.88, 1.0)))],
)


def build():
    return assemble(RECIPE)
