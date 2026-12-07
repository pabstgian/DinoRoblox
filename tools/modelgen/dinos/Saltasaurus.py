"""Saltasaurus – der Panzer-Sauropode: klein (kleinstes base_scale), niedrig und breit wie eine Schildkröte.
Unterscheidet sich von den Verwandten durch: Rücken und Schwanz voller Knochenplatten mit hohen Kegelknubbeln
(drei Reihen + Flankenknöchelchen), sehr breiter, flacher Rumpf, kurze stämmige Beine, kurzer, tief getragener
Hals, kurzer Schwanz. (Camarasaurus: hoch, S-Hals, Kastenkopf, glatt; alle anderen: lange Beine, ohne Panzer.)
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


def osteoderms(d):
    """Grosse ovale Panzerplatten mit hellem Kegelknubbel über Rumpf und Schwanz: Mittelreihe (sehr dunkel) und je
    eine Reihe an der Rückenkante (dunkel), versetzt; bei jeder zweiten Position kleine Knöchelchen an der Flanke.
    Die Segmente sind Quader -> Platten auf der Oberseite bzw. Seitenfläche, nicht auf einem Kreis."""
    n = 9
    for i in range(n):
        t = i / (n - 1)
        u = 0.97 - 0.82 * t                       # vorne (Schulter) -> hinten (Schwanz)
        q = along(d, ("tail", "body"), u)
        w, h = q["w"], q["h"]
        sz = 0.5 * (0.5 + 0.5 * min(1.0, w / 1.4))
        off = 0.08 if i % 2 else -0.08            # versetzt (Mosaik)
        # (Name, y, z, Kippung um X, Grössenfaktor, Plattenrolle)
        spots = [("m", 0.0, h / 2 + 0.07, 0.0, 1.0, "gdd")]
        for sd, s in SIDES:
            spots.append((f"e{sd}", s * w * 0.36, h / 2 + 0.06, -s * 18.0, 0.8, "gd"))
            if i % 2:
                spots.append((f"f{sd}", s * (w / 2 + 0.04), h * 0.18, -s * 90.0, 0.5, "gl"))
        for nm, y, z, rl, f, plate in spots:
            fr = Frame(vadd(q["pos"], R(q["a"], (off, y, z))), rot(pitch(q["a"]), roll(rl)))
            bs = sz * f
            lod = LOD_DETAIL if f < 0.6 else LOD_CORE
            d.box(f"ost{i}{nm}", (bs * 1.2, bs, 0.09), (0, 0, 0), plate, q["joint"], frame=fr, lod=lod)
            d.pyramid(f"ostk{i}{nm}", (bs * 0.62, bs * 0.58, bs * 0.95), (0, 0, 0.045 + bs * 0.47), "b",
                      q["joint"], frame=fr, lod=lod)


PAL = palette(
    (0.74, 0.62, 0.46),          # g  Sandbraun
    dark=(0.50, 0.38, 0.26),
    darker=(0.30, 0.20, 0.14),
    belly=(0.95, 0.90, 0.78),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.55, 0.80, 0.30),
    stripe=(0.62, 0.34, 0.22),
)

RECIPE = dict(
    id="Saltasaurus",
    plan="Sauropod",
    # Grösse: klar der Kleinste der Sauropoden (Zwerg-Titanosaurier). Nur hier ändern.
    base_scale=0.58,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=2.5, body_len=2.6, neck_len=1.45, hip_x=-1.1,
                        back_z=1.75, body_rise=0.05, body_curve=1.0, body_arch=0.18, body_w=2.15, body_h=1.35,
                        tail_base=1.0, tail_end=0.18, tail_lift=-0.3, tail_bend=1.0, neck_angle=26, neck_bend=-2,
                        neck_w=0.95, neck_end=0.62),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("neck",), scales_on=(), muscles_on=(),
    ),
    head=C(sauropod_head, scale=0.72, arch=0.0, snout=0.85, width=1.2, tilt=-10),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=0.76, thick=1.45, thigh=0.85, shin=0.75, meta=0.42, knee=-10, ankle=10, foot="pillar", toes=3),
          front=dict(scale=0.7, thick=1.4, thigh=0.9, shin=0.8, meta=0.46, knee=6, ankle=-6, foot="pillar", toes=3)),
    ],
    features=[],
    # Panzerknubbel + stämmige Säulen-Oberschenkel (Runde 1)
    extras=[osteoderms,
            leg_shape(hind=dict(thighU=(0.62, 0.85, 1.25), thighD=(0.74, 0.9, 1.0)),
                      front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
