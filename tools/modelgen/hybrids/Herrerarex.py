"""Herrerarex – Hybrid aus Herrerasaurus und Tyrannosaurus rex (Stärke: stark gegen Trias-Dinos).
Der geduckte Schleich-Körper des Herrerasaurus (waagrechter Rumpf, tiefer Hals, hoch erhobener Schwanz, lange
Greifarme mit grossen Hakenklauen) trägt den wuchtigen Kastenschädel des Rex mit Brauen- und Wangenhöckern.
Rostrote Haut mit waldgrünen Streifen. Bauplan Raptor (Zweibeiner mit langen Armen).
"""
import re
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Herrerasaurus")

PAL = palette(
    (0.66, 0.30, 0.20),            # g  Herrera-Rostrot
    light=(0.84, 0.52, 0.36),
    dark=(0.26, 0.44, 0.30),       # gd Rex-Waldgrün: Streifen, Brauen
    darker=(0.13, 0.24, 0.17),
    belly=(0.95, 0.85, 0.68),
    eye=(0.98, 0.72, 0.12),
)


def head_only(d):
    """Vom Rex nur den Schädelschmuck behalten (Brauen-, Wangen-, Nasenhöcker, Kinn)."""
    d.remove(lambda p: re.match(r"(sscale|mscale|bumpPOt|bumpJt|nridL)", p.name))


def big_hooks(d):
    """Grosse gebogene Greifklauen (3 je Hand), länger als beim Herrerasaurus: der Rex-Kopf braucht Waffen."""
    d.remove(lambda p: p.name[:4] in ("finL", "finR"))
    for sd, s in SIDES:
        W = d.anchors[f"hand_{sd}"]
        for k in range(3):
            fan = k - 1
            start = vadd(W, (0.08, s * 0.06 * fan, -0.02))
            curved_horn(d, f"hook{sd}{k}", start, (1.0, s * 0.15 * fan, -0.35), 0.64 - 0.08 * abs(fan), 0.1, 2,
                        -30, None, "w", "w", "gdd", f"ArmLower{sd}", taper=0.6, collar=False)


RECIPE = hybrid(
    A, B, id="Herrerarex", plan="Raptor", head="a", spine="b", limbs="b",
    features=[],
    palette=PAL,
    head_kw=dict(scale=1.0, jaw_open=24, bumps=3),
    spine_kw=dict(scales_on=()),
    extras=A["extras"] + [head_only, big_hooks],
)
RECIPE["base_scale"] = 1.05


def build():
    return assemble(RECIPE)
