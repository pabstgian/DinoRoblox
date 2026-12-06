"""Polarlicht-Spinosaurus (Secret) – Spinosaurus-Form in eisigem Nachtblau, das Segel leuchtet in Polarlicht-
Bändern (Grün, Cyan, Violett, Neon), dazu Leuchtflecken und Eiskristall-Zacken am Rücken.
Basis: Spinosaurus (src/shared/Data/FantasyDinos.luau, Thema "Polarlicht")."""
import math
from lib import *

BASE = load_recipe("Spinosaurus")

PAL = palette(
    (0.14, 0.26, 0.46),            # g  Polar-Nachtblau
    light=(0.30, 1.00, 0.62),      # gl Polarlicht-Grün
    dark=(0.58, 0.28, 0.92),       # gd Polarlicht-Violett
    darker=(0.06, 0.10, 0.22),
    belly=(0.88, 0.95, 1.0),
    belly_dark=(0.68, 0.80, 0.92),
    mouth=(0.80, 0.40, 0.58),
    teeth=(0.92, 0.98, 1.0),
    eye=(0.35, 0.95, 1.00),        # am  Cyan (leuchtet)
)

AURORA = ("gl", "gl", "am", "am", "gd", "gd", "gd", "am", "gl")


def glow_sail(d):
    """Segel zu Neon-Bändern umfärben (Grün -> Cyan -> Violett) + Leuchtflecken + Eiskristalle."""
    k = 0
    for p in d.parts:
        if p.name.startswith("sail") and p.name[4:].isdigit():
            p.role = AURORA[int(p.name[4:]) % len(AURORA)]
            p.material = "Neon"
        elif p.name.startswith("sailsp"):
            p.role = "w"
        elif p.name.startswith("sailtop"):
            p.role = "am"
            p.material = "Neon"
    for i, u in enumerate((0.18, 0.5, 0.8)):
        q = along(d, ("body",), u)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0.05, s * (q["w"] / 2 + 0.01), -0.12)))
            p = d.add(f"aur{i}{sd}", "box", (0.5, 0.03, 0.14), pos, pitch(q["a"]), AURORA[(i * 3 + 1) % 9], q["joint"])
            p.material = "Neon"
    for i, u in enumerate((0.25, 0.5, 0.75)):
        q = along(d, ("tail",), u)
        base = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2)))
        p = d.spike(f"ice{i}", 0.12, 0.38, base, R(q["a"], (-0.3, 0, 1.0)), "w", q["joint"])


RECIPE = derive(
    BASE, id="PolarlichtSpinosaurus", palette=PAL,
    spine=dict(BASE["spine"]),
    extras=[glow_sail],
)


def build():
    return assemble(RECIPE)
