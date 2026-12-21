"""Acrobear – Hybrid aus Acrocanthosaurus und Kurznasenbär (DireBear) (Stärke: Bärenkraft, wird bei
wenig HP stärker). Bauplan Ceratopsian (Vierbeiner wie der DireBear).

Konzept: "Segelbär": der hochbeinige Kurznasenbär mit mächtigem Schulterbuckel, Zottelfell und breiten
Krallentatzen, über dessen ganzen Rücken der dicke, rot-dunkel gestreifte Rückenkamm des Acrocanthosaurus
läuft. Vorne sitzt der lange, keilförmige Raubsaurier-Schädel mit Klingenzähnen und Nasenleisten, aber mit
kleinen runden Bärenohren; hinten wächst statt des Bärenstummels ein kurzer, dicker Saurierschwanz.

Eltern-Merkmale:
- Acrocanthosaurus: niedriger, dicker Rückenkamm mit Buckelprofil (Dornfortsätze, Streifen), langer
  niedriger Keilschädel (carcharo) mit Klingenzähnen und doppelter rauer Nasenleiste, Ziegelrot, gelbe Augen.
- DireBear: sehr lange dicke Säulenbeine, kurzer hoher Rumpf mit Schulterbuckel und Fellmantel, heller
  Brustfleck, breite Tatzen mit langen hellen Krallen, kleine runde Ohren, Schokoladenbraun.
Hybrid-Eigenheit: Rückenkamm auf einem Bärenbuckel (Kamm steigt über den Schultern am höchsten auf),
Raubsaurier-Schnauze mit Bärenohren, kurzer Saurierschwanz mit Kamm-Ende.
Palette: Bären-Schokobraun als Fell, Acrocanthosaurus-Ziegelrot an Kamm, Streifen und Nasenleisten.
"""
from lib import *
from hybrids._q4_tools import autolod, diet, mod

BEAR = mod("DireBear")
ACRO = mod("Acrocanthosaurus")


def bear_ears(d):
    """Kleine runde Bärenohren seitlich am Hinterkopf des Keilschädels, dazu ein Fellkragen im Nacken."""
    hk = d.head
    x, _, z = hk.local.get("skull_top", (0.2, 0, 0.74))
    for side, s in SIDES:
        hk.box(f"bear{side}", (0.2, 0.1, 0.24), (x - 0.12, 0.3 * s, z + 0.08), "gd", stretch=False)
        hk.box(f"bearin{side}", (0.06, 0.06, 0.14), (x - 0.05, 0.3 * s, z + 0.06), "gdd", stretch=False,
               lod=LOD_DETAIL)
    hk.box("ruff", (0.4, 0.86, 0.5), (x - 0.45, 0, z - 0.25), "g", stretch=False)
    for p in d.parts:
        if p.name.startswith(("tatze", "ftatze")):
            p.role = "gdd"


PAL = palette(
    (0.42, 0.26, 0.17),            # g  Schokobraun mit Rotstich (DireBear)
    light=(0.58, 0.38, 0.25),      # gl Schulter-/Muskelflächen
    dark=(0.76, 0.32, 0.19),       # gd Acrocanthosaurus-Ziegelrot: Kamm, Streifen, Nasenleisten
    darker=(0.16, 0.08, 0.06),     # gdd Dornfortsätze, Sohlen, Augenhöhlen
    belly=(0.88, 0.76, 0.56),      # b  heller Brustfleck, Bauch
    belly_dark=(0.68, 0.54, 0.38),
    mouth=(0.80, 0.34, 0.38),
    eye=(0.98, 0.82, 0.12),        # gelbes Acrocanthosaurus-Auge
)

RECIPE = dict(
    id="Acrobear",
    plan="Ceratopsian",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=2, tail_len=1.7, body_len=2.8, neck_len=0.9, hip_x=-1.3,
                        back_z=3.5, body_rise=0.4, body_curve=1.0, body_arch=0.12, body_w=1.25, body_h=1.25,
                        tail_base=0.7, tail_end=0.2, tail_lift=-0.55, tail_bend=1.0, neck_angle=18,
                        neck_bend=-12, neck_w=0.95, neck_end=0.75),
        tail_joints=2, belly_from=1, hip_u=0.12, shoulder_u=0.86,
        stripes_on=("tail",), scales_on=(), muscles_on=("body",), roles=dict(belly="gd", belly_line="gdd"),
    ),
    head=C(carcharo_skull, scale=0.9, snout=1.0, tilt=-10, jaw_open=18, tooth_len=1.0),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=1.45, thick=0.8, thigh=1.0, shin=1.0, meta=0.5, hip_a=10, knee=-24, ankle=14,
                    foot="pillar", toes=3, roles=dict(dark="gdd")),
          front=dict(scale=1.5, thick=0.86, thigh=1.0, shin=1.05, meta=0.42, hip_a=-6, knee=10, ankle=-4,
                     foot="pillar", toes=3, roles=dict(dark="gdd"))),
    ],
    features=[
        C(sail, kinds=("tail", "body", "neck"), u_from=0.22, u_to=0.92, height=1.15, n=8, profile="hump",
          thickness=0.2, role="gd", role2="g", spine_role="gdd", edge_role="gdd", stripes=True),
    ],
    extras=[BEAR.leg_shape(hind=dict(thighU=(0.7, 0.85, 1.0), thighD=(0.8, 0.85, 1.0), shin=(1.15, 1.05, 1.0)),
                           front=dict(thighU=(0.62, 0.85, 1.0), thighD=(0.8, 0.9, 1.0), shin=(1.15, 1.05, 1.0))),
            BEAR.hump, BEAR.bear_paws, ACRO.lacrimal_ridges, bear_ears, diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
