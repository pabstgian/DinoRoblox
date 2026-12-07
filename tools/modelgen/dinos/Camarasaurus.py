"""Camarasaurus – "Kammerechse": der Kompakte unter den Sauropoden.
Unterscheidet sich von den Verwandten durch: kurzer, sehr dicker Hals im S-Bogen (steil aus der Schulter, vorne
nach vorn geknickt), riesiger kastenförmiger Kopf mit stumpfer, hoher Schnauze und Nasenbuckel vor den Augen,
kurzer hängender Schwanz, kurzer, tiefer Rumpf mit Schulterbuckel – gedrungen wie ein Bulle.
(Brachiosaurus: senkrechter Hals, hohe Front; Saltasaurus: niedrig, gepanzert, klein.) Bauplan Sauropod."""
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
    (0.80, 0.66, 0.30),          # g  Senfgelb
    dark=(0.55, 0.40, 0.16),
    darker=(0.34, 0.24, 0.10),
    belly=(0.96, 0.92, 0.76),
    mouth=(0.84, 0.40, 0.42),
    eye=(0.35, 0.65, 0.30),
)


def box_head(d):
    """Macht den Kopf zum Kasten: hohe Stirnplatte, Nasenbuckel vor den Augen, tiefe Wangen, stumpfe Schnauzenfront."""
    hk = d.head
    hk.box("forehead", (0.36, 0.5, 0.26), (0.18, 0, 0.62), "g", stretch=False)
    hk.box("foretop", (0.3, 0.4, 0.05), (0.18, 0, 0.765), "gd", stretch=False)
    hk.box("hump", (0.3, 0.36, 0.18), (0.62, 0, 0.72), "gd", stretch=False)
    hk.box("humptop", (0.2, 0.26, 0.06), (0.62, 0, 0.83), "gdd", stretch=False)
    hk.box("muzzle", (0.2, 0.56, 0.42), (1.32, 0, 0.18), "g")
    for side, s in SIDES:
        hk.box(f"jowl{side}", (0.5, 0.06, 0.3), (0.4, 0.3 * s, 0.05), "gl", stretch=False)


def shoulder_hump(d):
    """Breiter Schulterbuckel am Halsansatz: lässt den dicken Hals aus einem Stiernacken wachsen."""
    q = along(d, ("body",), 0.86)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("shump", (0.8, q["w"] * 0.78, 0.26), (0, 0, q["h"] / 2 + 0.1), "g", q["joint"], frame=fr)
    d.box("shumptop", (0.6, q["w"] * 0.5, 0.06), (0, 0, q["h"] / 2 + 0.25), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Camarasaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=2.4, body_len=2.4, neck_len=2.6, hip_x=-1.1,
                        back_z=2.5, body_rise=0.45, body_curve=1.0, body_arch=0.3, body_w=1.8, body_h=1.85,
                        tail_base=1.05, tail_end=0.18, tail_lift=-1.0, tail_bend=1.3, neck_angle=72, neck_bend=-22,
                        neck_w=1.25, neck_end=0.85),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=1.15, arch=0.6, snout=0.55, width=1.3, height=1.4, tilt=-14),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.38, thigh=1.0, shin=0.9, meta=0.42, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.0, thick=1.28, thigh=1.1, shin=1.0, meta=0.48, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    # Oberschenkel als Säule (Runde 1), dazu Kastenkopf und Stiernacken
    extras=[leg_shape(hind=dict(thighU=(0.6, 0.85, 1.3), thighD=(0.72, 0.9, 1.0)),
                      front=dict(thighU=(0.62, 0.88, 1.25), thighD=(0.75, 0.9, 1.0))),
            box_head, shoulder_hump],
)


def build():
    return assemble(RECIPE)
