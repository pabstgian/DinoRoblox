"""Kentrorex – Hybrid aus Kentrosaurus und Tyrannosaurus rex (Stärke: Schulterstacheln, Rückschaden).
Rex-Körper, -Kopf und -Beine (BigTheropod) in sandigem Ocker, besetzt mit der Stachelwaffe des Kentrosaurus:
kleine Platten am Nacken, lange Knochenstacheln über Hüfte und Schwanz, riesige Schulterstacheln und ein
Thagomizer aus Stachelpaaren. Rot-braune Streifen, knochenweisse Stachelspitzen.
"""
import re
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Kentrosaurus")

PAL = palette(
    (0.72, 0.58, 0.36),            # g  Kentro-Ocker
    light=(0.86, 0.74, 0.50),
    dark=(0.62, 0.26, 0.20),       # gd Rotbraun: Streifen, Plattenspitzen
    darker=(0.30, 0.15, 0.13),
    belly=(0.95, 0.89, 0.72),
    eye=(0.90, 0.30, 0.12),
    teeth=(0.97, 0.95, 0.88),
)


def lite(d):
    """Rex-Details sparsamer (Platz für die Stacheln)."""
    d.remove(lambda p: re.match(r"(sscaleF|mscaleS|jscaleK[LR]|nridL|bumpN\d|bumpPOt|bumpJt|sscaleC)", p.name))



def trim_low(d):
    """Seitenstreifen jedes zweiten Segments nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL


RECIPE = hybrid(
    A, B, id="Kentrorex", plan="BigTheropod", head="a", spine="a", limbs="a",
    features=[
        # kleine Platten am Nacken/Schulter
        C(back_plates, n=3, kinds=("body", "neck"), u_from=0.55, u_to=0.95, height=0.95, peak=0.5, parts=3, lean=4,
          min_h=0.6, tip_role="gd", vein_role="gl"),
        # lange Stacheln über Hüfte und Schwanzwurzel
        C(back_plates, n=6, kinds=("tail", "body"), u_from=0.2, u_to=0.62, height=1.2, shape="spike",
          alternate=True, offset=0.2, role="w", tip_role="gd", peak=0.6, min_h=0.5),
        C(shoulder_spikes, n=1, u=0.74, length=1.6, base=0.22, out=80, back=35, up=12, body_role="gd", role="w"),
        C(tail_spikes, pairs=2, length=1.1, base=0.12, u_from=0.03, u_to=0.14, out=40, back=25),
    ],
    palette=PAL,
    spine_kw=dict(scales_on=()),
    extras=A["extras"] + [lite, trim_low],
)


def build():
    return assemble(RECIPE)
