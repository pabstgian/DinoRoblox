"""Coryparasaur – Corythosaurus + Parasaurolophus. Goldgrüner Hadrosaurier mit Doppelkamm: vorne der hohe rote
Helmkamm (Corythosaurus), aus dessen Oberseite die lange Röhre des Parasaurolophus nach hinten schwingt.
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

A = load_recipe("Corythosaurus")
B = load_recipe("Parasaurolophus")


def helmet_tube(d):
    """Röhrenkamm (Parasaurolophus-Bauweise) über dem Helm: von der Helmspitze nach hinten und leicht abwärts."""
    hk = d.head
    sc = hk.scale
    pts = [(0.62, 1.12), (0.1, 1.34), (-0.6, 1.4), (-1.3, 1.3), (-1.9, 1.1)]
    P = [hk.p((x, 0, z), stretch=False) for x, z in pts]
    up = hk.dir((0, 0, 1))
    for k in range(len(P) - 1):
        f = 1 - 0.07 * k
        d.beam(f"htube{k}", P[k], P[k + 1], 0.32 * sc * f, 0.28 * sc * f, "gd", "Head", extend=0.06, up=up)
        d.beam(f"htubetop{k}", vadd(P[k], hk.dir((0, 0, 0.12 * sc))), vadd(P[k + 1], hk.dir((0, 0, 0.12 * sc))),
               0.1 * sc, 0.05 * sc, "gl", "Head", up=up, lod=LOD_DETAIL)
    d.add("htubecap", "box", (0.12 * sc, 0.24 * sc, 0.18 * sc), P[-1], hk.R(), "gdd", "Head")
    for k in (1, 3):
        q = vlerp(P[k], P[k + 1], 0.5)
        d.box(f"htubeband{k}", (0.1 * sc, 0.32 * sc, 0.28 * sc), q, "gdd", "Head", rot=hk.R(), lod=LOD_DETAIL)


RECIPE = hybrid(
    A, B, id="Coryparasaur", plan="Ornithopod",
    head="a", spine="a", limbs="a",
    features=["a:*"],
    palette=mix_palettes(A["palette"], B["palette"], 0.3, take_from_a=("gd", "am")),
    head_kw=dict(crest_size=1.15, scale=0.78, tilt=-8),
    extras=[helmet_tube, autolod],
)


def build():
    return assemble(RECIPE)
