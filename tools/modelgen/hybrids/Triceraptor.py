"""Triceraptor = Triceratops + Velociraptor (Stärke: schnelle Hornattacke). Bauplan Raptor.

Konzept: Lanzen-Sprinter. Ein hochbeiniger Raptor im Sturmlauf senkt den Kopf wie ein Stier: zwei lange
Stirnhörner zeigen als Lanzen nach vorne, dahinter steht ein grosser, fast senkrechter Nackenschild wie ein
Turnierschild.
- Triceratops: Nackenschild mit Innenfeld und Flecken, zwei lange Stirnhörner + kurzes Nasenhorn.
- Velociraptor: raptor_skull mit Zähnen, Beine style="raptor" mit Sichelkralle (hier extra lang), Federflügel-Arme
  (wingarm), steifer Stabschwanz mit Federfahne, Federkleid.
- Hybrid-Eigenheit: Federkragen – der Schildrand trägt statt Knochenzacken einen Kranz aus Federn; dazu die
  Sturm-Haltung mit gesenktem Kopf auf einem zweibeinigen Läufer.
Palette: Terrakotta-Rot mit sandfarbenem Schildfeld, schwarzbraunen Streifen, Knochen-Hörnern und
limettengrünen Augen.
"""
import re

from lib import *

PAL = palette(
    (0.74, 0.33, 0.22),            # g  Terrakotta
    light=(0.94, 0.76, 0.50),      # gl Sand: Schild-Innenfeld, Federn
    dark=(0.24, 0.14, 0.10),       # gd Schwarzbraun: Streifen, Flecken, Federn
    darker=(0.12, 0.07, 0.05),     # gdd Hornbasis, Schildrand
    belly=(0.96, 0.89, 0.74),
    belly_dark=(0.92, 0.86, 0.70), # bd Knochen: Hörner
    mouth=(0.86, 0.40, 0.42),
    eye=(0.62, 0.96, 0.28),        # am Limette
)


def feather_rim(d):
    """Federkragen (Hybrid-Eigenheit): jede Randzacke des Schilds wird zu einer langen Feder in dieselbe
    Richtung (Federn abwechselnd dunkel/hell)."""
    rims = [p for p in d.parts if p.name.startswith("frillrim")]
    for k, p in enumerate(rims):
        out = (p.rot[0][2], p.rot[1][2], p.rot[2][2])        # lokale +Z-Achse der Pyramide = nach aussen
        base = vadd(p.pos, vmul(out, -p.size[2] * 0.3))
        end = vadd(base, vmul(out, 0.62))
        d.beam(f"frfth{k}", base, end, 0.05, 0.16, "gd" if k % 2 == 0 else "gl", p.joint, lod=p.lod)
    d.remove(lambda p: p.name.startswith("frillrim"))


def tail_fan(d):
    """Velociraptor-Federfahne am steifen Schwanz + Endfeder."""
    for k, u in enumerate((0.08, 0.24, 0.4)):
        q = along(d, "tail", u)
        for side, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, 0)))
            ln = 0.62 - 0.1 * k
            d.beam(f"tfan{side}{k}", base, vadd(base, R(q["a"], (-ln * 0.75, s * ln * 0.65, 0.03))), 0.16, 0.035,
                   "gl" if k % 2 == 0 else "gd", q["joint"])
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    d.beam("tfanend", tip, vadd(tip, R(q["a"], (-0.55, 0, 0.02))), 0.2, 0.035, "gd", d.spine.last_tail_joint)


def trim_low(d):
    """Zweiter Querstreifen je Segment nur bei detail=full (spart Teile bei detail=low)."""
    for p in d.parts:
        if re.fullmatch(r"s\d+st1", p.name):
            p.lod = LOD_DETAIL


RECIPE = dict(
    id="Triceraptor", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=spine_preset("raptor", back_z=2.45, body_rise=0.0, body_len=1.7, body_w=0.76, body_h=0.82,
                       tail_len=3.6, tail_lift=0.55, neck_angle=6, neck_bend=-14, neck_len=0.8, neck_w=0.5,
                       neck_end=0.44, stripes_on=("tail", "body")),
    head=C(raptor_skull, scale=0.78, snout=0.95, width=1.15, height=1.1, tilt=-20, jaw_open=20),
    limbs=[
        C(arms, style="wingarm", length=0.95, thick=0.8, feathers=5, roles=dict(feather="gl", feather2="gd")),
        C(biped_legs, style="raptor", stride=(42, -34), scale=0.95, thick=0.9, shin=1.25, meta=1.55, foot="claw",
          toes=3),
    ],
    features=[
        C(frill, width=2.2, height=1.8, tilt=34, curve=16, thickness=0.16, rows=4, rim=11, rim_len=0.2, role="g", inner_role="gl",
          rim_role="gdd", spot_role="gd"),
        C(horns, where="brow", length=1.45, base=0.17, segs=3, up=12, out=14, curve=-3, role="bd", tip_role="w"),
        C(horns, where="nose", length=0.36, base=0.14, segs=2, up=62, out=0, curve=-8, role="bd", tip_role="w"),
        C(feather_coat, regions=("body", "thigh"), n=3, n_thigh=2, rows=(62.0,), length=0.36, width=0.4,
          role="gl", role2="gd"),
    ],
    extras=[feather_rim, tail_fan, trim_low],
)


def build():
    return assemble(RECIPE)
