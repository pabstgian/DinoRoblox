"""Plateobrachio – Plateosaurus + Brachiosaurus: zweibeinige Giraffe.

Konzept: läuft auf zwei langen, vogelartig geknickten Beinen wie ein Plateosaurus, der Rumpf ist kurz und
waagrecht, der lange Schwanz als Gegengewicht leicht erhoben. Aus der Brust steigt ein fast senkrechter
Giraffenhals mit Nackenkamm auf, oben sitzt der kleine Kopf mit hohem Nasenbogen-Helm.
Eltern-Merkmale:
  Plateosaurus  – Zweibeiner mit langen Hinterbeinen, langen Armen und riesigen Daumenkrallen, langer gerader
                  Schwanz.
  Brachiosaurus – fast senkrechter Hals, Nasenbogen-Helm, Kamm aus Hautplatten auf dem Nacken, Flecken.
Hybrid-Eigenheit: senkrechter Riesenhals auf einem Zweibeiner (Giraffen-Silhouette auf zwei Beinen),
Netz-Fleckenmuster wie eine Giraffe, kurze Knochenzapfen auf dem Helm.
Stärke "Bonus mit Trias-Dinos": der Trias-Körper (Plateosaurus) trägt das Tier.
Bauplan Ornithopod (zweibeinig, Arme statt Vorderbeine)."""
from lib import *


def thumb_claws(d):
    """Grosse Daumenkralle an jeder Hand (Plateosaurus), zeigt nach vorne-unten."""
    for side, s in SIDES:
        H = d.anchors[f"hand_{side}"]
        base = vadd(H, (0.02, -s * 0.07, 0.04))
        d.box(f"thumbb{side}", (0.16, 0.12, 0.14), base, "gdd", f"ArmLower{side}")
        d.spike(f"thumb{side}", 0.12, 0.6, vadd(base, (0.05, 0, 0.0)), (1.0, -s * 0.3, -0.25), "w", f"ArmLower{side}")


def nasal_helmet(d):
    """Brachiosaurus-Nasenbogen-Helm + zwei Knochenzapfen."""
    hk = d.head
    hk.box("helm", (0.44, 0.36, 0.3), (0.52, 0, 0.9), "g", stretch=False)
    hk.box("helmtop", (0.34, 0.28, 0.16), (0.5, 0, 1.1), "gd", stretch=False)
    hk.box("helmfront", (0.12, 0.3, 0.32), (0.76, 0, 0.78), "gd", stretch=False)
    for side, s in SIDES:
        hk.box(f"helmside{side}", (0.3, 0.03, 0.18), (0.52, 0.185 * s, 0.92), "gl", stretch=False)
        hk.box(f"ossi{side}", (0.08, 0.08, 0.3), (0.2, 0.16 * s, 1.05), "gd", stretch=False)
        hk.box(f"ossit{side}", (0.12, 0.12, 0.1), (0.2, 0.16 * s, 1.22), "gdd", stretch=False)


def neck_crest(d, n=8):
    """Kamm aus Hautplatten hinten am senkrechten Hals (Brachiosaurus), zum Kopf hin kleiner."""
    for i in range(n):
        u = 0.04 + 0.9 * i / (n - 1)
        q = along(d, ("neck",), u)
        k = 1.0 - 0.45 * i / (n - 1)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"ncrest{i}", (0.3 * k, 0.12 * k, 0.24 * k), (0, 0, q["h"] / 2 + 0.1 * k), "gdd", q["joint"],
              frame=fr)


def giraffe_net(d):
    """Netzmuster: helle Fugen zwischen den dunklen Flecken am Hals (vorne) und an der Brust."""
    for s in d.spine.of("neck"):
        d.box(f"nfront{s.k}", (s.L * 0.8, s.w * 0.55, 0.04), (0, 0, -s.h / 2 - 0.02), "gl", s.joint, frame=s.frame)


PAL = palette(
    (0.88, 0.70, 0.36),          # g  Giraffen-Ocker
    light=(0.98, 0.92, 0.70),    # gl Creme (Fugen)
    dark=(0.55, 0.30, 0.14),     # gd Kastanie: Flecken, Helm
    darker=(0.25, 0.15, 0.09),
    belly=(0.97, 0.92, 0.78),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.30, 0.55, 0.85),
)

RECIPE = dict(
    id="Plateobrachio",
    plan="Ornithopod",
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.0, body_len=2.0, neck_len=3.25, hip_x=-0.8,
                        back_z=2.6, body_rise=0.35, body_curve=1.2, body_arch=0.06, body_w=1.15, body_h=1.25,
                        tail_base=0.75, tail_end=0.1, tail_lift=0.55, tail_bend=1.0, neck_angle=86, neck_bend=-4,
                        neck_w=0.7, neck_end=0.36),
        tail_joints=3, neck_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.88,
        stripes_on=("tail",), scales_on=(), muscles_on=("body",),
    ),
    head=C(sauropod_head, scale=0.75, arch=1.0, tilt=-28, jaw_open=8),
    limbs=[
        C(arms, style="long", length=1.25, thick=1.1, claws=3, claw_len=1.1, upper_a=-70, lower_a=-30, hand_a=-20),
        C(biped_legs, stride=(18, -10), scale=1.1, thick=1.05, thigh=1.05, shin=1.25, meta=1.15, knee=-48,
          ankle=58, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "neck", "tail"), n=26, size=0.36, role="gd", seed=5, top=True, u_from=0.1,
          u_to=0.98, lod=LOD_CORE),
    ],
    extras=[thumb_claws, nasal_helmet, neck_crest, giraffe_net],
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
