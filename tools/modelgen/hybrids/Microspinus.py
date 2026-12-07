"""Microspinus = Microraptor + Spinosaurus (Stärke: fliegender Spino). Bauplan Avian.

Konzept: Eisvogel-Stosstaucher. Ein Vierflügel-Gleiter stürzt schräg nach unten auf einen Fisch: Körper mit der
Schnauze voran nach vorne-unten geneigt, Arm- und Beinflügel nach hinten gezogen, die lange Spino-Schnauze
zeigt wie ein Speer ins Wasser.
- Microraptor: vier Flügel (Schwungfedern an Armen UND Beinen), zwei lange Schmuckfedern am Schwanzende,
  schillerndes Blau-Türkis.
- Spinosaurus: spino_skull mit langer Röhrenschnauze, Rosette und Stirnkamm, Rückensegel (arc) mit Dornen,
  Flossensaum auf dem Schwanz, riesige gebogene Daumenkralle (hier am Flügelbug).
- Hybrid-Eigenheit: Sturzflug-Haltung (ganzer Körper ~20° nach vorne-unten) und der Fischhaken-Daumen am
  Federflügel.
Palette: Eisvogel – Kobaltblau mit Türkis, orangem Bauch und orangem Segel.
"""
import math

from lib import *

PAL = palette(
    (0.10, 0.36, 0.66),            # g  Kobalt-Eisvogelblau
    light=(0.30, 0.80, 0.84),      # gl Türkis: Federn, Muskelflächen
    dark=(0.96, 0.50, 0.14),       # gd Orange: Segel, Federbinden, Streifen
    darker=(0.04, 0.09, 0.22),     # gdd Marine: Federspitzen, Segeldornen
    belly=(0.98, 0.74, 0.44),      # b  oranger Bauch
    belly_dark=(0.80, 0.52, 0.28),
    mouth=(0.84, 0.36, 0.42),
    eye=(0.98, 0.96, 0.60),
)


def leg_wings(d):
    """Zweites Flügelpaar (Microraptor): Federreihen an Ober- und Unterschenkel, flach nach hinten-aussen."""
    n = 4
    for sd, s in SIDES:
        H, K, A = d.anchors[f"hip_{sd}"], d.anchors[f"knee_{sd}"], d.anchors[f"ankle_{sd}"]
        for i in range(n):
            t = i / (n - 1)
            p = vlerp(H, K, t * 2) if t <= 0.5 else vlerp(K, A, (t - 0.5) * 2)
            j = f"LegUpper{sd}" if t <= 0.5 else f"LegLower{sd}"
            L = 1.25 - 0.4 * abs(t - 0.35)
            base = vadd(p, (0.0, s * 0.1, 0.0))
            ang = 52 + 18 * t
            end = vadd(base, (-L * math.cos(math.radians(ang)), s * (L * math.sin(math.radians(ang)) + 0.25), 0.12))
            d.beam(f"lw{sd}{i}", base, end, 0.3, 0.035, "gl" if i % 2 == 0 else "g", j)
            if i % 2 == 0:
                d.beam(f"lwt{sd}{i}", end, vadd(end, (-0.12, s * 0.06, 0.0)), 0.3, 0.04, "gdd", j, lod=LOD_DETAIL)


def tail_streamers(d):
    """Zwei lange Schmuckfedern an der Schwanzspitze mit Rautenenden (Microraptor)."""
    q = along(d, "tail", 0.0)
    j = d.spine.last_tail_joint
    tip = d.anchors["tail_tip"]
    for sd, s in SIDES:
        end = vadd(tip, R(q["a"], (-1.2, s * 0.26, 0.0)))
        d.beam(f"streamer{sd}", tip, end, 0.18, 0.035, "gd", j)
        d.add(f"streamerp{sd}", "pyramid", (0.24, 0.04, 0.34), vadd(end, R(q["a"], (-0.16, s * 0.02, 0.0))),
              rot(pitch(q["a"]), rot_to_dir((-1, 0, 0))), "gdd", j)


def fish_hooks(d):
    """Spino-Daumenkralle am Flügelbug: grosser gebogener Haken nach vorne-unten (Hybrid-Eigenheit)."""
    for sd, s in SIDES:
        W = d.anchors[f"wrist_{sd}"]
        curved_horn(d, f"hook{sd}", vadd(W, (0.04, 0, -0.02)), (0.9, s * 0.15, -0.4), 0.5, 0.09, segs=2, curve=-40,
                    bend_axis=(0, s, 0), role="w", tip_role="w", j=f"WingTip{sd}", taper=0.55, collar=False)


RECIPE = dict(
    id="Microspinus", plan="Avian", base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=1, tail_len=2.9, body_len=1.4, neck_len=0.5, hip_x=-0.5,
                        back_z=2.2, body_rise=-0.5, body_curve=1.0, body_w=0.66, body_h=0.66, tail_base=0.34,
                        tail_end=0.12, tail_lift=1.0, tail_bend=1.0, tail_flat=1.3, neck_angle=-28, neck_w=0.42,
                        neck_end=0.36),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.8, stripes_on=("tail",), scales_on=(),
        roles=dict(top="gl"),
    ),
    head=C(spino_skull, scale=0.62, snout=1.05, tilt=-26, jaw_open=18, crest=True),
    limbs=[
        C(wings, style="feather", span=2.3, chord=1.05, sweep=8, dihedral=12, wrist=0.4, claws=2, bone=0.1,
          feather_count=6, roles=dict(bone="g", feather="gl", feather2="g", tip="gdd", covert="gd", nail="w")),
        C(biped_legs, style="stubby", stride=(-82, -70), scale=0.6, thick=0.75, knee=-10, ankle=40, foot="claw",
          toes=3, dew=False),
    ],
    features=[
        C(sail, kinds=("body", "tail"), u_from=0.55, u_to=1.0, height=1.25, n=5, profile="arc", role="gd",
          role2="gd", spine_role="gdd", edge_role="gdd"),
        C(sail, kinds=("tail",), u_from=0.1, u_to=0.6, height=0.34, n=2, profile="fin", role="gd", role2="gd",
          spine_role="gdd", edge_role="gdd", stripes=False),
        C(feather_crest, n=3, length=0.4, width=0.09, lift=30, role="gl", role2="gd"),
    ],
    extras=[leg_wings, tail_streamers, fish_hooks],
)


def build():
    return assemble(RECIPE)
