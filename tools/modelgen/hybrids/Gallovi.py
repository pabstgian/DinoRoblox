"""Gallovi = Gallimimus + Oviraptor (Stärke: sehr schnell, stiehlt Spezial-Energie). Bauplan Raptor.

Konzept: Periskop-Strauss. Ein kleiner, runder Federball-Rumpf sitzt hoch oben auf extrem langen Sprintbeinen;
der Hals steht fast senkrecht wie ein Periskop, oben ein kleiner Kopf mit hohem Kasuar-Helm und Hakenschnabel.
Das Modell ist höher als lang.
- Gallimimus: extrem lange Laufbeine in weiter Sprint-Pose (ein Bein greift vor, eins stösst ab), sehr langer
  dünner Hals, kleiner zahnloser Kopf, angelegte schmale Arme.
- Oviraptor: hoher Helmkamm, kurzer Papageien-Hakenschnabel ohne Zähne, Federfächer am kurzen Schwanz,
  Federarme.
- Hybrid-Eigenheit: senkrechter Periskop-Hals und Strauss-Federball (hängende weisse Schmuckfedern rund um den
  kleinen Rumpf).
Palette: Strauss-Schwarz mit weissen Federspitzen, lachsrosa Hals und Beine, kobaltblauer Helm, gelber Schnabel.
"""
from lib import *

PAL = palette(
    (0.15, 0.14, 0.17),            # g  Federschwarz: Rumpf, Schwanz
    light=(0.96, 0.95, 0.91),      # gl Weiss: Schmuckfedern, Federspitzen
    dark=(0.90, 0.56, 0.52),       # gd Lachsrosa: Hals, Beine, Streifen
    darker=(0.52, 0.26, 0.28),     # gdd Rosenbraun: Schuppen, Gelenke, Helmkante
    belly=(0.93, 0.86, 0.80),
    belly_dark=(0.98, 0.74, 0.18), # bd Schnabel: Gelb
    mouth=(0.86, 0.42, 0.46),
    eye=(0.18, 0.42, 0.96),        # am Kobaltblau (auch Helm)
)


def sprint_legs(d, **kw):
    """Sprint-Pose (nach Gallimimus): linkes Bein greift weit vor, rechtes stösst hinten ab."""
    from lib.limbs import _default_hip
    hip = _default_hip(d)
    poses = {"L": dict(hip_a=34, knee=-50, ankle=64), "R": dict(hip_a=-12, knee=-58, ankle=92)}
    out = {}
    for side, s in SIDES:
        out[side] = leg(d, side, s, (hip[0], s * abs(hip[1]), hip[2]), **poses[side], **kw)
    d.anchors["foot_L"], d.anchors["foot_R"] = out["L"]["foot"], out["R"]["foot"]
    return out


def pink_neck(d):
    """Nackter lachsrosa Hals (wie beim Strauss): Kernteile der Halssegmente bekommen die Rolle gd."""
    for p in d.parts:
        if p.joint.startswith("Neck") and p.role == "g":
            p.role = "gd"


def plume_ball(d):
    """Strauss-Federball: hängende Schmuckfedern rund um den kleinen Rumpf (weiss mit schwarzen Basen)."""
    for i, u in enumerate((0.15, 0.5, 0.85)):
        q = along(d, "body", u)
        for k, ang in enumerate((35, 80, 120)):
            for sd, s in SIDES:
                base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.45, q["h"] * 0.25 - 0.12 * k)))
                dv = R(q["a"], (-0.75, s * 0.55, -0.35 - 0.25 * k))
                end = vadd(base, vmul(dv, 0.62 - 0.06 * k))
                lod = LOD_DETAIL if (i == 1 and k == 1) else LOD_CORE
                d.beam(f"plume{sd}{i}{k}", base, end, 0.22, 0.04, "gl" if (i + k) % 2 == 0 else "g", q["joint"],
                       lod=lod)


RECIPE = dict(
    id="Gallovi", plan="Raptor", base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=2, n_neck=4, tail_len=1.5, body_len=1.05, neck_len=2.55, hip_x=-0.4,
                        back_z=4.2, body_rise=0.32, body_curve=1.0, body_w=1.0, body_h=1.0, tail_base=0.42,
                        tail_end=0.16, tail_lift=0.55, tail_bend=1.0, neck_angle=84, neck_bend=-6, neck_w=0.3,
                        neck_end=0.22),
        tail_joints=2, belly_from=4, hip_u=0.3, shoulder_u=0.85, stripes_on=(), scales_on=(),
        muscles_on=("body",), roles=dict(top="g"),
    ),
    head=C(beak_head, scale=0.6, snout=0.75, width=0.95, height=1.05, tilt=-12, jaw_open=10, teeth=False,
           hook=True, beak_role="bd"),
    limbs=[
        C(arms, style="long", length=0.8, thick=0.65, claws=3, claw_len=0.9, upper_a=-20, lower_a=-80, hand_a=-15,
          feathers=3, roles=dict(feather="gl", feather2="g")),
        C(sprint_legs, scale=1.2, thick=0.62, thigh=1.0, shin=1.4, meta=2.05, foot="claw", toes=3, dew=False,
          claws=True, roles=dict(main="gd", dark="gdd")),
    ],
    features=[
        C(head_crest, style="helmet", size=1.9, role="am", edge_role="gdd", light_role="gl"),
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=3, length=0.85, width=0.22, spread=34, lift=30,
          role="gl", role2="g"),
        C(feathers, region="neck", u_from=0.0, u_to=0.25, n=2, length=0.4, width=0.14, sides=True, top=False,
          spread=70, lift=-30, role="g", role2="gl"),
    ],
    extras=[pink_neck, plume_ball],
)


def build():
    return assemble(RECIPE)
