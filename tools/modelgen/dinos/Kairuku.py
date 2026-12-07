"""Kairuku (Kairuku grebneffi) – Riesenpinguin, Oligozän Neuseelands (ca. 27 Mio. Jahre), etwa 1,3 m gross,
schlanker und höher gebaut als heutige Kaiserpinguine.

Formmerkmale:
- steht AUFRECHT: Wirbelsäule fast senkrecht, schlanker Tropfen-Körper, kurzer steifer Schwanz hinten unten
- langer, spitzer, dolchartiger Schnabel (deutlich länger als bei heutigen Pinguinen) mit orangem Streifen
- schmale, steife Flossenflügel hängen seitlich herab (Avian-Flügel, kurz und ohne Federfächer)
- kurze Beine, breite Schwimmfüsse mit Krallen
- Frack-Muster: schwarzer Rücken, Kopf und Flossen, weisse Vorderseite und Flanken, oranger Ohrfleck
Bauplan Avian (flugunfähig, kleine Flügel).
"""
from lib import *


def tuxedo(d):
    """Weisse Vorderseite: breites Brustfeld (vorne = lokal -Z, weil die Wirbelsäule senkrecht steht) und weisse
    vordere Flankenhälften an Rumpf und Hals; dunkler Rückenmantel bleibt hinten."""
    for sg in d.spine.of("body") + d.spine.of("neck"):
        d.box(f"chest{sg.idx}", (sg.L * 0.94, sg.w * 0.9, 0.05), (0, 0, -sg.h / 2 - 0.045), "b", sg.joint,
              frame=sg.frame)
        for side, s in SIDES:
            d.box(f"flankw{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.5), (0, s * (sg.w / 2 + 0.01), -sg.h * 0.24),
                  "b", sg.joint, frame=sg.frame)


def penguin_head(d):
    """Oranger Ohrfleck, weisses Kinn, oranger Schnabelstreifen, dunkle Kappe."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"earpatch{side}", (0.4, 0.04, 0.28), (0.0, s * 0.245, 0.24), "am", stretch=False)
        hk.box(f"earpatch2{side}", (0.16, 0.04, 0.26), (-0.12, s * 0.24, 0.08), "am", stretch=False, lod=LOD_DETAIL)
        hk.box(f"bstripe{side}", (0.9, 0.03, 0.05), (1.15, s * 0.085, -0.04), "am", jaw=True)
        hk.box(f"brow{side}", (0.34, 0.04, 0.05), (0.18, s * 0.245, 0.4), "gl", stretch=False)
        hk.box(f"bnos{side}", (0.14, 0.03, 0.03), (0.75, s * 0.1, 0.25), "k")
    hk.box("chin", (0.4, 0.34, 0.06), (0.1, 0, -0.1), "b", stretch=False)
    hk.box("cap", (0.5, 0.4, 0.06), (0.15, 0, 0.5), "gdd", stretch=False)


def tail_feathers(d):
    """Kurzer steifer Stossfeder-Fächer am Schwanz."""
    q = along(d, "tail", 0.2)
    fr = Frame(q["pos"], pitch(q["a"]))
    for k, y in enumerate((-0.12, 0.0, 0.12)):
        d.box(f"tfeath{k}", (0.42, 0.1, 0.04), (-0.2, y, 0.0), "gd" if k != 1 else "gdd", q["joint"], frame=fr,
              rot=yaw(y * 120))


def flipper_white(d):
    """Weisse Flossen-Unterseite (Innenkante) an den Flügeln."""
    for side, s in SIDES:
        S = d.joints[f"Wing{side}"].pivot
        W = d.joints[f"WingTip{side}"].pivot
        tip = d.anchors[f"wing_tip_{side}"]
        d.beam(f"fwhite{side}", vadd(S, (-0.06, s * 0.02, -0.05)), vadd(W, (-0.08, s * 0.03, 0.0)), 0.16, 0.05, "b",
               f"Wing{side}")
        d.beam(f"fwhite2{side}", vadd(W, (-0.08, s * 0.03, 0.0)), vadd(tip, (-0.02, s * 0.02, 0.04)), 0.1, 0.05, "b",
               f"WingTip{side}")


PAL = palette(
    (0.20, 0.24, 0.30),            # g  dunkles Schieferblau (Rücken, Flossen)
    light=(0.40, 0.46, 0.55),      # gl hellere Rückenfedern
    dark=(0.11, 0.13, 0.17),
    darker=(0.05, 0.05, 0.07),     # gdd schwarze Kappe, Schnabel
    belly=(0.97, 0.97, 0.95),      # b  weisse Brust
    belly_dark=(0.80, 0.82, 0.84),
    mouth=(0.88, 0.50, 0.50),
    teeth=(0.92, 0.88, 0.78),      # w  Krallen, Glanzpunkt
    eye=(0.98, 0.60, 0.12),        # am oranges Auge, Ohrfleck, Schnabelstreifen
)

RECIPE = dict(
    id="Kairuku",
    plan="Avian",
    base_scale=0.6,                # Riesenpinguin, aber nur ~1,3 m: im Spiel ein kleines Tier
    palette=PAL,
    spine=dict(
        path=dict(
            # aufrecht: kurzer Schwanz hinten unten, Rumpf fast senkrecht, Hals oben leicht nach vorne
            pts=[(-0.95, 0.42), (-0.66, 0.6), (-0.38, 0.85),               # Schwanz
                 (-0.3, 1.55), (-0.18, 2.3), (-0.02, 2.95),                # Rumpf
                 (0.1, 3.3), (0.2, 3.58)],                                 # Hals
            wh=[(0.22, 0.14), (0.48, 0.36),
                (1.02, 1.08), (1.04, 1.06), (0.86, 0.84),
                (0.62, 0.6), (0.52, 0.52)],
            n_tail=2, n_body=3, n_neck=2),
        tail_joints=1, belly_from=2, hip_u=0.08, shoulder_u=0.8, stripes_on=(), scales_on=(), muscles_on=(),
    ),
    head=C(pterosaur_head, scale=0.7, beak_len=1.05, width=1.2, height=1.1, tilt=4, jaw_open=8, crest="none",
           beak_role="gdd", eye_size=0.7),
    limbs=[
        C(wings, style="membrane", span=1.55, chord=0.48, sweep=-6, dihedral=-72, wrist=0.5, panels=(2, 2),
          claws=0, bone=0.1, roles=dict(bone="g", edge="gl", membrane="g", membrane2="gd", vein="gdd")),
        C(biped_legs, hip=(-0.28, 0.3, 0.92), stride=(8, -6), scale=0.42, thick=1.0, knee=-30, ankle=40,
          foot="webbed", toes=3, claws=True, foot_len=1.4, toe_spread=1.3),
    ],
    features=[
        C(spots, kinds=("body", "neck"), n=14, size=0.13, role="gl", seed=3, sides=False, top=True),
    ],
    extras=[tuxedo, penguin_head, tail_feathers, flipper_white],
)


def build():
    return assemble(RECIPE)
