"""Cryolophosaurus – Jaeger der Antarktis ("Elvisaurus"): tiefblauer Koerper, hellblaue Bauchseite und ein breiter,
quer stehender, gewellter Faecherkamm ueber den Augen (leuchtend orange mit eisweissen Zacken, leicht nach vorne
gewoelbt, gefurchte Vorderseite, Hoernchen an beiden Enden). Schlanke Beine, kraeftiger Hals. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.22, 0.34, 0.58),
    light=(0.40, 0.56, 0.80),
    dark=(0.98, 0.52, 0.12),          # gd: Faecherkamm + Streifen orange
    darker=(0.09, 0.14, 0.28),
    belly=(0.88, 0.94, 0.98),
    mouth=(0.86, 0.42, 0.48),
    eye=(0.60, 0.92, 1.0),
)

# Faecherkamm: 9 Saeulen quer ueber den Kopf. (y, Hoehe, x-Versatz) – gewellte Oberkante (abwechselnd hoch/tiefer),
# Mitte am hoechsten, Enden nach hinten gebogen (Faecher von oben gesehen leicht gewoelbt).
FAN = ((-0.6, 0.46, -0.12), (-0.45, 0.72, -0.06), (-0.3, 0.62, -0.02), (-0.15, 0.98, 0.0), (0.0, 0.86, 0.01),
       (0.15, 0.98, 0.0), (0.3, 0.62, -0.02), (0.45, 0.72, -0.06), (0.6, 0.46, -0.12))


def fan_crest(d):
    hk = d.head
    xc, z0 = 0.6, 0.64
    hk.box("fanbase", (0.34, 1.38, 0.12), (xc - 0.03, 0, z0 + 0.02), "gdd", stretch=False)
    lean = pitch(-10)                       # Oberkante leicht nach vorne
    for k, (y, h, dx) in enumerate(FAN):
        x = xc + dx
        hk.box(f"fan{k}", (0.26, 0.15, h), (x, y, z0 + h / 2), "gd", stretch=False, rot_=lean)
        # eisweisse Zacke auf jeder Saeule -> gezackter, gewellter Rand
        hk.pyramid(f"fant{k}", (0.22, 0.14, 0.18 + 0.1 * (h > 0.8)), (x + 0.06 + h * 0.08, y, z0 + h + 0.07), "b",
                   stretch=False, rot_=lean)
    # Furchen auf der Vorderseite (dunkle senkrechte Rillen)
    for k in (1, 3, 5, 7):
        y, h, dx = FAN[k]
        hk.box(f"fanf{k}", (0.03, 0.06, h * 0.7), (xc + dx + 0.13 + h * 0.03, y, z0 + h * 0.45), "gdd",
               stretch=False, rot_=lean, lod=LOD_DETAIL)
    # kleine Hoernchen an beiden Enden des Kamms
    for side, s in SIDES:
        start = hk.p((xc - 0.08, s * 0.7, z0 + 0.04), stretch=False)
        d.spike(f"fanhorn{side}", 0.11 * hk.scale, 0.3 * hk.scale, start, hk.dir((0.1, s * 0.6, 0.8)), "gl",
                hk.joint)


RECIPE = dict(
    id="Cryolophosaurus", plan="Raptor",
    # Grösse: 1.0 = Rex-Massstab. Nur hier ändern.
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.7, body_len=2.0, neck_len=0.95, hip_x=-0.9,
                        back_z=1.9, body_rise=0.3, body_curve=1.5, body_w=0.9, body_h=0.95, tail_base=0.6,
                        tail_end=0.11, tail_lift=0.3, tail_bend=1.1, neck_angle=50, neck_bend=-14, neck_w=0.58,
                        neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.8, snout=1.1, height=0.95, width=0.9, jaw_open=18, tilt=4, brow_horns=False,
           bumps=0),
    limbs=[
        C(arms, style="short", length=0.85, thick=0.9, claws=3, claw_len=1.0),
        C(biped_legs, stride=(20, -12), scale=0.9, thick=0.85, meta=1.2, foot="claw", toes=3, dew=False),
    ],
    features=[],
    extras=[fan_crest],
)


def build():
    return assemble(RECIPE)
