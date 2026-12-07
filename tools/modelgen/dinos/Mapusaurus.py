"""Mapusaurus – Rudeljaeger Suedamerikas: lachsrosa-terrakotta mit dunklen Ruecken-Sattelflecken. Bauplan BigTheropod.
Form-Merkmale gegenueber den Verwandten:
- lang und flach: waagrechte Haltung, fast gerade Rueckenlinie, langer flacher Hals, Kopf in Rueckenhoehe nach
  vorne gestreckt, langer gerader Schwanz (Giganotosaurus: Kopf hoeher, Stachelreihe; Carcharodontosaurus: Riesenkopf)
- niedriger, flacher, langer Kopf mit glatter Oberseite, nur kleine Brauenwuelste und eine Reihe Wangenhoecker
- kleiner dreieckiger Haut-Kamm nur ueber der Huefte (sonst glatter Ruecken)
- schlank, lange Beine, kleine Arme."""
from lib import *

PAL = palette(
    (0.84, 0.54, 0.44),            # g  Lachsrosa-Terrakotta
    light=(0.95, 0.72, 0.60),
    dark=(0.45, 0.24, 0.20),
    darker=(0.26, 0.13, 0.12),
    belly=(0.98, 0.91, 0.78),
    mouth=(0.78, 0.34, 0.40),
    eye=(0.55, 0.85, 0.30),
)


def flat_skull(d):
    """Flache Schaedelplatte, niedrige Brauenwuelste, Hoeckerreihe unter dem Auge (Wange)."""
    hk = d.head
    hk.box("fplate", (1.6, 0.5, 0.05), (1.0, 0, 0.48), "gd")
    for side, s in SIDES:
        hk.box(f"fbrow{side}", (0.5, 0.18, 0.1), (0.62, 0.31 * s, 0.67), "gdd", stretch=False)
        for k, x in enumerate((0.75, 1.0, 1.25)):
            hk.pyramid(f"fcheek{side}{k}", (0.08, 0.06, 0.08), (x, 0.375 * s, 0.12), "gdd", lod=LOD_DETAIL,
                       rot_=roll(-90 * s))


def saddle_spots(d):
    """Dunkle Sattelflecken quer ueber den Ruecken (Rudel-Muster)."""
    for k, (kind, u) in enumerate((("body", 0.75), ("body", 0.4), ("tail", 0.85), ("tail", 0.6), ("tail", 0.35))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"saddle{k}", (0.32, q["w"] + 0.03, q["h"] * 0.3), (0, 0, q["h"] * 0.38), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Mapusaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=5.0, body_len=2.55, neck_len=1.2, hip_x=-1.05,
                        back_z=2.25, body_rise=0.02, body_curve=1.0, body_w=0.9, body_h=0.92, tail_base=0.66,
                        tail_end=0.12, tail_lift=0.05, tail_bend=0.8, neck_angle=16, neck_bend=-4, neck_w=0.62,
                        neck_end=0.54),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86, scales_on=(),
    ),
    head=C(theropod_head, scale=1.0, snout=1.42, width=0.72, height=0.72, tilt=-2, jaw_open=16, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="short", length=0.7, thick=0.8, claws=3),
        C(biped_legs, stride=(24, -14), foot="claw", toes=3, dew=True, thick=0.85, scale=1.08, shin=1.1),
    ],
    features=[
        # kleiner Haut-Kamm nur ueber der Huefte
        C(sail, kinds=("tail", "body"), u_from=0.68, u_to=0.86, height=0.55, n=4, profile="peak", thickness=0.1,
          role="gd", role2="gl", spine_role="gdd", edge_role="gdd"),
    ],
    extras=[flat_skull, saddle_spots],
)


def build():
    return assemble(RECIPE)
