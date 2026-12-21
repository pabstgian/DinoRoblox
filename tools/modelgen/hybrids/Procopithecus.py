"""Procopithecus – Hybrid aus Procoptodon und Gigantopithecus (Stärke: Box-Kombo, oft zwei Treffer pro
Angriff). Bauplan Ornithopod (Zweibeiner, Arme über arms()).

Konzept: "Box-Känguru-Affe": aufrecht auf den riesigen Sprungbeinen des Riesenkängurus, gestützt auf den
dicken Schwanz, die Arme in Boxer-Deckung vor der Brust: dicke Affen-Fellarme mit grossen geballten Fäusten.
Darüber ein Menschenaffen-Kopf mit Überaugenwulst, Backenwülsten und Bart – aber mit den langen,
aufgestellten Känguru-Ohren.

Eltern-Merkmale:
- Procoptodon: lange Sprungbeine mit langem Fuss und einer grossen Zehe, dicker Stützschwanz mit dunkler
  Spitze, aufrechter Rumpf mit hellem Bauch und Beutelsaum, dunkler Rückenstreifen, lange aufgestellte Ohren
  mit dunklen Spitzen, Sandbraun.
- Gigantopithecus: grosser Affenkopf mit Scheitelkamm, flachem Gesicht, schwerem Überaugenwulst,
  Backenwülsten, Backen- und Kinnbart, vorstehendem Maul mit Eckzähnen; dicke Fellarme mit grossen Händen,
  orange-rotes Zottelfell.
Hybrid-Eigenheit: Boxer-Haltung: Oberarme nach vorne, Unterarme hochgeklappt, riesige Fäuste mit dunklen
Knöcheln vor dem Kinn (Box-Kombo); Affengesicht mit Kängurulöffeln.
Palette: Affen-Orangerot an Kopf, Armen und Rücken, Känguru-Sand mit hellem Bauch an Rumpf, Beinen und Schwanz.
"""
import re

from lib import *
from hybrids._q4_tools import autolod, diet, mod

PRO = mod("Procoptodon")
GIG = mod("Gigantopithecus")


def ape_roo_head(d, scale=0.95, tilt=0.0, jaw_open=8.0):
    """Gigantopithecus-Kopf mit den langen, aufgestellten Procoptodon-Ohren."""
    hk = GIG.ape_head(d, scale=scale, tilt=tilt, jaw_open=jaw_open)
    for side, s in SIDES:
        er = rot(roll(-16 * s), pitch(-14))
        hk.box(f"rear{side}", (0.09, 0.26, 0.66), (-0.14, 0.3 * s, 1.18), "gl", stretch=False, rot_=er)
        hk.box(f"rearin{side}", (0.04, 0.16, 0.46), (-0.08, 0.31 * s, 1.16), "p", stretch=False, rot_=er,
               lod=LOD_DETAIL)
        hk.box(f"reartip{side}", (0.1, 0.22, 0.16), (-0.18, 0.36 * s, 1.5), "gdd", stretch=False, rot_=er)
    return hk


def boxer_fists(d):
    """Affenarme in Boxer-Deckung: Fellärmel an Ober- und Unterarm, Ellbogen-Zotteln, riesige geballte Fäuste
    mit dunklen Knöcheln und Daumen."""
    for side, s in SIDES:
        S = d.joints[f"ArmUpper{side}"].pivot
        E = d.anchors[f"elbow_{side}"]
        W = d.anchors[f"hand_{side}"]
        ua, la = f"ArmUpper{side}", f"ArmLower{side}"
        d.box(f"delt{side}", (0.5, 0.42, 0.48), vadd(S, (0.0, 0.05 * s, 0.0)), "g", ua)
        d.beam(f"sleeve{side}", vlerp(S, E, 0.15), vlerp(S, E, 0.95), 0.44, 0.46, "g", ua)
        d.beam(f"fsleeve{side}", vlerp(E, W, 0.05), vlerp(E, W, 0.85), 0.4, 0.42, "g", la)
        d.box(f"uhair{side}", (0.16, 0.34, 0.34), vadd(vlerp(S, E, 0.55), (0.0, 0.0, -0.26)), "gd", ua)
        d.box(f"elbfur{side}", (0.26, 0.36, 0.26), vadd(E, (-0.08, 0, -0.12)), "gd", la)
        fist = vadd(W, (0.06, 0, 0.12))
        d.box(f"fist{side}", (0.44, 0.42, 0.46), fist, "bd", la)
        d.box(f"knuck{side}", (0.08, 0.38, 0.3), vadd(fist, (0.24, 0, 0.06)), "gdd", la)
        d.box(f"thumbf{side}", (0.26, 0.1, 0.12), vadd(fist, (0.08, -0.2 * s, -0.12)), "bd", la)
        d.box(f"cuff{side}", (0.2, 0.46, 0.46), vadd(W, (-0.12, 0, 0.0)), "gdd", la, lod=LOD_DETAIL)


def back_fur(d):
    """Orange-rotes Affenfell auf Nacken und Rücken (Gigantopithecus), Brust bleibt Känguru-hell."""
    for k, u in enumerate((0.35, 0.75)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"bfur{k}", (0.62, q["w"] * 0.86, 0.2), (0, 0, q["h"] / 2 + 0.04), "g", q["joint"], frame=fr)
        for side, s in SIDES:
            d.box(f"shag{k}{side}", (0.5, 0.08, q["h"] * 0.5), (-0.05, s * (q["w"] / 2 + 0.03), q["h"] * 0.12),
                  "gd", q["joint"], frame=fr)
    q = along(d, ("neck",), 0.5)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("nape", (0.5, q["w"] * 1.1, q["h"] * 0.9), (0, 0, 0.08), "g", q["joint"], frame=fr)


def roo_skin(d):
    """Rumpf, Beine und Schwanz in Känguru-Sand (Rolle gl), Kopf, Arme und Rückenfell bleiben Affenfell (g)."""
    for p in d.parts:
        if p.role == "g" and (p.joint.startswith(("Tail", "LegUpper", "LegLower", "Foot"))
                              or (p.joint == "Body" and re.match(r"s\d", p.name))):
            p.role = "gl"
        if p.name == "pouch":
            p.role = "b"


PAL = palette(
    (0.72, 0.34, 0.14),            # g  orange-rotes Affenfell (Gigantopithecus)
    light=(0.74, 0.50, 0.30),      # gl Känguru-Sandbraun (Procoptodon): Rumpf, Beine, Schwanz, Ohren
    dark=(0.46, 0.20, 0.09),       # gd dunkle Fellsträhnen, Rückenstreifen
    darker=(0.20, 0.12, 0.08),     # gdd Knöchel, Ohrspitzen, Schwanzspitze, Augenhöhlen
    belly=(0.93, 0.86, 0.72),      # b  heller Känguru-Bauch, helles Gesicht
    belly_dark=(0.30, 0.22, 0.18), # bd dunkle Haut: Fäuste, Lippen, Nase, Backenwülste
    mouth=(0.80, 0.38, 0.40),
    teeth=(0.95, 0.92, 0.84),
    eye=(0.42, 0.25, 0.12),
)

RECIPE = dict(
    id="Procopithecus",
    plan="Ornithopod",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=2.6, body_len=1.2, neck_len=0.55, hip_x=-0.4,
                        back_z=1.75, body_rise=1.9, body_curve=1.0, body_arch=-0.08, body_w=1.35, body_h=1.25,
                        tail_base=0.66, tail_end=0.2, tail_lift=-1.2, tail_bend=0.55, neck_angle=60, neck_bend=-25,
                        neck_w=0.72, neck_end=0.62),
        tail_joints=3, neck_joints=1, belly_from=2, hip_u=0.12, shoulder_u=0.82,
        stripes_on=(), scales_on=(), muscles_on=("body",), roles=dict(belly_line="gl"),
    ),
    head=C(ape_roo_head, scale=1.1, tilt=-4, jaw_open=8),
    limbs=[
        C(biped_legs, stride=(57, 53), scale=1.0, thick=1.05, thigh=1.0, shin=1.45, meta=2.1, knee=-118,
          ankle=150, foot="claw", toes=1, dew=False, foot_len=1.5),
        C(arms, style="long", length=1.35, thick=1.6, claws=0, upper_a=-30, lower_a=50, hand_a=0),
    ],
    features=[],
    extras=[PRO.roo_body, roo_skin, back_fur, boxer_fists, diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
