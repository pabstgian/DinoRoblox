"""Dreadnokylus – Dreadnoughtus + Ankylosaurus. Der riesige Langhals-Sauropode (dicker Hals, Elefantenfüsse, Dreadnoughtus)
im Ankylosaurus-Panzer: Osteoderm-Platten mit Kegeln und Seitenstacheln über dem Rücken, gepanzerter Halsansatz,
Hörner am Schädel und eine Keule am Schwanzende. Riese (base_scale 1.4): Grössenwarnung gewollt. Bauplan Sauropod."""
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

A = load_recipe("Dreadnoughtus")
B = load_recipe("Ankylosaurus")
MA = load_module("Dreadnoughtus")
MB = load_module("Ankylosaurus")


def armor(d):
    """Ankylosaurus-Osteoderm-Panzer, grösser für den Riesenrumpf."""
    MB.osteoderm(d, n=4, size=1.05, rows=(0.0, 0.3), spike_len=1.4, plate_h=0.22)


RECIPE = hybrid(
    A, B, id="Dreadnokylus", plan="Sauropod", base_scale=1.4,
    head="a", spine="a", limbs="a",
    features=[C(club_tail, size=1.15, role="gd", knob_role="bd"),
              C(horns, where="skull", length=0.5, base=0.18, segs=1, up=-10, out=65, curve=0, role="gdd",
                tip_role="bd"),
              ],
    palette=mix_palettes(A["palette"], B["palette"], 0.3, take_from_b=("gd",)),
    extras=[armor] + xtra(A, "shape_legs", "neck_armor") + [prune("nwrinkle", "nknob"), autolod],
)
RECIPE["spine"] = dict(
    RECIPE["spine"],
    path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=6.2, body_len=3.9, neck_len=7.2, hip_x=-1.7,
                    back_z=3.45, body_rise=0.3, body_curve=1.0, body_arch=0.3, body_w=3.0, body_h=2.7,
                    tail_base=1.85, tail_end=0.28, tail_lift=-1.0, tail_bend=1.5, neck_angle=55, neck_bend=-3,
                    neck_w=1.95, neck_end=0.85),
    tail_joints=3,
)
# dunkle Füsse/Knie in sehr dunkel (statt orange)
for fn, kw in RECIPE["limbs"]:
    for k in ("hind", "front"):
        kw[k] = dict(kw[k], roles=dict(dark="gdd"))


def build():
    return assemble(RECIPE)
