"""Huayangokentrus = Huayangosaurus + Kentrosaurus. Kentrosaurus-Körper mit langem Schwanz, dazu die kleinen spitzen
Rückenplatten des Huayangosaurus, die langen Hüft-/Schwanzstacheln und der Dreier-Thagomizer des Kentrosaurus,
Schulterstachel-Paare und die kurze, tiefe Huayangosaurus-Schnauze. Mauve-Sand mit goldenen Platten, roten Stacheln.
Plan Armored (Körperbau Kentrosaurus)."""
from lib import *

A = load_recipe("Huayangosaurus")
B = load_recipe("Kentrosaurus")

PAL = palette(
    (0.66, 0.50, 0.44),                 # g  Mauve-Sand
    light=(0.80, 0.66, 0.56),
    dark=(0.96, 0.76, 0.30),            # gd Huayangosaurus-Gold (Platten)
    darker=(0.40, 0.18, 0.18),          # gdd Kentrosaurus-Rotbraun
    belly=(0.96, 0.88, 0.76),
    eye=(0.90, 0.40, 0.20),
)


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
    A, B, id="Huayangokentrus", plan="Armored",
    head="a", spine="b", limbs="b",
    features=[
        # kleine spitze Plattenreihe an Hals und Schulter (Huayangosaurus)
        C(back_plates, n=7, kinds=("body", "neck"), u_from=0.4, u_to=0.92, height=0.95, peak=0.4, parts=3,
          lean=4, min_h=0.45, tip_role="gd", vein_role="gdd"),
        # lange Stachelreihe auf Hüfte und Schwanz (Kentrosaurus)
        C(back_plates, n=7, kinds=("tail", "body"), u_from=0.12, u_to=0.58, height=1.15, shape="spike",
          alternate=True, offset=0.2, role="w", tip_role="gd", peak=0.6, min_h=0.5),
        "a:shoulder_spikes",
        "b:tail_spikes",
    ],
    extras=B["extras"] + [lod_trim],
    palette=PAL,
    base_scale=0.9,
)


def build():
    return assemble(RECIPE)
