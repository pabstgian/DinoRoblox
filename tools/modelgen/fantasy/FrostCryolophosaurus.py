"""Frost-Cryolophosaurus (Fantasy, Thema Frost): gleiche Form wie der Cryolophosaurus, aber eisweiss-hellblau mit
Kristall-Stacheln auf dem Ruecken, leuchtenden Eisadern (Neon) und einer Krone aus Eiskristallen auf dem Faecherkamm."""
from lib import *

BASE = load_recipe("Cryolophosaurus")

PAL = palette(
    (0.70, 0.86, 0.98),
    light=(0.92, 0.98, 1.0),
    dark=(0.30, 0.66, 0.96),          # gd: Eiskamm + Streifen
    darker=(0.12, 0.28, 0.58),
    belly=(0.98, 1.0, 1.0),
    mouth=(0.60, 0.80, 0.96),
    eye=(0.35, 1.0, 1.0),
    teeth=(0.95, 1.0, 1.0),
)


def ice_crown(d):
    """Kristallsplitter, die ueber dem Faecherkamm in die Hoehe wachsen (leuchtend)."""
    hk = d.head
    for k, (y, h, lean) in enumerate(((-0.36, 0.55, -0.25), (0.0, 0.85, 0.0), (0.36, 0.55, 0.25))):
        base = hk.p((0.58, y, 0.62 + 0.8 * (h / 0.85)), stretch=False)
        dirv = hk.dir((-0.15, lean, 1.0))
        p = d.spike(f"icecr{k}", 0.17, h * hk.scale, base, dirv, "am", "Head")
        p.material = "Neon"


def ice_shards(d):
    """Kristallstacheln seitlich am Schwanzansatz und an den Schultern."""
    for sd, s in SIDES:
        q = along(d, "body", 0.75)
        start = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.45, q["h"] * 0.1)))
        d.spike(f"shard{sd}", 0.2, 0.75, start, R(q["a"], (-0.2, s * 0.9, 0.5)), "gl", q["joint"])


RECIPE = derive(
    BASE, id="FrostCryolophosaurus", palette=PAL,
    add_features=[
        C(back_plates, n=6, kinds=("tail", "body"), u_from=0.2, u_to=0.95, height=0.75, alternate=False,
          shape="spike", role="gl", tip_role="w", peak=0.7, min_h=0.45),
        C(spots, kinds=("body", "tail", "neck"), n=6, size=0.2, role="am", material="Neon", seed=5, lod=LOD_CORE),
    ],
    extras=[ice_crown, ice_shards],
)


def build():
    return assemble(RECIPE)
