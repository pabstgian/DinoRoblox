"""Megatherium americanum – Riesenfaultier (Pliozän bis Pleistozän, ca. 5 Mio. bis 12 000 Jahre, Südamerika).

Formmerkmale (Silhouette sofort lesbar):
- aufgerichtet wie ein Bär auf den Hinterbeinen, dicker Schwanz als drittes Standbein (Stativ-Pose)
- birnenförmiger Rumpf: breite, schwere Hüfte und Bauch, schmalere Schultern
- lange, kräftige Arme mit je drei riesigen, gebogenen Sichel-Krallen (das Erkennungszeichen)
- kleiner, stumpfer Kopf auf kurzem Hals: tiefe Schnauze, Greif-Oberlippe, sehr tiefer Unterkiefer,
  dunkle Augenmaske, kleine runde Ohren
- dickes graubraunes Zottelfell: Fellfransen an Hüfte, Armen und Rücken, heller Bauch
- kurze, stämmige Hinterbeine mit grossen Krallenfüssen
Unterscheidung: einziges aufrecht stehendes Tier im Eiszeit-Portal; Chalicotherium hat ebenfalls Krallen, steht
aber auf allen vieren (Knöchelgang) und hat einen Pferdekopf.
Bauplan Ornithopod (Pflanzenfresser auf zwei Beinen, Arme über arms(): ArmUpperL/R, ArmLowerL/R).
"""
from lib import *


PAL = palette(
    (0.47, 0.39, 0.31),          # g  graubraunes Fell
    light=(0.63, 0.55, 0.45),    # gl helle Fellspitzen
    dark=(0.31, 0.25, 0.19),     # gd dunkles Zottelfell
    darker=(0.18, 0.14, 0.11),   # gdd Augenmaske, Nase, Fellenden
    belly=(0.78, 0.72, 0.61),    # b  heller Bauch
    belly_dark=(0.60, 0.53, 0.44),
    mouth=(0.78, 0.46, 0.46),
    teeth=(0.93, 0.89, 0.80),    # w  Krallen (elfenbein)
    eye=(0.48, 0.30, 0.14),
)


def sloth_head(d, scale=1.0, tilt=-10.0, jaw_open=8.0):
    """Kleiner, stumpfer Faultierkopf mit tiefem Unterkiefer und Greiflippe."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, at_offset=(0.0, 0.0, -0.1),
                 head_pivot=(-0.05, 0.0, 0.12))
    hk.box("cran", (0.62, 0.58, 0.52), (0.15, 0, 0.32), "g")
    hk.box("crantop", (0.5, 0.42, 0.08), (0.12, 0, 0.6), "gl")
    hk.box("snout", (0.6, 0.46, 0.4), (0.68, 0, 0.22), "g")
    hk.box("nose", (0.12, 0.36, 0.26), (1.0, 0, 0.26), "gdd")
    hk.box("lipup", (0.2, 0.38, 0.14), (0.98, 0, 0.04), "bd")          # Greif-Oberlippe
    hk.box("roof", (0.7, 0.36, 0.05), (0.55, 0, -0.01), "p")
    for side, s in SIDES:
        hk.box(f"mask{side}", (0.36, 0.05, 0.2), (0.42, 0.3 * s, 0.38), "gdd")
        eye(hk, side, s, 0.42, 0.4, 0.325, size=0.55)
        hk.box(f"ear{side}", (0.12, 0.1, 0.16), (-0.04, 0.3 * s, 0.56), "gd")
        hk.box(f"earin{side}", (0.05, 0.04, 0.09), (0.0, 0.33 * s, 0.56), "p", lod=LOD_DETAIL)
        hk.box(f"nos{side}", (0.06, 0.06, 0.07), (1.06, 0.1 * s, 0.3), "k")
        hk.box(f"cheekfur{side}", (0.4, 0.06, 0.28), (0.05, 0.31 * s, 0.14), "gd")
    # sehr tiefer Unterkiefer (typisch Megatherium)
    hk.box("jaw", (0.88, 0.44, 0.22), (0.48, 0, -0.1), "g", jaw=True)
    hk.box("jawdeep", (0.4, 0.4, 0.22), (0.4, 0, -0.3), "gd", jaw=True)
    hk.box("jawbot", (0.3, 0.3, 0.05), (0.4, 0, -0.42), "b", jaw=True)
    hk.box("jawin", (0.7, 0.34, 0.04), (0.48, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.55, 0.2, 0.05), (0.55, 0, 0.035), "p", jaw=True)
    hk.box("jlipf", (0.1, 0.34, 0.08), (0.88, 0, -0.02), "bd", jaw=True)
    for side, s in SIDES:
        for k in range(2):
            hk.box(f"molar{side}{k}", (0.07, 0.04, 0.06), (0.35 + 0.16 * k, 0.15 * s, 0.05), "w", jaw=True,
                   lod=LOD_DETAIL, uniform=True)
    hk.box("throat", (0.45, 0.5, 0.34), (-0.1, 0, -0.14), "b", j=hk.parent)
    hk.set_anchor("skull_top", (0.12, 0, 0.64))
    return hk


def pear_body(d):
    """Birnenform: breite Hüftpolster und Bauch, heller Bauchfell-Schild vorne, Fellfransen an der Hüfte."""
    bodies = d.spine.of("body")
    sg = bodies[0]
    for side, s in SIDES:
        d.box(f"haunch{side}", (sg.L * 0.9, 0.3, sg.h * 0.9), (0.05, s * (sg.w / 2 + 0.1), -0.05), "g", sg.joint,
              frame=sg.frame)
        d.box(f"haunchst{side}", (sg.L * 0.5, 0.05, sg.h * 0.5), (0.1, s * (sg.w / 2 + 0.26), 0.1), "gd", sg.joint,
              frame=sg.frame)
    for sg in bodies[:2]:
        d.box(f"belly{sg.idx}", (sg.L * 0.9, sg.w * 0.7, 0.2), (0, 0, -sg.h / 2 - 0.05), "b", sg.joint, frame=sg.frame)
        for k in range(2):
            d.box(f"bline{sg.idx}{k}", (0.05, sg.w * 0.72, 0.04), (-sg.L * 0.2 + k * sg.L * 0.4, 0, -sg.h / 2 - 0.15),
                  "bd", sg.joint, frame=sg.frame, lod=LOD_DETAIL)
    # Zottelfell: Fransen am Rücken (Rückseite des aufrechten Rumpfs) und an der Hüfte
    lens = (0.3, 0.42, 0.34)
    for sg in bodies:
        for side, s in SIDES:
            for k in range(2):
                ln = lens[(k + sg.idx) % 3]
                d.box(f"fur{sg.idx}{side}{k}", (sg.L * 0.42, 0.06, ln),
                      (-sg.L * 0.2 + k * sg.L * 0.42, s * (sg.w / 2 + 0.02), sg.h * 0.3), "gd", sg.joint,
                      frame=sg.frame, lod=LOD_DETAIL if k else LOD_CORE)
        d.box(f"backfur{sg.idx}", (sg.L * 0.9, sg.w * 0.6, 0.12), (0, 0, sg.h / 2 + 0.08), "gd", sg.joint,
              frame=sg.frame)
    for side, s in SIDES:
        d.box(f"hipfr{side}", (0.55, 0.42, 0.3), vadd(d.anchors[f"hip_{side}"], (-0.15, s * 0.05, -0.3)), "gdd",
              f"LegUpper{side}")


def arm_fur(d):
    """Dicker Fellmantel an den Oberarmen und Fransen an den Unterarmen."""
    for side, s in SIDES:
        S = d.joints[f"ArmUpper{side}"].pivot
        E = d.anchors[f"elbow_{side}"]
        W = d.anchors[f"hand_{side}"]
        d.beam(f"ufur{side}", S, E, 0.5, 0.52, "gd", f"ArmUpper{side}", extend=-0.1)
        d.beam(f"lfur{side}", vlerp(E, W, 0.1), vlerp(E, W, 0.75), 0.42, 0.42, "g", f"ArmLower{side}")
        d.box(f"wrist{side}", (0.3, 0.42, 0.3), W, "gdd", f"ArmLower{side}")
        d.box(f"shoulder{side}", (0.5, 0.3, 0.5), vadd(S, (0, s * 0.08, 0.05)), "g", f"ArmUpper{side}")


def ruff(d):
    """Heller Brust-Latz unter dem Hals, Schulter-Fellbuckel, Haarschopf auf dem Kopf, Fellbüschel an den Knien."""
    q = along(d, ("body",), 0.92)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("chest", (0.7, q["w"] * 0.7, 0.22), (-0.1, 0, -q["h"] / 2 - 0.06), "gl", q["joint"], frame=fr)
    d.box("chest2", (0.4, q["w"] * 0.5, 0.14), (-0.45, 0, -q["h"] / 2 - 0.12), "gl", q["joint"], frame=fr)
    d.box("nape", (0.8, q["w"] * 0.8, 0.3), (0.0, 0, q["h"] / 2 + 0.1), "gd", q["joint"], frame=fr)
    d.box("nape2", (0.4, q["w"] * 0.4, 0.1), (0.1, 0, q["h"] / 2 + 0.28), "gdd", q["joint"], frame=fr)
    hk = d.head
    hk.box("tuft", (0.3, 0.3, 0.12), (0.0, 0, 0.68), "gd")
    hk.box("tuft2", (0.18, 0.22, 0.08), (-0.08, 0, 0.77), "gdd", lod=LOD_DETAIL)
    for side, s in SIDES:
        K = d.anchors[f"knee_{side}"]
        d.box(f"kfur{side}", (0.45, 0.5, 0.25), vadd(K, (-0.08, 0, 0.0)), "gd", f"LegLower{side}")
        d.box(f"kfur2{side}", (0.3, 0.44, 0.2), vadd(K, (-0.22, 0, -0.18)), "gdd", f"LegLower{side}",
              lod=LOD_DETAIL)
        # Krallen-Scheiden: dunkle Basis je Kralle, lässt die Sicheln dicker wirken
        for f in range(3):
            pn = f"fin{side}{f}"
            cl = next(p for p in d.parts if p.name == pn)
            d.box(f"csh{side}{f}", (0.14, 0.12, 0.14), vlerp(cl.pos, d.anchors[f"hand_{side}"], 0.55), "gdd",
                  f"ArmLower{side}")


def tail_tripod(d):
    """Dicker Stützschwanz: helle Unterseite, dunkle Fellkante oben."""
    for sg in d.spine.of("tail"):
        d.box(f"tfur{sg.idx}", (sg.L * 0.9, sg.w + 0.08, sg.h * 0.4), (0, 0, sg.h * 0.25), "gd", sg.joint,
              frame=sg.frame)


RECIPE = dict(
    id="Megatherium",
    plan="Ornithopod",
    base_scale=1.05,             # aufgerichtet etwa Rex-hoch (ca. 3,5-4 m), 6 m lang
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-2.05, 0.2), (-1.62, 0.3), (-1.2, 0.48), (-0.8, 0.8),        # Stützschwanz liegt am Boden
                 (-0.45, 1.25), (-0.12, 2.05), (0.15, 2.78), (0.36, 3.35),     # aufrechter Birnen-Rumpf
                 (0.62, 3.72)],                                              # kurzer Hals
            wh=[(0.22, 0.2), (0.36, 0.32), (0.52, 0.48), (0.72, 0.68),
                (1.75, 1.7), (1.6, 1.5), (1.25, 1.15),
                (0.72, 0.72)],
            n_tail=4, n_body=3, n_neck=1),
        tail_joints=3, belly_from=99, hip_u=0.1, shoulder_u=0.84, stripes_on=("body",), scales_on=(),
        muscles_on=(), stripe_pos=(-0.25, 0.22),
    ),
    head=C(sloth_head, scale=1.15, tilt=-8, jaw_open=8),
    limbs=[
        C(biped_legs, hip=(-0.35, 0.62, 1.15), stride=(14, -6), scale=0.95, thick=1.55, thigh=0.75, shin=0.7,
          meta=0.45, knee=-35, ankle=45, foot="claw", toes=3, dew=False, foot_len=1.25, toe_spread=1.3),
        C(arms, shoulder=(0.3, 0.62, 2.95), style="long", length=2.4, thick=1.9, claws=3, claw_len=2.4,
          upper_a=-62, lower_a=-28, hand_a=-35),
    ],
    features=[],
    extras=[pear_body, arm_fur, ruff, tail_tripod],
)


def build():
    return assemble(RECIPE)
