"""Pachytops – Pachycephalosaurus + Triceratops: Rammbock-Vierbeiner wie ein angreifender Bison.

Konzept: hoher Schulterbuckel auf langen Vorderbeinen, Rücken fällt zur niedrigen Hüfte ab, kurzer Stummelschwanz.
Der Kopf hängt tief vor der Brust, die riesige Knochenkuppel zeigt nach vorne wie ein Rammbock und ist von einem
Hörnerkranz umgeben.
Eltern-Merkmale:
  Pachycephalosaurus – dicke helle Knochenkuppel aus Schichten, Knubbel am Kuppelrand und auf der Schnauze.
  Triceratops        – zwei lange, nach vorne gebogene Stirnhörner, kurzer Nackenschild mit Randzacken,
                       massiger Vierbeiner-Rumpf mit Hufen, Hornschnabel.
Hybrid-Eigenheit: Bison-Haltung mit Schulterbuckel und gesenktem Kopf, Hörnerkranz rund um die Kuppel,
Hautbart unter dem Hals (betäubt oft = Stärke: Kuppel-Rammstoss).
Bauplan Ceratopsian."""
import math
from lib import *

PAL = palette(
    (0.40, 0.26, 0.20),          # g  Schokobraun
    light=(0.95, 0.88, 0.70),    # gl Kuppel (Knochencreme)
    dark=(0.24, 0.15, 0.12),     # gd dunkler Buckel, Bart, Streifen
    darker=(0.12, 0.08, 0.07),
    belly=(0.78, 0.62, 0.46),
    belly_dark=(0.62, 0.48, 0.34),
    mouth=(0.80, 0.40, 0.40),
    eye=(0.95, 0.85, 0.30),
)


def horn_crown(d, n=7):
    """Kranz aus kurzen Hörnern rund um den Kuppelfuss (nach aussen) + Knubbel auf der Schnauze."""
    hk = d.head
    sc = hk.scale
    for k in range(n):
        phi = math.radians(-150 + 300 * k / (n - 1))       # 0 = vorne
        x = 0.3 + 0.5 * math.cos(phi)
        y = 0.48 * math.sin(phi)
        if abs(y) < 0.05:
            continue
        start = hk.p((x, y, 0.62), stretch=False)
        dirv = hk.dir((math.cos(phi) * 0.8, math.sin(phi), 0.35))
        curved_horn(d, f"crown{k}", start, dirv, 0.42 * sc, 0.09 * sc, 1, 0, None, "b", "w", "gdd", hk.joint,
                    collar=False)
    for k, x in enumerate((0.85, 1.05)):
        d.spike(f"snk{k}", 0.08 * sc, 0.12 * sc, hk.p((x, 0, 0.36)), hk.dir((0.3, 0, 1)), "gdd", hk.joint)
    hk.box("domering", (0.98, 0.86, 0.06), (0.3, 0, 0.52), "gd", stretch=False)


def beard(d):
    """Hautbart unter Hals und Brust (Bison)."""
    for i, u in enumerate((0.25, 0.75)):
        q = along(d, ("neck",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"beard{i}", (0.42, q["w"] * 0.5, 0.42 - 0.1 * i), (0, 0, -q["h"] / 2 - 0.16), "gd", q["joint"],
              frame=fr)
    q = along(d, ("body",), 0.92)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("beard2", (0.5, q["w"] * 0.5, 0.36), (0, 0, -q["h"] / 2 - 0.12), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Pachytops",
    plan="Ceratopsian",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=2, tail_len=1.4, body_len=2.8, neck_len=1.0, hip_x=-1.2,
                        back_z=2.2, body_rise=0.95, body_curve=1.0, body_arch=0.15, body_w=1.55, body_h=1.6,
                        tail_base=0.75, tail_end=0.22, tail_lift=-0.6, tail_bend=1.0, neck_angle=-38, neck_bend=-8,
                        neck_w=1.15, neck_end=0.95),
        tail_joints=2, belly_from=2, hip_u=0.18, shoulder_u=0.84, stripes_on=("body",), scales_on=(), muscles_on=(),
        profile="hump", hump_at="shoulder", hump_h=0.55, hump_len=0.55,
    ),
    head=C(dome_head, scale=1.4, dome=1.7, spikes=False, tilt=-48, jaw_open=8, dome_role="gl", knob_role="gdd"),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=0.92, thick=1.15, thigh=0.95, shin=0.85, meta=0.6, knee=-30, ankle=38, foot="hoof", toes=3),
          front=dict(scale=1.1, thick=1.2, thigh=1.05, shin=0.95, meta=0.55, knee=22, ankle=-18, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(horns, where="brow", length=1.05, base=0.14, segs=3, up=38, out=62, curve=-14, role="b", tip_role="w"),
        C(frill, width=1.65, height=0.8, tilt=42, curve=8, rows=3, rim=7, rim_len=0.14, role="bd", inner_role="b",
          rim_role="gdd", spot_role="gd", spots=True),
    ],
    extras=[horn_crown, beard],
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
