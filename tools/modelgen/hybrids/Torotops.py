"""Torotops – Torosaurus + Triceratops. Stämmiger Triceratops-Körper mit seinen drei Hörnern, aber hinter dem Kopf der
riesige, steil aufgestellte Fensterschild des Torosaurus (zwei Löcher, Randzacken, dicker Rahmen) wie ein
Blockschild. Ocker mit Petrol. Bauplan Ceratopsian."""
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

A = load_recipe("Torosaurus")
B = load_recipe("Triceratops")
MA = load_module("Torosaurus")


def shield(d):
    """Torosaurus-Fensterschild: breiter, steiler und dicker als beim Original."""
    MA.big_frill(d, width=2.4, length=1.8, tilt=42.0, T=0.14)


RECIPE = hybrid(
    A, B, id="Torotops", plan="Ceratopsian",
    head="b", spine="b", limbs="b",
    features=["b:horns"],
    palette=mix_palettes(A["palette"], B["palette"], 0.7, take_from_a=("gl", "gd", "gdd", "am")),
    head_kw=dict(scale=1.3, tilt=-6),
    extras=[shield, autolod],
)
RECIPE["features"] = tune(RECIPE["features"], horns, where="brow", length=1.1, up=24, out=12)


def build():
    return assemble(RECIPE)
