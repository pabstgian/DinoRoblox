"""Daspletosaurus – Archetyp "tyrant" (Referenz TyrannosaurusRex). "Schreckliche Echse", der grobe, ältere
Verwandte des T. rex. Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf tyrant_skull, kurz und sehr tief (snout 0.84, height 1.16, breit), dazu hohe Tränenbein-Hörner
  (horns where="brow", steil nach oben), raue helle Knochen-Knubbel auf Schnauze, Wangen und Kinn, extra tiefes Kinn.
- Körper spine_preset("tyrant") mit Fassbauch UND Schulterbuckel (profile=("round","hump")), kurzer, sehr dicker
  Stiernacken mit Kehlwamme, tiefste Brust der Familie, kürzerer dicker Schwanz.
- Arme style="short", aber länger und kräftiger als beim Rex (+ Daumenkralle). Beine style="pillar", dick.
Form-Unterschiede zur Familie (schwarze Seitensilhouette):
- Rex: glatte Rückenlinie, S-Hals, keine Hörner – Daspletosaurus: Buckel über der Schulter, Hörner auf dem
  kurzen Kastenkopf, Kopf tief vor der Brust (Stier-Haltung).
- Tarbosaurus: langer flacher Kopf. Albertosaurus/Gorgosaurus: schlank auf Läuferbeinen. Yutyrannus: Federn.
Petrol-Grün mit dunklen Querbändern, ockerhellen Knubbeln, gelbe Augen.
"""
from lib import *

PAL = palette(
    (0.30, 0.58, 0.55),            # g  Petrol
    light=(0.44, 0.72, 0.66),
    dark=(0.13, 0.29, 0.30),       # gd Querbänder
    darker=(0.30, 0.17, 0.10),     # gdd Hornbasis, Augenhöhle (dunkles Braun)
    belly=(0.92, 0.84, 0.64),
    belly_dark=(0.80, 0.66, 0.42),  # bd Knochen-Knubbel (Ocker)
    mouth=(0.78, 0.32, 0.34),
    eye=(1.0, 0.84, 0.18),
)


def rough_face(d):
    """Raue Knubbel auf Schnauze/Wangen/Kinn, extra tiefes Kinn, Narben."""
    hk = d.head
    hk.box("chin", (1.0, 0.62, 0.14), (0.62, 0, -0.5), "g", jaw=True)
    hk.box("chinb", (0.8, 0.46, 0.05), (0.6, 0, -0.58), "b", jaw=True)
    for side, s in SIDES:
        hk.box(f"jug{side}", (0.26, 0.1, 0.16), (0.24, 0.62 * s, 0.18), "bd", stretch=False)
        hk.box(f"jk{side}", (0.12, 0.06, 0.1), (0.62, 0.34 * s, -0.46), "bd", jaw=True, lod=LOD_DETAIL,
               stretch=False)
        hk.box(f"scar{side}", (0.46, 0.03, 0.05), (1.15, 0.345 * s, 0.3), "b", rot_=pitch(-30), lod=LOD_DETAIL)
    for k, x in enumerate((0.95, 1.15, 1.35, 1.55)):
        z = 0.86 - 0.4 * (x - 0.6) + 0.04
        hk.box(f"nk{k}", (0.15, 0.14 if k % 2 else 0.2, 0.09), (x, 0.06 if k % 2 else -0.04, z), "bd",
               rot_=pitch(-22), uniform=True, lod=LOD_CORE if k < 2 else LOD_DETAIL)


def bull_neck(d):
    """Dicke Nackenwülste und Kehlwamme am kurzen Stiernacken, tiefer Brustkiel."""
    q = along(d, "neck", 0.45)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("dewlap", (0.56, q["w"] * 0.66, 0.3), (0.05, 0, -q["h"] / 2 - 0.08), "b", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"nmus{side}", (0.62, 0.08, q["h"] * 0.52), (0, s * (q["w"] / 2 + 0.03), q["h"] * 0.08), "gl",
              q["joint"], frame=fr)
    q = along(d, "body", 0.76)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("keelb", (0.7, q["w"] * 0.5, 0.06), (0.0, 0, -q["h"] / 2 - 0.5), "bd", "Body", frame=fr)


def thumbs(d):
    """Dritter Finger (Daumenkralle) an den längeren Armen."""
    for side, s in SIDES:
        d.spike(f"thumb{side}", 0.06, 0.16, d.anchors[f"hand_{side}"], (0.4, s * 0.4, -0.6), "w", f"ArmLower{side}")


RECIPE = dict(
    id="Daspletosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=spine_preset("tyrant", tail_len=3.6, n_tail=5, back_z=2.05, body_rise=0.22, body_w=1.48, body_h=1.62,
                       tail_base=1.0, tail_end=0.16, tail_lift=0.3, n_neck=1, neck_len=0.62, neck_angle=24,
                       neck_w=1.14, neck_end=0.98, profile=("round", "hump"), belly_drop=0.36,
                       hump_at="shoulder", hump_h=0.3, hump_len=0.42),
    head=C(tyrant_skull, scale=1.1, snout=0.84, width=1.04, height=1.16, tilt=-12, jaw_open=20, tooth_len=1.15,
           look=26),
    limbs=[
        C(arms, style="short", length=1.08, thick=1.25, claws=2),
        C(biped_legs, style="pillar", stride=(20, -12), foot="claw", toes=3, dew=True, thick=1.05, scale=1.06,
          foot_len=1.1),
    ],
    features=[
        C(horns, where="brow", length=0.56, base=0.22, segs=2, up=80, out=14, curve=-14, role="gdd", tip_role="bd",
          collar_role="gd"),
    ],
    extras=[rough_face, bull_neck, thumbs],
)


def build():
    return assemble(RECIPE)
