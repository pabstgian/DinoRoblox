"""Maiamontus – Hybrid aus Maiasaura und Edmontosaurus (Stärke: heilt das Team bei einem K.O.).
Bauplan Ornithopod (vierbeinig, Front-Gelenke).

Konzept: "Nest-Mutter". Ein schwerer, breiter Entenschnabel-Vierbeiner in geduckter Brut-Haltung: Hinterbeine
tief eingeknickt, Rumpf flach und breit, der Kopf hängt fürsorglich tief vor der Brust wie über einem Nest.
Unter dem Kinn bläht sich ein grosser rosa Kehlsack (Lockruf zum Heilen), über dem Schädel steht ein
fleischiger Hahnenkamm.

Eltern-Merkmale:
- Maiasaura: kleiner Knochenhöcker zwischen den Augen, malvenfarbene Flecken auf Rumpf und Schwanz,
  grüne Augen, "gute Mutter".
- Edmontosaurus: massiger, breiter Rumpf mit hohem Ruderschwanz, sehr langer flacher und breiter
  Löffel-Entenschnabel ohne Knochenkamm, fleischiger Hautkamm (Hahnenkamm) auf dem Schädel, olivgrüne Haut.
Hybrid-Eigenheit: geduckte Brut-Haltung mit tief gesenktem Kopf, riesiger rosa Kehlsack mit Hautfalten,
Löffelschnabel noch breiter als beim Edmontosaurus (von vorn wie eine Schaufel). Klar anders als der
aufgerichtete Coryparasaur (kein hoher Knochenkamm, vierbeinig, Kopf unten).
Stärke: Lockruf aus dem Kehlsack heilt das Team, wenn ein Dino K.O. geht.
Palette: Edmontosaurus-Oliv als Hauptfarbe, Maiasaura-Malve für Flecken, Streifen und Höcker, rosa Kehlsack,
heller Schnabel, grüne Maiasaura-Augen.
"""
from lib import *
from hybrids._q5_tools import autolod, diet

PAL = palette(
    (0.56, 0.58, 0.32),            # g  Oliv (Edmontosaurus)
    light=(0.82, 0.62, 0.78),      # gl helle Malve (Maiasaura): Flecken, Höcker
    dark=(0.50, 0.30, 0.52),       # gd Malve dunkel (Maiasaura): Streifen, Hahnenkamm
    darker=(0.20, 0.23, 0.12),     # gdd dunkles Oliv
    belly=(0.96, 0.90, 0.78),
    belly_dark=(0.86, 0.78, 0.52), # bd heller Löffelschnabel
    mouth=(0.92, 0.48, 0.58),      # p  Maul und Kehlsack (rosa)
    eye=(0.55, 0.90, 0.45),
)


def brow_bump(d):
    """Maiasaura-Stirnhöcker zwischen den Augen."""
    hk = d.head
    hk.box("bump_a", (0.4, 0.44, 0.14), (0.6, 0, 0.72), "gl", stretch=False)
    hk.box("bump_b", (0.28, 0.32, 0.12), (0.6, 0, 0.84), "gd", stretch=False)
    hk.box("bump_c", (0.12, 0.16, 0.07), (0.6, 0, 0.93), "gdd", stretch=False, lod=LOD_DETAIL)


def cockscomb(d):
    """Edmontosaurus-Hautkamm: fleischiger, gewellter Kamm hinten auf dem Schädel bis in den Nacken."""
    hk = d.head
    for k, (x, h) in enumerate(((0.28, 0.2), (0.08, 0.28), (-0.12, 0.22), (-0.3, 0.14))):
        hk.box(f"comb{k}", (0.2, 0.08, h), (x, 0, 0.66 + h / 2), "gd", stretch=False)
    hk.box("combedge", (0.66, 0.1, 0.04), (0.0, 0, 0.66), "gdd", stretch=False, lod=LOD_DETAIL)


def spoon_bill(d):
    """Breiter flacher Schaufel-Rand vorn am Schnabel (oben und unten)."""
    hk = d.head
    hk.box("spoon", (0.34, 1.02, 0.14), (2.18, 0, 0.02), "bd")
    hk.box("lspoon", (0.3, 0.9, 0.12), (1.9, 0, -0.08), "bd", jaw=True)


def throat_pouch(d):
    """Grosser rosa Kehlsack unter Kinn und Kehle mit Hautfalten (hängt am Kiefer bzw. am Hals)."""
    hk = d.head
    hk.box("pouch", (1.05, 0.7, 0.5), (0.4, 0, -0.42), "p", jaw=True, stretch=False)
    hk.box("pouch2", (0.8, 0.86, 0.42), (0.3, 0, -0.78), "p", jaw=True, stretch=False)
    hk.box("pouchlo", (0.5, 0.62, 0.12), (0.3, 0, -1.02), "gd", jaw=True, stretch=False)
    for k, x in enumerate((0.0, 0.32, 0.62)):
        hk.box(f"fold{k}", (0.06, 0.9, 0.5), (x, 0, -0.7), "gd", jaw=True, stretch=False,
               lod=LOD_DETAIL if k == 1 else LOD_CORE)
    q = along(d, ("neck",), 0.75)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("neckpouch", (0.7, q["w"] * 0.95, 0.5), (0.1, 0, -q["h"] / 2 - 0.18), "p", q["joint"], frame=fr)


RECIPE = dict(
    id="Maiamontus",
    plan="Ornithopod",
    base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.4, body_len=2.5, neck_len=1.0, hip_x=-0.9,
                        back_z=2.05, body_rise=-0.15, body_curve=1.0, body_arch=0.25, body_w=1.5, body_h=1.35,
                        tail_base=0.85, tail_end=0.16, tail_lift=-0.45, tail_bend=0.9, tail_flat=1.3,
                        neck_angle=-4, neck_bend=-14, neck_w=0.74, neck_end=0.6),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85, scale_size=0.8,
    ),
    head=C(beak_head, duck=True, scale=0.88, snout=1.25, width=1.3, height=0.95, tilt=-22, jaw_open=3),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=1.0, thick=1.25, thigh=1.0, shin=0.9, meta=0.75, hip_a=14, knee=-62, ankle=68,
                    foot="hoof", toes=3),
          front=dict(scale=0.8, thick=0.85, thigh=0.95, shin=0.95, meta=0.5, knee=24, ankle=-18, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=10, size=0.22, role="gl", seed=2),
        C(spots, kinds=("neck",), n=3, size=0.15, role="gd", seed=9),
    ],
    extras=[brow_bump, cockscomb, spoon_bill, throat_pouch, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
