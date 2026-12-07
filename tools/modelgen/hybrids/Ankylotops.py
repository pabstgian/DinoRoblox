"""Ankylotops – Ankylosaurus + Triceratops. Flacher, breiter Panzer-Körper mit Osteoderm-Platten, Seitenstacheln und
Keulenschwanz (Ankylosaurus) unter einem Triceratops-Kopf mit zwei langen Stirnhörnern, Nasenhorn und hohem
Nackenschild. Bauplan Armored."""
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

A = load_recipe("Ankylosaurus")
B = load_recipe("Triceratops")
MA = load_module("Ankylosaurus")


def armor(d):
    """Ankylosaurus-Osteoderm-Panzer (weniger Positionen als beim Original)."""
    MA.osteoderm(d, n=6, size=0.55, rows=(0.0, 0.3))


RECIPE = hybrid(
    A, B, id="Ankylotops", plan="Armored",
    head="b", spine="a", limbs="a",
    features=["a:club_tail", "b:horns", "b:frill"],
    palette=mix_palettes(A["palette"], B["palette"], 0.3, take_from_a=("gd", "gdd"), take_from_b=("gl",)),
    head_kw=dict(scale=1.05, tilt=-6, width=1.1),
    extras=[armor] + xtra(A, "trim_low") + [autolod],
)
f = RECIPE["features"]
f = tune(f, frill, width=2.4, height=1.9, tilt=76, curve=7, rim=9)
f = tune(f, horns, where="brow", length=1.05)
RECIPE["features"] = f


def build():
    return assemble(RECIPE)
