"""Carnoraptor = Carnotaurus + Velociraptor ("Kampfstier-Sprinter"). Bauplan Raptor.

Konzept: schlanker, waagrechter Raptor-Körper auf extrem langen Stelzen-Läuferbeinen, der Hals zeigt nach vorne
unten, der kurze Stierkopf ist gesenkt, die Hörner stehen nach vorne wie ein Rammbock (Angriffshaltung).
Langer, steifer, waagrechter Stabschwanz mit Federfahne. Rotes Federkleid mit schwarzen Bändern.

Eltern-Merkmale:
- Carnotaurus: abeli_skull mit dicken Stierhörnern und Höcker-Schädel, Stummelärmchen mit Fingerknubbeln,
  Flanken-Höckerschuppen, lange Läuferbeine, rote Grundfarbe.
- Velociraptor: Sichelkralle an der angehobenen Innenzehe, Federkleid aus Schindelplatten (Rumpf, Hals,
  Oberschenkel), Federfahne am steifen Stabschwanz, Wangenfedern.
Hybrid-Eigenheit: Rammbock-Haltung (Kopf unter der Rückenlinie, Hörner nach vorne) auf Stelzenbeinen, die
länger sind als bei beiden Eltern; Federbüschel an den Stummelärmchen.
Stärke "greift immer zuerst an": Sprinter-Proportion (Beine fast so hoch wie der Körper lang).
Palette: Scharlachrot mit schwarzen Federbändern, weisse Hörner, gelbes Auge.
"""
from lib import *

PAL = palette(
    (0.84, 0.16, 0.12),            # g  Scharlach
    light=(0.98, 0.44, 0.34),
    dark=(0.10, 0.07, 0.08),       # gd Schwarze Federbänder
    darker=(0.05, 0.04, 0.05),
    belly=(0.98, 0.93, 0.84),      # b  Hörner + Bauch: Elfenbein
    belly_dark=(0.80, 0.72, 0.62),
    mouth=(0.88, 0.42, 0.44),
    eye=(1.0, 0.86, 0.10),
)


def sickles(d):
    """Velociraptor-Sichelkralle: angehobene Innenzehe mit grosser gebogener Kralle."""
    for sd, s in SIDES:
        F = d.anchors[f"footpt_{sd}"]
        base = vadd(F, (0.14, -0.15 * s, 0.02))
        tip = vadd(base, (0.18, 0, 0.12))
        d.beam(f"stoe{sd}", base, tip, 0.09, 0.09, "gd", f"Foot{sd}", extend=0.04)
        curved_horn(d, f"sickl{sd}", tip, (0.35, 0, 1.0), 0.42, 0.085, segs=2, curve=-62, bend_axis=(0, -1, 0),
                    role="w", tip_role="w", j=f"Foot{sd}", taper=0.6, collar=False)


def flank_knobs(d):
    """Carnotaurus-Höckerschuppen: zwei Reihen kegelförmiger Knubbel an den Flanken."""
    for sd, s in SIDES:
        for k, u in enumerate((0.2, 0.5, 0.8)):
            q = along(d, "body", u)
            for r, (zf, sz) in enumerate(((0.18, 0.13), (-0.12, 0.1))):
                pos = vadd(q["pos"], R(q["a"], (0, s * (q["w"] / 2 + 0.01), zf * q["h"])))
                d.spike(f"knob{sd}{k}{r}", sz, sz * 1.1, pos, R(q["a"], (0, s, 0.3)), "gdd", "Body",
                        lod=LOD_CORE if r == 0 else LOD_DETAIL)


def tail_fan(d):
    """Federfahne am steifen Schwanz (Velociraptor): seitliche Federpaare + Endfeder."""
    for k, u in enumerate((0.08, 0.26, 0.44)):
        q = along(d, "tail", u)
        for side, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, 0)))
            ln = 0.6 - 0.1 * k
            d.beam(f"tfan{side}{k}", base, vadd(base, R(q["a"], (-ln * 0.75, s * ln * 0.65, 0.03))), 0.16, 0.035,
                   "gd" if k % 2 == 0 else "g", q["joint"])
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    d.beam("tfanend", tip, vadd(tip, R(q["a"], (-0.6, 0, 0.02))), 0.22, 0.035, "gd", d.spine.last_tail_joint)


RECIPE = dict(
    id="Carnoraptor", plan="Raptor", base_scale=0.95,
    palette=PAL,
    spine=spine_preset("raptor", n_tail=6, tail_len=4.3, body_len=1.9, body_w=0.82, body_h=0.88, back_z=2.6,
                       body_rise=-0.3, tail_base=0.48, tail_end=0.1, tail_lift=0.15, tail_bend=1.0,
                       neck_len=0.85, neck_angle=-26, neck_bend=-6, neck_w=0.52, neck_end=0.46, muscles_on=()),
    head=C(abeli_skull, scale=0.74, snout=1.0, jaw_open=20, tilt=-34, horns="bull", horn_len=1.35, horn_role="b"),
    limbs=[
        C(arms, style="nub", length=1.1, thick=0.95, claws=4),
        C(biped_legs, style="runner", stride=(26, -16), scale=1.22, thick=0.85, thigh=1.05, foot="claw", toes=3,
          dew=False),
    ],
    features=[
        C(feather_coat, regions=("body", "neck", "thigh"), n=3, n_neck=2, n_thigh=3, rows=(62.0,), length=0.38,
          width=0.42, role="gl", role2="gd"),
        C(feathers, region="arms", n=2, length=0.32, width=0.12, role="gd", role2="gl"),
    ],
    extras=[sickles, flank_knobs, tail_fan],
)


def build():
    return assemble(RECIPE)
