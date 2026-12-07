"""Pterodactylus – kleiner Jura-Flugsaurier, lila-rosa gefärbt. Bauplan Pterosaur.

Form-Unterschiede zum Pteranodon: klein (base_scale), langer gerader, flacher und schmaler Schnabel mit vielen
feinen Nadelzähnen, KEIN Knochenkamm, nur ein kleiner weicher Hautlappen am Hinterkopf und ein niedriger
Hautsaum auf dem Schädel, längerer, gerader Hals, kurze breite Flügel mit runden Spitzen (kein Knick, keine
Spitze), kompakter Rumpf, winziger Stummelschwanz, lange dünne herabhängende Beine.
"""
from lib import *

PAL = palette(
    (0.80, 0.60, 0.68),            # g  Rosa-Flieder
    light=(0.93, 0.78, 0.82),
    dark=(0.52, 0.40, 0.74),       # gd Flughaut + Hautkamm: Violett
    darker=(0.28, 0.20, 0.42),
    belly=(0.98, 0.95, 0.90),
    belly_dark=(0.90, 0.66, 0.50), # bd Schnabel: Lachs
    mouth=(0.88, 0.40, 0.48),
    eye=(0.30, 0.86, 0.92),
)


def _lerp_profile(prof, t):
    """Stückweise lineare Kurve [(t, wert), ...] an der Stelle t."""
    if t <= prof[0][0]:
        return prof[0][1]
    for (t0, v0), (t1, v1) in zip(prof, prof[1:]):
        if t <= t1:
            return v0 + (v1 - v0) * (t - t0) / (t1 - t0)
    return prof[-1][1]


def membrane_wings(d, span=3.6, wrist=0.42, chords=((0.0, 1.0), (0.42, 0.85), (1.0, 0.12)), sweep=10.0,
                   sweep_out=12.0, dihedral=8.0, dihedral_out=0.0, panels=(4, 5), bone=0.12, tip_spike=0.0,
                   claws=3, shoulder=None, roles=None):
    """Flughaut-Flügel mit frei wählbarer Umrissform (gleiche Funktion wie in Pteranodon.py).

    chords        Flügeltiefe entlang der Spannweite [(t, tiefe)], t = 0 Schulter .. 1 Spitze
    sweep/dihedral          Pfeilung / V-Stellung des Innenflügels (Schulter bis Handgelenk)
    sweep_out/dihedral_out  zusätzlicher Knick am Handgelenk für den Aussenflügel (Flugfinger)
    tip_spike     Länge einer spitzen Flügelspitze (0 = stumpf/rund)
    Gelenke WingL/R (Schulter) und WingTipL/R (Handgelenk) wie lib.wings."""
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
        d.beam(f"wedge{side}", tf.p((0.01, s * 0.05, bone * 0.5)), tf.p((0.01, s * (ol - 0.1), bone * 0.4)),
               bone * 0.5, 0.03, ro["edge"], tj, up=tf.dir((0, 0, 1)), lod=LOD_DETAIL)
        d.box(f"wknuck{side}", (bone * 1.6, bone * 1.6, bone * 1.4), W, ro["edge"], tj, rot=tf.r)
        for k in range(claws):
            d.spike(f"wclaw{side}{k}", 0.05, 0.12, vadd(W, wf.dir((0.06, s * 0.04 * (k - 1), -0.02 + 0.03 * k))),
                    wf.dir((1, s * 0.25 * (k - 1), -0.3)), ro["nail"], tj, lod=LOD_CORE if k == 1 else LOD_DETAIL)
        if tip_spike > 0:
            d.spike(f"wtip{side}", bone * 0.8, tip_spike, tip, tf.dir((-0.15, s, 0)), ro["tip"], tj)
        slices = [(wf, wj, i / ni * wl, (i + 1) / ni * wl, 0.0) for i in range(ni)]
        slices += [(tf, tj, i / no * ol, (i + 1) / no * ol, wl) for i in range(no)]
        for i, (fr, jj, y0, y1, off) in enumerate(slices):
            t = (off + (y0 + y1) / 2) / span
            c = _lerp_profile(chords, t)
            role = ro["membrane"] if i % 2 == 0 else ro["membrane2"]
            d.box(f"wm{side}{i}", (c, y1 - y0 + 0.03, 0.04), fr.p((-c / 2, s * (y0 + y1) / 2, 0)), role, jj,
                  rot=fr.r)
            if i % 2 == 1 and i < len(slices) - 1:
                d.box(f"wv{side}{i}", (c * 0.9, 0.03, 0.05), fr.p((-c * 0.48, s * y1, 0.005)), ro["vein"], jj,
                      rot=fr.r, lod=LOD_DETAIL)
        d.anchors[f"wing_tip_{side}"] = tip
        d.anchors[f"wrist_{side}"] = W


def pterodactylus_head(d, **kw):
    """pterosaur_head ohne Knochenkamm + viele feine Zusatzzähne + weicher Hautlappen am Hinterkopf."""
    hk = pterosaur_head(d, crest="none", teeth=True, **kw)
    # zusätzliche feine Zähne zwischen den Bibliotheks-Zähnen und an der Schnabelspitze
    for side, s in SIDES:
        for t in range(6):
            x = 0.7 + 1.2 * t / 5
            tooth(hk, f"ut2{side}{t}", x, 0.075 * s, 0.0, 0.07 + 0.02 * (t % 2), 0.03, True, 4 * (t % 3 - 1))
        tooth(hk, f"utip{side}", 2.05, 0.05 * s, 0.02, 0.1, 0.03, True, 10)
        tooth(hk, f"ltip{side}", 2.0, 0.05 * s, 0.0, 0.09, 0.03, False, -10, jaw=True)
    # weicher Hautkamm: niedriger Saum auf dem Schädel + abgerundeter Lappen nach hinten
    for i, (cx, L, h, z) in enumerate(((0.62, 0.34, 0.08, 0.36), (0.36, 0.3, 0.12, 0.5),
                                      (0.1, 0.3, 0.17, 0.53), (-0.15, 0.24, 0.15, 0.51),
                                      (-0.33, 0.16, 0.1, 0.48))):
        hk.box(f"lappet{i}", (L, 0.06, h), (cx, 0, z + h / 2 - 0.03), "gd", stretch=False)
    hk.box("lapedge", (0.7, 0.07, 0.03), (-0.02, 0, 0.66), "gdd", stretch=False, lod=LOD_DETAIL)
    hk.set_anchor("crest_top", (0.1, 0, 0.67), stretch=False)
    return hk


RECIPE = dict(
    id="Pterodactylus",
    plan="Pterosaur",
    base_scale=0.65,               # Grösse: einzige Stellschraube (klein; Laufzeit-Faktor kommt aus Config)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=2, n_neck=2, tail_len=0.3, body_len=0.9, neck_len=1.15,
                        hip_x=-0.4, back_z=1.9, body_rise=0.1, body_curve=1.0, body_w=0.52, body_h=0.48,
                        tail_base=0.22, tail_end=0.08, tail_lift=-0.06, tail_bend=1.0,
                        neck_angle=40, neck_bend=-22, neck_w=0.32, neck_end=0.26),
        tail_joints=1, belly_from=1, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pterodactylus_head, scale=0.72, beak_len=1.5, width=0.8, height=0.78, tilt=-4, jaw_open=9),
    limbs=[
        C(membrane_wings, span=2.6, wrist=0.46, chords=((0.0, 1.0), (0.45, 0.95), (0.75, 0.75), (0.9, 0.5),
                                                         (1.0, 0.22)),
          sweep=2, sweep_out=6, dihedral=18, dihedral_out=4, panels=(3, 5), tip_spike=0.0, bone=0.1,
          roles=dict(membrane="gd", membrane2="g", vein="gdd", bone="gl", edge="gdd", tip="gdd")),
        C(biped_legs, stride=(-14, -30), scale=0.5, thick=0.62, thigh=1.05, shin=1.2, knee=-24, ankle=44,
          foot="webbed", toes=4, claws=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.1, u_to=0.6, n=2, length=0.16, width=0.08, sides=False, top=True),
    ],
)


def build():
    return assemble(RECIPE)
