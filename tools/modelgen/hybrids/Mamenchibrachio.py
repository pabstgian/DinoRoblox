"""Mamenchibrachio – Mamenchisaurus + Brachiosaurus. Absurd langer, dünner Kranhals mit dunklen Halsrippen und
Knochenkeule am Schwanz (Mamenchisaurus), steil schräg aufgerichtet wie bei Brachiosaurus, dazu hohe Schultern,
längere Vorderbeine, Nasenbogen-Helm und helle Flecken (Brachiosaurus). Karminrot mit Türkis. Bauplan Sauropod."""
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

A = load_recipe("Mamenchisaurus")
B = load_recipe("Brachiosaurus")
MA = load_module("Mamenchisaurus")
MB = load_module("Brachiosaurus")

PAL = palette(
    (0.72, 0.31, 0.27),           # g  Karminrot (Mamenchisaurus)
    light=(0.40, 0.72, 0.68),     # gl helles Türkis: Flecken, Muskelfelder (Brachiosaurus)
    dark=(0.46, 0.17, 0.17),
    darker=(0.09, 0.24, 0.28),    # gdd Dunkel-Türkis: Halsrippen, Helm
    belly=(0.95, 0.86, 0.68),
    mouth=(0.86, 0.42, 0.46),
    eye=(0.98, 0.82, 0.18),
)

RECIPE = hybrid(
    A, B, id="Mamenchibrachio", plan="Sauropod", base_scale=0.66,
    head="b", spine="a", limbs="b",
    features=["a:club_tail", "b:spots"],
    palette=PAL,
    head_kw=dict(scale=0.55, arch=0.8, tilt=-20),
    extras=[MA.neck_ribs, MB.nasal_helmet, MB.withers]
           + [MB.leg_shape(hind=dict(thighU=(0.62, 0.86, 1.25), thighD=(0.74, 0.9, 1.0)),
                           front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))] + [autolod],
)
RECIPE["spine"] = dict(
    path=spine_path(n_tail=4, n_body=3, n_neck=6, tail_len=2.4, body_len=2.2, neck_len=6.4, hip_x=-1.0,
                    back_z=2.3, body_rise=1.0, body_curve=1.0, body_arch=0.12, body_w=1.25, body_h=1.4,
                    tail_base=0.75, tail_end=0.3, tail_lift=-0.45, tail_bend=1.0, neck_angle=52, neck_bend=-1.5,
                    neck_w=0.66, neck_end=0.24),
    tail_joints=2, neck_joints=4, belly_from=1, hip_u=0.2, shoulder_u=0.85,
    stripes_on=("body", "neck"), scales_on=("body",),
)
RECIPE["features"] = tune(RECIPE["features"], spots, n=7, kinds=("body", "neck"))


def build():
    return assemble(RECIPE)
