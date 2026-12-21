"""Thylacophysis = Thylacoleo + Coelophysis (Stärke: schnelle Mehrfachtreffer mit Krallen). Bauplan Raptor.

Konzept: Beutellöwen-Läufer. Der zierliche, langbeinige Coelophysis-Körper mit langem S-Hals und Peitschenschwanz
trägt vorne einen kurzen, hohen, pelzigen Beutellöwen-Kastenkopf mit runden Ohren und Klingen-Schneidezähnen.
Rumpf und Schwanzwurzel sind mit Fell und dunklen Querstreifen bedeckt; die Arme enden in riesigen
Daumenkrallen.
Eltern-Merkmale:
  Thylacoleo  – Kastenkopf mit nach vorne gerichteten Augen, runden Ohren, Klingen-Schneidezähnen und
                Brechschere an der Wange; Fellmantel mit dunklen Tigerstreifen über Rücken und Hinterteil;
                dicke gebogene Daumenkralle an jeder Hand; oliv-graubraunes Fell.
  Coelophysis – sehr schlanker Rumpf, langer dünner S-Hals, peitschenlanger Schwanz mit dunklen Ringen,
                lange Läuferbeine (style="runner"), blaugraue Farbe.
Hybrid-Eigenheit: Säugetier-Kopf auf Echsen-Schlangenhals, pelziger Kragen am Halsansatz, Fellbeutel am Bauch.
Stärke "schnelle Mehrfachtreffer": zwei grosse Daumenkrallen + Biss, leichter Sprinter-Körper.
Palette: Oliv-Graubraun (Thylacoleo) über Blaugrau (Coelophysis), dunkelbraune Streifen, blaugraue Ringe.
"""
from lib import *
from hybrids._q2_tools import autolod, diet, mod, ring_bands

THY = mod("Thylacoleo")

PAL = palette(
    (0.56, 0.56, 0.44),            # g  Oliv-Graubraun (Fell)
    light=(0.62, 0.74, 0.76),      # gl Blaugrau hell (Coelophysis): Muskelflächen, Wangen
    dark=(0.28, 0.44, 0.52),       # gd Coelophysis-Blau: Ringe, Rückenstrich
    darker=(0.17, 0.13, 0.09),     # gdd Thylacoleo-Querstreifen, Augenhöhle
    belly=(0.93, 0.90, 0.78),
    belly_dark=(0.72, 0.66, 0.52),
    mouth=(0.84, 0.42, 0.46),
    eye=(0.92, 0.60, 0.14),
)


def fur(d):
    """Fellmantel: dicke Fellpolster über dem Rumpf, Fellkragen am Halsansatz, Fellbeutel am Bauch."""
    for sg in d.spine.of("body"):
        d.box(f"furw{sg.idx}", (sg.L * 0.9, sg.w + 0.08, sg.h * 0.55), (0, 0, 0.0), "g", sg.joint, frame=sg.frame)
    for i, u in enumerate((0.04, 0.22)):
        q = along(d, ("neck",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"collar{i}", (0.3, q["w"] + 0.14 - 0.06 * i, q["h"] + 0.12 - 0.05 * i), (0, 0, 0.0), "g",
              q["joint"], frame=fr)
        for side, s in SIDES:
            d.box(f"colf{side}{i}", (0.3, 0.06, q["h"] * 0.8), (-0.06, s * (q["w"] / 2 + 0.09), -0.02), "gdd" if i
                  else "g", q["joint"], frame=fr, rot=pitch(-18), lod=LOD_DETAIL if i else LOD_CORE)
    q = along(d, ("body",), 0.35)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("pouch", (0.5, q["w"] * 0.7, 0.12), (0.0, 0, -q["h"] / 2 - 0.06), "b", q["joint"], frame=fr)
    d.box("pouchrim", (0.06, q["w"] * 0.72, 0.1), (0.25, 0, -q["h"] / 2 - 0.07), "bd", q["joint"], frame=fr)


RECIPE = dict(
    id="Thylacophysis", plan="Raptor", base_scale=0.9,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, tail_len=4.4, body_len=1.75, body_w=0.72, body_h=0.78, back_z=2.0,
                       body_rise=0.14, tail_base=0.42, tail_end=0.06, tail_lift=0.2, neck_len=1.75, neck_w=0.36,
                       neck_end=0.32, neck_angle=58, neck_bend=-40, stripes_on=(), scales_on=(),
                       muscles_on=("body",)),
    head=C(THY.box_head, scale=0.7, tilt=-10, jaw_open=24),
    limbs=[
        C(arms, style="thumbclaw", length=0.95, thick=0.75, claw_len=1.35),
        C(biped_legs, style="runner", stride=(22, -12), scale=0.86, thick=0.78, foot="claw", toes=3, dew=False),
    ],
    features=[],
    extras=[fur, THY.stripes,
            ring_bands((("tail", 0.12), ("tail", 0.28), ("tail", 0.44), ("tail", 0.6)), role="gd", width=0.11),
            diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
