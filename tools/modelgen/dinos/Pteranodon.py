"""Pteranodon – Muster für Flugsaurier (Bauplan Pterosaur, kein Zweibeiner-Läufer).

Erkennungsmerkmal: "Spitzhacke" – langer zahnloser Schnabel nach vorne und ein ebenso langer, schmaler
Knochenkamm weit nach hinten (Kopf + Kamm in einer Linie). Dazu lange, schmale, spitz zulaufende
Segelflügel mit Knick am Handgelenk, langer schlanker Rumpf mit nach hinten gestreckten Beinen
(langes Hinterteil), Stummelschwanz.
"""
import math

from lib import *

PAL = palette(
    (0.84, 0.82, 0.76),            # Körper hell sandgrau
    light=(0.95, 0.94, 0.89),
    dark=(0.86, 0.48, 0.24),       # Flughaut, Streifen, Kamm: Orange
    darker=(0.52, 0.25, 0.15),     # Kanten, Adern, Schuppen
    belly=(0.97, 0.95, 0.88),
    belly_dark=(0.93, 0.76, 0.36), # Schnabel: Horngelb
    eye=(0.98, 0.62, 0.12),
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
    """Flughaut-Flügel mit frei wählbarer Umrissform (statt der Einheitsform von lib.wings).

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


def pteranodon_head(d, crest_len=1.0, crest_h=1.0, crest_up=6.0, **kw):
    """pterosaur_head ohne Bibliotheks-Kamm + eigener langer Klingen-Kamm nach hinten, fast in Verlängerung
    des Schnabels (Spitzhacken-Silhouette). crest_up = Winkel über der Kopfachse."""
    hk = pterosaur_head(d, crest="none", **kw)
    e = math.radians(crest_up)
    dirl = (-math.cos(e), 0.0, math.sin(e))
    p = (0.22, 0.0, 0.34)
    segs = ((0.55, 0.46), (0.5, 0.38), (0.48, 0.3), (0.45, 0.22), (0.4, 0.15))
    for i, (L, h) in enumerate(segs):
        L *= crest_len
        c = vadd(p, vmul(dirl, L / 2))
        hk.box(f"crest{i}", (L + 0.05, 0.1, h * crest_h), c, "gd", rot_=pitch(-crest_up), stretch=False)
        # helle Mittelbinde auf der Klinge (beide Seiten)
        for side, s in SIDES:
            hk.box(f"crestb{side}{i}", (L * 0.8, 0.02, h * crest_h * 0.28), vadd(c, (0, s * 0.055, -0.02)),
                   "gl" if i % 2 == 0 else "gd", rot_=pitch(-crest_up), stretch=False, lod=LOD_DETAIL)
        p = vadd(p, vmul(dirl, L))
    hk.pyramid("crestt", (0.1, 0.08, 0.32 * crest_len), vadd(p, vmul(dirl, 0.13 * crest_len)), "gdd",
               rot_=rot_to_dir(dirl), stretch=False)
    tot = sum(L for L, _ in segs) * crest_len
    top0 = vadd((0.22, 0.0, 0.34), (0, 0, 0.23 * crest_h))
    top1 = vadd(vadd((0.22, 0.0, 0.34), vmul(dirl, tot)), (0, 0, 0.07 * crest_h))
    mid = vmul(vadd(top0, top1), 0.5)
    ang = math.degrees(math.atan2(top1[2] - top0[2], top0[0] - top1[0]))
    hk.box("crestedge", (tot, 0.12, 0.05), mid, "gdd", rot_=pitch(-ang), stretch=False)
    hk.set_anchor("crest_top", top1, stretch=False)
    return hk


RECIPE = dict(
    id="Pteranodon",
    plan="Pterosaur",
    base_scale=1.0,                # Grösse: einzige Stellschraube (1 = Rex-Grösse; Laufzeit-Faktor kommt aus Config)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=2, tail_len=0.75, body_len=1.4, neck_len=1.0,
                        hip_x=-0.55, back_z=2.0, body_rise=0.12, body_curve=1.0, body_w=0.6, body_h=0.56,
                        tail_base=0.3, tail_end=0.08, tail_lift=-0.05, tail_bend=1.0,
                        neck_angle=48, neck_bend=-36, neck_w=0.4, neck_end=0.32),
        tail_joints=1, belly_from=2, hip_u=0.12, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pteranodon_head, scale=0.85, beak_len=1.3, tilt=-10, jaw_open=7, crest_len=1.15, crest_h=1.0,
           crest_up=4),
    limbs=[
        C(membrane_wings, span=4.0, wrist=0.4, chords=((0.0, 1.05), (0.4, 0.8), (0.75, 0.42), (1.0, 0.1)),
          sweep=6, sweep_out=20, dihedral=7, dihedral_out=3, panels=(4, 5), tip_spike=0.35,
          roles=dict(membrane="gd", membrane2="gd", vein="gdd", bone="g", edge="gdd", tip="gdd")),
        C(biped_legs, stride=(-78, -82), scale=0.46, thick=0.9, knee=-12, ankle=40, foot="webbed", toes=4,
          claws=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.1, u_to=0.6, n=2, length=0.22, width=0.12, sides=False, top=True),
    ],
)


def build():
    return assemble(RECIPE)
