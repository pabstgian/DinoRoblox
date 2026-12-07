"""Tapejara – Kreide-Flugsaurier aus Brasilien. Bauplan Pterosaur (Allesfresser, daher keine Zähne).

Form-Unterschiede zu den anderen Flugsauriern: riesiger, runder Segelkamm, der vorne direkt aus dem Schnabel
aufsteigt und sich im Bogen über den Schädel wölbt (mit Strahlen), dazu ein langer Knochenstachel nach hinten;
kurzer, hoher, nach unten gebogener Hakenschnabel; lange, sehr BREITE Flügel mit Möwenknick (innen nach oben,
Aussenflügel hängend) und stumpfen runden Spitzen – die Flughaut reicht hinten bis zu den Beinen; kurzer
Stummelschwanz.

Smaragdgrün mit korallrotem Kamm und gelbem Schnabel.
"""
import math

from lib import *

PAL = palette(
    (0.22, 0.60, 0.50),            # g  Smaragd-Türkis
    light=(0.50, 0.82, 0.68),      # gl Flughaut hell, Muskelflächen
    dark=(0.90, 0.32, 0.28),       # gd Korallrot: Kamm, Streifen
    darker=(0.46, 0.13, 0.16),     # gdd Kammkante, Adern
    belly=(0.96, 0.94, 0.80),
    belly_dark=(0.98, 0.80, 0.22), # bd Schnabel: Gelb
    mouth=(0.84, 0.40, 0.44),
    eye=(0.98, 0.52, 0.10),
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
                   claws=3, shoulder=None, roles=None, scallop=0.0):
    """Flughaut-Flügel mit frei wählbarer Umrissform (wie in Pteranodon.py, plus scallop).

    chords        Flügeltiefe entlang der Spannweite [(t, tiefe)], t = 0 Schulter .. 1 Spitze
    sweep/dihedral          Pfeilung / V-Stellung des Innenflügels (Schulter bis Handgelenk)
    sweep_out/dihedral_out  zusätzlicher Knick am Handgelenk für den Aussenflügel (Flugfinger)
    tip_spike     Länge einer spitzen Flügelspitze (0 = stumpf/rund)
    scallop       0..1: jede zweite Platte kürzer -> gewellte Hinterkante (Fledermaus-/Drachenflügel)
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
            c = _lerp_profile(chords, t) * (1 - scallop if i % 2 == 1 else 1.0)
            role = ro["membrane"] if i % 2 == 0 else ro["membrane2"]
            d.box(f"wm{side}{i}", (c, y1 - y0 + 0.03, 0.04), fr.p((-c / 2, s * (y0 + y1) / 2, 0)), role, jj,
                  rot=fr.r)
            if i % 2 == 1 and i < len(slices) - 1:
                d.box(f"wv{side}{i}", (c * 0.9, 0.03, 0.05), fr.p((-c * 0.48, s * y1, 0.005)), ro["vein"], jj,
                      rot=fr.r, lod=LOD_DETAIL)
        d.anchors[f"wing_tip_{side}"] = tip
        d.anchors[f"wrist_{side}"] = W


def tapejara_head(d, sail_h=1.0, prong=1.0, **kw):
    """pterosaur_head ohne Bibliotheks-Kamm + runder Segelkamm (steigt vorne aus dem Schnabel auf, Bogen über
    den Schädel, Strahlen), Hinterhauptsstachel nach hinten, Hakenschnabel."""
    hk = pterosaur_head(d, crest="none", teeth=False, **kw)
    xt = hk.X(2.45)                              # Schnabelspitze (kopf-lokal, gestreckt)
    # Segel: Säulen von vorne (über dem Schnabel) nach hinten, Oberkante als Halbbogen
    x_front, x_back = xt - 0.2, -0.45
    # Oberkante (Höhe über z=0.4) von vorne nach hinten: steiler Anstieg aus dem Schnabel, runder Scheitel,
    # flacher Abfall nach hinten zum Stachel
    prof = (0.22, 0.62, 0.98, 1.24, 1.38, 1.4, 1.28, 1.02, 0.66)
    n = len(prof)
    w = (x_front - x_back) / n
    tops = []
    for i, ph in enumerate(prof):
        x = x_front - w * (i + 0.5)
        top = 0.4 + ph * sail_h
        base = 0.16 if x > 0.55 else 0.36
        h = max(0.12, top - base)
        tops.append((x, top))
        hk.box(f"sail{i}", (w + 0.02, 0.06, h), (x, 0, base + h / 2), "gd", stretch=False)
        if i in (2, 4, 6):                        # Strahlen auf beiden Seiten
            for side, s in SIDES:
                hk.box(f"ray{side}{i}", (0.06, 0.02, h * 0.78), (x, s * 0.04, base + h * 0.45), "gdd",
                       stretch=False, lod=LOD_DETAIL)
        if i in (3, 5):
            for side, s in SIDES:
                hk.box(f"rayl{side}{i}", (0.05, 0.02, h * 0.55), (x, s * 0.04, base + h * 0.5), "gl",
                       stretch=False, lod=LOD_DETAIL)
    # dunkle Oberkante des Segels entlang des Bogens
    edge_pts = [(x_front + 0.02, 0.4 + 0.05 * sail_h)] + tops[1::2] + [(x_back - 0.02, tops[-1][1] - 0.15)]
    for j, ((xa, za), (xb, zb)) in enumerate(zip(edge_pts, edge_pts[1:])):
        L = math.hypot(xa - xb, za - zb)
        ang = math.degrees(math.atan2(za - zb, xa - xb))
        hk.box(f"sailedge{j}", (L + 0.06, 0.08, 0.06), ((xa + xb) / 2, 0, (za + zb) / 2), "gdd",
               rot_=pitch(ang), stretch=False)
    xc, H = tops[5][0], prof[5] * sail_h
    # Hinterhauptsstachel nach hinten
    e = math.radians(8)
    dirl = (-math.cos(e), 0.0, math.sin(e))
    p0 = (-0.05, 0.0, 0.42)
    p1 = vadd(p0, vmul(dirl, 0.6 * prong))
    hk.box("prong", (0.66 * prong, 0.08, 0.1), vmul(vadd(p0, p1), 0.5), "gd", rot_=pitch(-8), stretch=False)
    hk.pyramid("prongt", (0.09, 0.07, 0.35 * prong), vadd(p1, vmul(dirl, 0.15 * prong)), "gdd",
               rot_=rot_to_dir(dirl), stretch=False)
    # Hakenschnabel: Haken nach unten am Oberschnabel, Spitze am Unterschnabel nach oben
    hk.box("hookup", (0.2, 0.1, 0.16), (2.05, 0, 0.0), "bd")
    hk.box("hookup2", (0.1, 0.07, 0.14), (2.13, 0, -0.09), "w")
    hk.box("hookdn", (0.16, 0.09, 0.12), (2.0, 0, -0.1), "bd", jaw=True)
    hk.box("hookdn2", (0.08, 0.07, 0.1), (2.09, 0, -0.02), "w", jaw=True)
    hk.set_anchor("crest_top", (xc, 0, 0.4 + H), stretch=False)
    return hk


RECIPE = dict(
    id="Tapejara",
    plan="Pterosaur",
    base_scale=1.05,               # Grösse: einzige Stellschraube (mittelgross; Laufzeit-Faktor kommt aus Config)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=2, n_neck=2, tail_len=0.35, body_len=1.05, neck_len=0.85,
                        hip_x=-0.45, back_z=1.9, body_rise=0.12, body_curve=1.0, body_w=0.66, body_h=0.6,
                        tail_base=0.3, tail_end=0.1, tail_lift=-0.05, tail_bend=1.0,
                        neck_angle=50, neck_bend=-34, neck_w=0.42, neck_end=0.36),
        tail_joints=1, belly_from=1, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(tapejara_head, scale=0.95, beak_len=0.55, width=1.1, height=1.1, tilt=-6, jaw_open=8, sail_h=1.0,
           prong=1.0),
    limbs=[
        C(membrane_wings, span=3.9, wrist=0.42,
          chords=((0.0, 1.85), (0.42, 1.3), (0.7, 1.05), (0.88, 0.72), (1.0, 0.38)),
          sweep=0, sweep_out=10, dihedral=18, dihedral_out=-30, panels=(4, 6), tip_spike=0.0, bone=0.13, scallop=0.18,
          roles=dict(membrane="gl", membrane2="g", vein="gdd", bone="gd", edge="gdd", tip="gdd")),
        C(biped_legs, stride=(-52, -62), scale=0.55, thick=1.0, knee=-22, ankle=45, foot="webbed", toes=4,
          claws=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.1, u_to=0.7, n=2, length=0.2, width=0.1, sides=False, top=True),
    ],
)


def build():
    return assemble(RECIPE)
