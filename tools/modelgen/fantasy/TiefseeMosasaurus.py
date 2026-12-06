"""Tiefsee-Mosasaurus – Mosasaurus-Form, aber nachtschwarz-blau mit leuchtenden Neon-Punkten, einem Leuchtköder
wie beim Anglerfisch über der Schnauze und einem Kamm aus leuchtenden Zacken. Basis: Mosasaurus."""
from lib import *

BASE = load_recipe("Mosasaurus")


def abyss_lure(d):
    """Leuchtköder: gebogener Stiel vom Schädel nach vorne, vorne eine Neon-Kugel."""
    hk = d.head
    s = hk.scale

    def blk(name, size, local, role, material=None):
        d.add(name, "box", (size[0] * s, size[1] * s, size[2] * s), hk.p(local, stretch=False), hk.R(), role,
              hk.joint, LOD_CORE, material)

    blk("lureA", (0.07, 0.07, 0.5), (0.35, 0, 0.78), "gdd")
    blk("lureB", (0.5, 0.07, 0.07), (0.6, 0, 1.03), "gdd")
    blk("lureC", (0.07, 0.07, 0.22), (0.83, 0, 0.93), "gdd")
    blk("lureOrb", (0.26, 0.26, 0.26), (0.83, 0, 0.74), "am", "Neon")
    blk("lureGlow", (0.12, 0.12, 0.12), (0.83, 0, 0.74), "w", "Neon")


def glow_crest(d):
    """Neon-Zacken (Pyramiden) entlang des Rückens."""
    for i in range(5):
        q = along(d, ("tail", "body"), 0.22 + 0.17 * i)
        H = 0.5 * (1.0 - 0.12 * abs(i - 2))
        pos = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + H / 2)))
        d.add(f"glow{i}", "pyramid", (0.28, 0.14, H), pos, pitch(q["a"]), "am", q["joint"], LOD_CORE, "Neon")


RECIPE = derive(
    BASE, id="TiefseeMosasaurus",
    palette=palette((0.09, 0.16, 0.28), light=(0.16, 0.40, 0.54), dark=(0.05, 0.09, 0.19),
                    darker=(0.02, 0.03, 0.07), belly=(0.17, 0.32, 0.42), belly_dark=(0.10, 0.20, 0.30),
                    mouth=(0.55, 0.15, 0.40), eye=(0.15, 0.95, 1.0), teeth=(0.80, 0.97, 1.0)),
    remove_features=("back_plates",),
    add_features=[
        C(spots, kinds=("body", "tail", "neck"), n=12, size=0.2, role="am", material="Neon", seed=9, lod=LOD_CORE),
    ],
    extras=[abyss_lure, glow_crest],
)


def build():
    return assemble(RECIPE)
