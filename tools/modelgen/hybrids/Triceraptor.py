"""Triceraptor – Hybrid aus Triceratops und Velociraptor (Stärke: schnelle Hornattacke).
Schlanker, zweibeiniger Velociraptor-Körper (Raptor-Plan, Sichelkralle, Federarme, Schwanzfächer) mit dem
Papageienschnabel-Schädel des Triceratops: zwei lange Stirnhörner, kurzes Nasenhorn und Nackenschild mit
Randzacken. Ocker-Sand mit braunen Streifen.
"""
import re
from lib import *

A = load_recipe("Triceratops")
B = load_recipe("Velociraptor")

PAL = palette(
    (0.78, 0.58, 0.38),            # g  Ocker-Sand
    light=(0.92, 0.78, 0.54),
    dark=(0.44, 0.28, 0.17),       # gd Braun: Streifen, Schildtupfer
    darker=(0.27, 0.17, 0.10),
    belly=(0.96, 0.89, 0.72),
    eye=(0.98, 0.76, 0.18),
)


def trim_low(d):
    """Seitenstreifen jedes zweiten Segments nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL


RECIPE = hybrid(
    A, B, id="Triceraptor", plan="Raptor", head="a", spine="b", limbs="b",
    features=[
        C(horns, where="brow", length=1.25, base=0.18, segs=3, up=22, out=10, curve=-7),
        C(horns, where="nose", length=0.32, base=0.13, segs=2, up=72, out=0, curve=-10),
        C(frill, width=1.8, height=1.3, tilt=58, curve=9, rows=5, rim=9),
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=3, length=0.6, width=0.16, spread=25, lift=5),
        C(feathers, region="arms", n=4, length=0.55, width=0.2),
    ],
    palette=PAL,
    head_kw=dict(scale=0.88, tilt=-6, jaw_open=12),
    spine_kw=dict(scales_on=()),
    extras=[trim_low],
)
RECIPE["base_scale"] = 0.9


def build():
    return assemble(RECIPE)
