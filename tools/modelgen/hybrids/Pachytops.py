"""Pachytops – Pachycephalosaurus + Triceratops. Massiger Triceratops-Körper mit kurzem Nackenschild und zwei
Brauenhörnern, aber mit der dicken, hellen Knochenkuppel samt Knubbeln und Stachel-Schelf des Pachycephalosaurus
als Kopf. Bauplan Ceratopsian."""
from lib import *

def xtra(r, *names):
    """extras eines Elternteils nach Funktionsname (z.B. 'neural_spines')."""
    return [f for f in r.get("extras", []) if f.__name__ in names]


def tune(feats, fn, where=None, **kw):
    """Parameter von Merkmalen ändern (nach Funktion, optional nach where=)."""
    return [(f, dict(k, **kw)) if f is fn and (where is None or k.get("where") == where) else (f, k)
            for f, k in feats]


def prune(*prefixes):
    """extra: Teile entfernen, deren Name mit einem der Präfixe beginnt (Teilezahl senken)."""
    def run(d):
        d.remove(lambda p: p.name.startswith(prefixes))
    return run


def autolod(d, keep=158):
    """extra (zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens keep Teile hat."""
    core = [p for p in d.parts if p.lod <= LOD_CORE]
    per = {}
    for p in core:
        per[p.joint] = per.get(p.joint, 0) + 1
    for p in sorted(core, key=lambda p: p.volume):
        if d.count(1) <= keep:
            break
        if per[p.joint] > 1:
            p.lod = LOD_DETAIL
            per[p.joint] -= 1

A = load_recipe("Pachycephalosaurus")
B = load_recipe("Triceratops")

RECIPE = hybrid(
    A, B, id="Pachytops", plan="Ceratopsian",
    head="a", spine="b", limbs="b",
    features=["b:frill", "b:horns"],
    palette=mix_palettes(A["palette"], B["palette"], 0.55, take_from_a=("gl",)),
    head_kw=dict(scale=1.3, tilt=-8, jaw_open=10),
    extras=xtra(A, "dome_detail") + [autolod],
)
f = RECIPE["features"]
f = tune(f, frill, width=1.7, height=1.1, tilt=56, rim=7)
f = tune(f, horns, where="brow", length=0.85)
f = [x for x in f if not (x[0] is horns and x[1].get("where") == "nose")]
RECIPE["features"] = f


def build():
    return assemble(RECIPE)
