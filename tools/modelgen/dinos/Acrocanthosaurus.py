"""Acrocanthosaurus – "Hochstachel-Echse", Archetyp "carcharo" (wie Giganotosaurus). Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf carcharo_skull (lang, Keil-Oberseite, Klingenzähne) mit doppelter rauer Nasenleiste.
- Körper spine_preset("carcharo") mit Rückenfirst; darauf ein niedriger, dicker Rückenkamm
  sail(profile="hump") vom Nacken über Rücken und Hüfte bis in den Schwanz (am höchsten über dem Rücken).
- Arme style="grasp3" (kräftig, grosse Krallen), Beine style="runner".
Form-Unterschiede zu den Verwandten (Silhouette):
- Giganotosaurus: nur einzelne Nackenzacken, Rücken sonst flach.
- Acrocanthosaurus: durchgehender, gerundeter Kamm (Buckel-Linie) über dem ganzen Rücken – das Kennzeichen.
  Yangchuanosaurus hat nur einen kurzen Schulterbuckel, Mapusaurus einen kleinen Zackensaum.
Ziegelrot mit dunklem Kamm.
"""
from lib import *

PAL = palette(
    (0.78, 0.36, 0.22),            # g  Ziegelrot
    light=(0.92, 0.55, 0.36),
    dark=(0.50, 0.19, 0.13),       # gd Kamm, Streifen
    darker=(0.23, 0.09, 0.07),
    belly=(0.96, 0.86, 0.66),
    mouth=(0.80, 0.34, 0.38),
    eye=(0.98, 0.82, 0.12),
)


def lacrimal_ridges(d):
    """Doppelte raue Nasen-/Tränenbeinleiste auf dem Keilschädel + kleine Brauenhöcker."""
    hk = d.head
    x0, x1 = hk.X(-0.15), hk.X(2.15)
    for side, s in SIDES:
        for k, x in enumerate((0.75, 1.1, 1.45)):
            z = 0.81 - 0.58 * (hk.X(x) - x0) / (x1 - x0)
            hk.box(f"lacr{side}{k}", (0.32, 0.07, 0.08), (x, 0.14 * s, z + 0.02), "gdd", rot_=pitch(-12),
                   lod=LOD_CORE if k == 0 else LOD_DETAIL)


RECIPE = dict(
    id="Acrocanthosaurus",
    plan="BigTheropod",
    base_scale=1.08,           # Grösse: nur hier ändern
    palette=PAL,
    spine=spine_preset("carcharo", back_z=2.35, body_h=1.2, body_w=1.08, neck_angle=34, neck_len=1.0,
                       tail_len=4.7, tail_lift=0.45, scales_on=(), stripes_on=("body",)),
    head=C(carcharo_skull, scale=1.05, snout=1.05, tilt=-5, jaw_open=20, tooth_len=1.05),
    limbs=[
        C(arms, style="grasp3", length=0.9, thick=1.2, claw_len=1.35),
        C(biped_legs, style="runner", stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.25, scale=1.06),
    ],
    features=[
        # niedriger dicker Rückenkamm vom Nacken bis zur Schwanzmitte
        C(sail, kinds=("tail", "body", "neck"), u_from=0.3, u_to=0.94, height=1.05, n=8, profile="hump",
          thickness=0.2, role="gd", role2="g", spine_role="gdd", edge_role="gdd", stripes=True),
    ],
    extras=[lacrimal_ridges],
)


def build():
    return assemble(RECIPE)
