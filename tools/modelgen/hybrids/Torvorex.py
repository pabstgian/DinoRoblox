"""Torvorex = Torvosaurus + Tyrannosaurus rex. Massiger Rex-Körper (Bauplan BigTheropod) mit dicken Torvosaurus-Beinen,
Nackenwulst und Winzig-Ärmchen mit je einer riesigen Daumenkralle, Rex-Schädel mit tiefem Unterkiefer, hängender
Schnauzenspitze mit Hakenzähnen (schwerer, betäubender Biss) und Doppelreihe Schuppenplatten bis zur Schwanzmitte.
Dunkles Moosgrün mit knochenweissen Platten-Kegeln."""
import copy

from lib import *
from hybrids._p1_tools import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Torvosaurus")
TV = mod("Torvosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.55, take_from_b=("gd", "gdd", "b", "bd", "pd"))
PAL["g"] = (0.36, 0.44, 0.27)
PAL["gl"] = (0.52, 0.60, 0.36)
PAL["bd"] = (0.86, 0.82, 0.66)           # Knochenweiss der Platten-Kegel


def torvo_jaw(d):
    """Hängende Schnauzenspitze mit Hakenzähnen und tiefer, schwerer Unterkiefer (Torvosaurus-Kopfform)."""
    hk = d.head
    hk.box("tpremax", (0.32, 0.6, 0.34), (1.86, 0, 0.0), "g")
    hk.box("tpremaxb", (0.3, 0.5, 0.05), (1.86, 0, -0.18), "bd")
    hk.box("tjawdeep", (1.3, 0.6, 0.2), (0.75, 0, -0.36), "g", jaw=True)
    hk.box("tjawdeepb", (1.1, 0.46, 0.05), (0.75, 0, -0.47), "b", jaw=True)
    for side, s in SIDES:
        hk.pyramid(f"thook{side}", (0.09, 0.07, 0.26), (1.9, 0.2 * s, -0.3), "w", rot_=flip_down())


def thumb(d):
    """Riesige Daumenkralle (Basis + gebogene Spitze) an jedem Winzig-Ärmchen."""
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        d.box(f"thumbb{side}", (0.2, 0.18, 0.18), vadd(h, (0.02, s * 0.02, 0.0)), "gd", f"ArmLower{side}")
        d.spike(f"thumb{side}", 0.18, 0.75, vadd(h, (0.08, s * 0.03, -0.02)), (0.55, s * 0.15, -0.8), "w",
                f"ArmLower{side}")


def plates(d, n=7):
    """Doppelreihe dicker, niedriger Schuppenplatten mit Höcker (Nacken bis Schwanzmitte), wie Torvosaurus."""
    for i in range(n):
        u = 0.42 + 0.56 * i / (n - 1)
        q = along(d, ("tail", "body", "neck"), u)
        sz = 0.28 + 0.2 * min(1.0, q["w"] / 1.3)
        for side, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.2, q["h"] / 2)))
            fr = Frame(pos, rot(pitch(q["a"]), roll(-12 * s)))
            d.box(f"osd{i}{side}", (sz * 1.2, sz, 0.1), (0, 0, 0.03), "gdd", q["joint"], frame=fr, lod=LOD_DETAIL)
            d.add(f"osk{i}{side}", "pyramid", (sz * 0.8, sz * 0.7, sz * 1.05), fr.p((0, 0, 0.08 + sz * 0.52)), fr.r,
                  "bd", q["joint"])


# massiger Körper: Rumpf, Hals und Schwanzwurzel breiter und höher
path = copy.deepcopy(A["spine"]["path"])
path["wh"] = [(round(w * f, 3), round(h * f, 3)) for (w, h), f in
              zip(path["wh"], (1, 1, 1, 1.1, 1.2, 1.25, 1.3, 1.3, 1.3, 1.35))]

RECIPE = hybrid(
    A, B, id="Torvorex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=[],
    palette=PAL,
    spine_kw=dict(path=path),
    head_kw=dict(scale=1.3, snout=1.2, width=1.0, height=1.04, tilt=-3, jaw_open=20, bumps=2),
    extras=[torvo_jaw, plates, extra(B, "neck_bulge"), thumb,
            rex_head_details(A, keep=("head",)), diet(246)],
)
# dicke Beine und Arme wie beim Torvosaurus
RECIPE["limbs"] = [(arms, dict(A["limbs"][0][1], thick=1.8, shoulder=(1.0, 0.78, 1.96))),
                   (biped_legs, dict(A["limbs"][1][1], thick=1.38, hip=(-0.3, 0.84, 1.78)))]


def build():
    return assemble(RECIPE)
