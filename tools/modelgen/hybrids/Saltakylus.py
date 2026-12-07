"""Saltakylus – Saltasaurus + Ankylosaurus. Kleiner, breiter, schildkrötenflacher Panzer-Sauropode: Knochenplatten mit
Kegelknubbeln (Saltasaurus), Seitenstacheln, Keulenschwanz und Schädelhörner (Ankylosaurus) an einem mittellangen
Hals. Bauplan Sauropod."""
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

A = load_recipe("Saltasaurus")
B = load_recipe("Ankylosaurus")
MA = load_module("Saltasaurus")


def plates(d, n=7):
    """Saltasaurus-Panzerplatten (Mittelreihe + Kantenreihen mit Kegelknubbeln), mit n Positionen."""
    for i in range(n):
        t = i / (n - 1)
        u = 0.97 - 0.82 * t
        q = along(d, ("tail", "body"), u)
        w, h = q["w"], q["h"]
        sz = 0.55 * (0.5 + 0.5 * min(1.0, w / 1.4))
        off = 0.08 if i % 2 else -0.08
        spots_ = [("m", 0.0, h / 2 + 0.07, 0.0, 1.0, "gdd")]
        for sd, s in SIDES:
            spots_.append((f"e{sd}", s * w * 0.36, h / 2 + 0.06, -s * 18.0, 0.8, "gd"))
        for nm, y, z, rl, f, plate in spots_:
            fr = Frame(vadd(q["pos"], R(q["a"], (off, y, z))), rot(pitch(q["a"]), roll(rl)))
            bs = sz * f
            d.box(f"ost{i}{nm}", (bs * 1.2, bs, 0.09), (0, 0, 0), plate, q["joint"], frame=fr)
            d.pyramid(f"ostk{i}{nm}", (bs * 0.62, bs * 0.58, bs * 0.95), (0, 0, 0.045 + bs * 0.47), "gl",
                      q["joint"], frame=fr)


def side_spikes(d, n=3):
    """Lange Seitenstacheln der Ankylosaurus-Panzerung an den Rumpfflanken."""
    for i in range(n):
        q = along(d, ("body", "tail"), 0.2 + 0.7 * i / max(1, n - 1))
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.3)))
            d.spike(f"osp{i}{sd}", 0.3, 0.8, pos, R(q["a"], (-0.3, s * 1.0, 0.3)), "bd", q["joint"])


RECIPE = hybrid(
    A, B, id="Saltakylus", plan="Sauropod", base_scale=0.72,
    head="a", spine="a", limbs="a",
    features=[C(club_tail, size=0.7, role="gd", knob_role="bd"),
              C(horns, where="skull", length=0.4, base=0.15, segs=1, up=-10, out=65, curve=0, role="gdd",
                tip_role="bd"),
              C(horns, where="cheek", length=0.26, base=0.12, segs=1, up=-35, out=70, curve=0, role="gdd",
                tip_role="bd"),
              C(back_plates, n=5, kinds=("neck",), u_from=0.1, u_to=0.9, height=0.42, parts=3, role="gd",
                shape="spike", alternate=False)],
    palette=mix_palettes(A["palette"], B["palette"], 0.35, take_from_b=("gdd",)),
    head_kw=dict(scale=0.85, tilt=-14),
    extras=[plates, side_spikes] + xtra(A, "shape_legs") + [autolod],
)
RECIPE["spine"] = dict(
    path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=2.6, body_len=2.6, neck_len=3.9, hip_x=-1.1,
                    back_z=1.8, body_rise=0.2, body_curve=1.0, body_arch=0.18, body_w=2.15, body_h=1.35,
                    tail_base=1.0, tail_end=0.24, tail_lift=-0.3, tail_bend=1.0, neck_angle=46, neck_bend=-4,
                    neck_w=0.95, neck_end=0.6),
    tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
    stripes_on=("neck",), scales_on=(), muscles_on=(),
)


def build():
    return assemble(RECIPE)
