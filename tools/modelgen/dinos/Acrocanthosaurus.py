"""Acrocanthosaurus – "Hochstachel-Echse": KEIN Segel, sondern ein niedriger, dicker, gerundeter Muskelkamm
vom Nacken über Rücken und Hüfte bis zur Schwanzmitte (am höchsten über der Hüfte). Allosaurier-Kopf (keine
Krokodilschnauze): mittellang, hoch, mit doppelter rauer Tränenbein-Leiste und kleinen Brauenhöckern;
kräftige 3-Finger-Arme, schlankere Beine. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.78, 0.36, 0.22),            # g  Ziegelrot
    light=(0.92, 0.55, 0.36),
    dark=(0.50, 0.19, 0.13),
    darker=(0.23, 0.09, 0.07),
    belly=(0.96, 0.86, 0.66),
    mouth=(0.80, 0.34, 0.38),
    eye=(0.98, 0.82, 0.12),
)

# Muskelkamm: (Abschnitt, u, Höhe) von der Schwanzmitte bis zum Nacken
RIDGE = (("tail", 0.45, 0.14), ("tail", 0.62, 0.26), ("tail", 0.78, 0.38), ("tail", 0.93, 0.5), ("body", 0.12, 0.58),
         ("body", 0.35, 0.62), ("body", 0.58, 0.58), ("body", 0.8, 0.5), ("neck", 0.1, 0.38), ("neck", 0.45, 0.26),
         ("neck", 0.8, 0.14))


def muscle_ridge(d):
    """Niedriger dicker Kamm: je Stelle ein breiter Kern (gd), eine sehr dunkle Deckleiste (gdd), helle
    Muskelflanke (gl)."""
    for i, (kind, u, h) in enumerate(RIDGE):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        w = max(0.16, q["w"] * 0.34)
        L = 0.52 if kind != "neck" else 0.4
        z0 = q["h"] / 2 - 0.06
        d.box(f"ridge{i}", (L, w, h + 0.06), (0, 0, z0 + (h + 0.06) / 2), "gd", q["joint"], frame=fr)
        d.box(f"ridgetop{i}", (L * 0.96, w * 0.8, 0.08), (0, 0, z0 + h + 0.06), "gdd", q["joint"], frame=fr)
        if i % 2 == 0 and h > 0.25:
            for side, s in SIDES:
                d.box(f"ridgefl{i}{side}", (L * 0.7, 0.03, h * 0.5), (0, s * (w / 2 + 0.01), z0 + h * 0.5), "gl",
                      q["joint"], frame=fr, lod=LOD_DETAIL)


def allo_skull(d):
    """Allosaurier-Kopf: doppelte raue Tränenbein-/Nasenleiste, kleine runde Brauenhöcker, Kinnfalte."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"lacr{side}", (0.95, 0.09, 0.1), (1.15, 0.2 * s, 0.5), "gdd")
        for k in range(3):
            hk.box(f"lacrb{side}{k}", (0.12, 0.1, 0.07 + 0.02 * (k == 0)), (0.85 + 0.3 * k, 0.2 * s, 0.57), "gd",
                   lod=LOD_DETAIL, uniform=True)
        hk.box(f"bboss{side}", (0.24, 0.16, 0.14), (0.66, 0.31 * s, 0.76), "gdd", stretch=False)


RECIPE = dict(
    id="Acrocanthosaurus",
    plan="BigTheropod",
    base_scale=1.05,           # Grösse: nur hier ändern
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.2, body_len=2.35, neck_len=0.95, hip_x=-1.05,
                        back_z=2.1, body_rise=0.3, body_w=1.1, body_h=1.2, tail_base=0.78, tail_end=0.14,
                        tail_lift=0.4, neck_angle=52, neck_bend=-26, neck_w=0.82, neck_end=0.68),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85, scales_on=(),
    ),
    head=C(theropod_head, scale=1.0, snout=1.18, width=0.76, height=0.92, jaw_open=18, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=0.85, thick=1.05, claws=3, claw_len=1.3, upper_a=-60, lower_a=30, hand_a=-40),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=0.9, scale=1.04, spread=0.5),
    ],
    features=[],
    extras=[muscle_ridge, allo_skull],
)


def build():
    return assemble(RECIPE)
