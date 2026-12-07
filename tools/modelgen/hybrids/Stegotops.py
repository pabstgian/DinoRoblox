"""Stegotops – Stegosaurus + Triceratops. Stego-Körper (hoher Buckelrücken, orange Plattenreihe, Schwanzstacheln)
mit Triceratops-Kopf: Papageienschnabel, zwei lange Stirnhörner, Nasenhorn und Nackenschild. Bauplan Armored."""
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

A = load_recipe("Stegosaurus")
B = load_recipe("Triceratops")

RECIPE = hybrid(
    A, B, id="Stegotops", plan="Armored",
    head="b", spine="a", limbs="a",
    features=["a:*", "b:horns", "b:frill"],
    palette=mix_palettes(A["palette"], B["palette"], 0.45, take_from_a=("gd", "gdd")),
    head_kw=dict(scale=1.0, tilt=-4),
    extras=xtra(A, "trim_low") + [autolod],
)
f = RECIPE["features"]
f = tune(f, frill, width=1.7, height=1.15, tilt=62, rim=7)
f = tune(f, back_plates, n=10)
f = tune(f, horns, where="brow", length=1.15)
RECIPE["features"] = f


def build():
    return assemble(RECIPE)
