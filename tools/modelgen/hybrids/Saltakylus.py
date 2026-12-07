"""Saltakylus – Saltasaurus + Ankylosaurus: Skorpion-Sauropode.

Konzept: kleiner, breiter, schildkrötenflacher Panzer-Sauropode mit gepanzertem Langhals. Der Schwanz steigt
hinter der Hüfte steil auf und biegt sich wie ein Skorpionstachel über den Rücken nach vorne; an seinem Ende hängt
die Knochenkeule über dem Rücken, bereit zum Zuschlagen.
Eltern-Merkmale:
  Saltasaurus  – Panzerplatten mit hohen Kegelknubbeln in drei Reihen, breiter flacher Rumpf, stämmige kurze
                 Säulenbeine, Sauropoden-Kopf.
  Ankylosaurus – Keulenschwanz, Schädel- und Wangenhörner, lange Seitenstacheln an den Flanken.
Hybrid-Eigenheit: Skorpion-Schwanz (Keule über dem Rücken) und ringförmig gepanzerter Hals
(Stärke "gepanzerter Langhals").
Bauplan Sauropod."""
from lib import *


def leg_shape(hind, front=None):
    """Bein-Quader nachformen (aus den Sauropoden kopiert): stämmige Säulen-Oberschenkel."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def scorpion_path():
    """Rumpf + Hals aus spine_path, Schwanz von Hand als Bogen über den Rücken (Spitze zuerst)."""
    base = spine_path(n_tail=1, n_body=3, n_neck=3, tail_len=0.5, body_len=2.5, neck_len=2.2, hip_x=-1.0,
                      back_z=1.65, body_rise=0.15, body_curve=1.0, body_arch=0.2, body_w=2.05, body_h=1.3,
                      tail_base=0.9, tail_end=0.9, tail_lift=0.0, neck_angle=36, neck_bend=-5, neck_w=0.95,
                      neck_end=0.6)
    tail = [(-0.15, 3.55), (-0.75, 4.05), (-1.45, 4.05), (-1.95, 3.55), (-2.05, 2.8), (-1.75, 2.1)]
    pts = tail + list(base["pts"][1:])
    wh_tail = [(0.3, 0.3), (0.38, 0.38), (0.48, 0.48), (0.6, 0.6), (0.74, 0.74), (0.9, 0.85)]
    wh = wh_tail + list(base["wh"][1:])
    return dict(pts=pts, wh=wh, n_tail=6, n_body=3, n_neck=3)


def plates(d, n=6):
    """Saltasaurus-Platten (Mittelreihe + Kantenreihen) mit hohen Kegelknubbeln über dem Rumpf."""
    for i in range(n):
        t = i / (n - 1)
        q = along(d, ("body",), 0.95 - 0.9 * t)
        w, h = q["w"], q["h"]
        sz = 0.55
        off = 0.08 if i % 2 else -0.08
        spots_ = [("m", 0.0, h / 2 + 0.07, 0.0, 1.0, "gdd")]
        for sd, s in SIDES:
            spots_.append((f"e{sd}", s * w * 0.36, h / 2 + 0.06, -s * 22.0, 0.8, "gd"))
        for nm, y, z, rl, f, plate in spots_:
            fr = Frame(vadd(q["pos"], R(q["a"], (off, y, z))), rot(pitch(q["a"]), roll(rl)))
            bs = sz * f
            d.box(f"ost{i}{nm}", (bs * 1.2, bs, 0.1), (0, 0, 0), plate, q["joint"], frame=fr)
            d.pyramid(f"ostk{i}{nm}", (bs * 0.62, bs * 0.58, bs * 1.0), (0, 0, 0.05 + bs * 0.5), "b",
                      q["joint"], frame=fr, lod=LOD_CORE if nm == "m" else LOD_DETAIL)


def side_spikes(d, n=3):
    """Lange Ankylosaurus-Seitenstacheln an den Flanken."""
    for i in range(n):
        q = along(d, ("body",), 0.15 + 0.7 * i / (n - 1))
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.1)))
            d.spike(f"osp{i}{sd}", 0.26, 0.85, pos, R(q["a"], (-0.3, s * 1.0, 0.05)), "w", q["joint"])


def neck_rings(d, n=5):
    """Ringpanzer am Hals: je Position ein Kragen (oben + Seiten) mit Knubbel."""
    for i in range(n):
        q = along(d, ("neck",), 0.08 + 0.84 * i / (n - 1))
        fr = Frame(q["pos"], pitch(q["a"]))
        w, h = q["w"], q["h"]
        d.box(f"nring{i}", (0.26, w * 1.18, h * 0.55), (0, 0, h * 0.28), "gd", q["joint"], frame=fr)
        d.pyramid(f"nringk{i}", (0.2, 0.2, 0.24), (0, 0, h * 0.56 + 0.12), "b", q["joint"], frame=fr,
                  lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)


def tail_rings(d, n=5):
    """Panzerringe auf dem Skorpion-Schwanz (gegliedert)."""
    for i in range(n):
        q = along(d, ("tail",), 0.12 + 0.8 * i / (n - 1))
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tring{i}", (0.18, q["w"] * 1.15, q["h"] * 1.12), (0, 0, 0), "gdd", q["joint"], frame=fr)
        d.pyramid(f"tringk{i}", (0.18, 0.18, 0.24), (0, 0, q["h"] * 0.56 + 0.1), "b", q["joint"], frame=fr,
                  lod=LOD_DETAIL)


PAL = palette(
    (0.56, 0.66, 0.74),          # g  Eisblau-Grau
    light=(0.78, 0.86, 0.92),
    dark=(0.22, 0.30, 0.48),     # gd Marine: Platten, Ringe
    darker=(0.10, 0.13, 0.22),
    belly=(0.98, 0.94, 0.84),    # b  Knubbel knochenweiss
    mouth=(0.84, 0.42, 0.46),
    eye=(1.0, 0.70, 0.12),
)

RECIPE = dict(
    id="Saltakylus",
    plan="Sauropod",
    base_scale=0.8,
    palette=PAL,
    spine=dict(path=scorpion_path(), tail_joints=3, neck_joints=3, belly_from=6, hip_u=0.2, shoulder_u=0.85,
               stripes_on=(), scales_on=(), muscles_on=("body",)),
    head=C(sauropod_head, scale=0.78, arch=0.0, snout=0.85, width=1.25, tilt=-14),
    limbs=[
        # Hüfte explizit: der Skorpion-Schwanz liegt über der Hüfte (at_x fände sonst den Schwanz)
        C(quad_legs, stride=7, hip=(-0.45, 0.9, 1.3),
          hind=dict(scale=0.78, thick=1.45, thigh=0.85, shin=0.75, meta=0.42, knee=-10, ankle=10, foot="pillar", toes=3),
          front=dict(scale=0.74, thick=1.4, thigh=0.9, shin=0.8, meta=0.46, knee=6, ankle=-6, foot="pillar", toes=3)),
    ],
    features=[
        C(club_tail, size=0.78, role="gd", knob_role="w", handle=False),
        C(horns, where="skull", length=0.45, base=0.15, segs=1, up=-5, out=60, curve=0, role="gdd", tip_role="w"),
        C(horns, where="cheek", length=0.28, base=0.12, segs=1, up=-35, out=70, curve=0, role="gdd", tip_role="w"),
    ],
    extras=[plates, side_spikes, neck_rings, tail_rings,
            leg_shape(hind=dict(thighU=(0.62, 0.85, 1.25), thighD=(0.74, 0.9, 1.0)),
                      front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))],
)


def autolod(d, keep=158):
    """extra (zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens keep Teile hat."""
    core = [p for p in d.parts if p.lod <= LOD_CORE]
    per = {}
    for p in core:
        per[p.joint] = per.get(p.joint, 0) + 1
    for p in sorted(core, key=lambda p: p.volume):
        if d.count(1) <= keep:
            break
        if per[p.joint] > 1:
            p.lod = LOD_DETAIL
            per[p.joint] -= 1


RECIPE["extras"].append(autolod)


def build():
    return assemble(RECIPE)
