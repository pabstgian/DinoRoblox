"""Pachyrhinokylus – Pachyrhinosaurus + Ankylosaurus. Pachyrhinosaurus-Schädel mit dickem Nasenbuckel, breitem Schild und
zwei Haken, Körper mit Ankylosaurus-Panzer: Osteoderm-Platten mit Kegeln und lange Seitenstacheln.
Schiefergrau mit sandfarbenem Panzer. Bauplan Ceratopsian."""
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

A = load_recipe("Pachyrhinosaurus")
B = load_recipe("Ankylosaurus")
MA = load_module("Pachyrhinosaurus")
MB = load_module("Ankylosaurus")


def armor(d):
    """Ankylosaurus-Osteoderm: Mittelreihe plus Seitenreihe, Kegel und Seitenstacheln."""
    MB.osteoderm(d, n=4, size=0.62, rows=(0.0, 0.3), spike_len=0.95)


RECIPE = hybrid(
    A, B, id="Pachyrhinokylus", plan="Ceratopsian",
    head="a", spine="a", limbs="a",
    features=["a:frill"],
    palette=mix_palettes(A["palette"], B["palette"], 0.4, take_from_b=("gd", "gdd")),
    extras=xtra(A, "nose_boss", "frill_hooks") + [armor, autolod],
)


def build():
    return assemble(RECIPE)
