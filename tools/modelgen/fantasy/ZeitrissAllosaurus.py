"""Zeitriss-Allosaurus (Secret) – Allosaurus-Form in Nachtviolett, dazu leuchtende Zeit-Risse auf der Haut,
Kristallzacken auf dem Rücken und ein schwebender Zeitring (Uhr mit Zeigern) über dem Rücken.
Basis: Allosaurus (src/shared/Data/FantasyDinos.luau, Thema "Zeitriss")."""
import math
from lib import *

BASE = load_recipe("Allosaurus")

PAL = palette(
    (0.36, 0.28, 0.58),            # g  Nachtviolett
    light=(0.58, 0.50, 0.82),
    dark=(0.18, 0.14, 0.34),
    darker=(0.08, 0.06, 0.18),
    belly=(0.74, 0.80, 0.92),
    belly_dark=(0.56, 0.62, 0.78),
    mouth=(0.86, 0.36, 0.62),
    teeth=(0.90, 0.98, 1.0),
    eye=(0.30, 1.00, 0.95),        # am  Zeit-Cyan (leuchtet)
)


def neon(p):
    p.material = "Neon"
    return p


def time_rift(d):
    """Zeitring über dem Rücken (Neon) + Zeiger, Risse und Kristalle auf dem Rücken."""
    j = "Body"
    hip = d.anchors["hip"]
    top = d.spine.at_x(hip[0] + 0.9)["pos"][2] + 0.9
    cx, cz, r = hip[0] + 0.9, top + 0.9, 0.95
    n = 10
    pts = [(cx + r * math.sin(2 * math.pi * k / n), 0.0, cz + r * math.cos(2 * math.pi * k / n)) for k in range(n)]
    for k in range(n):
        neon(d.beam(f"ring{k}", pts[k], pts[(k + 1) % n], 0.09, 0.09, "am", j, extend=0.03))
    neon(d.beam("handL", (cx, 0, cz), (cx, 0, cz + 0.68), 0.07, 0.07, "gl", j))
    neon(d.beam("handS", (cx, 0, cz), (cx + 0.4, 0, cz - 0.22), 0.07, 0.07, "gl", j))
    # Zeit-Risse als leuchtende Streifen auf den Flanken (Zickzack aus zwei Blöcken)
    for k, u in enumerate((0.25, 0.55, 0.85)):
        q = along(d, ("body",), u)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0.0, s * (q["w"] / 2 + 0.01), 0.0)))
            neon(d.add(f"rift{k}{sd}a", "box", (0.07, 0.03, 0.42), pos, pitch(q["a"] + 18), "am", q["joint"]))
            pos2 = vadd(q["pos"], R(q["a"], (0.1, s * (q["w"] / 2 + 0.01), -0.3)))
            neon(d.add(f"rift{k}{sd}b", "box", (0.07, 0.03, 0.3), pos2, pitch(q["a"] - 24), "am", q["joint"]))
    # Kristallzacken entlang des Rückens
    for k, u in enumerate((0.3, 0.45, 0.6, 0.75, 0.9)):
        q = along(d, ("tail", "body"), u)
        base = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2)))
        neon(d.spike(f"crys{k}", 0.15, 0.45 + 0.1 * math.sin(k * 1.3), base, R(q["a"], (-0.25, 0, 1.0)), "am", q["joint"]))


RECIPE = derive(
    BASE, id="ZeitrissAllosaurus", palette=PAL,
    spine=dict(BASE["spine"], scales_on=()),
    extras=[time_rift],
)


def build():
    return assemble(RECIPE)
