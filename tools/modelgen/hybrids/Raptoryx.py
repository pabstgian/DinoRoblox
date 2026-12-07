"""Raptoryx = Velociraptor + Pteranodon (Stärke: fliegt, sehr schnell, weicht oft aus). Bauplan Avian.

Konzept: Sprung-Jäger. Ein schlanker Raptor steht auf langen Sichelkrallen-Beinen und reckt statt der Arme zwei
schmale, spitze Flughaut-Flügel steil nach oben (V-Stellung wie ein Drache kurz vor dem Absprung).
- Velociraptor: flacher langer raptor_skull mit gekrümmten Zähnen und grossem Auge, Beine style="raptor" mit
  angehobener Sichelkralle, steifer gerader Stabschwanz, Federkleid an Hals/Rumpf/Oberschenkel.
- Pteranodon: langer Klingenkamm nach hinten (Spitzhacken-Kopf), schmale spitze Flughaut-Flügel mit Knick am
  Handgelenk und Flügelspitzen-Dorn, orange Flughaut.
- Hybrid-Eigenheit: Flügel steil hochgestellt (kein Elternteil trägt Flügel so) und ein rautenförmiges
  Flughaut-Ruder am Ende des Stabschwanzes.
Palette: Nachtblau-Schiefer mit leuchtend orangen Flügeln und Kamm, helle Bauchseite, giftgrüne Augen.
"""
import math

from lib import *
from lib.core import mmul

PAL = palette(
    (0.28, 0.31, 0.44),            # g  Schiefer-Nachtblau
    light=(0.52, 0.58, 0.72),      # gl Federn hell, Muskelflächen
    dark=(0.96, 0.50, 0.14),       # gd Orange: Flughaut, Kamm, Streifen
    darker=(0.14, 0.12, 0.20),     # gdd Kanten, Adern, Schuppen
    belly=(0.93, 0.90, 0.82),
    belly_dark=(0.78, 0.70, 0.56),
    mouth=(0.86, 0.38, 0.44),
    eye=(0.70, 0.98, 0.22),        # am giftgrün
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
    """Flughaut-Flügel mit frei wählbarer Umrissform (Kopie aus Pteranodon.py, damit das Rezept selbstständig ist).
    Gelenke WingL/R (Schulter) und WingTipL/R (Handgelenk)."""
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
            d.box(f"wm{side}{i}", (c, y1 - y0 + 0.03, 0.04), fr.p((-c / 2, s * (y0 + y1) / 2, 0)), role, jj,
                  rot=fr.r)
            if i % 2 == 1 and i < len(slices) - 1:
                d.box(f"wv{side}{i}", (c * 0.9, 0.03, 0.05), fr.p((-c * 0.48, s * y1, 0.005)), ro["vein"], jj,
                      rot=fr.r, lod=LOD_DETAIL)
        d.anchors[f"wing_tip_{side}"] = tip
        d.anchors[f"wrist_{side}"] = W


def blade_crest(d, crest_len=1.0, crest_h=1.0, crest_up=8.0):
    """Pteranodon-Klingenkamm auf dem Raptor-Schädel: lange schmale Klinge nach hinten, helle Mittelbinde."""
    hk = d.head
    e = math.radians(crest_up)
    dirl = (-math.cos(e), 0.0, math.sin(e))
    p = (0.36, 0.0, 0.44)
    segs = ((0.5, 0.42), (0.48, 0.34), (0.45, 0.26), (0.4, 0.18))
    for i, (L, h) in enumerate(segs):
        L *= crest_len
        c = vadd(p, vmul(dirl, L / 2))
        hk.box(f"bcrest{i}", (L + 0.05, 0.1, h * crest_h), c, "gd", rot_=pitch(-crest_up), stretch=False)
        if i < 3:
            for side, s in SIDES:
                hk.box(f"bcrestb{side}{i}", (L * 0.8, 0.02, h * crest_h * 0.3), vadd(c, (0, s * 0.055, -0.02)),
                       "gdd", rot_=pitch(-crest_up), stretch=False, lod=LOD_DETAIL)
        p = vadd(p, vmul(dirl, L))
    hk.pyramid("bcrestt", (0.1, 0.08, 0.36 * crest_len), vadd(p, vmul(dirl, 0.15 * crest_len)), "gdd",
               rot_=rot_to_dir(dirl), stretch=False)


def tail_vane(d):
    """Rautenförmiges Flughaut-Ruder am Ende des Stabschwanzes (Hybrid-Eigenheit) + Federpaare davor."""
    q = along(d, "tail", 0.0)
    j = d.spine.last_tail_joint
    tip = d.anchors["tail_tip"]
    fr = Frame(tip, pitch(q["a"]))
    for k, (x, w, h) in enumerate(((0.32, 0.36, 0.05), (0.02, 0.5, 0.05), (-0.26, 0.34, 0.05))):
        for side, s in SIDES:
            d.box(f"vane{side}{k}", (0.32, w, h), (x, s * (w / 2 + 0.02), 0), "gd" if k != 1 else "gdd", j, frame=fr)
    d.add("vanetip", "pyramid", (0.14, 0.06, 0.45), fr.p((-0.55, 0, 0)), mmul(fr.r, rot_to_dir((-1, 0, 0))), "gdd", j)
    for k, u in enumerate((0.22, 0.4)):
        q2 = along(d, "tail", u)
        for side, s in SIDES:
            base = vadd(q2["pos"], R(q2["a"], (0, s * q2["w"] * 0.4, 0)))
            ln = 0.5 - 0.1 * k
            d.beam(f"tfan{side}{k}", base, vadd(base, R(q2["a"], (-ln * 0.8, s * ln * 0.55, 0.04))), 0.14, 0.035,
                   "gl", q2["joint"])


def pickaxe_crest(d):
    """Klingenkamm in Raptoryx-Grösse (länger und steiler als beim Pteranodon, ragt über die Flügelwurzel)."""
    blade_crest(d, crest_len=1.2, crest_h=1.0, crest_up=16.0)


RECIPE = dict(
    id="Raptoryx", plan="Avian", base_scale=0.95,
    palette=PAL,
    spine=spine_preset("raptor", tail_len=3.5, back_z=2.05, body_w=0.7, body_h=0.74, neck_angle=58,
                       neck_bend=-30, stripes_on=("body",), shoulder_u=0.72),
    head=C(raptor_skull, scale=0.6, snout=1.1, jaw_open=16, tilt=0, cheek_feathers=True,
           feather_roles=("gl", "gd")),
    limbs=[
        C(membrane_wings, span=3.5, wrist=0.38, chords=((0.0, 1.15), (0.38, 0.85), (0.7, 0.45), (1.0, 0.08)),
          sweep=16, sweep_out=24, dihedral=54, dihedral_out=12, panels=(3, 4), tip_spike=0.45, bone=0.11,
          roles=dict(membrane="gd", membrane2="gd", vein="gdd", bone="g", edge="gdd", tip="gdd")),
        C(biped_legs, style="raptor", stride=(20, -12), scale=0.86, thick=0.86, foot="claw", toes=3),
    ],
    features=[
        C(feather_coat, regions=("body", "neck", "thigh"), n=3, n_neck=2, n_thigh=2, rows=(62.0,),
          length=0.34, width=0.4, role="gl", role2="g"),
    ],
    extras=[pickaxe_crest, tail_vane],
)


def build():
    return assemble(RECIPE)
