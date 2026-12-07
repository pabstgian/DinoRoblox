"""Sarcosuchus – riesiges Kroko-Urtier ("Super-Kroko"): sehr lange schmale Schnauze mit rundem Knubbel (Bulla)
vorne, Augen oben auf dem Schädel, Spreizbeine, vier Reihen Rückenschilde, langer hoher Schwanz.
Sumpfgrün. Bauplan Sprawler."""
import math
from lib import *
from lib.heads import tooth

PAL = palette(
    (0.45, 0.55, 0.31),            # g  Sumpfgrün
    light=(0.55, 0.64, 0.38),
    dark=(0.58, 0.52, 0.28),       # gd Khaki: Streifen / Kiele
    darker=(0.13, 0.17, 0.09),     # gdd Rückenschilde
    belly=(0.90, 0.86, 0.62),
    belly_dark=(0.76, 0.72, 0.48),
    mouth=(0.86, 0.46, 0.46),
    eye=(0.96, 0.78, 0.15),
)


def splayed_legs(d, hind_x, front_x, thick=1.0, hind_len=1.0, front_len=0.85):
    """Vier Spreizbeine (Krokodil): Oberschenkel waagrecht nach aussen, Unterschenkel nach unten, Fuss mit 3 Zehen +
    Krallen. Gelenke LegUpper/LegLower/Foot (hinten) bzw. FrontUpper/FrontLower/FrontFoot (vorne)."""
    for kind, x, ln, names, pre in (("hind", hind_x, hind_len, ("LegUpper", "LegLower", "Foot"), "h"),
                                    ("front", front_x, front_len, ("FrontUpper", "FrontLower", "FrontFoot"), "f")):
        q = d.spine.at_x(x)
        for sd, s in SIDES:
            uj, lj, fj = (f"{n}{sd}" for n in names)
            th = thick
            H = (x, s * (q["w"] / 2 - 0.12), q["pos"][2] - 0.12)
            sgn = -1 if kind == "hind" else 1
            K = (x + sgn * 0.05 - 0.1, s * (q["w"] / 2 + 0.5 * ln), H[2] - 0.12 * ln)
            A = (K[0] + 0.12, s * (K[1] * s - 0.05), K[2] - 0.62 * ln)
            d.joint(uj, "Body", H)
            d.beam(f"{pre}up{sd}", H, K, 0.46 * th, 0.4 * th, "g", uj, extend=0.1)
            d.box(f"{pre}musc{sd}", (0.42 * th, 0.3 * th, 0.2 * th), vadd(vlerp(H, K, 0.4), (0.0, 0.0, 0.2 * th)),
                  "gl", uj)
            d.joint(lj, uj, K)
            d.box(f"{pre}knee{sd}", (0.3 * th, 0.3 * th, 0.3 * th), K, "gd", lj)
            d.beam(f"{pre}low{sd}", K, A, 0.34 * th, 0.3 * th, "g", lj, extend=0.1, up=(1, 0, 0))
            d.joint(fj, lj, A)
            d.box(f"{pre}foot{sd}", (0.46 * th, 0.5 * th, 0.12 * th), vadd(A, (0.14 * th, 0, -0.04)), "gd", fj)
            for t in range(3):
                dy = (-0.17 + 0.17 * t) * th
                d.box(f"{pre}toe{sd}{t}", (0.22 * th, 0.1 * th, 0.09 * th), vadd(A, (0.43 * th, dy, -0.05)), "gd", fj)
                d.box(f"{pre}claw{sd}{t}", (0.1 * th, 0.07 * th, 0.07 * th), vadd(A, (0.58 * th, dy, -0.06)), "w", fj,
                      lod=LOD_CORE if t == 1 else LOD_DETAIL)


def osteoderms(d, n=9, size=0.36):
    """Vier Reihen erhabener Rückenschilde (innen dunkel mit Kiel, aussen khaki) von Nacken bis Schwanzspitze."""
    for i in range(n):
        q = along(d, ("neck", "body", "tail"), 0.03 + 0.94 * i / (n - 1))
        w, h, a, j = q["w"], q["h"], q["a"], q["joint"]
        sz = size * (0.45 + 0.55 * min(1.0, w / 0.9))
        for o, role in ((0.16, "gdd"), (0.38, "gd")):
            for sd, s in SIDES:
                pos = vadd(q["pos"], R(a, (0, s * o * w, h / 2 + 0.05)))
                d.add(f"osd{i}{int(o * 100)}{sd}", "box", (sz * 1.15, sz * 0.85, 0.12), pos, pitch(a), role, j)
                if o < 0.3:
                    d.add(f"oskeel{i}{sd}", "pyramid", (sz * 0.7, sz * 0.55, sz * 0.5),
                          vadd(pos, R(a, (0, 0, 0.06 + sz * 0.25))), pitch(a), "gd", j, lod=LOD_DETAIL)


def sarco_face(d):
    """Breites Dreiecks-Gesicht: Schädel hinten sehr breit (Wangen + Augenhöcker), dann lange schmale Schnauze,
    vorne der dicke runde Knubbel (Bulla) mit gespreizten Fangzähnen – Sarcosuchus' Markenzeichen."""
    hk = d.head
    for sd, s in SIDES:
        # breiter Schädel: zwei Stufen, die zur Schnauze hin schmaler werden (Draufsicht = Dreieck)
        hk.box(f"skullw{sd}", (0.75, 0.32, 0.42), (0.16, s * 0.56, 0.22), "g", stretch=False)
        hk.box(f"skullw2{sd}", (0.5, 0.2, 0.32), (0.75, s * 0.42, 0.2), "g", stretch=False)
        hk.box(f"skullwj{sd}", (0.75, 0.28, 0.2), (0.18, s * 0.52, -0.1), "g", jaw=True, stretch=False)
        hk.box(f"skullst{sd}", (0.6, 0.04, 0.1), (0.16, s * 0.725, 0.26), "gd", stretch=False, lod=LOD_DETAIL)
        # Bulla seitlich gewölbt (breiter als die Schnauze)
        hk.box(f"bullas{sd}", (0.34, 0.16, 0.34), (1.95, s * 0.36, 0.3), "gl")
        hk.box(f"bullaj{sd}", (0.3, 0.12, 0.18), (1.95, s * 0.3, -0.1), "g", jaw=True)
        hk.box(f"bullan{sd}", (0.08, 0.07, 0.1), (2.03, s * 0.12, 0.58), "k", lod=LOD_DETAIL)
        # grosse gespreizte Fangzähne an der Bulla
        tooth(hk, f"fang{sd}", 1.98, s * 0.36, 0.14, 0.34, 0.06, True, 15)
        tooth(hk, f"fangj{sd}", 1.85, s * 0.33, 0.0, 0.26, 0.055, False, -10, jaw=True)
    hk.box("bulla", (0.42, 0.56, 0.4), (1.95, 0, 0.42), "gl")
    hk.box("bullatop", (0.26, 0.34, 0.1), (1.95, 0, 0.62), "gd", lod=LOD_DETAIL)


RECIPE = dict(
    id="Sarcosuchus", plan="Sprawler",
    base_scale=1.0,                # Grösse: nur hier ändern (1.0 = Rex-Normgrösse)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=1, tail_len=4.5, body_len=2.7, neck_len=0.6, hip_x=-1.2,
                        back_z=0.85, body_rise=0.0, body_curve=1.0, body_arch=0.08, body_w=1.3, body_h=0.8,
                        tail_base=0.95, tail_end=0.2, tail_lift=-0.2, tail_bend=0.8, tail_flat=1.35,
                        neck_angle=6, neck_bend=0, neck_w=1.0, neck_end=0.9),
        tail_joints=3, belly_from=2, hip_u=0.15, shoulder_u=0.85, stripes_on=("tail",), scales_on=(),
        muscles_on=(), top_stripe=False,
    ),
    head=C(marine_head, scale=1.1, snout=1.75, width=0.85, height=0.95, tilt=0, jaw_open=13, eyes_top=True,
           eye_size=0.8, bumps=0, tooth_len=0.85),
    limbs=[],
    features=[
        C(osteoderms, n=8, size=0.38),
    ],
    extras=[lambda d: splayed_legs(d, hind_x=-1.0, front_x=1.1, thick=1.05), sarco_face],
)


def build():
    return assemble(RECIPE)
