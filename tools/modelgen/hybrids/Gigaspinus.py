"""Gigaspinus = Giganotosaurus + Spinosaurus. Riesiger, langer Giganotosaurus-Körper mit langem Schwanz, Zackenkamm
und langen Armen (Bauplan BigTheropod), der Spinosaurus-Krokodilschädel mit Rosette und ein breites Rückensegel
(höchster Rohschaden, aber langsam). Schiefer-Türkis mit orangem Segel."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Giganotosaurus")
B = load_recipe("Spinosaurus")
SP = mod("Spinosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gl", "gdd", "b", "bd"))
PAL["gd"] = (0.18, 0.30, 0.38)


def crown(d):
    """Grosse Nackenzacken (Krone des Zackenkamms)."""
    for k, u in enumerate((0.15, 0.55, 0.95)):
        q = along(d, ("neck",), u) if k < 2 else along(d, ("body",), u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.02)))
        d.spike(f"gcrown{k}", 0.16, 0.36 - 0.04 * k, top, R(q["a"], (-0.45, 0, 1)), "gdd", q["joint"])


RECIPE = hybrid(
    A, B, id="Gigaspinus", plan="BigTheropod", base_scale=1.25,
    head="b", spine="a", limbs="a",
    features=["b:sail"],
    palette=PAL,
    head_kw=dict(scale=1.18, snout=1.3, width=0.74, height=0.92, jaw_open=22, tilt=-3),
    extras=[SP.snout_crest, crown, diet(246)],
)
sails = [i for i, (f, kw) in enumerate(RECIPE["features"]) if f is sail]
RECIPE["features"][sails[0]][1].update(height=2.0, n=8, u_from=0.38, u_to=0.98, role="gl", role2="gd")
RECIPE["features"] = [RECIPE["features"][sails[0]]]


def build():
    return assemble(RECIPE)
