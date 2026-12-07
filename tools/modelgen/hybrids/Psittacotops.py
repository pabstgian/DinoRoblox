"""Psittacotops – Psittacosaurus + Triceratops. Kleiner Zweibeiner mit Borstenschwanz und hohem orangem
Papageienschnabel (Psittacosaurus), dazu Brauenhörner und ein Nackenschild (Triceratops). Bauplan Ceratopsian
(die kleinen Arme heissen wie beim Psittacosaurus FrontUpper/FrontLower)."""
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

A = load_recipe("Psittacosaurus")
B = load_recipe("Triceratops")

RECIPE = hybrid(
    A, B, id="Psittacotops", plan="Ceratopsian", base_scale=0.8,
    head="a", spine="a", limbs="a",
    features=["a:*",
              C(horns, where="brow", length=0.8, base=0.15, segs=3, up=26, out=10, curve=-7),
              C(frill, width=1.65, height=1.05, tilt=60, curve=9, rows=4, rim=9)],
    palette=mix_palettes(A["palette"], B["palette"], 0.2, take_from_a=("g", "bd", "gd"), take_from_b=("gl",)),
    head_kw=dict(scale=0.95),
    extras=xtra(A, "short_arms", "parrot_beak") + [autolod],
)


def build():
    return assemble(RECIPE)
