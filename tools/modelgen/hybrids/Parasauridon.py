"""Parasauridon – Parasaurolophus + Iguanodon. Kräftiger Iguanodon-Körper (lange Arme mit Daumenstacheln,
Nacken-/Rückenstacheln) trägt den Entenschnabel-Kopf des Parasaurolophus mit dem langen, nach hinten gebogenen
orangen Röhrenkamm. Bauplan Ornithopod."""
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

A = load_recipe("Parasaurolophus")
B = load_recipe("Iguanodon")

RECIPE = hybrid(
    A, B, id="Parasauridon", plan="Ornithopod",
    head="a", spine="b", limbs="b",
    features=["b:*"],
    palette=mix_palettes(A["palette"], B["palette"], 0.45, take_from_a=("gd", "gdd")),
    head_kw=dict(scale=0.78, tilt=-10),
    extras=xtra(A, "long_tube_crest") + xtra(B, "thumb_spikes") + [autolod],
)


def build():
    return assemble(RECIPE)
