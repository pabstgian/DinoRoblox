"""Pachyrex = Pachycephalosaurus + Tyrannosaurus rex. Bauplan BigTheropod.

Konzept: gedrungener Ramm-Zweibeiner, kurz und hoch, mit Schulterbuckel und Stummelschwanz; der Kopf ist
gesenkt wie ein Rammbock: Dickschädel-Kuppel direkt auf dem Rex-Kiefer.
Eltern-Merkmale:
- Pachycephalosaurus: hohe, runde, helle Knochenkuppel in Stufen, Knubbelkranz und Stachel-Schelf hinten,
  Flecken.
- Rex: tyrant_skull-Kiefer mit Bananenzähnen, Winzig-Ärmchen, dicke Säulenbeine, Fassbauch.
Hybrid-Eigenheit: Kurz-Rumpf mit Stummelschwanz und Schulterbuckel, gesenkter Ramm-Kopf (Kuppel zeigt nach vorn).
Stärke "Kopfstoss plus Biss": Kuppel vorn + offener Rex-Kiefer.
Palette: Schokobraun mit knochenheller Kuppel und orangen Querbändern.
"""
from lib import *
from hybrids._p1_tools import diet

PAL = palette(
    (0.48, 0.32, 0.24),            # g  Schokobraun
    light=(0.96, 0.88, 0.68),      # gl Kuppel (Knochen)
    dark=(0.88, 0.42, 0.14),       # gd Querbänder orange
    darker=(0.20, 0.11, 0.08),
    belly=(0.94, 0.86, 0.70),
    mouth=(0.84, 0.36, 0.42),
    eye=(0.95, 0.30, 0.12),
)


def dome(d):
    """Dickschädel-Kuppel auf dem Rex-Schädel: 3 Stufen + Kappe, Fusskranz, Knubbel, Stachel-Schelf hinten."""
    hk = d.head
    sc = hk.scale
    j = hk.joint
    hk.box("dome0", (1.26, 1.12, 0.34), (0.32, 0, 1.0), "gl", stretch=False)
    hk.box("dome1", (1.02, 0.92, 0.28), (0.32, 0, 1.3), "gl", stretch=False)
    hk.box("dome2", (0.7, 0.64, 0.2), (0.32, 0, 1.53), "gl", stretch=False)
    hk.box("domecap", (0.38, 0.34, 0.08), (0.32, 0, 1.66), "gl", stretch=False)
    hk.box("domering", (1.32, 1.16, 0.06), (0.32, 0, 0.86), "gdd", stretch=False)
    for sd, s in SIDES:
        for k, x in enumerate((-0.08, 0.32, 0.72)):
            d.spike(f"rimk{sd}{k}", 0.11 * sc, 0.16 * sc, hk.p((x, s * 0.58, 0.97), stretch=False),
                    hk.dir((0, s, 0.3)), "gdd", j)
    for k, y in enumerate((-0.36, -0.12, 0.12, 0.36)):
        d.spike(f"shspk{k}", 0.11 * sc, (0.3 - 0.08 * abs(y)) * sc, hk.p((-0.25, y, 0.92), stretch=False),
                hk.dir((-0.85, y * 1.1, 0.35)), "gdd", j)
    for k, x in enumerate((1.05, 1.3)):
        d.spike(f"snk{k}", 0.08 * sc, 0.12 * sc, hk.p((x, 0, 0.62)), hk.dir((0.3, 0, 1)), "gdd", j)


RECIPE = dict(
    id="Pachyrex",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=1, tail_len=1.8, body_len=2.0, neck_len=0.45, hip_x=-0.55,
                        back_z=2.1, body_rise=0.05, body_curve=1.0, body_arch=0.2, body_w=1.6, body_h=1.65,
                        tail_base=0.9, tail_end=0.28, tail_lift=0.15, tail_bend=1.0, neck_angle=-5, neck_w=1.1,
                        neck_end=1.0),
        tail_joints=2, hip_u=0.25, shoulder_u=0.8, profile=("round", "hump"), belly_drop=0.3, hump_at="shoulder",
        hump_h=0.3, hump_len=0.45, scales_on=(),
    ),
    head=C(tyrant_skull, scale=0.92, snout=0.85, height=1.05, tilt=-24, jaw_open=18),
    limbs=[
        C(arms, style="short", claws=2, thick=1.2, length=0.9),
        C(biped_legs, style="pillar", stride=(20, -14), foot="claw", toes=3, dew=True, scale=1.0, thick=1.15),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.24, role="gdd", seed=4, lod=LOD_CORE),
    ],
    extras=[dome, diet(246)],
)


def build():
    return assemble(RECIPE)
