"""Carnotaurus – "Fleischfressender Stier": kurzer, hoher Stierschaedel mit zwei dicken, kurzen Stierhoernern ueber
den Augen (seitlich-aufwaerts gebogen), winzige Stummelarme, dicker kurzer Hals, Reihen von Hoeckerschuppen an den
Flanken, lange schlanke Laeuferbeine. Karminrot mit dunklen Streifen. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.70, 0.20, 0.18),
    light=(0.90, 0.40, 0.32),
    dark=(0.36, 0.08, 0.10),
    darker=(0.16, 0.05, 0.06),
    belly=(0.96, 0.84, 0.66),
    mouth=(0.86, 0.40, 0.42),
    eye=(1.0, 0.82, 0.12),
)


def bull_horns(d):
    """Dicke, kurze Stierhoerner: breiter Knochensockel ueber dem Auge, 2 kraeftige verjuengte Segmente nach aussen,
    Spitze biegt nach oben (wie bei einem Stier)."""
    hk = d.head
    sc = hk.scale
    for side, s in SIDES:
        hk.box(f"hbase{side}", (0.42, 0.3, 0.22), (0.5, 0.36 * s, 0.7), "gd", stretch=False)
        start = hk.p((0.5, 0.42 * s, 0.76), stretch=False)
        dirv = hk.dir((0.15, s * 0.95, 0.2))
        curved_horn(d, f"bull{side}", start, dirv, 0.76 * sc, 0.3 * sc, segs=2, curve=28,
                    role="b", tip_role="w",
                    collar_role="gdd", j=hk.joint, taper=0.6)


def flank_knobs(d):
    """Carnotaurus-typische Hoeckerschuppen: Reihe kegelfoermiger Knubbel an jeder Flanke + am Hals."""
    for k, u in enumerate((0.12, 0.38, 0.64, 0.88)):
        q = along(d, "body", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.pyramid(f"knob{side}{k}", (0.22, 0.22, 0.18), (0, s * (q["w"] / 2 + 0.06), q["h"] * 0.28), "gdd",
                      q["joint"], rot=roll(-90 * s), frame=fr)
    for k, u in enumerate((0.75, 0.92)):
        q = along(d, "tail", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.pyramid(f"tknob{side}{k}", (0.12, 0.12, 0.11), (0, s * (q["w"] / 2 + 0.04), q["h"] * 0.25), "gdd",
                      q["joint"], rot=roll(-90 * s), frame=fr)


RECIPE = dict(
    id="Carnotaurus", plan="Raptor",
    # Grösse: 1.1 = etwas grösser als der Rex-Massstab. Nur hier ändern.
    base_scale=1.1,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.6, body_len=2.1, neck_len=0.62, hip_x=-0.9,
                        back_z=2.2, body_rise=0.3, body_curve=1.5, body_w=1.0, body_h=1.12, tail_base=0.7,
                        tail_end=0.12, tail_lift=0.3, tail_bend=1.1, neck_angle=36, neck_bend=-4, neck_w=0.86,
                        neck_end=0.78),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="box",
    ),
    head=C(theropod_head, scale=0.88, snout=0.55, height=1.38, width=1.0, jaw_open=18, tilt=4, brow_horns=False,
           bumps=0, tooth_len=1.05),
    limbs=[
        C(arms, style="short", length=0.3, thick=0.75, claws=2, claw_len=0.7),
        C(biped_legs, stride=(24, -14), scale=1.02, thick=0.86, thigh=1.05, shin=1.15, meta=1.25, foot="claw",
          toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=6, size=0.17, role="gd", seed=21, lod=LOD_DETAIL),
    ],
    extras=[bull_horns, flank_knobs],
)


def build():
    return assemble(RECIPE)
