"""Gigantopithecus blacki – Riesenaffe, Pleistozän Südostasiens (ca. 2 Mio. – 300 000 Jahre), aufgerichtet
rund 3 m gross, Verwandter des Orang-Utans. Formmerkmale: Knöchelgang mit sehr langen, dicken Armen bis zum
Boden, mächtiger Schulter-/Nackenbuckel, kurze krumme Beine, rotbraunes langes Zottelfell (Haarsträhnen an
Armen und Flanken), dunkles nacktes Gesicht mit schwerem Überaugenwulst, Scheitelkamm und vorstehendem Maul.
Bauplan Ornithopod (Zweibeiner-Plan; Arme über arms() mit ArmUpperL/R, ArmLowerL/R, Hand an ArmLower)."""
from lib import *

PAL = palette(
    (0.62, 0.30, 0.14),            # g  rotbraunes Fell
    light=(0.78, 0.45, 0.22),      # gl helle Fellspitzen
    dark=(0.42, 0.19, 0.09),       # gd dunkle Fellsträhnen, Scheitelkamm
    darker=(0.20, 0.16, 0.15),     # gdd nackte schwarzgraue Haut (Gesicht, Hände, Füsse)
    belly=(0.52, 0.38, 0.32),      # b  schütter behaarte Brust
    belly_dark=(0.34, 0.27, 0.25), # bd Lippen, Nase, Fingerglieder
    mouth=(0.70, 0.36, 0.38),
    teeth=(0.95, 0.92, 0.82),
    eye=(0.48, 0.28, 0.12),
)


def ape_head(d, scale=0.8, tilt=0.0, jaw_open=8.0):
    """Menschenaffen-Kopf: hoher Schädel mit Scheitelkamm, dicker Überaugenwulst, flaches dunkles Gesicht mit
    nach vorne gerichteten Augen, vorstehendes Maul, breite Nase, Backenbart, kleine Ohren, Eckzähne."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.7, at_offset=(-0.1, 0.0, -0.1),
                 head_pivot=(-0.1, 0.0, 0.2))
    hk.box("cran", (0.8, 0.82, 0.78), (0.08, 0, 0.42), "g")
    hk.box("crest", (0.62, 0.14, 0.26), (-0.02, 0, 0.88), "gd")
    hk.box("crest2", (0.36, 0.1, 0.12), (-0.04, 0, 1.04), "gd", lod=LOD_DETAIL)
    hk.box("browridge", (0.22, 0.86, 0.18), (0.5, 0, 0.64), "gdd")
    hk.box("face", (0.16, 0.68, 0.5), (0.52, 0, 0.32), "gdd")
    hk.box("muzzle", (0.34, 0.58, 0.34), (0.72, 0, 0.17), "gdd")
    hk.box("nose", (0.1, 0.3, 0.16), (0.65, 0, 0.42), "bd")
    hk.box("lipU", (0.08, 0.5, 0.08), (0.9, 0, 0.04), "bd")
    hk.box("roof", (0.62, 0.46, 0.04), (0.6, 0, -0.01), "p")
    for side, s in SIDES:
        # Augen nach vorne (Gesichtsebene), unter dem Wulst
        hk.box(f"sock{side}", (0.05, 0.22, 0.16), (0.6, 0.19 * s, 0.52), "gdd", stretch=False)
        hk.box(f"eye{side}", (0.06, 0.15, 0.11), (0.615, 0.19 * s, 0.52), "am", stretch=False)
        hk.box(f"pup{side}", (0.07, 0.06, 0.08), (0.625, 0.19 * s, 0.52), "k", stretch=False)
        hk.box(f"shine{side}", (0.075, 0.03, 0.03), (0.63, 0.22 * s, 0.55), "w", stretch=False, lod=LOD_DETAIL)
        hk.set_anchor(f"eye_{side}", (0.6, 0.19 * s, 0.52), stretch=False)
        hk.box(f"nos{side}", (0.05, 0.08, 0.07), (0.71, 0.08 * s, 0.38), "k", lod=LOD_DETAIL)
        hk.box(f"ear{side}", (0.14, 0.06, 0.18), (0.02, 0.43 * s, 0.46), "gdd")
        hk.box(f"beard{side}", (0.34, 0.14, 0.46), (0.32, 0.4 * s, 0.24), "g")
        hk.box(f"beardt{side}", (0.2, 0.1, 0.2), (0.3, 0.44 * s, 0.02), "gd", lod=LOD_DETAIL)
        hk.pyramid(f"canU{side}", (0.06, 0.06, 0.14), (0.84, 0.15 * s, -0.04), "w", rot_=flip_down())
        blunt_teeth(hk, f"molU{side}", 0.45, 0.7, 2, 0.19 * s, -0.03, size=0.07)
    hk.box("jaw", (0.78, 0.6, 0.2), (0.48, 0, -0.1), "gdd", jaw=True)
    hk.box("chin", (0.16, 0.52, 0.22), (0.86, 0, -0.1), "bd", jaw=True)
    hk.box("jawbeard", (0.5, 0.62, 0.12), (0.4, 0, -0.24), "g", jaw=True)
    hk.box("jawin", (0.66, 0.46, 0.04), (0.5, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.4, 0.28, 0.05), (0.48, 0, 0.035), "p", jaw=True)
    for side, s in SIDES:
        hk.pyramid(f"canL{side}", (0.06, 0.06, 0.12), (0.8, 0.13 * s, 0.06), "w", jaw=True)
    hk.box("throat", (0.5, 0.6, 0.34), (-0.1, 0, -0.14), "g", j=hk.parent, stretch=False)
    hk.set_anchor("skull_top", (0.0, 0, 1.0), stretch=False)
    return hk


def ape_body(d):
    """Mächtiger Schulterbuckel, Fellsträhnen an Armen/Flanken, dunkle Brust, Knöchelfäuste, flache Füsse."""
    q = along(d, ("body",), 0.85)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("hump", (0.9, q["w"] * 0.8, 0.45), (-0.05, 0, q["h"] / 2 + 0.12), "g", q["joint"], frame=fr)
    d.box("humptop", (0.7, q["w"] * 0.5, 0.1), (-0.05, 0, q["h"] / 2 + 0.38), "gd", q["joint"], frame=fr)
    d.box("chest", (0.8, q["w"] * 0.7, 0.1), (0.1, 0, -q["h"] / 2 - 0.02), "gdd", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"delt{side}", (0.75, 0.3, 0.7), (0.05, s * (q["w"] / 2 + 0.08), 0.05), "g", q["joint"], frame=fr)
    # Rückenmähne: lange Fellbüschel entlang der Wirbelsäule
    for i, u in enumerate((0.1, 0.35, 0.6)):
        qb = along(d, ("body",), u)
        fb = Frame(qb["pos"], pitch(qb["a"]))
        d.box(f"mane{i}", (0.5, qb["w"] * 0.45, 0.16), (-0.1, 0, qb["h"] / 2 + 0.06), "gl" if i % 2 else "gd",
              qb["joint"], frame=fb, rot=pitch(-15))
    hk = d.head
    hk.box("toptuft", (0.3, 0.5, 0.14), (-0.25, 0, 0.84), "gl", stretch=False)
    # Fellzotteln an den Flanken (hängen nach unten)
    for i, u in enumerate((0.2, 0.5)):
        qb = along(d, ("body",), u)
        fb = Frame(qb["pos"], pitch(qb["a"]))
        for side, s in SIDES:
            d.box(f"shag{side}{i}", (0.42, 0.1, qb["h"] * 0.75), (0.0, s * (qb["w"] / 2 + 0.03), -qb["h"] * 0.2),
                  "gd" if i else "gl", qb["joint"], frame=fb, rot=pitch(-30 - 10 * i))
    # lange Haarsträhnen an Ober- und Unterarm
    for side, s in SIDES:
        S = d.joints[f"ArmUpper{side}"].pivot
        E = d.anchors[f"elbow_{side}"]
        W = d.anchors[f"hand_{side}"]
        for k in range(3):
            t = (k + 0.5) / 3
            p = vlerp(S, E, t)
            d.box(f"uhair{side}{k}", (0.12, 0.42, 0.5), vadd(p, (-0.24, 0, -0.08)), "gd" if k % 2 else "g",
                  f"ArmUpper{side}", rot=pitch(-20))
            p2 = vlerp(E, W, t * 0.8)
            d.box(f"fhair{side}{k}", (0.1, 0.36, 0.42), vadd(p2, (-0.22, 0, -0.06)), "g" if k % 2 else "gd",
                  f"ArmLower{side}", rot=pitch(-15), lod=LOD_DETAIL if k == 1 else LOD_CORE)
        # Knöchelfaust: dunkle Fingerglieder auf dem Boden
        d.box(f"fist{side}", (0.36, 0.42, 0.26), vadd(W, (0.12, 0, -0.08)), "gdd", f"ArmLower{side}")
        for k in range(3):
            d.box(f"knuck{side}{k}", (0.12, 0.11, 0.12), vadd(W, (0.3, (-0.13 + 0.13 * k), -0.14)), "bd",
                  f"ArmLower{side}")
        hip = d.anchors[f"hip_{side}"]
        d.box(f"thighfur{side}", (0.6, 0.5, 0.6), vadd(hip, (-0.05, s * 0.05, -0.25)), "g", f"LegUpper{side}")
    for p in d.parts:
        if p.name.startswith("toe") or p.name.startswith("foot") or p.name.startswith("hand"):
            p.role = "gdd"


RECIPE = dict(
    id="Gigantopithecus",
    plan="Ornithopod",
    # aufgerichtet ~3 m, im Knöchelgang breit und massig
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=1, n_body=3, n_neck=1, tail_len=0.3, body_len=1.5, neck_len=0.4, hip_x=-0.4,
                        back_z=2.15, body_rise=1.35, body_curve=0.9, body_arch=0.1, body_w=1.75, body_h=1.5,
                        tail_base=0.55, tail_end=0.45, tail_lift=-0.25, tail_bend=1.0, neck_angle=20, neck_bend=0,
                        neck_w=0.95, neck_end=0.9),
        tail_joints=1, belly_from=1, hip_u=0.12, shoulder_u=0.8,
        stripes_on=("body",), scales_on=(), muscles_on=("body",), stripe_pos=(-0.25, 0.15),
    ),
    head=C(ape_head, scale=0.95, tilt=8, jaw_open=8),
    limbs=[
        C(biped_legs, stride=(30, 8), scale=0.95, thick=1.45, thigh=0.95, shin=0.95, meta=0.5, knee=-50, ankle=60,
          foot="claw", toes=4, dew=True, foot_len=1.2, toe_spread=1.3),
        C(arms, style="long", length=2.58, thick=2.0, claws=0, upper_a=-72, lower_a=-98, hand_a=95),
    ],
    features=[],
    extras=[ape_body],
)


def build():
    return assemble(RECIPE)
