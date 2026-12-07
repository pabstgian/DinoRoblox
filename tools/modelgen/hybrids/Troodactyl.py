"""Troodactyl = Troodon + Pterodactylus (Stärke: sieht gegnerische Spezials früher). Bauplan Pterosaur.

Konzept: Eulen-Flugsaurier. Ein winziger, fast senkrecht gehaltener Rumpf schwebt wie ein Kolibri; darauf sitzt
ein übergrosser Kopf (so lang wie der ganze Körper) mit Eulen-Gesichtsschleier und riesigen Augen.
- Troodon: riesige Augen mit hellem Gesichtsschleier, gewölbter Hirnschädel, Federkrause am Hals, Federschopf,
  dünne Beine mit Sichelkralle, Schwanzfächer.
- Pterodactylus: langer gerader Nadelzahn-Schnabel, kurze breite Flughaut-Flügel mit runden Spitzen (kein Knick),
  weicher Hautlappen auf dem Hinterkopf, lange dünne herabhängende Beine.
- Hybrid-Eigenheit: aufrechte Schwebe-Haltung (Rumpf ~55° steil) und Riesenkopf auf Mini-Körper; die Flügel
  sind nach vorne gepfeilt wie beim Rüttelflug.
Palette: Dämmerungs-Violett mit nachtblauer Flughaut, weissem Gesichtsschleier und zitronengelben Augen.
"""
from lib import *

PAL = palette(
    (0.46, 0.40, 0.62),            # g  Dämmerungs-Violett
    light=(0.80, 0.76, 0.92),      # gl Lavendel: Federkrause, Muskelflächen
    dark=(0.16, 0.26, 0.52),       # gd Nachtblau: Flughaut, Streifen, Hautlappen
    darker=(0.10, 0.10, 0.22),     # gdd Augenring, Kanten
    belly=(0.97, 0.96, 0.99),      # b  weisser Gesichtsschleier + Bauch
    belly_dark=(0.94, 0.62, 0.42), # bd Schnabel: Lachs
    mouth=(0.86, 0.42, 0.52),
    eye=(1.0, 0.92, 0.16),         # am zitronengelb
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
    """Flughaut-Flügel mit frei wählbarer Umrissform (Kopie aus Pterodactylus.py, damit das Rezept selbstständig
    ist). Gelenke WingL/R (Schulter) und WingTipL/R (Handgelenk)."""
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


def owl_head(d, **kw):
    """Pterodactylus-Nadelschnabel (pterosaur_head mit Zähnen, ohne Knochenkamm) + Troodon-Gesicht: gewölbter
    Hirnschädel, weisser Gesichtsschleier, riesige Augen mit dunklem Ring, weicher Hautlappen am Hinterkopf."""
    hk = pterosaur_head(d, crest="none", teeth=True, eye_size=0.5, **kw)
    hk.box("odome", (0.78, 0.66, 0.36), (0.12, 0, 0.6), "g", stretch=False)
    hk.box("odometop", (0.56, 0.48, 0.06), (0.1, 0, 0.8), "gd", stretch=False)
    hk.box("oback", (0.3, 0.62, 0.62), (-0.26, 0, 0.38), "g", stretch=False)
    for side, s in SIDES:
        y = 0.33
        hk.box(f"odisc{side}", (0.9, 0.03, 0.78), (0.22, s * y, 0.38), "b", stretch=False)
        hk.box(f"osock{side}", (0.52, 0.04, 0.5), (0.28, s * (y + 0.012), 0.4), "gdd", stretch=False)
        hk.box(f"oeye{side}", (0.42, 0.05, 0.4), (0.28, s * (y + 0.022), 0.4), "am", stretch=False)
        hk.box(f"opup{side}", (0.2, 0.06, 0.2), (0.3, s * (y + 0.03), 0.4), "k", stretch=False)
        hk.box(f"oshine{side}", (0.07, 0.065, 0.07), (0.2, s * (y + 0.034), 0.5), "w", stretch=False,
               lod=LOD_DETAIL)
        hk.box(f"odiscr{side}", (0.96, 0.035, 0.07), (0.2, s * (y + 0.004), 0.78), "gd", stretch=False,
               lod=LOD_DETAIL)
        hk.set_anchor(f"eye_{side}", (0.28, s * y, 0.4), stretch=False)
    # weicher Hautlappen (Pterodactylus) auf dem Hinterkopf, nach hinten auslaufend
    for i, (cx, L, h, z) in enumerate(((0.0, 0.3, 0.16, 0.82), (-0.26, 0.3, 0.2, 0.78), (-0.5, 0.22, 0.14, 0.7))):
        hk.box(f"lappet{i}", (L, 0.06, h), (cx, 0, z + h / 2 - 0.03), "gd", stretch=False)
    hk.set_anchor("skull_top", (-0.1, 0, 0.86), stretch=False)
    return hk


def tail_fan(d):
    """Troodon-Schwanzfächer am Stummelschwanz: Federn nach hinten-unten gespreizt."""
    q = along(d, "tail", 0.0)
    j = d.spine.last_tail_joint
    tip = d.anchors["tail_tip"]
    for k, (yy, zz) in enumerate(((0.0, -1.0), (0.45, -0.85), (0.8, -0.5))):
        for side, s in ((("", 0),) if k == 0 else SIDES):
            end = vadd(tip, R(q["a"], (-0.45, s * yy * 0.5, zz * 0.35)))
            d.beam(f"tfan{side}{k}", tip, end, 0.15, 0.035, "gl" if k % 2 == 0 else "gd", j)


RECIPE = dict(
    id="Troodactyl", plan="Pterosaur", base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=2, n_neck=2, tail_len=0.55, body_len=0.5, neck_len=0.7,
                        hip_x=-0.3, back_z=1.9, body_rise=0.72, body_curve=1.0, body_w=0.78, body_h=0.76,
                        tail_base=0.26, tail_end=0.12, tail_lift=-0.55, tail_bend=1.0,
                        neck_angle=62, neck_bend=-46, neck_w=0.36, neck_end=0.34),
        tail_joints=1, belly_from=1, hip_u=0.2, shoulder_u=0.82, stripes_on=("body",), scales_on=(),
        muscles_on=("body",),
    ),
    head=C(owl_head, scale=1.0, beak_len=1.05, width=0.95, height=0.95, tilt=-4, jaw_open=10),
    limbs=[
        C(membrane_wings, span=2.5, wrist=0.46, chords=((0.0, 1.05), (0.45, 1.0), (0.75, 0.8), (0.9, 0.56),
                                                         (1.0, 0.26)),
          sweep=-14, sweep_out=4, dihedral=34, dihedral_out=-4, panels=(3, 4), tip_spike=0.0, bone=0.1,
          roles=dict(membrane="gd", membrane2="g", vein="gdd", bone="gl", edge="gdd", tip="gdd")),
        C(biped_legs, stride=(-4, 10), scale=0.62, thick=0.6, thigh=1.05, shin=1.35, meta=1.3, knee=-16, ankle=30,
          foot="claw", toes=3, sickle=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=3, length=0.34, width=0.13, sides=True, top=True,
          spread=70, lift=-25, role="gl", role2="b"),
        C(feathers, region="body", u_from=0.2, u_to=0.9, n=2, length=0.36, width=0.14, spread=20, lift=-30,
          role="gl", role2="gd"),
        C(feather_crest, n=3, length=0.42, width=0.1, lift=40, role="gl", role2="gd"),
    ],
    extras=[tail_fan],
)


def build():
    return assemble(RECIPE)
