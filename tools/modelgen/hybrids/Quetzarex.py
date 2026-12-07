"""Quetzarex = Quetzalcoatlus + Tyrannosaurus rex ("Himmels-Giraffe"). Bauplan Pterosaur.

Konzept: Riesen-Azhdarchide im Vierfüssergang: er steht auf den gefalteten Flügeln (Handknöchel am Boden,
Flugfinger ragen als hohe Spitzen nach oben/hinten) und zwei dicken Rex-Säulenbeinen. Aus der schweren Rex-Brust
steigt ein langer, steifer Giraffenhals mit einem grossen Rex-Schädel, der nach unten schaut. Hinten ein langer,
dicker Rex-Schwanz. Unter Kiefer und Hals hängt ein grosser Kehlsack.

Eltern-Merkmale:
- Quetzalcoatlus: Vierfüssergang auf gefalteten Flügeln (M-Form von vorne), sehr langer steifer Hals mit
  Flaum-Federn oben, kleiner runder Knochenkamm hinten am Kopf, Riesengrösse.
- T. rex: tyrant_skull (tiefer Kasten, Augen nach vorn, Bananenzähne), Fass-Brust, Säulenbeine mit
  Keil-Muskel und Afterkralle, langer dicker Schwanz.
Hybrid-Eigenheit: Kehlsack unter Kiefer und Halsansatz (keiner der Eltern hat einen) + Rex-Schwanz an einem
Flugsaurier.
Stärke "riesiger Flieger mit viel HP": grösstes Modell der Gruppe (base_scale 1.3), massige Brust.
Palette: Dämmerungs-Indigo, fliederfarbene Flughaut, goldene Knochen, Kehlsack rot.
"""
from lib import *

PAL = palette(
    (0.31, 0.29, 0.44),            # g  Indigo
    light=(0.66, 0.62, 0.78),      # gl Flieder: Flughaut
    dark=(0.86, 0.66, 0.18),       # gd Gold: Flügelknochen, Kamm, Streifen
    darker=(0.15, 0.12, 0.22),
    belly=(0.92, 0.88, 0.80),
    belly_dark=(0.76, 0.70, 0.64),
    mouth=(0.86, 0.30, 0.34),      # p  Maul + Kehlsack
    eye=(0.45, 0.95, 0.55),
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
    """Flughaut-Flügel (wie in dinos/Quetzalcoatlus.py). Gelenke WingL/R (Schulter), WingTipL/R (Handgelenk)."""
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
        d.box(f"wknuck{side}", (bone * 1.8, bone * 1.8, bone * 1.5), W, ro["edge"], tj, rot=tf.r)
        for k in range(claws):
            d.spike(f"wclaw{side}{k}", 0.06, 0.15, vadd(W, wf.dir((0.06, s * 0.04 * (k - 1), -0.02 + 0.03 * k))),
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


def quetz_crest(d):
    """Kleiner runder Quetzalcoatlus-Knochenkamm auf dem Rex-Hinterkopf."""
    hk = d.head
    for i, (cx, L, h) in enumerate(((0.42, 0.28, 0.14), (0.16, 0.32, 0.24), (-0.1, 0.26, 0.18))):
        hk.box(f"qcrest{i}", (L, 0.1, h), (cx, 0, 0.86 + h / 2), "gd", stretch=False)


def throat_pouch(d):
    """Kehlsack: gestufte rote Haut unter dem Unterkiefer und am oberen Hals (hängt nach unten)."""
    hk = d.head
    hk.box("pouch0", (1.0, 0.56, 0.4), (0.55, 0, -0.66), "p", jaw=True)
    hk.box("pouch1", (0.7, 0.48, 0.34), (0.42, 0, -0.98), "p", jaw=True)
    hk.box("pouchl", (1.0, 0.36, 0.05), (0.6, 0, -0.46), "pd", jaw=True, lod=LOD_DETAIL)
    q = along(d, "neck", 0.88)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("npouch", (0.8, q["w"] * 0.8, 0.45), (0.0, 0, -q["h"] / 2 - 0.18), "p", q["joint"], frame=fr)
    d.box("npouchb", (0.6, q["w"] * 0.6, 0.06), (0.0, 0, -q["h"] / 2 - 0.42), "pd", q["joint"], frame=fr,
          lod=LOD_DETAIL)


def rex_chest(d):
    """Rex-Brustpaket und Muskelband am Schwanz."""
    q = along(d, "body", 0.8)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("chest", (0.6, q["w"] * 0.7, 0.18), (0.05, 0, -q["h"] / 2 - 0.2), "b", "Body", frame=fr)
    q = along(d, "tail", 0.85)
    fr = Frame(q["pos"], pitch(q["a"]))
    for sd, s in SIDES:
        d.box(f"caudo{sd}", (0.75, 0.05, q["h"] * 0.4), (0, s * (q["w"] / 2 + 0.015), -q["h"] * 0.08), "gl",
              q["joint"], frame=fr)


RECIPE = dict(
    id="Quetzarex", plan="Pterosaur", base_scale=1.3,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.0, body_len=1.6, neck_len=4.15, hip_x=-0.5,
                        back_z=2.15, body_rise=0.45, body_curve=1.0, body_w=1.2, body_h=1.2, tail_base=0.82,
                        tail_end=0.14, tail_lift=-0.25, tail_bend=1.3, neck_angle=59, neck_bend=-4, neck_w=0.66,
                        neck_end=0.5),
        tail_joints=3, belly_from=2, hip_u=0.15, shoulder_u=0.8, stripes_on=("body", "neck", "tail"),
        scales_on=(), muscles_on=(), profile="round", belly_drop=0.3,
    ),
    head=C(tyrant_skull, scale=0.95, snout=1.1, width=0.9, height=0.95, tilt=-34, jaw_open=12, look=24),
    limbs=[
        C(membrane_wings, span=5.6, wrist=0.5, chords=((0.0, 1.25), (0.5, 0.95), (0.7, 0.6), (1.0, 0.14)),
          sweep=-6, sweep_out=85, dihedral=-66, dihedral_out=122, panels=(4, 4), tip_spike=0.4, bone=0.17,
          roles=dict(membrane="gl", membrane2="g", vein="gdd", bone="gd", edge="gdd", tip="gdd")),
        C(biped_legs, style="pillar", stride=(-2, -12), scale=1.02, thick=0.92, knee=-30, ankle=40, foot="claw",
          toes=3, dew=True),
    ],
    features=[
        C(feathers, region="neck", u_from=0.05, u_to=0.85, n=4, length=0.22, width=0.1, sides=False, top=True),
    ],
    extras=[quetz_crest, throat_pouch, rex_chest],
)


def build():
    return assemble(RECIPE)
