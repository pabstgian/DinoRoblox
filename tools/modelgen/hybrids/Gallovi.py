"""Gallovi = Gallimimus + Oviraptor. Gallimimus-Läufer (sehr langer Hals, extrem lange Beine im Sprint-Schritt)
mit Oviraptor-Kopf (Hakenschnabel, hoher Helmkamm) und Oviraptor-Federfächer am Schwanz.
Rosa-Taupe mit türkisen und orangeroten Akzenten. Plan Raptor (Körperbau Gallimimus)."""
from lib import *

A = load_recipe("Gallimimus")
B = load_recipe("Oviraptor")

PAL = palette(
    (0.74, 0.62, 0.52),                 # g  Gallimimus-Taupe
    light=(0.60, 0.80, 0.74),           # gl Türkis (Oviraptor-Feder)
    dark=(0.88, 0.40, 0.20),            # gd Orangerot (Kamm, Federspitzen)
    darker=(0.18, 0.28, 0.30),
    belly=(0.97, 0.94, 0.84),
    belly_dark=(0.96, 0.74, 0.22),      # bd Schnabel gelb-orange
    mouth=(0.86, 0.42, 0.46),
    eye=(0.98, 0.80, 0.15),
)

RECIPE = hybrid(
    A, B, id="Gallovi", plan="Raptor",
    head="b", spine="a", limbs="a",
    features=["a:*", "b:head_crest"],
    extras=A.get("extras", []),
    palette=PAL,
    base_scale=0.9,
    head_kw=dict(scale=0.5, snout=1.0, tilt=-6, jaw_open=7),
)
# Oviraptor-Federfächer am Schwanz (kräftiger als Gallimimus' Stummelfedern)
RECIPE["features"] = [f for f in RECIPE["features"] if not (f[0] is feathers and f[1].get("region") == "tail")]
RECIPE["features"] += [
    C(feathers, region="tail", u_from=0.0, u_to=0.55, n=3, length=0.65, width=0.2, spread=28, lift=12,
      role="gd", role2="gl"),
    C(feathers, region="arms", n=3, length=0.5, width=0.18),
]
RECIPE["features"] = [(fn, dict(kw, size=1.2) if fn is head_crest else kw) for fn, kw in RECIPE["features"]]


def build():
    return assemble(RECIPE)
