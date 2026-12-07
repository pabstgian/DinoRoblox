"""Deinotheri – Hybrid aus Deinocheirus und Therizinosaurus (Stärke: Riesenklauen, hoher Schaden).
Bauplan Sauropod (Vierbeiner mit Hals).

Konzept: "Knöchelgänger": ein riesiger, gorillaartiger Vierbeiner. Die überlangen Arme sind zu Vorderbeinen
geworden, auf deren Knöcheln er läuft; die drei Sensenklauen ragen dabei als riesige Sichelhaken über den
Fäusten nach vorne. Über den hohen Schultern thront ein gewaltiger Bison-Buckel aus Dornfortsätzen, vorne hängt
ein S-Hals mit flachem Löffel-Entenschnabel tief herab. Der Rücken fällt steil von den Schultern zur Hüfte ab.

Eltern-Merkmale:
- Deinocheirus: hoher runder Rückenbuckel aus Dornfortsätzen (Rostkamm), langer flacher Löffel-Entenschnabel
  mit tiefem Unterkiefer, dicke Hinterbeine mit stumpfen Huf-Zehen, Federfächer am kurzen Schwanz.
- Therizinosaurus: sehr lange Arme mit drei riesigen Sensenklauen, Federkleid an Armen und Hals.
Hybrid-Eigenheit: neue Haltung: Knöchelgang auf den Armen (Vierbeiner wie ein Chalicotherium/Gorilla), Schultern
viel höher als die Hüfte, der Buckel sitzt über den Schultern (Bison) statt über der Hüfte, Sensenklauen als
Sichelhaken über den Fäusten.
Eigene Palette: Asche-Grau mit Glut-Orange (Buckelkamm, Streifen), schwarze Federn, gelber Schnabel.
"""
import math

from lib import *
from lib.heads import _std_anchors, _throat


def deino_head(d, scale=0.85, tilt=-22, jaw_open=8, at=None):
    """Deinocheirus-Kopf: langer niedriger Kopf mit breitem, flachem Löffel-Entenschnabel und tiefem Unterkiefer."""
    hk = HeadKit(d, at, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.7)
    hk.box("cran", (0.72, 0.6, 0.56), (0.26, 0, 0.3), "g")
    hk.box("crantop", (0.6, 0.4, 0.07), (0.26, 0, 0.6), "gd")
    hk.box("snout", (0.75, 0.5, 0.42), (0.95, 0, 0.22), "g")
    hk.box("snout2", (0.6, 0.44, 0.3), (1.6, 0, 0.15), "g")
    hk.box("snouttop", (1.25, 0.24, 0.06), (1.3, 0, 0.42), "gd")
    hk.box("bill", (0.55, 0.76, 0.2), (2.1, 0, 0.08), "bd")
    hk.box("billtip", (0.2, 0.92, 0.16), (2.46, 0, 0.06), "bd")
    hk.box("billridge", (0.5, 0.2, 0.05), (2.0, 0, 0.2), "gdd", lod=LOD_DETAIL)
    hk.box("roof", (1.9, 0.4, 0.05), (1.2, 0, -0.02), "p")
    for side, s in SIDES:
        hk.box(f"brow{side}", (0.3, 0.14, 0.1), (0.42, 0.27 * s, 0.6), "gd", stretch=False)
        eye(hk, side, s, 0.38, 0.4, 0.302, 0.85)
        hk.box(f"nos{side}", (0.2, 0.07, 0.06), (1.8, 0.2 * s, 0.24), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (1.5, 0.04, 0.06), (1.15, 0.24 * s, 0.0), "bd")
    hk.box("jaw", (1.75, 0.46, 0.22), (0.95, 0, -0.11), "g", jaw=True)
    hk.box("jawkeel", (0.9, 0.38, 0.24), (0.7, 0, -0.31), "g", jaw=True)
    hk.box("jawbot", (0.8, 0.3, 0.04), (0.7, 0, -0.44), "b", jaw=True)
    hk.box("jawin", (1.6, 0.38, 0.04), (0.95, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.9, 0.22, 0.06), (0.7, 0, 0.04), "p", jaw=True)
    hk.box("lbill", (0.6, 0.7, 0.14), (2.05, 0, -0.06), "bd", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.4, 0.04, 0.05), (1.0, 0.22 * s, 0.0), "bd", jaw=True)
    _throat(hk, (0.5, 0.42, 0.3), (-0.12, 0, -0.2))
    _std_anchors(hk, brow=(0.42, 0.27, 0.66), nose=(1.9, 0, 0.25), skull_top=(0.26, 0, 0.63),
                 skull_back=(-0.08, 0, 0.5), cheek=(0.12, 0.33, 0.14), snout_top=(1.3, 0, 0.45),
                 jaw_tip=(2.3, 0, -0.06))
    return hk


def hump(d, u0=0.5, u1=2.9, n=6, hmax=2.0):
    """Hoher Dornfortsatz-Buckel (Deinocheirus), hier über den Schultern wie beim Bison: Sockel, Oberteil,
    Glut-Kamm, dunkler Dorn je Scheibe."""
    hip_x = d.anchors["hip"][0]
    x0, x1 = hip_x + u0, hip_x + u1
    dx = (x1 - x0) / n
    for i in range(n):
        t = (i + 0.5) / n
        x = x0 + (x1 - x0) * t
        q = d.spine.at_x(x)
        f = max(0.25, math.sin(math.pi * min(1.0, 0.15 + t)) ** 0.6)
        H = hmax * f
        top = q["pos"][2] + q["h"] / 2 - 0.12
        j = q["joint"]
        d.box(f"hmp{i}", (dx * 1.06, q["w"] * 0.62, H * 0.6 + 0.12), (x, 0, top + (H * 0.6 + 0.12) / 2), "g", j)
        d.box(f"hmq{i}", (dx * 1.06, q["w"] * 0.34, H + 0.12), (x, 0, top + (H + 0.12) / 2),
              "gl" if i % 2 else "g", j)
        d.box(f"hmc{i}", (dx * 0.96, q["w"] * 0.38, 0.1), (x, 0, top + H + 0.17), "gd", j)
        d.box(f"hms{i}", (0.07, q["w"] * 0.36, H * 0.7 + 0.1), (x + dx * 0.3, 0, top + H * 0.68), "gdd", j,
              lod=LOD_DETAIL)


def knuckle_arms(d, x_off=-0.05, scale=1.95, thick=1.1):
    """Hybrid: die langen Therizino-Arme als Vorderbeine (Gelenke FrontUpper/FrontLower/FrontFoot), Knöchelgang
    auf einem stumpfen Faust-Fuss. Sensenklauen (3 je Hand) als Sichelhaken über der Faust nach vorne."""
    q = d.spine.at_x(d.anchors["shoulder"][0] + x_off)
    S = (q["pos"][0], 0.52 * q["w"], q["pos"][2] - 0.25 * q["h"])
    for side, s in SIDES:
        leg(d, side, s, (S[0], s * S[1], S[2]), names=("FrontUpper", "FrontLower", "FrontFoot"), prefix="f",
            scale=scale, thick=thick, thigh=1.15, shin=1.25, meta=0.38, hip_a=-16, knee=30, ankle=-10, foot="hoof",
            toes=3, muscle=True, roles=dict(dark="gdd", hoof="gdd"))
        F = d.anchors[f"ffootpt_{side}"]
        for k in range(3):
            fan = k - 1
            start = vadd(F, (0.1, s * (0.14 + 0.12 * fan), 0.45 + 0.1 * abs(fan)))
            curved_horn(d, f"scythe{side}{k}", start, (0.7, s * (0.16 + 0.1 * fan), 0.75), 2.3 - 0.35 * abs(fan),
                        0.18, 3, 28, (0, 1, 0), "w", "w", "gdd", f"FrontFoot{side}", taper=0.4, collar=False)
        # Federfahne hinten am Unterarm (Therizinosaurus)
        K, A = d.anchors[f"fknee_{side}"], d.anchors[f"fankle_{side}"]
        for k in range(2):
            p = vlerp(K, A, 0.25 + 0.45 * k)
            d.beam(f"afth{side}{k}", vadd(p, (-0.12, s * 0.12, 0)), vadd(p, (-0.75, s * 0.25, -0.35)), 0.04, 0.24,
                   "gdd" if k == 0 else "gd", f"FrontLower{side}", lod=LOD_CORE if k == 0 else LOD_DETAIL)


PAL = palette(
    (0.46, 0.44, 0.42),            # g  Asche-Grau
    light=(0.62, 0.60, 0.56),
    dark=(0.88, 0.42, 0.12),       # gd Glut-Orange: Buckelkamm, Streifen, Federn
    darker=(0.13, 0.11, 0.11),     # gdd schwarze Federn, Dornen
    belly=(0.90, 0.86, 0.78),
    belly_dark=(0.95, 0.80, 0.28), # bd gelber Löffelschnabel
    mouth=(0.80, 0.42, 0.44),
    eye=(1.0, 0.36, 0.12),
)

RECIPE = dict(
    id="Deinotheri",
    plan="Sauropod",
    base_scale=1.25,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=3, tail_len=2.0, body_len=2.7, neck_len=2.0, hip_x=-1.0,
                        back_z=2.15, body_rise=1.7, body_curve=1.0, body_arch=0.1, body_w=1.55, body_h=1.6,
                        tail_base=0.75, tail_end=0.2, tail_lift=-0.3, tail_bend=1.0, neck_angle=40,
                        neck_bend=-38, neck_w=0.6, neck_end=0.46),
        tail_joints=2, belly_from=2, hip_u=0.2, shoulder_u=0.88, stripes_on=("body",), scales_on=(),
        muscles_on=(),
    ),
    head=C(deino_head, scale=1.0, tilt=-18, jaw_open=8),
    limbs=[
        C(biped_legs, stride=(12, -8), scale=1.3, thick=0.9, thigh=1.0, shin=0.95, meta=0.7, knee=-38,
          ankle=48, foot="hoof", toes=3, foot_len=1.25, toe_spread=1.3, roles=dict(dark="gdd", hoof="gdd")),
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.4, n=3, length=0.8, width=0.22, spread=24, lift=10,
          role="gdd", role2="gd"),
        C(feathers, region="neck", u_from=0.0, u_to=0.8, n=3, length=0.32, width=0.13, sides=False, top=True,
          role="gdd", role2="gd"),
    ],
    extras=[knuckle_arms, hump],
)


def build():
    return assemble(RECIPE)
