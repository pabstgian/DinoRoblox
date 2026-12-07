"""Therizitops – Hybrid aus Therizinosaurus und Triceratops (Stärke: hohe Verteidigung).
Der aufrechte, bauchige Therizinosaurus mit langem Hals, Federkleid und riesigen Sensenklauen trägt den
Schnabelkopf mit Triceratops-Schild: ein breiter, hoher Nackenschild mit Randzacken, zwei Stirnhörner und ein
Nasenhorn. Grün mit ockerfarbenem Schild und Federn. Bauplan Raptor (Zweibeiner mit langen Armen).
"""
import re
from lib import *

A = load_recipe("Therizinosaurus")
B = load_recipe("Triceratops")

PAL = palette(
    (0.38, 0.48, 0.28),            # g  Therizino-Grün
    light=(0.86, 0.66, 0.40),      # gl Triceratops-Ocker: Schild, Federn
    dark=(0.20, 0.28, 0.17),
    darker=(0.12, 0.16, 0.10),
    belly=(0.92, 0.86, 0.68),
    belly_dark=(0.80, 0.62, 0.30),  # bd Schnabel: Horngelb
    mouth=(0.82, 0.40, 0.42),
    eye=(0.95, 0.80, 0.20),
)


def trim_low(d):
    """Streifen und Bauchplatten nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        if re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name):
            p.lod = LOD_DETAIL


RECIPE = hybrid(
    A, B, id="Therizitops", plan="Raptor", head="a", spine="a", limbs="a",
    features=[
        C(horns, where="brow", length=0.7, base=0.13, segs=2, up=26, out=14, curve=-7),
        C(horns, where="nose", length=0.26, base=0.11, segs=2, up=72, out=0, curve=-10),
        C(frill, width=1.7, height=1.3, tilt=56, curve=8, rows=5, rim=11, role="gl", inner_role="b",
          rim_role="gdd", spot_role="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.6, n=2, length=0.55, width=0.2, spread=25, lift=8),
        C(feathers, region="body", u_from=0.2, u_to=0.9, n=2, length=0.45, width=0.2, spread=50, lift=-15,
          role="gl", role2="gd"),
    ],
    palette=PAL,
    head_kw=dict(scale=0.7),
    extras=A["extras"] + [trim_low],
)


def build():
    return assemble(RECIPE)
