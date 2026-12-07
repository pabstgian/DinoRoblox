"""Sarcorex = Sarcosuchus + Tyrannosaurus rex ("Schubkarren-Kroko"). Bauplan Sprawler.

Konzept: Krokodil-Körper, der hinten auf zwei hohen, dicken Rex-Säulenbeinen steht und vorne nur auf den
winzigen Zwei-Finger-Ärmchen des Rex. Dadurch kippt der ganze Körper nach vorne: hohe Hüfte, die Brust schleift
fast am Boden, der riesige Kroko-Rex-Kopf liegt tief vor den Ärmchen, der schwere Schwanz hängt hinten ab.

Eltern-Merkmale:
- Sarcosuchus: sehr lange Schnauze mit rundem Knubbel (Bulla) und gespreizten Hakenzähnen vorne, vier Reihen
  Rückenschilde von Nacken bis Schwanz, langer hoher Ruderschwanz, flacher breiter Kroko-Rumpf.
- T. rex: tyrant_skull hinten (tiefer Kasten mit Wangenflügeln, Augenhöcker, Augen nach vorn, Bananenzähne),
  Säulenbeine mit Keil-Muskel und Afterkralle, Winzig-Ärmchen mit 2 Krallen, Flanken-Muskelbänder.
Hybrid-Eigenheit: Schubkarren-Haltung (Hüfte hoch, Brust unten), die Rex-Ärmchen tragen als Vorderbeine.
Stärke "Biss verlangsamt": Haken-Fangzähne an der Bulla, die über den Kiefer hinausragen.
Palette: Schlamm-Oliv mit rostroten Schilden, gelbgrünes Auge.
"""
from lib import *

PAL = palette(
    (0.38, 0.42, 0.24),            # g  Schlamm-Oliv
    light=(0.58, 0.60, 0.34),      # gl Muskelbänder, Bulla
    dark=(0.70, 0.36, 0.14),       # gd Rost: Schilde aussen, Streifen
    darker=(0.17, 0.15, 0.09),     # gdd Schilde innen, Hornbasis
    belly=(0.93, 0.84, 0.56),
    belly_dark=(0.74, 0.64, 0.40),
    mouth=(0.84, 0.40, 0.40),
    eye=(0.80, 0.95, 0.18),
)


def osteoderms(d, n=7, size=0.36):
    """Vier Reihen Rückenschilde (Sarcosuchus): innen dunkel mit Kiel, aussen rost, von Nacken bis Schwanz."""
    for i in range(n):
        q = along(d, ("neck", "body", "tail"), 0.06 + 0.9 * i / (n - 1))
        w, h, a, j = q["w"], q["h"], q["a"], q["joint"]
        sz = size * (0.45 + 0.55 * min(1.0, w / 0.9))
        for o, role in ((0.16, "gdd"), (0.38, "gd")):
            for sd, s in SIDES:
                pos = vadd(q["pos"], R(a, (0, s * o * w, h / 2 + 0.04)))
                d.add(f"osd{i}{int(o * 100)}{sd}", "box", (sz * 1.15, sz * 0.85, 0.12), pos,
                      rot(pitch(a), roll(-s * 18 * (o > 0.3))), role, j)
                if o < 0.3:
                    d.add(f"oskeel{i}{sd}", "pyramid", (sz * 0.7, sz * 0.5, sz * 0.5),
                          vadd(pos, R(a, (0, 0, 0.06 + sz * 0.25))), pitch(a), "gd", j, lod=LOD_DETAIL)


def bulla(d):
    """Sarcosuchus-Bulla vorne an der langen Rex-Schnauze + gespreizte Haken-Fangzähne (verlangsamender Biss)."""
    hk = d.head
    hk.box("bulla", (0.36, 0.66, 0.34), (1.7, 0, 0.5), "gl")
    hk.box("bullatop", (0.22, 0.4, 0.08), (1.7, 0, 0.7), "gd", lod=LOD_DETAIL)
    hk.box("bullaj", (0.32, 0.62, 0.14), (1.66, 0, -0.32), "g", jaw=True)
    for sd, s in SIDES:
        hk.box(f"bullas{sd}", (0.3, 0.12, 0.3), (1.7, s * 0.38, 0.28), "gl")
        hk.box(f"bullan{sd}", (0.07, 0.07, 0.08), (1.82, s * 0.14, 0.66), "k", lod=LOD_DETAIL)
        tooth(hk, f"hook{sd}", 1.72, s * 0.42, 0.12, 0.42, 0.065, True, 18)
        tooth(hk, f"hookj{sd}", 1.58, s * 0.38, -0.22, 0.34, 0.06, False, -12, jaw=True)
    # flache Kroko-Oberseite der langen Schnauze mit Schuppenrillen
    for k, x in enumerate((1.0, 1.3)):
        hk.box(f"sgroove{k}", (0.08, 0.5, 0.04), (x, 0, 0.66 - 0.1 * k), "gdd", lod=LOD_DETAIL)


def rex_arm_legs(d, thick=1.7):
    """Rex-Ärmchen als Vorderbeine: kurzer Oberarm, Unterarm, Hand mit 2 grossen Krallen am Boden.
    Gelenke FrontUpper/FrontLower/FrontFoot. Die Hand reicht genau bis zur Bodenhöhe der Hinterfüsse."""
    ground = min(c[2] for p in d.parts if p.joint in ("FootL", "FootR") for c in p.corners())
    q = d.spine.at_x(d.anchors["shoulder"][0])
    T = thick
    for sd, s in SIDES:
        S = (q["pos"][0] - 0.05, s * 0.5 * q["w"], q["pos"][2] - 0.22 * q["h"])
        W = (S[0] + 0.32, s * (0.5 * q["w"] + 0.2), ground + 0.12)
        E = (S[0] - 0.14, s * (0.5 * q["w"] + 0.16), S[2] + (W[2] - S[2]) * 0.5)
        uj, lj, fj = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(uj, "Body", S)
        d.beam(f"rau{sd}", S, E, 0.2 * T, 0.22 * T, "g", uj, extend=0.1)
        d.box(f"raum{sd}", (0.18 * T, 0.06, 0.16 * T), vadd(vlerp(S, E, 0.45), (0, s * 0.11 * T, 0)), "gl", uj)
        d.joint(lj, uj, E)
        d.beam(f"ral{sd}", E, W, 0.17 * T, 0.18 * T, "g", lj, extend=0.08)
        d.box(f"rael{sd}", (0.16 * T, 0.2 * T, 0.16 * T), E, "gd", lj, lod=LOD_DETAIL)
        d.joint(fj, lj, W)
        d.box(f"rah{sd}", (0.24 * T, 0.2 * T, 0.12 * T), vadd(W, (0.06, 0, -0.06)), "gd", fj)
        for f, dy in enumerate((-0.05, 0.05)):
            d.box(f"rafin{sd}{f}", (0.16 * T, 0.05 * T, 0.06 * T), vadd(W, (0.22 * T, dy * T, -0.08)), "gd", fj)
            d.add(f"racl{sd}{f}", "pyramid", (0.06 * T, 0.05 * T, 0.2 * T),
                  vadd(W, (0.38 * T, dy * T, -0.1)), rot_to_dir((1, 0, -0.25)), "w", fj)


def rex_flank(d):
    """Rex-Muskelbänder an Flanke und Schwanzwurzel + Kehlsack-Band am Hals."""
    for side, s in SIDES:
        for k, (kind, u, ln) in enumerate((("body", 0.5, 1.9), ("tail", 0.85, 1.4))):
            q = along(d, kind, u)
            d.box(f"flank{side}{k}", (ln, 0.04, 0.12), (0, s * (q["w"] / 2 + 0.02), -q["h"] * 0.12), "gl",
                  q["joint"], frame=Frame(q["pos"], pitch(q["a"])))
        H, K = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"]
        d.beam(f"thighs{side}", vadd(vlerp(H, K, 0.2), (0.12, s * 0.4, 0)), vadd(vlerp(H, K, 0.7), (0.14, s * 0.36, 0)),
               0.05, 0.12, "gd", f"LegUpper{side}", lod=LOD_DETAIL)


RECIPE = dict(
    id="Sarcorex", plan="Sprawler", base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=4.3, body_len=2.7, neck_len=0.5, hip_x=-0.9,
                        back_z=2.6, body_rise=-1.45, body_curve=1.0, body_w=1.45, body_h=1.05, tail_base=1.02,
                        tail_end=0.2, tail_lift=-2.2, tail_bend=0.7, tail_flat=1.3, neck_angle=-24,
                        neck_w=1.02, neck_end=0.95),
        tail_joints=3, belly_from=3, hip_u=0.1, shoulder_u=0.86, stripes_on=("tail",), scales_on=(),
        muscles_on=("body",), top_stripe=False,
    ),
    head=C(tyrant_skull, scale=1.12, snout=1.7, width=1.0, height=1.05, tilt=-6, jaw_open=16, tooth_len=1.05,
           look=22),
    limbs=[
        C(biped_legs, style="pillar", stride=(8, -4), scale=1.3, thick=1.0, knee=-30, ankle=40, foot="claw", toes=3,
          dew=True, foot_len=1.1),
    ],
    features=[
        C(osteoderms, n=6, size=0.38),
    ],
    extras=[bulla, rex_arm_legs, rex_flank],
)


def build():
    return assemble(RECIPE)
