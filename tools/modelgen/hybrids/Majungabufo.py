"""Majungabufo – Hybrid aus Majungasaurus und Beelzebufo (Episch, Stärke: Giftschleim senkt gegnerischen Angriff).
Bauplan Sprawler (Körper und Sprungbeine vom Beelzebufo).

Konzept: "Dino-Kröte". Ein gedrungener, kugeliger Riesenfrosch ohne Schwanz, der mit gefalteten Sprungbeinen
breit am Boden hockt; aus dem kurzen Nacken ragt aber hoch und steil der kurze, stumpfe Abelisaurier-Schädel
des Majungasaurus mit der Stirnkuppel, rauen Knubbeln und kurzen Zackenzähnen. Unter dem Kiefer bläht sich ein
gelber Frosch-Kehlsack, aus dem Maul tropft grüner Giftschleim. Auf dem Rücken liegen Majunga-Knochenschuppen
zwischen den hellen Krötenleisten.

Eltern-Merkmale:
- Majungasaurus: kurzer hoher stumpfer Schädel (Keil-Nase) mit EINER Stirnkuppel, Knubbelhaut, tief
  liegende Augen unter schwerer Braue, kurze Zackenzähne; Osteoderm-Doppelreihe über Nacken und Schultern,
  dunkle Querstreifen, Terrakotta mit hellen Narbenflecken.
- Beelzebufo: kugeliger breiter Körper ohne Hals und Schwanz, lange zusammengefaltete Sprungbeine mit
  Querbändern und Schwimmhautfüssen, kurze gespreizte Vorderbeine, helle Rückenleisten, Warzen, gelber Kehlsack.
Hybrid-Eigenheit: Theropoden-Kopf hoch aufgerichtet auf einem Froschkörper (Silhouette: niedriger breiter
Klumpen + hoher kurzer Kopf), aufgeblähter Kehlsack, Giftschleim-Tropfen.
Unterschied zu Beelzelania: dort langer Waran mit Schwanz und flachem Froschkopf; hier kurzer Frosch-Klumpen
ohne Schwanz mit hohem Saurierkopf.
Stärke: Giftschleim (senkt gegnerischen Angriff).
Palette: Terrakotta (Majunga) mit olivgrünen Streifen (Frosch), schleimgrüne Leisten und Tropfen, gelber
Bauch und Kehlsack, goldene Augen.
"""
from lib import *
from hybrids._q3_tools import mod, autolod, budget

FROG = mod("Beelzebufo")
MAJ = mod("Majungasaurus")


def throat_sac(d):
    """Aufgeblähter gelber Frosch-Kehlsack unter dem Kiefer + Faltenlinien."""
    hk = d.head
    hk.box("sac", (0.8, 0.66, 0.4), (0.4, 0, -0.32), "b", jaw=True, stretch=False)
    hk.box("sac2", (0.56, 0.54, 0.14), (0.38, 0, -0.56), "b", jaw=True, stretch=False)
    for k in range(2):
        hk.box(f"sacl{k}", (0.06, 0.64, 0.04), (0.26 + 0.26 * k, 0, -0.45), "bd", jaw=True, stretch=False,
               lod=LOD_DETAIL)


def slime(d):
    """Giftschleim: grüne Tropfen-Fäden aus den Maulwinkeln und vom Kinn."""
    hk = d.head
    for side, s in SIDES:
        top = hk.p((0.95, s * 0.3, -0.04))
        d.beam(f"slime{side}", top, vadd(top, (0.02, 0, -0.42)), 0.06, 0.06, "gl", hk.joint)
        d.box(f"slimed{side}", (0.1, 0.1, 0.1), vadd(top, (0.02, 0, -0.46)), "gl", hk.joint)
    tip = hk.p((1.15, 0, -0.2), jaw=True)
    d.beam("slimec", tip, vadd(tip, (0.0, 0, -0.3)), 0.07, 0.07, "gl", hk.jaw_joint)


def back_scutes(d):
    """Majungasaurus-Knochenschuppen als Doppelreihe über Nacken und Rücken (zwischen den Krötenleisten)."""
    for i, (kind, u) in enumerate((("neck", 0.5), ("body", 0.85), ("body", 0.55), ("body", 0.25))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.pyramid(f"oscute{i}{side}", (0.24, 0.16, 0.16), (0, s * q["w"] * 0.12, q["h"] / 2 + 0.1), "gdd",
                      q["joint"], frame=fr)


def stripes(d):
    """Dunkle Majunga-Querstreifen über den Froschrücken."""
    for k, u in enumerate((0.2, 0.5, 0.8)):
        q = along(d, "body", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"mstripe{k}", (0.14, q["w"] + 0.24, q["h"] * 0.5), (0, 0, q["h"] * 0.28), "gd", q["joint"], frame=fr)


PAL = palette(
    (0.74, 0.42, 0.26),            # g  Terrakotta (Majungasaurus)
    light=(0.62, 0.82, 0.30),      # gl Schleimgrün: Krötenleisten, Trommelfell, Giftschleim
    dark=(0.30, 0.34, 0.14),       # gd Olivgrün: Streifen, Flecken, Beinbänder (Beelzebufo)
    darker=(0.22, 0.11, 0.07),     # gdd Knubbel, Knochenschuppen, Kuppelspitze
    belly=(0.96, 0.86, 0.44),      # b  gelber Bauch, Kehlsack, Kuppel
    belly_dark=(0.80, 0.66, 0.34),
    mouth=(0.86, 0.40, 0.42),
    eye=(0.98, 0.78, 0.14),        # am goldene Augen
)

RECIPE = dict(
    id="Majungabufo",
    plan="Sprawler",
    base_scale=1.35,
    palette=PAL,
    spine=dict(
        path=dict(
            # Steiss (Tail1) tief hinten, Kugelrumpf, kurzer dicker Nacken steigt steil zum Kopf
            pts=[(-1.08, 0.5), (-0.7, 0.75), (0.25, 0.92), (0.95, 1.05), (1.3, 1.78)],
            wh=[(1.1, 0.72), (1.85, 1.22), (1.9, 1.14), (1.05, 1.0)],
            n_tail=1, n_body=2, n_neck=1),
        tail_joints=1, belly_from=1, hip_u=0.15, shoulder_u=0.9, stripes_on=(), scales_on=(), muscles_on=(),
    ),
    head=C(abeli_skull, scale=0.82, snout=1.0, height=1.05, width=1.25, tilt=6, jaw_open=18, horns="dome",
           horn_len=1.3, horn_role="b"),
    limbs=[
        C(quad_legs, stride=0,
          hip=(-0.5, 0.84, 0.5), shoulder=(0.85, 0.7, 0.45),
          hind=dict(scale=0.95, thick=1.15, hip_a=72, knee=-138, ankle=156, thigh=1.1, shin=1.1, meta=1.25,
                    foot="webbed", toes=3, claws=True, foot_len=1.5, toe_spread=1.4),
          front=dict(scale=0.42, thick=1.05, hip_a=-12, knee=24, ankle=-10, foot="claw", toes=3, claws=True,
                     dew=False, toe_spread=1.3)),
    ],
    features=[],
    extras=[FROG.round_body, FROG.back_ridges, FROG.leg_bands, back_scutes, stripes, throat_sac, slime,
            budget(246)],
)


def build():
    d = assemble(RECIPE)
    FROG.frog_pose(d)
    autolod(156)(d)
    d.ground()
    return d
