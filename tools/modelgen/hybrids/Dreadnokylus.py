"""Dreadnokylus – Dreadnoughtus + Ankylosaurus: wandelnde Festung.

Konzept: riesiger, kastenförmiger Sauropoden-Rumpf auf vier Elefanten-Säulenbeinen, darauf ein flacher
Vollpanzer, dessen Ränder wie Burgzinnen (Zinnen-Blöcke mit Kegeln) aufragen. Der dicke Hals ist kurz und
waagrecht nach vorne gestreckt wie ein Rammbalken, links und rechts mit Stachelreihen besetzt.
Eltern-Merkmale:
  Dreadnoughtus – gewaltige Grösse, extrem dicker Hals und Schwanz, Elefanten-Säulenbeine, Sauropoden-Kopf,
                  Hautwülste unter dem Hals.
  Ankylosaurus  – Osteoderm-Panzer mit Kegeln, lange Seitenstacheln, Schädelhörner, Keulenschwanz.
Hybrid-Eigenheit: Burgzinnen-Panzer (flache Festungsplattform auf dem Rücken) + seitliche Stachelreihen am Hals;
Hals nicht hoch (wie der Vater), sondern waagrecht.
Bauplan Sauropod."""
from lib import *
from lib.core import mmul, mvec

PAL = palette(
    (0.36, 0.35, 0.38),          # g  Basaltgrau
    light=(0.55, 0.53, 0.56),
    dark=(0.70, 0.36, 0.20),     # gd Kupfer-Rost: Panzerplatten, Zinnen
    darker=(0.16, 0.15, 0.18),
    belly=(0.80, 0.76, 0.68),
    belly_dark=(0.90, 0.86, 0.74),   # bd knochenweisse Stacheln
    mouth=(0.78, 0.36, 0.40),
    eye=(1.0, 0.55, 0.10),
)


def leg_shape(hind, front=None):
    """Bein-Quader nachformen (aus Dreadnoughtus kopiert): Säulen-Oberschenkel, grosse Elefantenfüsse."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
                k = cfg.get("foot", 1.0)
                if k != 1.0:
                    F = d.anchors[f"{pre}footpt_{side}"]
                    for p in d.parts:
                        if p.name in (f"{pre}foot{side}", f"{pre}pad{side}") or p.name.startswith(f"{pre}nail{side}"):
                            p.size = (p.size[0] * k, p.size[1] * k, p.size[2])
                            p.pos = (F[0] + (p.pos[0] - F[0]) * k, F[1] + (p.pos[1] - F[1]) * k, p.pos[2])
    return shape_legs


def fortress(d, n=5):
    """Flacher Rückenpanzer (Plattform) + Zinnen-Blöcke an beiden Rändern + Seitenstacheln."""
    for i in range(n):
        u = 0.08 + 0.84 * i / (n - 1)
        q = along(d, ("body",), u)
        j = q["joint"]
        fr = Frame(q["pos"], pitch(q["a"]))
        w, h = q["w"], q["h"]
        L = 0.95 * sum(s.len for s in d.spine.of("body")) / n
        top = h / 2
        d.box(f"deck{i}", (L, w * 1.02, 0.16), (0, 0, top + 0.06), "gd" if i % 2 == 0 else "gdd", j, frame=fr)
        d.pyramid(f"deckk{i}", (0.5, 0.5, 0.45), (0, 0, top + 0.36), "bd", j, frame=fr,
                  lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)
        for sd, s in SIDES:
            # Zinne (Merlon) an der Rückenkante
            mh = 0.75 if i % 2 == 0 else 0.5
            d.box(f"merlon{i}{sd}", (L * 0.62, 0.36, mh), (0, s * (w * 0.5 - 0.1), top + 0.1 + mh / 2), "gd" if i % 2 == 0 else "gl", j,
                  frame=fr)
            d.pyramid(f"merlk{i}{sd}", (0.3, 0.3, 0.32), (0, s * (w * 0.5 - 0.1), top + 0.1 + mh + 0.15), "bd", j,
                      frame=fr, lod=LOD_DETAIL)
            # Flankenplatte + Seitenstachel
            d.box(f"flank{i}{sd}", (L * 0.8, 0.1, h * 0.42), (0, s * (w * 0.5 + 0.03), h * 0.12), "gdd", j,
                  frame=fr, lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)
            pos = vadd(q["pos"], R(q["a"], (0, s * w * 0.52, h * 0.05)))
            d.spike(f"fsp{i}{sd}", 0.32, 1.25, pos, R(q["a"], (-0.35, s * 1.0, -0.1)), "bd", j)


def neck_spikes(d, n=4):
    """Seitliche Stachelreihen am Hals (nach aussen-oben) + Nackenplatten oben."""
    for i in range(n):
        u = 0.12 + 0.76 * i / (n - 1)
        q = along(d, ("neck",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        k = 1.0 - 0.3 * i / (n - 1)
        d.box(f"nplate{i}", (0.55 * k, q["w"] * 0.55, 0.16), (0, 0, q["h"] / 2 + 0.05), "gd", q["joint"], frame=fr)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.48, q["h"] * 0.15)))
            d.spike(f"nsp{i}{sd}", 0.22 * k, 0.95 * k, pos, R(q["a"], (-0.25, s * 1.0, 0.45)), "bd", q["joint"])


def neck_folds(d, n=3):
    """Hautwülste unter dem dicken Hals (Dreadnoughtus)."""
    for i in range(n):
        q = along(d, ("neck",), 0.15 + 0.35 * i)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"nfold{i}", (0.34, q["w"] * 0.8, 0.22), (0, 0, -q["h"] / 2 - 0.08), "b", q["joint"], frame=fr)


RECIPE = dict(
    id="Dreadnokylus",
    plan="Sauropod",
    base_scale=1.15,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.6, body_len=3.6, neck_len=2.7, hip_x=-1.7,
                        back_z=3.6, body_rise=0.0, body_curve=1.0, body_arch=0.0, body_w=3.0, body_h=2.5,
                        tail_base=1.6, tail_end=0.45, tail_lift=-1.2, tail_bend=1.3, neck_angle=22, neck_bend=-4,
                        neck_w=1.7, neck_end=1.05),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.15, shoulder_u=0.88,
        stripes_on=("tail", "neck"), scales_on=(), muscles_on=(),
    ),
    head=C(sauropod_head, scale=1.15, arch=0.0, snout=0.95, width=1.25, height=1.05, tilt=-6),
    limbs=[
        C(quad_legs, stride=5,
          hind=dict(scale=1.25, thick=1.75, thigh=1.05, shin=1.0, meta=0.4, knee=-8, ankle=8, foot="pillar", toes=3),
          front=dict(scale=1.25, thick=1.7, thigh=1.08, shin=1.0, meta=0.42, knee=5, ankle=-5, foot="pillar",
                     toes=3)),
    ],
    features=[
        C(club_tail, size=1.15, role="gd", knob_role="bd", handle=False),
        C(horns, where="skull", length=0.6, base=0.2, segs=1, up=-5, out=60, curve=0, role="gdd", tip_role="bd"),
        C(horns, where="cheek", length=0.35, base=0.15, segs=1, up=-35, out=70, curve=0, role="gdd", tip_role="bd"),
    ],
    extras=[fortress, neck_spikes, neck_folds,
            leg_shape(hind=dict(thighU=(0.6, 0.85, 1.25), thighD=(0.72, 0.9, 1.0), foot=1.5),
                      front=dict(thighU=(0.62, 0.86, 1.2), thighD=(0.74, 0.9, 1.0), foot=1.5))],
)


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


RECIPE["extras"].append(autolod)


def build():
    return assemble(RECIPE)
