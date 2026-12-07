"""Plesiorex = Plesiosaurus + Tyrannosaurus rex ("Panzer-Schwan"). Bauplan MarineReptile.

Konzept: breiter Plesiosaurier-Rumpf unter einem gewölbten Schildkrötenpanzer, daraus steigt ein sehr langer,
fast senkrechter Schwanenhals, der sich oben nach vorne biegt; ganz oben sitzt ein für den Hals übergrosser
Rex-Schädel, der von oben herab zubeisst (Fernbiss). Vier grosse Flügel-Paddel, Stummelschwanz mit Rautenflosse.

Eltern-Merkmale:
- Plesiosaurus: breiter flacher Tropfen-Rumpf, vier grosse Paddelflossen (X von oben), langer Hals,
  kurzer Schwanz mit kleiner Rautenflosse, helles Flankenband.
- T. rex: tyrant_skull (tiefer Kasten, Wangenflügel, Augenhöcker, Augen nach vorn, Bananenzähne),
  Rex-Fusskrallen (3 grosse Krallen) an den Hinterflossen, Nacken-Muskelwülste am Halsansatz.
Hybrid-Eigenheit: Schildkrötenpanzer (Rückenschild mit Mittelkiel, Wirbelplatten und Randplatten) auf einem
Schwimmer + senkrecht aufgestellter S-Hals.
Stärke "Fernbiss": der Hals bringt den Kopf hoch über und weit vor den Körper.
Palette: Meergrün mit schildpatt-braunem Panzer, bernsteinfarbenes Auge.
"""
from lib import *

PAL = palette(
    (0.28, 0.52, 0.44),            # g  Meergrün
    light=(0.48, 0.72, 0.60),
    dark=(0.62, 0.40, 0.20),       # gd Schildpatt-Braun (Panzer, Streifen)
    darker=(0.28, 0.16, 0.09),     # gdd Panzer-Fugen, Randplatten
    belly=(0.95, 0.90, 0.66),
    belly_dark=(0.78, 0.72, 0.50),
    mouth=(0.86, 0.40, 0.42),
    eye=(1.0, 0.66, 0.10),
)


def carapace(d):
    """Gewölbter Rückenpanzer über dem Rumpf: 3 Schichten, Mittelkiel (Satteldach), 3 Wirbelplatten,
    Rippenplatten links/rechts und eine Reihe Randplatten."""
    q = along(d, "body", 0.5)
    a = q["a"]
    top = vadd(q["pos"], R(a, (0, 0, q["h"] / 2 - 0.1)))
    fr = Frame(top, pitch(a))
    L, W = 3.2, 2.7
    d.box("shell0", (L, W, 0.3), (0, 0, 0.15), "gd", "Body", frame=fr)
    d.box("shell1", (L * 0.82, W * 0.8, 0.28), (0, 0, 0.42), "gd", "Body", frame=fr)
    d.box("shell2", (L * 0.6, W * 0.56, 0.22), (0, 0, 0.66), "gd", "Body", frame=fr)
    d.gable("shellkeel", (L * 0.55, W * 0.3, 0.22), (0, 0, 0.88), "gdd", "Body", frame=fr)
    for k, x in enumerate((-0.62, 0.0, 0.62)):
        d.box(f"vert{k}", (0.5, 0.62, 0.05), (x, 0, 0.78), "gl", "Body", frame=fr, lod=LOD_CORE if k == 1 else LOD_DETAIL)
    for sd, s in SIDES:
        for k, x in enumerate((-0.75, 0.05, 0.85)):
            d.box(f"cost{sd}{k}", (0.62, 0.05, 0.3), (x, s * W * 0.405, 0.42), "gdd", "Body", frame=fr,
                  lod=LOD_CORE if k == 1 else LOD_DETAIL)
        for k in range(5):
            x = -L * 0.42 + L * 0.84 * k / 4
            d.box(f"marg{sd}{k}", (0.5, 0.3, 0.1), (x, s * (W / 2 + 0.06), 0.06), "gdd", "Body", frame=fr,
                  rot=roll(-s * 12))
    for k, x in enumerate((-L / 2 - 0.08, L / 2 + 0.04)):
        d.box(f"margfb{k}", (0.22, W * 0.62, 0.12), (x, 0, 0.1), "gdd", "Body", frame=fr)


def flank_band(d):
    """Plesiosaurus-Gegenschattierung an den unteren Flanken."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.3), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.25),
                  "b", sg.joint, frame=sg.frame)


def rex_claws(d):
    """Drei grosse Rex-Krallen vorne an jeder Hinterflosse + Nacken-Muskelwülste am Halsansatz."""
    for sd, s in SIDES:
        j = f"FlipperBack{sd}"
        A = d.joints[j].pivot
        fr = Frame(A, rot(yaw(58 * s), roll(-12 * s)))
        for k in range(3):
            y = 1.05 + 0.3 * k
            d.add(f"fclaw{sd}{k}", "pyramid", (0.12, 0.1, 0.36), fr.p((0.28, s * y, 0.0)),
                  mmul(fr.r, rot_to_dir((1, 0.35 * s, 0.0))), "w", j)
    q = along(d, "neck", 0.06)
    fr = Frame(q["pos"], pitch(q["a"]))
    for sd, s in SIDES:
        d.box(f"neckm{sd}", (0.75, 0.07, q["h"] * 0.55), (0, s * (q["w"] / 2 + 0.02), 0), "gl", q["joint"], frame=fr)


from lib.core import mmul  # noqa: E402

RECIPE = dict(
    id="Plesiorex", plan="MarineReptile", base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=5, tail_len=1.7, body_len=2.9, neck_len=5.0, hip_x=-1.4,
                        back_z=1.2, body_rise=0.0, body_curve=1.0, body_arch=0.12, body_w=2.3, body_h=1.15,
                        tail_base=0.8, tail_end=0.16, tail_lift=-0.15, tail_bend=1.2, tail_flat=0.8,
                        neck_angle=88, neck_bend=-15, neck_w=0.78, neck_end=0.52),
        tail_joints=2, belly_from=1, hip_u=0.1, shoulder_u=0.88, stripes_on=("neck",), scales_on=(),
        muscles_on=(), top_stripe=False,
    ),
    head=C(tyrant_skull, scale=0.82, snout=1.05, width=0.95, height=1.0, tilt=-28, jaw_open=26, tooth_len=1.1,
           look=24),
    limbs=[C(flippers, front=dict(length=2.3, width=0.98, sweep=48, droop=14),
             back=dict(length=2.0, width=0.9, sweep=58, droop=12))],
    features=[
        C(tail_fin, style="paddle", height=0.7, length=0.7),
    ],
    extras=[carapace, flank_band, rex_claws],
)


def build():
    return assemble(RECIPE)
