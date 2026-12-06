"""Lava-Dimetrodon – Dimetrodon-Form in schwarzem Basalt, Rueckensegel mit gluehenden Lavaadern (Neon), Magmarisse
auf Rumpf und Schwanz, gluehende Augen."""
from lib import *

BASE = load_recipe("Dimetrodon")


def lava_veins(d):
    """Gluehende Adern in jeder Segelbahn (Neon), nach oben schmaler."""
    n = 9
    segs = [s for s in d.spine.segs if s.kind in ("body", "neck")]
    total = sum(s.len for s in segs) * 0.98
    L = total / n
    for i in range(n):
        t = (i + 0.5) / n
        q = along(d, ("body", "neck"), 0.98 * t)
        f = 1 - abs(2 * t - 1) ** 1.2
        H = max(0.12, 2.0 * f)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.04)))
        fr = Frame(top, pitch(q["a"]))
        d.box(f"vein{i}", (L * 0.55, 0.1, H * 0.72), (-L * 0.05, 0, H * 0.4), "am", q["joint"], frame=fr,
              material="Neon")


RECIPE = derive(
    BASE, id="LavaDimetrodon",
    palette=palette((0.27, 0.22, 0.21), light=(0.44, 0.34, 0.30), dark=(0.15, 0.12, 0.12), darker=(0.07, 0.05, 0.05),
                    belly=(0.62, 0.20, 0.08), mouth=(0.95, 0.38, 0.08), eye=(1.0, 0.55, 0.05),
                    gl=(1.0, 0.50, 0.10), am=(1.0, 0.62, 0.10), teeth=(1.0, 0.93, 0.78)),
    add_features=[
        C(spots, kinds=("body", "tail"), n=10, size=0.2, role="am", material="Neon", seed=11, lod=LOD_CORE,
          u_from=0.05, u_to=0.95),
    ],
    extras=[lava_veins],
)


def build():
    return assemble(RECIPE)
