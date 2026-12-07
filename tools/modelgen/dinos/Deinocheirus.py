"""Deinocheirus – riesiger Ornithomimosaurier: hoher runder Rückenbuckel aus Dornfortsätzen über der Hüfte,
langer S-Hals mit langem, flachem, zahnlosem Entenschnabel-Kopf und tiefem Unterkiefer, sehr lange Arme mit drei
grossen Hakenklauen, dicke Säulen-Hinterbeine mit stumpfen Zehen, kurzer Schwanz mit Federfächer.
Bauplan Raptor (Zweibeiner mit langen Armen)."""
import math

from lib import *
from lib.heads import _std_anchors, _throat

PAL = palette(
    (0.60, 0.49, 0.36),            # g  sandbraun
    light=(0.70, 0.60, 0.48),
    dark=(0.64, 0.30, 0.16),       # gd Rostrot: Buckelkamm, Streifen
    darker=(0.30, 0.20, 0.15),
    belly=(0.93, 0.87, 0.74),
    belly_dark=(0.86, 0.68, 0.30),  # bd Schnabel: Horngelb
    mouth=(0.80, 0.42, 0.44),
    eye=(0.95, 0.62, 0.12),
)


def deino_head(d, scale=0.85, tilt=-22, jaw_open=8, at=None):
    """Langer, niedriger Kopf mit breitem, flachem Löffel-Entenschnabel und tiefem Unterkiefer (ohne Zähne)."""
    hk = HeadKit(d, at, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.7)
    hk.box("cran", (0.72, 0.6, 0.56), (0.26, 0, 0.3), "g")
    hk.box("crantop", (0.6, 0.4, 0.07), (0.26, 0, 0.6), "gd")
    hk.box("snout", (0.75, 0.5, 0.42), (0.95, 0, 0.22), "g")
    hk.box("snout2", (0.6, 0.44, 0.3), (1.6, 0, 0.15), "g")
    hk.box("snouttop", (1.25, 0.24, 0.06), (1.3, 0, 0.42), "gd")
    # breiter, flacher Schnabel (Löffel), vorne breiter als der Schädel
    hk.box("bill", (0.55, 0.72, 0.2), (2.1, 0, 0.08), "bd")
    hk.box("billtip", (0.18, 0.86, 0.16), (2.45, 0, 0.06), "bd")
    hk.box("billridge", (0.5, 0.2, 0.05), (2.0, 0, 0.2), "gdd", lod=LOD_DETAIL)
    hk.box("roof", (1.9, 0.4, 0.05), (1.2, 0, -0.02), "p")
    for side, s in SIDES:
        hk.box(f"brow{side}", (0.3, 0.14, 0.1), (0.42, 0.27 * s, 0.6), "gd", stretch=False)
        eye(hk, side, s, 0.38, 0.4, 0.302, 0.85)
        hk.box(f"nos{side}", (0.2, 0.07, 0.06), (1.8, 0.2 * s, 0.24), "k", lod=LOD_DETAIL)
        hk.box(f"cheek{side}", (0.34, 0.06, 0.22), (0.12, 0.31 * s, 0.14), "gd", stretch=False)
        hk.box(f"lip{side}", (1.5, 0.04, 0.06), (1.15, 0.24 * s, 0.0), "bd")
        hk.box(f"billside{side}", (0.5, 0.06, 0.1), (2.2, 0.4 * s, 0.03), "bd", lod=LOD_DETAIL)
    # tiefer Unterkiefer (Kinnwulst) + Unterschnabel
    hk.box("jaw", (1.75, 0.46, 0.22), (0.95, 0, -0.11), "g", jaw=True)
    hk.box("jawkeel", (0.9, 0.38, 0.22), (0.7, 0, -0.3), "g", jaw=True)
    hk.box("jawbot", (0.8, 0.3, 0.04), (0.7, 0, -0.42), "b", jaw=True)
    hk.box("jawin", (1.6, 0.38, 0.04), (0.95, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.9, 0.22, 0.06), (0.7, 0, 0.04), "p", jaw=True)
    hk.box("lbill", (0.6, 0.66, 0.14), (2.05, 0, -0.06), "bd", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.4, 0.04, 0.05), (1.0, 0.22 * s, 0.0), "bd", jaw=True)
    _throat(hk, (0.5, 0.42, 0.3), (-0.12, 0, -0.2))
    _std_anchors(hk, brow=(0.42, 0.27, 0.66), nose=(1.9, 0, 0.25), skull_top=(0.26, 0, 0.63),
                 skull_back=(-0.08, 0, 0.5), cheek=(0.12, 0.33, 0.14), snout_top=(1.3, 0, 0.45),
                 jaw_tip=(2.3, 0, -0.06))
    return hk


def hump(d):
    """Hoher runder Buckel aus Dornfortsätzen: Spitze über der Hüfte, fällt zum Schwanz und zur Schulter ab.
    Je Scheibe: breiter Sockel (g), schmalerer Oberteil (g), Kamm (gd), dunkler Dornfortsatz (gdd)."""
    hip_x = d.anchors["hip"][0]
    x0, x1, n = hip_x - 0.85, hip_x + 1.75, 8
    dx = (x1 - x0) / n
    for i in range(n):
        t = (i + 0.5) / n
        x = x0 + (x1 - x0) * t
        q = d.spine.at_x(x)
        # Profil: steil hinten, Gipfel bei t~0.4, lang auslaufend nach vorne
        f = math.sin(math.pi * min(1.0, t / 0.8)) ** 0.6 if t < 0.8 else 0.0
        f = max(f, 0.18)
        H = 1.15 * f
        top = q["pos"][2] + q["h"] / 2 - 0.12
        j = q["joint"]
        d.box(f"hmp{i}", (dx * 1.06, q["w"] * 0.62, H * 0.6 + 0.12), (x, 0, top + (H * 0.6 + 0.12) / 2), "g", j)
        d.box(f"hmq{i}", (dx * 1.06, q["w"] * 0.34, H + 0.12), (x, 0, top + (H + 0.12) / 2), "g", j)
        d.box(f"hmc{i}", (dx * 0.96, q["w"] * 0.38, 0.07), (x, 0, top + H + 0.15), "gd", j)
        d.box(f"hms{i}", (0.07, q["w"] * 0.36, H * 0.7 + 0.1), (x + dx * 0.3, 0, top + H * 0.68), "gdd", j,
              lod=LOD_DETAIL)


def hand_claws(d):
    """Drei grosse, gebogene, eher stumpfe Hakenklauen je Hand (statt der geraden Standardkrallen)."""
    d.remove(lambda p: p.name[:4] in ("finL", "finR"))
    for sd, s in SIDES:
        W = d.anchors[f"hand_{sd}"]
        for k in range(3):
            fan = k - 1
            start = vadd(W, (0.12, s * 0.1 * fan, -0.06))
            curved_horn(d, f"hclaw{sd}{k}", start, (0.55, s * 0.18 * fan, -1.0), 0.62 - 0.08 * abs(fan), 0.14, 2,
                        -24, None, "w", "w", "gdd", f"ArmLower{sd}", taper=0.6,
                        collar=False)


RECIPE = dict(
    id="Deinocheirus", plan="Raptor",
    base_scale=1.2,                 # Grösse: grösster Ornithomimosaurier -> etwas grösser als Rex-Massstab
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=3, tail_len=1.9, body_len=2.5, neck_len=2.1, hip_x=-0.9,
                        back_z=2.7, body_rise=0.25, body_curve=1.0, body_arch=0.1, body_w=1.45, body_h=1.5,
                        tail_base=0.72, tail_end=0.2, tail_lift=-0.05, tail_bend=1.0, neck_angle=68,
                        neck_bend=-26, neck_w=0.52, neck_end=0.4),
        tail_joints=2, belly_from=2, hip_u=0.3, shoulder_u=0.88,
        stripes_on=("tail", "body"), scales_on=("neck",), scale_size=0.8, muscles_on=(),
    ),
    head=C(deino_head, scale=1.0, tilt=-10, jaw_open=6),
    limbs=[
        C(arms, style="long", length=1.75, thick=1.5, claws=3, claw_len=0.6, upper_a=-72, lower_a=-22, hand_a=-30,
          feathers=0),
        C(biped_legs, stride=(16, -10), scale=1.5, thick=0.88, thigh=1.0, shin=1.0, meta=0.72, foot="hoof",
          toes=3, foot_len=1.25, toe_spread=1.3),
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.35, n=3, length=0.75, width=0.2, spread=22, lift=8),
        C(feathers, region="neck", u_from=0.0, u_to=0.8, n=3, length=0.3, width=0.12, sides=False, top=True),
    ],
    extras=[hump, hand_claws],
)


def build():
    return assemble(RECIPE)
