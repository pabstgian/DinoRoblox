"""Microspinus = Microraptor + Spinosaurus. Kleiner Vierflügel-Gleiter des Microraptor (Federflügel an Armen UND
Beinen, Schmuckfedern am Schwanz) mit dem langen Krokodil-Maul samt Rosetten-Spitze des Spinosaurus und einem
kleinen Rückensegel entlang Rücken und Schwanz. Blauschwarz mit türkisen und orangeroten Spino-Tönen. Plan Avian."""
from lib import *

A = load_recipe("Microraptor")
B = load_recipe("Spinosaurus")

PAL = palette(
    (0.14, 0.30, 0.38),                 # g  Blau-Türkis-Schwarz
    light=(0.26, 0.64, 0.66),           # gl Spino-Türkis
    dark=(0.82, 0.30, 0.16),            # gd Spino-Rotorange (Segel, Federn)
    darker=(0.07, 0.12, 0.18),
    belly=(0.94, 0.90, 0.72),
    belly_dark=(0.62, 0.50, 0.34),
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.72, 0.12),
)

crest = [e for e in B["extras"] if e.__name__ == "snout_crest"]


def thin_teeth(d):
    """Jeder zweite Unterkiefer-Zahn fällt weg (kleiner Kopf, Teilezahl)."""
    import re
    d.remove(lambda p: re.fullmatch(r"lt[LR]\d+", p.name) and int(p.name[3:]) % 2 == 1)

RECIPE = hybrid(
    A, B, id="Microspinus", plan="Avian",
    head="b", spine="a", limbs="a",
    features=[
        C(sail, kinds=("tail", "body"), u_from=0.3, u_to=1.0, height=1.2, n=4, profile="arc", role="gd",
          role2="gl", spine_role="gdd", edge_role="gdd"),
    ],
    extras=A["extras"] + crest + [thin_teeth],
    palette=PAL,
    base_scale=0.75,
    head_kw=dict(scale=0.62, snout=1.25, width=0.8, height=0.9, jaw_open=14, tilt=-6, eyes_top=False, teeth=True,
                 tooth_len=0.8, bumps=0),
)


def build():
    return assemble(RECIPE)
