"""Dimorphavis = Dimorphodon + Argentavis (Stärke: Sturzflug, erster Treffer doppelt). Bauplan Avian.

Konzept: Papageitaucher-Kondor im Sturzflug. Ein riesiger Argentavis-Greifvogel mit gewaltigen, nach hinten
gepfeilten Schwingen (Stossflug-Haltung), aber mit dem riesigen, hohen Dimorphodon-Kopf: rostroter Schädel,
leuchtend gelber Papageitaucher-Schnabel voller Zähne. Hinter dem kurzen Fächerschwanz läuft ein langer dünner
Flugsaurier-Schwanz mit Rautenfähnchen aus.
Eltern-Merkmale:
  Dimorphodon – riesiger hoher Kopf (height 1.55), kurzer gelber Schnabel mit zwei Zahnarten, rostbraun,
                purpurbraune Flughaut, langer Schwanz mit Fähnchen.
  Argentavis  – gewaltige Federschwingen mit gespreizten Handschwingen-"Fingern" und weissem Deckfeder-Feld,
                weisse Halskrause, kurzer Fächerschwanz, gefiederte Hosen, kräftige Greiffüsse.
Hybrid-Eigenheit: Sturzflug-Haltung (Schwingen nach hinten gepfeilt, Kopf gesenkt), Zahn-Papageienkopf auf
Kondor-Körper, Flughaut-Streifen (purpur) an der Flügelhinterkante, Doppelschwanz (Fächer + Fähnchen-Peitsche).
Palette: Kondor-Schwarzbraun, rostroter Kopf und Hals, gelber Schnabel und Fähnchen, purpurne Handschwingen,
weisse Krause.
"""
from lib import *
from hybrids._q2_tools import autolod, diet, mod, tail_vane

ARG = mod("Argentavis")

PAL = palette(
    (0.22, 0.17, 0.18),            # g  Schwarzbraunes Gefieder (Argentavis)
    light=(0.78, 0.40, 0.22),      # gl Rostrot (Dimorphodon): Kopf, Hals, Läufe
    dark=(0.52, 0.26, 0.42),       # gd Purpurbraun (Dimorphodon-Flughaut): Handschwingen, Hautstreifen
    darker=(0.10, 0.07, 0.09),     # gdd Federspitzen, Augenhöhle
    belly=(0.95, 0.92, 0.88),      # b  weisse Halskrause + Deckfeder-Feld
    belly_dark=(0.98, 0.74, 0.12), # bd Papageitaucher-Gelb: Schnabel, Fähnchen
    mouth=(0.88, 0.36, 0.38),
    teeth=(0.95, 0.92, 0.80),
    eye=(0.55, 0.92, 0.40),
)


def tail_fan(d, u=0.85):
    """Kurzer Fächerschwanz (nach Argentavis.tail_fan) an der Schwanzwurzel; der dünne Schwanz läuft weiter."""
    q = along(d, "tail", u)
    base = q["pos"]
    for i in range(5):
        t = (i - 2) / 2.0
        end = vadd(base, R(q["a"], (-0.95 + 0.1 * abs(t), t * 0.62, -0.06 * abs(t) - 0.05)))
        d.beam(f"rect{i}", base, end, 0.24, 0.05, "g" if i % 2 == 0 else "gd", q["joint"])


def recolor(d):
    """Dimorphodon-Rost an Kopf und Hals (der nackte Kondor-Hals wird rostrot statt rosa)."""
    for p in d.parts:
        if p.joint in ("Head", "Jaw", "Neck2") and p.role in ("g", "bd") and not p.name.startswith(("beak", "jaw2")):
            p.role = "gl"


def skin_strips(d):
    """Flughaut-Streifen an der Flügelhinterkante (purpur), unter den Federn hervorschauend."""
    for side, s in SIDES:
        W, tip = d.anchors[f"wrist_{side}"], d.anchors[f"wing_tip_{side}"]
        sh = d.joints[f"Wing{side}"].pivot
        for k, (a, b, jj) in enumerate(((sh, W, f"Wing{side}"), (W, vlerp(W, tip, 0.6), f"WingTip{side}"))):
            pa, pb = vadd(a, (-1.25, 0, -0.06)), vadd(b, (-1.0 + 0.3 * k, 0, -0.06))
            d.beam(f"skin{side}{k}", pa, pb, 0.34, 0.04, "gd", jj)


RECIPE = dict(
    id="Dimorphavis", plan="Avian", base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=2, tail_len=2.6, body_len=2.0, neck_len=0.95, hip_x=-0.8,
                        back_z=2.2, body_rise=0.2, body_curve=1.0, body_arch=0.1, body_w=1.25, body_h=1.2,
                        tail_base=0.5, tail_end=0.06, tail_lift=-0.2, tail_bend=1.0, neck_angle=34, neck_bend=-40,
                        neck_w=0.62, neck_end=0.5),
        tail_joints=2, neck_joints=2, belly_from=2, hip_u=0.3, shoulder_u=0.78,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(pterosaur_head, scale=1.2, beak_len=0.55, width=1.15, height=1.55, tilt=-14, jaw_open=16, crest="none",
           teeth=True, eye_size=0.9),
    limbs=[
        C(wings, style="feather", span=3.8, chord=1.5, sweep=26, dihedral=10, wrist=0.4, claws=0, bone=0.16,
          feather_count=8, roles=dict(bone="g", feather="g", feather2="gd", tip="gdd", covert="b", edge="gl")),
        C(biped_legs, stride=(14, -8), scale=0.8, thick=0.95, thigh=0.9, shin=0.9, meta=0.85, foot="claw", toes=3,
          dew=True, foot_len=1.15, toe_spread=1.3),
    ],
    features=[],
    extras=[ARG.ruff, tail_fan, ARG.primaries, ARG.body_plumage, recolor, skin_strips,
            tail_vane(0.6, 0.45, role="bd", prof=(0.5, 1.0, 0.8, 0.4), prefix="flag"), diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
