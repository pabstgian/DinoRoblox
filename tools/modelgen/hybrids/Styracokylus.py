"""Styracokylus – Styracosaurus + Ankylosaurus. Styracosaurus-Kopf mit Strahlenkrone aus langen Stacheln und
Riesen-Nasenhorn, Körper mit Osteoderm-Platten und langen Seitenstacheln und Keulenschwanz (Ankylosaurus).
Bauplan Ceratopsian."""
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

A = load_recipe("Styracosaurus")
B = load_recipe("Ankylosaurus")
MA = load_module("Styracosaurus")
MB = load_module("Ankylosaurus")


def armor(d):
    """Ankylosaurus-Osteoderm: Mittelreihe mit Kegeln und lange Seitenstacheln."""
    MB.osteoderm(d, n=3, size=0.62, rows=(0.0,), spike_len=1.0)


RECIPE = hybrid(
    A, B, id="Styracokylus", plan="Ceratopsian",
    head="a", spine="a", limbs="a",
    features=["a:*", "b:club_tail"],
    palette=mix_palettes(A["palette"], B["palette"], 0.35, take_from_b=("gdd",)),
    extras=xtra(A, "crown_spikes") + [armor, autolod],
)
RECIPE["features"] = tune(RECIPE["features"], club_tail, size=0.7, handle=False)


def build():
    return assemble(RECIPE)
