"""Stygipithecus – Hybrid aus Stygimoloch und Gigantopithecus (Stärke: Brustklopfen und Kopfstoss
betäuben). Bauplan Ornithopod (aufrechter Zweibeiner, Arme über arms()).

Konzept: "Höllen-Gorilla": der aufrecht-gebückte Riesenaffe mit Schulterbuckel und langen Armen, dessen
Kopf oben eine helle Knochenkuppel trägt, umgeben vom Dornenkranz des Stygimoloch. Über Buckel und Rücken
läuft eine Reihe orangefarbener Rückenstacheln, das dunkle Fell ist orange getigert.

Eltern-Merkmale:
- Stygimoloch: kleine hohe Knochenkuppel mit Knubbelrand, Kranz langer, nach hinten-aussen gerichteter
  Hornstacheln am Hinterkopf, kleine Nasenstacheln, Rückenstachel-Reihe, grau-violette Haut mit
  orangefarbenen Streifen, orangefarbene Augen.
- Gigantopithecus: aufrecht-gebückter Zweibeiner mit Nacken-/Schulterbuckel, breiten Schultern, langen
  Armen mit grossen Händen, kurzen Beinen mit flachen Füssen, dunkles nacktes Gesicht mit Überaugenwulst,
  Backenwülsten, Bart und vorstehendem Maul, Zottelfell.
Hybrid-Eigenheit: Affengesicht unter einer Dinosaurier-Knochenkuppel mit Dornenkrone (Kopfstoss),
helle Brustplatte zum Brustklopfen, Stachelreihe über dem Affenbuckel.
Palette: Stygimoloch-Grauviolett als Fell mit Orange-Strähnen, Knochenkuppel und Dornen in Elfenbein,
dunkles Affengesicht.
"""
from lib import *
from hybrids._q4_tools import autolod, diet, mod, drop

GIG = mod("Gigantopithecus")
STY = mod("Stygimoloch")


def dome_ape_head(d, scale=1.2, tilt=0.0, jaw_open=8.0):
    """Riesenaffen-Kopf (Gigantopithecus) ohne Haarkappe, dafür mit Stygimoloch-Knochenkuppel, Knubbelrand,
    Dornenkranz am Hinterkopf und kleinen Stacheln auf dem Überaugenwulst."""
    hk = GIG.ape_head(d, scale=scale, tilt=tilt, jaw_open=jaw_open)
    drop(d, "cap", "crest")
    hk.box("dome0", (0.84, 0.86, 0.26), (-0.02, 0, 0.86), "gl", stretch=False)
    hk.box("dome1", (0.66, 0.68, 0.2), (-0.04, 0, 1.06), "gl", stretch=False)
    hk.box("dome2", (0.42, 0.44, 0.1), (-0.05, 0, 1.2), "w", stretch=False)
    sc = hk.scale
    for side, s in SIDES:
        for k in range(3):
            hk.box(f"dknob{side}{k}", (0.12, 0.1, 0.1), (0.28 - 0.26 * k, 0.45 * s, 0.82), "gdd", stretch=False,
                   uniform=True, rot_=yaw(45), lod=LOD_DETAIL if k == 1 else LOD_CORE)
        big = [((-0.3, 0.28, 0.95), (-0.7, 0.55, 0.45), 0.95, 0.14),
               ((-0.34, 0.4, 0.72), (-0.55, 0.82, 0.1), 0.8, 0.13),
               ((-0.24, 0.14, 1.1), (-0.75, 0.2, 0.7), 0.85, 0.12),
               ((0.06, 0.44, 0.92), (-0.1, 0.9, 0.38), 0.55, 0.11)]
        for k, (p, dr, Ln, b) in enumerate(big):
            d.spike(f"horn{side}{k}", b * sc, Ln * sc * 0.8, hk.p((p[0], p[1] * s, p[2]), stretch=False),
                    hk.dir((dr[0], dr[1] * s, dr[2])), "w", hk.joint)
        d.spike(f"browsp{side}", 0.06 * sc, 0.2 * sc, hk.p((0.5, 0.26 * s, 0.74), stretch=False),
                hk.dir((0.5, 0.4 * s, 1.0)), "w", hk.joint, lod=LOD_DETAIL)
    hk.set_anchor("skull_top", (-0.05, 0, 1.25), stretch=False)
    return hk


def chest_plate(d):
    """Brust und Bauch werden eine helle Knochen-Brustplatte (zum Brustklopfen) mit orangefarbenen
    Querbändern."""
    for k, z in enumerate((1.82, 2.16)):
        d.box(f"cband{k}", (0.06, 1.02, 0.08), (0.66, 0, z), "gd", rot=pitch(-8))


def tiger_fur(d):
    """Orange Tigerstreifen (Stygimoloch-Muster) auf Buckel und Oberarmen."""
    for k, (x, z) in enumerate(((-0.42, 3.4), (-0.62, 3.05), (-0.8, 2.7))):
        d.box(f"tstr{k}", (0.12, 1.36 - 0.12 * k, 0.12), (x, 0, z), "gd", rot=pitch(-30))
    for side, s in SIDES:
        S = d.joints[f"ArmUpper{side}"].pivot
        E = d.anchors[f"elbow_{side}"]
        d.box(f"astr{side}", (0.1, 0.66, 0.68), vlerp(S, E, 0.6), "gd", f"ArmUpper{side}", rot=pitch(-20))


PAL = palette(
    (0.40, 0.34, 0.40),            # g  grau-violettes Fell (Stygimoloch-Haut)
    light=(0.90, 0.84, 0.70),      # gl Knochenkuppel, Brustplatte (Elfenbein)
    dark=(0.86, 0.38, 0.14),       # gd Orange-Strähnen und -Streifen
    darker=(0.16, 0.12, 0.14),     # gdd tiefe Schatten, Kuppelknubbel, Augenhöhlen
    belly=(0.32, 0.26, 0.26),      # b  dunkle nackte Haut: Gesicht, Sohlen
    belly_dark=(0.20, 0.16, 0.16), # bd Lippen, Nase, Backenwülste, Hände
    mouth=(0.76, 0.32, 0.32),
    teeth=(0.97, 0.94, 0.84),      # w  Dornen, Eckzähne
    eye=(1.0, 0.42, 0.08),         # Stygimoloch-Orange
)

RECIPE = dict(
    id="Stygipithecus",
    plan="Ornithopod",
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=dict(pts=GIG.SPINE_PTS, wh=GIG.SPINE_WH, n_tail=1, n_body=3, n_neck=1),
        tail_joints=1, belly_from=1, hip_u=0.04, shoulder_u=0.85,
        stripes_on=(), scales_on=(), muscles_on=(),
    ),
    head=C(dome_ape_head, scale=1.2, tilt=0, jaw_open=10),
    limbs=[
        C(biped_legs, hip=(-0.3, 0.5, 1.66), stride=(18, 0), scale=1.0, thick=1.35, thigh=1.05, shin=0.95,
          meta=0.4, knee=-32, ankle=16, foot="claw", toes=4, claws=False, dew=False, foot_len=1.3, toe_spread=1.4),
        C(arms, shoulder=GIG.SHOULDER, style="long", length=2.5, thick=2.3, claws=0, upper_a=-60, lower_a=-98,
          hand_a=0),
    ],
    features=[
        C(back_plates, n=5, kinds=("body",), u_from=0.25, u_to=0.95, height=0.42, parts=3, role="gd",
          shape="spike"),
    ],
    extras=[GIG.torso, GIG.ape_limbs, chest_plate, tiger_fur, diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
