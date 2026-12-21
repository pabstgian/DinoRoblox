"""Nothoruku – Hybrid aus Nothosaurus und Kairuku (Legendär, Stärke: schnellster Schwimmer, Bonus in Wasser-Arenen).
Bauplan Avian (aufrechter Körper, Flossenflügel und Beine vom Kairuku).

Konzept: "Krokodil-Pinguin". Ein aufrecht stehender Riesenpinguin im Frack, aber vorne ragt eine lange, flache
Nothosaurus-Schnauze mit seitlich herausstehenden Fangzähnen aus dem Kopf. Die Flossenflügel enden in breiten
Schwimmhaut-Paddelhänden mit Krallen, die Füsse sind riesige Paddelfüsse. Hinten schleift ein langer, gebänderter
Echsenschwanz mit Hautkamm am Boden – der Pinguin steht wie ein Dreibein auf Füssen und Schwanz.

Eltern-Merkmale:
- Kairuku: aufrechter Tropfen-Körper, schmale steife Flossenflügel seitlich herabhängend, kurze Beine mit
  Schwimmfüssen, Frack-Muster (dunkler Rücken, weisse Brust und Flanken, oranger Ohrfleck, dunkle Kappe).
- Nothosaurus: langer flacher Kopf mit Nadelzahn-Schnauze und nach aussen gespreizten Fangzähnen, Paddelfüsse
  mit Schwimmhaut und Krallen, sehr langer gebänderter Schwanz mit niedrigem Hautkamm, ockerbraune Querbänder.
Hybrid-Eigenheit: Pinguin-Dreibein mit Krokodilschnauze und Echsenschwanz; Paddelhände an den Flossen.
Stärke: schnellster Schwimmer.
Palette: Schieferschwarzer Frack mit weisser Brust, ockerfarbene Schwimmhäute und Schnauzenoberseite,
braune Nothosaurus-Querbänder am Schwanz, oranger Ohrfleck und Auge.
"""
from lib import *
from hybrids._q3_tools import mod, autolod, budget

KAI = mod("Kairuku")
NOTHO = mod("Nothosaurus")


def penguin_face(d):
    """Kairuku-Kopfzeichnung auf dem Nothosaurus-Schädel: oranger Ohrfleck, weisses Kinn, dunkle Kappe,
    ockerfarbene Schnauzenoberseite."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"earpatch{side}", (0.42, 0.04, 0.26), (0.02, s * 0.375, 0.28), "am", stretch=False)
        hk.box(f"earpatch2{side}", (0.18, 0.04, 0.22), (-0.14, s * 0.37, 0.1), "am", stretch=False, lod=LOD_DETAIL)
    hk.box("chin", (0.5, 0.5, 0.06), (0.15, 0, -0.24), "b", jaw=True, stretch=False)
    hk.box("cap", (0.62, 0.52, 0.06), (0.3, 0, 0.56), "gdd", stretch=False)
    hk.box("snoutband", (1.1, 0.34, 0.04), (1.35, 0, 0.345), "gl")


def paddle_hands(d):
    """Nothosaurus-Paddel als Hände an den Flossenspitzen: Handplatte, Schwimmhaut, 4 Fingerstrahlen, Krallen."""
    for side, s in SIDES:
        jn = f"WingTip{side}"
        tip = d.anchors[f"wing_tip_{side}"]
        fr = Frame(vadd(tip, (0.0, s * 0.02, 0.05)), rot_x_to_dir((0.25, s * 0.15, -1.0), (1, 0, 0)))
        L, Wd = 0.7, 0.55
        d.box(f"hand{side}", (L * 0.55, 0.1, Wd * 0.75), (L * 0.15, 0, 0), "g", jn, frame=fr)
        d.box(f"hweb{side}", (L * 0.6, 0.05, Wd), (L * 0.55, 0, 0), "gl", jn, frame=fr)
        for k in range(4):
            z = (-0.5 + k / 3) * Wd * 0.85
            d.box(f"hfing{side}{k}", (L * 0.7, 0.06, 0.06), (L * 0.5, s * 0.02, z), "bd", jn, frame=fr,
                  lod=LOD_DETAIL)
            d.spike(f"hcl{side}{k}", 0.06, 0.13, fr.p((L * 0.86, 0, z)), fr.dir((1, 0, 0)), "w", jn,
                    lod=LOD_CORE if k in (1, 2) else LOD_DETAIL)


def tail_bands(d):
    """Braune Nothosaurus-Querbänder um den Schwanz."""
    for k, u in enumerate((0.2, 0.42, 0.64, 0.86)):
        q = along(d, "tail", u)
        d.box(f"tband{k}", (0.14, q["w"] + 0.04, q["h"] + 0.04), (0, 0, 0), "gd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])))


PAL = palette(
    (0.22, 0.24, 0.28),            # g  Schieferschwarz (Frack-Rücken, Flossen)
    light=(0.84, 0.68, 0.40),      # gl Ocker: Schwimmhäute, Schnauzenband (Nothosaurus)
    dark=(0.46, 0.28, 0.14),       # gd braune Querbänder, Hautkamm
    darker=(0.06, 0.06, 0.08),     # gdd Kappe, Kanten
    belly=(0.97, 0.97, 0.95),      # b  weisse Brust
    belly_dark=(0.80, 0.76, 0.66), # bd Finger-/Zehenstrahlen, Lippen
    mouth=(0.88, 0.46, 0.46),
    teeth=(0.95, 0.93, 0.86),
    eye=(0.98, 0.58, 0.12),        # am orange: Auge, Ohrfleck
)

RECIPE = dict(
    id="Nothoruku",
    plan="Avian",
    base_scale=0.72,
    palette=PAL,
    spine=dict(
        path=dict(
            # langer Echsenschwanz am Boden, Rumpf fast senkrecht (Pinguin), Hals oben leicht nach vorne
            pts=[(-3.3, 0.16), (-2.55, 0.24), (-1.8, 0.36), (-1.12, 0.56), (-0.5, 0.92),
                 (-0.32, 1.6), (-0.16, 2.32), (0.0, 2.96),
                 (0.14, 3.3), (0.26, 3.56)],
            wh=[(0.14, 0.12), (0.24, 0.2), (0.36, 0.3), (0.52, 0.42),
                (1.02, 1.06), (1.04, 1.04), (0.86, 0.84),
                (0.64, 0.62), (0.56, 0.54)],
            n_tail=4, n_body=3, n_neck=2),
        tail_joints=2, belly_from=4, hip_u=0.08, shoulder_u=0.8, stripes_on=(), scales_on=(), muscles_on=(),
    ),
    head=C(marine_head, scale=0.62, snout=1.55, width=1.0, height=0.8, tilt=6, jaw_open=20, eye_size=1.0, bumps=2,
           tooth_len=1.3),
    limbs=[
        C(wings, style="membrane", span=1.45, chord=0.5, sweep=-6, dihedral=-70, wrist=0.5, panels=(2, 2),
          claws=0, bone=0.11, roles=dict(bone="g", edge="gl", membrane="g", membrane2="gd", vein="gdd")),
        C(biped_legs, hip=(-0.3, 0.3, 0.98), stride=(10, -8), scale=0.46, thick=1.05, knee=-30, ankle=40,
          foot="webbed", toes=4, claws=True, foot_len=1.7, toe_spread=1.5),
    ],
    features=[],
    extras=[KAI.tuxedo, penguin_face, NOTHO.fangs, KAI.flipper_white, paddle_hands, NOTHO.tail_crest, tail_bands,
            budget(246), autolod(156)],
)


def build():
    return assemble(RECIPE)
