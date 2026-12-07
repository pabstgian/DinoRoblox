"""Quetzalcoatlus – der Riese unter den Flugsauriern (Azhdarchide). Bauplan Pterosaur.

Form-Unterschiede zu den anderen Flugsauriern: viel grösser (base_scale), steht VIERBEINIG wie eine Giraffe auf
Storchenbeinen – die Innenflügel gehen als Vorderbeine bis zum Boden (Handknöchel), die gefalteten Flugfinger
ragen nach oben/hinten (M-Form von vorne); sehr langer, steifer, fast gerader Hals; riesiger, sehr langer Kopf
mit spitzem, zahnlosem Speerschnabel, der schräg nach unten zeigt; nur ein kleiner runder Kamm; lange Beine;
schräg ansteigender Rumpf (Schultern höher als Hüfte), winziger Schwanz.

Graubraun mit karminroten Streifen und hellem Hornschnabel.
"""
import math

from lib import *

PAL = palette(
    (0.50, 0.47, 0.44),            # g  warmes Graubraun
    light=(0.70, 0.66, 0.60),      # gl Flughaut hell, Muskelflächen
    dark=(0.62, 0.18, 0.18),       # gd Karminrot: Streifen, Kamm, Flügelknochen
    darker=(0.20, 0.14, 0.15),     # gdd Adern, Schuppen
    belly=(0.94, 0.90, 0.80),
    belly_dark=(0.86, 0.80, 0.62), # bd Schnabel: helles Horn
    mouth=(0.80, 0.36, 0.40),
    eye=(0.95, 0.80, 0.20),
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


def quetzal_head(d, **kw):
    """pterosaur_head ohne Bibliotheks-Kamm: spitze Speer-Enden an Ober- und Unterschnabel, kleiner runder
    Knochenkamm auf dem Hinterkopf, Schnabelfirst."""
    hk = pterosaur_head(d, crest="none", teeth=False, **kw)
    hk.pyramid("spearU", (0.1, 0.09, 0.42), (2.55, 0, 0.05), "bd", rot_=rot_to_dir((1, 0, -0.08)))
    hk.pyramid("spearL", (0.09, 0.08, 0.34), (2.32, 0, -0.04), "bd", rot_=rot_to_dir((1, 0, 0.05)), jaw=True)
    hk.box("ridge", (1.1, 0.08, 0.05), (1.4, 0, 0.27), "gdd", lod=LOD_DETAIL)
    for i, (cx, L, h) in enumerate(((0.32, 0.26, 0.1), (0.1, 0.28, 0.17), (-0.12, 0.24, 0.13))):
        hk.box(f"crest{i}", (L, 0.08, h), (cx, 0, 0.45 + h / 2), "gd", stretch=False)
    hk.set_anchor("crest_top", (0.1, 0, 0.62), stretch=False)
    return hk


RECIPE = dict(
    id="Quetzalcoatlus",
    plan="Pterosaur",
    base_scale=1.6,                # Grösse: einzige Stellschraube (Riese, deutlich grösser als alle anderen
                                   # Flugsaurier; Laufzeit-Faktor kommt zusätzlich aus Config)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=2, n_neck=3, tail_len=0.35, body_len=1.15, neck_len=3.3,
                        hip_x=-0.5, back_z=2.0, body_rise=0.4, body_curve=1.0, body_w=0.62, body_h=0.6,
                        tail_base=0.3, tail_end=0.1, tail_lift=-0.12, tail_bend=1.0,
                        neck_angle=62, neck_bend=-7, neck_w=0.42, neck_end=0.3),
        tail_joints=1, belly_from=1, hip_u=0.15, shoulder_u=0.8, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(quetzal_head, scale=1.38, beak_len=1.6, width=0.95, height=1.25, tilt=-24, jaw_open=6),
    limbs=[
        C(membrane_wings, span=5.9, wrist=0.5, chords=((0.0, 0.8), (0.5, 0.62), (0.7, 0.45), (1.0, 0.12)),
          sweep=-6, sweep_out=85, dihedral=-65, dihedral_out=122, panels=(4, 5), tip_spike=0.4, bone=0.16,
          roles=dict(membrane="gl", membrane2="g", vein="gdd", bone="gd", edge="gdd", tip="gdd")),
        C(biped_legs, stride=(-2, -12), scale=0.95, thick=0.64, thigh=1.05, shin=1.3, meta=1.25, knee=-16,
          ankle=22, foot="webbed", toes=4, claws=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.05, u_to=0.85, n=4, length=0.2, width=0.1, sides=False, top=True),
    ],
)


def build():
    return assemble(RECIPE)
