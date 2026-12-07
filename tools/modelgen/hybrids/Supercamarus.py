"""Supercamarus – Supersaurus + Camarasaurus. Riesenrumpf mit rundem Rückenbuckel und langem Peitschenschwanz
(Supersaurus), dazu der kurze, sehr dicke S-Hals und der riesige Kastenkopf mit Nasenbuckel (Camarasaurus).
Olivgelb. Bauplan Sauropod."""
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

A = load_recipe("Supersaurus")
B = load_recipe("Camarasaurus")
MA = load_module("Supersaurus")
MB = load_module("Camarasaurus")

RECIPE = hybrid(
    A, B, id="Supercamarus", plan="Sauropod", base_scale=0.95,
    head="b", spine="a", limbs="a",
    features=[],
    palette=mix_palettes(A["palette"], B["palette"], 0.55),
    head_kw=dict(scale=1.05, tilt=-16),
    extras=[MA.hump_dome(n=6, rise=0.7), MA.whip_tail, MB.box_head]
           + [MA.leg_shape(hind=dict(thighU=(0.6, 0.85, 1.28), thighD=(0.72, 0.9, 1.0)),
                           front=dict(thighU=(0.62, 0.88, 1.22), thighD=(0.75, 0.9, 1.0)))] + [autolod],
)
RECIPE["spine"] = dict(
    path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.4, body_len=2.8, neck_len=3.4, hip_x=-1.3,
                    back_z=2.9, body_rise=0.3, body_curve=1.0, body_arch=0.2, body_w=1.9, body_h=1.9,
                    tail_base=1.0, tail_end=0.09, tail_lift=-1.0, tail_bend=1.2, neck_angle=66, neck_bend=-16,
                    neck_w=1.2, neck_end=0.8),
    tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
    stripes_on=("tail", "body", "neck"), scales_on=("tail",),
)
RECIPE["limbs"] = [
    C(quad_legs, stride=7,
      hind=dict(scale=1.2, thick=1.25, thigh=1.05, shin=1.0, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
      front=dict(scale=1.18, thick=1.18, thigh=1.1, shin=1.0, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
]


def build():
    return assemble(RECIPE)
