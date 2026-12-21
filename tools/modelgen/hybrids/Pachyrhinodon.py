"""Pachyrhinodon – Hybrid aus Pachyrhinosaurus und Daeodon (Stärke: stärker, wenn er angegriffen wird).
Bauplan Ceratopsian (Vierbeiner mit schwerem, gesenktem Kopf, wie Daeodon).

Konzept: "Höllenschwein im Knochenpanzer". Das hochbeinige Höllenschwein mit dem riesigen Schulterbuckel und
dem langen, tief hängenden Kopf trägt das Gesicht eines Pachyrhinosaurus: Auf der Schweineschnauze sitzt ein
dicker, rauer Knochen-Nasenpolster, über den Augen Brauenbuckel, und hinter dem Kopf steht ein schmaler
Nackenkragen mit den zwei nach vorn gebogenen Haken. Die Warzenlappen des Daeodon sind zu Knochenbuckeln
verhornt – ein Gesicht wie ein Rammbock.

Eltern-Merkmale:
- Pachyrhinosaurus: dicker gestufter Nasenbuckel statt Horn, Brauenbuckel, raue Knubbel, Nackenkragen mit zwei
  Haken oben, kühles Schiefer-Blaugrau.
- Daeodon: langer Entelodonten-Kopf mit Rüsselscheibe, hängenden Wangenlappen und Knochenzapfen unter dem
  Kiefer, kräftige Eckzähne; hoher Schulterbuckel mit Borstenkamm, Rücken fällt zur schmalen Hüfte ab,
  lange dünne Stelzenbeine mit Spalthufen, kurzer Schwanz mit Quaste, rötliche Warzen.
Hybrid-Eigenheit: Knochenbuckel-Gesicht (Nasenpolster + verhornte Wangenlappen) und schmaler Haken-Kragen
über dem Borstenbuckel; Borsten mit rötlichen Spitzen, die sich bei Wut aufstellen. Unterschied zu
Woollyrhinosaurus: kein Fell, dünne Stelzenbeine, langer Schweinekopf, Buckel statt Fellschürze.
Stärke: wird stärker, wenn er angegriffen wird (Wut-Borsten).
Palette: Schiefer-Blaugrau (Pachyrhinosaurus) mit dunklem Daeodon-Grau, rötliche Daeodon-Warzen und
Knochenbuckel (bd), helle Kehle, orange-rote Augen.
"""
from lib import *
from hybrids._q5_tools import autolod, diet, mod

DA = mod("Daeodon")
PR = mod("Pachyrhinosaurus")

PAL = palette(
    (0.40, 0.46, 0.54),            # g  Schiefer-Blaugrau (Pachyrhinosaurus)
    light=(0.56, 0.62, 0.70),      # gl Flanken, Wangenlappen
    dark=(0.22, 0.24, 0.30),       # gd Rückenstrich, Kragenrand (Daeodon-Dunkelgrau)
    darker=(0.10, 0.10, 0.13),     # gdd Borsten, Augenhöhle, Knubbel
    belly=(0.78, 0.74, 0.70),      # b  Kehle, Bauch, Haken
    belly_dark=(0.74, 0.42, 0.36), # bd rötliche Warzen, Knochenbuckel, Lippen, Hufe (Daeodon)
    mouth=(0.86, 0.48, 0.50),
    eye=(0.98, 0.42, 0.12),
)


def bone_face(d):
    """Pachyrhinosaurus-Nasenpolster auf der Schweineschnauze + Brauenbuckel + Knubbel; Anker für den Kragen."""
    hk = d.head
    hk.box("boss0", (0.72, 0.6, 0.2), (1.32, 0, 0.55), "bd")
    hk.box("boss1", (0.54, 0.5, 0.2), (1.28, 0, 0.74), "gd")
    hk.box("boss2", (0.36, 0.38, 0.14), (1.24, 0, 0.9), "bd")
    hk.box("bosscap", (0.26, 0.28, 0.05), (1.22, 0, 0.99), "b", lod=LOD_DETAIL)
    for side, s in SIDES:
        hk.box(f"bbrow{side}", (0.36, 0.24, 0.22), (0.6, 0.26 * s, 0.76), "bd", stretch=False)
        hk.box(f"bbrowc{side}", (0.22, 0.16, 0.08), (0.6, 0.26 * s, 0.9), "gd", stretch=False, lod=LOD_DETAIL)
        hk.pyramid(f"knob{side}", (0.1, 0.1, 0.12), (1.55, 0.18 * s, 0.6), "gdd", lod=LOD_DETAIL, stretch=False)
        # verhornte Wangenlappen: Knochenkappe auf dem Daeodon-Lappen
        hk.box(f"flcap{side}", (0.34, 0.1, 0.2), (0.5, 0.55 * s, 0.24), "bd", stretch=False)
    hk.set_anchor("skull_back", (-0.08, 0, 0.6), stretch=False)


def hook_frill(d):
    """Schmaler Nackenkragen hinter dem Kopf (Pachyrhinosaurus) mit den zwei nach vorn gebogenen Haken."""
    frill(d, width=1.55, height=0.85, tilt=62, curve=8, rows=3, rim=5, rim_len=0.14, role="g", inner_role="gl",
          rim_role="gdd", spot_role="bd", spots=True)
    top = d.head.anchors["frill_top"]
    for side, s in SIDES:
        curved_horn(d, f"fhook{side}", vadd(top, (0.0, s * 0.42, -0.1)), (-0.25, s * 0.15, 1.0), 0.75, 0.1, 2, 40,
                    (0, 1, 0), "b", "w", "gdd", d.head.joint)


def rage_tips(d):
    """Rötliche Spitzen auf den höchsten Borsten (Wut-Borsten)."""
    for i in (2, 3):
        p = next((p for p in d.parts if p.name == f"bristle{i}"), None)
        if p is not None:
            p.role = "bd"
    for p in d.parts:                      # hinterste Borste sitzt auf dem abfallenden Rücken: tiefer setzen
        if p.name == "bristle0":
            p.pos = (p.pos[0], p.pos[1], p.pos[2] - 0.16)


RECIPE = dict(
    id="Pachyrhinodon",
    plan="Ceratopsian",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=3, n_neck=2, tail_len=0.9, body_len=2.6, neck_len=0.75, hip_x=-1.15,
                        back_z=2.75, body_rise=0.6, body_curve=0.8, body_arch=0.15, body_w=1.05, body_h=1.2,
                        tail_base=0.26, tail_end=0.12, tail_lift=-0.75, tail_bend=1.0, neck_angle=-4,
                        neck_bend=-18, neck_w=1.0, neck_end=0.9),
        tail_joints=2, belly_from=2, hip_u=0.14, shoulder_u=0.84,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(DA.hell_pig_head, scale=1.05, tilt=-16, jaw_open=12),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=1.15, thick=0.7, thigh=1.0, shin=1.1, meta=1.0, hip_a=16, knee=-44, ankle=34,
                    foot="hoof", toes=2, toe_spread=0.9),
          front=dict(scale=1.25, thick=0.74, thigh=0.95, shin=1.1, meta=0.7, hip_a=-6, knee=8, ankle=4,
                     foot="hoof", toes=2, toe_spread=0.9)),
    ],
    features=[],
    extras=[bone_face, hook_frill,
            DA.leg_shape(hind=dict(thighU=(0.85, 1.0, 1.0), thighD=(0.8, 0.9, 1.0)),
                         front=dict(thighU=(0.75, 1.0, 1.0), thighD=(0.8, 0.9, 1.0))),
            DA.hump, rage_tips, DA.tufted_tail, DA.hoof_rims, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
