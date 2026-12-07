"""Daspletosaurus – "schreckliche Echse", der Schläger unter den Tyrannosauriden. Form-Merkmale gegen Rex,
Tarbosaurus, Albertosaurus, Gorgosaurus und Yutyrannus:
- Kopf: sehr tiefer, kurzer Kastenschädel mit zwei GROSSEN Hornbuckeln hinter den Augen (stehen als Teufelshörner
  über dem Schädeldach), raue Knubbel auf Schnauze, Wangen und Kiefer, helle Narben quer übers Gesicht.
- Silhouette: Kopf tief getragen auf einem kurzen, sehr dicken Nacken mit Muskelbuckel über den Schultern
  (Stier-Haltung statt Rex-S-Hals), kürzerer dicker Schwanz, gedrungene Beine.
- Arme deutlich länger als beim Rex (hängen sichtbar unter der Brust).
Schiefergrau. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.47, 0.51, 0.58),            # g  Schiefergrau
    light=(0.64, 0.68, 0.74),
    dark=(0.24, 0.26, 0.31),
    darker=(0.08, 0.09, 0.11),
    belly=(0.84, 0.82, 0.76),
    mouth=(0.76, 0.34, 0.38),
    eye=(0.98, 0.35, 0.12),
)


def face_knobs(d):
    """Höckerschädel: grosse Hornbuckel hinter den Augen, Knubbel an Wange, Kiefer und Schnauze, Narben."""
    hk = d.head
    for side, s in SIDES:
        # grosse Postorbital-Hornbuckel (Teufelshörner) hinter/über dem Auge
        hk.box(f"pohb{side}", (0.36, 0.24, 0.2), (0.3, 0.34 * s, 0.74), "gdd", stretch=False)
        hk.pyramid(f"poh{side}", (0.26, 0.2, 0.44), (0.22, 0.36 * s, 1.0), "gdd", stretch=False,
                   rot_=rot(pitch(28), roll(-12 * s)))
        # Wangen-Knubbel (3) und Kiefer-Knubbel
        for k in range(3):
            hk.pyramid(f"fknob{side}{k}", (0.13, 0.13, 0.11), (0.2 + 0.28 * k, 0.5 * s, 0.34 - 0.05 * (k % 2)),
                       "gdd", stretch=False, rot_=roll(-80 * s), lod=LOD_DETAIL)
        hk.pyramid(f"jknob{side}", (0.13, 0.13, 0.11), (0.55, 0.36 * s, -0.12), "gdd", jaw=True,
                   rot_=roll(-80 * s), stretch=False, lod=LOD_DETAIL)
        # helle Narben quer über Wange/Schnauze
        hk.box(f"scar{side}0", (0.5, 0.03, 0.05), (1.05, 0.375 * s, 0.26), "b", rot_=pitch(-30))
        hk.box(f"scar{side}1", (0.36, 0.03, 0.04), (0.7, 0.45 * s, 0.2), "b", rot_=pitch(25), stretch=False,
               lod=LOD_DETAIL)
    # raue Nasenknubbel-Reihe (höher als beim Rex)
    for k, x in enumerate((1.0, 1.3, 1.6)):
        hk.pyramid(f"nknob{k}", (0.16, 0.16, 0.16), (x, 0, 0.54), "gdd")


def bull_neck(d):
    """Muskelbuckel über Nacken/Schultern und dicke Halswülste – Stier-Silhouette."""
    q = along(d, "body", 0.92)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("hump0", (1.0, q["w"] * 0.72, 0.44), (-0.05, 0, q["h"] / 2 + 0.14), "g", "Body", frame=fr)
    d.box("hump1", (0.64, q["w"] * 0.5, 0.14), (-0.05, 0, q["h"] / 2 + 0.42), "gd", "Body", frame=fr)
    q = along(d, "neck", 0.4)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("nhump", (0.62, q["w"] * 0.62, 0.24), (0, 0, q["h"] / 2 + 0.05), "g", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"nmus{side}", (0.66, 0.08, q["h"] * 0.5), (0, s * (q["w"] / 2 + 0.03), q["h"] * 0.05), "gl",
              q["joint"], frame=fr)


RECIPE = dict(
    id="Daspletosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.3, body_len=2.35, neck_len=0.62, hip_x=-1.0,
                        back_z=1.95, body_rise=0.28, body_w=1.36, body_h=1.32, tail_base=0.92, tail_end=0.16,
                        tail_lift=0.35, tail_bend=1.1, neck_angle=22, neck_w=1.06, neck_end=0.98),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=1.0, snout=0.78, width=1.08, height=1.4, tilt=-6, jaw_open=20, teeth=True,
           brow_horns=None, bumps=0, tooth_len=1.1),
    limbs=[
        C(arms, style="short", length=1.45, thick=1.0, claws=2, claw_len=1.2),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.2, scale=0.92, shin=0.95),
    ],
    features=[],
    extras=[face_knobs, bull_neck],
)


def build():
    return assemble(RECIPE)
