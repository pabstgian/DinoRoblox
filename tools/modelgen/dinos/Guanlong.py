"""Guanlong – Archetyp "basal" (wie Coelophysis), "Kronen-Drache", gefiederter Tyrannosaurier-Vorfahre.
Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull(crest="helmet"): langer, niedriger Schädel mit hohem, hauchdünnem Helmkamm von der Nase bis
  hinter den Schädel (mit Kammfenstern), über den Augen zur Krone erhöht, hinten ein Dorn (extras).
- Körper spine_preset("basal"), kleiner und kompakter: mittellanger S-Hals, Schwanz kürzer als bei Coelophysis.
- Federkleid feather_coat (Rumpf und Hals, eine Reihe), Federn an den Unterarmen, Federfahne am Schwanz.
- Arme style="grasp3" (lang, 3 Finger), Beine style="runner".
Form-Unterschiede zu den Verwandten: hoher dünner Helm über dem ganzen Schädel (Dilophosaurus: Doppelbogen
vorne, Monolophosaurus: flaches Dach) + Federflaum am Rücken (gezackte Rückenlinie) + Federfahne am Schwanz +
lange Arme.
Korallenrot, Kamm dunkelrot.
"""
from lib import *

PAL = palette(
    (0.92, 0.48, 0.44),
    light=(1.0, 0.72, 0.62),
    dark=(0.80, 0.14, 0.24),
    darker=(0.30, 0.09, 0.14),
    belly=(1.0, 0.94, 0.84),
    mouth=(0.84, 0.36, 0.42),
    eye=(0.98, 0.90, 0.20),
)


CS = 1.3   # crest_size des Helms


def helmet_crown(d):
    """Krone: Helm hinten über den Augen am höchsten (Aufsatz) und mit einem Dorn nach hinten."""
    hk = d.head
    top = 0.36 + 0.46 * CS                       # Oberkante des Helm-Mittelteils
    hk.box("crown", (0.36, 0.05, 0.24), (0.38, 0, top + 0.1), "gd", stretch=False)
    hk.box("crownc", (0.36, 0.06, 0.05), (0.38, 0, top + 0.23), "gl", stretch=False, lod=LOD_DETAIL)
    start = hk.p((0.22, 0, top + 0.16), stretch=False)
    d.spike("helmspur", (0.12 * hk.scale, 0.05 * hk.scale), 0.42 * hk.scale, start, hk.dir((-0.9, 0, 0.42)), "gd",
            hk.joint)


def tail_tuft(d):
    """Federfahne an der Schwanzhälfte: Paare schmaler Federn seitlich-oben, zur Spitze länger."""
    for k, u in enumerate((0.1, 0.28, 0.46)):
        q = along(d, "tail", u)
        for side, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, q["h"] * 0.2)))
            ln = 0.55 - 0.08 * k
            d.beam(f"ttuft{side}{k}", base, vadd(base, R(q["a"], (-ln * 0.8, s * ln * 0.45, ln * 0.25))), 0.13,
                   0.03, "gl" if k % 2 == 0 else "gd", q["joint"])
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    d.beam("ttuftend", tip, vadd(tip, R(q["a"], (-0.5, 0, 0.06))), 0.16, 0.03, "gd", d.spine.last_tail_joint)


RECIPE = dict(
    id="Guanlong", plan="Raptor", base_scale=0.85,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, n_neck=2, tail_len=3.9, body_len=1.7, body_w=0.66, body_h=0.74,
                       back_z=1.9, body_rise=0.2, tail_base=0.42, tail_end=0.07, tail_lift=0.25, neck_len=1.05,
                       neck_w=0.4, neck_end=0.32, neck_angle=58, neck_bend=-28, scales_on=()),
    head=C(basal_skull, scale=0.66, snout=1.2, height=0.92, width=0.86, jaw_open=14, tilt=-3, crest="helmet",
           crest_size=CS, crest_role="gd", crest_edge="gdd"),
    limbs=[
        C(arms, style="grasp3", length=1.15, thick=0.75, claw_len=1.2),
        C(biped_legs, style="runner", stride=(18, -10), scale=0.84, thick=0.8, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(feather_coat, regions=("body", "neck"), n=3, n_neck=2, rows=(60.0,), length=0.36, width=0.42, lift=24.0),
        C(feathers, region="arms", n=3, length=0.42, width=0.16, role="gl", role2="gd"),
    ],
    extras=[helmet_crown, tail_tuft],
)


def build():
    return assemble(RECIPE)
