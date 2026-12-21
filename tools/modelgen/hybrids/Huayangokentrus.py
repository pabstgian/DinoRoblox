"""Huayangokentrus – Hybrid aus Huayangosaurus und Kentrosaurus (Stärke: Rückschaden).
Bauplan Armored (Stegosaurier-Vierbeiner).

Konzept: "Stachel-Igel". Ein Stegosaurier, der rundum in Stacheln steckt: vorne die kleinen gelben
Huayangosaurus-Platten, ab der Hüfte stehen die langen Kentrosaurus-Stacheln nicht mehr einzeln, sondern als
gespreizte Paare (von vorne ein V-Kranz), an der Schulter ein Fächer aus drei Stacheln je Seite und entlang der
Flanken eine Reihe kurzer Seitenstacheln. Wer zubeisst, sticht sich.

Eltern-Merkmale:
- Huayangosaurus: kurzer, tiefer, grösserer Kopf mit dunklem Schnabel, kleine gelbe Plattenreihe auf Hals und
  Schultern, zwei Schulterstachel-Paare, mauve Haut.
- Kentrosaurus: lange weisse Stacheln auf Hüfte und Schwanz, grosser Schulterstachel, Thagomizer mit drei
  Paaren, langer Schwanz, sandbraun-rote Färbung.
Hybrid-Eigenheit: V-Paare statt Einzelstacheln (Stachelkranz von vorne), Dreier-Fächer an der Schulter,
Flankenstacheln in einer Reihe – die Silhouette ist von allen Seiten gezackt.
Stärke: Rückschaden – jeder Angreifer trifft auf Stacheln.
Palette: Rosé-Braun (Mischung aus Huayangosaurus-Mauve und Kentrosaurus-Sand), gelbe Huayangosaurus-Platten,
weinrote Kentrosaurus-Stachelsockel und Streifen, türkise Huayangosaurus-Augen.
"""
import math
import re
from lib import *
from lib.features import _rotate
from hybrids._q5_tools import autolod, diet

PAL = palette(
    (0.66, 0.48, 0.48),            # g  Rosé-Braun
    light=(0.80, 0.64, 0.60),
    dark=(0.95, 0.78, 0.30),       # gd Gelb (Huayangosaurus-Platten)
    darker=(0.42, 0.16, 0.20),     # gdd Weinrot (Kentrosaurus): Stachelsockel, Schnabel
    belly=(0.95, 0.89, 0.76),
    eye=(0.35, 0.88, 0.92),
    teeth=(0.96, 0.95, 0.90),
)


def trim_low(d):
    """Seitenstreifen jedes zweiten Segments nur bei detail=full (wie bei den Eltern)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL


def v_spikes(d, n=6, u_from=0.08, u_to=0.62, height=1.2, spread=28.0):
    """Kentrosaurus-Stacheln als gespreizte Paare (V) auf Hüfte und Schwanz: Sockel (gdd) + Pyramide (w)."""
    for i in range(n):
        t = i / max(1, n - 1)
        u = u_from + (u_to - u_from) * t
        q = along(d, ("tail", "body"), u)
        H = height * (0.55 + 0.45 * math.sin(math.pi * min(1.0, 0.25 + 0.75 * t)))
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.2, q["h"] / 2 - 0.04)))
            dv = R(q["a"], (-0.28, s * math.sin(math.radians(spread)), math.cos(math.radians(spread))))
            d.box(f"vsk{i}{sd}", (0.2 * H, 0.16, 0.12 * H), base, "gdd", q["joint"], rot=pitch(q["a"]))
            d.spike(f"vsp{i}{sd}", (0.24 * H, 0.14), H, base, dv, "w", q["joint"])


def flank_spikes(d, us=(0.25, 0.55), length=0.55):
    """Kurze Seitenstacheln entlang der Flanken (Hybrid)."""
    for i, u in enumerate(us):
        q = along(d, ("body",), u)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, -q["h"] * 0.05)))
            d.spike(f"fsp{i}{sd}", 0.16, length, pos, R(q["a"], (-0.35, s * 1.0, -0.1)), "w", q["joint"])


def shoulder_fan(d):
    """Dreier-Fächer je Schulter: Kentrosaurus-Hauptstachel waagrecht nach aussen, zwei Huayangosaurus-Stacheln
    nach oben-hinten und nach unten-hinten gefächert."""
    q = along(d, ("body",), 0.8)
    for sd, s in SIDES:
        start = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.46, q["h"] * 0.05)))
        for k, (ln, base, dv) in enumerate(((1.5, 0.2, (-0.35, s * 1.0, 0.15)),
                                            (0.85, 0.14, (-0.6, s * 0.7, 0.55)),
                                            (0.75, 0.13, (-0.55, s * 0.8, -0.35)))):
            curved_horn(d, f"shf{k}{sd}", start, R(q["a"], dv), ln, base, 1 if k else 2, 4, None, "gd", "w", "gdd",
                        q["joint"], collar=(k == 0))


RECIPE = dict(
    id="Huayangokentrus",
    plan="Armored",
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.3, body_len=2.4, neck_len=0.85, hip_x=-0.8,
                        back_z=2.25, body_rise=-0.6, body_curve=1.0, body_arch=0.3, body_w=1.1, body_h=1.2,
                        tail_base=0.72, tail_end=0.14, tail_lift=-0.2, tail_bend=0.9, neck_angle=-10, neck_bend=3,
                        neck_w=0.56, neck_end=0.5),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.88, scales_on=(),
        roles=dict(top="gdd", stripe="gdd"),
    ),
    # Huayangosaurus-Kopf: kurz, tief, gross
    head=C(beak_head, scale=0.6, snout=0.85, height=1.1, tilt=-6, jaw_open=8, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.94, thick=1.05, shin=0.95, meta=0.5, knee=-16, ankle=16, foot="pillar", toes=3),
          front=dict(scale=0.75, thick=0.95, shin=0.9, meta=0.45, knee=18, ankle=-10, foot="pillar", toes=3)),
    ],
    features=[
        # kleine gelbe Huayangosaurus-Platten vorne
        C(back_plates, n=6, kinds=("body", "neck"), u_from=0.5, u_to=0.94, height=1.0, peak=0.35, parts=3, lean=6,
          min_h=0.45, role="gd", tip_role="gdd", vein_role="gl"),
        C(tail_spikes, pairs=3, length=1.0, base=0.11, u_from=0.03, u_to=0.2, out=42, back=25),
    ],
    extras=[v_spikes, flank_spikes, shoulder_fan, trim_low, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
