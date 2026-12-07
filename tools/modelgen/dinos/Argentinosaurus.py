"""Argentinosaurus – Titan mit Tonnenrumpf.
Unterscheidet sich von den Verwandten durch: gewaltiger, tonnenbreiter und sehr tiefer Fass-Rumpf (Bauch hängt
tief), gezackte Säge-Rückenlinie aus hohen Wirbelfortsätzen von der Schulter bis auf den Schwanzansatz,
mittellanger, schräg (ca. 40°) getragener Hals, winziger Kopf, kurze, sehr dicke Säulenbeine, mittellanger Schwanz.
(Dreadnoughtus: noch grösser, Hals fast waagrecht und riesig lang, glatter Rücken mit Platten.) Bauplan Sauropod."""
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
    (0.30, 0.48, 0.30),          # g  Waldgrün
    dark=(0.17, 0.30, 0.18),
    darker=(0.09, 0.18, 0.11),
    belly=(0.88, 0.84, 0.62),
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.82, 0.22),
)


def neural_spines(d):
    """Säge-Rückenlinie: hohe Wirbelfortsätze als Keile (hohe Kante hinten, Schräge nach vorne) mit dunkler
    Kappe, über der Schulter am höchsten, zum Schwanz hin kleiner."""
    n = 10
    segs = [g for g in d.spine.segs if g.kind in ("tail", "body")]
    total = sum(g.len for g in segs)
    u0, u1 = 0.97, 0.3                            # Schulter -> Schwanzansatz (Rumpf + vorderer Schwanz)
    step = (u0 - u1) * total / (n - 1)
    for i in range(n):
        t = i / (n - 1)
        u = u0 - (u0 - u1) * t
        q = along(d, ("tail", "body"), u)
        k = 1.0 - 0.45 * t
        hgt = 0.6 * k
        ln = step * 1.08
        fr = Frame(q["pos"], pitch(q["a"]))
        top = q["h"] / 2
        d.wedge(f"nspine{i}", (ln, 0.34 * k, hgt), (0.0, 0, top + hgt / 2 - 0.05), "gd", q["joint"], frame=fr)
        d.box(f"nspcap{i}", (0.1, 0.36 * k, hgt * 0.5), (-ln / 2 + 0.05, 0, top + hgt * 0.7), "gdd",
              q["joint"], frame=fr, lod=LOD_DETAIL)


def barrel_belly(d):
    """Tief hängender Fassbauch zwischen den Beinen (macht den Rumpf tonnenförmig)."""
    q = along(d, ("body",), 0.55)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("barrel", (1.9, q["w"] * 0.9, 0.5), (0, 0, -q["h"] / 2 - 0.12), "g", q["joint"], frame=fr)
    d.box("barrelb", (1.7, q["w"] * 0.7, 0.06), (0, 0, -q["h"] / 2 - 0.38), "b", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"barrelr{side}", (1.6, 0.04, 0.2), (0, s * q["w"] * 0.46, -q["h"] / 2 - 0.1), "gl", q["joint"],
              frame=fr)


RECIPE = dict(
    id="Argentinosaurus",
    plan="Sauropod",
    # Grösse: zweitgrösster Sauropode (nach Dreadnoughtus). Nur hier ändern.
    base_scale=1.2,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.6, body_len=3.0, neck_len=2.9, hip_x=-1.3,
                        back_z=2.6, body_rise=0.35, body_curve=1.0, body_arch=0.35, body_w=2.4, body_h=2.3,
                        tail_base=1.2, tail_end=0.14, tail_lift=-0.9, tail_bend=1.2, neck_angle=40, neck_bend=-2,
                        neck_w=1.1, neck_end=0.48),
        tail_joints=3, neck_joints=2, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    head=C(sauropod_head, scale=0.55, arch=0.3, snout=1.0, tilt=-18),
    limbs=[
        C(quad_legs, stride=5,
          hind=dict(scale=0.99, thick=1.6, thigh=0.9, shin=0.8, meta=0.4, knee=-8, ankle=8, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.55, thigh=1.0, shin=0.9, meta=0.45, knee=5, ankle=-5, foot="pillar", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.3, role="gd", seed=4, top=False),
    ],
    # Oberschenkel als Säule (Runde 1), dazu Säge-Rücken und Fassbauch
    extras=[leg_shape(hind=dict(thighU=(0.58, 0.84, 1.3), thighD=(0.7, 0.9, 1.0), foot=1.15),
                      front=dict(thighU=(0.6, 0.86, 1.25), thighD=(0.72, 0.9, 1.0), foot=1.15)),
            neural_spines, barrel_belly],
)


def build():
    return assemble(RECIPE)
