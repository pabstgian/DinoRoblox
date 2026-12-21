"""Woollyrhinosaurus – Hybrid aus Wollnashorn (WoollyRhino) und Pachyrhinosaurus (Stärke: kältefest,
Hornstoss betäubt). Bauplan Ceratopsian.

Konzept: "Frost-Ramme". Der zottelige, tief gebaute Wollnashorn-Körper mit Schulterbuckel trägt einen
Ceratopsier-Schädel: Statt des Nasenhorns sitzt ein dicker, rauer Pachyrhinosaurus-Nasenpolster auf der
Schnauze, aus dem ein kurzes, flaches Nashorn-Schwert nach vorn ragt. Hinter dem Kopf steht der breite
Pachyrhinosaurus-Kragen mit den zwei Haken – eingerahmt von einem dicken, bereiften Fellkragen.

Eltern-Merkmale:
- WoollyRhino: langer tiefer Rumpf auf kurzen Stämmigen Beinen, Schulterbuckel mit heller Mähne, Fellschürze
  mit Fransen, Bauchfell, Beinfell, Schwanzquaste, Fellohren, rotbraunes Fell, gesenkter Kopf,
  seitlich flaches Nasenhorn.
- Pachyrhinosaurus: grosser Ceratopsier-Schädel mit Papageienschnabel, dicker gestufter Nasenbuckel und
  Brauenbuckel mit Knubbeln, breiter Kragen mit zwei nach vorn gebogenen Haken, schiefer-blaugraue Haut.
Hybrid-Eigenheit: Nasenpolster MIT kurzem Nashorn-Schwert (Ramme + Stoss), Fellkragen mit Reif-Spitzen rund
um den Nackenschild, frostweisse Fellspitzen auf Buckel und Rücken.
Stärke: kältefest (Winterfell, Reif), Hornstoss betäubt.
Palette: Wollnashorn-Rotbraun als Fell, Pachyrhinosaurus-Schiefergrau für Kragen, Nasenpolster und Lippe,
frostweisse Fellspitzen (gl), knochenhelles Horn.
"""
from lib import *
from hybrids._q5_tools import autolod, diet, mod

WR = mod("WoollyRhino")
PR = mod("Pachyrhinosaurus")

PAL = palette(
    (0.54, 0.34, 0.20),            # g  rotbraunes Fell (WoollyRhino)
    light=(0.90, 0.90, 0.86),      # gl Reif: frostweisse Fellspitzen, Kragen-Innenfeld
    dark=(0.34, 0.21, 0.12),       # gd dunkles Zottelfell
    darker=(0.17, 0.13, 0.12),     # gdd Fellenden, Hufe, Knubbel
    belly=(0.88, 0.82, 0.68),      # b  Horn (hell)
    belly_dark=(0.44, 0.52, 0.60), # bd Schiefer-Blaugrau (Pachyrhinosaurus): Kragen, Nasenpolster, Lippe
    mouth=(0.78, 0.44, 0.44),
    eye=(0.98, 0.55, 0.12),
)


def rhino_sword(d):
    """Kurzes, seitlich flaches Nashorn-Schwert, das vorn aus dem Nasenpolster wächst."""
    hk = d.head
    sc = hk.scale
    loc = [(1.32, 0, 1.0), (1.62, 0, 1.28), (1.98, 0, 1.46), (2.3, 0, 1.52)]
    pts = [hk.p(p, stretch=False) for p in loc]
    WR.chain(d, "sword", pts[:-1], [0.2 * sc, 0.16 * sc], [0.36 * sc, 0.26 * sc], "b", "Head", roles=("b", "b"))
    a, b = pts[-2], pts[-1]
    dv = vsub(b, a)
    d.add("swordtip", "pyramid", (0.1 * sc, 0.18 * sc, vlen(dv) + 0.08), vlerp(a, b, 0.55), rot_to_dir(dv), "w",
          "Head")


def fur_head(d):
    """Fellohren seitlich am Kragenansatz und Fellbart unter dem Kiefer (WoollyRhino)."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"ear{side}", (0.18, 0.14, 0.3), (0.05, 0.5 * s, 0.85), "g", rot_=roll(-30 * s), stretch=False)
        hk.box(f"eartuft{side}", (0.14, 0.12, 0.1), (0.05, 0.56 * s, 1.02), "gdd", rot_=roll(-30 * s),
               stretch=False)
    hk.box("beard", (1.0, 0.5, 0.26), (0.65, 0, -0.34), "gdd", jaw=True)


def fur_collar(d):
    """Dicker Fellkragen um den Halsansatz hinter dem Nackenschild, mit frostweissen Spitzen."""
    q = along(d, ("neck",), 0.35)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("collar", (0.6, q["w"] * 1.3, q["h"] * 1.25), (0, 0, 0.05), "gd", q["joint"], frame=fr)
    d.box("collartop", (0.5, q["w"] * 0.9, 0.2), (-0.05, 0, q["h"] * 0.68), "g", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"collarside{side}", (0.5, 0.14, q["h"] * 0.9), (0, s * q["w"] * 0.7, 0.1), "g", q["joint"], frame=fr)
        for k, z in enumerate((0.55, 0.0)):
            d.box(f"frost{side}{k}", (0.36, 0.08, 0.16), (-0.02, s * q["w"] * 0.76, z * q["h"]), "gl", q["joint"],
                  frame=fr, lod=LOD_DETAIL if k else LOD_CORE)
    d.box("frosttop", (0.4, q["w"] * 0.6, 0.06), (-0.05, 0, q["h"] * 0.8), "gl", q["joint"], frame=fr)


def frost_tips(d):
    """Reif auf Buckel-Mähne und Rücken (kältefest)."""
    q = along(d, ("body",), 0.8)
    fr = Frame(q["pos"], pitch(q["a"]))
    for k, (x, ln) in enumerate(((-0.35, 0.2), (0.0, 0.28), (0.32, 0.22))):     # auf den Mähnen-Büscheln
        d.box(f"rime{k}", (0.24, q["w"] * 0.3, 0.06), (x, 0, q["h"] / 2 + 0.4 + ln + 0.02), "gl", q["joint"], frame=fr,
              lod=LOD_DETAIL if k == 1 else LOD_CORE)


RECIPE = dict(
    id="Woollyrhinosaurus",
    plan="Ceratopsian",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-2.1, 0.95), (-1.98, 1.2), (-1.8, 1.4),
                 (-1.55, 1.5), (-0.5, 1.6), (0.5, 1.74), (1.25, 1.64),
                 (1.65, 1.35)],
            wh=[(0.1, 0.1), (0.17, 0.17), (0.26, 0.26),
                (1.35, 1.28), (1.5, 1.45), (1.45, 1.48),
                (1.05, 1.05)],
            n_tail=3, n_body=3, n_neck=1),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.82, stripes_on=("body",), scales_on=(), muscles_on=(),
        roles=dict(belly="gdd", belly_line="gd"),
    ),
    head=C(ceratopsian_head, scale=0.95, tilt=-24, jaw_open=6, cheek_horns=False, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=9,
          hip=(-1.15, 0.45, 1.15), shoulder=(0.9, 0.45, 1.22),
          hind=dict(scale=0.78, thick=1.35, thigh=0.85, shin=0.78, meta=0.5, knee=-20, ankle=22, foot="hoof",
                    toes=3),
          front=dict(scale=0.8, thick=1.3, thigh=0.85, shin=0.82, meta=0.5, knee=12, ankle=-10, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(frill, width=2.0, height=1.05, tilt=62, curve=8, rows=3, rim=7, role="bd", inner_role="gl",
          rim_role="gdd", spot_role="gd"),
    ],
    extras=[PR.nose_boss, rhino_sword, PR.frill_hooks, fur_head, WR.fur_skirt, WR.hump, WR.leg_fur, WR.tail_tuft,
            fur_collar, frost_tips, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
