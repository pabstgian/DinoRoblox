"""Herrerasaurus – kraeftiger Urjaeger in Schleich-Pose: grosser, langer, niedriger Kopf mit Knochenleisten und
fauchendem Maul, dicker Hals tief nach vorne, Greifarme mit grossen Hakenklauen, Schwanz hoch erhoben. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.64, 0.27, 0.20),
    light=(0.80, 0.45, 0.32),
    dark=(0.38, 0.14, 0.12),
    darker=(0.22, 0.08, 0.08),
    belly=(0.95, 0.85, 0.68),
    mouth=(0.85, 0.36, 0.40),
    eye=(0.98, 0.70, 0.12),
)

def hand_hooks(d):
    """Grosse gebogene Greifklauen (3 je Hand) – Herrerasaurus packte Beute mit den Händen."""
    d.remove(lambda p: p.name[:4] in ("finL", "finR"))
    for sd, s in SIDES:
        W = d.anchors[f"hand_{sd}"]
        for k in range(3):
            fan = k - 1
            start = vadd(W, (0.08, s * 0.06 * fan, -0.02))
            curved_horn(d, f"hook{sd}{k}", start, (1.0, s * 0.15 * fan, -0.35), 0.42 - 0.06 * abs(fan), 0.07, 2,
                        -30, None, "w", "w", "gdd", f"ArmLower{sd}", taper=0.6, collar=False)


def brow_ridges(d):
    """Raue dunkle Knochenleisten über den Augen und entlang der langen Schnauze."""
    hk = d.head
    for sd, s in SIDES:
        hk.box(f"ridge{sd}", (0.9, 0.08, 0.08), (1.15, 0.26 * s, 0.47), "gdd", lod=LOD_DETAIL)
        hk.box(f"browk{sd}", (0.36, 0.14, 0.1), (0.6, 0.34 * s, 0.78), "gdd", stretch=False)


RECIPE = dict(
    id="Herrerasaurus", plan="Raptor",
    base_scale=1.05,                # Grösse: hier zentral ändern (eine Zahl)
    palette=PAL,
    # Schleich-Pose: Rumpf nach vorne geneigt, Kopf tief und weit vorne, Schwanz hoch erhoben
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.6, body_len=2.0, neck_len=0.85, hip_x=-0.7,
                        back_z=2.2, body_rise=-0.32, body_curve=1.0, body_w=0.92, body_h=1.02, tail_base=0.62,
                        tail_end=0.1, tail_lift=0.95, tail_bend=1.4, neck_angle=14, neck_bend=-12, neck_w=0.66,
                        neck_end=0.56),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_size=0.85,
    ),
    # grosser, langer, niedriger und schmaler Schädel mit vielen Hakenzähnen, Maul fauchend offen
    head=C(theropod_head, scale=0.8, snout=1.38, height=0.86, width=0.8, tilt=-4, jaw_open=24,
           brow_horns=None, bumps=0, tooth_len=1.15, nose_ridge=False),
    limbs=[
        # Greifarme nach vorne gestreckt
        C(arms, style="long", length=0.95, thick=0.95, claws=3, claw_len=1.0, upper_a=-30, lower_a=-10,
          hand_a=-25),
        # kräftige Oberschenkel, eher kurze Mittelfüsse (kein Sprinter)
        C(biped_legs, stride=(24, -16), scale=0.95, thick=1.0, thigh=1.05, shin=1.0, meta=0.9, foot="claw",
          toes=3, dew=True),
    ],
    features=[],
    extras=[hand_hooks, brow_ridges],
)


def build():
    return assemble(RECIPE)
