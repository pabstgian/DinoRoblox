"""Ouranodon – Ouranosaurus + Iguanodon. Flinker Läufer: hohes rotes Rückensegel und Nasenbuckel (Ouranosaurus) auf
schlankem Körper, dazu Hakenschnabel-Kopf, lange Arme mit grossen Daumenstacheln und Nackenstacheln (Iguanodon).
Bauplan Ornithopod."""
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

A = load_recipe("Ouranosaurus")
B = load_recipe("Iguanodon")

RECIPE = hybrid(
    A, B, id="Ouranodon", plan="Ornithopod",
    head="b", spine="a", limbs="b",
    features=["a:sail", "b:back_plates"],
    palette=mix_palettes(A["palette"], B["palette"], 0.4, take_from_a=("gd", "gdd")),
    head_kw=dict(scale=0.78, tilt=-12),
    extras=xtra(A, "nose_hump") + xtra(B, "thumb_spikes") + [autolod],
)
RECIPE["features"] = tune(RECIPE["features"], back_plates, kinds=("neck",), n=5, u_from=0.1, u_to=0.95)


def build():
    return assemble(RECIPE)
