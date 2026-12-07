"""Dilophoraptor = Dilophosaurus + Velociraptor. Schlanker Dilophosaurus-Körper mit langem Hals und Doppelkamm auf
dem Kopf (Bauplan Raptor), dazu ein aufstellbarer Giftkragen im Nacken, Sichelkrallen an den Läufern, lange Federarme
und Federschwanz vom Velociraptor. Giftgrün mit leuchtend gelb-orangen Kämmen (Giftangriffe, hohes Tempo)."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Dilophosaurus")
B = load_recipe("Velociraptor")

PAL = mix_palettes(A["palette"], B["palette"], 0.3, take_from_a=("g", "gl", "gd", "gdd"))
PAL["gl"] = (0.74, 0.84, 0.34)           # Gift-Limette
PAL["gd"] = (0.95, 0.52, 0.10)           # Kamm und Kragen: leuchtendes Orange
PAL["gdd"] = (0.20, 0.26, 0.10)

RECIPE = hybrid(
    A, B, id="Dilophoraptor", plan="Raptor",
    head="a", spine="a", limbs="a",
    features=[C(frill, width=1.25, height=0.85, tilt=70, curve=14, rows=3, rim=7, rim_len=0.14, role="gl",
                inner_role="gd", rim_role="gd", spot_role="gdd", scale=0.9),
              "b:feathers"],
    palette=PAL,
    extras=[extra(A, "twin_crests"), diet(246)],
)
arm_kw = dict(B["limbs"][0][1], length=1.0, thick=0.8)
leg_kw = dict(A["limbs"][1][1], sickle=True)
RECIPE["limbs"] = [(arms, arm_kw), (biped_legs, leg_kw)]
# Federn: nur Schwanz und Arme
RECIPE["features"] = [(f, kw) for f, kw in RECIPE["features"] if f is not feathers or kw["region"] == "arms"]


def build():
    return assemble(RECIPE)
