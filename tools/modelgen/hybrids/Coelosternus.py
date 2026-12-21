"""Coelosternus = Coelophysis + Liliensternus (Stärke: extrem schnell, wenig HP). Bauplan Raptor.

Konzept: Windhund-Sprinter. Ein federleichter, extrem gestreckter Läufer im vollen Sprint: Hals, Rumpf und
Peitschenschwanz bilden eine fast waagrechte Linie, die überlangen Beine greifen weit aus (eins vorne, eins
hinten), die Arme sind eng nach hinten an den Körper gelegt. Auf dem langen Schädel liegen zwei dünne Kammklingen,
die weit über den Hinterkopf nach hinten hinausragen wie ein Windschnitt-Spoiler.
Eltern-Merkmale:
  Coelophysis   – sehr schlanker Rumpf, dünner langer Hals, peitschenlanger Schwanz mit dunklen Ringen,
                  zarte Greifhände, blaugraue Farbe.
  Liliensternus – sehr lange niedrige Schnauze mit Knick, überlange Läuferbeine mit Afterkralle, Rückenfirst,
                  violette Töne mit dunklen Streifen.
Hybrid-Eigenheit: gestreckte Sprint-Haltung (Kopf vorne tief, Hals fast waagrecht), Doppelkamm als zwei nach
hinten auslaufende Klingen, längs laufende "Rennstreifen" an den Flanken statt Querbändern.
Unterschied zu Thylacophysis (Pelz-Katzenkopf, S-Hals) und Scelidostern (Panzerkegel, aufrecht): glatter,
gestreckter Körper ohne Anbauten, nur Klingen-Kamm und Rennstreifen.
Palette: Blaugrau (Coelophysis) mit violetten Rennstreifen und Kamm (Liliensternus), dunkle Schwanzringe.
"""
from lib import *
from hybrids._q2_tools import autolod, diet, ring_bands


PAL = palette(
    (0.46, 0.60, 0.70),            # g  Blaugrau (Coelophysis)
    light=(0.66, 0.80, 0.88),      # gl Hellblau: Muskelflächen
    dark=(0.48, 0.34, 0.70),       # gd Violett (Liliensternus): Kamm, Rennstreifen
    darker=(0.18, 0.14, 0.32),     # gdd Dunkelviolett: Ringe, Kanten
    belly=(0.95, 0.93, 0.86),
    mouth=(0.88, 0.42, 0.50),
    eye=(0.98, 0.62, 0.10),
)


def blade_crest(d, length=2.0, h=0.34):
    """Doppelkamm als zwei dünne Klingen: niedrig auf der Schnauze, steigen nach hinten an und laufen weit über
    den Hinterkopf hinaus (Windschnitt)."""
    hk = d.head
    sc = hk.scale
    for side, s in SIDES:
        y = 0.13 * s
        pts = [(1.55, 0.3), (1.05, 0.42), (0.5, 0.56), (-0.05, 0.66)]
        for k, ((xa, za), (xb, zb)) in enumerate(zip(pts, pts[1:])):
            hh = h * (0.6 + 0.4 * k)
            pa, pb = hk.p((xa, y, za)), hk.p((xb, y, zb))
            d.beam(f"blade{side}{k}", pa, pb, 0.045 * sc, hh * sc, "gd", hk.joint, up=hk.dir((0, 0, 1)), extend=0.03)
            d.beam(f"bladee{side}{k}", vadd(pa, hk.dir((0, 0, hh * sc * 0.5))), vadd(pb, hk.dir((0, 0, hh * sc * 0.5))),
                   0.055 * sc, 0.04 * sc, "gdd", hk.joint, up=hk.dir((0, 0, 1)),
                   lod=LOD_CORE if k == 2 else LOD_DETAIL)
        tail0 = hk.p((-0.05, y, 0.66))
        d.spike(f"bladet{side}", (0.2 * h * sc * 4, 0.045 * sc), length * 0.5 * sc, tail0,
                hk.dir((-1.0, s * 0.12, 0.12)), "gd", hk.joint)


def sprint_legs(d, **kw):
    """Sprint-Pose: linkes Bein greift weit vor, rechtes stösst hinten ab (nach Gallovi.sprint_legs)."""
    from lib.limbs import _default_hip
    hip = _default_hip(d)
    poses = {"L": dict(hip_a=38, knee=-58, ankle=70), "R": dict(hip_a=-22, knee=-50, ankle=92)}
    for side, s in SIDES:
        res = leg(d, side, s, (hip[0], s * abs(hip[1]), hip[2]), **poses[side], **kw)
        d.anchors[f"foot_{side}"] = res["foot"]


def race_stripes(d):
    """Längs laufende Rennstreifen an den Flanken (Rumpf + Schwanzwurzel + Hals) und Rückenstrich."""
    for kind, us in (("body", (0.2, 0.5, 0.8)), ("tail", (0.88,)), ("neck", (0.3, 0.7))):
        for i, u in enumerate(us):
            q = along(d, kind, u)
            fr = Frame(q["pos"], pitch(q["a"]))
            L = 0.62 if kind == "body" else 0.42
            for side, s in SIDES:
                d.box(f"rs{kind[0]}{side}{i}", (L, 0.03, q["h"] * 0.18), (0, s * (q["w"] / 2 + 0.012), q["h"] * 0.06),
                      "gd", q["joint"], frame=fr, lod=LOD_DETAIL if (kind == "neck" and i == 1) else LOD_CORE)


RECIPE = dict(
    id="Coelosternus", plan="Raptor", base_scale=0.95,
    palette=PAL,
    spine=spine_preset("basal", n_tail=7, tail_len=5.0, body_len=1.7, body_w=0.56, body_h=0.62, back_z=2.6,
                       body_rise=-0.05, body_curve=0.6, tail_base=0.36, tail_end=0.05, tail_lift=0.12,
                       tail_bend=0.6, n_neck=3, neck_len=1.55, neck_w=0.3, neck_end=0.25, neck_angle=22,
                       neck_bend=-8, profile="keel", keel_h=0.22, stripes_on=(), scales_on=("tail",),
                       scale_size=0.6),
    head=C(basal_skull, scale=0.6, snout=1.38, height=0.88, width=0.82, jaw_open=14, tilt=-6, eye_size=1.1),
    limbs=[
        C(arms, style="grasp3", spread=0.36, length=0.95, thick=0.62, claw_len=1.0, upper_a=-112, lower_a=-168,
          hand_a=-10),
        C(sprint_legs, style="runner", scale=1.12, thick=0.72, shin=1.08, meta=1.12, foot="claw", toes=3,
          dew=True),
    ],
    features=[],
    extras=[blade_crest, race_stripes,
            ring_bands((("tail", 0.08), ("tail", 0.22), ("tail", 0.36), ("tail", 0.5), ("tail", 0.64)),
                       role="gdd", width=0.1),
            diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
