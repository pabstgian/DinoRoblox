"""Yutyraptor – Hybrid aus Yutyrannus und Velociraptor (Stärke: gefiedert, kältefest, schnell).
Flinker Velociraptor-Körper (Raptor-Plan, Sichelkralle, lange Federarme) im dichten Federkleid des Yutyrannus:
Mähne über Hals und Rücken, Federbüschel an den Flanken, Federfächer am Schwanz, Nasenkamm und Federschopf.
Federweiss mit blauen Federspitzen.
"""
import math
import re
from lib import *

A = load_recipe("Yutyrannus")
B = load_recipe("Velociraptor")

PAL = palette(
    (0.92, 0.84, 0.68),            # g  Federcreme
    light=(1.0, 0.97, 0.90),
    dark=(0.30, 0.52, 0.68),       # gd Frost-Blau: Federspitzen, Streifen
    darker=(0.15, 0.28, 0.42),
    belly=(1.0, 0.95, 0.86),
    mouth=(0.86, 0.42, 0.44),
    eye=(0.98, 0.74, 0.14),
)


def fluff(d):
    """Dichtes Federkleid (wie Yutyrannus, etwas sparsamer): Mähne + Flankenbüschel + Schwanzfächer."""
    for kinds, n, L, u0, u1 in ((("neck", "body"), 4, 0.6, 0.05, 0.95), (("tail",), 3, 0.55, 0.55, 1.0)):
        for i in range(n):
            u = u0 + (u1 - u0) * i / max(1, n - 1)
            q = along(d, kinds, u)
            j, a = q["joint"], q["a"]
            top = vadd(q["pos"], R(a, (0, 0, q["h"] / 2 - 0.02)))
            end = vadd(top, vmul(R(a, (-0.75, 0, 0.62)), L))
            d.beam(f"mane{kinds[0][0]}{i}", top, end, 0.3 * min(1.0, q["w"] + 0.3), 0.06,
                   "gd" if i % 2 == 0 else "gl", j)
            for sd, s in SIDES:
                p = vadd(q["pos"], R(a, (0.0, s * q["w"] * 0.5, q["h"] * 0.2)))
                e = vadd(p, vmul(R(a, (-0.8, s * 0.35, -0.3)), L * 0.85))
                d.beam(f"tuft{kinds[0][0]}{i}{sd}", p, e, 0.07, 0.24, "gl" if i % 2 == 0 else "gd", j)
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    for k in range(5):
        t = (k - 2) / 2.0
        ang = math.radians(32 * t)
        end = vadd(tip, (-0.8 * math.cos(ang), 0.8 * math.sin(ang), 0.05 * (2 - abs(t) * 2)))
        d.beam(f"plume{k}", tip, end, 0.18, 0.05, "gd" if k % 2 == 0 else "g", j)



def trim_low(d):
    """Seitenstreifen jedes zweiten Segments nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL


RECIPE = hybrid(
    A, B, id="Yutyraptor", plan="Raptor", head="b", spine="b", limbs="b",
    features=[
        C(head_crest, style="ridge", size=0.75, role="gd", edge_role="gdd"),
        C(feather_crest, n=5, length=0.55, width=0.12, role="gd", role2="gl", lift=60),
        C(feathers, region="arms", n=4, length=0.55, width=0.2, role="gl", role2="gd"),
    ],
    palette=PAL,
    spine_kw=dict(scales_on=(), muscles_on=()),
    extras=[fluff, trim_low],
)
RECIPE["base_scale"] = 0.95


def build():
    return assemble(RECIPE)
