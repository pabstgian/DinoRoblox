"""Ichthyoraptor = Ichthyosaurus + Velociraptor. Delfin-Spindel mit dreieckiger Rückenflosse, Halbmond-
Schwanzflosse und Gegenschattierung (Ichthyosaurus), aber mit dem schmalen Raptor-Kopf voller Zähne und Federschopf,
einer Federmähne im Nacken und Sichelkrallen an den Brustflossen. Blau mit sandfarbenen Streifen.
Bauplan MarineReptile."""
import math
from lib import *

A = load_recipe("Ichthyosaurus")
B = load_recipe("Velociraptor")
ICH = load_module("Ichthyosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.3, take_from_a=("g", "gl", "gd", "gdd", "b"))
PAL["bd"] = B["palette"]["bd"]
PAL["gd"] = B["palette"]["gd"]            # Raptor-Braun: Rückensattel, Federn, Flossenkanten
PAL["gdd"] = B["palette"]["gdd"]

RECIPE = hybrid(
    A, B, id="Ichthyoraptor", plan="MarineReptile",
    head="b", spine="a", limbs="a", features=[],
    palette=PAL,
    head_kw=dict(scale=1.05, snout=1.75, width=0.95, height=0.95, tilt=-3, jaw_open=20),
    extras=[],
)
RECIPE["features"] = [
    C(feathers, region="neck", u_from=0.0, u_to=1.0, n=3, length=0.5, width=0.16, sides=False, top=True,
      role="b", role2="gd"),
    C(feathers, region="body", u_from=0.2, u_to=0.9, n=3, length=0.5, width=0.16, sides=False, top=True,
      role="gd", role2="b"),
    C(feather_crest, n=5, length=0.8, width=0.14, role="gd", role2="b", lift=35),
]


def flipper_claws(d):
    """Sichelkrallen am Ende der Brustflossen (Raptor-Hände)."""
    f = A["limbs"][0][1]["front"]
    q = d.spine.at_x(d.anchors["shoulder"][0])
    at = (q["pos"][0], 0.45 * q["w"], q["pos"][2] - 0.3 * q["h"])
    for side, s in SIDES:
        fr = Frame((at[0], s * at[1], at[2]), rot(yaw(f["sweep"] * s), roll(-f["droop"] * s)))
        for k in range(3):
            base = fr.p((-0.05 + 0.08 * (k - 1) ** 2 * -1, s * f["length"] * 0.96, 0.0))
            dv = fr.dir((0.45 * (k - 1), s * 1.0, -0.25))
            d.spike(f"fclaw{side}{k}", 0.09, 0.42 if k == 1 else 0.32,
                    vadd(base, fr.dir((0.07 * (k - 1), 0, 0))), dv, "w", f"FlipperFront{side}")


RECIPE["extras"] = [ICH.countershade, ICH.shark_dorsal, ICH.crescent_fluke, flipper_claws]


def build():
    return assemble(RECIPE)
