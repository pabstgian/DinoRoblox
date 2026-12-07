"""Pterorex = Pteranodon + Tyrannosaurus rex ("Wyvern-Rex"). Bauplan Avian (Zweibeiner mit Flügeln).

Konzept: ein Rex-Rumpf, fast aufrecht wie ein landender Greifvogel, auf zwei dicken Rex-Beinen mit grossen
Greifkrallen. Statt Ärmchen wachsen aus den Schultern riesige Flughaut-Flügel, die wie bei einem Wyvern steil
nach oben und hinten gereckt sind (Sturzflug-Startpose). Kurzer hängender Stummelschwanz.

Eltern-Merkmale:
- Pteranodon: langer Klingen-Knochenkamm nach hinten (Spitzhacken-Kopf), schmale spitze Flughaut-Flügel mit
  Knick am Handgelenk, Flugfinger-Kralle und Flügelspitzen-Dorn, Stummelschwanz.
- T. rex: tyrant_skull (tiefer Kasten, Augen nach vorn, Bananenzähne), Fass-Brust, Säulenbeine mit Keil-Muskel
  und Afterkralle.
Hybrid-Eigenheit: Wyvern-Haltung (aufrechter Rumpf, Flügel steil hochgereckt) + übergrosse Greif-Fänge an den
Rex-Füssen (für den Sturzflug-Angriff).
Palette: Kohlegrau mit flammend orange-gelber Flughaut ("Feuer-Sturz").
"""
import math

from lib import *

PAL = palette(
    (0.27, 0.25, 0.27),            # g  Kohlegrau
    light=(0.50, 0.46, 0.46),
    dark=(0.96, 0.46, 0.12),       # gd Flammen-Orange: Flughaut, Kamm
    darker=(0.42, 0.10, 0.06),     # gdd Adern, Kanten, Kammrand
    belly=(0.95, 0.85, 0.62),
    belly_dark=(0.80, 0.66, 0.42),
    mouth=(0.84, 0.36, 0.40),
    eye=(1.0, 0.84, 0.20),         # am Auge + gelbe Flughautbahnen
)


def _lerp_profile(prof, t):
    if t <= prof[0][0]:
        return prof[0][1]
    for (t0, v0), (t1, v1) in zip(prof, prof[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * (t - t0) / (t1 - t0)
    return prof[-1][1]


def membrane_wings(d, span=3.6, wrist=0.42, chords=((0.0, 1.0), (0.42, 0.85), (1.0, 0.12)), sweep=10.0,
                   sweep_out=12.0, dihedral=8.0, dihedral_out=0.0, panels=(4, 5), bone=0.12, tip_spike=0.0,
                   claws=3, shoulder=None, roles=None):
    """Flughaut-Flügel mit frei wählbarer Umrissform (wie in dinos/Pteranodon.py). Gelenke WingL/R, WingTipL/R."""
    ro = dict(dict(bone="g", edge="gd", membrane="gl", membrane2="g", vein="gdd", nail="w", tip="gdd"),
              **(roles or {}))
    if shoulder is None:
        q = d.spine.at_x(d.anchors["shoulder"][0])
        shoulder = (q["pos"][0], 0.45 * q["w"], q["pos"][2] + 0.1 * q["h"])
    ni, no = panels
    wl = span * wrist
    ol = span - wl
    for side, s in SIDES:
        S = (shoulder[0], s * abs(shoulder[1]), shoulder[2])
        wf = Frame(S, rot(yaw(sweep * s), roll(dihedral * s)))
        W = wf.p((0, s * wl, 0))
        tf = Frame(W, rot(yaw((sweep + sweep_out) * s), roll((dihedral + dihedral_out) * s)))
        tip = tf.p((0, s * ol, 0))
        wj, tj = f"Wing{side}", f"WingTip{side}"
        d.joint(wj, "Body", S)
        d.joint(tj, wj, W)
        d.beam(f"wbone{side}", S, W, bone * 1.2, bone, ro["bone"], wj, up=wf.dir((0, 0, 1)))
        d.beam(f"wfing{side}", W, tip, bone * 0.85, bone * 0.7, ro["bone"], tj, up=tf.dir((0, 0, 1)))
        d.box(f"wknuck{side}", (bone * 1.6, bone * 1.6, bone * 1.4), W, ro["edge"], tj, rot=tf.r)
        for k in range(claws):
            d.spike(f"wclaw{side}{k}", 0.06, 0.16, vadd(W, wf.dir((0.06, s * 0.04 * (k - 1), -0.02 + 0.03 * k))),
                    wf.dir((1, s * 0.25 * (k - 1), -0.3)), ro["nail"], tj, lod=LOD_CORE if k == 1 else LOD_DETAIL)
        if tip_spike > 0:
            d.spike(f"wtip{side}", bone * 0.8, tip_spike, tip, tf.dir((-0.15, s, 0)), ro["tip"], tj)
        slices = [(wf, wj, i / ni * wl, (i + 1) / ni * wl, 0.0) for i in range(ni)]
        slices += [(tf, tj, i / no * ol, (i + 1) / no * ol, wl) for i in range(no)]
        for i, (fr, jj, y0, y1, off) in enumerate(slices):
            t = (off + (y0 + y1) / 2) / span
            c = _lerp_profile(chords, t)
            role = ro["membrane"] if i % 2 == 0 else ro["membrane2"]
            d.box(f"wm{side}{i}", (c, y1 - y0 + 0.03, 0.05), fr.p((-c / 2, s * (y0 + y1) / 2, 0)), role, jj,
                  rot=fr.r)
            if i % 2 == 1 and i < len(slices) - 1:
                d.box(f"wv{side}{i}", (c * 0.9, 0.03, 0.06), fr.p((-c * 0.48, s * y1, 0.005)), ro["vein"], jj,
                      rot=fr.r, lod=LOD_DETAIL)
        d.anchors[f"wing_tip_{side}"] = tip
        d.anchors[f"wrist_{side}"] = W


def blade_crest(d, crest_len=1.25, crest_h=1.0, crest_up=10.0):
    """Pteranodon-Klingenkamm: lange schmale Knochenklinge vom Rex-Hinterkopf nach hinten, mit Rand."""
    hk = d.head
    e = math.radians(crest_up)
    dirl = (-math.cos(e), 0.0, math.sin(e))
    p = (0.3, 0.0, 0.82)
    segs = ((0.55, 0.5), (0.5, 0.4), (0.48, 0.3), (0.44, 0.2))
    for i, (L, h) in enumerate(segs):
        L *= crest_len
        c = vadd(p, vmul(dirl, L / 2))
        hk.box(f"crest{i}", (L + 0.06, 0.1, h * crest_h), c, "gd", rot_=pitch(-crest_up), stretch=False)
        p = vadd(p, vmul(dirl, L))
    hk.pyramid("crestt", (0.12, 0.09, 0.36 * crest_len), vadd(p, vmul(dirl, 0.15 * crest_len)), "gdd",
               rot_=rot_to_dir(dirl), stretch=False)
    tot = sum(L for L, _ in segs) * crest_len
    top0 = (0.3, 0.0, 0.82 + 0.25 * crest_h)
    top1 = vadd(vadd((0.3, 0.0, 0.82), vmul(dirl, tot)), (0, 0, 0.1 * crest_h))
    mid = vmul(vadd(top0, top1), 0.5)
    ang = math.degrees(math.atan2(top1[2] - top0[2], top0[0] - top1[0]))
    hk.box("crestedge", (tot, 0.13, 0.06), mid, "gdd", rot_=pitch(-ang), stretch=False)


def talons(d):
    """Übergrosse Greif-Fänge vorne an den Rex-Zehen + Stummelschwanz-Raute (Pteranodon)."""
    for sd, s in SIDES:
        F = d.anchors[f"footpt_{sd}"]
        for k, dy in enumerate((-0.2, 0.0, 0.2)):
            base = vadd(F, (0.62, dy, -0.02))
            curved_horn(d, f"talon{sd}{k}", base, (0.6, dy * s * 0.3, -0.75), 0.42, 0.1, segs=2, curve=-30,
                        bend_axis=(0, 1, 0), role="w", tip_role="w", j=f"Foot{sd}", taper=0.6, collar=False)
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    q = along(d, "tail", 0.0)
    d.add("tvane", "box", (0.4, 0.06, 0.4), vadd(tip, R(q["a"], (-0.12, 0, 0))), rot(pitch(q["a"]), roll(0), pitch(45)),
          "gd", j)


RECIPE = dict(
    id="Pterorex", plan="Avian", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=2, tail_len=1.5, body_len=1.9, neck_len=0.8, hip_x=-0.35,
                        back_z=2.3, body_rise=1.0, body_curve=1.0, body_w=1.15, body_h=1.2, tail_base=0.72,
                        tail_end=0.16, tail_lift=-0.7, tail_bend=1.0, neck_angle=55, neck_bend=-42, neck_w=0.86,
                        neck_end=0.76),
        tail_joints=2, belly_from=2, hip_u=0.15, shoulder_u=0.82, stripes_on=("body", "tail"), scales_on=(),
        profile="round", belly_drop=0.3,
    ),
    head=C(tyrant_skull, scale=0.88, snout=1.0, width=0.95, height=0.95, tilt=-6, jaw_open=22, look=26),
    limbs=[
        C(membrane_wings, span=4.0, wrist=0.42, chords=((0.0, 1.25), (0.42, 0.95), (0.75, 0.5), (1.0, 0.12)),
          sweep=-18, sweep_out=58, dihedral=62, dihedral_out=-40, panels=(4, 5), tip_spike=0.4, bone=0.14,
          roles=dict(membrane="gd", membrane2="am", vein="gdd", bone="g", edge="gdd", tip="gdd")),
        C(biped_legs, style="pillar", stride=(14, -8), scale=1.0, thick=1.0, foot="claw", toes=3, dew=True,
          foot_len=1.15),
    ],
    features=[C(blade_crest, crest_len=1.55, crest_h=1.35, crest_up=22.0)],
    extras=[talons],
)


def build():
    return assemble(RECIPE)
