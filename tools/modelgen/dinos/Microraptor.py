"""Microraptor – kleiner Gleiter mit vier Flügeln (Arme UND Beine tragen lange Schwungfedern), schillernd
blauschwarzes Gefieder, Zahnschnauze, langer Schwanz mit zwei Schmuckfedern. Bauplan Avian."""
import math
from lib import *

PAL = palette(
    (0.13, 0.19, 0.30),            # g  Blauschwarz
    light=(0.20, 0.55, 0.62),      # gl türkis Glanz
    dark=(0.27, 0.18, 0.44),       # gd violetter Schimmer
    darker=(0.05, 0.07, 0.13),     # gdd Federspitzen
    belly=(0.60, 0.64, 0.70),
    belly_dark=(0.40, 0.44, 0.52),
    mouth=(0.88, 0.40, 0.45),
    eye=(0.98, 0.45, 0.12),
)


def leg_wings(d):
    """Zweites Flügelpaar: Federreihen an Oberschenkel und Unterschenkel, flach nach hinten-aussen gespreizt."""
    n = 6
    for sd, s in SIDES:
        H, K, A = d.anchors[f"hip_{sd}"], d.anchors[f"knee_{sd}"], d.anchors[f"ankle_{sd}"]
        for i in range(n):
            t = i / (n - 1)
            p = vlerp(H, A, t) if t > 0.5 else vlerp(H, K, t * 2)
            if t > 0.5:
                p = vlerp(K, A, (t - 0.5) * 2)
            j = f"LegUpper{sd}" if t <= 0.5 else f"LegLower{sd}"
            L = 1.15 - 0.45 * abs(t - 0.35)
            base = vadd(p, (0.0, s * 0.12, 0.0))
            ang = 18 + 22 * t
            end = vadd(base, (-L * math.cos(math.radians(ang)) , s * L * math.sin(math.radians(ang)) + s * 0.25, -0.02 * i))
            d.beam(f"lw{sd}{i}", base, end, 0.24, 0.035, "gl" if i % 2 == 0 else "gd", j)
            tip = vadd(end, (-0.1, s * 0.03, 0.0))
            d.beam(f"lwt{sd}{i}", end, tip, 0.24, 0.04, "gdd", j, lod=LOD_DETAIL)
        d.box(f"lwb{sd}", (0.34, 0.5, 0.04), vadd(vlerp(H, K, 0.5), (-0.24, s * 0.3, 0.04)), "g", f"LegUpper{sd}")


def tail_streamers(d):
    """Zwei lange Schmuckfedern an der Schwanzspitze (Rautenfächer) + Federsaum."""
    q = along(d, "tail", 0.0)
    j = d.spine.last_tail_joint
    tip = d.anchors["tail_tip"]
    for sd, s in SIDES:
        end = vadd(tip, R(q["a"], (-1.15, s * 0.22, 0.0)))
        d.beam(f"streamer{sd}", tip, end, 0.2, 0.035, "gd", j)
        d.beam(f"streamerb{sd}", vadd(tip, R(q["a"], (-0.5, s * 0.06, 0.0))), vadd(end, R(q["a"], (0.15, s * 0.0, 0.0))),
               0.1, 0.04, "gl", j, lod=LOD_DETAIL)
        d.add(f"streamerp{sd}", "pyramid", (0.2, 0.04, 0.3), vadd(end, R(q["a"], (-0.14, s * 0.02, 0.0))),
              rot(pitch(q["a"]), rot_to_dir((-1, 0, 0))), "gdd", j)


RECIPE = dict(
    id="Microraptor", plan="Avian", base_scale=0.7,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=2, tail_len=3.2, body_len=1.2, neck_len=0.75, hip_x=-0.5,
                        back_z=1.75, body_rise=0.12, body_curve=1.0, body_w=0.62, body_h=0.62, tail_base=0.3,
                        tail_end=0.07, tail_lift=0.1, tail_bend=1.0, neck_angle=55, neck_bend=-40, neck_w=0.34,
                        neck_end=0.3),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.75, scale_shape="pyramid",
        stripes_on=("body",), scales_on=(),
    ),
    head=C(theropod_head, scale=0.46, snout=1.25, height=0.85, width=0.9, tilt=-6, jaw_open=12, brow_horns=False,
           bumps=0, tooth_len=0.7),
    limbs=[
        C(wings, style="feather", span=2.0, chord=1.1, sweep=8, dihedral=26, wrist=0.38, claws=3, bone=0.09,
          feather_count=6,
          roles=dict(bone="g", feather="gl", feather2="gd", tip="gdd", covert="g", nail="w")),
        C(biped_legs, stride=(12, -6), scale=0.58, thick=0.65, meta=1.1, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.2, width=0.1, sides=False, top=True),
        C(feather_crest, n=3, length=0.4, width=0.09, role="gl", role2="gd"),
        C(feathers, region="body", u_from=0.1, u_to=0.9, n=2, length=0.3, width=0.12, spread=60, lift=-10, role="gd",
          role2="gl"),
    ],
    extras=[leg_wings, tail_streamers],
)


def build():
    return assemble(RECIPE)
