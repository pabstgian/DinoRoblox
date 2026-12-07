"""Mussanorus = Mussaurus + Melanorosaurus. Melanorosaurus-Körper (hoher Hüftbuckel, dicke Säulen-Hinterbeine,
kürzere Vorderbeine mit Daumenkralle, langer Schwanz) mit dem runden Babygesicht der Mussaurus: Kulleraugen,
Pausbacken, Stirnwulst, Kehlfalten und Honigtupfen. Honig-Braun. Plan Sauropod (Körperbau Melanorosaurus)."""
from lib import *

A = load_recipe("Mussaurus")
B = load_recipe("Melanorosaurus")

PAL = palette(
    (0.92, 0.62, 0.30),                 # g  Honig-Orange (Mussaurus)
    light=(1.0, 0.80, 0.50),
    dark=(0.56, 0.32, 0.22),            # gd Melanorosaurus-Braun (Hüftbuckel, Tupfen)
    darker=(0.28, 0.18, 0.14),
    belly=(0.98, 0.92, 0.78),
    mouth=(0.88, 0.48, 0.50),
    eye=(0.26, 0.20, 0.16),
    bd=(0.72, 0.56, 0.40),
)

baby = [e for e in A["extras"] if e.__name__ in ("baby_face", "neck_folds")]
melano = [e for e in B["extras"]]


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
    A, B, id="Mussanorus", plan="Sauropod",
    head="a", spine="b", limbs="b",
    features=["a:spots"],
    extras=baby + melano + [lod_trim],
    palette=PAL,
    base_scale=0.72,
    head_kw=dict(scale=0.78),
)


def build():
    return assemble(RECIPE)
