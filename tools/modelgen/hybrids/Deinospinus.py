"""Deinospinus – Hybrid aus Deinosuchus und Spinosaurus (Stärke: Bonus gegen Wasser-Dinos). Bauplan Sprawler.

Konzept: Hochgang-Krokodil: langer, schwerer Alligator-Körper mit vier Rückenschild-Reihen, aber die Vorderbeine
sind lange Spinosaurus-Arme mit Daumenkralle, auf denen er die Schultern hoch stemmt. Dadurch steigt der Rücken
nach vorne an und das grosse Spinosaurus-Segel thront über den Schultern. Vorne der breite Alligatorkopf mit
Augen oben und einer aufgebogenen Spinosaurus-Rosette an der Schnauzenspitze; hinten ein hoher Ruderschwanz.

Eltern-Merkmale:
- Deinosuchus: breiter Alligator-Schädel mit Augenhöckern oben und ausladenden Kieferwinkeln, wuchtiger
  langer Körper, Rückenschilde in vier Reihen (dunkel/sand), Spreiz-Hinterbeine.
- Spinosaurus: grosses Bogensegel (Haut + Dornen), Rosette mit Fangzähnen an der Schnauzenspitze, Stirnkamm,
  riesige Daumenkrallen, hoher Paddelschwanz.
Hybrid-Eigenheit: neue Haltung: hinten Krokodil-Spreizbeine, vorne lange aufrechte Arm-Beine mit
Daumenkralle (Hochgang), das Segel sitzt über den hochgestemmten Schultern.
Eigene Palette: Sumpf-Schwarzgrün mit blutrot/ocker gestreiftem Segel und sandfarbenen Schilden.
"""
from lib import *
from lib.core import mmul


def croc_legs(d, hind_x, front_x, thick=1.25):
    """Hinten: Spreizbeine (Deinosuchus): Oberschenkel waagrecht nach aussen, Unterschenkel nach unten.
    Vorne (Hybrid): lange, fast senkrechte Spinosaurus-Arme als Beine mit grosser Daumenkralle.
    Gelenke LegUpper/LegLower/Foot (hinten) und FrontUpper/FrontLower/FrontFoot (vorne)."""
    q = d.spine.at_x(hind_x)
    for sd, s in SIDES:
        th = thick
        H = (hind_x, s * (q["w"] / 2 - 0.12), q["pos"][2] - 0.12)
        K = (hind_x - 0.15, s * (q["w"] / 2 + 0.55), H[2] - 0.12)
        A = (K[0] + 0.12, s * (K[1] * s - 0.05), K[2] - 0.62)
        d.joint(f"LegUpper{sd}", "Body", H)
        d.beam(f"hup{sd}", H, K, 0.48 * th, 0.42 * th, "g", f"LegUpper{sd}", extend=0.1)
        d.box(f"hmusc{sd}", (0.42 * th, 0.3 * th, 0.2 * th), vadd(vlerp(H, K, 0.4), (0.0, 0.0, 0.2 * th)), "gd",
              f"LegUpper{sd}")
        d.joint(f"LegLower{sd}", f"LegUpper{sd}", K)
        d.box(f"hknee{sd}", (0.3 * th, 0.3 * th, 0.3 * th), K, "gdd", f"LegLower{sd}")
        d.beam(f"hlow{sd}", K, A, 0.34 * th, 0.3 * th, "g", f"LegLower{sd}", extend=0.1, up=(1, 0, 0))
        d.joint(f"Foot{sd}", f"LegLower{sd}", A)
        d.box(f"hfoot{sd}", (0.5 * th, 0.52 * th, 0.12 * th), vadd(A, (0.14 * th, 0, -0.04)), "gdd", f"Foot{sd}")
        for t in range(3):
            dy = (-0.17 + 0.17 * t) * th
            d.box(f"htoe{sd}{t}", (0.22 * th, 0.1 * th, 0.09 * th), vadd(A, (0.45 * th, dy, -0.05)), "gdd", f"Foot{sd}")
            d.box(f"hclaw{sd}{t}", (0.1 * th, 0.07 * th, 0.07 * th), vadd(A, (0.6 * th, dy, -0.06)), "w", f"Foot{sd}",
                  lod=LOD_CORE if t == 1 else LOD_DETAIL)
    # Vorderbeine: lange Arm-Säulen unter den Schultern
    q = d.spine.at_x(front_x)
    for sd, s in SIDES:
        th = thick
        S = (front_x, s * (q["w"] / 2 - 0.05), q["pos"][2] - 0.1)
        E = (front_x - 0.25, s * (q["w"] / 2 + 0.25), S[2] - 1.05)
        W = (front_x + 0.05, s * (q["w"] / 2 + 0.2), E[2] - 1.0)
        uj, lj, fj = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(uj, "Body", S)
        d.beam(f"fup{sd}", S, E, 0.44 * th, 0.4 * th, "g", uj, extend=0.12)
        d.box(f"fmusc{sd}", (0.36 * th, 0.06, 0.5 * th), vadd(vlerp(S, E, 0.4), (0, s * 0.2 * th, 0)), "gd", uj)
        d.joint(lj, uj, E)
        d.box(f"felb{sd}", (0.3 * th, 0.32 * th, 0.3 * th), E, "gdd", lj)
        d.beam(f"flow{sd}", E, W, 0.34 * th, 0.32 * th, "g", lj, extend=0.1, up=(1, 0, 0))
        d.joint(fj, lj, W)
        d.box(f"ffoot{sd}", (0.46 * th, 0.42 * th, 0.14 * th), vadd(W, (0.12 * th, 0, -0.05)), "gdd", fj)
        for t in range(2):
            dy = (-0.06 + 0.12 * t) * th
            d.box(f"ftoe{sd}{t}", (0.2 * th, 0.1 * th, 0.09 * th), vadd(W, (0.4 * th, dy, -0.06)), "gdd", fj)
        # Spinosaurus-Daumenkralle: gross, nach vorne-oben gebogen
        curved_horn(d, f"thumb{sd}", vadd(W, (0.2 * th, -s * 0.12 * th, 0.02)), (1.0, -s * 0.25, 0.35), 0.75, 0.15,
                    segs=2, curve=-38, bend_axis=(0, -1, 0), role="w", tip_role="w", j=fj, collar=False)


def scutes4(d, n=8, size=0.42):
    """Vier Reihen erhabener Rückenschilde (Deinosuchus): innen dunkel mit Kiel, aussen sandfarben."""
    for i in range(n):
        q = along(d, ("body", "tail"), 0.3 + 0.66 * i / (n - 1))
        w, h, a, j = q["w"], q["h"], q["a"], q["joint"]
        sz = size * (0.45 + 0.55 * min(1.0, w / 0.9))
        for o, role in ((0.2, "gdd"), (0.4, "b")):
            for sd, s in SIDES:
                pos = vadd(q["pos"], R(a, (0, s * o * w, h / 2 + 0.05)))
                d.add(f"osd{i}{int(o * 100)}{sd}", "box", (sz * 1.15, sz * 0.85, 0.12), pos, pitch(a), role, j,
                      LOD_CORE if (o < 0.3 or i % 2 == 0) else LOD_DETAIL)
                if o < 0.3:
                    d.add(f"oskeel{i}{sd}", "pyramid", (sz * 0.7, sz * 0.55, sz * 0.5),
                          vadd(pos, R(a, (0, 0, 0.06 + sz * 0.25))), pitch(a), "b", j, lod=LOD_DETAIL)


def gator_rosette(d):
    """Alligator-Kieferwinkel und Augenhöcker (Deinosuchus) + aufgebogene Spinosaurus-Rosette mit Fangzähnen
    an der Schnauzenspitze und Stirnkamm."""
    hk = d.head
    for sd, s in SIDES:
        hk.box(f"jowl{sd}", (0.62, 0.16, 0.34), (0.12, s * 0.42, 0.18), "g", stretch=False)
        hk.box(f"jowlj{sd}", (0.6, 0.14, 0.2), (0.2, s * 0.38, -0.1), "g", jaw=True, stretch=False)
        hk.pyramid(f"boss{sd}", (0.16, 0.16, 0.14), (0.3, s * 0.2, 0.68), "gdd", stretch=False)
        hk.pyramid(f"rfang{sd}", (0.08, 0.08, 0.3), (2.2, s * 0.32, -0.12), "w", rot_=mmul(pitch(6), flip_down()))
        hk.pyramid(f"rfangj{sd}", (0.07, 0.07, 0.24), (2.12, s * 0.3, 0.1), "w", jaw=True)
    hk.box("rosette", (0.36, 0.78, 0.3), (2.22, 0, 0.16), "g", rot_=pitch(10))
    hk.box("rosettew", (0.3, 0.7, 0.12), (2.22, 0, 0.36), "g", shape="wedge", rot_=WEDGE_BACK)
    hk.box("lrosette", (0.32, 0.72, 0.2), (2.14, 0, -0.1), "g", jaw=True)
    hk.box("screst", (0.34, 0.07, 0.18), (0.95, 0, 0.42), "gd", stretch=False)
    hk.box("screstw", (0.42, 0.07, 0.18), (1.32, 0, 0.42), "gd", shape="wedge", stretch=False)


PAL = palette(
    (0.22, 0.30, 0.22),            # g  Sumpf-Schwarzgrün
    light=(0.88, 0.50, 0.16),      # gl Ocker-Orange (Segelstreifen)
    dark=(0.70, 0.14, 0.12),       # gd Blutrot: Segel, Muskeln, Kamm
    darker=(0.10, 0.11, 0.09),     # gdd Teerschwarz: innere Schilde, Krallenfüsse
    belly=(0.84, 0.78, 0.58),      # b  Sand: äussere Schilde, Bauch
    belly_dark=(0.66, 0.60, 0.44),
    mouth=(0.86, 0.46, 0.46),
    eye=(0.98, 0.86, 0.14),
)

RECIPE = dict(
    id="Deinospinus",
    plan="Sprawler",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=2, n_neck=1, tail_len=4.5, body_len=3.1, neck_len=0.6, hip_x=-1.35,
                        back_z=1.05, body_rise=0.75, body_curve=1.0, body_arch=0.05, body_w=1.75, body_h=1.05,
                        tail_base=1.15, tail_end=0.22, tail_lift=-0.15, tail_bend=0.8, tail_flat=1.45,
                        neck_angle=8, neck_bend=0, neck_w=0.98, neck_end=0.9),
        tail_joints=3, belly_from=2, hip_u=0.15, shoulder_u=0.85, stripes_on=(), scales_on=(),
        muscles_on=(), top_stripe=False,
    ),
    head=C(marine_head, scale=1.3, snout=1.05, width=1.35, height=1.1, tilt=-4, jaw_open=16, eyes_top=True,
           eye_size=0.85, bumps=0, tooth_len=1.25),
    limbs=[],
    features=[
        C(sail, kinds=("body",), u_from=0.0, u_to=1.0, height=2.5, n=7, profile="arc", role="gd", role2="gl",
          spine_role="gdd", edge_role="gdd"),
        C(sail, kinds=("tail",), u_from=0.05, u_to=0.6, height=0.5, n=3, profile="fin", role="gd", role2="gd",
          spine_role="gdd", edge_role="gdd", stripes=False),
    ],
    extras=[lambda d: croc_legs(d, hind_x=-1.15, front_x=1.25), scutes4, gator_rosette],
)


def build():
    return assemble(RECIPE)
