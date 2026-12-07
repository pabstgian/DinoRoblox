"""Quetzamosa – Hybrid aus Quetzalcoatlus und Mosasaurus (Stärke: Bonus in Luft und Wasser). Bauplan Pterosaur.

Konzept: fliegende Seeschlange: ein langer, wellenförmig geschwungener Mosasaurus-Schlangenleib mit Zackenkamm
und grosser Haischwanz-Flosse fliegt an riesigen, V-förmig hochgeschlagenen Quetzalcoatlus-Flughautflügeln. Vorne
ein langer Hals mit dem Speerschnabel-Kopf samt Knochenkamm, unter dem Kiefer ein Kehlsack; statt Beinen nur
kleine Hinterflossen.

Eltern-Merkmale:
- Quetzalcoatlus: riesige Flughaut-Flügel mit Knöchel, Flugfinger und Fingerkrallen, langer steifer Hals,
  spitzer zahnloser Speerschnabel (Ober- und Unterschnabel) mit kleinem runden Knochenkamm.
- Mosasaurus: langer Schlangenleib mit hellem Flankenband, Haischwanz-Flosse (unterer Lappen grösser),
  Zackenkamm aus Rückenstacheln, Kehlsack, kleine Paddelflossen.
Hybrid-Eigenheit: ein Flieger mit Schlangenleib in Wellenform (Flugsaurier haben winzige Körper) und
Hinterflossen statt Beinen; die Flügel sind im Aufschlag (V-Form) gezeigt.
Eigene Palette: Kobaltblau mit Korallen-Flughaut und goldenen Knochen/Stacheln.
"""
from lib import *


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
    """Flughaut-Flügel mit Knick am Handgelenk (wie Quetzalcoatlus.membrane_wings). Gelenke WingL/R, WingTipL/R."""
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


def spear_head(d, **kw):
    """Quetzalcoatlus-Kopf: Speerschnabel oben + unten, kleiner runder Knochenkamm; dazu Mosasaurus-Kehlsack."""
    hk = pterosaur_head(d, crest="none", teeth=False, **kw)
    hk.pyramid("spearU", (0.1, 0.09, 0.42), (2.55, 0, 0.05), "bd", rot_=rot_to_dir((1, 0, -0.08)))
    hk.pyramid("spearL", (0.09, 0.08, 0.34), (2.32, 0, -0.04), "bd", rot_=rot_to_dir((1, 0, 0.05)), jaw=True)
    hk.box("ridge", (1.1, 0.08, 0.05), (1.4, 0, 0.27), "gdd", lod=LOD_DETAIL)
    for i, (cx, L, h) in enumerate(((0.32, 0.26, 0.12), (0.1, 0.3, 0.22), (-0.14, 0.26, 0.16))):
        hk.box(f"crest{i}", (L, 0.08, h), (cx, 0, 0.45 + h / 2), "gd", stretch=False)
    hk.box("gular", (0.8, 0.22, 0.2), (0.55, 0, -0.2), "b", jaw=True, stretch=False)
    hk.box("gularl", (0.7, 0.24, 0.04), (0.55, 0, -0.29), "bd", jaw=True, stretch=False, lod=LOD_DETAIL)
    hk.set_anchor("crest_top", (0.1, 0, 0.67), stretch=False)
    return hk


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken von Schwanz und Rumpf (Mosasaurus)."""
    for kind in ("tail", "body"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 2:
                continue
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                      "b", sg.joint, frame=sg.frame)


PAL = palette(
    (0.16, 0.30, 0.54),            # g  Kobaltblau
    light=(0.98, 0.55, 0.43),      # gl Korallen-Flughaut
    dark=(0.95, 0.72, 0.16),       # gd Gold: Flügelknochen, Zackenkamm, Streifen
    darker=(0.06, 0.10, 0.20),     # gdd Adern, Schuppen
    belly=(0.94, 0.92, 0.82),
    belly_dark=(0.90, 0.82, 0.58), # bd heller Horn-Schnabel
    mouth=(0.82, 0.38, 0.44),
    eye=(1.0, 0.30, 0.18),
)

RECIPE = dict(
    id="Quetzamosa",
    plan="Pterosaur",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=dict(
            # Schlangenleib in Wellenform (Schwanzspitze zuerst), Hals steigt nach vorne an
            pts=[(-6.1, 2.5), (-5.35, 2.12), (-4.6, 1.98), (-3.85, 2.14), (-3.1, 2.42), (-2.35, 2.52), (-1.6, 2.42),
                 (-0.6, 2.4), (0.4, 2.5), (1.3, 2.62),
                 (1.95, 3.0), (2.55, 3.4)],
            wh=[(0.18, 0.26), (0.3, 0.42), (0.44, 0.58), (0.58, 0.74), (0.72, 0.88), (0.85, 1.0),
                (0.95, 1.06), (1.0, 1.12), (0.9, 1.0),
                (0.6, 0.6), (0.48, 0.48)],
            n_tail=6, n_body=3, n_neck=2),
        tail_joints=4, belly_from=2, hip_u=0.15, shoulder_u=0.85, stripes_on=("tail", "body"), scales_on=(),
        muscles_on=(),
    ),
    head=C(spear_head, scale=1.15, beak_len=1.45, width=0.95, height=1.15, tilt=-12, jaw_open=8),
    limbs=[
        C(membrane_wings, span=5.0, wrist=0.45, chords=((0.0, 2.3), (0.45, 1.75), (0.75, 1.0), (1.0, 0.2)),
          sweep=10, sweep_out=28, dihedral=48, dihedral_out=-22, panels=(4, 4), tip_spike=0.45, bone=0.17,
          roles=dict(membrane="gl", membrane2="g", vein="gdd", bone="gd", edge="gdd", tip="gdd")),
        C(flippers, front=False, back=dict(length=0.9, width=0.42, sweep=60, droop=25)),
    ],
    features=[
        C(tail_fin, style="shark", height=1.7, length=1.4, thickness=0.12),
        C(back_plates, n=8, kinds=("tail", "body"), u_from=0.15, u_to=0.95, height=0.55, alternate=False,
          shape="spike", peak=0.55, min_h=0.5, role="gd", tip_role="gdd"),
    ],
    extras=[flank_band],
)


def build():
    return assemble(RECIPE)
