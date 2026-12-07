"""Daspletosaurus – "schreckliche Echse", der grobe, ältere Verwandte des T. rex. Form-Merkmale gegen Rex,
Tarbosaurus, Albertosaurus, Gorgosaurus (Tyrannosauriden) und Carnotaurus/Majungasaurus (Abelisauriden):
- Kopf: sehr TIEFER, kurzer, schwerer Kastenschädel mit extra tiefem Unterkiefer (Kinn), keine hohen Hörner –
  nur kleine runde Hornbuckel hinter den Augen; dafür raue, helle Knochen-Knubbel auf der ganzen Schnauze,
  an Wangen und Kinn, helle Narben quer übers Gesicht.
- Silhouette: Kopf tief und nach vorne getragen auf einem kurzen, sehr dicken Nacken mit Muskelbuckel und
  Kehlwamme (Stier-Haltung statt Rex-S-Hals), tiefe kräftige Brust, kürzerer dicker Schwanz, stämmige Beine.
- Arme deutlich länger als beim Rex (hängen sichtbar unter der Brust, drei Finger angedeutet durch 2 Krallen + Daumen).
Farbe: Petrol-Grün mit dunklen Querbändern, ockerhellen Knubbeln, gelbe Augen (kein Grau/Schwarz).
Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.30, 0.58, 0.55),            # g  Petrol
    light=(0.44, 0.72, 0.66),
    dark=(0.13, 0.29, 0.30),       # gd Querbänder
    darker=(0.30, 0.17, 0.10),     # gdd Hornbuckel, Augenhöhle (dunkles Braun)
    belly=(0.92, 0.84, 0.64),
    belly_dark=(0.80, 0.66, 0.42),  # bd Knochen-Knubbel (Ocker)
    mouth=(0.78, 0.32, 0.34),
    eye=(1.0, 0.84, 0.18),
)


def rough_face(d):
    """Kleine Hornbuckel hinter den Augen, raue Knubbel auf Schnauze/Wangen/Kinn, tiefer Unterkiefer, Narben."""
    hk = d.head
    # extra tiefer Unterkiefer (Kinn) – macht den Kopf kastenartig hoch
    hk.box("chin", (1.3, 0.6, 0.16), (0.72, 0, -0.34), "g", jaw=True)
    hk.box("chinb", (1.1, 0.46, 0.05), (0.7, 0, -0.43), "b", jaw=True)
    for side, s in SIDES:
        # kleine, runde Postorbital-Hornbuckel (statt hoher Hörner)
        hk.box(f"pob{side}", (0.26, 0.2, 0.1), (0.3, 0.33 * s, 0.72), "gdd", stretch=False)
        hk.box(f"pobc{side}", (0.14, 0.12, 0.06), (0.28, 0.33 * s, 0.79), "bd", stretch=False)
        # Wangen-Knubbel (Jugal) – nach aussen ragend
        hk.box(f"jug{side}", (0.24, 0.1, 0.14), (0.24, 0.48 * s, 0.2), "bd", stretch=False)
        for k in range(2):
            hk.box(f"ck{side}{k}", (0.1, 0.06, 0.08), (0.62 + 0.3 * k, 0.4 * s, 0.3 - 0.06 * k), "bd",
                   lod=LOD_DETAIL, stretch=False)
        # Kinn-Knubbel am tiefen Unterkiefer
        for k in range(2):
            hk.box(f"jk{side}{k}", (0.1, 0.06, 0.08), (0.5 + 0.35 * k, 0.31 * s, -0.32), "bd", jaw=True,
                   lod=LOD_DETAIL, stretch=False)
        # helle Narben quer über Wange/Schnauze
        hk.box(f"scar{side}0", (0.5, 0.03, 0.05), (1.05, 0.375 * s, 0.26), "b", rot_=pitch(-30))
        hk.box(f"scar{side}1", (0.36, 0.03, 0.04), (0.75, 0.45 * s, 0.12), "b", rot_=pitch(25), stretch=False,
               lod=LOD_DETAIL)
    # raue Nasen-Knubbel: zwei versetzte Reihen auf dem Schnauzenrücken
    for k, x in enumerate((0.85, 1.05, 1.25, 1.45, 1.65)):
        y = 0.09 if k % 2 else -0.09
        hk.box(f"nk{k}", (0.14, 0.12, 0.08), (x, y, 0.5), "bd", uniform=True)


def bull_neck(d):
    """Muskelbuckel über Nacken/Schultern, dicke Halswülste und Kehlwamme – Stier-Silhouette."""
    q = along(d, "body", 0.92)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("hump0", (0.9, q["w"] * 0.7, 0.34), (-0.05, 0, q["h"] / 2 + 0.1), "g", "Body", frame=fr)
    q = along(d, "neck", 0.4)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("nhump", (0.62, q["w"] * 0.62, 0.22), (0, 0, q["h"] / 2 + 0.05), "g", q["joint"], frame=fr)
    d.box("dewlap", (0.6, q["w"] * 0.7, 0.3), (0.05, 0, -q["h"] / 2 - 0.08), "b", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"nmus{side}", (0.66, 0.08, q["h"] * 0.5), (0, s * (q["w"] / 2 + 0.03), q["h"] * 0.05), "gl",
              q["joint"], frame=fr)


def deep_chest(d):
    """Tiefe, nach unten vorgewölbte Brust (Brustkorb-Kiel) vor den Beinen."""
    q = along(d, "body", 0.78)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("keel", (0.8, q["w"] * 0.62, 0.3), (0.0, 0, -q["h"] / 2 - 0.08), "b", "Body", frame=fr)
    d.box("keelb", (0.6, q["w"] * 0.5, 0.05), (0.0, 0, -q["h"] / 2 - 0.25), "bd", "Body", frame=fr)


def thumbs(d):
    """Dritter Finger (Daumenkralle) an den langen Armen."""
    for side, s in SIDES:
        a = d.anchors.get(f"hand_{side}")
        if a is not None:
            d.spike(f"thumb{side}", 0.06, 0.16, a, (0.4, s * 0.4, -0.6), "w", f"ArmLower{side}")


RECIPE = dict(
    id="Daspletosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.3, body_len=2.35, neck_len=0.62, hip_x=-1.0,
                        back_z=1.95, body_rise=0.28, body_w=1.36, body_h=1.4, tail_base=0.92, tail_end=0.16,
                        tail_lift=0.35, tail_bend=1.1, neck_angle=20, neck_w=1.08, neck_end=1.0),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=1.08, snout=0.8, width=1.12, height=1.42, tilt=-8, jaw_open=18, teeth=True,
           brow_horns=None, bumps=0, tooth_len=1.1, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=0.9, thick=1.15, claws=2, claw_len=1.0, upper_a=-62, lower_a=-8, hand_a=-30),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.25, scale=0.92, shin=0.95),
    ],
    features=[],
    extras=[rough_face, bull_neck, deep_chest, thumbs],
)


def build():
    return assemble(RECIPE)
