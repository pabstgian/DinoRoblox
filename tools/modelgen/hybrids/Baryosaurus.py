"""Baryosaurus – Hybrid aus Baryonyx und Mosasaurus (Stärke: Spezial trifft doppelt). Bauplan BigTheropod.

Konzept: halb im Wasser lebender Ufer-Jäger: tief geduckter Baryonyx-Zweibeiner mit kurzen Paddelfüssen,
dessen langer, hoher Ruderschwanz in einer riesigen senkrechten Mosasaurus-Haischwanzflosse endet. Die Arme sind
Paddel-Flossen, aus denen die riesige Baryonyx-Daumenkralle wie ein Enterhaken ragt (zwei Waffen: Kralle +
Biss = "trifft doppelt").

Eltern-Merkmale:
- Baryonyx: Krokodilschnauze mit kleiner Rosette und dreieckigem Nasenkamm, riesige gebogene Daumenkralle,
  tief geduckte waagrechte Haltung mit S-Hals, glatter Rücken ohne Segel.
- Mosasaurus: grosse Haischwanz-Flosse (unterer Lappen grösser), Zackenkamm aus Rückenstacheln, helles
  Flankenband, Brauenwulst und Kehlsack, Paddelflossen.
Hybrid-Eigenheit: Paddel-Arme mit Daumen-Enterhaken (Flosse + Kralle in einem) und ein Zweibeiner mit
Fischschwanz.
Eigene Palette: Schlamm-Ocker mit Petrol (Flosse, Stacheln, Streifen), cremegelber Bauch, Bernstein-Auge.
"""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes (Mosasaurus)."""
    for kind in ("body",):
        for sg in d.spine.of(kind):
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.32), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.24),
                      "b", sg.joint, frame=sg.frame)


def head_extras(d):
    """Baryonyx-Nasenkamm (dreieckig, mitten auf der Schnauze) + Mosasaurus-Brauenwulst und Kehlsack."""
    hk = d.head
    for k, h in enumerate((0.1, 0.2, 0.3, 0.16)):
        hk.box(f"ncrest{k}", (0.15, 0.07, h), (0.9 + 0.15 * k, 0, 0.26 + h / 2), "gd", stretch=False)
    hk.box("gular", (1.0, 0.3, 0.14), (0.7, 0, -0.22), "b", jaw=True, stretch=False)
    for side, s in SIDES:
        hk.box(f"brridge{side}", (0.5, 0.1, 0.1), (0.32, s * 0.27, 0.52), "gdd", stretch=False)


def paddle_arms(d):
    """Hybrid: Unterarm + Hand werden zur Paddelflosse (breite flache Platten, Petrol-Kante); die Daumenkralle
    (thumbclaw) ragt vorne heraus."""
    for side, s in SIDES:
        E, W = d.anchors[f"elbow_{side}"], d.anchors[f"hand_{side}"]
        j = f"ArmLower{side}"
        mid = vlerp(E, W, 0.55)
        dirv = vsub(W, E)
        d.beam(f"pad{side}0", vlerp(E, W, 0.1), vadd(W, vmul(dirv, 0.35)), 0.06, 0.5, "gd", j)
        d.beam(f"pad{side}1", vadd(mid, (-0.05, 0, -0.22)), vadd(W, vadd(vmul(dirv, 0.2), (-0.08, 0, -0.3))),
               0.05, 0.34, "gl", j)
        d.beam(f"padedge{side}", vlerp(E, W, 0.2), vadd(W, vmul(dirv, 0.3)), 0.08, 0.08, "gdd", j,
               up=(0, 0, 1))


def spike_collars_low(d):
    """Sockel der Rückenstacheln nur bei detail=full."""
    for p in d.parts:
        if p.name.startswith("plate") and p.name.endswith("c"):
            p.lod = LOD_DETAIL


PAL = palette(
    (0.58, 0.52, 0.28),            # g  Schlamm-Ocker
    light=(0.74, 0.70, 0.44),
    dark=(0.08, 0.40, 0.42),       # gd Petrol: Flosse, Stacheln, Streifen
    darker=(0.05, 0.16, 0.17),
    belly=(0.95, 0.91, 0.66),      # b  Cremegelb
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.62, 0.08),
)

RECIPE = dict(
    id="Baryosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.6, body_len=2.1, neck_len=1.25, hip_x=-0.95,
                        back_z=2.05, body_rise=0.05, body_curve=1.5, body_w=1.1, body_h=1.12, tail_base=0.8,
                        tail_end=0.3, tail_lift=0.05, tail_bend=1.0, tail_flat=1.55, neck_angle=55,
                        neck_bend=-40, neck_w=0.62, neck_end=0.5),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86, scales_on=(), stripes_on=("body",),
    ),
    head=C(spino_skull, scale=0.9, snout=1.1, tilt=-12, jaw_open=18, rosette=0.6, crest=False, tooth_len=1.1),
    limbs=[
        C(arms, style="thumbclaw", length=1.6, thick=1.35, claw_len=1.7, upper_a=-62, lower_a=-28),
        C(biped_legs, stride=(22, -14), foot="webbed", toes=4, claws=True, dew=False, thick=1.1, scale=1.12,
          thigh=1.0, shin=1.05, meta=0.85, foot_len=1.5, toe_spread=1.5),
    ],
    features=[
        C(tail_fin, style="shark", height=2.2, length=1.7, thickness=0.12, role="gd", edge_role="gdd"),
        C(back_plates, n=6, kinds=("tail", "body"), u_from=0.2, u_to=0.93, height=0.55, alternate=False,
          shape="spike", peak=0.6, min_h=0.45, role="gd", tip_role="gdd"),
    ],
    extras=[flank_band, head_extras, paddle_arms, spike_collars_low],
)


def build():
    return assemble(RECIPE)
