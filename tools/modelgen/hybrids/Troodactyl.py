"""Troodactyl – Hybrid aus Troodon und Pterodactylus (Stärke: sieht gegnerische Spezials früher).
Kleiner Flugsaurier-Körper des Pterodactylus (Flughaut-Flügel, langer Hals, Nadelzahn-Schnabel) mit dem Gesicht
des Troodon: riesige Augen, gewölbter Hirnschädel, heller Eulen-Gesichtsschleier, Federschopf, Halskrause,
Schwanzfächer und lange Beine mit Sichelkralle. Schiefer-Flieder mit violetter Flughaut. Bauplan Pterosaur.
"""
from lib import *

A = load_recipe("Troodon")
B = load_recipe("Pterodactylus")

PAL = palette(
    (0.56, 0.54, 0.72),            # g  Schiefer-Flieder
    light=(0.84, 0.82, 0.95),
    dark=(0.42, 0.32, 0.72),       # gd Violett: Flughaut
    darker=(0.20, 0.15, 0.38),
    belly=(0.94, 0.94, 0.97),      # b  Gesichtsschleier + Bauch
    belly_dark=(0.90, 0.66, 0.50),  # bd Schnabel: Lachs
    mouth=(0.84, 0.40, 0.50),
    eye=(1.0, 0.92, 0.20),         # am Troodon-Gelb
)


def owl_face(d):
    """Gewölbter Hirnschädel und heller Gesichtsschleier um die riesigen Augen (Troodon)."""
    hk = d.head
    hk.box("tdome", (0.5, 0.52, 0.26), (0.08, 0, 0.58), "g", stretch=False)
    hk.box("tdometop", (0.34, 0.34, 0.05), (0.06, 0, 0.73), "gd", stretch=False)
    for sd, s in SIDES:
        hk.box(f"tdisc{sd}", (0.7, 0.02, 0.56), (0.24, 0.255 * s, 0.3), "b", stretch=False)
        hk.box(f"tdiscr{sd}", (0.78, 0.03, 0.06), (0.24, 0.265 * s, 0.6), "gd", stretch=False, lod=LOD_DETAIL)


RECIPE = hybrid(
    A, B, id="Troodactyl", plan="Pterosaur", head="b", spine="b", limbs="b",
    features=[
        C(feather_crest, n=3, length=0.5, width=0.1, lift=35),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=3, length=0.3, width=0.12, sides=True, top=True,
          spread=60, lift=-20),
        C(feathers, region="tail", u_from=0.0, u_to=1.0, n=2, length=0.6, width=0.18, spread=32, lift=6),
    ],
    palette=PAL,
    head_kw=dict(eye_size=1.9),
    extras=[owl_face],
)
# Beine: dünne Troodon-Läufer mit Sichelkralle statt Schwimmfüssen
_legs = (B["limbs"][1][0], dict(B["limbs"][1][1], foot="claw", toes=3, sickle=True, dew=False, meta=1.5))
RECIPE["limbs"] = [B["limbs"][0], _legs]


def build():
    return assemble(RECIPE)
