"""Argentibrachio – Argentinosaurus + Brachiosaurus. Der Gigant: tonnenbreiter Fassrumpf mit Säge-Rücken und
Säulenbeinen (Argentinosaurus) trägt den hohen, steil aufragenden Hals mit Nasenbogen-Helm und Halskamm
(Brachiosaurus), Vorderbeine länger als die Hinterbeine. Riese (base_scale 1.3): Grössenwarnung gewollt.
Bauplan Sauropod."""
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

A = load_recipe("Argentinosaurus")
B = load_recipe("Brachiosaurus")
MA = load_module("Argentinosaurus")
MB = load_module("Brachiosaurus")

RECIPE = hybrid(
    A, B, id="Argentibrachio", plan="Sauropod", base_scale=1.3,
    head="b", spine="a", limbs="a",
    features=["a:spots"],
    palette=mix_palettes(A["palette"], B["palette"], 0.4),
    head_kw=dict(scale=0.72, tilt=-28),
    extras=[MA.neural_spines, MA.barrel_belly, MB.nasal_helmet, MB.neck_crest]
           + [MA.leg_shape(hind=dict(thighU=(0.58, 0.84, 1.3), thighD=(0.7, 0.9, 1.0), foot=1.15),
                           front=dict(thighU=(0.6, 0.86, 1.25), thighD=(0.72, 0.9, 1.0), foot=1.15))] + [autolod],
)
RECIPE["spine"] = dict(
    path=spine_path(n_tail=5, n_body=3, n_neck=4, tail_len=3.6, body_len=3.0, neck_len=4.2, hip_x=-1.3,
                    back_z=2.6, body_rise=0.9, body_curve=1.0, body_arch=0.35, body_w=2.4, body_h=2.3,
                    tail_base=1.2, tail_end=0.14, tail_lift=-0.9, tail_bend=1.2, neck_angle=68, neck_bend=-4,
                    neck_w=1.15, neck_end=0.45),
    tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
    stripes_on=("tail", "body", "neck"), scales_on=(),
)
RECIPE["limbs"] = [
    C(quad_legs, stride=5,
      hind=dict(scale=0.99, thick=1.6, thigh=0.9, shin=0.8, meta=0.4, knee=-8, ankle=8, foot="pillar", toes=3),
      front=dict(scale=1.14, thick=1.55, thigh=1.0, shin=0.95, meta=0.45, knee=5, ankle=-5, foot="pillar", toes=3)),
]


def build():
    return assemble(RECIPE)
