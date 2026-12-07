"""Brachiodocus – Brachiosaurus + Diplodocus. Brachiosaurus-Vorderteil (fast senkrechter Hals, hohe Schultern, längere
Vorderbeine, Nasenbogen-Helm mit längerer Schnauze) mit dem endlosen Peitschenschwanz und dem Stachelkamm des
Diplodocus. Bauplan Sauropod."""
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

A = load_recipe("Brachiosaurus")
B = load_recipe("Diplodocus")
MA = load_module("Brachiosaurus")
MB = load_module("Diplodocus")

RECIPE = hybrid(
    A, B, id="Brachiodocus", plan="Sauropod", base_scale=0.85,
    head="a", spine="a", limbs="a",
    features=["a:spots"],
    palette=mix_palettes(A["palette"], B["palette"], 0.55),
    head_kw=dict(scale=0.9, snout=1.3, tilt=-26),
    extras=[MB.whip_tail(n=6), MB.dermal_spikes(n=18, u_from=0.05, u_to=0.78), MA.nasal_helmet, MA.withers]
           + xtra(A, "shape_legs") + [autolod],
)
RECIPE["spine"] = dict(
    path=spine_path(n_tail=7, n_body=3, n_neck=4, tail_len=5.0, body_len=2.5, neck_len=3.3, hip_x=-1.2,
                    back_z=2.2, body_rise=1.3, body_curve=1.0, body_arch=0.12, body_w=1.35, body_h=1.45,
                    tail_base=0.82, tail_end=0.08, tail_lift=-0.3, tail_bend=1.8, neck_angle=78, neck_bend=-4,
                    neck_w=0.8, neck_end=0.38),
    tail_joints=4, neck_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.85,
    stripes_on=("tail", "body", "neck"), scales_on=(),
)
RECIPE["features"] = tune(RECIPE["features"], spots, n=7)


def build():
    return assemble(RECIPE)
