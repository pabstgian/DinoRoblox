"""Elasmorhynchus – Hybrid aus Elasmosaurus und Rhamphorhynchus (Episch, Stärke: Fernangriff aus der Luft).
Bauplan MarineReptile (Rumpf, Hals und Paddel vom Elasmosaurus).

Konzept: "Flug-Plesiosaurier". Ein Elasmosaurus mit kompaktem Rumpf und langem Schwanenhals, dessen vordere
Paddel zu langen, schmalen Flughaut-Flügelflossen geworden sind: ein Knochenarm vorne, ledrige Flughaut
dahinter, im Aufschlag schräg nach oben gestellt. Hinten kleine Elasmo-Paddel, dazu ein langer, dünner
Rhamphorhynchus-Schwanz mit goldenem Rautensegel. Am Halsende ein Flugsaurier-Kopf mit langem, goldenem
Zackenschnabel voller vorstehender Nadelzähne.

Eltern-Merkmale:
- Elasmosaurus: kompakter breiter Rumpf mit hellem Flankenband, sehr langer dünner Hals im Bogen mit dunklen
  Halsringen, schmale spitze Hinterpaddel, Türkis.
- Rhamphorhynchus: langer dünner Schnabel mit vorstehenden Zähnen (goldgelb), schmale lange Flughaut-Flügel
  mit Knochen-Vorderkante und Fingerkrallen, sehr langer Schwanz mit rautenförmigem Segel, Moosgrün und
  lederbraune Flughaut.
Hybrid-Eigenheit: die Vorderflossen sind Flügel (Flughaut-Paddel mit Krallen) im Aufschlag – ein
Meeresreptil, das aus dem Wasser abhebt; Schwanenhals + Rautenschwanz geben eine lange X-Silhouette.
Stärke: Fernangriff aus der Luft.
Palette: Türkis-Moosgrün, lederbraune Flughaut, goldener Schnabel und Schwanzsegel, cremefarbener Bauch.
"""
from lib import *
from hybrids._q3_tools import mod, autolod, budget

RHAMPHO = mod("Rhamphorhynchus")
ELASMO = mod("Elasmosaurus")


def wing_flippers(d, span=3.0, chord=1.0, sweep=14.0, dihedral=24.0, panels=6, claws=3):
    """Hybrid: Vorderflossen als schmale Flughaut-Flügel an den Gelenken FlipperFrontL/R.
    Knochen-Vorderkante (gl) in 2 Stücken mit Knick, Flughaut-Platten (gd/g) dahinter, Adern, Fingerkrallen."""
    q = d.spine.at_x(d.anchors["shoulder"][0])
    S0 = (q["pos"][0], 0.45 * q["w"], q["pos"][2] - 0.05 * q["h"])
    for side, s in SIDES:
        S = (S0[0], s * S0[1], S0[2])
        jn = f"FlipperFront{side}"
        d.joint(jn, "Body", S)
        wf = Frame(S, rot(yaw(sweep * s), roll(dihedral * s)))
        wl = span * 0.42
        W = wf.p((0.05, s * wl, 0))
        tip = wf.p((-0.35 * chord, s * span, 0))
        d.beam(f"wbone{side}", S, W, 0.16, 0.13, "gl", jn, up=wf.dir((0, 0, 1)), extend=0.06)
        d.beam(f"wfing{side}", W, tip, 0.11, 0.09, "gl", jn, up=wf.dir((0, 0, 1)), extend=0.04)
        d.box(f"wknuck{side}", (0.18, 0.18, 0.16), W, "gd", jn, rot=wf.r)
        for k in range(claws):
            d.spike(f"wclaw{side}{k}", 0.06, 0.16, vadd(W, wf.dir((0.06, s * 0.05 * (k - 1), -0.02))),
                    wf.dir((1, s * 0.3 * (k - 1), -0.35)), "w", jn, lod=LOD_CORE if k == 1 else LOD_DETAIL)
        for i in range(panels):
            y0, y1 = i / panels * span, (i + 1) / panels * span
            t = (y0 + y1) / 2 / span
            c = chord * max(0.14, (1 - t) ** 0.75)
            lead = -0.35 * chord * t
            role = "gd" if i % 2 == 0 else "g"
            d.box(f"wm{side}{i}", (c, y1 - y0 + 0.03, 0.05), wf.p((lead - c / 2, s * (y0 + y1) / 2, 0)), role, jn,
                  rot=wf.r)
            if i % 2 == 1 and i < panels - 1:
                d.box(f"wv{side}{i}", (c * 0.9, 0.03, 0.06), wf.p((lead - c * 0.48, s * y1, 0.005)), "gdd", jn,
                      rot=wf.r, lod=LOD_DETAIL)
        d.anchors[f"wing_tip_{side}"] = tip


def beak_gold(d):
    """Rhamphorhynchus-Schnabelspitze: nach vorne gebogener Haken + Zackenkante (goldgelb)."""
    hk = d.head
    hk.pyramid("beakhook", (0.07, 0.07, 0.22), (2.3, 0, 0.0), "bd", rot_=rot_to_dir((1, 0, -0.3)))
    hk.box("beakridge", (1.0, 0.06, 0.04), (1.3, 0, 0.27), "gdd", lod=LOD_DETAIL)


PAL = palette(
    (0.22, 0.54, 0.50),            # g  Türkis-Moosgrün
    light=(0.66, 0.78, 0.52),      # gl helle Flügelknochen, Paddel-Hinterkante
    dark=(0.60, 0.44, 0.26),       # gd lederbraune Flughaut, Halsringe, Streifen
    darker=(0.08, 0.20, 0.20),     # gdd Adern, Schuppen, Kanten
    belly=(0.97, 0.93, 0.76),      # b  Creme
    belly_dark=(0.96, 0.74, 0.18), # bd goldener Schnabel + Rautensegel
    mouth=(0.86, 0.42, 0.42),
    eye=(0.95, 0.30, 0.20),
)

RECIPE = dict(
    id="Elasmorhynchus",
    plan="MarineReptile",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=5, tail_len=3.6, body_len=2.3, neck_len=6.4, hip_x=-1.2,
                        back_z=1.35, body_rise=0.1, body_curve=1.0, body_arch=0.12, body_w=1.5, body_h=1.1,
                        tail_base=0.5, tail_end=0.06, tail_lift=0.6, tail_bend=1.2, tail_flat=0.9, neck_angle=66,
                        neck_bend=-20, neck_w=0.64, neck_end=0.3),
        tail_joints=3, neck_joints=4, belly_from=1, hip_u=0.1, shoulder_u=0.8, stripes_on=("body",),
        scales_on=(), scale_size=0.7,
    ),
    head=C(pterosaur_head, scale=0.6, beak_len=1.15, width=0.95, height=0.95, tilt=-12, jaw_open=14,
           crest="none", teeth=True, beak_role="bd", eye_size=0.9),
    limbs=[
        C(wing_flippers, span=3.7, chord=1.6, sweep=10, dihedral=28),
        C(flippers, front=False, back=dict(length=1.4, width=0.44, sweep=64, droop=18)),
    ],
    features=[],
    extras=[ELASMO.flank_band, ELASMO.neck_bands, beak_gold,
            RHAMPHO.make_tail_vane(1.0, 1.05, role="bd", prof=(0.3, 0.7, 1.0, 0.9, 0.6, 0.3)),
            budget(246), autolod(156)],
)


def build():
    return assemble(RECIPE)
