"""Protoraptor – Protoceratops + Velociraptor. Flinker, gefiederter Velociraptor (lange Federarme, Sichelkralle,
steifer Schwanz mit Federfahne) trägt den Schnabelkopf des Protoceratops mit Nasenhöcker und Nackenschild.
Sandgrün. Bauplan Raptor."""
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

A = load_recipe("Protoceratops")
B = load_recipe("Velociraptor")

RECIPE = hybrid(
    A, B, id="Protoraptor", plan="Raptor",
    head="a", spine="b", limbs="b",
    features=["b:feathers", "a:horns", "a:frill"],
    palette=mix_palettes(A["palette"], B["palette"], 0.7, take_from_a=("gl", "am")),
    head_kw=dict(scale=0.85, tilt=-6),
    extras=[autolod],
)
f = RECIPE["features"]
f = tune(f, frill, width=1.75, height=1.05, tilt=54, rim=9)
f = tune(f, horns, length=0.3)
RECIPE["features"] = f


def build():
    return assemble(RECIPE)
