"""Nodocastor – Hybrid aus Nodosaurus und Castoroides (Stärke: Biber-Panzer, Blocken wirkt stärker).
Bauplan Armored.

Konzept: "Panzer-Biber". Ein gedrungener Riesenbiber mit rundem Buckel-Rumpf, dicken Backen und orangen
Nagezähnen, über dessen Rücken die knöchernen Nodosaurus-Querbänder mit Knubbeln und Seitenstacheln laufen.
Der breite Kellenschwanz ist selbst gepanzert: Knochenknubbel oben und Stacheln am Rand – ein Schild, den er
zum Blocken vor sich hält.

Eltern-Merkmale:
- Nodosaurus: breite Querbänder aus Knochenplatten (Mittelplatte mit Knubbel + Seitenplatten) von Hals bis
  Schwanz, Seitenstacheln, Schulterstachel-Paare, Schädelhörnchen, cremefarbene Platten auf dunklem
  Blaugrün, orange Augen.
- Castoroides: runder Buckel-Rumpf auf kurzen Beinen mit grossen Schwimmfüssen, breiter Nagerkopf mit dicken
  Backen, kleinen Ohren, Schnurrhaaren und riesigen orangen Nagezähnen, Fellkragen, flacher geschuppter
  Kellenschwanz, Biberbraun.
Hybrid-Eigenheit: gepanzerte Kelle mit Randstacheln (Schild-Schwanz), Knochenbänder statt Rückenfell,
Schulterstacheln neben dem Fellkragen.
Stärke: Biber-Panzer – Blocken wirkt stärker.
Palette: Biberbraun (Castoroides) mit cremefarbenen Knochenplatten und dunkel blaugrüner Kelle (Nodosaurus),
orange Nagezähne, orange Augen.
"""
from lib import *
from hybrids._q5_tools import autolod, diet, mod, drop, recolor

CA = mod("Castoroides")
NO = mod("Nodosaurus")

PAL = palette(
    (0.46, 0.30, 0.17),            # g  Biberbraun
    light=(0.62, 0.45, 0.28),      # gl helles Fell: Backen, Fellbüschel, Kragen
    dark=(0.86, 0.82, 0.68),       # gd Knochen-Creme (Nodosaurus-Platten)
    darker=(0.14, 0.22, 0.24),     # gdd dunkles Blaugrün (Nodosaurus): Kelle, Seitenplatten, Nase
    belly=(0.72, 0.60, 0.44),
    belly_dark=(0.93, 0.56, 0.16), # bd orange Nagezähne (Castoroides)
    mouth=(0.78, 0.40, 0.42),
    teeth=(0.95, 0.93, 0.86),      # w  Knubbel, Stacheln, Krallen
    eye=(1.0, 0.55, 0.12),
)


def back_bands(d):
    """Nodosaurus-Querbänder (ohne die Fell-Büschel auf dem Rücken, die sie verdecken würden)."""
    drop(d, "tuft")
    NO.bands(d, n=7, size=0.42)


def armored_paddle(d):
    """Gepanzerte Kelle: je Segment zwei Knochenknubbel oben, Randstacheln links und rechts."""
    segs = d.spine.of("tail")
    for i, sg in enumerate(segs):
        f = sg.frame
        for k, lx in enumerate((-sg.L * 0.2, sg.L * 0.25)):
            if i == 0 and k == 0:
                continue
            d.box(f"pknp{i}{k}", (0.18, 0.18, 0.04), (lx, 0, sg.h / 2 + 0.05), "gd", sg.joint, frame=f,
                  lod=LOD_DETAIL)
            d.spike(f"pknb{i}{k}", 0.14, 0.16, f.p((lx, 0, sg.h / 2 + 0.06)), f.dir((0, 0, 1)), "w", sg.joint)
        for side, s in SIDES:
            d.spike(f"pedge{i}{side}", 0.12, 0.32, f.p((0, s * sg.w * 0.6, 0)), f.dir((-0.3, s * 1.0, 0.1)), "w",
                    sg.joint)


RECIPE = dict(
    id="Nodocastor",
    plan="Armored",
    base_scale=0.66,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=1, tail_len=1.5, body_len=2.5, neck_len=0.45, hip_x=-1.0,
                        back_z=1.35, body_rise=-0.05, body_curve=1.0, body_arch=0.25, body_w=1.55, body_h=1.15,
                        tail_base=0.8, tail_end=1.1, tail_lift=-0.7, tail_bend=0.7, tail_flat=0.18,
                        neck_angle=12, neck_w=1.0, neck_end=0.9),
        tail_joints=3, belly_from=3, hip_u=0.22, shoulder_u=0.82,
        stripes_on=(), scales_on=(), muscles_on=("body",), top_stripe=False,
    ),
    head=C(CA.rodent_head, scale=1.05, tilt=-6, jaw_open=6),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.62, thick=1.1, thigh=0.9, shin=0.8, meta=0.6, hip_a=10, knee=-50, ankle=55,
                    foot="webbed", toes=4, foot_len=1.7, toe_spread=1.3),
          front=dict(scale=0.57, thick=1.0, thigh=0.8, shin=0.8, meta=0.5, knee=20, ankle=-15, foot="claw",
                     toes=4, toe_spread=1.1)),
    ],
    features=[
        C(shoulder_spikes, n=2, u=0.82, length=0.8, base=0.15, out=80, back=25, up=10, spacing=0.45,
          body_role="gd", role="w", segs=1),
        C(horns, at=(-0.05, 0.3, 0.55), length=0.26, base=0.12, segs=1, up=-5, out=70, curve=0, role="gdd", tip_role="w"),
    ],
    extras=[CA.paddle_tail, CA.fur, back_bands, armored_paddle,
            recolor("bd", "incU", "incL"), recolor("b", "chin"), recolor("gl", "ftuft", "crantop", "muzzletop"),
            diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
