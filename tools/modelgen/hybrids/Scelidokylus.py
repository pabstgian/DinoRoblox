"""Scelidokylus = Scelidosaurus + Ankylosaurus. Schlanker Scelidosaurus-Körper mit hoher Hüfte und langem Schwanz
(Kegelreihen, Nackenschilde), dazu der breite Hörnerkopf des Ankylosaurus, dessen Osteoderm-Panzer und die grosse
Keulenspitze am Schwanzende. Rotbraun mit sandfarbenen Panzerplatten. Plan Armored (Körperbau Scelidosaurus)."""
from lib import *

A = load_recipe("Scelidosaurus")
B = load_recipe("Ankylosaurus")

PAL = palette(
    (0.58, 0.44, 0.35),                 # g  Rotbraun (Scelidosaurus) + Ankylosaurus-Grau
    light=(0.72, 0.58, 0.46),
    dark=(0.86, 0.68, 0.40),            # gd Sand/Ocker (Platten, Keule)
    darker=(0.30, 0.22, 0.19),
    belly=(0.90, 0.84, 0.68),
    eye=(1.0, 0.70, 0.14),
)


def small_osteoderm(d):
    """Osteoderm-Panzer des Ankylosaurus, aber nur ein kurzer Gürtel über dem Rücken (Teilezahl)."""
    from lib.core import vadd, R
    for i in range(3):
        u = 0.28 + 0.2 * i
        q = along(d, ("body",), u)
        for sd, s in (("", 0), ("L", 1), ("R", -1)):
            y = 0.0 if s == 0 else s * q["w"] * 0.33
            pos = vadd(q["pos"], R(q["a"], (0, y, q["h"] / 2 + 0.06)))
            sz = 0.5 if s == 0 else 0.4
            d.add(f"sosd{i}{sd}", "box", (sz, sz * 0.8, 0.12), pos, pitch(q["a"]), "gd" if (i + (s != 0)) % 2 == 0 else "gdd",
                  q["joint"])
            d.add(f"sosk{i}{sd}", "pyramid", (sz * 0.55, sz * 0.5, sz * 0.8), vadd(pos, R(q["a"], (0, 0, 0.06 + sz * 0.4))),
                  pitch(q["a"]), "bd", q["joint"])


def keels(d):
    """Scelidosaurus-Kegelreihen, aber nur 2 Reihen je Seite (Teilezahl)."""
    keel_rows(d, n=8, rows=(30.0, 72.0), size=0.42)


keel_rows = [e for e in A["extras"] if e.__name__ == "keel_rows"][0]
others = [e for e in A["extras"] if e.__name__ != "keel_rows"]

RECIPE = hybrid(
    A, B, id="Scelidokylus", plan="Armored",
    head="b", spine="a", limbs="a",
    features=["b:club_tail", "b:horns"],
    extras=[keels] + others + [small_osteoderm],
    palette=PAL,
    base_scale=1.0,
    head_kw=dict(scale=0.62, width=1.25, height=0.95),
)
RECIPE["features"] = [(fn, dict(kw, size=0.75) if fn is club_tail else kw) for fn, kw in RECIPE["features"]]


def build():
    return assemble(RECIPE)
