"""Beelzebufo (Beelzebufo ampinga) – "Teufelskröte", Riesenfrosch der Oberkreide Madagaskars (ca. 70 Mio. Jahre),
bis 40 cm lang und 4 kg schwer; verwandt mit den heutigen Hornfröschen.

Formmerkmale:
- gedrungener, breiter Kugelkörper ohne sichtbaren Hals und Schwanz, sitzt mit tiefem Hinterteil am Boden
- riesiger, sehr breiter, flacher Kopf (so breit wie der Körper), Maul quer über die ganze Kopfbreite,
  dicke Zunge, kleine Zähnchen im Oberkiefer
- Glubschaugen oben auf dem Kopf, darüber knöcherne Hornknubbel (Hornfrosch-Merkmal), Trommelfell dahinter
- lange, zusammengefaltete Sprungbeine seitlich (Oberschenkel nach vorne-aussen, Unterschenkel zurück,
  langer Schwimmhautfuss nach vorne), kurze gespreizte Vorderbeine
- Muster: olivgrün mit braunen Flecken, Warzen und hellen Rückenleisten, gelber Bauch/Kehlsack
Bauplan Sprawler. Pflichtgelenke Neck und Tail1 sind sehr kurze Segmente (Nacken, Steiss).
"""
from lib import *
from lib.core import mmul, mvec


# ---------------------------------------------------------------- Pose-Hilfe
def _subtree(d, jn):
    out, changed = {jn}, True
    while changed:
        changed = False
        for n, j in d.joints.items():
            if j.parent in out and n not in out:
                out.add(n)
                changed = True
    return out


def rotate_subtree(d, jn, Rm):
    """Dreht Gelenk jn samt Kind-Gelenken und Teilen um seinen Drehpunkt (Ruhepose-Vorwärtskinematik)."""
    sub = _subtree(d, jn)
    c = d.joints[jn].pivot
    for p in d.parts:
        if p.joint in sub:
            p.pos = vadd(c, mvec(Rm, vsub(p.pos, c)))
            p.rot = mmul(Rm, p.rot)
    for n in sub:
        if n != jn:
            d.joints[n].pivot = vadd(c, mvec(Rm, vsub(d.joints[n].pivot, c)))


def frog_pose(d):
    """Sprungbeine nach aussen klappen (von oben ein breites Z), Vorderarme leicht gespreizt."""
    for side, s in SIDES:
        rotate_subtree(d, f"LegUpper{side}", rot(yaw(s * 42), roll(s * 18)))
        rotate_subtree(d, f"FrontUpper{side}", rot(yaw(-s * 10), roll(s * 32)))
        rotate_subtree(d, f"FrontFoot{side}", yaw(s * 30))


# ---------------------------------------------------------------- Kopf
def frog_head(d, scale=1.0, jaw_open=16.0, tilt=4.0):
    """Riesiger flacher Breitkopf: Maul über die ganze Breite, Glubschaugen oben mit Hornknubbeln,
    Trommelfell, Nasenlöcher, Zähnchen im Oberkiefer, dicke Zunge, Kehlsack."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, at_offset=(-0.2, 0.0, -0.2),
                 head_pivot=(0.15, 0.0, 0.2))
    hk.box("cran", (0.95, 1.85, 0.5), (0.3, 0, 0.27), "g")
    hk.box("crantop", (0.8, 1.0, 0.06), (0.35, 0, 0.54), "gd")
    hk.box("snout", (0.55, 1.55, 0.4), (0.98, 0, 0.22), "g")
    hk.box("snout2", (0.3, 1.1, 0.32), (1.38, 0, 0.2), "g")
    hk.box("snout3", (0.14, 0.6, 0.24), (1.58, 0, 0.18), "g")
    hk.box("snouttop", (0.6, 0.7, 0.05), (1.05, 0, 0.43), "gl")
    hk.box("browband", (0.16, 0.7, 0.05), (0.6, 0, 0.56), "gdd", stretch=False)
    hk.box("roof", (1.45, 1.6, 0.05), (0.8, 0, 0.0), "p")
    for side, s in SIDES:
        hk.box(f"lip{side}", (1.2, 0.05, 0.07), (0.75, s * 0.88, 0.04), "bd", stretch=False)
        hk.box(f"lipf{side}", (0.5, 0.05, 0.07), (1.32, s * 0.56, 0.04), "bd", stretch=False, rot_=yaw(-s * 35))
        # Glubschauge oben auf dem Kopf
        hk.box(f"ebump{side}", (0.5, 0.42, 0.26), (0.55, s * 0.55, 0.6), "g", stretch=False)
        hk.box(f"eye{side}", (0.36, 0.3, 0.2), (0.58, s * 0.6, 0.76), "am", stretch=False)
        hk.box(f"pup{side}", (0.24, 0.06, 0.08), (0.6, s * 0.76, 0.77), "k", stretch=False)
        hk.box(f"puptop{side}", (0.22, 0.12, 0.04), (0.6, s * 0.62, 0.86), "k", stretch=False)
        hk.box(f"shine{side}", (0.06, 0.05, 0.05), (0.66, s * 0.77, 0.83), "w", stretch=False, lod=LOD_DETAIL)
        hk.set_anchor(f"eye_{side}", (0.58, s * 0.6, 0.76), stretch=False)
        # Hornknubbel über dem Auge (2 Pyramiden, nach hinten-oben-aussen)
        d.spike(f"ehorn{side}", 0.2 * scale, 0.32 * scale, hk.p((0.42, s * 0.6, 0.82), stretch=False),
                hk.dir((-0.45, s * 0.35, 0.85)), "gdd", hk.joint)
        d.spike(f"ehorn2{side}", 0.12 * scale, 0.18 * scale, hk.p((0.68, s * 0.62, 0.84), stretch=False),
                hk.dir((0.1, s * 0.3, 0.95)), "gd", hk.joint, lod=LOD_DETAIL)
        # Trommelfell hinter dem Auge
        hk.box(f"tymp{side}", (0.28, 0.04, 0.24), (0.05, s * 0.94, 0.34), "gl", stretch=False)
        hk.box(f"tympc{side}", (0.14, 0.05, 0.12), (0.05, s * 0.95, 0.34), "gdd", stretch=False, lod=LOD_DETAIL)
        hk.box(f"nos{side}", (0.08, 0.08, 0.05), (1.45, s * 0.2, 0.37), "k")
        # Zähnchen im Oberkiefer
        for t in range(3):
            hk.pyramid(f"ut{side}{t}", (0.05, 0.05, 0.07), (0.7 + 0.25 * t, s * 0.8, -0.03), "w", rot_=flip_down(),
                       lod=LOD_DETAIL if t else LOD_CORE)
        hk.box(f"cheekspot{side}", (0.4, 0.05, 0.18), (0.4, s * 0.93, 0.18), "gd", stretch=False)
        hk.box(f"hspot{side}", (0.3, 0.22, 0.04), (1.1, s * 0.5, 0.42), "gd")
        hk.box(f"hspot2{side}", (0.22, 0.18, 0.04), (0.2, s * 0.3, 0.535), "gd", stretch=False)
    # Unterkiefer
    hk.box("jaw", (1.45, 1.75, 0.2), (0.72, 0, -0.1), "g", jaw=True)
    hk.box("jawf", (0.3, 1.0, 0.18), (1.48, 0, -0.09), "g", jaw=True)
    hk.box("jawbot", (1.35, 1.5, 0.05), (0.7, 0, -0.215), "b", jaw=True)
    hk.box("jawin", (1.35, 1.55, 0.04), (0.78, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (0.9, 0.75, 0.12), (0.75, 0, 0.07), "p", jaw=True)
    hk.box("tonguetip", (0.24, 0.5, 0.1), (1.25, 0, 0.07), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (1.3, 0.05, 0.06), (0.75, s * 0.86, 0.0), "bd", jaw=True)
    hk.box("throat", (0.9, 1.4, 0.36), (-0.15, 0, -0.2), "b", j=hk.parent, stretch=False)
    hk.set_anchor("nose", (1.5, 0, 0.4))
    hk.set_anchor("skull_top", (0.35, 0, 0.56))
    hk.set_anchor("skull_back", (-0.15, 0, 0.45))
    hk.set_anchor("snout_top", (1.05, 0, 0.45))
    for side, s in SIDES:
        hk.set_anchor(f"brow_{side}", (0.5, s * 0.6, 0.85))
        hk.set_anchor(f"cheek_{side}", (0.3, s * 0.93, 0.2))
    hk.local["jaw_tip"] = (1.6, 0, -0.08)
    hk.anchors["jaw_tip"] = hk.p(hk.local["jaw_tip"], jaw=True)
    return hk


# ---------------------------------------------------------------- Körper
def round_body(d):
    """Kugelkörper: je Rumpfsegment ein breiterer flacher und ein höherer schmaler Block."""
    for sg in d.spine.of("body"):
        d.box(f"rbw{sg.idx}", (sg.L * 0.86, sg.w + 0.2, sg.h * 0.56), (0, 0, -0.06), "g", sg.joint, frame=sg.frame)
        d.box(f"rbh{sg.idx}", (sg.L * 0.86, sg.w * 0.66, sg.h + 0.14), (0, 0, 0.0), "g", sg.joint, frame=sg.frame)
        for side, s in SIDES:
            d.box(f"rbb{sg.idx}{side}", (sg.L * 0.8, 0.04, sg.h * 0.3), (0, s * (sg.w / 2 + 0.11), -sg.h * 0.18),
                  "b", sg.joint, frame=sg.frame)


def back_ridges(d):
    """Helle Rückenleisten (Drüsenwülste) links/rechts + Warzen und braune Flecken auf dem Rücken."""
    for sg in d.spine.of("body") + d.spine.of("tail"):
        for side, s in SIDES:
            d.box(f"ridge{sg.idx}{side}", (sg.L * 0.85, 0.1, 0.07), (0, s * sg.w * 0.3, sg.h / 2 + 0.1), "gl",
                  sg.joint, frame=sg.frame)
    rnd = (( -0.25, 0.12, 0.2), (0.2, -0.2, 0.24), (0.05, 0.3, 0.16), (-0.3, -0.36, 0.18), (0.3, 0.42, 0.2))
    for sg in d.spine.of("body"):
        for k, (fx, fy, sz) in enumerate(rnd):
            d.box(f"blot{sg.idx}{k}", (sz * 1.4, sz, 0.04), (sg.L * fx, sg.w * fy, sg.h / 2 + 0.075), "gd", sg.joint,
                  frame=sg.frame)
            d.pyramid(f"wart{sg.idx}{k}", (0.09, 0.09, 0.08), (sg.L * fx + 0.12, sg.w * fy * 0.8, sg.h / 2 + 0.11),
                      "gdd", sg.joint, frame=sg.frame, lod=LOD_DETAIL)


def leg_bands(d):
    """Braune Querbänder auf Oberschenkel und Unterschenkel der Sprungbeine."""
    for side, s in SIDES:
        H, K, A = (d.anchors[f"{k}_{side}"] for k in ("hip", "knee", "ankle"))
        for k, t in enumerate((0.35, 0.7)):
            p = vlerp(H, K, t)
            d.box(f"thband{side}{k}", (0.12, 0.42, 0.44), p, "gd", f"LegUpper{side}")
            q = vlerp(K, A, t)
            d.box(f"shband{side}{k}", (0.1, 0.34, 0.34), q, "gd", f"LegLower{side}")


PAL = palette(
    (0.50, 0.60, 0.24),            # g  Olivgrün
    light=(0.78, 0.82, 0.42),      # gl helle Rückenleisten, Trommelfell
    dark=(0.40, 0.25, 0.12),       # gd braune Flecken / Querbänder
    darker=(0.18, 0.11, 0.06),     # gdd Hornknubbel, Warzen
    belly=(0.95, 0.86, 0.48),      # b  gelber Bauch / Kehlsack
    mouth=(0.88, 0.44, 0.42),
    eye=(0.96, 0.52, 0.10),        # am orange Glubschaugen
)

RECIPE = dict(
    id="Beelzebufo",
    plan="Sprawler",
    base_scale=0.5,                # Riesen-Frosch, aber im Spiel ein kleines Tier
    palette=PAL,
    spine=dict(
        path=dict(
            # Steiss (Tail1) tief hinten, Rücken steigt zum Kopf an, kurzer dicker Nacken (Neck)
            pts=[(-1.08, 0.5), (-0.7, 0.75), (0.25, 0.9), (1.05, 0.95), (1.4, 0.95)],
            wh=[(1.1, 0.72), (1.85, 1.2), (1.9, 1.1), (1.7, 0.92)],
            n_tail=1, n_body=2, n_neck=1),
        tail_joints=1, belly_from=1, hip_u=0.15, shoulder_u=0.9, stripes_on=(), scales_on=(), muscles_on=(),
    ),
    head=C(frog_head, scale=1.05, jaw_open=16, tilt=4),
    limbs=[
        C(quad_legs, stride=0,
          hip=(-0.5, 0.84, 0.5), shoulder=(0.85, 0.7, 0.45),
          hind=dict(scale=0.95, thick=1.15, hip_a=72, knee=-138, ankle=156, thigh=1.1, shin=1.1, meta=1.25,
                    foot="webbed", toes=3, claws=False, foot_len=1.5, toe_spread=1.4),
          front=dict(scale=0.4, thick=1.05, hip_a=-12, knee=24, ankle=-10, foot="webbed", toes=3, claws=False,
                     toe_spread=1.3)),
    ],
    features=[],
    extras=[round_body, back_ridges, leg_bands],
)


def build():
    d = assemble(RECIPE)
    frog_pose(d)
    d.ground()
    return d
