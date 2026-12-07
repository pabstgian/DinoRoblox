"""Desmatokylus – Desmatosuchus + Ankylosaurus: Stachel-Untertasse.

Konzept: extrem flacher, breiter Spreizbeiner, der Panzer reicht seitlich weit über die Beine hinaus wie eine
Untertasse mit Stachelrand. Aus den Schultern wachsen zwei Paar riesige, geschwungene Stacheln schräg nach
oben-hinten, höher als das ganze Tier – wie ein Geweih über dem flachen Körper.
Eltern-Merkmale:
  Desmatosuchus – Aetosaurier-Panzer aus gekielten Schildreihen, zwei Paar lange Schulterstacheln,
                  Schaufelschnauze, kurze Spreizbeine.
  Ankylosaurus  – Keulenschwanz, Kegelknubbel auf den Platten, Seitenstacheln rundum, Schädelhörner, breiter
                  Schnabelkopf.
Hybrid-Eigenheit: Untertassen-Panzer (Seitenschürze über den Beinen) und riesige aufgestellte Schulter-
"Geweih"-Stacheln. Rückschaden = Stärke.
Bauplan Sprawler."""
from lib import *
from lib.core import mmul, mvec


def carapace(d, n=6):
    """Aetosaurier-Panzer: 2 gekielte Mittelschilde mit Knubbel + breite Seitenschürze mit Randstachel."""
    for i in range(n):
        u = 0.36 + 0.62 * i / (n - 1)
        q = along(d, ("body", "tail"), u)
        j = q["joint"]
        w, h = q["w"], q["h"]
        sz = 0.62 * (0.45 + 0.55 * min(1.0, w / 1.6))
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * w * 0.2, h / 2 + 0.03)))
            rr = mmul(pitch(q["a"]), roll(-s * 6))
            d.add(f"cpm{i}{sd}", "box", (sz * 0.95, w * 0.38, 0.09), pos, rr, "gd" if i % 2 == 0 else "gdd", j)
            d.add(f"cpk{i}{sd}", "pyramid", (sz * 0.5, sz * 0.4, sz * 0.45),
                  vadd(pos, mvec(rr, (0, 0, 0.04 + sz * 0.22))), rr, "b", j, lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)
            # Schürze: flache Platte weit nach aussen
            pos = vadd(q["pos"], R(q["a"], (0, s * (w * 0.5 + 0.25), h * 0.2)))
            rr = mmul(pitch(q["a"]), roll(-s * 14))
            d.add(f"cps{i}{sd}", "box", (sz * 1.05, 0.62, 0.08), pos, rr, "gdd" if i % 2 == 0 else "gd", j)
            tip = vadd(q["pos"], R(q["a"], (0, s * (w * 0.5 + 0.55), h * 0.12)))
            d.spike(f"cpsp{i}{sd}", sz * 0.4, 0.55 * (0.6 + 0.4 * min(1.0, w / 1.6)), tip,
                    R(q["a"], (-0.25, s * 1.0, 0.0)), "b", j)


def skull_horns(d):
    """Ankylosaurus-Schädelhörner."""
    horns(d, where="skull", length=0.5, base=0.17, segs=1, up=-5, out=60, curve=0, role="gdd", tip_role="b")


PAL = palette(
    (0.72, 0.40, 0.20),          # g  Rost-Orange
    light=(0.90, 0.62, 0.36),
    dark=(0.24, 0.15, 0.11),     # gd Panzer Schwarzbraun
    darker=(0.12, 0.08, 0.07),
    belly=(0.97, 0.91, 0.76),    # b  Stacheln knochenweiss
    belly_dark=(0.80, 0.68, 0.50),
    mouth=(0.86, 0.46, 0.46),
    eye=(0.55, 0.95, 0.30),
)

RECIPE = dict(
    id="Desmatokylus",
    plan="Sprawler",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.8, body_len=2.9, neck_len=0.45, hip_x=-1.3,
                        back_z=1.1, body_rise=0.0, body_curve=1.0, body_arch=0.06, body_w=2.3, body_h=0.75,
                        tail_base=0.75, tail_end=0.24, tail_lift=-0.1, tail_bend=1.0, neck_angle=2, neck_w=0.85,
                        neck_end=0.7),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.86, stripes_on=("tail",), scales_on=(),
        top_stripe=False, muscles_on=("body",),
    ),
    head=C(beak_head, scale=0.62, snout=0.9, width=1.55, height=0.8, tilt=-4, jaw_open=10, duck=True,
           teeth="blunt", beak_role="bd"),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=0.55, thick=1.25, hip_a=-15, knee=-60, ankle=70, foot="hoof", toes=3),
          front=dict(scale=0.52, thick=1.2, hip_a=-15, knee=45, ankle=-30, foot="hoof", toes=3)),
    ],
    features=[
        # zwei Paar riesige Schulterstacheln, steil nach oben-hinten-aussen geschwungen
        C(shoulder_spikes, n=2, u=0.9, spacing=0.75, length=3.0, base=0.32, out=40, back=25, up=58, role="w",
          body_role="b", collar_role="gdd", segs=3),
        C(club_tail, size=0.8, role="gd", knob_role="b"),
    ],
    extras=[carapace, skull_horns],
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
