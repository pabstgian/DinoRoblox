"""Amargadocus – Amargasaurus + Diplodocus. Der Doppelreihen-Dornenkamm auf dem kurzen Hals (Amargasaurus) trifft den
endlos langen Peitschenschwanz mit Stachelkamm und den langen flachen Kopf des Diplodocus. Niedrig, mit Säulenbeinen.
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

A = load_recipe("Amargasaurus")
B = load_recipe("Diplodocus")
MA = load_module("Amargasaurus")
MB = load_module("Diplodocus")
# etwas weniger, dafür höhere Dornen (spart Teile)
MA.SPIKES[:] = [(0.95, 1.2), (0.85, 1.75), (0.74, 1.8), (0.63, 1.25), (0.51, 0.75), (0.39, 0.45)]

RECIPE = hybrid(
    A, B, id="Amargadocus", plan="Sauropod", base_scale=0.85,
    head="b", spine="a", limbs="a",
    features=[],
    palette=mix_palettes(A["palette"], B["palette"], 0.5),
    head_kw=dict(scale=0.62, snout=1.4, tilt=-14),
    extras=[MA.neck_spikes, MB.whip_tail(n=5), MB.dermal_spikes(n=9, u_from=0.06, u_to=0.5)]
           + xtra(A, "shape_legs") + [autolod],
)
RECIPE["spine"] = dict(
    path=spine_path(n_tail=7, n_body=3, n_neck=3, tail_len=5.2, body_len=2.2, neck_len=1.8, hip_x=-1.0,
                    back_z=1.95, body_rise=0.1, body_curve=1.0, body_arch=0.1, body_w=1.25, body_h=1.25,
                    tail_base=0.75, tail_end=0.07, tail_lift=-0.2, tail_bend=2.0, neck_angle=30, neck_bend=4,
                    neck_w=0.66, neck_end=0.45),
    tail_joints=4, neck_joints=2, belly_from=2, hip_u=0.2, shoulder_u=0.85,
    stripes_on=("body", "neck"), scales_on=(),
)


def build():
    return assemble(RECIPE)
