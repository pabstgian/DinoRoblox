"""Utahraptor – Archetyp "raptor" (wie Velociraptor), der Riese der Familie. Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf raptor_skull, gross und hoch (height 1.15, breit) mit gewölbter Nasenleiste und Kinnwulst.
- Körper spine_preset("raptor") massig: breiter tiefer Rumpf mit Fassbauch (profile="round"), dicke
  Schwanzwurzel, kurzer, dicker, tief getragener Hals, Schwanz waagrecht und eher kurz.
- Federmähne (feather_coat nur am Hals + Firstreihe auf dem Rumpf), Arme style="wingarm",
  Beine style="raptor" sehr dick (thick 1.25) mit riesiger Sichelkralle.
Form-Unterschiede zu den Verwandten (Silhouette):
- Velociraptor: doppelt so wuchtig, Fassbauch, Säulen-Oberschenkel, struppige Halsmähne statt Schindelkleid,
  kurzer dicker Hals, tiefer Kopf.
- Deinonychus: Schwanz waagrecht (nicht steil aufgestellt), Fassbauch statt First, Mähne, viel dickere Beine.
- Troodon/Microraptor: kein Stelzen- oder Vogelbein, keine Flügel, kein Steilhals.
Dunkelbraun mit orangen Streifen und dunklen Flecken. Keine Hybride hängen am Utahraptor.
"""
from lib import *

PAL = palette(
    (0.40, 0.28, 0.20),
    light=(0.58, 0.42, 0.30),
    dark=(0.86, 0.46, 0.10),
    darker=(0.16, 0.10, 0.08),
    belly=(0.90, 0.80, 0.62),
    mouth=(0.78, 0.34, 0.36),
    eye=(0.98, 0.40, 0.10),
)


def big_snout(d):
    """Gewölbte Nasenleiste (Keil auf/Keil ab) und Kinnwulst: hoher, schwerer Kopf."""
    hk = d.head
    hk.box("nasalr", (0.36, 0.2, 0.14), (0.82, 0, 0.25), "g", shape="wedge", rot_=WEDGE_BACK)
    hk.box("nasalm", (0.3, 0.2, 0.14), (1.15, 0, 0.25), "g")
    hk.box("nasalf", (0.3, 0.2, 0.14), (1.45, 0, 0.25), "g", shape="wedge")
    hk.box("nasalt", (0.3, 0.12, 0.04), (1.15, 0, 0.33), "gdd", lod=LOD_DETAIL)
    hk.box("chin", (0.6, 0.3, 0.1), (0.9, 0, -0.17), "g", jaw=True)
    for sd, s in SIDES:
        hk.box(f"brow{sd}", (0.34, 0.1, 0.1), (0.32, 0.27 * s, 0.53), "gdd", stretch=False)


RECIPE = dict(
    id="Utahraptor", plan="Raptor", base_scale=1.2,
    palette=PAL,
    # massig: breiter, tiefer Rumpf mit Fassbauch, dicker kurzer Hals, waagrechter Schwanz
    spine=spine_preset("raptor", n_tail=5, tail_len=3.3, body_len=2.0, back_z=2.0, body_rise=0.12,
                       body_w=1.08, body_h=1.12, tail_base=0.7, tail_end=0.14, tail_lift=0.12, tail_bend=1.0,
                       tail_flat=0.95, neck_len=0.7, neck_w=0.72, neck_end=0.6, neck_angle=46, neck_bend=-26,
                       profile="round", belly_drop=0.3, profile_on=("body",)),
    head=C(raptor_skull, scale=0.74, snout=1.0, height=1.15, width=1.15, jaw_open=20, tilt=-4, tooth_len=1.2),
    limbs=[
        C(arms, style="wingarm", length=1.15, thick=1.15, feathers=4, claw_len=1.5),
        C(biped_legs, style="raptor", stride=(18, -12), scale=0.86, thick=1.25, foot="claw", toes=3),
    ],
    features=[
        # struppige Mähne an Hals und Schultern + Firstreihe auf dem Rumpf
        C(feather_coat, regions=("neck",), n_neck=3, rows=(55.0,), length=0.62, width=0.5, lift=26.0,
          role="gd", role2="gl"),
        C(feather_coat, regions=("body",), n=3, rows=(), ridge=True, length=0.5, width=0.5, lift=22.0,
          u_from=0.55, u_to=0.95, role="gd", role2="gdd", detail_every=0),
        C(feathers, region="tail", u_from=0.0, u_to=0.2, n=2, length=0.55, width=0.18, spread=26, lift=4,
          role="gd", role2="gl"),
        C(spots, kinds=("body", "tail"), n=7, size=0.16, role="gdd", seed=3, top=False, lod=LOD_DETAIL),
    ],
    extras=[big_snout],
)


def build():
    return assemble(RECIPE)
