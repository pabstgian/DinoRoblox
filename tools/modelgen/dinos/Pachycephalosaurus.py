"""Pachycephalosaurus – Dickkopf-Zweibeiner mit hoher, runder heller Knochenkuppel, Knochenschelf mit kurzen
Stacheln hinten, Knubbeln am Kuppelrand, auf der Schnauze und an den Wangen. Plan Ornithopod."""
from lib import *

PAL = palette(
    (0.60, 0.44, 0.34),
    light=(0.93, 0.84, 0.66),
    dark=(0.40, 0.26, 0.20),
    darker=(0.24, 0.15, 0.12),
    belly=(0.96, 0.89, 0.74),
    mouth=(0.82, 0.40, 0.42),
    eye=(0.90, 0.30, 0.15),
)


def dome_detail(d):
    """Schönere Kuppel: Zwischenschichten runden die Stufen ab, dunkler Kranz am Fuss, Knochenschelf hinten mit kurzen
    Stacheln, Knubbel am Kuppelrand, Knubbelreihen auf der Schnauze und an den Wangen (eigene Form, kurz und
    stumpf – nicht die langen Stygimoloch-Hörner)."""
    hk = d.head
    sc = hk.scale
    j = hk.joint
    # Rundung zwischen den Stufen der Kuppel (dome=1.5)
    hk.box("domefill0", (0.84, 0.74, 0.18), (0.3, 0, 0.86), "gl", stretch=False)
    hk.box("domefill1", (0.6, 0.54, 0.12), (0.3, 0, 1.05), "gl", stretch=False)
    hk.box("domecap", (0.3, 0.28, 0.06), (0.3, 0, 1.2), "gl", stretch=False)
    # dunkler Kranz am Kuppelfuss, damit sich die Kuppel vom Schädel abhebt
    hk.box("domering", (0.96, 0.84, 0.06), (0.3, 0, 0.52), "gd", stretch=False)
    # Knochenschelf hinten mit kurzen Stacheln (nach hinten-oben/aussen)
    hk.box("shelf", (0.24, 0.92, 0.16), (-0.2, 0, 0.6), "gd", stretch=False)
    for k, y in enumerate((-0.4, -0.2, 0.0, 0.2, 0.4)):
        d.spike(f"shspk{k}", 0.09 * sc, (0.26 - 0.06 * abs(y)) * sc, hk.p((-0.3, y, 0.66), stretch=False),
                hk.dir((-0.8, y * 1.2, 0.45)), "gdd", j)
    # Knubbel am Seitenrand der Kuppel (nach aussen)
    for sd, s in SIDES:
        for k, x in enumerate((0.05, 0.3, 0.55)):
            d.spike(f"rimk{sd}{k}", 0.09 * sc, 0.12 * sc, hk.p((x, s * 0.45, 0.66), stretch=False),
                    hk.dir((0, s, 0.35)), "gdd", j)
        # Wangenknubbel
        for k, (x, z) in enumerate(((0.05, 0.02), (0.25, -0.04))):
            d.spike(f"chk{sd}{k}", 0.08 * sc, 0.12 * sc, hk.p((x, s * 0.38, z), stretch=False),
                    hk.dir((-0.2, s, -0.4)), "gdd", j, lod=LOD_DETAIL)
    # Knubbelreihen auf der Schnauze + Nasenknubbel
    for k, x in enumerate((0.82, 1.0, 1.15)):
        for sd, s in SIDES:
            d.spike(f"snk{sd}{k}", 0.07 * sc, 0.1 * sc, hk.p((x, s * 0.12, 0.36)), hk.dir((0.2, s * 0.4, 1)), "gd",
                    j, lod=LOD_DETAIL if k == 1 else LOD_CORE)
    d.spike("nosek", 0.08 * sc, 0.13 * sc, hk.p((1.25, 0, 0.3)), hk.dir((0.6, 0, 1)), "gdd", j)


RECIPE = dict(
    id="Pachycephalosaurus", plan="Ornithopod",
    base_scale=1.0,              # Grösse: nur hier ändern (1.0 = Rex-Normgrösse)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.1, body_len=1.9, neck_len=0.8, hip_x=-0.6,
                        back_z=2.25, body_rise=0.3, body_curve=1.2, body_w=1.15, body_h=1.15, tail_base=0.7,
                        tail_end=0.12, tail_lift=0.15, tail_bend=0.7, neck_angle=50, neck_bend=-25, neck_w=0.58,
                        neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.3, shoulder_u=0.9,
    ),
    head=C(dome_head, scale=0.95, dome=1.5, spikes=False, tilt=-14, dome_role="gl", knob_role="gdd"),
    limbs=[
        C(arms, style="long", length=0.75, thick=0.85, claws=3, upper_a=-60, lower_a=-20),
        C(biped_legs, stride=(18, -12), scale=0.9, thick=1.0, foot="claw", toes=3, claws=True, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.2, role="gd", seed=4),
    ],
    extras=[dome_detail],
)


def build():
    return assemble(RECIPE)
