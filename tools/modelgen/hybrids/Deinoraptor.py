"""Deinoraptor – Hybrid aus Deinonychus und Microraptor (Stärke: Sprungangriff aus der Luft).
Kräftiger rostroter Deinonychus-Körper (tiefer Kopf mit Brauen, Sichelkralle) mit den vier Flügeln des
Microraptor: grosse Federflügel statt Armen, Schwungfedern an den Beinen und zwei lange Schmuckfedern an der
Schwanzspitze. Rostrot mit blauschwarzem, türkis schimmerndem Gefieder. Bauplan Avian (Gleiter).
"""
import math
from lib import *

A = load_recipe("Deinonychus")
B = load_recipe("Microraptor")

PAL = palette(
    (0.82, 0.40, 0.18),            # g  Deinonychus-Rostrot
    light=(0.22, 0.62, 0.68),      # gl Türkis-Schimmer: Schwungfedern
    dark=(0.14, 0.20, 0.36),       # gd Blauschwarz: Federn, Streifen
    darker=(0.06, 0.08, 0.16),     # gdd Federspitzen
    belly=(0.97, 0.88, 0.70),
    mouth=(0.84, 0.36, 0.40),
    eye=(1.0, 0.80, 0.10),
)


def leg_wings(d, n=4):
    """Zweites Flügelpaar: Schwungfedern an Ober- und Unterschenkel, flach nach hinten-aussen gespreizt."""
    for sd, s in SIDES:
        H, K, Ak = d.anchors[f"hip_{sd}"], d.anchors[f"knee_{sd}"], d.anchors[f"ankle_{sd}"]
        for i in range(n):
            t = i / (n - 1)
            p = vlerp(H, K, t * 2) if t <= 0.5 else vlerp(K, Ak, (t - 0.5) * 2)
            j = f"LegUpper{sd}" if t <= 0.5 else f"LegLower{sd}"
            L = 1.1 - 0.45 * abs(t - 0.35)
            base = vadd(p, (0.0, s * 0.12, 0.0))
            ang = 18 + 22 * t
            end = vadd(base, (-L * math.cos(math.radians(ang)), s * L * math.sin(math.radians(ang)) + s * 0.25,
                              -0.02 * i))
            d.beam(f"lw{sd}{i}", base, end, 0.24, 0.035, "gl" if i % 2 == 0 else "gd", j)
            d.beam(f"lwt{sd}{i}", end, vadd(end, (-0.1, s * 0.03, 0.0)), 0.24, 0.04, "gdd", j, lod=LOD_DETAIL)


def streamers(d):
    """Zwei lange Schmuckfedern an der Schwanzspitze."""
    q = along(d, "tail", 0.0)
    j = d.spine.last_tail_joint
    tip = d.anchors["tail_tip"]
    for sd, s in SIDES:
        end = vadd(tip, R(q["a"], (-1.1, s * 0.24, 0.0)))
        d.beam(f"streamer{sd}", tip, end, 0.2, 0.035, "gd", j)
        d.add(f"streamerp{sd}", "pyramid", (0.2, 0.04, 0.3), vadd(end, R(q["a"], (-0.14, s * 0.02, 0.0))),
              rot(pitch(q["a"]), rot_to_dir((-1, 0, 0))), "gdd", j)


RECIPE = hybrid(
    A, B, id="Deinoraptor", plan="Avian", head="a", spine="a", limbs="a",
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.4, n=2, length=0.7, width=0.2, spread=40, lift=8),
        C(feather_crest, n=3, length=0.35, width=0.1),
    ],
    palette=PAL,
    spine_kw=dict(scales_on=(), muscles_on=()),
    extras=[leg_wings, streamers],
)
# Vorderglieder: Microraptor-Federflügel statt Deinonychus-Armen, Beine vom Deinonychus (Sichelkralle)
_wing = (B["limbs"][0][0], dict(B["limbs"][0][1], span=2.5, chord=1.25, dihedral=24, bone=0.1))
RECIPE["limbs"] = [_wing, A["limbs"][1]]
RECIPE["base_scale"] = 0.95


def build():
    return assemble(RECIPE)
