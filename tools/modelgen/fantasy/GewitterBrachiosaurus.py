"""Gewitter-Brachiosaurus (Fantasy, Basis Brachiosaurus): Sturmwolken-Haut, leuchtend gelbe Neon-Blitzzacken auf
Rücken und Hals, Blitzfunken-Flecken und zwei Blitzantennen auf dem Kopf."""
import math
from lib import *

BASE = load_recipe("Brachiosaurus")


def _n(v):
    l = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / l for c in v)


def neon_spike(d, name, start, direction, length, base, j):
    dv = _n(direction)
    center = vadd(start, tuple(c * length / 2 for c in dv))
    d.pyramid(name, (base, base, length), center, "am", j, rot=rot_to_dir(dv), material="Neon")


def storm_bolts(d):
    # Blitzzacken auf dem Rücken: wechselnd nach links/rechts gekippt (Zickzack)
    for i in range(7):
        u = 0.1 + 0.85 * i / 6
        q = along(d, ("tail", "body"), u)
        h = 1.05 - 0.45 * abs(i - 3) / 3
        s = 1 if i % 2 == 0 else -1
        start = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + 0.05)))
        neon_spike(d, f"bolt{i}", start, (-0.15, s * 0.45, 1.0), h, 0.27, q["joint"])
    # Zickzack-Blitz an jeder Halsseite
    for sd, s in SIDES:
        for k in range(4):
            q = along(d, "neck", 0.12 + 0.24 * k)
            off = (0.12 if k % 2 == 0 else -0.12)
            a = q["a"] + (28 if k % 2 == 0 else -28)
            pos = vadd(q["pos"], R(q["a"], (off, s * (q["w"] / 2 + 0.02), 0.0)))
            d.box(f"nbolt{sd}{k}", (0.1, 0.05, 0.42), pos, "am", q["joint"], rot=pitch(a), material="Neon")
    # zwei Blitzantennen auf dem Kopf
    hk = d.head
    for sd, s in SIDES:
        start = hk.anchors[f"brow_{sd}"]
        neon_spike(d, f"ant{sd}", start, hk.dir((-0.3, s * 0.35, 1.0)), 0.6 * hk.scale + 0.05, 0.12, "Head")


PAL = palette(
    (0.28, 0.32, 0.45),          # g  Gewitterwolke
    dark=(0.16, 0.19, 0.30),
    darker=(0.08, 0.10, 0.18),
    belly=(0.66, 0.72, 0.84),
    mouth=(0.55, 0.38, 0.62),
    eye=(1.0, 0.92, 0.22),
    teeth=(0.92, 0.95, 1.0),
)

RECIPE = derive(
    BASE, id="GewitterBrachiosaurus", palette=PAL,
    add_features=[C(spots, kinds=("body", "tail"), n=10, size=0.2, role="am", seed=7, material="Neon",
                    lod=LOD_CORE, top=False)],
    extras=[storm_bolts],
)


def build():
    return assemble(RECIPE)
