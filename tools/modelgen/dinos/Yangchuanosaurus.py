"""Yangchuanosaurus – chinesischer "Tiger" der Jurazeit: goldgelb mit schwarzen Querstreifen. Bauplan Raptor.
Form-Merkmale gegenueber den Verwandten:
- extrem langer, schwerer, fast waagrechter Schwanz (knapp die halbe Koerperlaenge, dickster Schwanzansatz der Gruppe)
- geschlossener Haut-Hoecker (Buckel) ueber Nacken und Schultern statt einzelner Stacheln (Giga/Cerato: Stachelreihe)
- hoher, kastiger Kopf mit aufrechtem Nasenhorn-Knubbel und hoeckeriger Kammleiste ueber die ganze Schnauze,
  stumpfe Brauen ohne Hoerner (Allosaurus: grosse Augenhoerner)
- kurzer dicker Nacken, tief gehaltener Kopf, kraeftige kurze Arme mit 3 Krallen, dicke Oberschenkel."""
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
    """Hoeckerige Kammleiste ueber die Schnauze (Grat + Knubbelreihe) + aufrechtes Nasenhorn."""
    hk = d.head
    hk.box("nridge", (1.25, 0.18, 0.12), (1.15, 0, 0.49), "gd")
    for k, x in enumerate((0.72, 0.98, 1.24, 1.5)):
        hk.pyramid(f"nknob{k}", (0.15, 0.13, 0.16 + 0.04 * (k % 2)), (x, 0, 0.62), "gdd")
    hk.box("nboss", (0.24, 0.26, 0.16), (1.74, 0, 0.5), "gd")
    hk.pyramid("nhorn", (0.2, 0.18, 0.34), (1.76, 0, 0.74), "gdd")
    hk.pyramid("nhornt", (0.1, 0.1, 0.12), (1.77, 0, 0.94), "w", lod=LOD_DETAIL)


def tiger_bands(d):
    """Breite schwarze Querbaender ueber Rumpf und Schwanz (Tiger-Muster als aufgesetzte Bloecke)."""
    for k, (kind, u) in enumerate((("body", 0.2), ("body", 0.5), ("tail", 0.9), ("tail", 0.74), ("tail", 0.56),
                                   ("tail", 0.38))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"band{k}", (0.14, q["w"] + 0.04, q["h"] * 0.42), (0, 0, q["h"] * 0.32), "gd", q["joint"], frame=fr)


def hump_knobs(d):
    """Raue Knubbel oben auf dem Schulterbuckel."""
    for k, u in enumerate((0.62, 0.74, 0.86)):
        q = along(d, ("body", "neck"), u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + 0.7 - 0.2 * abs(k - 1))))
        d.add(f"hknob{k}", "pyramid", (0.16, 0.14, 0.16), top, pitch(q["a"]), "gdd", q["joint"], lod=LOD_DETAIL)


RECIPE = dict(
    id="Yangchuanosaurus", plan="Raptor",
    # Grösse: 1.15 = grösser als der Rex-Massstab (schwerer Jaeger). Nur hier ändern.
    base_scale=1.15,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=5.6, body_len=2.2, neck_len=0.62, hip_x=-0.95,
                        back_z=2.05, body_rise=0.05, body_curve=1.2, body_w=1.16, body_h=1.22, tail_base=0.98,
                        tail_end=0.2, tail_lift=-0.15, tail_bend=0.8, tail_flat=1.3, neck_angle=14, neck_w=0.9,
                        neck_end=0.8),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="box", scales_on=(),
    ),
    head=C(theropod_head, scale=0.95, snout=0.95, height=1.2, width=0.98, jaw_open=20, tilt=-10, brow_horns=False,
           bumps=0, tooth_len=1.15, nose_ridge=False),
    limbs=[
        C(arms, style="short", length=1.05, thick=1.45, claws=3, claw_len=1.3),
        C(biped_legs, stride=(22, -14), scale=0.98, thick=1.2, meta=1.0, foot="claw", toes=3, dew=True),
    ],
    features=[
        # geschlossener Haut-Buckel ueber Nacken und Schultern
        C(sail, kinds=("body", "neck"), u_from=0.44, u_to=1.0, height=0.78, n=5, profile="hump", thickness=0.22,
          role="gd", role2="g", spine_role="gdd", edge_role="gdd", stripes=True),
    ],
    extras=[nasal_ridge, tiger_bands, hump_knobs],
)


def build():
    return assemble(RECIPE)
