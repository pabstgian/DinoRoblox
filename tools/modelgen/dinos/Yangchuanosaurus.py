"""Yangchuanosaurus – chinesischer "Tiger" der Jurazeit: goldgelb mit schwarzen Querstreifen, schwer und muskuloes,
geduckte waagrechte Haltung mit tief gehaltenem Kopf, auffallend langer und dicker Schwanz (laengster der Gruppe),
hoher Kopf mit hoeckeriger Nasenleiste und Nasenknubbel, stumpfe Brauenhoecker, kurzer dicker Nacken mit Buckel-
reihe ueber den Schultern, kraeftige Oberschenkel. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.90, 0.64, 0.16),
    light=(1.0, 0.82, 0.38),
    dark=(0.14, 0.11, 0.09),          # gd: schwarze Tigerstreifen
    darker=(0.08, 0.06, 0.05),
    belly=(0.98, 0.93, 0.78),
    mouth=(0.84, 0.36, 0.38),
    eye=(0.45, 0.85, 0.30),
)


def nasal_ridge(d):
    """Hoeckerige Nasenleiste (Reihe rauer Knubbel auf einem Grat) + Knubbel auf der Nasenspitze."""
    hk = d.head
    hk.box("nridge", (1.1, 0.16, 0.08), (1.25, 0, 0.47), "gd")
    for k, x in enumerate((0.9, 1.12, 1.34, 1.56)):
        hk.pyramid(f"nknob{k}", (0.13, 0.13, 0.14 + 0.03 * (k % 2)), (x, 0, 0.57), "gdd")
    hk.box("nboss", (0.2, 0.22, 0.14), (1.78, 0, 0.47), "gd")
    hk.pyramid("nbosst", (0.16, 0.16, 0.16), (1.78, 0, 0.62), "gdd")


def tiger_bands(d):
    """Breite schwarze Querbaender ueber Rumpf und Schwanzansatz (Tiger-Muster als aufgesetzte Bloecke)."""
    for k, (kind, u) in enumerate((("body", 0.2), ("body", 0.55), ("tail", 0.9), ("tail", 0.72), ("tail", 0.52))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"band{k}", (0.14, q["w"] + 0.04, q["h"] * 0.42), (0, 0, q["h"] * 0.32), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Yangchuanosaurus", plan="Raptor",
    # Grösse: 1.15 = grösser als der Rex-Massstab (schwerer Jaeger). Nur hier ändern.
    base_scale=1.15,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=5.0, body_len=2.2, neck_len=0.72, hip_x=-0.95,
                        back_z=2.12, body_rise=0.1, body_curve=1.2, body_w=1.12, body_h=1.2, tail_base=0.86,
                        tail_end=0.15, tail_lift=-0.05, tail_bend=1.0, tail_flat=1.2, neck_angle=22, neck_w=0.86,
                        neck_end=0.74),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="box", scales_on=(),
    ),
    head=C(theropod_head, scale=0.95, snout=1.0, height=1.15, width=0.95, jaw_open=20, tilt=-8, brow_horns=True,
           bumps=0, tooth_len=1.15, nose_ridge=False),
    limbs=[
        C(arms, style="short", length=0.9, thick=1.0, claws=3, claw_len=1.2),
        C(biped_legs, stride=(22, -14), scale=1.0, thick=1.15, meta=1.05, foot="claw", toes=3, dew=True),
    ],
    features=[
        # Buckelreihe ueber Nacken und Schultern (nur vorne!)
        C(back_plates, n=6, kinds=("body", "neck"), u_from=0.5, u_to=0.98, height=0.62, alternate=False,
          shape="spike", role="gd", tip_role="gdd", peak=0.45, min_h=0.55),
        C(horns, where="brow", length=0.3, base=0.2, segs=1, up=50, out=30, curve=0, role="gd", tip_role="gdd"),
    ],
    extras=[nasal_ridge, tiger_bands],
)


def build():
    return assemble(RECIPE)
