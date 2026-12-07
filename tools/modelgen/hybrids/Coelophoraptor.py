"""Coelophoraptor – Hybrid aus Coelophysis und Velociraptor (Stärke: extrem schnell, wenig HP).
Der federleichte Coelophysis-Läufer (sehr langer dünner S-Hals, lange Schwanzpeitsche, schmaler Rumpf) mit dem
Velociraptor-Kopf, Sichelkrallen, Federarmen und Schwanzfächer. Blaugrau-Türkis mit braunen Renn-Streifen
an den Flanken. Bauplan Raptor.
"""
from lib import *

A = load_recipe("Coelophysis")
B = load_recipe("Velociraptor")

PAL = palette(
    (0.46, 0.66, 0.68),            # g  Coelo-Blaugrün
    light=(0.93, 0.84, 0.64),      # gl Velo-Sand
    dark=(0.46, 0.30, 0.18),       # gd Braun: Streifen
    darker=(0.18, 0.18, 0.22),
    belly=(0.95, 0.92, 0.82),
    mouth=(0.86, 0.42, 0.46),
    eye=(0.98, 0.80, 0.14),
)


def racing_stripes(d):
    """Lange dunkle Rennstreifen an den Flanken von der Schulter bis zur Schwanzmitte."""
    for sd, s in SIDES:
        a = along(d, ("tail", "body"), 0.88)
        b = along(d, ("tail", "body"), 0.55)
        c = along(d, ("tail", "body"), 0.32)
        for k, (p, q) in enumerate(((a, b), (b, c))):
            P = vadd(p["pos"], (0, s * (p["w"] / 2 + 0.015), p["h"] * 0.05))
            Q = vadd(q["pos"], (0, s * (q["w"] / 2 + 0.015), q["h"] * 0.05))
            d.beam(f"race{sd}{k}", P, Q, 0.04, 0.1 * (1.2 - 0.4 * k), "gd", p["joint"])


RECIPE = hybrid(
    A, B, id="Coelophoraptor", plan="Raptor", head="b", spine="a", limbs="b",
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=4, length=0.6, width=0.16, spread=25, lift=5),
        C(feathers, region="arms", n=4, length=0.55, width=0.2),
    ],
    palette=PAL,
    spine_kw=dict(scales_on=("tail",), scale_shape="pyramid", scale_size=0.7, muscles_on=()),
    extras=[racing_stripes],
)
RECIPE["base_scale"] = 0.85


def build():
    return assemble(RECIPE)
