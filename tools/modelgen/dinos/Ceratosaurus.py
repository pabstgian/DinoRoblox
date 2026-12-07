"""Ceratosaurus – "Horn-Echse", der furchteinfloessende Jaeger: grosser, tiefer Kopf mit hoher Nasenhorn-Klinge,
zwei spitzen Brauenhoeckern ueber den Augen, riesigen Saebelzaehnen im weit offenen Maul, durchgehende Reihe
spitzer Knochenschuppen von Nacken bis Schwanz, hoher Krokodil-Ruderschwanz, kurze Arme, geduckte Angriffshaltung.
Dunkles Oliv-Schiefer mit blutroten Streifen. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.30, 0.33, 0.24),
    light=(0.46, 0.50, 0.36),
    dark=(0.80, 0.16, 0.12),          # gd: rote Streifen, Hornspitzen der Rueckenreihe
    darker=(0.11, 0.12, 0.09),
    belly=(0.86, 0.82, 0.66),
    mouth=(0.78, 0.26, 0.30),
    eye=(1.0, 0.32, 0.08),            # glutrotes Auge
    teeth=(1.0, 0.98, 0.9),
)


def nose_blade(d):
    """Hohe, seitlich flache Nasenhorn-Klinge (wie ein Messer auf der Schnauze) mit dunklem Sockel."""
    hk = d.head
    x0 = 1.42
    hk.box("nhbase", (0.56, 0.22, 0.1), (x0, 0, 0.47), "gdd", stretch=False)
    for k, (L, h) in enumerate(((0.52, 0.18), (0.4, 0.18), (0.28, 0.16))):
        z = 0.52 + sum((0.18, 0.18, 0.16)[:k]) + h / 2
        hk.box(f"nblade{k}", (L, 0.12, h), (x0 - 0.07 * k, 0, z), "b", stretch=False)
    hk.pyramid("nbladet", (0.22, 0.1, 0.3), (x0 - 0.22, 0, 1.15), "w", stretch=False, rot_=pitch(-22))
    hk.box("nbladeln", (0.06, 0.13, 0.4), (x0 + 0.1, 0, 0.72), "gd", stretch=False, lod=LOD_DETAIL)


def brow_spikes(d):
    """Spitze, dreieckige Brauenhoecker ueber den Augen (dunkle Basis, rote Spitze)."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bboss{side}", (0.36, 0.2, 0.14), (0.58, 0.3 * s, 0.74), "gdd", stretch=False)
        hk.pyramid(f"bspike{side}", (0.3, 0.2, 0.42), (0.6, 0.3 * s, 0.99), "gd", stretch=False,
                   rot_=rot(pitch(-14), roll(-12 * s)))


RECIPE = dict(
    id="Ceratosaurus", plan="Raptor",
    # Grösse: 1.05 = etwa Rex-Massstab. Nur hier ändern.
    base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.6, body_len=2.0, neck_len=0.8, hip_x=-0.9,
                        back_z=1.95, body_rise=0.15, body_curve=1.5, body_w=0.95, body_h=1.05, tail_base=0.68,
                        tail_end=0.14, tail_lift=0.35, tail_bend=1.2, tail_flat=1.55, neck_angle=30, neck_bend=-12,
                        neck_w=0.7, neck_end=0.62),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid", scales_on=(),
    ),
    head=C(theropod_head, scale=0.92, snout=1.0, height=1.2, width=0.88, jaw_open=27, tilt=-6, brow_horns=False,
           bumps=0, tooth_len=1.65, nose_ridge=False),
    limbs=[
        C(arms, style="short", length=0.7, thick=0.95, claws=3, claw_len=1.1),
        C(biped_legs, stride=(26, -16), scale=0.9, thick=0.95, meta=1.05, foot="claw", toes=3, dew=True),
    ],
    features=[
        # durchgehende Reihe spitzer Knochenschuppen (Osteoderme) von Nacken bis Schwanz
        C(back_plates, n=15, kinds=("tail", "body", "neck"), u_from=0.1, u_to=0.97, height=0.5, alternate=False,
          shape="spike", role="gdd", tip_role="gd", peak=0.62, min_h=0.45),
    ],
    extras=[nose_blade, brow_spikes],
)


def build():
    return assemble(RECIPE)
