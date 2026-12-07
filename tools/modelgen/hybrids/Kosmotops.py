"""Kosmotops – Kosmoceratops + Triceratops. Violetter Kosmoceratops-Körper mit breitem Schild voller nach vorn
gebogener Haken, dazu die langen, geraden Stirnhörner und das Nasenhorn des Triceratops; ockerfarbene Flecken
und Hornspitzen. Bauplan Ceratopsian."""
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

A = load_recipe("Kosmoceratops")
B = load_recipe("Triceratops")

RECIPE = hybrid(
    A, B, id="Kosmotops", plan="Ceratopsian",
    head="a", spine="a", limbs="a",
    features=["a:frill", "b:horns"],
    palette=mix_palettes(A["palette"], B["palette"], 0.3, take_from_b=("gl",)),
    head_kw=dict(scale=1.2, tilt=-6),
    extras=xtra(A, "frill_hooks") + [autolod],
)
f = RECIPE["features"]
f = tune(f, horns, where="brow", length=1.15, up=20, out=18)
RECIPE["features"] = f


def build():
    return assemble(RECIPE)
