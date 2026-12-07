"""Ankyraptor – Hybrid aus Ankylosaurus und Velociraptor (Stärke: schneller Panzer mit Keulenschwanz).
Flinker Velociraptor-Körper (Raptor-Plan, Sichelkralle, Federarme) in Panzerrüstung: Reihe hoher Rücken-
platten mit Kegeln, seitliche Stacheln, Hörnchen an Schädel und Wangen und eine Keule am Schwanzende.
Steingrau-Sand mit orangebraunen Platten.
"""
from lib import *
from lib.core import mmul, mvec

A = load_recipe("Ankylosaurus")
B = load_recipe("Velociraptor")

PAL = palette(
    (0.64, 0.56, 0.44),            # g  Stein-Sand
    light=(0.82, 0.72, 0.54),
    dark=(0.68, 0.44, 0.24),       # gd Ankylo-Orange: Platten, Keule
    darker=(0.22, 0.16, 0.12),     # gdd Panzerbasis
    belly=(0.92, 0.85, 0.68),
    eye=(1.0, 0.82, 0.12),
)


def shell(d, n=5):
    """Rückenpanzer: dicke Platte + Kegel in der Mittelreihe und lange, leicht aufgestellte Seitenstacheln."""
    for i in range(n):
        u = 0.12 + 0.82 * i / (n - 1)
        q = along(d, ("body", "tail"), u)
        sz = 0.5 * (0.55 + 0.45 * min(1.0, q["w"] / 0.9))
        j, rr = q["joint"], pitch(q["a"])
        pos = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + 0.04)))
        d.add(f"osd{i}", "box", (sz * 1.15, sz * 0.95, 0.12), pos, rr, "gd" if i % 2 == 0 else "gl", j)
        kh = sz * 0.95
        d.add(f"osk{i}", "pyramid", (sz * 0.6, sz * 0.6, kh), vadd(pos, mvec(rr, (0, 0, 0.06 + kh / 2))), rr, "bd",
              j)
        for sd, s in SIDES:
            p = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.35)))
            d.spike(f"osp{i}{sd}", sz * 0.5, 0.55 * (0.7 + 0.3 * min(1.0, q["w"])), p,
                    R(q["a"], (-0.3, s * 1.0, 0.3)), "bd", j)


RECIPE = hybrid(
    A, B, id="Ankyraptor", plan="Raptor", head="b", spine="b", limbs="b",
    features=[
        C(club_tail, size=0.62, role="gd", knob_role="bd"),
        C(horns, where="skull", length=0.32, base=0.13, segs=1, up=-10, out=65, curve=0, role="gdd", tip_role="bd"),
        C(horns, where="cheek", length=0.22, base=0.1, segs=1, up=-35, out=70, curve=0, role="gdd", tip_role="bd"),
    ],
    palette=PAL,
    spine_kw=dict(scales_on=(), muscles_on=()),
    extras=[shell],
)
RECIPE["base_scale"] = 0.9


def build():
    return assemble(RECIPE)
