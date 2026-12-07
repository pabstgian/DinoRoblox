"""Ankylotops – Ankylosaurus + Triceratops: Panzer-Rammbock.

Konzept: flacher, breiter Panzer-Tank, der Kopf hängt tief vor der Brust. Der Nackenschild steht fast senkrecht
als breite Schildwand vor dem Körper, die beiden Stirnhörner und das Nasenhorn ragen waagrecht nach vorne wie
Lanzen.
Eltern-Merkmale:
  Ankylosaurus – Osteoderm-Panzer mit Kegelknubbeln und Seitenstacheln, sehr breiter flacher Rumpf, Keulenschwanz,
                 Hufe an kurzen Stummelbeinen.
  Triceratops  – Papageienschnabel-Kopf, zwei lange Stirnhörner + Nasenhorn, Nackenschild mit Randzacken.
Hybrid-Eigenheit: Rammbock-Kopf: Schild als Frontwand, Hörner als Lanzen nach vorne, dazu ein Bugkeil aus
Panzerplatten auf der Schnauze (höchste Verteidigung = Stärke).
Bauplan Armored."""
from lib import *
from lib.core import mmul, mvec

PAL = palette(
    (0.36, 0.40, 0.42),          # g  Stahlgrau
    light=(0.56, 0.60, 0.60),
    dark=(0.80, 0.60, 0.24),     # gd Messing: Platten, Schild
    darker=(0.20, 0.18, 0.17),   # gdd dunkle Platten, Hornbasis
    belly=(0.84, 0.80, 0.70),
    belly_dark=(0.62, 0.56, 0.46),
    mouth=(0.78, 0.38, 0.42),
    eye=(0.95, 0.30, 0.12),
)


def osteoderm(d, n=6, size=0.6, rows=(0.0, 0.28), spike_len=0.85, plate_h=0.14):
    """Ankylosaurus-Panzer: Platten (Mittelreihe + Seitenreihe) mit Kegeln, lange Seitenstacheln."""
    for i in range(n):
        u = 0.1 + 0.85 * i / (n - 1)
        q = along(d, ("body", "tail"), u)
        sz = size * (0.55 + 0.45 * min(1.0, q["w"] / 1.1))
        j = q["joint"]
        rr = pitch(q["a"])
        for ri, f in enumerate(rows):
            for sd, s in ((("", 0),) if f == 0 else SIDES):
                pos = vadd(q["pos"], R(q["a"], (0, s * f * q["w"], q["h"] / 2 + plate_h / 2 - 0.01)))
                rr2 = mmul(rr, roll(-s * 18 * ri))
                d.add(f"osd{i}{ri}{sd}", "box", (sz * 1.1, sz * (1.0 if ri == 0 else 0.75), plate_h), pos, rr2,
                      "gd" if (i + ri) % 2 == 0 else "gdd", j)
                kh = sz * (0.8 if ri == 0 else 0.5)
                d.add(f"osk{i}{ri}{sd}", "pyramid", (sz * 0.55, sz * 0.5, kh),
                      vadd(pos, mvec(rr2, (0, 0, plate_h / 2 + kh / 2 - 0.01))), rr2, "bd", j,
                      LOD_CORE if ri == 0 else LOD_DETAIL)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.2)))
            d.spike(f"osp{i}{sd}", sz * 0.55, spike_len * (0.7 + 0.3 * min(1.0, q["w"])), pos,
                    R(q["a"], (-0.35, s * 1.0, 0.1)), "bd", j)


def ram_prow(d):
    """Bugkeil: Panzerplatten auf Schnauze und Stirn, nach vorne gekippt (Rammbock)."""
    hk = d.head
    hk.box("prow0", (0.7, 0.62, 0.12), (1.25, 0, 0.68), "gdd")
    hk.box("prow1", (0.5, 0.5, 0.1), (0.7, 0, 0.9), "gd", stretch=False)
    hk.pyramid("prowk0", (0.22, 0.22, 0.2), (1.3, 0, 0.82), "bd")
    for sd, s in SIDES:
        hk.box(f"prowside{sd}", (0.9, 0.06, 0.3), (1.0, s * 0.4, 0.4), "gd")


RECIPE = dict(
    id="Ankylotops",
    plan="Armored",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.9, body_len=3.1, neck_len=0.5, hip_x=-1.3,
                        back_z=1.45, body_rise=-0.15, body_curve=1.0, body_arch=0.22, body_w=2.35, body_h=1.15,
                        tail_base=0.8, tail_end=0.26, tail_lift=-0.1, tail_bend=1.0, neck_angle=-30, neck_w=1.0,
                        neck_end=0.95),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85, stripes_on=("tail",), scales_on=(),
        top_stripe=False, muscles_on=("body",),
    ),
    head=C(ceratopsian_head, scale=1.05, width=1.15, tilt=-4, jaw_open=8, cheek_horns=True),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.66, thick=1.45, shin=0.8, meta=0.55, knee=-25, ankle=30, foot="hoof", toes=3),
          front=dict(scale=0.6, thick=1.4, shin=0.85, meta=0.5, knee=22, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(club_tail, size=0.82, role="gd", knob_role="bd"),
        # Hörner als waagrechte Lanzen
        C(horns, where="brow", length=1.75, base=0.18, segs=3, up=4, out=7, curve=1, role="b", tip_role="w"),
        C(horns, where="nose", length=0.85, base=0.17, segs=2, up=8, out=0, curve=0, role="b", tip_role="w"),
        # Schildwand fast senkrecht
        C(frill, width=3.1, height=2.4, tilt=78, curve=-15, rows=4, rim=11, rim_len=0.24, thickness=0.3,
          role="gd", inner_role="g", rim_role="gdd", spot_role="gdd"),
    ],
    extras=[osteoderm, ram_prow],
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
