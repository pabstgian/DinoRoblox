"""Stygitops – Stygimoloch + Triceratops. Triceratops-Körper und -Schädel (Schnabel, Brauenhörner, Nasenhorn) mit
niedrigem Nackenschild, aus dem der Kranz langer Hornstacheln des Stygimoloch nach hinten und aussen ragt.
Dunkles Graubraun mit orangen Streifen. Bauplan Ceratopsian."""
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

A = load_recipe("Stygimoloch")
B = load_recipe("Triceratops")


def spike_crown(d, k=1.45):
    """Kranz langer Hornstacheln des Stygimoloch (Stellung wie beim Original), um k länger, sitzt am Schildansatz."""
    hk = d.head
    sc = hk.scale
    big = [((-0.12, 0.30, 0.62), (-0.7, 0.55, 0.5), 1.0, 0.14),
           ((-0.15, 0.40, 0.5), (-0.55, 0.8, 0.1), 0.85, 0.13),
           ((-0.05, 0.18, 0.74), (-0.75, 0.2, 0.7), 0.9, 0.12),
           ((0.08, 0.44, 0.62), (-0.1, 0.9, 0.35), 0.62, 0.11)]
    for side, s in SIDES:
        for i, (p, dr, L, b) in enumerate(big):
            d.spike(f"horn{side}{i}", b * sc * 1.15, L * sc * 0.8 * k, hk.p((p[0], p[1] * s, p[2]), stretch=False),
                    hk.dir((dr[0], dr[1] * s, dr[2])), "w", hk.joint, lod=LOD_DETAIL if i == 3 else LOD_CORE)
        for i in range(3):
            hk.box(f"dknob{side}{i}", (0.1, 0.1, 0.09), (0.2 + 0.25 * i, 0.4 * s, 0.7), "gdd", stretch=False,
                   uniform=True, rot_=yaw(45), lod=LOD_DETAIL)

RECIPE = hybrid(
    A, B, id="Stygitops", plan="Ceratopsian",
    head="b", spine="b", limbs="b",
    features=["b:*"],
    palette=mix_palettes(A["palette"], B["palette"], 0.3, take_from_a=("g", "gl", "gd", "gdd", "am")),
    head_kw=dict(scale=1.15, tilt=-6),
    extras=[spike_crown, autolod],
)
f = RECIPE["features"]
f = tune(f, frill, width=1.5, height=0.95, tilt=50, rim=7)
f = tune(f, horns, where="brow", length=0.8)
f = tune(f, horns, where="nose", length=0.55)
RECIPE["features"] = f


def build():
    return assemble(RECIPE)
