"""Spinokylus – Hybrid aus Spinosaurus und Ankylosaurus (Stärke: Panzer-Segel, stark in Wasser-Arenen).
Breiter, flacher Ankylosaurus-Panzerkörper (Armored: vier Säulenbeine, Keulenschwanz) mit dem langen
Krokodil-Maul samt Rosetten-Spitze des Spinosaurus und einem hohen Rückensegel. Auf den Flanken Reihen von
Panzerplatten und Stacheln. Türkis mit orangem Segel und roten Streifen. Bauplan Armored.
"""
from lib import *
from lib.core import mmul, mvec

A = load_recipe("Spinosaurus")
B = load_recipe("Ankylosaurus")

PAL = palette(
    (0.26, 0.54, 0.56),            # g  Spino-Türkis
    light=(0.95, 0.64, 0.26),      # gl Segel-Orange
    dark=(0.72, 0.30, 0.16),       # gd Rot-Orange: Segel, Streifen, Keule
    darker=(0.18, 0.15, 0.17),     # gdd Panzerbasis
    belly=(0.92, 0.86, 0.68),
    belly_dark=(0.84, 0.76, 0.60),  # bd Knochen: Stacheln, Kegel
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.78, 0.12),
)


def flank_armor(d, n=4):
    """Panzerplatten mit Kegeln auf beiden Seiten des Rückens (die Mitte bleibt fürs Segel frei) + Stacheln."""
    for i in range(n):
        u = 0.1 + 0.8 * i / (n - 1)
        q = along(d, "body", u)
        sz = 0.5
        j = q["joint"]
        for sd, s in SIDES:
            rr = mmul(pitch(q["a"]), roll(-s * 30))
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.36, q["h"] / 2 - 0.02)))
            d.add(f"fa{i}{sd}", "box", (sz * 1.1, sz * 0.8, 0.1), pos, rr, "gd" if i % 2 == 0 else "gdd", j)
            d.add(f"fak{i}{sd}", "pyramid", (sz * 0.45, sz * 0.45, sz * 0.7), vadd(pos, mvec(rr, (0, 0, 0.05 + sz * 0.35))),
                  rr, "bd", j)
            p2 = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.3)))
            d.spike(f"fas{i}{sd}", sz * 0.5, 0.6, p2, R(q["a"], (-0.3, s * 1.0, 0.3)), "bd", j)


RECIPE = hybrid(
    A, B, id="Spinokylus", plan="Armored", head="a", spine="b", limbs="b",
    features=[
        C(sail, kinds=("body",), u_from=0.02, u_to=0.98, height=2.3, n=7, profile="arc", role="gl", role2="gd",
          spine_role="gdd", edge_role="gdd"),
        C(club_tail, size=0.8, role="gd", knob_role="bd"),
    ],
    palette=PAL,
    head_kw=dict(scale=0.9, snout=1.25, width=0.95, tilt=-6, jaw_open=14),
    spine_kw=dict(),
    extras=[A["extras"][0], flank_armor],
)
RECIPE["base_scale"] = 0.95


def build():
    return assemble(RECIPE)
