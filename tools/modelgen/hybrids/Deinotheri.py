"""Deinotheri = Deinocheirus + Therizinosaurus. Aufrechter Therizinosaurus-Körper (dicker Bauch, Federkleid, lange Arme
mit drei riesigen Sensenklauen) mit dem hohen Rückenbuckel und dem langen, flachen Löffel-Entenschnabel des Deinocheirus.
Sandbraun mit Rostrot (Buckel) und Waldgrün (Federn). Plan Raptor (Körperbau Therizinosaurus)."""
from lib import *

A = load_recipe("Deinocheirus")
B = load_recipe("Therizinosaurus")

PAL = palette(
    (0.50, 0.46, 0.32),                 # g  Sand-Oliv
    light=(0.62, 0.66, 0.40),           # gl Therizinosaurus-Grün
    dark=(0.66, 0.30, 0.16),            # gd Rostrot (Buckel, Streifen)
    darker=(0.20, 0.17, 0.12),
    belly=(0.93, 0.87, 0.72),
    belly_dark=(0.86, 0.66, 0.28),
    mouth=(0.80, 0.41, 0.43),
    eye=(0.95, 0.66, 0.14),
)

hump = [e for e in A["extras"] if e.__name__ == "hump"]
scythes = [e for e in B["extras"] if e.__name__ == "scythe_claws"]


def lod_trim(d, target=154):
    """Kleinste Kern-Teile (paarweise links/rechts) auf LOD_DETAIL setzen, damit detail=low unter ~160 Teilen bleibt."""
    need = d.count(1) - target
    if need <= 0:
        return
    by_name = {p.name: p for p in d.parts}
    left = {}
    for p in d.parts:
        if p.lod == LOD_CORE:
            left[p.joint] = left.get(p.joint, 0) + 1
    for p in sorted((p for p in d.parts if p.lod == LOD_CORE), key=lambda q: q.volume):
        if need <= 0:
            break
        group = [p]
        if p.name[-1] in "LR":
            mate = by_name.get(p.name[:-1] + ("R" if p.name[-1] == "L" else "L"))
            if mate is not None and mate.lod == LOD_CORE:
                group.append(mate)
        if p.lod != LOD_CORE or any(left[q.joint] <= 1 for q in group):
            continue
        for q in group:
            q.lod = LOD_DETAIL
            left[q.joint] -= 1
            need -= 1

RECIPE = hybrid(
    A, B, id="Deinotheri", plan="Raptor",
    head="a", spine="b", limbs="b",
    features=["b:feathers", "b:feather_crest"],
    extras=hump + scythes + [lod_trim],
    palette=PAL,
    base_scale=1.1,
    head_kw=dict(scale=0.9, tilt=-12),
)


def build():
    return assemble(RECIPE)
